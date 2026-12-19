--!strict
--[[
	CarController — the local player's car (bible §5.2; the server side is Services/CarService).
	  - Runs on RunService.PreSimulation so steering, wheel motors and suspension/assist forces apply before physics.
	  - 4-wheel raycast detects groundedness, left/right suspension travel for anti-roll, and surface kind (Road, Sand,
	    Rock) so packed dirt roads feel faster and firmer than loose desert sand.
	  - Supports Boost (LeftShift / X) and Handbrake drift (Space / A), plus working head/tail/brake lights.
	  - Exposes live Telemetry via CarController.getTelemetry() for CarCameraController and FuelController.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CarsConfig = require(Shared:WaitForChild("Config"):WaitForChild("Cars"))
local CarRules = require(Shared:WaitForChild("CarRules"))
local Localization = require(Shared:WaitForChild("Localization"))
local Net = require(Shared:WaitForChild("Net"))

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local KeyHint = require(Ui:WaitForChild("KeyHint"))
local InputController = require(script.Parent:WaitForChild("InputController"))

type CarStats = CarsConfig.CarStats

export type Telemetry = {
	Car: Model?,
	Speed: number,
	ForwardSpeed: number,
	LateralSpeed: number,
	TopSpeed: number,
	Steer: number,
	Throttle: number,
	Grounded: number,
	Surface: CarRules.SurfaceKind,
	Boosting: boolean,
	Handbrake: boolean,
	Braking: boolean,
	Stalled: boolean,
	AirborneTime: number,
	LastLandingImpact: number,
	LandingSeq: number,
	CrashImpact: number,
	CrashSeq: number,
}

local POP = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local TAIL_OFF = Color3.fromHex("#C85A28")
local TAIL_BRAKE = Color3.fromHex("#FF3B30")
local TAIL_REVERSE = Color3.fromHex("#FFEAD0")
local SKID_SAND = ColorSequence.new(Color3.fromHex("#C9AE85"))
local SKID_ROAD = ColorSequence.new(Color3.fromHex("#594735"))
local SKID_TRANSPARENCY = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.55),
	NumberSequenceKeypoint.new(1, 1),
})
local LIGHT_REFRESH = 0.1

type CarRig = {
	Tails: { BasePart },
	TailGlows: { PointLight },
	Reverses: { BasePart },
	Heads: { BasePart },
	HeadBeams: { SpotLight },
	Flames: { BasePart },
	SteeringMotor: Motor6D?,
	BaseSteeringC0: CFrame?,
	SkidTrails: { Trail },
}

local CarController = {}

local player = Players.LocalPlayer
local driving: Model? = nil
local canFlip = false
local hintPanel: Frame? = nil
local spawnButton: TextButton? = nil
local spawnScale: UIScale? = nil
local hintRows: { [string]: Frame } = {}

local lastSentBoost = false
local lastSentBrake = false
local prevGrounded = 4
local airborneTime = 0
local hadPrevVel = false
local prevVel = Vector3.zero
local smoothedSteer = 0
local lightTimer = 0
local rigCache: { [Model]: CarRig } = {}

local telemetry: Telemetry = {
	Car = nil,
	Speed = 0,
	ForwardSpeed = 0,
	LateralSpeed = 0,
	TopSpeed = Config.Cars.Models[Config.Cars.Starter].TopSpeed,
	Steer = 0,
	Throttle = 0,
	Grounded = 0,
	Surface = "Sand",
	Boosting = false,
	Handbrake = false,
	Braking = false,
	Stalled = false,
	AirborneTime = 0,
	LastLandingImpact = 0,
	LandingSeq = 0,
	CrashImpact = 0,
	CrashSeq = 0,
}

function CarController.getTelemetry(): Telemetry
	return telemetry
end

local function isMine(car: Instance): boolean
	return car:GetAttribute("OwnerUserId") == player.UserId
end

local function humanoid(): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

-- The local player's car, if it is streamed in.
local function myCar(): Model?
	for _, car in CollectionService:GetTagged("Car") do
		if car:IsA("Model") and isMine(car) and car.PrimaryPart then
			return car
		end
	end
	return nil
end

-- The local player's car while they sit in its driver seat.
local function drivenCar(): Model?
	local h = humanoid()
	local seat = h and h.SeatPart
	if seat and seat:IsA("VehicleSeat") and seat.Name == "DriverSeat" then
		local car = seat.Parent
		if car and car:IsA("Model") and isMine(car) then
			return car
		end
	end
	return nil
end

local function promptOf(car: Instance): ProximityPrompt?
	local prompt = car:FindFirstChild("DriverPrompt", true)
	return if prompt and prompt:IsA("ProximityPrompt") then prompt else nil
end

local function attachSkidTrails(car: Model): { Trail }
	local trails: { Trail } = {}
	local wheels = car:FindFirstChild("Wheels")
	local rAttr = car:GetAttribute("WheelRadius")
	local radius = if type(rAttr) == "number" then rAttr else 1.85
	if not wheels then
		return trails
	end
	for _, name in { "RL", "RR" } do
		local wheel = wheels:FindFirstChild(name)
		local strut = wheel and wheel:FindFirstChild("Strut")
		if strut and strut:IsA("BasePart") then
			local existing = strut:FindFirstChild("SkidTrail")
			if existing and existing:IsA("Trail") then
				table.insert(trails, existing)
			else
				local a0 = Instance.new("Attachment")
				a0.Name = "SkidL"
				a0.Position = Vector3.new(-0.45, -radius + 0.1, 0)
				a0.Parent = strut
				local a1 = Instance.new("Attachment")
				a1.Name = "SkidR"
				a1.Position = Vector3.new(0.45, -radius + 0.1, 0)
				a1.Parent = strut
				local trail = Instance.new("Trail")
				trail.Name = "SkidTrail"
				trail.Attachment0 = a0
				trail.Attachment1 = a1
				trail.Lifetime = 0.65
				trail.MinLength = 0.35
				trail.FaceCamera = false
				trail.Color = SKID_SAND
				trail.Transparency = SKID_TRANSPARENCY
				trail.Enabled = false
				trail.Parent = strut
				table.insert(trails, trail)
			end
		end
	end
	return trails
end

local function cacheRig(car: Model): CarRig
	local cached = rigCache[car]
	if cached then
		return cached
	end
	local tails: { BasePart } = {}
	local tailGlows: { PointLight } = {}
	local reverses: { BasePart } = {}
	local heads: { BasePart } = {}
	local headBeams: { SpotLight } = {}
	local flames: { BasePart } = {}
	local steeringMotor: Motor6D? = nil
	local baseC0: CFrame? = nil

	for _, item in car:GetDescendants() do
		if item:IsA("BasePart") then
			if item.Name == "TailLight" then
				table.insert(tails, item)
			elseif item.Name == "ReverseLight" then
				table.insert(reverses, item)
			elseif item.Name == "Headlight" then
				table.insert(heads, item)
			elseif item.Name == "ExhaustFlame" then
				table.insert(flames, item)
			end
		elseif item:IsA("PointLight") and item.Parent and item.Parent.Name == "TailLight" then
			table.insert(tailGlows, item)
		elseif item:IsA("SpotLight") and item.Parent and item.Parent.Name == "Headlight" then
			table.insert(headBeams, item)
		elseif item:IsA("Motor6D") and item.Name == "SteeringMotor" then
			steeringMotor = item
			baseC0 = item.C0
		end
	end

	local rig: CarRig = {
		Tails = tails,
		TailGlows = tailGlows,
		Reverses = reverses,
		Heads = heads,
		HeadBeams = headBeams,
		Flames = flames,
		SteeringMotor = steeringMotor,
		BaseSteeringC0 = baseC0,
		SkidTrails = attachSkidTrails(car),
	}
	rigCache[car] = rig
	return rig
end

local function updateCarVisuals(
	car: Model,
	isBraking: boolean,
	isReversing: boolean,
	isRunning: boolean,
	isBoosting: boolean,
	showSkids: boolean,
	surface: CarRules.SurfaceKind
)
	local rig = cacheRig(car)
	local tailColor = if isBraking then TAIL_BRAKE elseif isReversing and isRunning then TAIL_REVERSE else TAIL_OFF
	local tailMat = if isBraking or isRunning then Enum.Material.Neon else Enum.Material.SmoothPlastic
	for _, tail in rig.Tails do
		tail.Color = tailColor
		tail.Material = tailMat
	end
	local showGlow = isBraking or (isReversing and isRunning)
	for _, glow in rig.TailGlows do
		glow.Enabled = showGlow
		glow.Color = tailColor
	end
	local revMat = if isReversing and isRunning then Enum.Material.Neon else Enum.Material.SmoothPlastic
	for _, rev in rig.Reverses do
		rev.Material = revMat
	end
	local headMat = if isRunning then Enum.Material.Neon else Enum.Material.SmoothPlastic
	for _, head in rig.Heads do
		head.Material = headMat
	end
	for _, beam in rig.HeadBeams do
		beam.Enabled = isRunning
	end
	local flameTrans = if isBoosting then 0.25 + 0.15 * math.sin(os.clock() * 48) else 1
	local flameMat = if isBoosting then Enum.Material.Neon else Enum.Material.SmoothPlastic
	for _, flame in rig.Flames do
		flame.Transparency = flameTrans
		flame.Material = flameMat
	end
	local trailColor = if surface == "Road" then SKID_ROAD else SKID_SAND
	for _, trail in rig.SkidTrails do
		trail.Color = trailColor
		trail.Enabled = showSkids
	end
end

local function setupCar(car: Instance)
	if car:IsA("Model") then
		cacheRig(car)
	end
	local prompt = promptOf(car)
	if not prompt then
		return
	end
	if isMine(car) then
		prompt.ActionText = Localization.format("Car.Drive")
		local id = car:GetAttribute("CarId")
		prompt.ObjectText = if type(id) == "string" then Localization.format(`Car.{id}`) else ""
	else
		prompt.Enabled = false
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Driving
---------------------------------------------------------------------------------------------------------------------

local groundRays = RaycastParams.new()
groundRays.FilterType = Enum.RaycastFilterType.Exclude

local function assistOf(car: Model): (VectorForce?, Torque?)
	local chassis = car.PrimaryPart
	local force = chassis and chassis:FindFirstChild("Assist")
	local torque = chassis and chassis:FindFirstChild("TurnAssist")
	return if force and force:IsA("VectorForce") then force else nil,
		if torque and torque:IsA("Torque") then torque else nil
end

local function stopAssist(car: Model)
	local force, torque = assistOf(car)
	if force then
		force.Force = Vector3.zero
	end
	if torque then
		torque.Torque = Vector3.zero
	end
end

type WheelSample = {
	Grounded: number,
	LeftComp: number,
	RightComp: number,
	Surface: CarRules.SurfaceKind,
}

local function sampleWheels(car: Model, chassis: BasePart, wheels: Instance, radius: number): WheelSample
	local cf = chassis.CFrame
	local down = -cf.UpVector
	local upOffset = cf.UpVector * 0.6
	local castLength = radius + 1.1
	local character = player.Character
	if character then
		groundRays.FilterDescendantsInstances = { car, character }
	else
		groundRays.FilterDescendantsInstances = { car }
	end

	local grounded = 0
	local leftComp = 0
	local rightComp = 0
	local leftCount = 0
	local rightCount = 0
	local roadHits = 0
	local rockHits = 0
	local sandHits = 0

	for _, wheel in wheels:GetChildren() do
		local tire = wheel:FindFirstChild("Wheel")
		if tire and tire:IsA("BasePart") then
			local hit = workspace:Raycast(tire.Position + upOffset, down * castLength, groundRays)
			local comp = 0
			if hit then
				grounded += 1
				comp = math.clamp(1 - (hit.Distance - 0.6) / (radius + 0.5), 0, 1)
				local kind = CarRules.surfaceFromHit(hit.Material.Name, hit.Instance.Name)
				if kind == "Road" then
					roadHits += 1
				elseif kind == "Rock" then
					rockHits += 1
				else
					sandHits += 1
				end
			end
			if wheel.Name == "FL" or wheel.Name == "RL" then
				leftComp += comp
				leftCount += 1
			else
				rightComp += comp
				rightCount += 1
			end
		end
	end

	local surface: CarRules.SurfaceKind = "Sand"
	if roadHits >= 2 or (roadHits > 0 and roadHits >= sandHits and roadHits >= rockHits) then
		surface = "Road"
	elseif rockHits >= 2 or (rockHits > 0 and rockHits > sandHits) then
		surface = "Rock"
	end

	return {
		Grounded = grounded,
		LeftComp = if leftCount > 0 then leftComp / leftCount else 0,
		RightComp = if rightCount > 0 then rightComp / rightCount else 0,
		Surface = surface,
	}
end

local function sendDriveState(boosting: boolean, braking: boolean)
	if boosting == lastSentBoost and braking == lastSentBrake then
		return
	end
	lastSentBoost = boosting
	lastSentBrake = braking
	Net.fire("SetDriveState", boosting, braking)
end

-- Sets the car's Assist force and TurnAssist torque for this frame (grip, downforce, anti-roll, drag, turn, air).
local function assist(
	car: Model,
	chassis: BasePart,
	stats: CarStats,
	forward: number,
	lateral: number,
	angle: number,
	throttle: number,
	handbrake: boolean,
	sample: WheelSample
)
	local force, torque = assistOf(car)
	local base = car:GetAttribute("WheelBase")
	local radius = car:GetAttribute("WheelRadius")
	local mass = tonumber(car:GetAttribute("Mass")) or chassis.AssemblyMass
	if not force or not torque or type(base) ~= "number" or type(radius) ~= "number" then
		return
	end
	local cf = chassis.CFrame
	local g = workspace.Gravity
	local inertia = CarRules.yawInertia(mass, chassis.Size.Z, chassis.Size.X)
	if sample.Grounded > 0 then
		local groundScale = sample.Grounded / 4
		local surf = CarRules.surfaceStats(sample.Surface, stats)
		local gripRate = stats.Grip * surf.GripScale * (if handbrake then stats.HandbrakeGripScale else 1)
		local side = CarRules.grip(lateral, gripRate, stats.GripLimit * g) * groundScale
		local down = CarRules.downforce(forward, stats.Downforce) * groundScale
		-- Extra rolling drag in loose sand when coasting so off-road feels heavier than packed dirt roads.
		local dragAccel = if math.abs(throttle) < 0.05
			then -forward * (stats.Coasting * 0.14) * surf.CoastScale * groundScale
			else 0
		force.Force = (cf.RightVector * side - cf.UpVector * down + cf.LookVector * dragAccel) * mass

		local currentYaw = chassis.AssemblyAngularVelocity:Dot(cf.UpVector)
		local turnMult = stats.TurnBoost * (if handbrake then stats.HandbrakeTurnBoost else 1)
		local targetYaw = CarRules.targetTurnRate(forward, angle, base * 2) * turnMult
		local turn = CarRules.turnAssist(targetYaw, currentYaw, stats.TurnResponse, stats.TurnLimit) * groundScale
		local roll = CarRules.antiRollTorque(sample.LeftComp, sample.RightComp, stats.AntiRoll, mass, g)
		torque.Torque = cf.UpVector * turn * inertia + cf.LookVector * roll
	else
		-- In the air: weighty self-levelling around the horizontal axes only.
		local spin = chassis.AssemblyAngularVelocity
		local tumble = spin - Vector3.yAxis * spin.Y
		local level = cf.UpVector:Cross(Vector3.yAxis) * stats.AirLevel - tumble * 2 * math.sqrt(stats.AirLevel)
		force.Force = Vector3.zero
		torque.Torque = level * inertia
	end
end

local function drive(car: Model, dt: number)
	local chassis = car.PrimaryPart
	local seat = car:FindFirstChild("DriverSeat")
	local wheels = car:FindFirstChild("Wheels")
	local id = car:GetAttribute("CarId")
	local radius = car:GetAttribute("WheelRadius")
	local stats = if type(id) == "string" then Config.Cars.Models[id] else nil
	if
		not chassis
		or not seat
		or not seat:IsA("VehicleSeat")
		or not wheels
		or not stats
		or type(radius) ~= "number"
	then
		return
	end

	local vel = chassis.AssemblyLinearVelocity
	local cf = chassis.CFrame
	local forward = vel:Dot(cf.LookVector)
	local lateral = vel:Dot(cf.RightVector)
	local stalled = car:GetAttribute("Stalled") == true
	local fuel = tonumber(car:GetAttribute("Fuel")) or 0
	local throttle = if stalled then 0 else seat.ThrottleFloat
	local steerInput = seat.SteerFloat
	smoothedSteer = CarRules.steerFollow(smoothedSteer, steerInput, stats.SteerResponse, stats.SteerRelease, dt)

	local handbrake = not stalled and InputController.isDown("Handbrake")
	local boosting = not stalled and fuel > 0 and throttle > 0.1 and not handbrake and InputController.isDown("Boost")
	local sample = sampleWheels(car, chassis, wheels, radius)
	local surf = CarRules.surfaceStats(sample.Surface, stats)

	local target, mode = CarRules.driveTarget(throttle, forward, stats, surf.SpeedScale, boosting)
	local isBraking = mode == "Brake" or handbrake
	local isReversing = throttle < -0.05 and forward <= 0.5
	local showSkids = sample.Grounded > 0
		and (handbrake or math.abs(lateral) > 8 or boosting or (sample.Surface == "Sand" and vel.Magnitude > 18))
	sendDriveState(boosting, isBraking)
	updateCarVisuals(car, isBraking, isReversing, not stalled, boosting, showSkids, sample.Surface)

	local rig = cacheRig(car)
	if rig.SteeringMotor and rig.BaseSteeringC0 then
		rig.SteeringMotor.C0 = rig.BaseSteeringC0 * CFrame.Angles(math.rad(smoothedSteer * 95), 0, 0)
	end

	local baseTorqueAttr = if boosting then car:GetAttribute("BoostTorque") else car:GetAttribute(`{mode}Torque`)
	local driveTorque = if type(baseTorqueAttr) == "number" then baseTorqueAttr else 0
	if mode == "Drive" then
		driveTorque *= CarRules.engineTorqueFactor(forward, stats.TopSpeed, stats.LowEndTorque)
	end
	local hbAttr = car:GetAttribute("HandbrakeTorque")
	local handbrakeTorque = if type(hbAttr) == "number" then hbAttr else driveTorque

	local angle = CarRules.steerAngle(smoothedSteer, forward, stats)
	local base = car:GetAttribute("WheelBase")
	for _, wheel in wheels:GetChildren() do
		local motor = wheel:FindFirstChild("Motor")
		if motor and motor:IsA("HingeConstraint") then
			local isRear = wheel.Name == "RL" or wheel.Name == "RR"
			if handbrake and isRear then
				motor.AngularVelocity = 0
				motor.MotorMaxTorque = handbrakeTorque
			else
				-- Each wheel at its own speed for the turn (inner wheels slower), so the wheels don't fight steering.
				local tire = wheel:FindFirstChild("Wheel")
				local factor = 1
				if tire and tire:IsA("BasePart") and type(base) == "number" then
					local at = cf:PointToObjectSpace(tire.Position)
					factor = CarRules.wheelFactor(angle, at.X, at.Z, base)
				end
				motor.AngularVelocity = CarRules.wheelSpin(target * factor, radius)
				motor.MotorMaxTorque = driveTorque
			end
		end
		local steerHinge = wheel:FindFirstChild("Steer")
		if steerHinge and steerHinge:IsA("HingeConstraint") then
			steerHinge.TargetAngle = angle
		end
	end

	if stalled then
		stopAssist(car)
	else
		assist(car, chassis, stats, forward, lateral, angle, throttle, handbrake, sample)
	end

	-- Landing and crash impact detection for camera shake / suspension feel.
	if sample.Grounded == 0 then
		airborneTime += dt
	else
		if prevGrounded == 0 and sample.Grounded >= 2 and airborneTime >= 0.12 and hadPrevVel then
			local impactDown = -prevVel.Y
			if impactDown >= stats.LandingJoltThreshold then
				telemetry.LastLandingImpact = impactDown
				telemetry.LandingSeq += 1
			end
		end
		airborneTime = 0
	end
	if hadPrevVel and dt > 0 and dt < 0.25 then
		local deltaV = vel - prevVel - Vector3.new(0, -workspace.Gravity * dt, 0)
		local shock = deltaV.Magnitude
		if shock > 18 then
			telemetry.CrashImpact = shock
			telemetry.CrashSeq += 1
		end
	end
	prevGrounded = sample.Grounded
	prevVel = vel
	hadPrevVel = true

	telemetry.Car = car
	telemetry.Speed = vel.Magnitude
	telemetry.ForwardSpeed = forward
	telemetry.LateralSpeed = lateral
	telemetry.TopSpeed = stats.TopSpeed
	telemetry.Steer = smoothedSteer
	telemetry.Throttle = throttle
	telemetry.Grounded = sample.Grounded
	telemetry.Surface = sample.Surface
	telemetry.Boosting = boosting
	telemetry.Handbrake = handbrake
	telemetry.Braking = isBraking
	telemetry.Stalled = stalled
	telemetry.AirborneTime = airborneTime
end

local function refreshHints()
	local panel = hintPanel
	if not panel then
		return
	end
	local touch = InputController.getDevice() == "Touch"
	hintRows.Interact.Visible = driving ~= nil
	hintRows.Boost.Visible = driving ~= nil
	hintRows.Handbrake.Visible = driving ~= nil
	hintRows.Flip.Visible = canFlip
	panel.Visible = not touch and (driving ~= nil or canFlip)
end

local function resetTelemetry()
	telemetry.Car = nil
	telemetry.Speed = 0
	telemetry.ForwardSpeed = 0
	telemetry.LateralSpeed = 0
	telemetry.Steer = 0
	telemetry.Throttle = 0
	telemetry.Grounded = 0
	telemetry.Surface = "Sand"
	telemetry.Boosting = false
	telemetry.Handbrake = false
	telemetry.Braking = false
	telemetry.Stalled = false
	telemetry.AirborneTime = 0
	airborneTime = 0
	prevGrounded = 4
	hadPrevVel = false
	smoothedSteer = 0
	sendDriveState(false, false)
end

local function setDriving(car: Model?)
	if car == driving then
		return
	end
	local previous = driving
	if previous and previous.Parent then
		stopAssist(previous)
	end
	driving = car
	if car == nil then
		resetTelemetry()
	end
	local h = humanoid()
	if h then
		h:SetStateEnabled(Enum.HumanoidStateType.Jumping, car == nil)
	end
	local mine = car or myCar()
	local prompt = mine and promptOf(mine)
	if prompt then
		prompt.Enabled = car == nil
	end
	InputController.setVisible("Interact", car ~= nil)
	InputController.setVisible("Boost", car ~= nil)
	InputController.setVisible("Handbrake", car ~= nil)
	refreshHints()
end

local function setCanFlip(state: boolean)
	if state == canFlip then
		return
	end
	canFlip = state
	InputController.setVisible("Flip", state)
	refreshHints()
end

local function refreshRemoteLights(dt: number)
	lightTimer += dt
	if lightTimer < LIGHT_REFRESH then
		return
	end
	lightTimer = 0
	for _, otherCar in CollectionService:GetTagged("Car") do
		if otherCar:IsA("Model") and otherCar ~= driving and otherCar.PrimaryPart then
			local seat = otherCar:FindFirstChild("DriverSeat")
			local running = seat ~= nil
				and seat:IsA("VehicleSeat")
				and seat.Occupant ~= nil
				and otherCar:GetAttribute("Stalled") ~= true
			local braking = otherCar:GetAttribute("Braking") == true
			local boosting = otherCar:GetAttribute("Boosting") == true
			local chassis = otherCar.PrimaryPart :: BasePart
			local vel = chassis.AssemblyLinearVelocity
			local reversing = vel:Dot(chassis.CFrame.LookVector) < -2
			local sliding = math.abs(vel:Dot(chassis.CFrame.RightVector)) > 8
			updateCarVisuals(otherCar, braking, reversing, running, boosting, running and (sliding or boosting), "Sand")
		end
	end
end

local function step(dt: number)
	local car = drivenCar()
	setDriving(car)
	if car then
		drive(car, dt)
	end
	refreshRemoteLights(dt)
	local mine = car or myCar()
	local chassis = mine and mine.PrimaryPart
	local h = humanoid()
	local root = h and h.RootPart
	local near = car ~= nil
		or (chassis ~= nil and root ~= nil and (root.Position - chassis.Position).Magnitude <= Config.Cars.FlipRange)
	setCanFlip(
		chassis ~= nil
			and near
			and CarRules.canFlip(
				chassis.CFrame.UpVector.Y,
				chassis.AssemblyLinearVelocity.Magnitude,
				Config.Cars.FlippedBelowUp,
				Config.Cars.FlipMaxSpeed
			)
	)
	-- The Spawn car button shows while you are on foot (and alive).
	local button, scale = spawnButton, spawnScale
	local onFoot = car == nil and h ~= nil and h.Health > 0
	if button and scale and button.Visible ~= onFoot then
		button.Visible = onFoot
		if onFoot then
			scale.Scale = 0.85
			TweenService:Create(scale, POP, { Scale = 1 }):Play()
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Hints and the Car menu screen
---------------------------------------------------------------------------------------------------------------------

local function buildHints()
	local gui = Kit.screen("CarHints", 3)
	gui.Enabled = true
	local panel = Kit.panel(
		gui,
		UDim2.fromScale(0.46, 0.055),
		UDim2.fromScale(0.5, 0.795),
		Vector2.new(0.5, 0.5),
		Vector2.new(560, 46)
	)
	panel.Name = "CarHints"
	panel.Visible = false
	local rowLayout = Kit.list(panel, Enum.FillDirection.Horizontal, UDim.new(0.025, 0))
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	for _, row in
		{
			{ "Interact", "Car.Exit" },
			{ "Boost", "Controls.Boost" },
			{ "Handbrake", "Controls.Handbrake" },
			{ "Flip", "Car.FlipHint" },
		}
	do
		local frame = Instance.new("Frame")
		frame.Name = row[1]
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(0.23, 1)
		frame.Visible = false
		local layout = Kit.list(frame, Enum.FillDirection.Horizontal, UDim.new(0.06, 0))
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		local hint = KeyHint.new(frame, row[1], UDim2.fromScale(0.28, 0.9))
		hint.LayoutOrder = 1
		local square = Instance.new("UIAspectRatioConstraint")
		square.Parent = hint
		local label = Kit.label(frame, Localization.format(row[2]), UDim2.fromScale(0.66, 0.85), 18)
		label.LayoutOrder = 2
		label.TextXAlignment = Enum.TextXAlignment.Left
		frame.Parent = panel
		hintRows[row[1]] = frame
	end
	hintPanel = panel
	InputController.DeviceChanged:Connect(refreshHints)
end

-- The Spawn car button: bottom center, with the key / gamepad hint for SpawnCar on its left (none on touch).
local function buildSpawnButton()
	local gui = Kit.screen("CarSpawn", 3)
	gui.Enabled = true
	local button = Kit.button(gui, Localization.format("Controls.SpawnCar"), UDim2.fromScale(0.2, 0.075))
	button.Name = "SpawnCar"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.92)
	button.BackgroundColor3 = Kit.Colors.Accent
	button.TextColor3 = Kit.Colors.OnAccent
	button.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(280, 60)
	limit.Parent = button
	local padding = button:FindFirstChildOfClass("UIPadding")
	if padding then
		padding.PaddingLeft = UDim.new(0.24, 0)
	end
	local hint = KeyHint.new(button, "SpawnCar", UDim2.fromScale(0.16, 0.8))
	hint.AnchorPoint = Vector2.new(0.5, 0.5)
	hint.Position = UDim2.fromScale(-0.14, 0.5)
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = hint
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.Activated:Connect(function()
		Net.fire("SpawnCar")
	end)
	spawnButton = button
	spawnScale = scale
end

---------------------------------------------------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------------------------------------------------

function CarController.Init(_self: any)
	InputController.setLabel("Interact", "Car.Exit")
	InputController.setVisible("Interact", false)
	InputController.setVisible("Boost", false)
	InputController.setVisible("Handbrake", false)
	InputController.setVisible("Flip", false)
end

function CarController.Start(_self: any)
	buildHints()
	buildSpawnButton()
	for _, car in CollectionService:GetTagged("Car") do
		setupCar(car)
	end
	CollectionService:GetInstanceAddedSignal("Car"):Connect(setupCar)
	CollectionService:GetInstanceRemovedSignal("Car"):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			rigCache[instance] = nil
		end
	end)
	InputController.ActionBegan:Connect(function(action: string)
		if action == "Interact" and driving then
			Net.fire("ExitCar")
		elseif action == "Flip" and canFlip then
			Net.fire("FlipCar")
		elseif action == "SpawnCar" and not driving then
			Net.fire("SpawnCar")
		end
	end)
	player.CharacterAdded:Connect(function()
		setDriving(nil)
	end)
	RunService.PreSimulation:Connect(step)
end

return CarController
