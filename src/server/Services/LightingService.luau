--!strict
--[[
	LightingService — sets up the light of the desert from Config.World.Lighting when the server starts (owner,
	2026-12-21: realistic and gritty, not cartoon). Lighting's own properties, and one each of Atmosphere,
	ColorCorrectionEffect, BloomEffect, SunRaysEffect, DepthOfFieldEffect and Sky are set from the config; an effect
	that is missing is created, and extra copies left in the place (it had two Atmospheres and two SunRays) are removed.
	Clients get it through Lighting's normal replication.
]]
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local LightingService = {}

-- The effect classes the config describes: config key -> class name.
local EFFECTS: { [string]: string } = {
	Atmosphere = "Atmosphere",
	ColorCorrection = "ColorCorrectionEffect",
	Bloom = "BloomEffect",
	SunRays = "SunRaysEffect",
	DepthOfField = "DepthOfFieldEffect",
	Sky = "Sky",
}

-- Sets every property of `props` on `instance`; a { r, g, b } table is a Color3.
local function apply(instance: Instance, props: { [string]: any })
	for key, value in props do
		local set: any = value
		if type(value) == "table" then
			set = Color3.new(value[1], value[2], value[3])
		end
		local ok, err = pcall(function()
			(instance :: any)[key] = set
		end)
		if not ok then
			warn(`[Lighting] {instance.ClassName}.{key}: {err}`)
		end
	end
end

-- The one effect of `className` in Lighting (the first; any others are removed), created if there is none.
local function only(className: string, name: string): Instance
	local keep: Instance? = nil
	for _, child in Lighting:GetChildren() do
		if child.ClassName == className then
			if keep then
				child:Destroy()
			else
				keep = child
			end
		end
	end
	if keep then
		return keep
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created
end

function LightingService.Init(_self: any)
	local config = Config.World.Lighting
	apply(Lighting, config.Properties)
	for key, className in EFFECTS do
		local props = (config :: any)[key]
		if props then
			apply(only(className, key), props)
		end
	end
end

return LightingService
