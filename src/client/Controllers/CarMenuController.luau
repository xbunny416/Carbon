--!strict
--[[
	CarMenuController — the Cars menu screen: pick which car the Spawn car button builds next (bible §5.2). One row per
	Config.Cars.Order entry: the car's name as a button (the picked one is highlighted) and its short description with
	speed, health and fuel. Picking sends SelectCar; the server saves it (SelectedCar) and says "Next car: …".
	It takes effect the next time you press Spawn car.
]]
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Localization = require(Shared:WaitForChild("Localization"))
local Net = require(Shared:WaitForChild("Net"))

local Kit = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Kit"))
local DataController = require(script.Parent:WaitForChild("DataController"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local MenuController = require(script.Parent:WaitForChild("MenuController"))

local CarMenuController = {}

local buttons: { [string]: TextButton } = {}
local selected = Config.Cars.Starter

local function refresh()
	local data = DataController.get()
	local saved = data and data.SelectedCar
	if saved and Config.Cars.Models[saved] then
		selected = saved
	end
	for id, button in buttons do
		Kit.setChosen(button, id == selected)
	end
end

local function info(id: string): string
	local stats = Config.Cars.Models[id]
	return Localization.format(`Car.{id}.Blurb`)
		.. "\n"
		.. Localization.format("Car.Stats", {
			math.round(stats.TopSpeed * Config.Cars.Camera.SpeedDisplayScale),
			stats.Health,
			stats.Tank,
		})
end

local function build(): ScreenGui
	local gui = Kit.screen("Cars", 5)
	local panel = Kit.panel(
		gui,
		UDim2.fromScale(0.52, 0.64),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		Vector2.new(640, 460)
	)
	local title = Kit.label(panel, Localization.format("Car.MenuTitle"), UDim2.fromScale(0.7, 0.11), 28)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.06)
	title.Font = Kit.TitleFont

	local rows = Instance.new("Frame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.AnchorPoint = Vector2.new(0.5, 0.5)
	rows.Position = UDim2.fromScale(0.5, 0.5)
	rows.Size = UDim2.fromScale(1, 0.68)
	rows.Parent = panel
	Kit.list(rows, Enum.FillDirection.Vertical, UDim.new(0.03, 0))

	for index, id in Config.Cars.Order do
		local row = Instance.new("Frame")
		row.Name = id
		row.BackgroundTransparency = 1
		row.Size = UDim2.fromScale(1, 0.3)
		row.LayoutOrder = index
		row.Parent = rows
		local layout = Kit.list(row, Enum.FillDirection.Horizontal, UDim.new(0.03, 0))
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Left

		local button = Kit.button(row, Localization.format(`Car.{id}`), UDim2.fromScale(0.36, 1))
		button.LayoutOrder = 1
		button.Activated:Connect(function()
			selected = id
			for otherId, other in buttons do
				Kit.setChosen(other, otherId == id)
			end
			Net.fire("SelectCar", id)
		end)
		buttons[id] = button

		local text = Kit.label(row, info(id), UDim2.fromScale(0.6, 1), 16)
		text.LayoutOrder = 2
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextColor3 = Kit.Colors.Hint
	end

	local close = Kit.button(panel, Localization.format("Common.Close"), UDim2.fromScale(0.26, 0.1))
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.fromScale(0.5, 0.94)
	close.Activated:Connect(function()
		MenuController.close()
	end)
	return gui
end

function CarMenuController.Start(_self: any)
	local gui = build()
	MenuController.addScreen(Localization.format("Menu.Cars"), 20, gui, function()
		refresh()
		if InputController.getDevice() == "Gamepad" then
			local first = buttons[Config.Cars.Order[1]]
			if first then
				GuiService.SelectedObject = first
			end
		end
	end)
	DataController.Changed:Connect(function(key: string)
		if key == "SelectedCar" then
			refresh()
		end
	end)
	refresh()
end

return CarMenuController
