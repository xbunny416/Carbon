--!strict
--[[
	Particles — small helpers for the particle effect templates in assets/vfx. Every emitter gets one of the engine's
	own fire / smoke / explosion textures (never the default white sparkle) and is described with plain tables:
	ranges as { min, max }, sequences as { { time, value }, ... } (first time 0, last 1), colours as 0..255 triples.
]]
local roblox = require("@lune/roblox")

local Particles = {}

Particles.Fire = "rbxasset://textures/particles/fire_main.dds"
Particles.Smoke = "rbxasset://textures/particles/smoke_main.dds"
Particles.Explosion = "rbxasset://textures/particles/explosion01_main.dds"

local function range(values: { number }): any
	return roblox.NumberRange.new(values[1], values[2] or values[1])
end

local function numbers(points: { { number } }): any
	local keys = {}
	for _, point in points do
		table.insert(keys, roblox.NumberSequenceKeypoint.new(point[1], point[2], 0))
	end
	return roblox.NumberSequence.new(keys)
end

local function colors(points: { { any } }): any
	local keys = {}
	for _, point in points do
		local rgb = point[2]
		table.insert(keys, roblox.ColorSequenceKeypoint.new(point[1], roblox.Color3.fromRGB(rgb[1], rgb[2], rgb[3])))
	end
	return roblox.ColorSequence.new(keys)
end

-- An invisible anchored part that holds an effect's attachments, lights and emitters.
function Particles.holder(name: string): any
	local part = roblox.Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = roblox.Vector3.new(1, 1, 1)
	return part
end

function Particles.attachment(parent: any, name: string, offset: { number }): any
	local attachment = roblox.Instance.new("Attachment")
	attachment.Name = name
	attachment.Position = roblox.Vector3.new(offset[1], offset[2], offset[3])
	attachment.Parent = parent
	return attachment
end

--[[
	A ParticleEmitter in `parent` from a description. Keys: Texture, Lifetime, Speed, Rotation, RotSpeed (ranges), Size,
	Transparency, Squash (sequences), Color (colour sequence), SpreadAngle (degrees), Acceleration ({ x, y, z }),
	Drag, LightEmission, LightInfluence, ZOffset, Rate, Enabled (numbers / booleans), Orientation, Shape,
	ShapeInOut, ShapeStyle, EmissionDirection (names of the Enum items). `Count` is how many particles one burst
	emits, `Repeats` how many bursts there are (default 1) and `Interval` the seconds between them: all three are kept
	as attributes for the client to read.
]]
function Particles.emitter(parent: any, name: string, spec: { [string]: any }): any
	local emitter = roblox.Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.LightInfluence = 0
	for key, value in spec do
		if key == "Count" or key == "Repeats" or key == "Interval" then
			emitter:SetAttribute(key, value)
		elseif key == "Lifetime" or key == "Speed" or key == "Rotation" or key == "RotSpeed" then
			(emitter :: any)[key] = range(value)
		elseif key == "Size" or key == "Transparency" or key == "Squash" then
			(emitter :: any)[key] = numbers(value)
		elseif key == "Color" then
			emitter.Color = colors(value)
		elseif key == "SpreadAngle" then
			emitter.SpreadAngle = roblox.Vector2.new(value, value)
		elseif key == "Acceleration" then
			emitter.Acceleration = roblox.Vector3.new(value[1], value[2], value[3])
		elseif key == "Orientation" then
			emitter.Orientation = roblox.Enum.ParticleOrientation[value]
		elseif key == "Shape" then
			emitter.Shape = roblox.Enum.ParticleEmitterShape[value]
		elseif key == "ShapeInOut" then
			emitter.ShapeInOut = roblox.Enum.ParticleEmitterShapeInOut[value]
		elseif key == "ShapeStyle" then
			emitter.ShapeStyle = roblox.Enum.ParticleEmitterShapeStyle[value]
		elseif key == "EmissionDirection" then
			emitter.EmissionDirection = roblox.Enum.NormalId[value]
		else
			(emitter :: any)[key] = value
		end
	end
	emitter.Parent = parent
	return emitter
end

-- A point light (no shadows) in `parent`, orange by default.
function Particles.light(parent: any, brightness: number, reach: number, rgb: { number }): any
	local light = roblox.Instance.new("PointLight")
	light.Name = "Light"
	light.Brightness = brightness
	light.Range = reach
	light.Shadows = false
	light.Color = roblox.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	light.Parent = parent
	return light
end

return Particles
