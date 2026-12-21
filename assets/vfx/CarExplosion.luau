--!strict
--[[
	Car explosion (bible §5.5, played by Controllers/WreckController when a car is wrecked): a real particle effect,
	built from the engine's own fire / smoke / explosion textures (assets/vfx/Particles) — a fireball and a hot core
	that flash and roll out, a dust ring along the ground, a rising column of black smoke, and streaks of embers that
	fall under gravity — with a flash of light on the PointLight "Light".
	The client clones it, calls :Emit(Count) on every emitter (Count is an attribute), fades the light and removes it.
	The holder is anchored and non-colliding; it sits at the middle of the wreck.
]]
local P = require("./Particles")

local CarExplosion = {}

local FIRE_COLORS =
	{ { 0, { 255, 232, 160 } }, { 0.3, { 255, 140, 40 } }, { 0.7, { 190, 50, 15 } }, { 1, { 60, 25, 15 } } }

function CarExplosion.build(): any
	local holder = P.holder("CarExplosion")
	local blast = P.attachment(holder, "Blast", { 0, 0, 0 })
	P.light(blast, 4, 55, { 255, 170, 90 })

	P.emitter(blast, "Fireball", {
		Texture = P.Fire,
		Count = 32,
		Lifetime = { 0.9, 1.7 },
		Speed = { 26, 62 },
		SpreadAngle = 180,
		Drag = 3,
		Size = { { 0, 10 }, { 0.3, 26 }, { 1, 40 } },
		Transparency = { { 0, 0 }, { 0.55, 0.2 }, { 1, 1 } },
		Color = FIRE_COLORS,
		LightEmission = 1,
		Rotation = { 0, 360 },
		RotSpeed = { -120, 120 },
	})
	P.emitter(blast, "Core", {
		Texture = P.Explosion,
		Count = 10,
		Lifetime = { 0.35, 0.7 },
		Speed = { 4, 22 },
		SpreadAngle = 180,
		Size = { { 0, 22 }, { 1, 54 } },
		Transparency = { { 0, 0 }, { 0.5, 0.15 }, { 1, 1 } },
		Color = { { 0, { 255, 250, 225 } }, { 1, { 255, 150, 60 } } },
		LightEmission = 1,
		Rotation = { 0, 360 },
	})
	P.emitter(blast, "Smoke", {
		Texture = P.Smoke,
		Count = 7,
		Repeats = 7,
		Interval = 0.2,
		Lifetime = { 3.5, 6 },
		Speed = { 10, 26 },
		SpreadAngle = 30,
		EmissionDirection = "Top",
		Acceleration = { 0, 9, 0 },
		Drag = 1.6,
		Size = { { 0, 8 }, { 0.35, 22 }, { 1, 38 } },
		Transparency = { { 0, 0.5 }, { 0.5, 0.65 }, { 1, 1 } },
		Color = { { 0, { 118, 104, 90 } }, { 0.4, { 72, 67, 62 } }, { 1, { 42, 40, 38 } } },
		Rotation = { 0, 360 },
		RotSpeed = { -35, 35 },
	})
	-- Lighter, smaller puffs among the dark plume, so it billows instead of being one black column.
	P.emitter(blast, "Puffs", {
		Texture = P.Smoke,
		Count = 5,
		Repeats = 7,
		Interval = 0.22,
		Lifetime = { 2.5, 4.5 },
		Speed = { 14, 36 },
		SpreadAngle = 55,
		EmissionDirection = "Top",
		Acceleration = { 0, 6, 0 },
		Drag = 1.8,
		Size = { { 0, 5 }, { 0.4, 13 }, { 1, 24 } },
		Transparency = { { 0, 0.55 }, { 0.5, 0.72 }, { 1, 1 } },
		Color = { { 0, { 170, 150, 128 } }, { 1, { 96, 88, 80 } } },
		Rotation = { 0, 360 },
		RotSpeed = { -50, 50 },
	})
	-- The shock ring: dust thrown out sideways along the ground.
	local ground = P.attachment(holder, "Ground", { 0, -1.5, 0 })
	P.emitter(ground, "Dust", {
		Texture = P.Smoke,
		Count = 22,
		Lifetime = { 1, 1.8 },
		Speed = { 45, 85 },
		Shape = "Disc",
		ShapeInOut = "Outward",
		ShapeStyle = "Surface",
		EmissionDirection = "Top",
		SpreadAngle = 4,
		Drag = 3.5,
		Size = { { 0, 5 }, { 1, 16 } },
		Transparency = { { 0, 0.5 }, { 1, 1 } },
		Color = { { 0, { 214, 190, 150 } }, { 1, { 170, 148, 112 } } },
		Rotation = { 0, 360 },
		RotSpeed = { -40, 40 },
	})
	-- Embers: hot streaks that arc out and fall.
	P.emitter(blast, "Embers", {
		Texture = P.Smoke,
		Count = 70,
		Lifetime = { 1, 2.4 },
		Speed = { 55, 130 },
		SpreadAngle = 80,
		EmissionDirection = "Top",
		Acceleration = { 0, -150, 0 },
		Orientation = "VelocityParallel",
		Size = { { 0, 1.4 }, { 1, 0.3 } },
		Squash = { { 0, -2 }, { 1, -2 } },
		Transparency = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } },
		Color = { { 0, { 255, 235, 170 } }, { 1, { 255, 90, 20 } } },
		LightEmission = 1,
	})
	return holder
end

return CarExplosion
