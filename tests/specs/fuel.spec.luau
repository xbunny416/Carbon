--!strict
-- Fuel and oil math (Shared/FuelRules, bible §5.3 / §5.4) and the oil barrel asset.
local Roblox = require("../roblox")
local expect = require("../expect")

local Assets = require("../../assets/Assets")

local Shared = Roblox.game.ReplicatedStorage.Shared
local Config = Roblox.require(Shared.Config)
local FuelRules = Roblox.require(Shared.FuelRules)

local fuel = Config.Fuel
local oil = Config.Oil
local tank = Config.Cars.Models[Config.Cars.Starter].Tank

local function near(a: number, b: number, label: string)
	expect.truthy(math.abs(a - b) < 1e-9, `{label}: {a} vs {b}`)
end

return {
	["a full starter tank lasts about 2,500 studs"] = function()
		near(tank / fuel.BurnPerStud, 2500, "range")
		near(FuelRules.burn(tank, 250, fuel.BurnPerStud), tank - 10, "250 studs burn 10")
		expect.equal(FuelRules.burn(5, 1000, fuel.BurnPerStud), 0, "never below empty")
	end,
	["fast jumps only count up to the speed cap"] = function()
		near(FuelRules.countedDistance(6, 0.1, fuel.MaxCountedSpeed), 6, "normal driving counts fully")
		near(FuelRules.countedDistance(500, 0.1, fuel.MaxCountedSpeed), fuel.MaxCountedSpeed * 0.1, "teleport capped")
		expect.equal(FuelRules.countedDistance(-1, 0.1, fuel.MaxCountedSpeed), 0, "no negative distance")
	end,
	["an oil barrel adds fuel up to a full tank, and a full car leaves it"] = function()
		near(FuelRules.addOil(10, tank, oil.FuelPerBarrel), 10 + oil.FuelPerBarrel, "adds a barrel")
		expect.equal(FuelRules.addOil(tank - 5, tank, oil.FuelPerBarrel), tank, "capped at full")
		expect.equal(FuelRules.canTakeOil(tank, tank), false, "full tank skips the barrel")
		expect.equal(FuelRules.canTakeOil(tank - 10, tank), true, "a part-full tank takes it")
	end,
	["the low-fuel warning fires once, when crossing the line"] = function()
		local line = tank * fuel.LowFraction
		expect.equal(FuelRules.crossedLow(line + 1, line - 1, tank, fuel.LowFraction), true)
		expect.equal(FuelRules.crossedLow(line - 1, line - 2, tank, fuel.LowFraction), false)
		expect.equal(FuelRules.crossedLow(line - 1, line + 5, tank, fuel.LowFraction), false)
	end,
	["fuel and oil numbers are sane"] = function()
		for _, group in { fuel, oil } :: { any } do
			for key, value in group do
				expect.truthy(type(value) == "number" and value > 0, key)
			end
		end
		expect.truthy(fuel.LowFraction < 1, "LowFraction")
		for id, car in Config.Cars.Models do
			expect.truthy(oil.FuelPerBarrel <= car.Tank, `a barrel is never more than a whole {id} tank`)
			expect.truthy(Config.Cars.RespawnFuel < car.Tank, `spawning {id} again is no full refill`)
			local boostStep = car.TopSpeed * car.BoostSpeedMultiplier * oil.Tick
			expect.truthy(boostStep <= oil.PickupRadius, `a boosting {id} can't skip a barrel between two checks`)
		end
		local map = Config.World.Map
		expect.truthy(oil.CenterClear >= map.CenterHalfSize, "barrels stay out of the spawn center")
		expect.truthy(oil.EdgeMargin < map.Size / 2 - oil.CenterClear, "there is room for barrels")
		expect.truthy(oil.NearMin < oil.NearMax, "the near-car ring has a width")
		expect.truthy(oil.NearCarShare <= 1, "a share is at most 1")
		expect.truthy(oil.InitialBarrels <= oil.MaxBarrels, "the first fill fits on the map")
		expect.truthy(oil.SpawnBurst <= oil.MaxBarrels, "a round fits on the map")
	end,
	["a spawn round adds up to the burst and stops at the maximum"] = function()
		expect.equal(FuelRules.spawnCount(10, 60, 3), 3, "a normal round")
		expect.equal(FuelRules.spawnCount(59, 60, 3), 1, "only what fits")
		expect.equal(FuelRules.spawnCount(60, 60, 3), 0, "full map")
		expect.equal(FuelRules.spawnCount(75, 60, 3), 0, "never negative")
	end,
	["ring spots stay inside the ring, all the way around, evenly by area"] = function()
		local min, max = oil.NearMin, oil.NearMax
		local dx, dz = FuelRules.ringOffset(min, max, 0, 0)
		near(dx, min, "inner edge, angle 0")
		near(dz, 0, "inner edge, angle 0 (z)")
		dx, dz = FuelRules.ringOffset(min, max, 0.25, 1)
		near(dx, 0, "outer edge, quarter turn (x)")
		near(dz, max, "outer edge, quarter turn (z)")
		for i = 0, 20 do
			for j = 0, 20 do
				local x, z = FuelRules.ringOffset(min, max, i / 20, j / 20)
				local distance = math.sqrt(x * x + z * z)
				expect.truthy(distance >= min - 1e-6 and distance <= max + 1e-6, `inside the ring ({i},{j})`)
			end
		end
		local middle = FuelRules.ringOffset(min, max, 0, 0.5)
		near(middle, math.sqrt((min * min + max * max) / 2), "half the area lies inside this radius")
	end,
	["the oil barrel asset floats: anchored, no collisions, with a glow"] = function()
		local barrel = Assets.build().Models:FindFirstChild("OilBarrel")
		expect.truthy(barrel ~= nil, "Models.OilBarrel")
		expect.truthy(barrel.PrimaryPart ~= nil, "PrimaryPart")
		local light = false
		for _, part in barrel:GetDescendants() do
			if part:IsA("BasePart") then
				expect.equal(part.Anchored, true, part.Name)
				expect.equal(part.CanCollide, false, part.Name)
			elseif part.ClassName == "PointLight" then
				light = true
			end
		end
		expect.truthy(light, "glow")
	end,
}
