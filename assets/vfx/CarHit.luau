--!strict
--[[
	Car hit (bible §5.5, Controllers/CrashController): the sparks, flecks and dust puff thrown where a car took a hit and
	survived. The client clones it, calls :Emit(Count) on every emitter (Count is an attribute) and removes it.
]]
local P = require("./Particles")

local CarHit = {}

function CarHit.build(): any
	local holder = P.holder("CarHit")
	local hit = P.attachment(holder, "Hit", { 0, 0, 0 })
	-- Sparks: hot streaks that arc out and fall.
	P.emitter(hit, "Sparks", {
		Texture = P.Smoke,
		Count = 26,
		Lifetime = { 0.4, 1 },
		Speed = { 40, 110 },
		SpreadAngle = 70,
		EmissionDirection = "Top",
		Acceleration = { 0, -140, 0 },
		Orientation = "VelocityParallel",
		Size = { { 0, 1.1 }, { 1, 0.2 } },
		Squash = { { 0, -2 }, { 1, -2 } },
		Transparency = { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } },
		Color = { { 0, { 255, 238, 190 } }, { 1, { 255, 100, 25 } } },
		LightEmission = 1,
	})
	-- Flecks of paint and metal.
	P.emitter(hit, "Flecks", {
		Texture = P.Smoke,
		Count = 10,
		Lifetime = { 0.6, 1.4 },
		Speed = { 18, 52 },
		SpreadAngle = 80,
		EmissionDirection = "Top",
		Acceleration = { 0, -110, 0 },
		Size = { { 0, 0.7 }, { 1, 0.5 } },
		Transparency = { { 0, 0 }, { 1, 0.8 } },
		Color = { { 0, { 54, 46, 40 } }, { 1, { 30, 28, 26 } } },
		Rotation = { 0, 360 },
		RotSpeed = { -200, 200 },
	})
	-- A puff of dust.
	P.emitter(hit, "Dust", {
		Texture = P.Smoke,
		Count = 7,
		Lifetime = { 0.8, 1.5 },
		Speed = { 6, 16 },
		SpreadAngle = 50,
		EmissionDirection = "Top",
		Drag = 2,
		Size = { { 0, 4 }, { 1, 13 } },
		Transparency = { { 0, 0.55 }, { 1, 1 } },
		Color = { { 0, { 196, 174, 140 } }, { 1, { 150, 132, 104 } } },
		Rotation = { 0, 360 },
		RotSpeed = { -40, 40 },
	})
	return holder
end

return CarHit
