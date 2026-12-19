--!strict
--[[
	Heavy Hauler — a slow, tough desert flatbed truck with a huge tank (bible §5.2), in the blocky-parts look
	(.claude/skills/roblox-blocky-parts-style): a long rust-brown hood with a bull bar, a tall glassed cab, vertical
	exhaust stacks, a wooden-floored flatbed with rails, drums and a crate, and a big mudguard over every wheel.
	Front = -Z. Seat top is 4.4 studs under the cab roof (the same head room as the pickup's cab); the belt line of the
	solid cab body sits 1.4 above the seat top, like the pickup's.
]]
local CarKit = require("./CarKit")
local CarParts = require("./CarParts")

local FRONT, REAR = -11.2, 11.4
local WHEEL_Z = 7.4 -- axle distance from the middle (CarKit Base)
local TRACK = 4.3
local CAB_FRONT, CAB_BACK = -6.4, -0.6
local BELT = 7.0
local ROOF = 10.0

local function body(F: any)
	local P = CarParts.new(F)
	local box, bar = P.box, P.bar
	local paint = "Rust"
	local steel = { Material = "Metal", CanCollide = false }
	local nocollide = { CanCollide = false }

	-- Underbody: skid plate and fuel tanks hanging between the axles.
	box("SkidPlate", { -2.2, 2.2, FRONT + 0.4 }, { 2.2, 2.4, -7.0 }, "MetalDark", steel)
	for _, side in { -1, 1 } do
		box("FuelTank", { side * 2.0 - 0.9, 2.3, 1.5 }, { side * 2.0 + 0.9, 3.3, 5.5 }, "MetalDark", steel)
	end

	-- Hood, grille, bull bar and headlights.
	box("Hood", { -2.7, 3.4, FRONT }, { 2.7, 6.2, CAB_FRONT }, paint)
	box("HoodTop", { -2.4, 6.2, FRONT + 0.6 }, { 2.4, 6.6, CAB_FRONT + 0.2 }, "MetalDark", { Material = "Metal" })
	box("Grille", { -2.4, 3.8, FRONT - 0.15 }, { 2.4, 6.0, FRONT }, "Black", nocollide)
	for _, y in { 4.3, 4.9, 5.5 } do
		box("GrilleSlat", { -2.3, y - 0.1, FRONT - 0.25 }, { 2.3, y + 0.1, FRONT - 0.12 }, "Chrome", steel)
	end
	box("BullBar", { -2.8, 3.0, FRONT - 0.8 }, { 2.8, 3.6, FRONT - 0.2 }, "MetalDark", { Material = "Metal" })
	for _, side in { -1, 1 } do
		bar("BullBarPost", { side * 2.2, 3.5, FRONT - 0.5 }, { side * 2.2, 6.0, FRONT - 0.5 }, 0.35, "MetalDark")
		P.headlight({ side * 1.9, 4.2, FRONT - 0.3 }, { side * 2.6, 5.1, FRONT - 0.15 })
	end
	bar("BullBarTop", { -2.2, 6.0, FRONT - 0.5 }, { 2.2, 6.0, FRONT - 0.5 }, 0.35, "MetalDark")

	-- Cab: solid body to the belt line, glass above, pillars and a roof.
	box("CabBody", { -3.1, 3.4, CAB_FRONT }, { 3.1, BELT, CAB_BACK }, paint)
	box("Windshield", { -2.7, BELT, CAB_FRONT }, { 2.7, ROOF, CAB_FRONT + 0.15 }, "Glass", {
		Material = "Glass",
		Transparency = 0.45,
		CanCollide = false,
	})
	for _, side in { -1, 1 } do
		box("SideWindow", { side * 3.0, BELT, CAB_FRONT + 0.5 }, { side * 3.12, ROOF, CAB_BACK - 0.5 }, "Glass", {
			Material = "Glass",
			Transparency = 0.45,
			CanCollide = false,
		})
		for _, z in { CAB_FRONT, CAB_BACK } do
			bar("Pillar", { side * 2.95, BELT, z }, { side * 2.95, ROOF, z }, 0.45, paint)
		end
		box(
			"Mirror",
			{ side * 3.4, BELT + 0.7, CAB_FRONT + 0.8 },
			{ side * 3.7, BELT + 1.9, CAB_FRONT + 1.3 },
			"MetalDark",
			nocollide
		)
		bar(
			"MirrorArm",
			{ side * 3.1, BELT + 1.0, CAB_FRONT + 1.0 },
			{ side * 3.5, BELT + 1.0, CAB_FRONT + 1.0 },
			0.18,
			"MetalDark"
		)
		box("DoorHandle", { side * 3.1, BELT - 0.6, -2.0 }, { side * 3.25, BELT - 0.4, -1.2 }, "Chrome", steel)
	end
	box("Roof", { -3.1, ROOF, CAB_FRONT - 0.1 }, { 3.1, ROOF + 0.4, CAB_BACK + 0.1 }, paint)
	box("Visor", { -3.1, ROOF - 0.4, CAB_FRONT - 0.6 }, { 3.1, ROOF - 0.1, CAB_FRONT }, "MetalDark", nocollide)
	box("RoofLightBar", { -2.4, ROOF + 0.4, CAB_FRONT + 0.4 }, { 2.4, ROOF + 0.8, CAB_FRONT + 0.8 }, "MetalDark", steel)
	for _, x in { -1.8, -0.9, 0, 0.9, 1.8 } do
		box(
			"RoofLamp",
			{ x - 0.3, ROOF + 0.45, CAB_FRONT + 0.3 },
			{ x + 0.3, ROOF + 0.75, CAB_FRONT + 0.4 },
			"HeadLight",
			nocollide
		)
	end

	-- Cab interior: dash, bench seat and a seat back (the VehicleSeat itself is the driver's).
	box(
		"Dashboard",
		{ -3.0, BELT - 0.2, CAB_FRONT + 0.15 },
		{ 3.0, BELT + 0.6, CAB_FRONT + 1.2 },
		"BedLiner",
		nocollide
	)
	box(
		"DashGauges",
		{ -2.2, BELT + 0.6, CAB_FRONT + 0.4 },
		{ -1.0, BELT + 0.85, CAB_FRONT + 0.7 },
		"TailLight",
		nocollide
	)
	box("SeatBase", { -2.8, 5.0, -3.8 }, { 2.8, 5.6, -1.8 }, "BedLiner", nocollide)
	box("SeatBack", { -2.8, 5.6, -1.8 }, { 2.8, 8.6, -1.3 }, "BedLiner", nocollide)
	box("Headrest", { -2.0, 8.6, -1.8 }, { -1.2, 9.3, -1.4 }, "BedLiner", nocollide)

	-- Exhaust stacks behind the cab.
	for _, side in { -1, 1 } do
		P.exhaust(side * 3.45, 8.0, CAB_BACK + 0.9, true)
		bar("StackMount", { side * 3.3, 4.0, CAB_BACK + 0.9 }, { side * 3.3, 6.2, CAB_BACK + 0.9 }, 0.3, "MetalDark")
	end

	-- Flatbed: deck, side rails, headboard, tailgate rail, cargo drums and a wooden crate.
	box("Deck", { -3.1, 3.4, CAB_BACK + 0.2 }, { 3.1, 3.9, REAR }, "BedLiner", { Material = "DiamondPlate" })
	for _, side in { -1, 1 } do
		box("SideRail", { side * 3.1 - 0.15, 3.9, CAB_BACK + 0.2 }, { side * 3.1 + 0.15, 5.0, REAR }, paint, nocollide)
	end
	box("Headboard", { -3.1, 3.9, CAB_BACK + 0.2 }, { 3.1, 6.6, CAB_BACK + 0.8 }, paint)
	box("TailRail", { -3.1, 3.9, REAR - 0.3 }, { 3.1, 5.0, REAR }, paint, nocollide)
	for _, spot in { { -1.4, 2.5 }, { 1.4, 2.5 }, { -1.4, 5.7 }, { 1.4, 5.7 } } do
		F.column({
			Name = "CargoDrum",
			Base = { spot[1], 3.9, spot[2] },
			Height = 3.2,
			Diameter = 2.3,
			Color = "Orange",
			Material = "Metal",
			CanCollide = false,
		})
	end
	box("Crate", { -2.3, 3.9, 8.0 }, { 2.3, 6.6, 10.6 }, "Wood", { Material = "Wood", CanCollide = false })
	box("CrateBand", { -2.35, 5.0, 7.95 }, { 2.35, 5.3, 10.65 }, "WoodDark", nocollide)

	-- Rear bumper and tail lights.
	box("RearBumper", { -3.1, 2.4, REAR }, { 3.1, 3.2, REAR + 0.6 }, "MetalDark", { Material = "Metal" })
	for _, side in { -1, 1 } do
		P.taillight({ side * 2.3, 4.2, REAR + 0.05 }, { side * 2.9, 4.9, REAR + 0.2 })
		P.reverseLight({ side * 2.3, 3.5, REAR + 0.05 }, { side * 2.9, 3.9, REAR + 0.2 })
		box(
			"MudFlap",
			{ side * (TRACK - 1.2), 2.2, WHEEL_Z + 2.8 },
			{ side * (TRACK + 1.2), 4.0, WHEEL_Z + 3.0 },
			"Black",
			nocollide
		)
	end

	-- A big mudguard over every wheel (clear of the suspension travel), joined to the hood or deck.
	for _, side in { -1, 1 } do
		for _, z in { -WHEEL_Z, WHEEL_Z } do
			box(
				"Mudguard",
				{ side * (TRACK - 1.3), 6.0, z - 3.0 },
				{ side * (TRACK + 1.3), 6.3, z + 3.0 },
				paint,
				nocollide
			)
			bar("MudguardStrut", { side * 3.0, 3.4, z }, { side * 3.0, 6.1, z }, 0.35, "MetalDark")
		end
	end
end

return {
	-- `stats` is the car's Config.Cars.Models entry (tire grip lives there).
	build = function(prompts: any, stats: any): any
		return CarKit.build({
			Name = "HeavyTruck",
			WheelRadius = 2.4,
			WheelWidth = 1.9,
			Track = TRACK,
			Base = WHEEL_Z,
			Chassis = { 4.6, 1.1, 22.4 },
			Seat = { -1.6, 5.3, -2.8 },
			Prompt = { -3.9, 6.8, -2.8 },
			FrontTireFriction = stats.FrontTireFriction,
			RearTireFriction = stats.RearTireFriction,
			SteeringWheel = {
				Position = { -1.6, 7.55, -3.75 },
				Tilt = 22,
				Radius = 0.9,
			},
			Body = body,
		}, prompts)
	end,
}
