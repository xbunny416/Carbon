--!strict
--[[
	CarCameraController — physical, orbitable driving camera (bible §5.2).
	  - Keeps CameraType = Custom so mouse, touch and right-stick orbit always work freely.
	  - Smoothly scales FOV with speed and Boost (CarRules.targetFov).
	  - Shifts Humanoid.CameraOffset for subtle turn look-ahead and longitudinal G-force lag.
	  - Adds terrain suspension rumble (stronger on sand/rock than dirt roads) plus landing and crash jolts
	    when CameraShake is enabled in Settings. Explosions add to the same jolt (addTrauma), driving or on foot.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CarRules = require(Shared:WaitForChild("CarRules"))

local CarController = require(script.Parent:WaitForChild("CarController"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local RENDER_NAME = "CarCamera"
local PRIORITY = Enum.RenderPriority.Camera.Value + 1

local CarCameraController = {
	Priority = 10,
}

local player = Players.LocalPlayer
local lastLandingSeq = 0
local lastCrashSeq = 0
local trauma = 0
local smoothedLag = Vector3.zero
local appliedOffset = false

local function currentHumanoid(): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function surfaceRoughness(surface: CarRules.SurfaceKind): number
	if surface == "Road" then
		return 0.25
	elseif surface == "Rock" then
		return 1.35
	end
	return 1
end

-- Shakes the camera by the current jolt plus `rumble`, if CameraShake is on in Settings.
local function applyShake(camera: Camera, rumble: number)
	if SettingsController.get("CameraShake") ~= true then
		return
	end
	local now = os.clock()
	local jolt = trauma * trauma
	local total = rumble + jolt * 0.65
	if total > 0.002 then
		local sx = math.sin(now * 37.3) * 0.45 * total
		local sy = math.cos(now * 43.7) * 0.55 * total
		local roll = math.sin(now * 29.1) * 0.018 * jolt
		local pitch = math.cos(now * 33.9) * 0.014 * jolt
		camera.CFrame = camera.CFrame * CFrame.new(sx, sy, 0) * CFrame.Angles(pitch, 0, roll)
	end
end

-- A jolt of `amount` (0..1) on top of any shake already going (an explosion nearby).
function CarCameraController.addTrauma(amount: number)
	trauma = math.min(1, trauma + math.max(amount, 0))
end

local function onRenderStep(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local camCfg = Config.Cars.Camera
	local t = CarController.getTelemetry()
	local h = currentHumanoid()
	local lerpAlpha = 1 - math.exp(-camCfg.FovLerp * dt)

	if t.Car == nil then
		if math.abs(camera.FieldOfView - camCfg.BaseFov) > 0.05 then
			camera.FieldOfView += (camCfg.BaseFov - camera.FieldOfView) * lerpAlpha
		else
			camera.FieldOfView = camCfg.BaseFov
		end
		if appliedOffset and h then
			h.CameraOffset = Vector3.zero
			appliedOffset = false
		end
		smoothedLag = Vector3.zero
		trauma = math.max(0, trauma - camCfg.ShakeDecay * dt)
		applyShake(camera, 0)
		lastLandingSeq = t.LandingSeq
		lastCrashSeq = t.CrashSeq
		return
	end

	-- 1. Speed & boost FOV
	local desiredFov =
		CarRules.targetFov(camCfg.BaseFov, camCfg.MaxSpeedFov, camCfg.BoostFov, t.ForwardSpeed, t.TopSpeed, t.Boosting)
	camera.FieldOfView += (desiredFov - camera.FieldOfView) * lerpAlpha

	-- 2. G-force longitudinal lag and subtle turn look-ahead in seat-local space
	local speedRatio = if t.TopSpeed > 0 then math.clamp(math.abs(t.ForwardSpeed) / t.TopSpeed, 0, 1.35) else 0
	local targetZ = if t.Boosting
		then camCfg.GForceLag * 1.4
		elseif t.Braking then -camCfg.GForceLag * 0.65
		elseif t.Throttle > 0.1 then camCfg.GForceLag * 0.55 * speedRatio
		else 0
	local targetX = t.Steer * speedRatio * camCfg.LookAhead * 0.45
	local targetOffset = Vector3.new(targetX, 0, targetZ)
	smoothedLag = smoothedLag:Lerp(targetOffset, 1 - math.exp(-5 * dt))
	if h then
		h.CameraOffset = smoothedLag
		appliedOffset = true
	end

	-- 3. Camera shake (landing thuds, crashes, and off-road terrain rumble)
	if t.LandingSeq ~= lastLandingSeq then
		lastLandingSeq = t.LandingSeq
		local strength = math.clamp(t.LastLandingImpact / 45, 0.25, 1) * camCfg.LandingShake
		trauma = math.min(1, trauma + strength)
	end
	if t.CrashSeq ~= lastCrashSeq then
		lastCrashSeq = t.CrashSeq
		local strength = math.clamp(t.CrashImpact / 55, 0.3, 1) * camCfg.CrashShake
		trauma = math.min(1, trauma + strength)
	end
	trauma = math.max(0, trauma - camCfg.ShakeDecay * dt)

	local groundFactor = if t.Grounded > 0 then speedRatio * surfaceRoughness(t.Surface) else 0
	applyShake(camera, camCfg.TerrainShake * groundFactor * 0.18)
end

function CarCameraController.Start(_self: any)
	RunService:BindToRenderStep(RENDER_NAME, PRIORITY, onRenderStep)
end

return CarCameraController
