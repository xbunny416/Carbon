--!strict
--[[
	CarRules — the pure math behind driving (bible §5.2), shared by CarService (server: spring and motor strengths)
	and CarController (client: what the wheels do this frame). No Roblox instances, so Lune specs test it.
	Cars face -Z; their wheels spin around +X; front wheels steer around +Y.
]]
local CarsConfig = require(script.Parent.Config.Cars)

type CarStats = CarsConfig.CarStats

export type DriveMode = "Drive" | "Brake" | "Coast"
export type SurfaceKind = "Road" | "Sand" | "Rock"
export type SurfaceStats = { SpeedScale: number, GripScale: number, CoastScale: number }

local CarRules = {}

-- Spring stiffness and damping so `wheels` springs hold up a car of `mass` sinking `sag` studs, with
-- `dampingRatio` of critical damping.
function CarRules.spring(
	mass: number,
	gravity: number,
	wheels: number,
	sag: number,
	dampingRatio: number
): (number, number)
	local load = mass / wheels
	local stiffness = load * gravity / sag
	local damping = dampingRatio * 2 * math.sqrt(stiffness * load)
	return stiffness, damping
end

-- Torque per wheel motor that pushes a car of `mass` with `acceleration` through wheels of `radius` (times `margin`).
function CarRules.wheelTorque(
	mass: number,
	acceleration: number,
	radius: number,
	wheels: number,
	margin: number
): number
	return mass * acceleration * radius / wheels * margin
end

--[[
	What the wheels should do for `throttle` (-1..1, the seat's ThrottleFloat) while the car rolls `forwardSpeed`
	along its front: the target speed (negative = reverse) and which torque to use. Pressing against the way the car
	rolls brakes before it reverses.
]]
function CarRules.drive(throttle: number, forwardSpeed: number, stats: CarStats): (number, DriveMode)
	if math.abs(throttle) < 0.05 then
		return 0, "Coast"
	elseif (throttle > 0 and forwardSpeed < -2) or (throttle < 0 and forwardSpeed > 2) then
		return 0, "Brake"
	elseif throttle > 0 then
		return stats.TopSpeed * math.min(throttle, 1), "Drive"
	end
	return stats.ReverseSpeed * math.max(throttle, -1), "Drive"
end

-- The wheel motor's angular velocity (rad/s) for a forward speed: rolling forward (-Z) spins the wheels the
-- negative way around +X.
function CarRules.wheelSpin(speed: number, radius: number): number
	return -speed / radius
end

-- Front wheel angle (degrees; positive turns left, the hinge's way) for `steer` (-1..1, positive = right) at `speed`.
function CarRules.steerAngle(steer: number, speed: number, stats: CarStats): number
	local t = math.clamp(math.abs(speed) / stats.TopSpeed, 0, 1)
	local max = stats.SteerAngle + (stats.SteerAngleAtTopSpeed - stats.SteerAngle) * t
	return -math.clamp(steer, -1, 1) * max
end

--[[
	The steering input the wheels actually follow: `current` moved toward `target` (-1..1, the keys / stick) over `dt`
	seconds. It builds up at `response` per second and eases back to center at `release` (counter-steering builds
	up). It is exponential, so it never overshoots: the raw keyboard input jumps 0 -> 1 -> 0 on a short tap, and
	feeding that step straight to the fast steering servo made the front wheels wiggle.
]]
function CarRules.steerFollow(current: number, target: number, response: number, release: number, dt: number): number
	local building = math.abs(target) > math.abs(current) or current * target < 0
	local rate = if building then response else release
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

--[[
	How fast one wheel should spin in a turn, as a share of the car's speed (an "electronic differential"): in a turn
	every wheel circles the same center, so the inner ones roll a shorter path. Forcing all four to the same speed
	makes them fight the turn (hard to steer, and stuck at low speed). `angle` is the front wheels' angle (degrees,
	positive = left, as steerAngle returns), (x, z) the wheel's place on the car (front = -Z), `base` the distance
	from the car's middle to each axle. The turn center sits level with the rear axle.
]]
function CarRules.wheelFactor(angle: number, x: number, z: number, base: number): number
	local tangent = math.tan(math.rad(math.abs(angle)))
	if tangent < 1e-3 then
		return 1
	end
	local radius = base * 2 / tangent
	local cx = if angle > 0 then -radius else radius -- a left turn circles a center on the car's left (-X)
	local function distance(px: number, pz: number): number
		return math.sqrt((px - cx) ^ 2 + (pz - base) ^ 2)
	end
	return distance(x, z) / distance(0, 0)
end

--[[
	Arcade helpers (all accelerations; multiply by mass / inertia for forces / torques). They run only while the car
	is on the ground (except airLevel), on the driver's client, through the car's Assist VectorForce and TurnAssist
	Torque (assets/cars/CarKit).
]]

-- Sideways acceleration that cancels `lateralSpeed` (studs/s, along the car's right) at `rate` per second, capped.
function CarRules.grip(lateralSpeed: number, rate: number, limit: number): number
	return math.clamp(-lateralSpeed * rate, -limit, limit)
end

-- Extra acceleration toward the ground at `speed` (studs/s): `perSpeed` studs/s² for every stud/s.
function CarRules.downforce(speed: number, perSpeed: number): number
	return math.abs(speed) * perSpeed
end

-- The turn rate (radians/s around the car's up, positive = left) the steering asks for: a car with wheels `length`
-- studs apart rolling `forwardSpeed` with front wheels at `angle` degrees (positive = left) — the bicycle model.
function CarRules.targetTurnRate(forwardSpeed: number, angle: number, length: number): number
	return forwardSpeed * math.tan(math.rad(angle)) / length
end

-- Turning acceleration (radians/s²) that moves the turn rate from `current` toward `target`, capped at `limit`.
function CarRules.turnAssist(target: number, current: number, response: number, limit: number): number
	return math.clamp((target - current) * response, -limit, limit)
end

-- Yaw moment of inertia of a box-shaped car (mass, length, width): how hard it is to turn around its up axis.
function CarRules.yawInertia(mass: number, length: number, width: number): number
	return mass * (length * length + width * width) / 12
end

-- Whether a car whose up direction has this Y part is upside down or on its side.
function CarRules.isFlipped(upY: number, flippedBelowUp: number): boolean
	return upY < flippedBelowUp
end

-- Whether a car can be turned back over now: upside down and (almost) stopped.
function CarRules.canFlip(upY: number, speed: number, flippedBelowUp: number, maxSpeed: number): boolean
	return CarRules.isFlipped(upY, flippedBelowUp) and speed <= maxSpeed
end

-- Classifies the ground part under a wheel into Road, Rock or Sand.
function CarRules.surfaceFromHit(materialName: string, partName: string): SurfaceKind
	if materialName == "Ground" or partName == "Road" or partName == "Rut" or partName == "RingRoad" then
		return "Road"
	elseif
		materialName == "Sandstone"
		or materialName == "Slate"
		or materialName == "Concrete"
		or materialName == "Rock"
	then
		return "Rock"
	end
	return "Sand"
end

-- Returns speed, grip and rolling-drag multipliers for a ground surface.
function CarRules.surfaceStats(kind: SurfaceKind, stats: CarStats): SurfaceStats
	if kind == "Road" then
		return {
			SpeedScale = stats.RoadSpeedScale,
			GripScale = stats.RoadGripScale,
			CoastScale = stats.RoadCoastScale,
		}
	elseif kind == "Rock" then
		return {
			SpeedScale = stats.RockSpeedScale,
			GripScale = stats.RockGripScale,
			CoastScale = stats.RockCoastScale,
		}
	end
	return {
		SpeedScale = stats.SandSpeedScale,
		GripScale = stats.SandGripScale,
		CoastScale = stats.SandCoastScale,
	}
end

-- Low-end launch torque multiplier: strong pull off the line, tapering smoothly to 1 at top speed.
function CarRules.engineTorqueFactor(forwardSpeed: number, topSpeed: number, lowEndTorque: number): number
	if topSpeed <= 0 or lowEndTorque <= 1 then
		return 1
	end
	local t = math.clamp(math.abs(forwardSpeed) / topSpeed, 0, 1)
	local falloff = (1 - t) * (1 - t)
	return 1 + (lowEndTorque - 1) * falloff
end

-- Target wheel speed and drive mode accounting for surface speed scaling and Boost.
function CarRules.driveTarget(
	throttle: number,
	forwardSpeed: number,
	stats: CarStats,
	speedScale: number,
	boosting: boolean
): (number, DriveMode)
	local baseSpeed: number, mode: DriveMode = CarRules.drive(throttle, forwardSpeed, stats)
	-- Braking and coasting have a target of 0, so scaling changes nothing there; only a forward target (> 0) boosts.
	local scale = speedScale
	if boosting and baseSpeed > 0 then
		scale *= stats.BoostSpeedMultiplier
	end
	return baseSpeed * scale, mode
end

-- Sway-bar roll torque around LookVector: lifts the compressed side and settles the extended side.
function CarRules.antiRollTorque(
	leftCompression: number,
	rightCompression: number,
	stiffness: number,
	mass: number,
	gravity: number
): number
	local diff = math.clamp(leftCompression - rightCompression, -1, 1)
	return diff * stiffness * mass * gravity
end

-- Dynamic camera field of view for current forward speed and boost state.
function CarRules.targetFov(
	baseFov: number,
	maxSpeedFov: number,
	boostFov: number,
	speed: number,
	topSpeed: number,
	boosting: boolean
): number
	local ratio = if topSpeed > 0 then math.clamp(math.abs(speed) / topSpeed, 0, 1.35) else 0
	local speedFov = baseFov + (maxSpeedFov - baseFov) * math.min(ratio, 1)
	if boosting then
		local extra = math.clamp((ratio - 0.5) / 0.85, 0.35, 1)
		return speedFov + (boostFov - maxSpeedFov) * extra
	end
	return speedFov
end

return CarRules
