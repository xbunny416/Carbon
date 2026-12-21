--!strict
--[[
	CrashController — the chaos of a car that is hurt but not wrecked (bible §5.5).
	  - CarHit (position, strength) from the server: sparks, flecks and a puff of dust there (Assets.VFX.CarHit), and a
	    camera jolt by how hard and how near (Config.Damage.Hit).
	  - Every car (tag "Car") gets smoke from the hood below half health and flames in the last quarter
	    (Assets.VFX.DamageFx, Config.Damage.Smoke, Shared/WreckRules.damageFx), worse the lower it goes. A wrecked car
	    loses it: Controllers/WreckController takes over with its own fire.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DamageRules = require(Shared:WaitForChild("DamageRules"))
local Net = require(Shared:WaitForChild("Net"))
local WreckRules = require(Shared:WaitForChild("WreckRules"))

local Effects = require(script.Parent.Parent:WaitForChild("Lib"):WaitForChild("Effects"))
local CarCameraController = require(script.Parent:WaitForChild("CarCameraController"))

local CrashController = {}

local TAG = "Car"
local HIT_LIFE = 3 -- seconds before a hit's effect is removed
local FIRE_LIGHT = 3 -- brightness of the glow of a burning car
local MIN_BURST = 0.35 -- share of a hit's particles even the softest hit throws

type Tracked = { Fx: Attachment, Smoke: ParticleEmitter, Flames: ParticleEmitter, Light: PointLight }

local tracked: { [Model]: Tracked } = {}

local function onHit(position: Vector3, strength: number)
	local template = Effects.asset("VFX", "CarHit")
	if not template or not template:IsA("BasePart") then
		return
	end
	local hit = Config.Damage.Hit
	local holder = template:Clone()
	holder.Position = position
	holder.Parent = workspace
	Debris:AddItem(holder, HIT_LIFE)
	local scale = MIN_BURST + (1 - MIN_BURST) * strength
	for _, item in holder:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			Effects.burst(item, scale)
		end
	end
	local camera = workspace.CurrentCamera
	if camera then
		local near = WreckRules.blastFalloff((camera.CFrame.Position - position).Magnitude, hit.ShakeRadius)
		if near > 0 then
			CarCameraController.addTrauma(hit.ShakeStrength * strength * near)
		end
	end
end

local function number(car: Model, name: string): number
	local value = car:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- Sets the smoke and flames from the car's health (or takes them off a wrecked car).
local function refresh(car: Model)
	local item = tracked[car]
	if not item then
		return
	end
	if car:GetAttribute("Wrecked") == true then
		item.Fx:Destroy()
		tracked[car] = nil
		return
	end
	local cfg = Config.Damage.Smoke
	local fraction = DamageRules.fraction(number(car, "Health"), number(car, "HealthMax"))
	local smoke, fire = WreckRules.damageFx(fraction, cfg.SmokeBelow, cfg.FireBelow)
	item.Smoke.Enabled = smoke > 0
	item.Smoke.Rate = cfg.SmokeRateMin + (cfg.SmokeRateMax - cfg.SmokeRateMin) * smoke
	item.Flames.Enabled = fire > 0
	item.Flames.Rate = cfg.FlameRate * fire
	item.Light.Brightness = FIRE_LIGHT * fire
end

local function track(car: Instance)
	if not car:IsA("Model") or tracked[car] then
		return
	end
	local template = Effects.asset("VFX", "DamageFx")
	local engine = template and template:FindFirstChild("Engine")
	local chassis = car:WaitForChild("Chassis", 10)
	if not engine or not chassis or not chassis:IsA("BasePart") or tracked[car] then
		return
	end
	local cfg = Config.Damage.Smoke
	local fx = engine:Clone()
	if not fx:IsA("Attachment") then
		fx:Destroy()
		return
	end
	fx.Position = Vector3.new(0, cfg.HoodHeight, -chassis.Size.Z * cfg.HoodAhead) -- the front of a car is -Z
	fx.Parent = chassis
	local smoke = fx:FindFirstChild("Smoke")
	local flames = fx:FindFirstChild("Flames")
	local light = fx:FindFirstChildOfClass("PointLight")
	if not (smoke and smoke:IsA("ParticleEmitter") and flames and flames:IsA("ParticleEmitter") and light) then
		fx:Destroy()
		return
	end
	tracked[car] = { Fx = fx, Smoke = smoke, Flames = flames, Light = light }
	car:GetAttributeChangedSignal("Health"):Connect(function()
		refresh(car)
	end)
	car:GetAttributeChangedSignal("Wrecked"):Connect(function()
		refresh(car)
	end)
	car.Destroying:Connect(function()
		tracked[car] = nil
	end)
	refresh(car)
end

function CrashController.Start(_self: any)
	Net.on("CarHit", function(position: any, strength: any)
		if typeof(position) == "Vector3" and type(strength) == "number" then
			onHit(position, math.clamp(strength, 0, 1))
		end
	end)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(car: Instance)
		task.spawn(track, car)
	end)
	for _, car in CollectionService:GetTagged(TAG) do
		task.spawn(track, car)
	end
end

return CrashController
