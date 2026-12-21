--!strict
--[[
	Generates ReplicatedStorage.Assets (assets/Assets.luau) and the surface textures into model files Rojo syncs.
	  lune run assets/build           writes assets/generated/Assets.rbxmx and assets/generated/surfaces/*.rbxmx (commit them)
	  lune run assets/build --check   exits 1 if a committed file is out of date
	The surfaces are one MaterialVariant per Config.World.Surfaces entry, synced into MaterialService (a game script
	can't set a variant's BaseMaterial, so the place has to carry them; default.project.json maps the folder).
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Assets = require("./Assets")
local Shim = require("../tests/roblox")

local PATH = "assets/generated/Assets.rbxmx"
local SURFACES = "assets/generated/surfaces"

local check = table.find(process.args, "--check") ~= nil
local failed = false

local function write(path: string, content: string, note: string)
	if check then
		if not fs.isFile(path) or fs.readFile(path) ~= content then
			print(`Out of date (run "lune run assets/build"): {path}`)
			failed = true
		end
	else
		fs.writeFile(path, content)
		print(`wrote {path} ({note})`)
	end
end

if not check then
	fs.writeDir("assets/generated")
	fs.writeDir(SURFACES)
end

local folder = Assets.build()
write(PATH, roblox.serializeModel({ folder }, true), `{#folder:GetDescendants()} instances`)

local Config = Shim.require(Shim.game.ReplicatedStorage.Shared.Config)
local wanted: { [string]: boolean } = {}
for _, surface in Config.World.Surfaces do
	local variant = roblox.Instance.new("MaterialVariant")
	variant.Name = surface.Name
	variant.BaseMaterial = (roblox.Enum.Material :: any)[surface.Base]
	variant.ColorMap = `rbxassetid://{surface.ColorMap}`
	variant.StudsPerTile = surface.StudsPerTile
	wanted[`{surface.Name}.rbxmx`] = true
	write(
		`{SURFACES}/{surface.Name}.rbxmx`,
		roblox.serializeModel({ variant }, true),
		`MaterialVariant for {surface.Base}`
	)
end
-- A surface taken out of the config must not linger in the folder.
if fs.isDir(SURFACES) then
	for _, name in fs.readDir(SURFACES) do
		if not wanted[name] then
			if check then
				print(`Out of date (not in Config.World.Surfaces): {SURFACES}/{name}`)
				failed = true
			else
				fs.removeFile(`{SURFACES}/{name}`)
				print(`removed {SURFACES}/{name}`)
			end
		end
	end
end

if failed then
	process.exit(1)
end
