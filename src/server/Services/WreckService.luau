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

-- Cuts the body into chunks that fly off on their own; returns each flying chunk's root part.
local function cut(car: Model, chassis: BasePart): { BasePart }
	local welds = car:FindFirstChild("Welds", true) -- the folder of welds from the chassis to every body part
	local entries: { Entry } = {}
	local lo = { math.huge, math.huge, math.huge }
	local hi = { -math.huge, -math.huge, -math.huge }
	if welds then
		for _, weld in welds:GetChildren() do
			if weld:IsA("WeldConstraint") and weld.Part0 == chassis and weld.Part1 then
				local at = chassis.CFrame:PointToObjectSpace(weld.Part1.Position)
				local position = { at.X, at.Y, at.Z }
				for axis = 1, 3 do
					lo[axis] = math.min(lo[axis], position[axis])
					hi[axis] = math.max(hi[axis], position[axis])
				end
				table.insert(entries, { Part = weld.Part1, Weld = weld, Local = position })
			end
		end
	end
	local wreck = Config.Damage.Wreck
	local grid = { wreck.GridX, wreck.GridY, wreck.GridZ }
	local home = WreckRules.chunkKey({ 0, 0, 0 }, lo, hi, grid) -- the chunk around the hull stays with it
	local chunks: { [string]: { Entry } } = {}
	for _, entry in entries do
		local key = WreckRules.chunkKey(entry.Local, lo, hi, grid)
		chunks[key] = chunks[key] or {}
		table.insert(chunks[key], entry)
	end

	local roots: { BasePart } = {}
	for key, members in chunks do
		if key == home then
			continue
		end
		local root = members[1].Part
		for _, entry in members do
			if volume(entry.Part) > volume(root) then
				root = entry.Part
			end
		end
		for _, entry in members do
			entry.Weld:Destroy()
			if entry.Part ~= root then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = entry.Part
				weld.Parent = root
			end
		end
		table.insert(roots, root)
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
end

return WreckService
