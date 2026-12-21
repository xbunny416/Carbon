--!strict
--[[
	Damage (bible §5.5): ramming and wrecks. Services/DamageService watches every car on the server (20 times a second)
	and works damage out from the velocities Roblox replicates; Shared/DamageRules is the math. Speeds are studs/s.
	A car's Health comes from Config.Cars.Models[...].Health; at 0 it is wrecked (CarService.wreck).
]]
return {
	Tick = 0.05, -- seconds between damage checks on the server
	RamThreshold = 20, -- closing speed between two cars below which a bump does nothing
	RamFactor = 1.5, -- the car that is hit takes (closing speed - RamThreshold) x this
	RammerShare = 0.3, -- the rammer takes this share of that damage
	WorldThreshold = 40, -- speed lost in one check hitting rocks / walls before it hurts
	WorldFactor = 0.5, -- a crash into the world does (speed - WorldThreshold) x this
	MaxHit = 60, -- most one hit can do (sanity cap: a head-on boost crash can't wreck a full car in one go)
	MaxCountedSpeed = 140, -- speeds above this count as this (lag spikes and teleports can't do crazy damage)
	MinDamage = 1, -- hits that would do less than this are ignored
	MinJolt = 12, -- a car must really change speed this much in one check, so near misses and hard turns don't count
	ContactDistance = 24, -- studs between two car centers for a hit (nose to nose is ~22)
	HitCooldown = 0.8, -- seconds before the same pair (or the same car against the world) can hurt again
	SpawnProtection = 3, -- seconds a new car can't be hurt
	LowFraction = 0.3, -- the health bar turns red below this share
	-- The wreck explosion (Assets.VFX.CarExplosion, played by Controllers/WreckController): fire, smoke and sparks are
	-- particles, this is the rest. Studs, seconds.
	Explosion = {
		Life = 9, -- seconds before the effect is removed (the black smoke lasts longest)
		LightBrightness = 4, -- the flash of light on the sand and the cars around
		LightRange = 55,
		LightTime = 0.6, -- seconds the flash takes to fade
		ShakeRadius = 170, -- the camera shakes within this many studs of the blast...
		ShakeStrength = 1, -- ...by this much (0..1) at the blast, less further out
	},
	-- Crash chaos on every hit (Services/WreckService.shear, Controllers/CrashController): a hard hit shears chunks of
	-- body off the car, which fly away and lie there for a while, and throws sparks and dust where it happened.
	Shear = {
		MinHit = 8, -- health a hit must take off before anything shears off
		PerChunk = 14, -- one more chunk for every this much more damage...
		MaxChunks = 3, -- ...up to this many in one hit
		SpeedMin = 25, -- studs/s a sheared chunk flies away (sideways)...
		SpeedMax = 60,
		LiftMin = 14, -- ...and up
		LiftMax = 38,
		Spin = 7, -- rad/s of random tumble
		MaxLoose = 24, -- sheared chunks lying around at once (the oldest vanishes first)
		LooseLife = 30, -- seconds a sheared chunk lies there
		EdgeWeight = 3, -- chunks on the outside of the car are this many times likelier to shear than inner ones
	},
	-- A hit's sparks and dust (Assets.VFX.CarHit) and the camera jolt of one near you.
	Hit = {
		ShakeRadius = 90, -- studs
		ShakeStrength = 0.4, -- trauma (0..1) at the hit for the hardest hit (MaxHit), less for softer ones and further out
	},
	-- A damaged car smokes below SmokeBelow of its health and burns below FireBelow (Assets.VFX.DamageFx).
	Smoke = {
		SmokeBelow = 0.5,
		FireBelow = 0.25,
		SmokeRateMin = 4, -- particles per second just under SmokeBelow...
		SmokeRateMax = 22, -- ...and at the edge of a wreck
		FlameRate = 26, -- flames per second once it burns
		HoodAhead = 0.3, -- where the smoke comes from, as a share of the chassis length ahead of its middle
		HoodHeight = 2.4, -- studs above the chassis
	},
	-- What is left of a wrecked car (Services/WreckService, Shared/WreckRules): it is blown apart with real physics
	-- into the hull, chunks of body and loose wheels, scorched and burning, and lies there for Life seconds.
	Wreck = {
		Life = 24, -- seconds a wreck stays before it is removed
		BurnLife = 18, -- seconds its fire burns (never longer than Life)
		MaxWrecks = 4, -- wrecks that may lie around at once; the oldest goes first
		GridX = 3, -- the body is cut into GridX x GridY x GridZ chunks (across, up, along the car)...
		GridY = 2,
		GridZ = 4, -- ...and every chunk but the one holding the hull flies off
		ChassisLift = 95, -- studs/s the hull is thrown up (gravity is 196 studs/s², so ~23 studs high)
		ChassisDrift = 28, -- studs/s it is thrown sideways at most
		ChassisSpin = 14, -- rad/s of random tumble
		ChunkSpeedMin = 40, -- studs/s a chunk or wheel flies sideways, away from the middle
		ChunkSpeedMax = 100,
		ChunkLiftMin = 45, -- studs/s it is thrown up
		ChunkLiftMax = 115,
		ChunkSpin = 9, -- rad/s of random tumble
		Soot = 0.8, -- how far every part is darkened toward soot (0 = untouched, 1 = black)
		SmallPart = 6, -- studs³: smaller parts of a chunk don't collide (trim)
		BlastDelay = 0.2, -- seconds after the wreck before its blast reaches other cars (a ripple, not one flash)
		BlastRadius = 55, -- studs: cars inside it are hit
		BlastDamage = 32, -- health taken at the middle, falling off to 0 at the edge (less than MaxHit)
		BlastPush = 70, -- studs/s a car at the middle is shoved away, falling off the same way
	},
}
