--!strict
--[[
	Dune Buggy — a light, quick open-frame desert buggy (bible §5.2), in the blocky-parts look
	(.claude/skills/roblox-blocky-parts-style): a flat floor pan, a short orange nose, a full roll cage, two bucket
	seats, a rear engine with twin tailpipes, a mudguard over every wheel and a flag on a whip antenna. The wheels are
	outside the frame (open wheel), so nothing hides the suspension. Front = -Z; seat top is 4.4 studs under the top
	of the cage (the same head room as the pickup's cab).
]]
local CarKit = require("./CarKit")
local CarParts = require("./CarParts")

local FRONT, REAR = -6.4, 5.9
local WHEEL_Z = 4.6 -- axle distance from the middle (CarKit Base)
local TRACK = 3.5
local CAGE_TOP = 7.7
local CAGE_FRONT, CAGE_REAR = -2.2, 2.9
local CAGE_X = 2.1
local TUBE = 0.3

local function body(F: any)
	local P = CarParts.new(F)
	local box, bar = P.box, P.bar
	local paint = "Orange"
	local steel = { Material = "Metal", CanCollide = false }
	local nocollide = { CanCollide = false }

	-- Floor pan and a steel skid plate under the nose.
	box("Floor", { -2.2, 2.0, FRONT + 0.6 }, { 2.2, 2.5, REAR - 0.5 }, "MetalDark", { Material = "DiamondPlate" })
	box("SkidPlate", { -1.6, 1.85, FRONT + 0.2 }, { 1.6, 2.05, -3.0 }, "MetalDark", steel)

	-- Nose: stepped orange bonnet, bumper, grille and the two headlights.
	box("Nose", { -1.9, 2.5, FRONT }, { 1.9, 3.3, -3.4 }, paint)
	box("Bonnet", { -1.7, 3.3, FRONT + 0.8 }, { 1.7, 3.7, -3.0 }, paint)
	box("FrontBumper", { -2.3, 2.3, FRONT - 0.5 }, { 2.3, 2.9, FRONT }, "MetalDark", { Material = "Metal" })
	box("Grille", { -1.2, 2.7, FRONT - 0.06 }, { 1.2, 3.2, FRONT }, "Black", nocollide)
	for _, side in { -1, 1 } do
		P.headlight({ side * 1.25, 3.0, FRONT - 0.12 }, { side * 1.85, 3.5, FRONT })
	end

	-- Dash, steering column support and two bucket seats (the VehicleSeat itself is the driver's).
	box("Dash", { -2.0, 3.5, -2.3 }, { 2.0, 4.3, -1.5 }, "BedLiner", nocollide)
	box("DashGauges", { -1.4, 4.3, -2.2 }, { -0.4, 4.55, -1.8 }, "TailLight", nocollide)
	for _, side in { -1, 1 } do
		local x0, x1 = if side < 0 then -1.9 else 0.1, if side < 0 then -0.1 else 1.9
		box("SeatBase", { x0, 2.5, -0.7 }, { x1, 2.7, 1.3 }, "BedLiner", nocollide)
		box("SeatBack", { x0, 3.25, 1.3 }, { x1, 5.2, 1.7 }, "BedLiner", nocollide)
		box("Headrest", { x0 + 0.3, 5.2, 1.3 }, { x1 - 0.3, 5.9, 1.65 }, "BedLiner", nocollide)
	end
	-- (The passenger bucket has a cushion where the driver's VehicleSeat sits.)
	box("PassengerCushion", { 0.1, 2.7, -0.7 }, { 1.9, 3.25, 1.3 }, "BedLiner", nocollide)

	-- Roll cage: four posts, a top frame, door bars and a roof cross bar.
	for _, side in { -1, 1 } do
		for _, z in { CAGE_FRONT, CAGE_REAR } do
			bar("CagePost", { side * CAGE_X, 2.5, z }, { side * CAGE_X, CAGE_TOP, z }, TUBE, "MetalDark")
		end
		bar(
			"CageSideTop",
			{ side * CAGE_X, CAGE_TOP, CAGE_FRONT },
			{ side * CAGE_X, CAGE_TOP, CAGE_REAR },
			TUBE,
			"MetalDark"
		)
		bar("DoorBarHigh", { side * CAGE_X, 5.0, CAGE_FRONT }, { side * CAGE_X, 5.0, CAGE_REAR }, TUBE, "MetalDark")
		bar("DoorBarLow", { side * CAGE_X, 3.6, CAGE_FRONT }, { side * CAGE_X, 3.6, CAGE_REAR }, TUBE, "MetalDark")
	end
	for _, z in { CAGE_FRONT, 0.35, CAGE_REAR } do
		bar("CageCross", { -CAGE_X, CAGE_TOP, z }, { CAGE_X, CAGE_TOP, z }, TUBE, "MetalDark")
	end
	bar("CageRearBrace", { -CAGE_X, 5.0, CAGE_REAR }, { CAGE_X, 5.0, CAGE_REAR }, TUBE, "MetalDark")
	-- Roof light bar.
	box("LightBar", { -1.6, CAGE_TOP + 0.3, CAGE_FRONT - 0.3 }, { 1.6, CAGE_TOP + 0.7, CAGE_FRONT }, "MetalDark", steel)
	for _, x in { -1.2, -0.4, 0.4, 1.2 } do
		box(
			"LightBarLamp",
			{ x - 0.25, CAGE_TOP + 0.35, CAGE_FRONT - 0.36 },
			{ x + 0.25, CAGE_TOP + 0.65, CAGE_FRONT - 0.3 },
			"HeadLight",
			nocollide
		)
	end

	-- Rear engine, air intake, twin tailpipes, bumper, tail and reverse lights.
	box("Engine", { -1.6, 2.5, 3.5 }, { 1.6, 4.4, REAR - 0.7 }, "MetalDark", { Material = "Metal" })
	box("EngineCover", { -1.4, 4.4, 3.8 }, { 1.4, 4.7, REAR - 0.9 }, paint)
	box("AirIntake", { -0.35, 4.7, 4.2 }, { 0.35, 5.4, 4.8 }, "MetalDark", steel)
	P.exhaust(-0.9, 3.0, REAR - 0.4)
	P.exhaust(0.9, 3.0, REAR - 0.4)
	box("RearBumper", { -2.3, 2.3, REAR - 0.3 }, { 2.3, 2.9, REAR + 0.2 }, "MetalDark", { Material = "Metal" })
	for _, side in { -1, 1 } do
		P.taillight({ side * 1.5, 3.3, REAR + 0.2 }, { side * 2.1, 3.8, REAR + 0.32 })
		P.reverseLight({ side * 1.5, 2.95, REAR + 0.2 }, { side * 2.1, 3.2, REAR + 0.3 })
	end

	-- A mudguard over every wheel (high enough to clear the suspension travel) with a strut down to the frame.
	for _, side in { -1, 1 } do
		for _, z in { -WHEEL_Z, WHEEL_Z } do
			box(
				"Mudguard",
				{ side * (TRACK - 1.0), 4.4, z - 2.0 },
				{ side * (TRACK + 1.0), 4.6, z + 2.0 },
				paint,
				nocollide
			)
			bar("MudguardStrut", { side * 2.3, 2.5, z }, { side * 2.3, 4.5, z }, 0.22, "MetalDark")
		end
	end

	-- Whip antenna with a flag, so it can be spotted over the dunes.
	bar("Antenna", { 1.7, 2.9, REAR - 1.2 }, { 1.7, 10.5, REAR - 1.2 }, 0.12, "MetalDark")
	box("Flag", { 1.62, 9.1, REAR - 1.2 }, { 1.78, 10.3, REAR + 0.4 }, "Orange", nocollide)
end

return {
	-- `stats` is the car's Config.Cars.Models entry (tire grip lives there).
	build = function(prompts: any, stats: any): any
		return CarKit.build({
			Name = "DesertBuggy",
			WheelRadius = 1.7,
			WheelWidth = 1.6,
			Track = TRACK,
			Base = WHEEL_Z,
			Chassis = { 3.0, 0.8, 11.0 },
			Seat = { -0.9, 2.95, 0.3 },
			Prompt = { -3.0, 4.0, 0.3 },
			FrontTireFriction = stats.FrontTireFriction,
			RearTireFriction = stats.RearTireFriction,
			SteeringWheel = {
				Position = { -0.9, 4.65, -0.85 },
				Tilt = 20,
				Radius = 0.6,
			},
			Body = body,
		}, prompts)
	end,
}
