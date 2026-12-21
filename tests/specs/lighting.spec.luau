--!strict
-- The desert's light (Config.World.Lighting, Services/LightingService).
local roblox = require("@lune/roblox")
local Roblox = require("../roblox")
local expect = require("../expect")

local Config = Roblox.require(Roblox.game.ReplicatedStorage.Shared.Config)
local lighting = Config.World.Lighting

local function checkColors(group: any, label: string)
	for key, value in group do
		if type(value) == "table" then
			expect.equal(#value, 3, `{label}.{key} is three channels`)
			for _, channel in value do
				expect.truthy(channel >= 0 and channel <= 1, `{label}.{key} channels are 0..1`)
			end
		end
	end
end

return {
	["the light is a low, warm, hazy late afternoon, not a flat bright midday"] = function()
		local p = lighting.Properties
		expect.truthy(p.ClockTime >= 15 and p.ClockTime <= 18, "the sun is low in the afternoon")
		expect.truthy(p.Brightness > 0 and p.EnvironmentDiffuseScale <= 0.7, "dark shadows, not a flat sky fill")
		expect.truthy(lighting.Atmosphere.Haze > 0 and lighting.Atmosphere.Density > 0, "there is dust in the air")
		expect.truthy(lighting.ColorCorrection.Saturation < 0, "desaturated, not candy colors")
		expect.truthy(lighting.ColorCorrection.Contrast > 0, "some contrast")
		expect.truthy(lighting.Atmosphere.Color[1] > lighting.Atmosphere.Color[3], "the haze is warm (dust), not blue")
	end,
	["every color is three channels from 0 to 1"] = function()
		for _, key in { "Properties", "Atmosphere", "ColorCorrection", "Bloom", "SunRays", "DepthOfField", "Sky" } do
			checkColors((lighting :: any)[key], key)
		end
	end,
	["every surface override names a real material and a texture, once"] = function()
		local seen: { [string]: boolean } = {}
		local names: { [string]: boolean } = {}
		for _, surface in Config.World.Surfaces do
			expect.truthy(
				pcall(function()
					return roblox.Enum.Material[surface.Base]
				end),
				`{surface.Base} is a Roblox material`
			)
			expect.equal(seen[surface.Base], nil, `{surface.Base} is overridden once`)
			expect.equal(names[surface.Name], nil, `{surface.Name} is used once`)
			seen[surface.Base] = true
			names[surface.Name] = true
			expect.truthy(
				surface.ColorMap > 0 and surface.ColorMap == math.floor(surface.ColorMap),
				`{surface.Name} colour map id`
			)
			expect.truthy(surface.StudsPerTile >= 4 and surface.StudsPerTile <= 200, `{surface.Name} tile size`)
		end
		expect.truthy(seen.Sand and seen.Ground and seen.Sandstone, "the floor, the roads and the mesas")
	end,
	["the numbers are in the ranges Roblox accepts"] = function()
		local p = lighting.Properties
		expect.truthy(p.ClockTime >= 0 and p.ClockTime <= 24, "ClockTime")
		expect.truthy(p.ShadowSoftness >= 0 and p.ShadowSoftness <= 1, "ShadowSoftness")
		expect.truthy(p.EnvironmentDiffuseScale >= 0 and p.EnvironmentDiffuseScale <= 1, "EnvironmentDiffuseScale")
		expect.truthy(p.EnvironmentSpecularScale >= 0 and p.EnvironmentSpecularScale <= 1, "EnvironmentSpecularScale")
		local a = lighting.Atmosphere
		expect.truthy(
			a.Density >= 0 and a.Density <= 1 and a.Offset >= 0 and a.Offset <= 1,
			"Atmosphere density / offset"
		)
		expect.truthy(a.Haze >= 0 and a.Haze <= 10 and a.Glare >= 0 and a.Glare <= 10, "Atmosphere haze / glare")
		expect.truthy(lighting.Bloom.Intensity >= 0 and lighting.Bloom.Size >= 0, "Bloom")
		expect.truthy(lighting.SunRays.Intensity >= 0 and lighting.SunRays.Intensity <= 1, "SunRays")
		expect.truthy(lighting.Sky.StarCount >= 0 and lighting.Sky.StarCount <= 5000, "StarCount")
		expect.equal(lighting.DepthOfField.Enabled, false, "no depth of field blur")
	end,
}
