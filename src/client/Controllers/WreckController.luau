--!strict
--[[
	WreckController — the wreck explosion (bible §5.5). When the server wrecks a car (CarWrecked, with where it was),
	this clones Assets.VFX.CarExplosion there and tweens its parts: a flash and a fireball that grow and fade,
	smoke that rises, shards that fly out. Sizes and times are Config.Damage.Explosion. If Config.Audio.Sfx.CarWreck
	has an id, Assets.Sounds.Sfx.CarWreck is played there too (a random pitch, as every sound effect).
]]
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))

local WreckController = {}

local random = Random.new()
local LIFT = 2 -- studs above the wreck's middle the explosion starts

local function tween(instance: Instance, seconds: number, goal: { [string]: any })
	TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local function asset(group: string, name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(group)
	return folder and folder:FindFirstChild(name)
end

local function playSound(position: Vector3)
	local sfx = asset("Sounds", "Sfx")
	local template = sfx and sfx:FindFirstChild("CarWreck")
	if not template or not template:IsA("Sound") then
		return
	end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.Transparency = 1
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Position = position
	local sound = template:Clone()
	sound.PlaybackSpeed = random:NextNumber(Config.Audio.Pitch.Min, Config.Audio.Pitch.Max)
	sound.Parent = holder
	holder.Parent = workspace
	sound:Play()
	Debris:AddItem(holder, Config.Damage.Explosion.Life + 2)
end

local function explode(position: Vector3)
	local template = asset("VFX", "CarExplosion")
	if not template or not template:IsA("Model") then
		return
	end
	local fx = Config.Damage.Explosion
	local model = template:Clone()
	model:PivotTo(CFrame.new(position + Vector3.new(0, LIFT, 0)))
	model.Parent = workspace
	Debris:AddItem(model, fx.Life)
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local name = part.Name
		if name == "Flash" then
			tween(part, fx.FlashTime, { Size = Vector3.one * fx.FlashSize, Transparency = 1 })
		elseif name == "Fireball" then
			tween(part, fx.FireTime, { Size = Vector3.one * fx.FireSize, Transparency = 1 })
			local light = part:FindFirstChildOfClass("PointLight")
			if light then
				tween(light, fx.FireTime, { Brightness = 0 })
			end
		elseif string.sub(name, 1, 5) == "Smoke" then
			local drift = Vector3.new(
				random:NextNumber(-4, 4),
				fx.SmokeRise * random:NextNumber(0.7, 1.1),
				random:NextNumber(-4, 4)
			)
			tween(part, fx.SmokeTime, {
				Size = Vector3.one * fx.SmokeSize * random:NextNumber(0.8, 1.2),
				Position = part.Position + drift,
				Transparency = 1,
			})
		elseif string.sub(name, 1, 5) == "Shard" then
			local angle = random:NextNumber(0, math.pi * 2)
			local distance = random:NextNumber(fx.ShardMin, fx.ShardMax)
			local fly = Vector3.new(
				math.cos(angle) * distance,
				fx.ShardLift * random:NextNumber(0.5, 1),
				math.sin(angle) * distance
			)
			tween(part, fx.ShardTime, {
				Position = part.Position + fly,
				Orientation = Vector3.new(
					random:NextNumber(-360, 360),
					random:NextNumber(-360, 360),
					random:NextNumber(-360, 360)
				),
				Transparency = 1,
			})
		end
	end
	playSound(position)
end

function WreckController.Start(_self: any)
	Net.on("CarWrecked", function(position: any)
		if typeof(position) == "Vector3" then
			explode(position)
		end
	end)
end

return WreckController
