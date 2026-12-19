--!strict
--[[
	CarKit — turns a car body into a drivable car model for ReplicatedStorage.Assets.Models.Cars (bible §5.2).

	The body is built with the map Builder (maps/lib), front = -Z, tires touching y = 0. CarKit adds:
	  - Chassis: the heavy part every body part is welded to (body parts are Massless, so the weight sits low), the
	    model's PrimaryPart. Attachments: one per wheel, center forces, and the Drive prompt.
	  - DriverSeat: a VehicleSeat (Roblox's vehicle controls fill its ThrottleFloat / SteerFloat). Touching it never
	    sits you down; the Drive prompt does (CarService).
	  - Wheels/<FL|FR|RL|RR>: a Strut sliding up and down on the chassis (PrismaticConstraint "Slide") held up by a
	    visible coil SpringConstraint "Spring", visible shock absorber & control arm, a HingeConstraint "Motor"
	    spinning the treaded off-road Wheel + deep-dish 6-spoke rim + brake rotor, and on the front wheels a Knuckle
	    (with brake caliper) turned by a servo HingeConstraint "Steer".
	  - SteeringWheel (optional): articulated 3-spoke steering wheel joined to Chassis via Motor6D "SteeringMotor".
	CarService sets the spring and motor strengths from the car's mass and Config.Cars; CarController runs the motors.
]]
local B = require("../../maps/lib/Builder")
local Props = require("../../maps/lib/Props")

local roblox = B.roblox
local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Enum = B.Enum

local CarKit = {}

export type SteeringSpec = {
	Position: { number },
	Tilt: number, -- degrees tilted toward the driver around X
	Radius: number,
}

export type Spec = {
	Name: string,
	WheelRadius: number,
	WheelWidth: number,
	Track: number, -- x of the wheel centers (±)
	Base: number, -- z of the wheel centers (±)
	Chassis: { number }, -- size; it sits on the wheel centers' height + half its height
	Seat: { number }, -- center of the driver's seat (its top is where you sit)
	Prompt: { number }, -- where the Drive prompt shows (by the driver's door)
	FrontTireFriction: number, -- tire grip (Config.Cars); a bit less at the rear lets the car turn in easily
	RearTireFriction: number,
	SteeringWheel: SteeringSpec?,
	Body: (F: Props.Frame) -> (), -- builds the body parts
}

local SPRING_REST = 2 -- studs from a wheel center up to its spring's top attachment
local TRAVEL_UP, TRAVEL_DOWN = 0.8, 0.9 -- suspension travel (studs)
local SMALL = 6 -- studs³: body parts smaller than this don't collide (trim, lights, mirrors)
local TREAD_COUNT = 10
local TIRE_DENSITY = 0.9
-- The steering parts (Strut and the front Knuckle) hold a wheel that gets thousands of N·studs of motor torque. When
-- they weighed ~0.5 next to a 14-mass tire the physics solver could not hold them: the front wheels shook up to
-- 50° while accelerating (owner: "still have drive problem in front wheel", 2026-12-19) and a car could even be
-- flung out of the world. They are hidden cubes, so they are given both weight and size (spin inertia):
local HUB_MASS_SHARE = 0.7 -- each weighs this share of its tire (10 of 14 on the pickup; 6 left a small shake)
local STRUT_SIDE, KNUCKLE_SIDE = 0.9, 0.8 -- side of each cube as a share of the wheel radius (the Hauler's heavy,
-- big wheels still shook with 0.9-stud cubes of the same weight; 2.2-stud cubes cured it)

local function round6(n: number): number
	return math.floor(n * 1e6 + 0.5) / 1e6
end

-- An attachment whose primary axis (X) points `axis` ("X" = sideways, "Y" = up), at `position` in `part`'s space.
local function attachment(part: any, name: string, position: any, axis: string): any
	local a = Instance.new("Attachment")
	a.Name = name
	local at = position
	a.CFrame = if axis == "Y"
		then CFrame.fromMatrix(at, Vector3.new(0, 1, 0), Vector3.new(-1, 0, 0))
		else CFrame.new(at.X, at.Y, at.Z)
	a.Parent = part
	return a
end

local function weld(folder: any, part0: any, part1: any)
	local w = Instance.new("WeldConstraint")
	w.Name = part1.Name
	w.Part0 = part0
	w.Part1 = part1
	w.Parent = folder
end

local function hidden(part: any)
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

-- Gives the cube `part` (half its side `half`) the physical mass `mass` by setting its density.
local function heavy(part: any, half: number, mass: number)
	local volume = (half * 2) ^ 3
	part.CustomPhysicalProperties = roblox.PhysicalProperties.new(mass / volume, 0.3, 0, 1, 1)
end

local function cosmetic(part: any)
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

local function wheel(spec: Spec, folder: any, chassis: any, name: string, x: number, z: number, front: boolean)
	local r = spec.WheelRadius
	local center = Vector3.new(x, r, z)
	local local0 = center - chassis.CFrame.Position
	local side = if x < 0 then -1 else 1
	local face = spec.WheelWidth / 2
	local innerX = x - side * (face + 0.15)
	local chassisEdgeX = side * (spec.Chassis[1] / 2 - 0.1)

	B.into(folder, function()
		B.model(name, function()
			local F = Props.frame({ 0, 0, 0 }, 0)
			local hubMass = TIRE_DENSITY * math.pi * r * r * spec.WheelWidth * HUB_MASS_SHARE
			local strutHalf, knuckleHalf = r * STRUT_SIDE / 2, r * KNUCKLE_SIDE / 2
			local strut = F.box({
				Name = "Strut",
				From = { x - strutHalf, r - strutHalf, z - strutHalf },
				To = { x + strutHalf, r + strutHalf, z + strutHalf },
				Color = "MetalDark",
			})
			hidden(strut)
			heavy(strut, strutHalf, hubMass)
			local hub = strut
			if front then
				hub = F.box({
					Name = "Knuckle",
					From = { x - knuckleHalf, r - knuckleHalf, z - knuckleHalf },
					To = { x + knuckleHalf, r + knuckleHalf, z + knuckleHalf },
					Color = "MetalDark",
				})
				hidden(hub)
				heavy(hub, knuckleHalf, hubMass)
			end

			local model = strut.Parent

			-- Visible suspension hardware: control arm + shock (on Strut) and brake caliper (on Knuckle/Strut)
			local armMidX = (innerX + chassisEdgeX) / 2
			local armSpan = math.abs(innerX - chassisEdgeX)
			local arm = F.part({
				Name = "ControlArm",
				Size = { armSpan, 0.24, 0.42 },
				Position = { armMidX, r - 0.15, z },
				Color = "MetalDark",
				Material = "Metal",
			})
			cosmetic(arm)
			weld(model, strut, arm)

			local shockX = x - side * (face + 0.45)
			local shockZ = z - 0.42
			local shockBody = F.part({
				Name = "ShockBody",
				Shape = "Cylinder",
				Size = { 1.3, 0.34, 0.34 },
				Position = { shockX, r + 0.65, shockZ },
				Rotation = { 0, 0, 90 },
				Color = "MetalDark",
				Material = "Metal",
			})
			cosmetic(shockBody)
			weld(model, strut, shockBody)

			local shockRod = F.part({
				Name = "ShockRod",
				Shape = "Cylinder",
				Size = { 1.0, 0.16, 0.16 },
				Position = { shockX, r + 1.35, shockZ },
				Rotation = { 0, 0, 90 },
				Color = "Chrome",
				Material = "Metal",
			})
			cosmetic(shockRod)
			weld(model, strut, shockRod)

			local caliper = F.part({
				Name = "BrakeCaliper",
				Size = { 0.32, 0.72, 0.52 },
				Position = { x - side * 0.18, r + 0.35, z + 0.68 },
				Color = "Red",
				Material = "Metal",
			})
			cosmetic(caliper)
			weld(model, hub, caliper)

			-- Off-road tire with tread lugs, brake rotor, deep-dish rim barrel, 6-spoke wheel, hubcap & locking hub
			local tire = F.part({
				Name = "Wheel",
				Shape = "Cylinder",
				Size = { spec.WheelWidth, r * 2, r * 2 },
				Position = { x, r, z },
				Color = "Black",
				Material = "Rubber",
				CastShadow = true,
			})
			local friction = if front then spec.FrontTireFriction else spec.RearTireFriction
			tire.CustomPhysicalProperties = roblox.PhysicalProperties.new(TIRE_DENSITY, friction, 0, 3, 100)

			local treadRadius = r - 0.01
			for i = 0, TREAD_COUNT - 1 do
				local deg = i * (360 / TREAD_COUNT)
				local rad = math.rad(deg)
				local dy = round6(math.cos(rad) * treadRadius)
				local dz = round6(math.sin(rad) * treadRadius)
				local lug = F.part({
					Name = `Tread{i + 1}`,
					Size = { spec.WheelWidth * 0.86, 0.14, 0.42 },
					Position = { x, r + dy, z + dz },
					Rotation = { deg, 0, 0 },
					Color = "Black",
					Material = "Rubber",
				})
				cosmetic(lug)
				weld(model, tire, lug)
			end

			local rotor = F.part({
				Name = "BrakeRotor",
				Shape = "Cylinder",
				Size = { 0.16, r * 1.24, r * 1.24 },
				Position = { x - side * 0.2, r, z },
				Color = "Metal",
				Material = "Metal",
			})
			cosmetic(rotor)
			weld(model, tire, rotor)

			local caps = {
				F.part({
					Name = "RimBarrel",
					Shape = "Cylinder",
					Size = { 0.22, r * 1.38, r * 1.38 },
					Position = { x + side * (face - 0.02), r, z },
					Color = "MetalDark",
					Material = "Metal",
				}),
				F.part({
					Name = "RimDish",
					Shape = "Cylinder",
					Size = { 0.1, r * 1.18, r * 1.18 },
					Position = { x + side * (face - 0.08), r, z },
					Color = "Chrome",
					Material = "Metal",
				}),
				F.part({
					Name = "Hubcap",
					Shape = "Cylinder",
					Size = { 0.14, r * 0.52, r * 0.52 },
					Position = { x + side * (face + 0.08), r, z },
					Color = "Chrome",
					Material = "Metal",
				}),
				F.part({
					Name = "HubNut",
					Shape = "Cylinder",
					Size = { 0.14, r * 0.24, r * 0.24 },
					Position = { x + side * (face + 0.16), r, z },
					Color = "MetalDark",
					Material = "Metal",
				}),
			}
			for _, deg in { 0, 60, 120 } do
				table.insert(
					caps,
					F.part({
						Name = "RimSpoke",
						Size = { 0.1, r * 1.16, 0.22 },
						Position = { x + side * (face + 0.02), r, z },
						Rotation = { deg, 0, 0 },
						Color = "ConcreteLight",
						Material = "Metal",
					})
				)
			end
			for _, cap in caps do
				cosmetic(cap)
				weld(model, tire, cap)
			end

			local mount = attachment(chassis, `{name}Mount`, local0, "Y")
			local top = attachment(chassis, `{name}SpringTop`, local0 + Vector3.new(0, SPRING_REST, 0), "Y")
			local slide = Instance.new("PrismaticConstraint")
			slide.Name = "Slide"
			slide.Attachment0 = mount
			slide.Attachment1 = attachment(strut, "Slide", Vector3.new(0, 0, 0), "Y")
			slide.LimitsEnabled = true
			slide.LowerLimit = -TRAVEL_DOWN
			slide.UpperLimit = TRAVEL_UP
			slide.Restitution = 0
			slide.Parent = model

			local spring = Instance.new("SpringConstraint")
			spring.Name = "Spring"
			spring.Attachment0 = top
			spring.Attachment1 = attachment(strut, "SpringBottom", Vector3.new(0, 0, 0), "Y")
			spring.Visible = true
			spring.Coils = 6
			spring.Radius = 0.28
			spring.Thickness = 0.08
			spring:SetAttribute("RestLength", SPRING_REST)
			spring.Parent = model

			if front then
				local steer = Instance.new("HingeConstraint")
				steer.Name = "Steer"
				steer.Attachment0 = attachment(strut, "Steer", Vector3.new(0, 0, 0), "Y")
				steer.Attachment1 = attachment(hub, "Steer", Vector3.new(0, 0, 0), "Y")
				steer.ActuatorType = Enum.ActuatorType.Servo
				steer.LimitsEnabled = true
				steer.LowerAngle = -45
				steer.UpperAngle = 45
				steer.Parent = model
			end

			local motor = Instance.new("HingeConstraint")
			motor.Name = "Motor"
			motor.Attachment0 = attachment(hub, "Axle", Vector3.new(0, 0, 0), "X")
			motor.Attachment1 = attachment(tire, "Axle", Vector3.new(0, 0, 0), "X")
			motor.ActuatorType = Enum.ActuatorType.Motor
			motor.Parent = model
		end)
	end)
end

local function addSteeringColumn(root: any, chassis: any, spec: SteeringSpec)
	local swModel: any
	local wheelPart: any
	-- Welded after the model exists: `swModel` is still nil while its builder callback runs.
	local trim: { any } = {}
	local F = Props.frame({ 0, 0, 0 }, 0)
	local pos = spec.Position
	local r = spec.Radius
	B.into(root, function()
		swModel = B.model("SteeringAssembly", function()
			wheelPart = F.part({
				Name = "SteeringWheel",
				Shape = "Cylinder",
				Size = { 0.18, r * 2, r * 2 },
				Position = pos,
				Yaw = 90,
				Rotation = { 0, 0, spec.Tilt },
				Color = "BedLiner",
			})
			cosmetic(wheelPart)
			local center = F.part({
				Name = "SteeringHub",
				Shape = "Cylinder",
				Size = { 0.24, r * 0.55, r * 0.55 },
				Position = pos,
				Yaw = 90,
				Rotation = { 0, 0, spec.Tilt },
				Color = "MetalDark",
				Material = "Metal",
			})
			cosmetic(center)
			table.insert(trim, center)
			for _, spokeSpec in { { r * 1.8, 0.16 }, { 0.16, r * 1.8 } } do
				local spoke = F.part({
					Name = "SteeringSpoke",
					Size = { 0.2, spokeSpec[1], spokeSpec[2] },
					Position = pos,
					Yaw = 90,
					Rotation = { 0, 0, spec.Tilt },
					Color = "Chrome",
					Material = "Metal",
				})
				cosmetic(spoke)
				table.insert(trim, spoke)
			end
		end)
	end)
	for _, part in trim do
		weld(swModel, wheelPart, part)
	end
	local joint = Instance.new("Motor6D")
	joint.Name = "SteeringMotor"
	joint.Part0 = chassis
	joint.Part1 = wheelPart
	joint.C0 = chassis.CFrame:ToObjectSpace(wheelPart.CFrame)
	joint.C1 = CFrame.new()
	joint.Parent = chassis
end

-- Builds the drivable car model.
function CarKit.build(spec: Spec, prompts: { Keyboard: string, Gamepad: string, MaxDistance: number }): any
	local chassis: any
	local seat: any
	local root = B.root(spec.Name, function()
		local F = Props.frame({ 0, 0, 0 }, 0)
		local size = spec.Chassis
		chassis = F.part({
			Name = "Chassis",
			Size = size,
			Position = { 0, spec.WheelRadius + size[2] / 2 - 0.1, 0 },
			Color = "MetalDark",
			Material = "DiamondPlate",
			CastShadow = true,
		})
		chassis.CustomPhysicalProperties = roblox.PhysicalProperties.new(3, 0.3, 0.1, 1, 1)
		B.model("Body", function()
			spec.Body(F)
		end)
	end)

	seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 0.6, 2)
	seat.CFrame = CFrame.new(spec.Seat[1], spec.Seat[2], spec.Seat[3])
	seat.Color = roblox.Color3.fromHex("#3A3936")
	seat.Material = Enum.Material.Fabric
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.CanTouch = false
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.Parent = root

	local welds = Instance.new("Folder")
	welds.Name = "Welds"
	welds.Parent = chassis
	local body = root:FindFirstChild("Body")
	for _, part in body:GetDescendants() do
		if part:IsA("BasePart") then
			part.Massless = true
			local size = part.Size
			if size.X * size.Y * size.Z < SMALL then
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
			end
			weld(welds, chassis, part)
		end
	end
	seat.Massless = true
	weld(welds, chassis, seat)

	if spec.SteeringWheel then
		addSteeringColumn(root, chassis, spec.SteeringWheel)
	end

	local wheels = Instance.new("Folder")
	wheels.Name = "Wheels"
	wheels.Parent = root
	for _, w in
		{
			{ "FL", -spec.Track, -spec.Base, true },
			{ "FR", spec.Track, -spec.Base, true },
			{ "RL", -spec.Track, spec.Base, false },
			{ "RR", spec.Track, spec.Base, false },
		}
	do
		wheel(spec, wheels, chassis, w[1], w[2], w[3], w[4])
	end

	--[[
		A car's wheels never collide with its own chassis, seat or body. A steered front wheel swings its inner edge
		into the chassis past ~7° of steering; without this the wheels jam against the car (hard to turn, stuck).
		They still hit other cars, rocks and the ground.
	]]
	local solid: { any } = { chassis, seat }
	for _, part in body:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			table.insert(solid, part)
		end
	end
	for _, wheelModel in wheels:GetChildren() do
		local tire = wheelModel:FindFirstChild("Wheel")
		local noCollide = Instance.new("Folder")
		noCollide.Name = "NoCollide"
		noCollide.Parent = wheelModel
		for _, part in solid do
			local free = Instance.new("NoCollisionConstraint")
			free.Name = part.Name
			free.Part0 = tire
			free.Part1 = part
			free.Parent = noCollide
		end
	end

	local origin = chassis.CFrame.Position
	local promptPoint = Instance.new("Attachment")
	promptPoint.Name = "PromptPoint"
	promptPoint.CFrame = CFrame.new(Vector3.new(spec.Prompt[1], spec.Prompt[2], spec.Prompt[3]) - origin)
	promptPoint.Parent = chassis
	-- Arcade driving helpers, zero until the driver's client sets them (CarController): one force (grip, downforce)
	-- and one torque (turn assist, levelling in the air), both in world space at the chassis.
	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = chassis
	local assist = Instance.new("VectorForce")
	assist.Name = "Assist"
	assist.Attachment0 = center
	assist.RelativeTo = Enum.ActuatorRelativeTo.World
	assist.ApplyAtCenterOfMass = true
	assist.Force = Vector3.new(0, 0, 0)
	assist.Parent = chassis
	local turn = Instance.new("Torque")
	turn.Name = "TurnAssist"
	turn.Attachment0 = center
	turn.RelativeTo = Enum.ActuatorRelativeTo.World
	turn.Torque = Vector3.new(0, 0, 0)
	turn.Parent = chassis
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DriverPrompt"
	prompt.ActionText = "" -- CarController fills it in (localized) for the owner
	prompt.KeyboardKeyCode = (Enum.KeyCode :: any)[prompts.Keyboard]
	prompt.GamepadKeyCode = (Enum.KeyCode :: any)[prompts.Gamepad]
	prompt.MaxActivationDistance = prompts.MaxDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPoint

	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	root.PrimaryPart = chassis
	root.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	root:SetAttribute("CarId", spec.Name)
	root:SetAttribute("WheelRadius", spec.WheelRadius)
	root:SetAttribute("WheelBase", spec.Base)
	return root
end

return CarKit
