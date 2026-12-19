--!strict
-- The Studio-only dev panel (Shared/DevRules, Config.Dev, the DevCommand remote; bible §5.6).
local fs = require("@lune/fs")
local csv = require("../../tools/csv")
local Roblox = require("../roblox")
local expect = require("../expect")

local Shared = Roblox.game.ReplicatedStorage.Shared
local Config = Roblox.require(Shared.Config)
local DevRules = Roblox.require(Shared.DevRules)
local Definitions = Roblox.require(Shared.Net.Definitions)
local Guard = Roblox.require(Shared.Net.Guard)

local rows = csv.parse(fs.readFile("src/localization/GameStrings.csv"))
local keys: { [string]: boolean } = {}
for index = 2, #rows do
	keys[rows[index][1]] = true
end

local function pack(...: any): { n: number, [number]: any }
	return table.pack(...)
end

local zones = DevRules.zones(Config.World.Map)

return {
	["anyone may use the dev tools in a Studio playtest, only listed UserIds in a live server"] = function()
		expect.equal(DevRules.allowed(5, true, true, {}), true, "Studio, allowed in Studio")
		expect.equal(DevRules.allowed(5, true, false, {}), false, "Studio, switched off, not listed")
		expect.equal(DevRules.allowed(5, true, false, { 5 }), true, "Studio, switched off, listed")
		expect.equal(DevRules.allowed(5, false, true, {}), false, "live server, not listed")
		expect.equal(DevRules.allowed(5, false, true, { 4, 5 }), true, "live server, listed")
		expect.equal(DevRules.allowed(6, false, true, { 4, 5 }), false, "live server, someone else")
	end,
	["the shipped game keeps the dev tools Studio-only until the owner lists a UserId"] = function()
		expect.equal(Config.Dev.AllowInStudio, true, "Studio playtests")
		expect.equal(#Config.Dev.AllowedUserIds, 0, "no live-server UserIds yet")
		expect.equal(DevRules.allowed(1, false, Config.Dev.AllowInStudio, Config.Dev.AllowedUserIds), false)
	end,
	["zones run from the center out to each ring with no gaps"] = function()
		local map = Config.World.Map
		expect.equal(#zones, #map.Zones + 1, "the center plus every ring")
		expect.equal(zones[1].Id, DevRules.Center, "center first")
		expect.equal(zones[1].Inner, 0, "center starts in the middle")
		expect.equal(zones[1].Outer, map.CenterHalfSize, "center ends at its half size")
		for index = 2, #zones do
			expect.equal(zones[index].Id, map.Zones[index - 1].Id, "ring order")
			expect.equal(zones[index].Inner, zones[index - 1].Outer, `{zones[index].Id} starts where the last ends`)
			expect.truthy(zones[index].Outer > zones[index].Inner, `{zones[index].Id} has width`)
		end
		expect.truthy(zones[#zones].Outer <= map.Size / 2, "the last ring is inside the map")
	end,
	["findZone finds a zone by id and nothing else"] = function()
		local badlands = DevRules.findZone(zones, "Badlands")
		expect.truthy(badlands ~= nil and badlands.Id == "Badlands", "Badlands")
		expect.equal(DevRules.findZone(zones, "Center") ~= nil, true, "Center")
		expect.equal(DevRules.findZone(zones, "Atlantis"), nil, "unknown id")
		expect.equal(DevRules.findZone(zones, ""), nil, "empty id")
	end,
	["a teleport point is always inside its zone and short of the map border"] = function()
		local limit = Config.World.Map.Size / 2 - Config.Dev.TeleportMargin
		for _, zone in zones do
			local outer = math.min(zone.Outer, limit)
			local inner = math.min(zone.Inner, outer)
			for d = 0, 10 do
				for a = 0, 40 do
					local x, z = DevRules.zonePoint(zone, limit, d / 10, a / 40)
					local distance = math.max(math.abs(x), math.abs(z))
					expect.truthy(distance >= inner - 1e-6, `{zone.Id} d={d} a={a}: {distance} is inside {inner}`)
					expect.truthy(distance <= outer + 1e-6, `{zone.Id} d={d} a={a}: {distance} is outside {outer}`)
				end
			end
		end
	end,
	["the farthest zone is cut short of the edge cliffs, the others are not"] = function()
		local limit = Config.World.Map.Size / 2 - Config.Dev.TeleportMargin
		local last = zones[#zones]
		expect.truthy(limit < last.Outer, "the margin cuts the last ring")
		local x, z = DevRules.zonePoint(last, limit, 1, 0)
		expect.equal(math.max(math.abs(x), math.abs(z)), limit, "the farthest point stops at the limit")
		local mesa = DevRules.findZone(zones, "MesaFlats")
		expect.truthy(mesa ~= nil and mesa.Outer <= limit, "the middle rings are untouched")
	end,
	["a zone point at distance 0 and 1 hits the zone's inner and outer edge"] = function()
		local zone = DevRules.findZone(zones, "MesaFlats") :: DevRules.Zone
		local nx, nz = DevRules.zonePoint(zone, 10000, 0, 0.3)
		expect.equal(math.floor(math.max(math.abs(nx), math.abs(nz)) + 0.5), zone.Inner, "inner edge")
		local fx, fz = DevRules.zonePoint(zone, 10000, 1, 0.3)
		expect.equal(math.floor(math.max(math.abs(fx), math.abs(fz)) + 0.5), zone.Outer, "outer edge")
	end,
	["every panel command is a real command and each button has its string"] = function()
		local shown: { [string]: boolean } = {}
		for _, section in Config.Dev.Panel do
			expect.truthy(keys[`Dev.Section.{section.Section}`], `Dev.Section.{section.Section}`)
			expect.truthy(#section.Commands > 0, `{section.Section} has buttons`)
			for _, command in section.Commands do
				expect.truthy(Config.Dev.Commands[command], `{command} is a Config.Dev.Commands entry`)
				expect.equal(shown[command], nil, `{command} appears once`)
				shown[command] = true
				expect.truthy(keys[`Dev.{command}`], `Dev.{command}`)
			end
		end
		for command in Config.Dev.Commands do
			expect.truthy(shown[command] or command == "Teleport", `{command} has a button`)
		end
		expect.equal(Config.Dev.Commands.Teleport, true, "Teleport is a command (one button per zone)")
		expect.truthy(keys["Dev.Section.Teleport"], "Dev.Section.Teleport")
		for _, zone in zones do
			expect.truthy(keys[`Zone.{zone.Id}`], `Zone.{zone.Id}`)
		end
		for _, key in
			{ "Menu.Dev", "Dev.Title", "Dev.On", "Dev.Off", "Dev.Done", "Dev.Teleported", "Dev.NoCar", "Dev.NoSpot" }
		do
			expect.truthy(keys[key], key)
		end
	end,
	["dev numbers are sane"] = function()
		expect.truthy(Config.Dev.DamageAmount > 0, "DamageAmount")
		expect.truthy(
			Config.Dev.DamageAmount < Config.Damage.MaxHit,
			"a dev hit is no bigger than the biggest real one"
		)
		expect.truthy(
			Config.Dev.DropDistance > Config.Oil.PickupRadius,
			"a dropped barrel is not picked up on the spot"
		)
		expect.truthy(Config.Dev.TeleportTries >= 1, "TeleportTries")
		expect.equal(#Config.Dev.TeleportRoom, 3, "TeleportRoom is width, height, length")
		for _, size in Config.Dev.TeleportRoom do
			expect.truthy(size > 0, "TeleportRoom")
		end
		-- The room has to fit every car (its width is the first number; Config.Cars cars are at most this wide).
		expect.truthy(
			Config.Dev.TeleportMargin >= 0 and Config.Dev.TeleportMargin < Config.World.Map.Size / 2,
			"margin"
		)
	end,
	["the DevCommand remote takes a known command and an optional short target only"] = function()
		local definition = Definitions.DevCommand
		expect.equal(definition.Direction, "ToServer", "client to server")
		local args = definition.Args :: { Guard.Check }
		expect.equal(Guard.args(args, pack("FuelFull")), true, "a command")
		expect.equal(Guard.args(args, pack("Teleport", "Badlands")), true, "a command with a zone")
		expect.equal(Guard.args(args, pack("Teleport", string.rep("a", 25))), false, "a long target")
		expect.equal(Guard.args(args, pack("Teleport", 5)), false, "a numeric target")
		expect.equal(Guard.args(args, pack("GiveMeRobux")), false, "an unknown command")
		expect.equal(Guard.args(args, pack("__index")), false, "a metatable key")
		expect.equal(Guard.args(args, pack()), false, "no command")
		expect.equal(Guard.args(args, pack("Wreck", nil, "extra")), false, "too many arguments")
	end,
}
