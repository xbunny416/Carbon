--!strict
-- Ramming and wrecks (Shared/DamageRules, bible §5.5) and the explosion asset (assets/vfx).
local Roblox = require("../roblox")
local expect = require("../expect")

local Assets = require("../../assets/Assets")

local Shared = Roblox.game.ReplicatedStorage.Shared
local Config = Roblox.require(Shared.Config)
local DamageRules = Roblox.require(Shared.DamageRules)

local damage = Config.Damage
local starter = Config.Cars.Models[Config.Cars.Starter]

local function near(a: number, b: number, label: string)
	expect.truthy(math.abs(a - b) < 1e-9, `{label}: {a} vs {b}`)
end

return {
	["damage numbers are sane and one hit can't wreck a full car"] = function()
		for key, value in damage :: any do
			if type(value) == "number" then
				expect.truthy(value > 0, key)
			end
		end
		for key, value in damage.Explosion :: any do
			expect.truthy(type(value) == "number" and value > 0, `Explosion.{key}`)
		end
		expect.truthy(damage.RammerShare < 1, "the rammer takes less than the car it hits")
		for id, car in Config.Cars.Models do
			expect.truthy(damage.MaxHit < car.Health, `a single hit can't wreck a full {id}`)
		end
		expect.truthy(damage.LowFraction < 1, "LowFraction")
		for key, value in damage.Wreck :: any do
			expect.truthy(type(value) == "number" and value > 0, `Wreck.{key}`)
		end
		expect.truthy(damage.Wreck.BurnLife <= damage.Wreck.Life, "the fire doesn't outlast the wreck")
		expect.truthy(damage.Wreck.ChunkSpeedMin < damage.Wreck.ChunkSpeedMax, "chunks fly a range of speeds")
		expect.truthy(damage.Wreck.ChunkLiftMin < damage.Wreck.ChunkLiftMax, "chunks are thrown a range of heights")
		expect.truthy(damage.Wreck.Soot <= 1, "Soot is a share")
		expect.truthy(damage.Wreck.BlastDamage <= damage.MaxHit, "a blast is no bigger than the biggest hit")
		expect.truthy(damage.Wreck.BlastDamage < starter.Health, "one blast can't wreck a full car")
		expect.truthy(starter.Health > 0, "the starter car has health")
	end,
	["a ram hurts the car that is hit by (closing - 20) x 1.5 and the rammer by 30% of that"] = function()
		local hit, rammer = DamageRules.ram(50, damage)
		near(hit, 45, "hit car")
		near(rammer, 13.5, "rammer")
		local none, noneRammer = DamageRules.ram(20, damage)
		expect.equal(none, 0, "at the threshold nothing happens")
		expect.equal(noneRammer, 0, "the rammer is fine too")
		local tiny = DamageRules.ram(20.4, damage)
		expect.equal(tiny, 0, "a scratch below MinDamage is ignored")
	end,
	["a huge or broken closing speed is capped"] = function()
		local hit, rammer = DamageRules.ram(5000, damage)
		near(hit, damage.MaxHit, "capped at MaxHit")
		near(rammer, damage.MaxHit * damage.RammerShare, "the rammer's share of the cap")
		local nan = DamageRules.ram(-30, damage)
		expect.equal(nan, 0, "moving apart does nothing")
	end,
	["hitting the world only hurts past 40 studs/s: (speed - 40) x 0.5"] = function()
		expect.equal(DamageRules.world(40, damage), 0, "at the threshold")
		expect.equal(DamageRules.world(10, damage), 0, "slow")
		near(DamageRules.world(60, damage), 10, "60 studs/s")
		near(DamageRules.world(10000, damage), (damage.MaxCountedSpeed - 40) * 0.5, "capped speed")
	end,
	["closing speed is how fast two cars come together along the line between them"] = function()
		near(DamageRules.closingSpeed(10, 0, 0, 0, 1, 0), 10, "one at speed, one parked")
		near(DamageRules.closingSpeed(10, 0, -10, 0, 1, 0), 20, "head on")
		near(DamageRules.closingSpeed(-5, 0, 5, 0, 1, 0), -10, "driving apart is negative")
		near(DamageRules.closingSpeed(0, 30, 0, 0, 1, 0), 0, "passing sideways is not closing")
		near(DamageRules.toward(3, 4, 0.6, 0.8), 5, "speed along a direction")
	end,
	["a collision needs both closing in fast and a real change of speed"] = function()
		expect.equal(DamageRules.isCollision(40, 30, damage), true, "a hit")
		expect.equal(DamageRules.isCollision(40, 2, damage), false, "a near miss: nobody changed speed")
		expect.equal(DamageRules.isCollision(10, 30, damage), false, "a slow bump")
		expect.equal(DamageRules.firstRams(30, 5), true, "the faster car rams")
		expect.equal(DamageRules.firstRams(5, 30), false, "the other one rams")
		expect.equal(DamageRules.firstRams(10, 10), true, "a tie goes to the first")
	end,
	["the spawn center is safe and health never goes below 0"] = function()
		local half = Config.World.Map.CenterHalfSize
		expect.equal(DamageRules.inSafeZone(0, 0, half), true)
		expect.equal(DamageRules.inSafeZone(half - 1, -(half - 1), half), true)
		expect.equal(DamageRules.inSafeZone(half, 0, half), false)
		expect.equal(DamageRules.inSafeZone(-(half + 1), 5, half), false)
		near(DamageRules.apply(100, 45), 55, "health after a hit")
		expect.equal(DamageRules.apply(10, 45), 0, "never below 0")
		near(DamageRules.fraction(25, 100), 0.25, "a quarter")
		expect.equal(DamageRules.fraction(5, 0), 0, "no max means empty")
		expect.equal(DamageRules.fraction(500, 100), 1, "never over full")
	end,
	["the explosion and wreck fire assets are particle effects with real textures, counts and a light"] = function()
		local vfx = Assets.build():FindFirstChild("VFX")
		local explosion = vfx and vfx:FindFirstChild("CarExplosion")
		expect.truthy(explosion ~= nil, "VFX.CarExplosion")
		expect.equal(explosion.Anchored, true, "the holder is anchored")
		expect.equal(explosion.CanCollide, false, "the holder doesn't collide")
		local emitters: { [string]: boolean } = {}
		local light = false
		for _, item in explosion:GetDescendants() do
			if item.ClassName == "ParticleEmitter" then
				emitters[item.Name] = true
				expect.truthy(
					string.find(item.Texture, "rbxasset://textures/particles/", 1, true) ~= nil,
					`{item.Name} texture`
				)
				expect.truthy(
					not string.find(item.Texture, "sparkles_main", 1, true),
					`{item.Name} isn't the default sparkle`
				)
				local count = item:GetAttribute("Count")
				expect.truthy(type(count) == "number" and count > 0, `{item.Name} has a Count`)
				expect.equal(item.Enabled, false, `{item.Name} only bursts when told to`)
			elseif item.ClassName == "PointLight" then
				light = true
			end
		end
		for _, name in { "Fireball", "Core", "Smoke", "Puffs", "Dust", "Embers" } do
			expect.truthy(emitters[name], `an emitter named {name}`)
		end
		expect.truthy(explosion:FindFirstChild("Ground", true) ~= nil, "an attachment for the ground dust ring")
		expect.truthy(light, "the blast carries a real light")

		local fire = vfx and vfx:FindFirstChild("WreckFire")
		expect.truthy(fire ~= nil, "VFX.WreckFire")
		local burn = fire:FindFirstChild("Burn")
		expect.truthy(burn ~= nil and burn.ClassName == "Attachment", "the Burn attachment the client copies")
		local flames, smoke, glow = false, false, false
		for _, item in burn:GetChildren() do
			if item.ClassName == "ParticleEmitter" then
				expect.truthy(item.Rate > 0 and item.Enabled, `{item.Name} burns on its own`)
				expect.truthy(
					string.find(item.Texture, "rbxasset://textures/particles/", 1, true) ~= nil,
					`{item.Name} texture`
				)
				flames = flames or item.Name == "Flames"
				smoke = smoke or item.Name == "Smoke"
			elseif item.ClassName == "PointLight" then
				glow = true
			end
		end
		expect.truthy(flames and smoke and glow, "flames, smoke and a light")

		local hit = vfx and vfx:FindFirstChild("CarHit")
		expect.truthy(hit ~= nil, "VFX.CarHit")
		local hitEmitters: { [string]: boolean } = {}
		for _, item in hit:GetDescendants() do
			if item.ClassName == "ParticleEmitter" then
				hitEmitters[item.Name] = true
				expect.truthy(
					string.find(item.Texture, "rbxasset://textures/particles/", 1, true) ~= nil,
					`{item.Name} texture`
				)
				local count = item:GetAttribute("Count")
				expect.truthy(type(count) == "number" and count > 0, `{item.Name} has a Count`)
			end
		end
		for _, name in { "Sparks", "Flecks", "Dust" } do
			expect.truthy(hitEmitters[name], `a hit emitter named {name}`)
		end

		local fx = vfx and vfx:FindFirstChild("DamageFx")
		expect.truthy(fx ~= nil, "VFX.DamageFx")
		local engine = fx:FindFirstChild("Engine")
		expect.truthy(engine ~= nil and engine.ClassName == "Attachment", "the Engine attachment the client copies")
		local fxFound: { [string]: boolean } = {}
		for _, item in engine:GetChildren() do
			fxFound[item.Name] = true
			if item.ClassName == "ParticleEmitter" then
				expect.equal(item.Enabled, false, `{item.Name} starts off`)
				expect.equal(item.Rate, 0, `{item.Name} has no rate until the client sets it`)
				expect.truthy(
					string.find(item.Texture, "rbxasset://textures/particles/", 1, true) ~= nil,
					`{item.Name} texture`
				)
			end
		end
		expect.truthy(fxFound.Smoke and fxFound.Flames and fxFound.Light, "smoke, flames and a light")
	end,
}
