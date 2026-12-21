--!strict
-- What a wrecked car turns into (Shared/WreckRules, Config.Damage.Wreck; bible §5.5).
local Roblox = require("../roblox")
local expect = require("../expect")

local Shared = Roblox.game.ReplicatedStorage.Shared
local Config = Roblox.require(Shared.Config)
local WreckRules = Roblox.require(Shared.WreckRules)

local wreck = Config.Damage.Wreck
local grid = { wreck.GridX, wreck.GridY, wreck.GridZ }

local function near(a: number, b: number, label: string)
	expect.truthy(math.abs(a - b) < 1e-9, `{label}: {a} vs {b}`)
end

return {
	["a value falls in one of the equal slices, never outside them"] = function()
		expect.equal(WreckRules.slice(0, 0, 10, 2), 0, "start")
		expect.equal(WreckRules.slice(4.9, 0, 10, 2), 0, "just under the middle")
		expect.equal(WreckRules.slice(5, 0, 10, 2), 1, "the middle goes up")
		expect.equal(WreckRules.slice(10, 0, 10, 2), 1, "the end stays in the last slice")
		expect.equal(WreckRules.slice(-3, 0, 10, 3), 0, "below the range")
		expect.equal(WreckRules.slice(99, 0, 10, 3), 2, "above the range")
		expect.equal(WreckRules.slice(4, 3, 3, 3), 0, "an empty range")
		expect.equal(WreckRules.slice(4, 0, 10, 1), 0, "one slice")
	end,
	["a body is cut into GridX x GridY x GridZ chunks and the middle of every cell has its own key"] = function()
		local lo, hi = { -4, 0, -10 }, { 4, 6, 10 }
		local keys: { [string]: boolean } = {}
		local total = 0
		for cx = 0, grid[1] - 1 do
			for cy = 0, grid[2] - 1 do
				for cz = 0, grid[3] - 1 do
					local at = {
						lo[1] + (cx + 0.5) / grid[1] * (hi[1] - lo[1]),
						lo[2] + (cy + 0.5) / grid[2] * (hi[2] - lo[2]),
						lo[3] + (cz + 0.5) / grid[3] * (hi[3] - lo[3]),
					}
					local key = WreckRules.chunkKey(at, lo, hi, grid)
					expect.equal(key, `{cx},{cy},{cz}`, "the middle of a cell is in that cell")
					if not keys[key] then
						keys[key] = true
						total += 1
					end
				end
			end
		end
		expect.equal(total, wreck.GridX * wreck.GridY * wreck.GridZ, "every chunk is reachable")
		expect.equal(WreckRules.chunkKey({ 0, 0, 0 }, lo, hi, { 1, 1, 1 }), "0,0,0", "no cuts, one chunk")
	end,
	["a launch goes straight away from the middle, between the speed and lift limits"] = function()
		local vx, vy, vz = WreckRules.launch(3, 0, 0.5, 0, 0, 40, 100, 45, 115)
		near(vx, 40, "slowest, along +X")
		near(vy, 45, "lowest lift")
		near(vz, 0, "no sideways drift")
		vx, vy, vz = WreckRules.launch(0, -2, 0.5, 1, 1, 40, 100, 45, 115)
		near(vx, 0, "no X")
		near(vy, 115, "highest lift")
		near(vz, -100, "fastest, along -Z")
	end,
	["a chunk right in the middle still flies, in a direction chosen by the random number"] = function()
		local vx, _, vz = WreckRules.launch(0, 0, 0.25, 0.5, 0.5, 40, 100, 45, 115)
		near(math.sqrt(vx * vx + vz * vz), 70, "mid speed")
		local ax = WreckRules.launch(0, 0, 0, 0.5, 0.5, 40, 100, 45, 115)
		local bx = WreckRules.launch(0, 0, 0.5, 0.5, 0.5, 40, 100, 45, 115)
		expect.truthy(math.abs(ax - bx) > 1, "different random numbers fly different ways")
	end,
	["the blast is full at the middle and gone at the radius"] = function()
		near(WreckRules.blastFalloff(0, 55), 1, "at the middle")
		near(WreckRules.blastFalloff(27.5, 55), 0.5, "halfway")
		near(WreckRules.blastFalloff(55, 55), 0, "at the edge")
		near(WreckRules.blastFalloff(200, 55), 0, "far away")
		near(WreckRules.blastFalloff(5, 0), 0, "no radius, no blast")
		near(
			wreck.BlastDamage * WreckRules.blastFalloff(0.5 * wreck.BlastRadius, wreck.BlastRadius),
			wreck.BlastDamage / 2,
			"half way, half the damage"
		)
	end,
	["scorching moves a colour toward soot and never past it"] = function()
		near(WreckRules.scorch(0.8, 0.1, 0), 0.8, "untouched")
		near(WreckRules.scorch(0.8, 0.1, 1), 0.1, "all the way")
		near(WreckRules.scorch(0.8, 0.1, 0.5), 0.45, "halfway")
		near(WreckRules.scorch(0.8, 0.1, 5), 0.1, "never past soot")
		near(WreckRules.scorch(0.8, 0.1, -1), 0.8, "never backwards")
	end,
	["a hit shears off nothing when soft, then one more chunk per PerChunk of damage, up to the cap"] = function()
		local shear = Config.Damage.Shear
		expect.equal(
			WreckRules.shearCount(shear.MinHit - 0.1, shear.MinHit, shear.PerChunk, shear.MaxChunks),
			0,
			"a soft hit"
		)
		expect.equal(
			WreckRules.shearCount(shear.MinHit, shear.MinHit, shear.PerChunk, shear.MaxChunks),
			1,
			"just hard enough"
		)
		expect.equal(
			WreckRules.shearCount(shear.MinHit + shear.PerChunk, shear.MinHit, shear.PerChunk, shear.MaxChunks),
			math.min(2, shear.MaxChunks),
			"one more per PerChunk"
		)
		expect.equal(
			WreckRules.shearCount(10000, shear.MinHit, shear.PerChunk, shear.MaxChunks),
			shear.MaxChunks,
			"capped"
		)
		expect.equal(WreckRules.shearCount(50, 8, 0, 3), 0, "no PerChunk, no shearing")
		expect.truthy(shear.MinHit < Config.Damage.MaxHit, "a hard enough hit exists")
		expect.truthy(shear.SpeedMin < shear.SpeedMax and shear.LiftMin < shear.LiftMax, "ranges")
		expect.truthy(shear.EdgeWeight >= 1 and shear.MaxLoose >= shear.MaxChunks, "weights and caps")
	end,
	["bumpers and fenders on the outside of the car shear before the cab"] = function()
		expect.equal(WreckRules.shearWeight(0, 1, grid, 3), 3, "the left side")
		expect.equal(WreckRules.shearWeight(1, 0, grid, 3), 3, "the front")
		expect.equal(WreckRules.shearWeight(1, grid[3] - 1, grid, 3), 3, "the back")
		expect.equal(WreckRules.shearWeight(grid[1] - 1, 1, grid, 3), 3, "the right side")
		expect.equal(WreckRules.shearWeight(1, 1, grid, 3), 1, "the middle")
	end,
	["pick chooses by weight and never outside the list"] = function()
		expect.equal(WreckRules.pick({}, 0.5), 0, "nothing to pick")
		expect.equal(WreckRules.pick({ 0, 0 }, 0.5), 0, "all zero")
		expect.equal(WreckRules.pick({ 1, 1, 1 }, 0), 1, "first third")
		expect.equal(WreckRules.pick({ 1, 1, 1 }, 0.5), 2, "middle third")
		expect.equal(WreckRules.pick({ 1, 1, 1 }, 1), 3, "the very end stays inside")
		expect.equal(WreckRules.pick({ 3, 1 }, 0.74), 1, "a heavy weight covers most of the range")
		expect.equal(WreckRules.pick({ 3, 1 }, 0.76), 2, "the light one still gets its quarter")
		expect.equal(WreckRules.pick({ 0, 5 }, 0), 2, "a zero weight is never picked")
	end,
	["a car smokes under half health and burns in the last quarter, worse the lower it goes"] = function()
		local cfg = Config.Damage.Smoke
		local smoke, fire = WreckRules.damageFx(1, cfg.SmokeBelow, cfg.FireBelow)
		expect.equal(smoke, 0, "a healthy car doesn't smoke")
		expect.equal(fire, 0, "or burn")
		smoke, fire = WreckRules.damageFx(cfg.SmokeBelow, cfg.SmokeBelow, cfg.FireBelow)
		expect.equal(smoke, 0, "right at the line it is still clean")
		smoke, fire = WreckRules.damageFx(cfg.SmokeBelow * 0.5, cfg.SmokeBelow, cfg.FireBelow)
		near(smoke, 0.5, "halfway down it smokes halfway")
		expect.equal(fire, 0, "no flames yet")
		smoke, fire = WreckRules.damageFx(cfg.FireBelow * 0.5, cfg.SmokeBelow, cfg.FireBelow)
		expect.truthy(smoke > 0.5 and fire > 0.49 and fire < 0.51, `smoke {smoke}, fire {fire}`)
		smoke, fire = WreckRules.damageFx(0, cfg.SmokeBelow, cfg.FireBelow)
		expect.equal(smoke, 1, "nearly dead smokes fully")
		expect.equal(fire, 1, "and burns fully")
		expect.truthy(cfg.FireBelow < cfg.SmokeBelow, "it smokes before it burns")
		expect.truthy(cfg.SmokeRateMin < cfg.SmokeRateMax, "smoke gets thicker")
	end,
	["no more than MaxWrecks lie around: older ones are removed to make room"] = function()
		expect.equal(WreckRules.toRemove(0, 4), 0, "room for the first")
		expect.equal(WreckRules.toRemove(3, 4), 0, "room for the fourth")
		expect.equal(WreckRules.toRemove(4, 4), 1, "one out for the fifth")
		expect.equal(WreckRules.toRemove(6, 4), 3, "catches up if it ever got over")
		expect.equal(WreckRules.toRemove(2, 0), 2, "a limit of 0 still keeps the new one")
	end,
}
