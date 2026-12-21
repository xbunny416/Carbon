--!strict
--[[
	DamageService — ramming and wrecks (bible §5.5; numbers in Config.Damage, math in Shared/DamageRules).
	Every Config.Damage.Tick seconds it looks at each car's velocity (the server sees what Roblox replicates):
	  - Two cars within ContactDistance that were closing in over RamThreshold and whose speed really changed
	    (MinJolt) have collided. The car driving at the other faster is the rammer; the other takes
	    (closing - RamThreshold) x RamFactor, the rammer RammerShare of that.
	  - A car that lost more than WorldThreshold speed in one check, and wasn't in a car hit, hit the world:
	    (speed lost - WorldThreshold) x WorldFactor.
	  - No damage inside the spawn center (Config.World.Map.CenterHalfSize), for SpawnProtection seconds after a car
	    appears, or more often than HitCooldown for the same pair / the same car against the world.
	Health is the car's Health attribute; at 0 CarService.wreck removes the car. Whoever wrecks a car gets a notice.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DamageRules = require(Shared:WaitForChild("DamageRules"))
local Net = require(Shared:WaitForChild("Net"))

local CarService = require(script.Parent:WaitForChild("CarService"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local DamageService = {}

local PRUNE_EVERY = 5 -- seconds between clean-ups of the cool-down table
local PRUNE_AGE = 10 -- cool-down entries older than this are dropped

type Sample = {
	Player: Player,
	Car: Model,
	Position: Vector3,
	Before: Vector3, -- velocity at the previous check
	Seen: number, -- when this car was first seen
}

type Track = { Velocity: Vector3, Seen: number }

local tracks: { [Model]: Track } = {}
local lastHit: { [string]: number } = {} -- pair or world key -> time of its last damage
local lastCarHit: { [Model]: number } = {} -- car -> when it last collided with another car (even if no damage)

local function number(car: Model, name: string): number
	local value = car:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local hitHandler: ((car: Model, amount: number) -> ())? = nil

-- Who shears parts off a car that survived a hit (Services/WreckService).
function DamageService.setHitHandler(handler: (car: Model, amount: number) -> ())
	hitHandler = handler
end

-- Takes `amount` of health off a car; at 0 it is wrecked (`attacker` is told). A hit that doesn't wreck it throws sparks
-- and dust where it happened (CarHit) and shears chunks off it.
local function hurt(player: Player, car: Model, amount: number, attacker: Player?)
	if amount <= 0 or car:GetAttribute("Wrecked") == true then
		return
	end
	local after = DamageRules.apply(number(car, "Health"), amount)
	car:SetAttribute("Health", after)
	if after > 0 then
		local chassis = car.PrimaryPart
		if chassis then
			Net.fireAll("CarHit", chassis.Position, math.clamp(amount / Config.Damage.MaxHit, 0, 1))
		end
		if hitHandler then
			hitHandler(car, amount)
		end
		return
	end
	if attacker and attacker ~= player then
		Net.fireClient("Notify", attacker, "Damage.YouWrecked", { player.DisplayName })
		Analytics.custom(attacker, "CarWreckedRival")
	end
	Analytics.custom(player, "CarWrecked")
	CarService.wreck(player, car)
end

-- Whether a car can't be hurt right now: in the spawn center, or just spawned.
local function safe(sample: Sample, now: number): boolean
	local map = Config.World.Map
	local at = sample.Position
	if DamageRules.inSafeZone(at.X - map.Origin[1], at.Z - map.Origin[3], map.CenterHalfSize) then
		return true
	end
	return now - sample.Seen < Config.Damage.SpawnProtection
end

local function ready(key: string, now: number): boolean
	return now - (lastHit[key] or -math.huge) >= Config.Damage.HitCooldown
end

local function pairKey(a: Player, b: Player): string
	return if a.UserId < b.UserId then `{a.UserId}|{b.UserId}` else `{b.UserId}|{a.UserId}`
end

local function step(now: number)
	local damage = Config.Damage
	local samples: { Sample } = {}
	local jolts: { [Model]: number } = {}
	local before: { [Model]: number } = {} -- ground speed at the previous check
	for player, car in CarService.all() do
		local chassis = car.PrimaryPart
		if chassis then
			local v = chassis.AssemblyLinearVelocity
			local track = tracks[car]
			if track then
				jolts[car] = Vector3.new(v.X - track.Velocity.X, 0, v.Z - track.Velocity.Z).Magnitude
				before[car] = Vector3.new(track.Velocity.X, 0, track.Velocity.Z).Magnitude
				table.insert(samples, {
					Player = player,
					Car = car,
					Position = chassis.Position,
					Before = track.Velocity,
					Seen = track.Seen,
				})
			end
			tracks[car] = { Velocity = v, Seen = if track then track.Seen else now }
		end
	end

	for i = 1, #samples do
		for j = i + 1, #samples do
			local a, b = samples[i], samples[j]
			local offset = b.Position - a.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			if offset.Magnitude <= damage.ContactDistance and flat.Magnitude > 0.001 then
				local n = flat.Unit
				local closing = DamageRules.closingSpeed(a.Before.X, a.Before.Z, b.Before.X, b.Before.Z, n.X, n.Z)
				local jolt = math.max(jolts[a.Car] or 0, jolts[b.Car] or 0)
				local key = pairKey(a.Player, b.Player)
				if DamageRules.isCollision(closing, jolt, damage) then
					-- The bounce is replicated a check or two later: it must not count as a crash into the world.
					lastCarHit[a.Car] = now
					lastCarHit[b.Car] = now
					local hitDamage, rammerDamage = DamageRules.ram(closing, damage)
					if hitDamage > 0 and ready(key, now) and not safe(a, now) and not safe(b, now) then
						lastHit[key] = now
						local aToward = DamageRules.toward(a.Before.X, a.Before.Z, n.X, n.Z)
						local bToward = DamageRules.toward(b.Before.X, b.Before.Z, -n.X, -n.Z)
						local rammer, victim = a, b
						if not DamageRules.firstRams(aToward, bToward) then
							rammer, victim = b, a
						end
						hurt(victim.Player, victim.Car, hitDamage, rammer.Player)
						hurt(rammer.Player, rammer.Car, rammerDamage, victim.Player)
					end
				end
			end
		end
	end

	for _, sample in samples do
		if now - (lastCarHit[sample.Car] or -math.huge) >= damage.HitCooldown then
			local impact = math.min(jolts[sample.Car] or 0, before[sample.Car] or 0)
			local amount = DamageRules.world(impact, damage)
			local key = `world|{sample.Player.UserId}`
			if amount > 0 and ready(key, now) and not safe(sample, now) then
				lastHit[key] = now
				hurt(sample.Player, sample.Car, amount, nil)
			end
		end
	end
end

-- Dev tools (Services/DevService): takes `amount` of health off a car as if it had been hit; at 0 it is wrecked.
function DamageService.hurt(player: Player, car: Model, amount: number)
	hurt(player, car, amount, nil)
end

--[[
	Blast damage from a wreck nearby (Services/WreckService): like a hit, but nobody is credited, and a car in the spawn
	center or one that has only just appeared is left alone. Never more than MaxHit.
]]
function DamageService.blast(player: Player, car: Model, amount: number)
	local chassis = car.PrimaryPart
	local track = tracks[car]
	if not chassis or not track or os.clock() - track.Seen < Config.Damage.SpawnProtection then
		return
	end
	local map = Config.World.Map
	local at = chassis.Position
	if DamageRules.inSafeZone(at.X - map.Origin[1], at.Z - map.Origin[3], map.CenterHalfSize) then
		return
	end
	hurt(player, car, math.min(amount, Config.Damage.MaxHit), nil)
end

-- Dev tools: forgets what the car was doing, so a teleport (a jump in position and a stop) is not counted as a crash;
-- the car also gets its spawn protection again.
function DamageService.forget(car: Model)
	tracks[car] = nil
	lastCarHit[car] = nil
end

-- Forgets cars that are gone and old cool-down entries.
local function prune(now: number)
	for car in tracks do
		if car.Parent == nil then
			tracks[car] = nil
			lastCarHit[car] = nil
		end
	end
	for key, at in lastHit do
		if now - at > PRUNE_AGE then
			lastHit[key] = nil
		end
	end
end

function DamageService.Start(_self: any)
	local elapsed = 0
	local sincePrune = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < Config.Damage.Tick then
			return
		end
		elapsed = 0
		local now = os.clock()
		step(now)
		sincePrune += Config.Damage.Tick
		if sincePrune >= PRUNE_EVERY then
			sincePrune = 0
			prune(now)
		end
	end)
end

return DamageService
