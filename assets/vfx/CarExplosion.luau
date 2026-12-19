--!strict
--[[
	Car explosion (bible §5.5, played by Controllers/WreckController when a car is wrecked), in the blocky-parts look:
	a bright flash, a fireball, a few smoke puffs and chunky shards. No particle emitters (so no default textures);
	the client clones the model, tweens the parts' size / position / transparency and removes it. Every part is
	anchored and non-colliding. The flash and fireball are Neon with a real light (the "Neon only on real lights" rule).
	PrimaryPart = Fireball, centered on the model's pivot.
]]
local B = require("../../maps/lib/Builder")
local Props = require("../../maps/lib/Props")

local CarExplosion = {}

local SMOKE_COUNT = 4
local SHARD_COUNT = 10

function CarExplosion.build(): any
	local fireball: any
	local root = B.root("CarExplosion", function()
		local F = Props.frame({ 0, 0, 0 }, 0)
		F.ball({ Name = "Flash", Center = { 0, 0, 0 }, Diameter = 3, Color = "NeonWhite", Material = "Neon" })
		fireball = F.ball({
			Name = "Fireball",
			Center = { 0, 0, 0 },
			Diameter = 4,
			Color = "NeonOrange",
			Material = "Neon",
			Transparency = 0.1,
		})
		for i = 1, SMOKE_COUNT do
			F.ball({
				Name = `Smoke{i}`,
				Center = { (i - 2.5) * 2, 1, (i % 2 - 0.5) * 3 },
				Diameter = 4,
				Color = "MetalDark",
				Material = "SmoothPlastic",
				Transparency = 0.3,
			})
		end
		for i = 1, SHARD_COUNT do
			F.box({
				Name = `Shard{i}`,
				From = { -0.7, -0.4, -1.1 },
				To = { 0.7, 0.4, 1.1 },
				Color = if i % 3 == 0 then "Orange" elseif i % 3 == 1 then "MetalDark" else "Black",
				Material = "Metal",
			})
		end
	end)
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = false
		end
	end
	B.light(fireball, "NeonOrange", 40, 3)
	root.PrimaryPart = fireball
	return root
end

return CarExplosion
