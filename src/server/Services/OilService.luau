--!strict
--[[
	OilService — the oil barrels (bible §5.4; numbers in Config.Oil). They are the game's only fuel.
	  - When the server starts, InitialBarrels are put out a few per frame (WarmupPerFrame), so the desert is never
	    empty and the first frames don't freeze. After that, every SpawnEvery seconds up to SpawnBurst barrels (cloned
	    from ReplicatedStorage.Assets.Models.OilBarrel) are added while fewer than MaxBarrels are out.
	  - Each barrel floats HoverHeight above a random spot of open desert ground: away from the spawn center and the
	    edge cliffs, never inside rocks, cacti or a mesa. NearCarShare of them are placed in a ring (NearMin to NearMax
	    studs) around a random car, so fuel is always within reach; the rest are anywhere. There are no fixed oil spots.
	    Untouched barrels vanish after Lifetime seconds.
	  - Every Tick, a car within PickupRadius of a barrel whose tank isn't full takes it: FuelPerBarrel fuel, a
	    "+fuel" notice for its owner, and a stalled car starts again (FuelService).
	Barrels live in Workspace.Oil, tagged "OilBarrel", anchored; the BaseCFrame attribute is where they float
	(Controllers/OilController bobs and spins them on each client).
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local FuelRules = require(Shared:WaitForChild("FuelRules"))
local Net = require(Shared:WaitForChild("Net"))

local CarService = require(script.Parent:WaitForChild("CarService"))

local OilService = {}

local ATTEMPTS = 40 -- random spots tried per barrel before giving up until the next turn
local WARMUP_RETRIES = 5 -- the first fill may take this many times longer than needed before it gives up

local folder: Folder
local random = Random.new()
local barrels: { [Model]: number } = {} -- barrel -> time it appeared
local paused = false -- dev tools: no new barrels while true

local function groundModel(): Instance?
	local desert = workspace:FindFirstChild("Desert")
	return desert and desert:FindFirstChild("Ground")
end

-- A random open spot of desert ground, as the CFrame a barrel floats at (nil if none was found this time). With
-- `around`, the spot is in the ring Config.Oil.NearMin..NearMax studs from that position instead of anywhere.
local function findSpot(around: Vector3?): CFrame?
	local ground = groundModel()
	if not ground then
		return nil
	end
	local map = Config.World.Map
	local origin = Vector3.new(map.Origin[1], map.Origin[2], map.Origin[3])
	local reach = map.Size / 2 - Config.Oil.EdgeMargin
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	down.FilterDescendantsInstances = { ground }
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { ground, folder }
	overlap.RespectCanCollide = true
	for _ = 1, ATTEMPTS do
		local x: number, z: number
		if around then
			local dx, dz =
				FuelRules.ringOffset(Config.Oil.NearMin, Config.Oil.NearMax, random:NextNumber(), random:NextNumber())
			x, z = around.X - origin.X + dx, around.Z - origin.Z + dz
		else
			x, z = random:NextNumber(-reach, reach), random:NextNumber(-reach, reach)
		end
		if
			math.abs(x) <= reach
			and math.abs(z) <= reach
			and math.max(math.abs(x), math.abs(z)) >= Config.Oil.CenterClear
		then
			local hit = workspace:Raycast(origin + Vector3.new(x, 300, z), Vector3.new(0, -400, 0), down)
			if hit then
				local at = hit.Position + Vector3.new(0, Config.Oil.HoverHeight, 0)
				local clear = workspace:GetPartBoundsInRadius(at, Config.Oil.Clearance, overlap)
				-- Nothing solid around it, and open sky above (not under a rock arch or a mesa overhang).
				if #clear == 0 and not workspace:Raycast(at, Vector3.new(0, 200, 0)) then
					return CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
				end
			end
		end
	end
	return nil
end

-- Where a car is right now, for every spawned car (the ring spots are placed around one of these).
local function carPositions(): { Vector3 }
	local list: { Vector3 } = {}
	for _, car in CarService.all() do
		local chassis = car.PrimaryPart
		if chassis then
			table.insert(list, chassis.Position)
		end
	end
	return list
end

-- Puts a barrel floating at `spot` (nil if the barrel template is missing).
local function place(spot: CFrame): Model?
	local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Models"):FindFirstChild("OilBarrel")
	if not template or not template:IsA("Model") then
		return nil
	end
	local barrel = template:Clone()
	barrel:PivotTo(spot)
	barrel:SetAttribute("BaseCFrame", spot)
	barrel:AddTag("OilBarrel")
	barrel.Parent = folder
	barrels[barrel] = os.clock()
	return barrel
end

local function spawnBarrel(cars: { Vector3 })
	local around: Vector3? = nil
	if #cars > 0 and random:NextNumber() < Config.Oil.NearCarShare then
		around = cars[random:NextInteger(1, #cars)]
	end
	local spot = findSpot(around)
	if spot then
		place(spot)
	end
end

local function remove(barrel: Model)
	barrels[barrel] = nil
	barrel:Destroy()
end

local function count(): number
	local total = 0
	for _ in barrels do
		total += 1
	end
	return total
end

local function pickups()
	for player, car in CarService.all() do
		local chassis = car.PrimaryPart
		if chassis then
			for barrel in barrels do
				local fuel = tonumber(car:GetAttribute("Fuel")) or 0
				local max = tonumber(car:GetAttribute("FuelMax")) or fuel
				if not FuelRules.canTakeOil(fuel, max) then
					break
				end
				local at = barrel:GetPivot().Position
				if (at - chassis.Position).Magnitude <= Config.Oil.PickupRadius then
					remove(barrel)
					local after = FuelRules.addOil(fuel, max, Config.Oil.FuelPerBarrel)
					car:SetAttribute("Fuel", after)
					Net.fireClient("Notify", player, "Oil.Picked", { math.floor(after - fuel + 0.5) })
				end
			end
		end
	end
end

-- Takes away barrels that are gone or too old, and returns how many are left.
local function prune(): number
	local now = os.clock()
	local left = 0
	for barrel, born in barrels do
		if barrel.Parent == nil or now - born > Config.Oil.Lifetime then
			remove(barrel)
		else
			left += 1
		end
	end
	return left
end

--[[
	Dev tools (Services/DevService): puts one barrel floating above the desert ground under `position`, outside the
	normal rounds and the MaxBarrels count (it still vanishes after Lifetime). false when there is no ground there.
]]
function OilService.dropAt(position: Vector3): boolean
	local ground = groundModel()
	if not ground then
		return false
	end
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	down.FilterDescendantsInstances = { ground }
	local hit = workspace:Raycast(position + Vector3.new(0, 300, 0), Vector3.new(0, -400, 0), down)
	if not hit then
		return false
	end
	local at = hit.Position + Vector3.new(0, Config.Oil.HoverHeight, 0)
	return place(CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)) ~= nil
end

-- Dev tools: removes every barrel; returns how many there were.
function OilService.clear(): number
	local removed = 0
	for barrel in barrels do
		remove(barrel)
		removed += 1
	end
	return removed
end

-- Dev tools: stops (or restarts) the spawn rounds; barrels already out are still picked up. The Workspace attribute
-- OilPaused tells every client (the dev panel shows it).
function OilService.setPaused(value: boolean)
	paused = value
	workspace:SetAttribute("OilPaused", value)
end

function OilService.isPaused(): boolean
	return paused
end

function OilService.Init(_self: any)
	local existing = workspace:FindFirstChild("Oil")
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = "Oil"
		folder.Parent = workspace
	end
	-- Barrels already in the place (e.g. left from an edit) are not tracked: clear them.
	for _, barrel in CollectionService:GetTagged("OilBarrel") do
		barrel:Destroy()
	end
end

function OilService.Start(_self: any)
	local sinceSpawn = 0
	local sinceTick = 0
	local warmingUp = true
	-- If spots can't be found (no ground yet), the first fill gives up and the normal rounds take over.
	local warmupFrames = math.ceil(Config.Oil.InitialBarrels / Config.Oil.WarmupPerFrame) * WARMUP_RETRIES
	RunService.Heartbeat:Connect(function(dt: number)
		sinceTick += dt
		if sinceTick >= Config.Oil.Tick then
			sinceTick = 0
			pickups()
		end
		if paused then
			return
		end
		if warmingUp then
			-- The first fill: a few barrels per frame until InitialBarrels are out.
			warmupFrames -= 1
			local cars = carPositions()
			for _ = 1, Config.Oil.WarmupPerFrame do
				if count() >= Config.Oil.InitialBarrels then
					break
				end
				spawnBarrel(cars)
			end
			if count() >= Config.Oil.InitialBarrels or warmupFrames <= 0 then
				warmingUp = false
			end
			return
		end
		sinceSpawn += dt
		if sinceSpawn >= Config.Oil.SpawnEvery then
			sinceSpawn = 0
			local cars = carPositions()
			for _ = 1, FuelRules.spawnCount(prune(), Config.Oil.MaxBarrels, Config.Oil.SpawnBurst) do
				spawnBarrel(cars)
			end
		end
	end)
end

return OilService
