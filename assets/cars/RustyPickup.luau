--!strict
--[[
	Rusty Pickup — rugged off-road desert pickup (bible §5.2), in the blocky-parts look
	(.claude/skills/roblox-blocky-parts-style).
	Built with sculpted open wheel wells and 3-piece fender flares around 37" off-road tires, steel skid plate,
	tubular bull bar with recovery hooks and fog lights, recessed grille with dual headlights (SpotLights), sloped
	power-bulge hood with cowl vents and wipers, cab with rock sliders, mirrors, roof light bar, full interior
	(contoured bench, headrests, gauge cluster, shifter, live Motor6D steering wheel), ribbed pickup bed with wheel
	tubs, roll bar, angled spare tire, toolbox and jerry can, multi-lens tail/reverse lights, and dual exhaust.
	Front = -Z. Faces stacked stay 0.05+ studs apart, and wedges sharing a slope sit side by side (zero flicker).
]]
local B = require("../../maps/lib/Builder")
local CarKit = require("./CarKit")

local roblox = B.roblox
local Instance = roblox.Instance
local Enum = B.Enum

local FRONT, REAR = -9.4, 9.4
local BASE = 5.9
local CAB_FRONT, CAB_BACK = -2.8, 2.2
local BELT = 5.25
local HOOD = 5.85

local function body(F: any)
	local paint = "PickupPaint"
	local paintDark = "PickupPaintDark"
	local glass = { Material = "Glass", Transparency = 0.45, CanCollide = false }
	local chrome = { Material = "Metal", CanCollide = false }
	local steel = { Material = "Metal", CanCollide = false }
	local nocollide = { CanCollide = false }

	local function box(name: string, from: { number }, to: { number }, color: string, extra: { [string]: any }?)
		local spec: { [string]: any } = { Name = name, From = from, To = to, Color = color }
		for key, value in extra or {} do
			spec[key] = value
		end
		return F.box(spec)
	end
	local function wedge(
		name: string,
		size: { number },
		position: { number },
		yaw: number?,
		color: string,
		extra: { [string]: any }?
	)
		local spec: { [string]: any } =
			{ Name = name, Shape = "Wedge", Size = size, Position = position, Yaw = yaw, Color = color }
		for key, value in extra or {} do
			spec[key] = value
		end
		return F.part(spec)
	end

	-- Undercarriage: front steel skid plate, rear differential, driveshaft, fuel tank & dual exhaust
	wedge("SkidPlate", { 3.4, 0.85, 2.1 }, { 0, 2.2, -8.75 }, 180, "MetalDark", steel)
	box("FuelTank", { -1.7, 1.8, -0.5 }, { -0.5, 2.55, 2.8 }, "MetalDark", steel)
	F.part({
		Name = "Driveshaft",
		Shape = "Cylinder",
		Size = { 5.8, 0.28, 0.28 },
		Position = { 0, 1.92, 2.8 },
		Yaw = 90,
		Color = "MetalDark",
		Material = "Metal",
		CanCollide = false,
	})
	F.part({
		Name = "DiffHousing",
		Shape = "Ball",
		Size = { 1.15, 1.15, 1.15 },
		Position = { 0, 1.85, BASE },
		Color = "MetalDark",
		Material = "Metal",
		CanCollide = false,
	})
	for _, x in { 2.05, 2.6 } do
		F.part({
			Name = "ExhaustPipe",
			Shape = "Cylinder",
			Size = { 1.8, 0.36, 0.36 },
			Position = { x, 2.25, REAR - 0.5 },
			Yaw = 90,
			Color = "MetalDark",
			Material = "Metal",
			CanCollide = false,
		})
		F.part({
			Name = "ExhaustTip",
			Shape = "Cylinder",
			Size = { 0.45, 0.44, 0.44 },
			Position = { x, 2.25, REAR + 0.55 },
			Yaw = 90,
			Color = "Chrome",
			Material = "Metal",
			CanCollide = false,
		})
		F.part({
			Name = "ExhaustFlame",
			Shape = "Cylinder",
			Size = { 0.5, 0.3, 0.3 },
			Position = { x, 2.25, REAR + 0.8 },
			Yaw = 90,
			Color = "Orange",
			Transparency = 1,
			CanCollide = false,
		})
	end

	-- Inner engine bay & wheel-well liners (creates real open arches around the 4 tires)
	box("EngineBay", { -2.35, 2.65, FRONT }, { 2.35, 5.4, CAB_FRONT }, paint)
	for _, side in { -1, 1 } do
		box("FrontLiner", { side * 2.3, 2.7, -8.1 }, { side * 2.4, 4.65, -3.7 }, "BedLiner", nocollide)
		box("RearLiner", { side * 2.3, 2.7, 3.7 }, { side * 2.4, 4.65, 8.1 }, "BedLiner", nocollide)

		-- Outer front fender panels around the wheel arch
		box("FrontFenderFwd", { side * 2.35, 2.75, FRONT }, { side * 3.05, 5.4, -8.1 }, paint)
		box("FrontFenderAft", { side * 2.35, 2.65, -3.7 }, { side * 3.05, 5.4, CAB_FRONT }, paint)
		box("FrontFenderTop", { side * 2.35, 4.65, -8.1 }, { side * 3.05, 5.4, -3.7 }, paint)

		-- Outer rear bed panels around the wheel arch
		box("RearBedFwd", { side * 2.35, 2.65, CAB_BACK }, { side * 3.05, 5.95, 3.7 }, paint)
		box("RearBedAft", { side * 2.35, 2.75, 8.1 }, { side * 3.05, 5.95, REAR }, paint)
		box("RearBedTop", { side * 2.35, 4.65, 3.7 }, { side * 3.05, 5.95, 8.1 }, paint)

		-- 3-piece off-road fender arch flares (front + rear)
		for _, axleZ in { -BASE, BASE } do
			box("FlareCrown", { side * 3.05, 4.65, axleZ - 1.5 }, { side * 4.42, 5.18, axleZ + 1.5 }, paintDark)
			wedge("FlareFwd", { 1.37, 0.53, 0.95 }, { side * 3.735, 4.915, axleZ - 1.975 }, nil, paintDark)
			wedge("FlareAft", { 1.37, 0.53, 0.95 }, { side * 3.735, 4.915, axleZ + 1.975 }, 180, paintDark)
			wedge("ArchLegFwd", { 1.37, 1.35, 0.55 }, { side * 3.735, 3.975, axleZ - 2.175 }, 180, paintDark)
			wedge("ArchLegAft", { 1.37, 1.35, 0.55 }, { side * 3.735, 3.975, axleZ + 2.175 }, nil, paintDark)
		end

		-- Rubber mud flaps behind front & rear tires
		box("RearMudFlap", { side * 3.0, 1.35, BASE + 2.25 }, { side * 4.35, 3.1, BASE + 2.4 }, "Black", {
			Material = "Rubber",
			CanCollide = false,
		})
	end

	-- Sculpted hood (beveled nose, side shoulders, raised center power bulge, cowl vent & wipers)
	box("HoodSides", { -3.0, 5.4, FRONT + 0.65 }, { 3.0, HOOD - 0.1, CAB_FRONT }, paint)
	box("HoodCenter", { -1.65, HOOD - 0.1, FRONT + 0.9 }, { 1.65, HOOD + 0.22, CAB_FRONT - 0.15 }, paint)
	wedge("HoodNose", { 6.0, 0.35, 0.65 }, { 0, 5.575, FRONT + 0.325 }, nil, paint)
	wedge("HoodBulgeNose", { 3.3, 0.32, 0.55 }, { 0, HOOD + 0.06, FRONT + 0.625 }, nil, paint)
	box("CowlGrille", { -2.4, HOOD - 0.02, CAB_FRONT - 0.35 }, { 2.4, HOOD + 0.08, CAB_FRONT }, "BedLiner", nocollide)
	for _, x in { -1.35, 0.65 } do
		box(
			"Wiper",
			{ x - 0.85, HOOD + 0.15, CAB_FRONT - 0.1 },
			{ x + 0.85, HOOD + 0.25, CAB_FRONT + 0.05 },
			"Black",
			nocollide
		)
	end

	-- Recessed grille, chrome surround, dual headlights (SpotLights), turn signals & steel bull-bar bumper
	box("GrilleFrame", { -1.9, 3.25, FRONT - 0.12 }, { 1.9, 5.2, FRONT }, "Chrome", chrome)
	box("GrilleMesh", { -1.68, 3.4, FRONT - 0.2 }, { 1.68, 5.05, FRONT }, "Black", nocollide)
	for _, y in { 3.85, 4.35, 4.8 } do
		box("GrilleSlats", { -1.68, y - 0.07, FRONT - 0.27 }, { 1.68, y + 0.07, FRONT - 0.18 }, "Chrome", chrome)
	end
	box("GrilleEmblem", { -0.45, 4.1, FRONT - 0.34 }, { 0.45, 4.55, FRONT - 0.25 }, "Orange", nocollide)

	for _, side in { -1, 1 } do
		box(
			"HeadlightBezel",
			{ side * 1.95, 4.0, FRONT - 0.12 },
			{ side * 2.95, 5.05, FRONT },
			"ConcreteDark",
			nocollide
		)
		local headlight = box(
			"Headlight",
			{ side * 2.05, 4.12, FRONT - 0.22 },
			{ side * 2.85, 4.92, FRONT - 0.1 },
			"HeadLight",
			nocollide
		)
		local spot = Instance.new("SpotLight")
		spot.Name = "Beam"
		spot.Face = Enum.NormalId.Front
		spot.Color = headlight.Color
		spot.Range = 65
		spot.Angle = 55
		spot.Brightness = 1.6
		spot.Enabled = false
		spot.Parent = headlight

		box("TurnSignal", { side * 2.1, 3.5, FRONT - 0.18 }, { side * 2.95, 3.85, FRONT }, "Orange", nocollide)
		box("SideMarker", { side * 3.05, 4.2, FRONT + 0.25 }, { side * 3.13, 4.55, FRONT + 0.9 }, "Orange", nocollide)
		-- Fog lights & red tow shackles on steel bumper
		box(
			"FogLight",
			{ side * 1.75, 2.55, FRONT - 0.68 },
			{ side * 2.45, 2.98, FRONT - 0.52 },
			"HeadLight",
			nocollide
		)
		box("TowHook", { side * 1.15, 2.2, FRONT - 0.95 }, { side * 1.45, 2.52, FRONT - 0.5 }, "Red", steel)
		-- Bull bar vertical uprights
		box("BullUpright", { side * 1.55, 3.15, FRONT - 0.85 }, { side * 1.8, 4.85, FRONT - 0.58 }, "MetalDark", steel)
	end
	box("FrontBumper", { -3.25, 2.35, FRONT - 0.55 }, { 3.25, 3.18, FRONT }, "MetalDark", { Material = "Metal" })
	box("BumperCenterPad", { -1.5, 2.45, FRONT - 0.68 }, { 1.5, 3.08, FRONT - 0.5 }, "ConcreteDark", nocollide)
	box("BullTopBar", { -1.8, 4.65, FRONT - 0.88 }, { 1.8, 4.92, FRONT - 0.56 }, "MetalDark", steel)
	box("BullMidBar", { -1.65, 3.85, FRONT - 0.88 }, { 1.65, 4.08, FRONT - 0.58 }, "MetalDark", steel)

	-- Cab lower body, rock sliders, door seams, moldings, handles & twin-arm mirrors with glass
	box("CabBody", { -3.05, 2.55, CAB_FRONT }, { 3.05, BELT, CAB_BACK }, paint)
	for _, side in { -1, 1 } do
		box(
			"RockSlider",
			{ side * 3.05, 2.05, CAB_FRONT + 0.1 },
			{ side * 3.65, 2.42, CAB_BACK - 0.1 },
			"MetalDark",
			steel
		)
		for _, z in { -2.1, 1.5 } do
			box("SliderMount", { side * 2.1, 2.12, z - 0.2 }, { side * 3.1, 2.35, z + 0.2 }, "MetalDark", steel)
		end
		box(
			"BodyMolding",
			{ side * 3.05, 3.35, CAB_FRONT + 0.05 },
			{ side * 3.14, 3.65, CAB_BACK - 0.05 },
			paintDark,
			nocollide
		)
		box(
			"RockerTrim",
			{ side * 3.05, 2.55, CAB_FRONT + 0.05 },
			{ side * 3.14, 2.9, CAB_BACK - 0.05 },
			"BedLiner",
			nocollide
		)
		box(
			"DoorSeamFwd",
			{ side * 3.02, 3.7, CAB_FRONT + 0.15 },
			{ side * 3.1, BELT - 0.1, CAB_FRONT + 0.25 },
			"BedLiner",
			nocollide
		)
		box(
			"DoorSeamAft",
			{ side * 3.02, 3.7, CAB_BACK - 0.35 },
			{ side * 3.1, BELT - 0.1, CAB_BACK - 0.25 },
			"BedLiner",
			nocollide
		)
		box("DoorHandle", { side * 3.05, 4.7, 0.45 }, { side * 3.22, 4.95, 1.05 }, "Chrome", chrome)
		box("MirrorArmTop", { side * 3.05, 6.45, -2.05 }, { side * 3.55, 6.58, -1.92 }, "MetalDark", steel)
		box("MirrorArmBot", { side * 3.05, 5.75, -2.05 }, { side * 3.55, 5.88, -1.92 }, "MetalDark", steel)
		box("MirrorHousing", { side * 3.45, 5.7, -2.25 }, { side * 3.9, 6.65, -1.8 }, "BedLiner", nocollide)
		box("MirrorGlass", { side * 3.52, 5.8, -1.8 }, { side * 3.83, 6.55, -1.73 }, "Glass", chrome)
	end

	-- Cab greenhouse: sloped windshield + A-pillars (side-by-side, zero overlap), side windows, roof & light bar
	wedge("Windshield", { 5.2, 2.95, 1.45 }, { 0, BELT + 1.475, CAB_FRONT + 0.725 }, nil, "Glass", glass)
	for _, side in { -1, 1 } do
		wedge("APillar", { 0.4, 2.95, 1.45 }, { side * 2.8, BELT + 1.475, CAB_FRONT + 0.725 }, nil, paint)
		box("DoorFrameTop", { side * 2.65, 7.85, -1.35 }, { side * 3.0, 8.2, CAB_BACK }, paint)
		box("SideWindow", { side * 2.75, BELT + 0.05, -1.3 }, { side * 2.9, 7.85, CAB_BACK - 0.45 }, "Glass", glass)
		box("RearPost", { side * 2.15, BELT, CAB_BACK - 0.45 }, { side * 3.0, 7.85, CAB_BACK }, paint)
	end
	box("Roof", { -3.0, 8.2, -1.35 }, { 3.0, 8.55, CAB_BACK + 0.05 }, paint)
	box("RoofPanel", { -2.6, 8.55, -0.75 }, { 2.6, 8.8, CAB_BACK - 0.5 }, paint)
	wedge("RoofBevelFwd", { 5.2, 0.25, 0.6 }, { 0, 8.675, -1.05 }, nil, paint)
	wedge("RoofBevelAft", { 5.2, 0.25, 0.6 }, { 0, 8.675, CAB_BACK - 0.2 }, 180, paint)
	box("SunVisor", { -2.85, 7.95, CAB_FRONT + 0.75 }, { 2.85, 8.25, CAB_FRONT + 1.4 }, paintDark, nocollide)

	-- Roof off-road light bar (4 auxiliary lamps)
	box("LightBarMount", { -2.2, 8.75, -0.6 }, { 2.2, 9.0, -0.35 }, "MetalDark", steel)
	for _, x in { -1.5, -0.5, 0.5, 1.5 } do
		box("LightPod", { x - 0.3, 9.0, -0.65 }, { x + 0.3, 9.45, -0.25 }, "BedLiner", nocollide)
		box("Headlight", { x - 0.22, 9.06, -0.73 }, { x + 0.22, 9.39, -0.64 }, "HeadLight", nocollide)
	end

	-- Rear cab window with sliding center divider
	box("RearSill", { -2.15, BELT, CAB_BACK - 0.45 }, { 2.15, BELT + 0.4, CAB_BACK }, paint)
	box("RearHeader", { -2.15, 7.55, CAB_BACK - 0.45 }, { 2.15, 7.9, CAB_BACK }, paint)
	box("RearWindow", { -2.15, BELT + 0.4, CAB_BACK - 0.25 }, { 2.15, 7.55, CAB_BACK - 0.15 }, "Glass", glass)
	box("RearDivider", { -0.1, BELT + 0.4, CAB_BACK - 0.3 }, { 0.1, 7.55, CAB_BACK - 0.1 }, "BedLiner", nocollide)

	-- Detailed cab interior: floor, dash, gauge hood, dials, center console, shifter, seats & headrests
	box("CabFloor", { -2.55, 2.7, CAB_FRONT + 0.2 }, { 2.55, 3.05, CAB_BACK - 0.2 }, "BedLiner", nocollide)
	box("Dashboard", { -2.65, BELT - 0.35, -2.35 }, { 2.65, BELT + 0.55, -1.35 }, "BedLiner", nocollide)
	box("DashHood", { -2.1, BELT + 0.55, -2.1 }, { -0.5, BELT + 0.9, -1.55 }, "BedLiner", nocollide)
	box("GaugeFace", { -1.95, BELT + 0.58, -1.55 }, { -0.65, BELT + 0.82, -1.48 }, "TailLight", {
		Material = "Neon",
		CanCollide = false,
	})
	box("CenterConsole", { -0.45, 3.05, -1.4 }, { 0.45, 4.15, 1.3 }, "BedLiner", nocollide)
	box("Shifter", { -0.08, 4.15, -0.65 }, { 0.08, 4.85, -0.5 }, "Chrome", chrome)
	box("ShiftKnob", { -0.14, 4.85, -0.7 }, { 0.14, 5.05, -0.45 }, "Black", nocollide)
	box("SeatBase", { -2.4, 3.05, -0.65 }, { 2.4, 3.65, 1.15 }, "BedLiner", {
		Material = "Fabric",
		CanCollide = false,
	})
	box("SeatBack", { -2.4, 3.65, 1.15 }, { 2.4, 6.25, 1.65 }, "BedLiner", {
		Material = "Fabric",
		CanCollide = false,
	})
	for _, x in { -1.3, 1.3 } do
		box("Headrest", { x - 0.55, 6.3, 1.2 }, { x + 0.55, 7.0, 1.6 }, "BedLiner", {
			Material = "Fabric",
			CanCollide = false,
		})
	end

	-- Pickup bed: front wall, ribbed bedliner, wheel tubs, rail caps, fuel door, headache roll bar
	box("BedFront", { -2.35, 4.5, CAB_BACK }, { 2.35, 5.95, CAB_BACK + 0.35 }, paint)
	box("BedFloor", { -2.35, 4.4, CAB_BACK + 0.35 }, { 2.35, 4.58, REAR - 0.35 }, "BedLiner")
	for x = -1.6, 1.6, 0.8 do
		box("BedRib", { x - 0.12, 4.58, CAB_BACK + 0.5 }, { x + 0.12, 4.66, REAR - 0.5 }, "MetalDark", nocollide)
	end
	for _, side in { -1, 1 } do
		box("BedWheelTub", { side * 1.75, 4.58, 4.1 }, { side * 2.35, 5.3, 7.7 }, "BedLiner", nocollide)
		box("BedRail", { side * 2.3, 5.95, CAB_BACK - 0.05 }, { side * 3.1, 6.22, REAR + 0.05 }, paintDark)
		box("RollPost", { side * 2.25, 6.15, CAB_BACK + 0.3 }, { side * 2.6, 8.5, CAB_BACK + 0.65 }, "MetalDark", steel)
		wedge("RollBrace", { 0.28, 2.0, 1.75 }, { side * 2.425, 7.2, CAB_BACK + 1.525 }, 180, "MetalDark", steel)
	end
	box("RollTopBar", { -2.6, 8.25, CAB_BACK + 0.3 }, { 2.6, 8.6, CAB_BACK + 0.65 }, "MetalDark", steel)
	box("FuelDoor", { -3.12, 4.9, 2.7 }, { -3.04, 5.65, 3.45 }, paintDark, nocollide)

	-- Bed cargo: slanted spare off-road tire, steel toolbox & red desert jerry can
	F.part({
		Name = "SpareTire",
		Shape = "Cylinder",
		Size = { 1.15, 3.3, 3.3 },
		Position = { -1.1, 6.15, CAB_BACK + 1.05 },
		Yaw = 90,
		Rotation = { 0, 0, -18 },
		Color = "Black",
		Material = "Rubber",
		CanCollide = false,
	})
	F.part({
		Name = "SpareRim",
		Shape = "Cylinder",
		Size = { 1.25, 1.75, 1.75 },
		Position = { -1.1, 6.15, CAB_BACK + 1.05 },
		Yaw = 90,
		Rotation = { 0, 0, -18 },
		Color = "Chrome",
		Material = "Metal",
		CanCollide = false,
	})
	box("Toolbox", { 0.45, 4.65, CAB_BACK + 0.45 }, { 2.25, 5.75, CAB_BACK + 1.6 }, "Red", nocollide)
	box("ToolboxLid", { 0.38, 5.75, CAB_BACK + 0.4 }, { 2.32, 5.95, CAB_BACK + 1.65 }, "MetalDark", steel)
	box("JerryCan", { -2.15, 4.65, REAR - 1.7 }, { -1.45, 6.05, REAR - 0.65 }, "Red", nocollide)
	box("JerryHandle", { -2.05, 6.05, REAR - 1.4 }, { -1.55, 6.25, REAR - 0.85 }, "MetalDark", steel)

	-- Tailgate, multi-part tail/reverse lights (PointLights), stepped rear bumper & tow hitch
	box("Tailgate", { -2.35, 4.5, REAR - 0.35 }, { 2.35, 5.95, REAR }, paint)
	box("TailgateCap", { -2.35, 5.95, REAR - 0.4 }, { 2.35, 6.22, REAR + 0.05 }, paintDark)
	box("TailgatePanel", { -1.8, 4.75, REAR }, { 1.8, 5.6, REAR + 0.08 }, paintDark, nocollide)
	box("TailgateHandle", { -0.5, 5.25, REAR + 0.08 }, { 0.5, 5.45, REAR + 0.18 }, "Chrome", chrome)

	for _, side in { -1, 1 } do
		box("TailBezel", { side * 2.35, 4.55, REAR - 0.05 }, { side * 2.98, 5.8, REAR + 0.08 }, "BedLiner", nocollide)
		local tail = box(
			"TailLight",
			{ side * 2.42, 5.0, REAR + 0.06 },
			{ side * 2.9, 5.72, REAR + 0.2 },
			"TailLight",
			nocollide
		)
		local glow = Instance.new("PointLight")
		glow.Name = "Glow"
		glow.Color = tail.Color
		glow.Range = 10
		glow.Brightness = 1.2
		glow.Enabled = false
		glow.Parent = tail
		box("ReverseLight", { side * 2.42, 4.62, REAR + 0.06 }, { side * 2.9, 4.94, REAR + 0.2 }, "OffWhite", nocollide)
		box("RearShackle", { side * 1.35, 2.3, REAR + 0.45 }, { side * 1.65, 2.65, REAR + 0.85 }, "Red", steel)
	end

	box("RearBumper", { -3.2, 2.45, REAR }, { 3.2, 3.25, REAR + 0.55 }, "MetalDark", { Material = "Metal" })
	box("LicensePlate", { -0.75, 2.55, REAR + 0.54 }, { 0.75, 3.15, REAR + 0.62 }, "OffWhite", nocollide)
	box("Hitch", { -0.32, 2.55, REAR + 0.55 }, { 0.32, 2.88, REAR + 1.2 }, "MetalDark", steel)
	box("HitchBall", { -0.24, 2.88, REAR + 0.88 }, { 0.24, 3.28, REAR + 1.16 }, "Chrome", chrome)

	-- Weathered rust patches (offset cleanly from body faces)
	box("Rust", { -3.12, 3.05, FRONT + 0.35 }, { -3.05, 3.7, FRONT + 1.15 }, "Rust", {
		Material = "CorrodedMetal",
		CanCollide = false,
	})
	box("Rust", { 3.05, 4.75, 8.2 }, { 3.12, 5.45, 9.1 }, "Rust", {
		Material = "CorrodedMetal",
		CanCollide = false,
	})
end

return {
	-- `stats` is the car's Config.Cars.Models entry (tire grip lives there).
	build = function(prompts: any, stats: any): any
		return CarKit.build({
			Name = "RustyPickup",
			WheelRadius = 1.85,
			WheelWidth = 1.45,
			Track = 3.7,
			Base = BASE,
			Chassis = { 3.8, 0.9, 17.6 },
			Seat = { -1.35, 3.5, -0.1 },
			Prompt = { -3.8, 4.7, -0.5 },
			FrontTireFriction = stats.FrontTireFriction,
			RearTireFriction = stats.RearTireFriction,
			SteeringWheel = {
				Position = { -1.35, 5.75, -1.05 },
				Tilt = 22,
				Radius = 0.72,
			},
			Body = body,
		}, prompts)
	end,
}
