--!strict
--[[
	DamageRules — the pure math behind ramming and wrecks (bible §5.5), used by Services/DamageService and its specs.
	Speeds are studs/s on the ground plane (x, z); directions are unit vectors (nx, nz). No Roblox instances.
]]
export type Tuning = {
	RamThreshold: number,
	RamFactor: number,
	RammerShare: number,
	WorldThreshold: number,
	WorldFactor: number,
	MaxHit: number,
	MaxCountedSpeed: number,
	MinDamage: number,
	MinJolt: number,
}

local DamageRules = {}

local function counted(speed: number, cap: number): number
	return math.min(math.max(speed, 0), cap)
end

--[[
	Damage from a car-to-car hit at `closing` speed: (the car that is hit, the rammer). The hit car takes
	(closing - RamThreshold) x RamFactor, capped at MaxHit; the rammer takes RammerShare of that. Anything below
	MinDamage counts as nothing.
]]
function DamageRules.ram(closing: number, t: Tuning): (number, number)
	local hit = math.clamp((counted(closing, t.MaxCountedSpeed) - t.RamThreshold) * t.RamFactor, 0, t.MaxHit)
	if hit < t.MinDamage then
		return 0, 0
	end
	return hit, hit * t.RammerShare
end

-- Damage from crashing into the world at `impact` speed: (impact - WorldThreshold) x WorldFactor, capped.
function DamageRules.world(impact: number, t: Tuning): number
	local damage = math.clamp((counted(impact, t.MaxCountedSpeed) - t.WorldThreshold) * t.WorldFactor, 0, t.MaxHit)
	return if damage < t.MinDamage then 0 else damage
end

-- How fast A and B come together along `n`, the unit direction from A toward B (positive = closing in).
function DamageRules.closingSpeed(ax: number, az: number, bx: number, bz: number, nx: number, nz: number): number
	return (ax - bx) * nx + (az - bz) * nz
end

-- A velocity's part along the unit direction `n`.
function DamageRules.toward(vx: number, vz: number, nx: number, nz: number): number
	return vx * nx + vz * nz
end

-- Whether two cars really collided: they were closing in fast enough AND one of them suddenly changed speed.
function DamageRules.isCollision(closing: number, jolt: number, t: Tuning): boolean
	return closing > t.RamThreshold and jolt >= t.MinJolt
end

-- Which car is the rammer: the first one when it drives at the other at least as fast as the other drives at it.
function DamageRules.firstRams(firstToward: number, secondToward: number): boolean
	return firstToward >= secondToward
end

-- Whether a spot is in the safe spawn center (x, z are studs from the map's middle; `half` = CenterHalfSize).
function DamageRules.inSafeZone(x: number, z: number, half: number): boolean
	return math.max(math.abs(x), math.abs(z)) < half
end

-- Health after taking `damage` (never below 0).
function DamageRules.apply(health: number, damage: number): number
	return math.max(0, health - damage)
end

-- Health as a share of the maximum (0 to 1).
function DamageRules.fraction(health: number, max: number): number
	return if max > 0 then math.clamp(health / max, 0, 1) else 0
end

return DamageRules
