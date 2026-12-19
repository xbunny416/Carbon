--!strict
--[[
	Cars (bible §5.2): how each car drives, the starter car, and the rules for flipping and spawning.
	Speeds are studs/s, accelerations studs/s², angles degrees. Every Models entry needs a builder in
	assets/cars/<Name>.luau (`lune run assets/build` makes ReplicatedStorage.Assets.Models.Cars.<Name>). Tank is the
	fuel tank (bible §5.3); Health is for ramming (build order 1.5).
]]
export type CarStats = {
	TopSpeed: number, -- forward
	ReverseSpeed: number,
	Acceleration: number, -- what the motors can give the car
	Braking: number, -- pressing against the way the car rolls
	Coasting: number, -- slowdown with no throttle
	SteerAngle: number, -- front wheel angle at a standstill...
	SteerAngleAtTopSpeed: number, -- ...shrinking to this at top speed, so fast turns don't roll the car
	SteerSpeed: number, -- how fast the front wheels turn (degrees/s)
	SteerResponse: number, -- how fast the steering input builds up from the keys / stick (per second; lower = softer)
	SteerRelease: number, -- how fast it returns to center when you let go (per second); a tap is a soft bump, no wiggle
	Sag: number, -- studs the springs sink under the car's weight
	DampingRatio: number, -- 0 = bouncy, 1 = no bounce
	-- Arcade driving helpers (run by the driver's client while driving; Shared/CarRules):
	Grip: number, -- how fast sideways sliding is cancelled (per second; 0 = slide like ice)
	GripLimit: number, -- most sideways push the grip may give, in g (keeps big crashes physical)
	Downforce: number, -- extra push to the ground per stud/s of speed (studs/s²)
	TurnResponse: number, -- how fast the car reaches the turn rate the steering asks for (per second)
	TurnBoost: number, -- the turn assist aims this many times tighter than the front wheels alone (arcade turning)
	TurnLimit: number, -- most turning push the assist may give (radians/s²)
	AirLevel: number, -- how strongly the car levels itself in the air (per second²; 0 = off)
	FrontTireFriction: number, -- tire grip; less at the rear than the front makes the car turn in easily
	RearTireFriction: number,
	-- Weighty off-road, surface, handbrake and boost tuning (all positive numbers; cars.spec checks every field):
	AntiRoll: number, -- sway-bar roll resistance from left/right wheel travel difference
	LowEndTorque: number, -- launch torque multiplier at standstill, tapering to 1 at TopSpeed
	BoostSpeedMultiplier: number, -- top speed multiplier while boosting
	BoostTorqueMultiplier: number, -- acceleration torque multiplier while boosting
	HandbrakeGripScale: number, -- lateral grip scale while holding Handbrake (lets the rear kick out)
	HandbrakeTurnBoost: number, -- yaw turn-in multiplier while holding Handbrake
	HandbrakeBrakeScale: number, -- rear braking torque share while holding Handbrake
	RoadSpeedScale: number, -- surface top-speed multiplier on packed dirt roads
	RoadGripScale: number, -- surface lateral grip multiplier on packed dirt roads
	RoadCoastScale: number, -- surface rolling drag multiplier on packed dirt roads
	SandSpeedScale: number, -- surface top-speed multiplier on loose desert sand
	SandGripScale: number, -- surface lateral grip multiplier on loose desert sand
	SandCoastScale: number, -- surface rolling drag multiplier on loose desert sand
	RockSpeedScale: number, -- surface top-speed multiplier on rock / mesas
	RockGripScale: number, -- surface lateral grip multiplier on rock / mesas
	RockCoastScale: number, -- surface rolling drag multiplier on rock / mesas
	LandingJoltThreshold: number, -- downward landing speed (studs/s) that triggers suspension camera thud
	Tank: number,
	Health: number,
}

export type CameraConfig = {
	BaseFov: number,
	MaxSpeedFov: number,
	BoostFov: number,
	FovLerp: number,
	OrbitGraceSeconds: number,
	LookAhead: number,
	GForceLag: number,
	TerrainShake: number,
	LandingShake: number,
	CrashShake: number,
	ShakeDecay: number,
	SpeedDisplayScale: number,
}

type CarsConfig = {
	Starter: string,
	Order: { string }, -- the order the cars are listed in the Cars menu (every Models key exactly once)
	Models: { [string]: CarStats },
	MotorMargin: number,
	FlippedBelowUp: number,
	FlipMaxSpeed: number,
	FlipDelay: number,
	FlipLift: number,
	FlipRange: number,
	SpawnCooldown: number,
	RespawnFuel: number,
	SpawnSide: number,
	ExitSide: number,
	EnterRange: number,
	Camera: CameraConfig,
}

local Cars: CarsConfig = {
	Starter = "RustyPickup",
	Order = { "RustyPickup", "DesertBuggy", "HeavyTruck" },
	Models = {
		RustyPickup = {
			TopSpeed = 62,
			ReverseSpeed = 22,
			Acceleration = 26,
			Braking = 52,
			Coasting = 5,
			SteerAngle = 42,
			SteerAngleAtTopSpeed = 24,
			SteerSpeed = 280,
			SteerResponse = 14,
			SteerRelease = 10,
			Sag = 0.65,
			DampingRatio = 0.45,
			Grip = 3.8,
			GripLimit = 1.05,
			Downforce = 0.55,
			TurnResponse = 8.5,
			TurnBoost = 1.25,
			TurnLimit = 15,
			AirLevel = 4.5,
			FrontTireFriction = 1.4,
			RearTireFriction = 0.9,
			AntiRoll = 0.55,
			LowEndTorque = 1.25,
			BoostSpeedMultiplier = 1.35,
			BoostTorqueMultiplier = 1.45,
			HandbrakeGripScale = 0.28,
			HandbrakeTurnBoost = 1.45,
			HandbrakeBrakeScale = 0.6,
			RoadSpeedScale = 1.0,
			RoadGripScale = 1.15,
			RoadCoastScale = 0.8,
			SandSpeedScale = 0.88,
			SandGripScale = 0.82,
			SandCoastScale = 1.5,
			RockSpeedScale = 0.94,
			RockGripScale = 0.95,
			RockCoastScale = 1.1,
			LandingJoltThreshold = 14,
			Tank = 100,
			Health = 100,
		},
		-- Light, quick and twitchy; small tank, easy to wreck (the best sand speed).
		DesertBuggy = {
			TopSpeed = 74,
			ReverseSpeed = 24,
			Acceleration = 32,
			Braking = 54,
			Coasting = 5,
			SteerAngle = 44,
			SteerAngleAtTopSpeed = 26,
			SteerSpeed = 300,
			SteerResponse = 16,
			SteerRelease = 12,
			Sag = 0.6,
			DampingRatio = 0.5,
			Grip = 3.4,
			GripLimit = 1.0,
			Downforce = 0.5,
			TurnResponse = 9,
			TurnBoost = 1.3,
			TurnLimit = 16,
			AirLevel = 4,
			FrontTireFriction = 1.35,
			RearTireFriction = 0.85,
			AntiRoll = 0.45,
			LowEndTorque = 1.2,
			BoostSpeedMultiplier = 1.3,
			BoostTorqueMultiplier = 1.4,
			HandbrakeGripScale = 0.3,
			HandbrakeTurnBoost = 1.5,
			HandbrakeBrakeScale = 0.6,
			RoadSpeedScale = 1.0,
			RoadGripScale = 1.1,
			RoadCoastScale = 0.8,
			SandSpeedScale = 0.94,
			SandGripScale = 0.9,
			SandCoastScale = 1.3,
			RockSpeedScale = 0.95,
			RockGripScale = 0.95,
			RockCoastScale = 1.1,
			LandingJoltThreshold = 14,
			Tank = 70,
			Health = 70,
		},
		-- Slow, tough and steady; a huge tank and a lot of health, heavy in sand and hard to turn.
		HeavyTruck = {
			TopSpeed = 50,
			ReverseSpeed = 18,
			Acceleration = 17,
			Braking = 42,
			Coasting = 6,
			SteerAngle = 36,
			SteerAngleAtTopSpeed = 20,
			SteerSpeed = 240,
			SteerResponse = 11,
			SteerRelease = 8,
			Sag = 0.85,
			DampingRatio = 0.55,
			Grip = 4.6,
			GripLimit = 1.2,
			Downforce = 0.7,
			TurnResponse = 7,
			TurnBoost = 1.15,
			TurnLimit = 11,
			AirLevel = 5,
			FrontTireFriction = 1.5,
			RearTireFriction = 1.1,
			AntiRoll = 0.75,
			LowEndTorque = 1.6,
			BoostSpeedMultiplier = 1.22,
			BoostTorqueMultiplier = 1.6,
			HandbrakeGripScale = 0.35,
			HandbrakeTurnBoost = 1.3,
			HandbrakeBrakeScale = 0.6,
			RoadSpeedScale = 1.0,
			RoadGripScale = 1.1,
			RoadCoastScale = 0.8,
			SandSpeedScale = 0.85,
			SandGripScale = 0.8,
			SandCoastScale = 1.7,
			RockSpeedScale = 0.93,
			RockGripScale = 0.95,
			RockCoastScale = 1.1,
			LandingJoltThreshold = 18,
			Tank = 140,
			Health = 160,
		},
	},
	-- Motor torque is worked out from the car's mass and Acceleration, times this (covers the driver, slopes, sand).
	MotorMargin = 2.2,
	-- Upside down (or on its side) when the car's up direction points up less than this (1 = upright, -1 = roof).
	FlippedBelowUp = 0.3,
	FlipMaxSpeed = 5, -- only a car that has (almost) stopped can be flipped
	FlipDelay = 1, -- seconds between pressing Flip and the car turning over
	FlipLift = 4, -- studs the car is lifted when righted
	FlipRange = 30, -- studs: the owner can flip it from this close, not only from the seat
	SpawnCooldown = 15, -- seconds between two Spawn car presses
	RespawnFuel = 25, -- a car spawned again keeps the old car's fuel, but gets at least this much
	SpawnSide = 9, -- studs beside you where a spawned car appears
	ExitSide = 5, -- studs to the car's left where the driver lands when getting out
	EnterRange = 16, -- studs: the server's limit for the Drive prompt (a bit more than the prompt's own range)
	Camera = {
		BaseFov = 70,
		MaxSpeedFov = 84,
		BoostFov = 92,
		FovLerp = 6,
		OrbitGraceSeconds = 1.1,
		LookAhead = 2.6,
		GForceLag = 0.75,
		TerrainShake = 0.2,
		LandingShake = 0.65,
		CrashShake = 0.85,
		ShakeDecay = 5.5,
		SpeedDisplayScale = 1.1, -- studs/s -> MPH display scale
	},
}

return Cars
