--!strict
--[[
	WreckService — what a wrecked car turns into (bible §5.5; numbers in Config.Damage.Wreck, math in Shared/WreckRules).
	CarService.wreck hands the car over (CarService.setWreckHandler) and this blows it apart with real physics:
	  - the drive parts go (motors, springs, steering, the Drive prompt, the seat, the lights), so every wheel comes off;
	  - the body is cut into GridX x GridY x GridZ chunks by where its parts sit; every chunk but the one holding the
	    hull is re-welded on its own and thrown outward and up, the hull is thrown up and tumbles;
	  - every part is scorched toward soot, the hull and the two biggest chunks are tagged BurningWreck (the clients put
	    fire and smoke on them, Controllers/WreckController) and the wreck lies there for Life seconds; at most
	    MaxWrecks lie around, the oldest is removed first;
	  - BlastDelay later its blast reaches the other cars within BlastRadius: they are shoved away and hurt (less with
	    distance), so a car wrecked next to others can wreck them too.
	  - A hit that doesn't wreck a car still shears chunks off it (shear): Config.Damage.Shear.
	The wreck belongs to nobody: it is no longer the owner's car (CarService forgets it, Spawn car works at once).
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WreckRules = require(Shared:WaitForChild("WreckRules"))

local CarService = require(script.Parent:WaitForChild("CarService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))

local WreckService = {}

local random = Random.new()
local wrecks: { Model } = {} -- oldest first

local SOOT = Color3.fromRGB(23, 21, 20)

local function volume(part: BasePart): number
	return part.Size.X * part.Size.Y * part.Size.Z
end

local function randomSpin(strength: number): Vector3
	return Vector3.new(
		random:NextNumber(-strength, strength),
		random:NextNumber(-strength, strength),
		random:NextNumber(-strength, strength)
	)
end

-- Takes the car out of the game's rules: nobody can drive it, light it or refuel it.
local function disable(car: Model)
	for _, instance in car:GetDescendants() do
		if
			instance:IsA("HingeConstraint")
			or instance:IsA("PrismaticConstraint")
			or instance:IsA("SpringConstraint")
			or instance:IsA("ProximityPrompt")
			or instance:IsA("SpotLight")
			or instance:IsA("PointLight")
		then
			instance:Destroy()
		elseif instance:IsA("VehicleSeat") then
			instance.Disabled = true
		end
	end
	car:RemoveTag("Car")
end

-- The hidden steering cubes (and the arms, shocks and calipers welded to them) go; only the tires fly off.
local function stripSuspension(car: Model)
	local wheels = car:FindFirstChild("Wheels")
	if not wheels then
		return
	end
	for _, wheel in wheels:GetChildren() do
		local doomed: { Instance } = {}
		for _, weld in wheel:GetDescendants() do
			if weld:IsA("WeldConstraint") then
				local from = weld.Part0
				if from and (from.Name == "Strut" or from.Name == "Knuckle") and weld.Part1 then
					table.insert(doomed, weld.Part1)
				end
			end
		end
		for _, name in { "Strut", "Knuckle" } do
			local cube = wheel:FindFirstChild(name)
			if cube then
				table.insert(doomed, cube)
			end
		end
		for _, part in doomed do
			part:Destroy()
		end
	end
end

type Entry = { Part: BasePart, Weld: WeldConstraint, Local: { number } }
type Chunk = { Cell: { number }, Members: { Entry } }
type Layout = { Lo: { number }, Hi: { number }, Home: string }

local layouts: { [Model]: Layout } = setmetatable({}, { __mode = "k" }) :: any
local loose: { { BasePart } } = {} -- the parts of every sheared chunk still lying around, oldest first

-- The body parts still welded to the chassis (the folder of welds from the chassis to every body part), with where
-- each sits in the car's own space.
local function entriesOf(car: Model, chassis: BasePart): { Entry }
	local welds = car:FindFirstChild("Welds", true)
	local entries: { Entry } = {}
	if welds then
		for _, weld in welds:GetChildren() do
			if weld:IsA("WeldConstraint") and weld.Part0 == chassis and weld.Part1 then
				local at = chassis.CFrame:PointToObjectSpace(weld.Part1.Position)
				table.insert(entries, { Part = weld.Part1, Weld = weld, Local = { at.X, at.Y, at.Z } })
			end
		end
	end
	return entries
end

-- How the body is cut up, worked out once from the whole body (before anything has come off), so a chunk is the same
-- chunk at the first hit and at the wreck.
local function layoutOf(car: Model, entries: { Entry }): Layout
	local known = layouts[car]
	if known then
		return known
	end
	local lo = { math.huge, math.huge, math.huge }
	local hi = { -math.huge, -math.huge, -math.huge }
	for _, entry in entries do
		for axis = 1, 3 do
			lo[axis] = math.min(lo[axis], entry.Local[axis])
			hi[axis] = math.max(hi[axis], entry.Local[axis])
		end
	end
	local wreck = Config.Damage.Wreck
	local layout = {
		Lo = lo,
		Hi = hi,
		-- the chunk around the hull stays with it
		Home = WreckRules.chunkKey({ 0, 0, 0 }, lo, hi, { wreck.GridX, wreck.GridY, wreck.GridZ }),
	}
	layouts[car] = layout
	return layout
end

-- The parts still on the car, grouped by chunk.
local function chunksOf(entries: { Entry }, layout: Layout): { [string]: Chunk }
	local wreck = Config.Damage.Wreck
	local grid = { wreck.GridX, wreck.GridY, wreck.GridZ }
	local chunks: { [string]: Chunk } = {}
	for _, entry in entries do
		local key = WreckRules.chunkKey(entry.Local, layout.Lo, layout.Hi, grid)
		local chunk = chunks[key]
		if not chunk then
			local cell = {}
			for axis = 1, 3 do
				cell[axis] = WreckRules.slice(entry.Local[axis], layout.Lo[axis], layout.Hi[axis], grid[axis])
			end
			chunk = { Cell = cell, Members = {} }
			chunks[key] = chunk
		end
		table.insert(chunk.Members, entry)
	end
	return chunks
end

-- Frees a chunk from the chassis and welds it together around its biggest part (its root), which weighs something and
-- collides, as do the larger parts, so it lands and tumbles instead of falling through. Returns the root.
local function detach(chunk: Chunk): BasePart
	local root = chunk.Members[1].Part
	for _, entry in chunk.Members do
		if volume(entry.Part) > volume(root) then
			root = entry.Part
		end
	end
	local small = Config.Damage.Wreck.SmallPart
	for _, entry in chunk.Members do
		entry.Weld:Destroy()
		if entry.Part ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = entry.Part
			weld.Parent = root
		end
		if volume(entry.Part) >= small then
			entry.Part.CanCollide = true
		end
	end
	root.Massless = false
	root.CanCollide = true
	return root
end

-- Cuts the body into chunks that fly off on their own; returns each flying chunk's root part.
local function cut(car: Model, chassis: BasePart): { BasePart }
	local entries = entriesOf(car, chassis)
	local layout = layoutOf(car, entries)
	local roots: { BasePart } = {}
	for key, chunk in chunksOf(entries, layout) do
		if key ~= layout.Home then
			table.insert(roots, detach(chunk))
		end
	end
	return roots
end

-- Scorches every part and lets the larger ones collide, so the pieces land and tumble instead of falling through.
local function burn(car: Model)
	local wreck = Config.Damage.Wreck
	for _, part in car:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then
			continue
		end
		local color = part.Color
		part.Color = Color3.new(
			WreckRules.scorch(color.R, SOOT.R, wreck.Soot),
			WreckRules.scorch(color.G, SOOT.G, wreck.Soot),
			WreckRules.scorch(color.B, SOOT.B, wreck.Soot)
		)
		part.Reflectance = 0
		if part.Material == Enum.Material.Neon then
			part.Material = Enum.Material.Metal
		end
		if volume(part) >= wreck.SmallPart then
			part.CanCollide = true
		end
	end
end

local function launch(root: BasePart, around: Vector3, base: Vector3)
	local wreck = Config.Damage.Wreck
	local offset = root.Position - around
	local vx, vy, vz = WreckRules.launch(
		offset.X,
		offset.Z,
		random:NextNumber(),
		random:NextNumber(),
		random:NextNumber(),
		wreck.ChunkSpeedMin,
		wreck.ChunkSpeedMax,
		wreck.ChunkLiftMin,
		wreck.ChunkLiftMax
	)
	root.AssemblyLinearVelocity = base * 0.5 + Vector3.new(vx, vy, vz)
	root.AssemblyAngularVelocity = randomSpin(wreck.ChunkSpin)
end

local function forget(car: Model)
	local index = table.find(wrecks, car)
	if index then
		table.remove(wrecks, index)
	end
end

-- Shoves the cars near a blast at `center` away and hurts them, the less the further they are (`wrecked` is the car
-- that blew up, if any: it is left out).
function WreckService.blast(center: Vector3, wrecked: Model?)
	local wreck = Config.Damage.Wreck
	for player, car in CarService.all() do
		local chassis = car.PrimaryPart
		if car ~= wrecked and chassis then
			local offset = chassis.Position - center
			local strength = WreckRules.blastFalloff(offset.Magnitude, wreck.BlastRadius)
			if strength > 0 then
				local flat = Vector3.new(offset.X, 0, offset.Z)
				local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
				chassis.AssemblyLinearVelocity += (away * wreck.BlastPush + Vector3.new(0, wreck.BlastPush * 0.4, 0)) * strength
				DamageService.blast(player, car, wreck.BlastDamage * strength)
			end
		end
	end
end

--[[
	Blows `car` (already wrecked by CarService: its driver is out, its owner told, the explosion sent to the clients)
	into a burning wreck.
]]
-- Removes a sheared chunk's parts (and forgets it).
local function dropLoose(parts: { BasePart })
	local index = table.find(loose, parts)
	if index then
		table.remove(loose, index)
	end
	for _, part in parts do
		part:Destroy()
	end
end

--[[
	A hit of `damage` health shears chunks of body off a car that survived it (Config.Damage.Shear): up to MaxChunks,
	likelier from the outside of the car (a bumper, a fender, a tailgate) than the cab. They fly away with real physics
	and lie there LooseLife seconds; at most MaxLoose lie around.
]]
function WreckService.shear(car: Model, damage: number)
	local chassis = car.PrimaryPart
	if not chassis or car:GetAttribute("Wrecked") == true then
		return
	end
	local shear = Config.Damage.Shear
	local count = WreckRules.shearCount(damage, shear.MinHit, shear.PerChunk, shear.MaxChunks)
	if count == 0 then
		return
	end
	local entries = entriesOf(car, chassis)
	local layout = layoutOf(car, entries)
	local chunks = chunksOf(entries, layout)
	local keys: { string } = {}
	local weights: { number } = {}
	local grid = { Config.Damage.Wreck.GridX, Config.Damage.Wreck.GridY, Config.Damage.Wreck.GridZ }
	for key, chunk in chunks do
		if key ~= layout.Home then
			table.insert(keys, key)
			table.insert(weights, WreckRules.shearWeight(chunk.Cell[1], chunk.Cell[3], grid, shear.EdgeWeight))
		end
	end
	local velocity = chassis.AssemblyLinearVelocity
	for _ = 1, count do
		local index = WreckRules.pick(weights, random:NextNumber())
		if index == 0 then
			break
		end
		local key = keys[index]
		table.remove(keys, index)
		table.remove(weights, index)
		local root = detach(chunks[key])
		local offset = root.Position - chassis.Position
		local vx, vy, vz = WreckRules.launch(
			offset.X,
			offset.Z,
			random:NextNumber(),
			random:NextNumber(),
			random:NextNumber(),
			shear.SpeedMin,
			shear.SpeedMax,
			shear.LiftMin,
			shear.LiftMax
		)
		root.AssemblyLinearVelocity = velocity * 0.7 + Vector3.new(vx, vy, vz)
		root.AssemblyAngularVelocity = randomSpin(shear.Spin)
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
		local parts: { BasePart } = {}
		for _, entry in chunks[key].Members do
			table.insert(parts, entry.Part)
		end
		table.insert(loose, parts)
		task.delay(shear.LooseLife, function()
			dropLoose(parts)
		end)
	end
	while #loose > shear.MaxLoose do
		dropLoose(loose[1])
	end
end

function WreckService.blow(car: Model)
	local chassis = car.PrimaryPart
	if not chassis then
		car:Destroy()
		return
	end
	local wreck = Config.Damage.Wreck
	local center = chassis.Position
	local velocity = chassis.AssemblyLinearVelocity

	disable(car)
	stripSuspension(car)
	local roots = cut(car, chassis)
	burn(car)

	chassis.CanCollide = true
	chassis.AssemblyLinearVelocity = velocity
		+ Vector3.new(
			random:NextNumber(-wreck.ChassisDrift, wreck.ChassisDrift),
			wreck.ChassisLift,
			random:NextNumber(-wreck.ChassisDrift, wreck.ChassisDrift)
		)
	chassis.AssemblyAngularVelocity = randomSpin(wreck.ChassisSpin)
	pcall(function()
		chassis:SetNetworkOwner(nil)
	end)
	table.sort(roots, function(a: BasePart, b: BasePart): boolean
		return volume(a) > volume(b)
	end)
	for index, root in roots do
		root.Massless = false
		root.CanCollide = true
		launch(root, center, velocity)
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
		if index <= 2 then
			root:AddTag("BurningWreck")
		end
	end
	local wheels = car:FindFirstChild("Wheels")
	if wheels then
		for _, wheelModel in wheels:GetChildren() do
			local tire = wheelModel:FindFirstChild("Wheel")
			if tire and tire:IsA("BasePart") then
				launch(tire, center, velocity)
			end
		end
	end
	chassis:AddTag("BurningWreck")

	-- At most MaxWrecks lie around: the oldest go first.
	for _ = 1, WreckRules.toRemove(#wrecks, wreck.MaxWrecks) do
		local oldest = wrecks[1]
		table.remove(wrecks, 1)
		oldest:Destroy()
	end
	table.insert(wrecks, car)
	car.Destroying:Connect(function()
		forget(car)
	end)
	Debris:AddItem(car, wreck.Life)

	task.delay(wreck.BlastDelay, function()
		WreckService.blast(center, car)
	end)
end

function WreckService.Init(_self: any)
	for _, tagged in CollectionService:GetTagged("BurningWreck") do
		tagged:RemoveTag("BurningWreck") -- leftovers from an edit; real wrecks are tagged when they blow
	end
	CarService.setWreckHandler(WreckService.blow)
	DamageService.setHitHandler(WreckService.shear)
end

return WreckService
