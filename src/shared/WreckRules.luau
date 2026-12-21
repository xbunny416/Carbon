--!strict
--[[
	WreckRules — the pure math behind what a wrecked car turns into (bible §5.5, Services/WreckService): which chunk of
	the body a part belongs to, how hard each chunk is thrown, how far its blast reaches and how burnt a part looks.
]]
local WreckRules = {}

-- Which of `count` equal slices of [min, max] `value` falls in (0 = the first), always inside 0..count-1.
function WreckRules.slice(value: number, min: number, max: number, count: number): number
	if max <= min or count <= 1 then
		return 0
	end
	return math.clamp(math.floor((value - min) / (max - min) * count), 0, count - 1)
end

-- The chunk a body part belongs to: its (x, y, z) in the car's own space, the body spanning `lo`..`hi`, cut into
-- grid[1] x grid[2] x grid[3] chunks. Returns a key like "1,0,2".
function WreckRules.chunkKey(position: { number }, lo: { number }, hi: { number }, grid: { number }): string
	local cells = {}
	for axis = 1, 3 do
		cells[axis] = WreckRules.slice(position[axis], lo[axis], hi[axis], grid[axis])
	end
	return `{cells[1]},{cells[2]},{cells[3]}`
end

-- A chunk's launch from the unit numbers (0..1) `directionUnit` (which way around), `speedUnit` and `liftUnit` (how
-- hard): straight away from the middle if `awayX`, `awayZ` is a direction (else around by `directionUnit`), as
-- (vx, vy, vz) in studs/s.
function WreckRules.launch(
	awayX: number,
	awayZ: number,
	directionUnit: number,
	speedUnit: number,
	liftUnit: number,
	speedMin: number,
	speedMax: number,
	liftMin: number,
	liftMax: number
): (number, number, number)
	local length = math.sqrt(awayX * awayX + awayZ * awayZ)
	local dx, dz
	if length > 0.01 then
		dx, dz = awayX / length, awayZ / length
	else
		local angle = directionUnit * math.pi * 2
		dx, dz = math.cos(angle), math.sin(angle)
	end
	local speed = speedMin + (speedMax - speedMin) * speedUnit
	return dx * speed, liftMin + (liftMax - liftMin) * liftUnit, dz * speed
end

-- How much of a blast a car `distance` studs from it feels: 1 at the middle, 0 at `radius` and beyond.
function WreckRules.blastFalloff(distance: number, radius: number): number
	if radius <= 0 then
		return 0
	end
	return math.clamp(1 - distance / radius, 0, 1)
end

-- A colour channel (0..1) burnt toward soot by `amount` (0 = untouched, 1 = soot).
function WreckRules.scorch(channel: number, soot: number, amount: number): number
	return channel + (soot - channel) * math.clamp(amount, 0, 1)
end

-- How many chunks one hit of `damage` shears off: none under `minHit`, then one more for every `perChunk`, up to `max`.
function WreckRules.shearCount(damage: number, minHit: number, perChunk: number, max: number): number
	if damage < minHit or perChunk <= 0 then
		return 0
	end
	return math.min(max, 1 + math.floor((damage - minHit) / perChunk))
end

-- How likely the chunk in column cx and row cz is to shear: `edgeWeight` if it is on the outside of the grid across or along
-- the car (a bumper, a fender, a tailgate), 1 if it is inner (the cab, the middle).
function WreckRules.shearWeight(cx: number, cz: number, grid: { number }, edgeWeight: number): number
	local outside = cx == 0 or cx == grid[1] - 1 or cz == 0 or cz == grid[3] - 1
	return if outside then edgeWeight else 1
end

-- Picks an index of `weights` by the random number `unit` (0..1): the bigger the weight, the likelier. 0 if none.
function WreckRules.pick(weights: { number }, unit: number): number
	local total = 0
	for _, weight in weights do
		total += math.max(weight, 0)
	end
	if total <= 0 then
		return 0
	end
	local target = math.clamp(unit, 0, 1) * total
	local running = 0
	for index, weight in weights do
		running += math.max(weight, 0)
		if target < running then
			return index
		end
	end
	return #weights
end

-- How smoky and how burning a car at `fraction` of its health is, each 0..1 (0 = none): it smokes under `smokeBelow`,
-- worse the lower it goes, and flames up under `fireBelow`.
function WreckRules.damageFx(fraction: number, smokeBelow: number, fireBelow: number): (number, number)
	local smoke = if smokeBelow > 0 then math.clamp((smokeBelow - fraction) / smokeBelow, 0, 1) else 0
	local fire = if fireBelow > 0 then math.clamp((fireBelow - fraction) / fireBelow, 0, 1) else 0
	return smoke, fire
end

-- How many wrecks to remove before adding one more so that no more than `max` lie around.
function WreckRules.toRemove(count: number, max: number): number
	return math.max(0, count + 1 - math.max(max, 1))
end

return WreckRules
