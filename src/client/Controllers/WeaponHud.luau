--[[
	WeaponHud  (docs/STYLE-GUIDE.md section 7)
	  - crosshair: four tiny dots, ONLY while aiming
	  - hitmarker when the server confirms a hit
	  - ammo counter "18 / 30" with a bullet icon, above the hotbar, only with a gun out
	  - weapon panel, left middle: name, condition (coloured), ammo type + reserve, fire mode, keys
	It only DISPLAYS what the server says; it never decides anything.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.UI.Theme)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local Layout = Theme.Layout

local WeaponHud = {}

local gui: ScreenGui
local crosshair: Frame
local hitmarker: Frame
local hitmarkerScale: UIScale
local ammoCounter: Frame
local magLabel: TextLabel
local magSizeLabel: TextLabel
local panel: Frame
local nameLabel: TextLabel
local conditionLabel: TextLabel
local ammoLabel: TextLabel
local modeLabel: TextLabel
local statusLabel: TextLabel
local reloadHint: TextLabel
local noticeLabel: TextLabel

local visible = false
local noticeToken = 0
local currentMagSize = 0

local function usingGamepad(): boolean
	return UserInputService:GetLastInputType().Name:find("Gamepad") ~= nil
end

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

---------------------------------------------------------------------------------------------------
-- building
---------------------------------------------------------------------------------------------------

local function buildCrosshair()
	-- four tiny dots around the aim point (style guide: Combat feel)
	crosshair = frame({
		Name = "Crosshair",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(16, 16),
		Visible = false,
		Parent = gui,
	})
	for _, offset in { Vector2.new(0, -5), Vector2.new(0, 5), Vector2.new(-5, 0), Vector2.new(5, 0) } do
		local dot = frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, offset.X, 0.5, offset.Y),
			Size = UDim2.fromOffset(2, 2),
			BackgroundTransparency = 0.05,
			BackgroundColor3 = Color3.new(1, 1, 1),
			Parent = crosshair,
		})
		Theme.stroke(dot, Color3.new(0, 0, 0), 1).Transparency = 0.55
	end

	hitmarker = frame({
		Name = "Hitmarker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(28, 28),
		Visible = false,
		Parent = gui,
	})
	hitmarkerScale = Instance.new("UIScale")
	hitmarkerScale.Parent = hitmarker
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, c[1] * 8, 0.5, c[2] * 8),
			Size = UDim2.fromOffset(2, 7),
			Rotation = if c[1] == c[2] then -45 else 45,
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.new(1, 1, 1),
			Parent = hitmarker,
		})
	end
end

local function buildAmmoCounter()
	ammoCounter = frame({
		Name = "AmmoCounter",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -(Layout.HotbarBottom + Layout.HotbarSlot + 8)),
		AutomaticSize = Enum.AutomaticSize.XY,
		Visible = false,
		Parent = gui,
	})
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.Padding = UDim.new(0, 6)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Parent = ammoCounter

	-- small bullet icon: rounded tip on a brass casing
	local bullet =
		frame({ Name = "Bullet", Size = UDim2.fromOffset(5, 14), LayoutOrder = 1, Parent = ammoCounter })
	local tip = frame({
		Size = UDim2.fromOffset(5, 6),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(150, 120, 92),
		Parent = bullet,
	})
	corner(tip, UDim.new(1, 0))
	frame({
		Position = UDim2.fromOffset(0, 3),
		Size = UDim2.fromOffset(5, 11),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(196, 168, 104),
		Parent = bullet,
	})

	magLabel = Theme.label("0", 17, { LayoutOrder = 2 })
	magLabel.Parent = ammoCounter
	magSizeLabel = Theme.label(
		"/ 0",
		15,
		{ LayoutOrder = 3, TextColor3 = Colors.TextDim, FontFace = Theme.Fonts.Regular }
	)
	magSizeLabel.Parent = ammoCounter
end

local function buildPanel()
	panel = Theme.panel({
		Name = "WeaponInfo",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.56, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(150, 0),
		Visible = false,
	})
	panel.Parent = gui

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 7)
	padding.PaddingBottom = UDim.new(0, 7)
	padding.PaddingLeft = UDim.new(0, 9)
	padding.PaddingRight = UDim.new(0, 9)
	padding.Parent = panel

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = panel

	local function line(order: number, size: number, color: Color3, font: Font?): TextLabel
		local label = Theme.label(
			"",
			size,
			{ LayoutOrder = order, TextColor3 = color, FontFace = font or Theme.Fonts.Regular }
		)
		label.Parent = panel
		return label
	end

	nameLabel = line(1, 14, Colors.Text, Theme.Fonts.Medium)
	conditionLabel = line(2, 12, Theme.ConditionColors.Pristine)
	ammoLabel = line(3, 12, Colors.TextDim)
	modeLabel = line(4, 12, Colors.TextDim)
	statusLabel = line(5, 12, Colors.AccentBright, Theme.Fonts.Medium)
	reloadHint = line(6, 12, Colors.TextDim)

	noticeLabel = Theme.label("", 13, {
		Name = "Notice",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 40),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Colors.AccentBright,
		TextStrokeTransparency = 0.6,
		Visible = false,
	})
	noticeLabel.Parent = gui
end

local function refreshCrosshair()
	if crosshair then
		crosshair.Visible = visible and CameraController.isAiming()
	end
end

---------------------------------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------------------------------

function WeaponHud.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "WeaponHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- so the crosshair sits on the exact screen centre we aim at
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	buildCrosshair()
	buildAmmoCounter()
	buildPanel()
	CameraController.onChanged(refreshCrosshair)
end

function WeaponHud.show(displayName: string, fireMode: string, magSize: number)
	visible = true
	currentMagSize = magSize
	nameLabel.Text = displayName
	modeLabel.Text = if fireMode == "Auto" then "Full-Auto" else "Semi-Auto"
	panel.Visible = true
	ammoCounter.Visible = true
	refreshCrosshair()
end

function WeaponHud.hide()
	visible = false
	panel.Visible = false
	ammoCounter.Visible = false
	refreshCrosshair()
end

-- condition: "Pristine" | "Worn" | "Damaged" | "Broken" | nil (hidden until the item system adds it)
function WeaponHud.setState(
	mag: number,
	reserve: number,
	ammoName: string,
	jammed: boolean,
	action: string,
	condition: string?
)
	magLabel.Text = tostring(mag)
	magLabel.TextColor3 = if mag == 0 then Colors.AccentBright else Colors.Text
	magSizeLabel.Text = "/ " .. tostring(currentMagSize)
	ammoLabel.Text = string.format("%s [%dx]", ammoName, reserve)

	if condition and Theme.ConditionColors[condition] then
		conditionLabel.Text = condition
		conditionLabel.TextColor3 = Theme.ConditionColors[condition]
		conditionLabel.Visible = true
	else
		conditionLabel.Visible = false
	end

	if jammed and action == "" then
		statusLabel.Text = "Jammed"
		statusLabel.TextColor3 = Colors.AccentBright
		statusLabel.Visible = true
	elseif action ~= "" then
		statusLabel.Text = action .. "..."
		statusLabel.TextColor3 = Theme.ConditionColors.Worn
		statusLabel.Visible = true
	else
		statusLabel.Visible = false
	end

	local key = if usingGamepad() then "X" else "R"
	reloadHint.Text = string.format("[%s] %s", key, if jammed then "Clear jam" else "Reload")
end

function WeaponHud.hitmarker(headshot: boolean, killed: boolean)
	local color = if headshot or killed then Colors.AccentBright else Color3.new(1, 1, 1)
	hitmarkerScale.Scale = if killed then 1.35 else 1
	hitmarker.Visible = true
	local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, child in hitmarker:GetChildren() do
		if child:IsA("Frame") then
			child.BackgroundColor3 = color
			child.BackgroundTransparency = 0
			TweenService:Create(child, info, { BackgroundTransparency = 1 }):Play()
		end
	end
end

function WeaponHud.notice(text: string)
	noticeToken += 1
	local token = noticeToken
	noticeLabel.Text = text
	noticeLabel.Visible = true
	task.delay(1.5, function()
		if noticeToken == token then
			noticeLabel.Visible = false
		end
	end)
end

return WeaponHud
