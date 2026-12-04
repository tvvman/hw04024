--[[
	SettingsController
	The "Settings" tab (TAB screen and main menu). One row per option in Shared/Config/PlayerSettings:
	  toggle  ON / OFF button
	  slider  [-] bar [+]  (click the bar, or use - / + ; works with a gamepad too)
	Changes apply at once and are saved with your profile (the server checks the values).
]]

local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PlayerSettings = require(Shared.Config.PlayerSettings)
local Theme = require(script.Parent.Parent.UI.Theme)
local Settings = require(script.Parent.Parent.Settings)
local InventoryController = require(script.Parent.InventoryController)

local Colors = Theme.Colors
local ROW_HEIGHT = 44

local SettingsController = {}

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function toggleControl(def: PlayerSettings.Def, parent: Frame)
	local button = Theme.button("", false, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(90, 28),
		Parent = parent,
	})
	local function show(on: boolean)
		button.Text = if on then "ON" else "OFF"
		button.TextColor3 = if on then Colors.Good else Colors.TextDim
	end
	show(Settings.get(def.key))
	Settings.onChanged(def.key, show)
	button.Activated:Connect(function()
		Settings.set(def.key, not Settings.get(def.key))
	end)
end

local function sliderControl(def: PlayerSettings.Def, parent: Frame)
	local min, max, step = def.min :: number, def.max :: number, def.step or 1
	local holder = frame({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(300, 28),
		Parent = parent,
	})
	local minus = Theme.button("-", false, { Size = UDim2.fromOffset(28, 28), Parent = holder })
	local plus = Theme.button("+", false, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(28, 28),
		Parent = holder,
	})
	local value = Theme.label("", 14, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -36, 0.5, 0),
		Size = UDim2.fromOffset(34, 20),
		AutomaticSize = Enum.AutomaticSize.None,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = holder,
	})
	local track = Instance.new("TextButton")
	track.Text = ""
	track.AutoButtonColor = false
	track.BorderSizePixel = 0
	track.BackgroundColor3 = Colors.PanelLight
	track.Position = UDim2.new(0, 36, 0.5, -5)
	track.Size = UDim2.new(1, -116, 0, 10)
	track.Parent = holder
	Theme.stroke(track)
	local fill = frame({
		Size = UDim2.fromScale(0, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Accent,
		Parent = track,
	})

	local function show(current: number)
		value.Text = tostring(current)
		fill.Size = UDim2.fromScale((current - min) / (max - min), 1)
	end
	show(Settings.get(def.key))
	Settings.onChanged(def.key, show)

	local function setTo(new: number, save: boolean)
		new = math.clamp(math.floor(new / step + 0.5) * step, min, max)
		Settings.set(def.key, new, save)
	end
	minus.Activated:Connect(function()
		setTo(Settings.get(def.key) - step, true)
	end)
	plus.Activated:Connect(function()
		setTo(Settings.get(def.key) + step, true)
	end)

	-- click / drag on the bar; the value is saved when you let go
	local dragging = false
	local function fromMouse(x: number, save: boolean)
		local alpha = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		setTo(min + (max - min) * alpha, save)
	end
	track.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			fromMouse(input.Position.X, false)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			fromMouse(input.Position.X, false)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			dragging = false
			fromMouse(input.Position.X, true)
		end
	end)
end

function SettingsController.init()
	local page = frame({ Name = "SettingsPage" })
	local column = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0, 620, 0, 64 + #PlayerSettings.List * (ROW_HEIGHT + 6)),
		Parent = page,
	})
	Theme.label("SETTINGS", 22, {
		Position = UDim2.fromOffset(16, 12),
		FontFace = Theme.Fonts.Bold,
		Parent = column,
	})
	frame({
		Position = UDim2.fromOffset(16, 42),
		Size = UDim2.new(1, -32, 0, 2),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Accent,
		Parent = column,
	})

	for index, def in PlayerSettings.List do
		local row = frame({
			Position = UDim2.fromOffset(12, 54 + (index - 1) * (ROW_HEIGHT + 6)),
			Size = UDim2.new(1, -24, 0, ROW_HEIGHT),
			BackgroundTransparency = 0.5,
			BackgroundColor3 = Colors.PanelLight,
			Parent = column,
		})
		Theme.label(def.label, 14, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			Parent = row,
		})
		if def.kind == "toggle" then
			toggleControl(def, row)
		else
			sliderControl(def, row)
		end
	end

	InventoryController.addPage("Settings", page)
end

return SettingsController
