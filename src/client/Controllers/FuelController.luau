--!strict
--[[
	FuelController — the driving HUD (bible §5.3, §2.1; the tank itself is Services/FuelService). While you drive
	your car, shows:
	  - Dash: live speed (MPH), surface badge (DIRT ROAD / SAND / ROCK / AIRBORNE) and BOOST / DRIFT / STALLED state.
	  - Gauge: the FUEL bar at the bottom (orange, red below Config.Fuel.LowFraction).
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Localization = require(Shared:WaitForChild("Localization"))

local Kit = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Kit"))
local CarController = require(script.Parent:WaitForChild("CarController"))

local REFRESH = 0.05
local FILL = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local FuelController = {}

local player = Players.LocalPlayer
local gauge: Frame
local fill: Frame
local dash: Frame
local speedLabel: TextLabel
local surfaceLabel: TextLabel
local stateBadge: TextLabel
local shownFraction = -1
local shownSpeed = -1
local shownSurface = ""
local shownState = ""

local surfaceTexts: { [string]: string } = {
	Road = Localization.format("Hud.Surface.Road"),
	Sand = Localization.format("Hud.Surface.Sand"),
	Rock = Localization.format("Hud.Surface.Rock"),
	Air = Localization.format("Hud.Surface.Air"),
}

local stateTexts: { [string]: string } = {
	Boost = Localization.format("Hud.State.Boost"),
	Drift = Localization.format("Hud.State.Drift"),
	Stalled = Localization.format("Hud.State.Stalled"),
}

local unitText = Localization.format("Hud.SpeedUnit")

local function myCar(): Model?
	for _, car in CollectionService:GetTagged("Car") do
		if car:IsA("Model") and car:GetAttribute("OwnerUserId") == player.UserId and car.PrimaryPart then
			return car
		end
	end
	return nil
end

local function number(car: Model, name: string): number
	local value = car:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function build()
	local gui = Kit.screen("Fuel", 3)
	gui.Enabled = true
	gauge = Kit.panel(
		gui,
		UDim2.fromScale(0.28, 0.055),
		UDim2.fromScale(0.5, 0.945),
		Vector2.new(0.5, 0.5),
		Vector2.new(360, 46)
	)
	gauge.Name = "Gauge"
	gauge.Visible = false
	local label = Kit.label(gauge, Localization.format("Fuel.Label"), UDim2.fromScale(0.2, 1), 20)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.1, 0.5)
	label.Font = Kit.TitleFont
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.Position = UDim2.fromScale(0.61, 0.5)
	track.Size = UDim2.fromScale(0.76, 0.7)
	track.BackgroundColor3 = Kit.Colors.Button
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 8)
	trackCorner.Parent = track
	track.Parent = gauge
	fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0.5, 0.5)
	fill.Position = UDim2.fromScale(0.5, 0.5)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Kit.Colors.Accent
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 8)
	fillCorner.Parent = fill
	fill.Parent = track

	dash = Kit.panel(
		gui,
		UDim2.fromScale(0.26, 0.055),
		UDim2.fromScale(0.5, 0.875),
		Vector2.new(0.5, 0.5),
		Vector2.new(320, 46)
	)
	dash.Name = "Dash"
	dash.Visible = false

	speedLabel = Kit.label(dash, tostring(0), UDim2.fromScale(0.22, 0.95), 26)
	speedLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	speedLabel.Position = UDim2.fromScale(0.12, 0.5)
	speedLabel.Font = Kit.TitleFont
	speedLabel.TextXAlignment = Enum.TextXAlignment.Right

	local unit = Kit.label(dash, unitText, UDim2.fromScale(0.16, 0.7), 14)
	unit.AnchorPoint = Vector2.new(0.5, 0.5)
	unit.Position = UDim2.fromScale(0.32, 0.55)
	unit.TextColor3 = Kit.Colors.Muted
	unit.TextXAlignment = Enum.TextXAlignment.Left

	surfaceLabel = Kit.label(dash, surfaceTexts.Sand, UDim2.fromScale(0.32, 0.78), 16)
	surfaceLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	surfaceLabel.Position = UDim2.fromScale(0.56, 0.5)
	surfaceLabel.Font = Kit.TitleFont
	surfaceLabel.TextColor3 = Kit.Colors.Muted

	stateBadge = Kit.label(dash, "", UDim2.fromScale(0.24, 0.8), 16)
	stateBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	stateBadge.Position = UDim2.fromScale(0.86, 0.5)
	stateBadge.Font = Kit.TitleFont
	stateBadge.Visible = false
end

local function refreshDash()
	local t = CarController.getTelemetry()
	local mph = math.round(t.Speed * Config.Cars.Camera.SpeedDisplayScale)
	if mph ~= shownSpeed then
		shownSpeed = mph
		speedLabel.Text = tostring(mph)
		speedLabel.TextColor3 = if t.Boosting then Kit.Colors.Accent else Kit.Colors.Text
	elseif t.Boosting then
		speedLabel.TextColor3 = Kit.Colors.Accent
	else
		speedLabel.TextColor3 = Kit.Colors.Text
	end

	local surfaceKey = if t.Grounded == 0 then "Air" else t.Surface
	if surfaceKey ~= shownSurface then
		shownSurface = surfaceKey
		surfaceLabel.Text = surfaceTexts[surfaceKey] or surfaceTexts.Sand
		surfaceLabel.TextColor3 = if surfaceKey == "Road"
			then Kit.Colors.Text
			elseif surfaceKey == "Air" then Kit.Colors.Coin
			else Kit.Colors.Muted
	end

	local stateKey = if t.Stalled then "Stalled" elseif t.Boosting then "Boost" elseif t.Handbrake then "Drift" else ""
	if stateKey ~= shownState then
		shownState = stateKey
		if stateKey == "" then
			stateBadge.Visible = false
		else
			stateBadge.Visible = true
			stateBadge.Text = stateTexts[stateKey] or ""
			stateBadge.TextColor3 = if stateKey == "Stalled"
				then Kit.Colors.Live
				elseif stateKey == "Boost" then Kit.Colors.Accent
				else Kit.Colors.Coin
		end
	end
end

local function setFraction(fraction: number)
	if math.abs(fraction - shownFraction) < 0.002 then
		return
	end
	shownFraction = fraction
	-- Anchored in the middle: the bar's center moves with its width so it stays pinned to the left end.
	TweenService:Create(fill, FILL, {
		Size = UDim2.fromScale(fraction, 1),
		Position = UDim2.fromScale(fraction / 2, 0.5),
	}):Play()
	fill.BackgroundColor3 = if fraction < Config.Fuel.LowFraction then Kit.Colors.Live else Kit.Colors.Accent
end

local function refresh()
	local car = myCar()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local driving = car ~= nil and seat ~= nil and seat.Parent == car
	if car and driving then
		local max = number(car, "FuelMax")
		setFraction(if max > 0 then math.clamp(number(car, "Fuel") / max, 0, 1) else 0)
		refreshDash()
	end
	gauge.Visible = driving
	dash.Visible = driving
end

function FuelController.Start(_self: any)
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

return FuelController
