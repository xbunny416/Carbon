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
	-- The wreck explosion (Assets.VFX.CarExplosion, played by Controllers/WreckController): sizes in studs, times in s.
	Explosion = {
		Life = 4, -- seconds before the effect is removed
		FlashSize = 44,
		FlashTime = 0.25,
		FireSize = 28,
		FireTime = 0.7,
		SmokeSize = 18,
		SmokeRise = 20,
		SmokeTime = 2.6,
		ShardMin = 14, -- studs a shard flies sideways (random between these)
		ShardMax = 34,
		ShardLift = 12, -- studs it is thrown up
		ShardTime = 0.9,
	},
}
