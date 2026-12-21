--!strict
--[[
	Damage fx (bible §5.5, Controllers/CrashController): the smoke and flames of a damaged car. The client copies the
	Attachment "Engine" onto the car's chassis, up by the hood, and sets how strong each emitter is from the car's health
	(Shared/WreckRules.damageFx, Config.Damage.Smoke): nothing above half health, smoke below, flames in the last quarter.
	Everything starts off.
]]
local P = require("./Particles")

local DamageFx = {}

function DamageFx.build(): any
	local holder = P.holder("DamageFx")
	local engine = P.attachment(holder, "Engine", { 0, 0, 0 })
	P.light(engine, 0, 22, { 255, 140, 50 })
	P.emitter(engine, "Smoke", {
		Texture = P.Smoke,
		Lifetime = { 1.6, 2.8 },
		Speed = { 6, 12 },
		SpreadAngle = 16,
		EmissionDirection = "Top",
		Acceleration = { 0, 6, 0 },
		Drag = 0.6,
		Size = { { 0, 2.5 }, { 1, 11 } },
		Transparency = { { 0, 0.45 }, { 0.6, 0.65 }, { 1, 1 } },
		Color = { { 0, { 170, 164, 156 } }, { 0.5, { 92, 88, 84 } }, { 1, { 44, 42, 40 } } },
		Rotation = { 0, 360 },
		RotSpeed = { -30, 30 },
	})
	P.emitter(engine, "Flames", {
		Texture = P.Fire,
		Lifetime = { 0.35, 0.7 },
		Speed = { 3, 8 },
		SpreadAngle = 18,
		EmissionDirection = "Top",
		Size = { { 0, 3 }, { 0.5, 5.5 }, { 1, 1 } },
		Transparency = { { 0, 0.15 }, { 1, 1 } },
		Color = { { 0, { 255, 215, 120 } }, { 0.5, { 240, 110, 30 } }, { 1, { 120, 30, 10 } } },
		LightEmission = 1,
		Rotation = { 0, 360 },
		RotSpeed = { -60, 60 },
	})
	return holder
end

return DamageFx
