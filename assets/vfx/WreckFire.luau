--!strict
--[[
	Wreck fire (bible §5.5): the flames and black smoke that burn on a wrecked car's hull and chunks. The client
	(Controllers/WreckController) clones the Attachment "Burn" onto every part tagged BurningWreck, and switches the
	emitters off after Config.Damage.Wreck.BurnLife. The holder part is only a shelf for the attachment.
]]
local P = require("./Particles")

local WreckFire = {}

function WreckFire.build(): any
	local holder = P.holder("WreckFire")
	local burn = P.attachment(holder, "Burn", { 0, 1, 0 })
	P.light(burn, 4, 34, { 255, 140, 50 })
	P.emitter(burn, "Flames", {
		Texture = P.Fire,
		Enabled = true,
		Rate = 22,
		Lifetime = { 0.5, 1 },
		Speed = { 4, 9 },
		SpreadAngle = 22,
		EmissionDirection = "Top",
		Size = { { 0, 4 }, { 0.5, 7 }, { 1, 1.5 } },
		Transparency = { { 0, 0.15 }, { 1, 1 } },
		Color = { { 0, { 255, 215, 120 } }, { 0.5, { 240, 110, 30 } }, { 1, { 120, 30, 10 } } },
		LightEmission = 1,
		Rotation = { 0, 360 },
		RotSpeed = { -60, 60 },
	})
	P.emitter(burn, "Smoke", {
		Texture = P.Smoke,
		Enabled = true,
		Rate = 9,
		Lifetime = { 3, 4.5 },
		Speed = { 8, 15 },
		SpreadAngle = 18,
		EmissionDirection = "Top",
		Acceleration = { 0, 5, 0 },
		Drag = 0.8,
		Size = { { 0, 5 }, { 1, 22 } },
		Transparency = { { 0, 0.45 }, { 0.7, 0.7 }, { 1, 1 } },
		Color = { { 0, { 62, 57, 52 } }, { 1, { 34, 32, 31 } } },
		Rotation = { 0, 360 },
		RotSpeed = { -25, 25 },
	})
	return holder
end

return WreckFire
