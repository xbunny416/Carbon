--!strict
--[[
	DevService — what the Studio-only dev panel does (bible §5.6; Config.Dev, rules in Shared/DevRules). Fill or empty
	your tank, repair / hurt / wreck your car, drop an oil barrel in front of you, clear all oil and pause its
	spawning, teleport to a zone of the desert.
	Nothing here trusts the client: every DevCommand is checked again (Config.Dev: anyone inside Studio, in live
	servers only the listed UserIds) and the Player attribute DevTools, which shows the panel's menu button, is set by
	this service alone. Teleport lands on open ground (no rocks or buildings, room for a car) in the chosen zone.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DevRules = require(Shared:WaitForChild("DevRules"))
local Net = require(Shared:WaitForChild("Net"))

local CarService = require(script.Parent:WaitForChild("CarService"))
local DamageService = require(script.Parent:WaitForChild("DamageService"))
local OilService = require(script.Parent:WaitForChild("OilService"))
local WreckService = require(script.Parent:WaitForChild("WreckService"))

local DevService = {}

local random = Random.new()

type Command = (player: Player, target: string?) -> ()

local function allowed(player: Player): boolean
	return DevRules.allowed(player.UserId, RunService:IsStudio(), Config.Dev.AllowInStudio, Config.Dev.AllowedUserIds)
end

local function done(player: Player, command: string)
	Net.fireClient("Notify", player, "Dev.Done", { { Key = `Dev.{command}` } })
end

-- A command on the player's car: tells them when they have none.
local function carCommand(id: string, run: (player: Player, car: Model) -> ()): Command
	return function(player: Player)
		local car = CarService.get(player)
		if not car then
			Net.fireClient("Notify", player, "Dev.NoCar")
			return
		end
		run(player, car)
		done(player, id)
	end
end

-- A random spot of `zone` where a car fits: flat desert ground with nothing solid in the way (nil if none was found).
local function openSpot(zone: DevRules.Zone, ignore: { Instance }): CFrame?
	local desert = workspace:FindFirstChild("Desert")
	local ground = desert and desert:FindFirstChild("Ground")
	if not ground then
		return nil
	end
	local map = Config.World.Map
	local origin = Vector3.new(map.Origin[1], map.Origin[2], map.Origin[3])
	local limit = map.Size / 2 - Config.Dev.TeleportMargin
	local room = Vector3.new(Config.Dev.TeleportRoom[1], Config.Dev.TeleportRoom[2], Config.Dev.TeleportRoom[3])
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	down.FilterDescendantsInstances = { ground }
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	table.insert(ignore, ground)
	overlap.FilterDescendantsInstances = ignore
	overlap.RespectCanCollide = true -- barrels and markers don't block a car
	for _ = 1, Config.Dev.TeleportTries do
		local x, z = DevRules.zonePoint(zone, limit, random:NextNumber(), random:NextNumber())
		local hit = workspace:Raycast(origin + Vector3.new(x, 300, z), Vector3.new(0, -400, 0), down)
		if hit and hit.Normal.Y > 0.85 then
			local base = CFrame.new(hit.Position) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
			-- Room for a car, from 1 stud above the ground up.
			if #workspace:GetPartBoundsInBox(base * CFrame.new(0, 1 + room.Y / 2, 0), room, overlap) == 0 then
				return base
			end
		end
	end
	return nil
end

-- Moves the player (and their car, if they have one) to open ground in a zone.
local function teleport(player: Player, zoneId: string?)
	local zone = if zoneId then DevRules.findZone(DevRules.zones(Config.World.Map), zoneId) else nil
	local character = player.Character
	if not zone or not character then
		return
	end
	local car = CarService.get(player)
	local ignore: { Instance } = { character }
	if car then
		table.insert(ignore, car)
	end
	local spot = openSpot(zone, ignore)
	if not spot then
		Net.fireClient("Notify", player, "Dev.NoSpot")
		return
	end
	if car then
		CarService.place(car, spot)
		DamageService.forget(car)
		if not CarService.isDriving(player) then
			-- Beside the car, inside the ground that was checked.
			character:PivotTo(spot * CFrame.new(Config.Dev.TeleportRoom[1] / 2 - 1, 4, 0))
		end
	else
		character:PivotTo(spot * CFrame.new(0, 4, 0))
	end
	Net.fireClient("Notify", player, "Dev.Teleported", { { Key = `Zone.{zone.Id}` } })
end

local function dropOil(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 0.1 then flat.Unit else -Vector3.zAxis
	if OilService.dropAt(root.Position + forward * Config.Dev.DropDistance) then
		done(player, "DropOil")
	else
		Net.fireClient("Notify", player, "Dev.NoSpot")
	end
end

-- A wreck-sized explosion in front of you: everyone sees it, and cars near it (yours too) are shoved and hurt.
local function blast(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 0.1 then flat.Unit else -Vector3.zAxis
	local at = root.Position + forward * Config.Dev.BlastDistance
	Net.fireAll("CarWrecked", at)
	WreckService.blast(at, nil)
	done(player, "Blast")
end

local commands: { [string]: Command } = {
	FuelFull = carCommand("FuelFull", function(_player: Player, car: Model)
		car:SetAttribute("Fuel", tonumber(car:GetAttribute("FuelMax")) or 0)
	end),
	FuelEmpty = carCommand("FuelEmpty", function(_player: Player, car: Model)
		car:SetAttribute("Fuel", 0) -- FuelService stalls the car on its next check
	end),
	Repair = carCommand("Repair", function(_player: Player, car: Model)
		car:SetAttribute("Health", tonumber(car:GetAttribute("HealthMax")) or 0)
	end),
	Damage = carCommand("Damage", function(player: Player, car: Model)
		DamageService.hurt(player, car, Config.Dev.DamageAmount)
	end),
	Wreck = carCommand("Wreck", function(player: Player, car: Model)
		car:SetAttribute("Health", 0)
		CarService.wreck(player, car)
	end),
	Blast = blast,
	DropOil = dropOil,
	ClearOil = function(player: Player)
		OilService.clear()
		done(player, "ClearOil")
	end,
	OilSpawning = function(player: Player)
		local paused = not OilService.isPaused()
		OilService.setPaused(paused)
		Net.fireClient("Notify", player, "Dev.OilSpawning", { { Key = if paused then "Dev.Off" else "Dev.On" } })
	end,
	Teleport = teleport,
}

local function onCommand(player: Player, command: string, target: string?)
	if not allowed(player) then
		return
	end
	local run = commands[command]
	if run then
		run(player, target)
	end
end

local function mark(player: Player)
	player:SetAttribute("DevTools", allowed(player))
end

function DevService.Init(_self: any)
	for id in Config.Dev.Commands do
		assert(commands[id], `Config.Dev.Commands has {id} but DevService has no handler for it`)
	end
	Net.onServerEvent("DevCommand", onCommand)
end

function DevService.Start(_self: any)
	Players.PlayerAdded:Connect(mark)
	for _, player in Players:GetPlayers() do
		mark(player)
	end
end

return DevService
