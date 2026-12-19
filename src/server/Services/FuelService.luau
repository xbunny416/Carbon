--!strict
--[[
	FuelService — every car's tank (bible §5.3; numbers in Config.Fuel). Every Config.Fuel.Tick seconds, for each
	car (Services/CarService):
	  - while its owner drives it, burns fuel by the distance the chassis really moved (capped at MaxCountedSpeed,
	    so a flip or a teleport doesn't drain the tank);
	  - when the tank runs dry, stalls the car (CarService.setStalled: the server takes its physics), and starts it
	    again as soon as it has fuel (an oil barrel, Services/OilService).
	The tank is the car's Fuel attribute (FuelMax = full), so every client can read it.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local FuelRules = require(Shared:WaitForChild("FuelRules"))
local Net = require(Shared:WaitForChild("Net"))

local CarService = require(script.Parent:WaitForChild("CarService"))

local FuelService = {}

local last: { [Model]: Vector3 } = {}

local function number(instance: Instance, name: string, default: number): number
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function update(player: Player, car: Model, dt: number)
	local chassis = car.PrimaryPart
	if not chassis then
		return
	end
	local fuel = number(car, "Fuel", 0)
	local max = number(car, "FuelMax", fuel)
	local position = chassis.Position
	local previous = last[car] or position
	last[car] = position
	local stalled = car:GetAttribute("Stalled") == true
	local before = fuel

	if not stalled and CarService.isDriving(player) then
		local id = car:GetAttribute("CarId")
		local stats = if type(id) == "string" then Config.Cars.Models[id] else nil
		local boosting = car:GetAttribute("Boosting") == true
		local speedScale = if boosting and stats then stats.BoostSpeedMultiplier else 1
		local burnScale = if boosting then Config.Fuel.BoostBurnMultiplier else 1
		local moved = Vector3.new(position.X - previous.X, 0, position.Z - previous.Z).Magnitude
		local counted = FuelRules.countedDistance(moved, dt, Config.Fuel.MaxCountedSpeed * speedScale)
		fuel = FuelRules.burn(fuel, counted, Config.Fuel.BurnPerStud * burnScale)
	end
	if fuel <= 0 and not stalled then
		CarService.setStalled(player, car, true)
		Net.fireClient("Notify", player, "Fuel.Stalled")
	elseif fuel > 0 and stalled then
		CarService.setStalled(player, car, false)
	end
	if FuelRules.crossedLow(before, fuel, max, Config.Fuel.LowFraction) then
		Net.fireClient("Notify", player, "Fuel.Low")
	end
	if fuel ~= before then
		car:SetAttribute("Fuel", fuel)
	end
end

function FuelService.Start(_self: any)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < Config.Fuel.Tick then
			return
		end
		local step = elapsed
		elapsed = 0
		for car in last do
			if car.Parent == nil then
				last[car] = nil
			end
		end
		for player, car in CarService.all() do
			update(player, car, step)
		end
	end)
end

return FuelService
