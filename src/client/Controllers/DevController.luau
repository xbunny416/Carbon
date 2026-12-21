--!strict
--[[
	DevController — the Dev menu screen (bible §5.6): buttons for Config.Dev.Panel's commands (fill / empty the tank,
	repair / hurt / wreck your car, drop a barrel, clear oil, pause oil spawning) and one Teleport button per zone.
	The menu button only shows while the server has set the Player attribute DevTools (Services/DevService does, for
	Studio playtests or the UserIds in Config.Dev); the server checks every command again, so hiding is just comfort.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DevRules = require(Shared:WaitForChild("DevRules"))
local Localization = require(Shared:WaitForChild("Localization"))
local Net = require(Shared:WaitForChild("Net"))

local Kit = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Kit"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local MenuController = require(script.Parent:WaitForChild("MenuController"))

local DevController = {}

local ROW_GAP = 0.015 -- gap between buttons in a row (fraction of the row)
local SECTION_HEIGHT = 0.225 -- height of one titled row of buttons (four of them fit the panel)

local player = Players.LocalPlayer
local firstButton: TextButton? = nil
local oilButton: TextButton? = nil

local function oilText(): string
	local state = Localization.format(if workspace:GetAttribute("OilPaused") == true then "Dev.Off" else "Dev.On")
	return Localization.format("Dev.OilSpawning", { state })
end

-- One titled row of buttons; each entry is its (already localized) text and what pressing it does.
local function addRow(
	parent: Instance,
	order: number,
	title: string,
	entries: { { Text: string, Run: () -> () } }
): { TextButton }
	local section = Instance.new("Frame")
	section.Name = title
	section.BackgroundTransparency = 1
	section.Size = UDim2.fromScale(1, SECTION_HEIGHT)
	section.LayoutOrder = order
	section.Parent = parent
	Kit.list(section, Enum.FillDirection.Vertical, UDim.new(0.04, 0))

	local label = Kit.label(section, title, UDim2.fromScale(1, 0.26), 20)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = Kit.Colors.Muted
	label.LayoutOrder = 1

	local row = Instance.new("Frame")
	row.Name = "Buttons"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 0.62)
	row.LayoutOrder = 2
	row.Parent = section
	Kit.list(row, Enum.FillDirection.Horizontal, UDim.new(ROW_GAP, 0))

	local width = (1 - ROW_GAP * (#entries - 1)) / #entries
	local made: { TextButton } = {}
	for index, entry in entries do
		local button = Kit.button(row, entry.Text, UDim2.fromScale(width, 1))
		button.LayoutOrder = index
		button.Activated:Connect(entry.Run)
		table.insert(made, button)
	end
	return made
end

local function build(): ScreenGui
	local gui = Kit.screen("Dev", 5)
	local panel = Kit.panel(
		gui,
		UDim2.fromScale(0.62, 0.8),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		Vector2.new(720, 560)
	)
	local title = Kit.label(panel, Localization.format("Dev.Title"), UDim2.fromScale(0.7, 0.09), 28)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.05)
	title.Font = Kit.TitleFont

	local rows = Instance.new("Frame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.AnchorPoint = Vector2.new(0.5, 0.5)
	rows.Position = UDim2.fromScale(0.5, 0.5)
	rows.Size = UDim2.fromScale(1, 0.74)
	rows.Parent = panel
	Kit.list(rows, Enum.FillDirection.Vertical, UDim.new(0.03, 0))

	local order = 0
	for _, section in Config.Dev.Panel do
		local entries: { { Text: string, Run: () -> () } } = {}
		for _, command in section.Commands do
			table.insert(entries, {
				Text = if command == "OilSpawning" then oilText() else Localization.format(`Dev.{command}`),
				Run = function()
					Net.fire("DevCommand", command)
				end,
			})
		end
		order += 1
		local buttons = addRow(rows, order, Localization.format(`Dev.Section.{section.Section}`), entries)
		for index, command in section.Commands do
			if command == "OilSpawning" then
				oilButton = buttons[index]
			end
		end
		firstButton = firstButton or buttons[1]
	end

	local zones: { { Text: string, Run: () -> () } } = {}
	for _, zone in DevRules.zones(Config.World.Map) do
		table.insert(zones, {
			Text = Localization.format(`Zone.{zone.Id}`),
			Run = function()
				Net.fire("DevCommand", "Teleport", zone.Id)
			end,
		})
	end
	addRow(rows, order + 1, Localization.format("Dev.Section.Teleport"), zones)

	local close = Kit.button(panel, Localization.format("Common.Close"), UDim2.fromScale(0.26, 0.09))
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.fromScale(0.5, 0.95)
	close.Activated:Connect(function()
		MenuController.close()
	end)
	return gui
end

function DevController.Start(_self: any)
	local gui = build()
	local button = MenuController.addScreen(Localization.format("Menu.Dev"), 90, gui, function()
		if oilButton then
			oilButton.Text = oilText()
		end
		if InputController.getDevice() == "Gamepad" and firstButton then
			GuiService.SelectedObject = firstButton
		end
	end)
	local function showButton()
		if button then
			button.Visible = player:GetAttribute("DevTools") == true
		end
	end
	showButton()
	player:GetAttributeChangedSignal("DevTools"):Connect(showButton)
	workspace:GetAttributeChangedSignal("OilPaused"):Connect(function()
		if oilButton then
			oilButton.Text = oilText()
		end
	end)
end

return DevController
