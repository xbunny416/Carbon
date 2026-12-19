--!strict
--[[
	CarHealthController — the car's health bar (bible §5.5; the health itself is Services/DamageService). While you
	drive, a HEALTH bar above the key hints shows the car's Health / HealthMax attributes: green, red below
	Config.Damage.LowFraction, and it flashes white when the car takes a hit.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DamageRules = require(Shared:WaitForChild("DamageRules"))
local Localization = require(Shared:WaitForChild("Localization"))

local Kit = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Kit"))
local CarController = require(script.Parent:WaitForChild("CarController"))

local REFRESH = 0.1
local FILL = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FLASH = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HEALTHY = Color3.fromHex("#5FD08A")
local HIT = Color3.fromHex("#F2F3F8")

local CarHealthController = {}

local panel: Frame
local fill: Frame
local shownFraction = -1
local lastHealth: number? = nil

local function number(car: Model, name: string): number
	local value = car:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function build()
	local gui = Kit.screen("CarHealth", 3)
	gui.Enabled = true
	panel = Kit.panel(
		gui,
		UDim2.fromScale(0.22, 0.05),
		UDim2.fromScale(0.5, 0.735),
		Vector2.new(0.5, 0.5),
		Vector2.new(300, 40)
	)
	panel.Name = "Health"
	panel.Visible = false
	local label = Kit.label(panel, Localization.format("Hud.Health"), UDim2.fromScale(0.3, 1), 16)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.16, 0.5)
	label.Font = Kit.TitleFont
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.Position = UDim2.fromScale(0.65, 0.5)
	track.Size = UDim2.fromScale(0.66, 0.62)
	track.BackgroundColor3 = Kit.Colors.Button
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 8)
	trackCorner.Parent = track
	track.Parent = panel
	fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0.5, 0.5)
	fill.Position = UDim2.fromScale(0.5, 0.5)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = HEALTHY
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 8)
	fillCorner.Parent = fill
	fill.Parent = track
end

local function barColor(fraction: number): Color3
	return if fraction < Config.Damage.LowFraction then Kit.Colors.Live else HEALTHY
end

local function setFraction(fraction: number, hit: boolean)
	if math.abs(fraction - shownFraction) < 0.002 then
		return
	end
	shownFraction = fraction
	-- Anchored in the middle: the bar's center moves with its width so it stays pinned to the left end.
	TweenService:Create(fill, FILL, {
		Size = UDim2.fromScale(fraction, 1),
		Position = UDim2.fromScale(fraction / 2, 0.5),
	}):Play()
	local color = barColor(fraction)
	if hit then
		fill.BackgroundColor3 = HIT
		TweenService:Create(fill, FLASH, { BackgroundColor3 = color }):Play()
	else
		fill.BackgroundColor3 = color
	end
end

local function refresh()
	local car = CarController.getTelemetry().Car
	panel.Visible = car ~= nil
	if not car then
		shownFraction = -1
		lastHealth = nil
		return
	end
	local health = number(car, "Health")
	local previous = lastHealth
	lastHealth = health
	local hit = previous ~= nil and health < previous - 0.5
	setFraction(DamageRules.fraction(health, number(car, "HealthMax")), hit)
end

function CarHealthController.Start(_self: any)
	build()
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= REFRESH then
			elapsed = 0
			refresh()
		end
	end)
end

return CarHealthController
