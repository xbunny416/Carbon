--!strict
--[[
	WreckController — the wreck explosion and the burning wrecks (bible §5.5).
	  - When the server wrecks a car (CarWrecked, with where it was) this clones Assets.VFX.CarExplosion there, calls
	    :Emit on every emitter (fireball, hot core, black smoke, ground dust ring, embers), flashes its light and shakes
	    the camera by how near you are (CarCameraController.addTrauma, Config.Damage.Explosion). If
	    Config.Audio.Sfx.CarWreck has an id, Assets.Sounds.Sfx.CarWreck is played there too (a random pitch).
	  - Every part the server tags BurningWreck (the hull and the two biggest chunks, Services/WreckService) gets a copy
	    of Assets.VFX.WreckFire — flames, smoke and a flickering light — that burns for Config.Damage.Wreck.BurnLife.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local WreckRules = require(Shared:WaitForChild("WreckRules"))

local CarCameraController = require(script.Parent:WaitForChild("CarCameraController"))

local WreckController = {}

local random = Random.new()
local LIFT = 2 -- studs above the wreck's middle the explosion starts
local GROUND_PROBE = 40 -- studs down the dust ring looks for the ground
local FIRE_FADE = 6 -- seconds the last smoke needs to clear after the fire is switched off
local TAG = "BurningWreck"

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

-- Shakes the camera by how close the blast is.
local function shake(position: Vector3)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local fx = Config.Damage.Explosion
	local strength = fx.ShakeStrength
		* WreckRules.blastFalloff((camera.CFrame.Position - position).Magnitude, fx.ShakeRadius)
	if strength > 0 then
		CarCameraController.addTrauma(strength)
	end
end

-- Emits an emitter's Count particles, Repeats times Interval seconds apart (a rising plume, not one ball).
local function burst(emitter: ParticleEmitter)
	local count = emitter:GetAttribute("Count")
	if type(count) ~= "number" then
		return
	end
	local repeats = emitter:GetAttribute("Repeats")
	local interval = emitter:GetAttribute("Interval")
	emitter:Emit(count)
	if type(repeats) == "number" and type(interval) == "number" then
		for index = 1, repeats - 1 do
			task.delay(interval * index, function()
				if emitter.Parent then
					emitter:Emit(count)
				end
			end)
		end
	end
end

local function explode(position: Vector3)
	local template = asset("VFX", "CarExplosion")
	if not template or not template:IsA("BasePart") then
		return
	end
	local fx = Config.Damage.Explosion
	local holder = template:Clone()
	holder.Position = position + Vector3.new(0, LIFT, 0)
	holder.Parent = workspace
	Debris:AddItem(holder, fx.Life)

	-- The dust ring runs along the ground, wherever that is under the wreck.
	local ground = holder:FindFirstChild("Ground")
	local hit = workspace:Raycast(position, Vector3.new(0, -GROUND_PROBE, 0))
	if ground and ground:IsA("Attachment") and hit then
		ground.WorldPosition = hit.Position + Vector3.new(0, 0.6, 0)
	end

	for _, item in holder:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			burst(item)
		elseif item:IsA("PointLight") then
			item.Brightness = fx.LightBrightness
			item.Range = fx.LightRange
			tween(item, fx.LightTime, { Brightness = 0 })
		end
	end
	shake(position)
	playSound(position)
end

-- Puts flames, smoke and a light on a part of a wreck, until BurnLife is over.
local function ignite(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local template = asset("VFX", "WreckFire")
	local burn = template and template:FindFirstChild("Burn")
	if not burn then
		return
	end
	local fire = burn:Clone()
	fire.Parent = part
	task.delay(Config.Damage.Wreck.BurnLife, function()
		for _, item in fire:GetDescendants() do
			if item:IsA("ParticleEmitter") then
				item.Enabled = false
			elseif item:IsA("PointLight") then
				tween(item, 1.5, { Brightness = 0 })
			end
		end
		Debris:AddItem(fire, FIRE_FADE)
	end)
end

function WreckController.Start(_self: any)
	Net.on("CarWrecked", function(position: any)
		if typeof(position) == "Vector3" then
			explode(position)
		end
	end)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(ignite)
	for _, part in CollectionService:GetTagged(TAG) do
		ignite(part)
	end
end

return WreckController
