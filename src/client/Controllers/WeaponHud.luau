--[[
	WeaponHud
	Draws the crosshair, hitmarker and the weapon info block (bottom left).
	It only DISPLAYS what the server says; it never decides anything.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.UI.Theme)

local player = Players.LocalPlayer
local Colors = Theme.Colors

local WeaponHud = {}

local gui: ScreenGui
local crosshair: Frame
local hitmarker: Frame
local hitmarkerScale: UIScale
local infoPanel: Frame
local nameLabel: TextLabel
local magLabel: TextLabel
local reserveLabel: TextLabel
local modeLabel: TextLabel
local statusLabel: TextLabel
local noticeLabel: TextLabel
local reloadKey: TextLabel
local reloadAction: TextLabel
local cameraKey: TextLabel

local noticeToken = 0

local function usingGamepad(): boolean
	local last = UserInputService:GetLastInputType()
	return last.Name:find("Gamepad") ~= nil
end

local function line(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	rotation: number?,
	outline: boolean?
): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = size
	frame.Position = position
	frame.Rotation = rotation or 0
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BorderSizePixel = 0
	if outline ~= false then
		Theme.stroke(frame, Color3.new(0, 0, 0), 1).Transparency = 0.5
	end
	frame.Parent = parent
	return frame
end

local function buildCrosshair()
	crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(40, 40)
	crosshair.BackgroundTransparency = 1
	crosshair.Parent = gui

	local gap, length, width = 5, 7, 2
	local center = UDim2.fromScale(0.5, 0.5)
	line(crosshair, UDim2.fromOffset(width, width), center) -- center dot
	line(crosshair, UDim2.fromOffset(width, length), center + UDim2.fromOffset(0, -(gap + length / 2)))
	line(crosshair, UDim2.fromOffset(width, length), center + UDim2.fromOffset(0, gap + length / 2))
	line(crosshair, UDim2.fromOffset(length, width), center + UDim2.fromOffset(-(gap + length / 2), 0))
	line(crosshair, UDim2.fromOffset(length, width), center + UDim2.fromOffset(gap + length / 2, 0))

	hitmarker = Instance.new("Frame")
	hitmarker.Name = "Hitmarker"
	hitmarker.AnchorPoint = Vector2.new(0.5, 0.5)
	hitmarker.Position = UDim2.fromScale(0.5, 0.5)
	hitmarker.Size = UDim2.fromOffset(28, 28)
	hitmarker.BackgroundTransparency = 1
	hitmarker.Visible = false
	hitmarker.Parent = gui
	hitmarkerScale = Instance.new("UIScale")
	hitmarkerScale.Parent = hitmarker

	local offset = 7
	for _, corner in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local rotation = if corner[1] == corner[2] then 45 else -45
		line(
			hitmarker,
			UDim2.fromOffset(2, 8),
			center + UDim2.fromOffset(corner[1] * offset, corner[2] * offset),
			rotation,
			false
		)
	end
end

local function buildInfoPanel()
	infoPanel = Theme.panel({
		Name = "WeaponInfo",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(170, 0),
		Visible = false,
	})
	infoPanel.Parent = gui

	-- thin dark-red strip on the left edge
	local strip = Instance.new("Frame")
	strip.Name = "Accent"
	strip.BackgroundColor3 = Colors.Accent
	strip.BorderSizePixel = 0
	strip.Size = UDim2.new(0, 2, 1, 0)
	strip.Parent = infoPanel

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.AutomaticSize = Enum.AutomaticSize.XY
	content.Size = UDim2.fromOffset(170, 0)
	content.Parent = infoPanel

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = content

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 3)
	list.Parent = content

	nameLabel = Theme.label("", 15, { LayoutOrder = 1 })
	nameLabel.Parent = content

	local ammoRow = Instance.new("Frame")
	ammoRow.BackgroundTransparency = 1
	ammoRow.AutomaticSize = Enum.AutomaticSize.XY
	ammoRow.LayoutOrder = 2
	ammoRow.Parent = content
	local ammoLayout = Instance.new("UIListLayout")
	ammoLayout.FillDirection = Enum.FillDirection.Horizontal
	ammoLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	ammoLayout.Padding = UDim.new(0, 4)
	ammoLayout.Parent = ammoRow

	magLabel = Theme.label("0", 24, { LayoutOrder = 1 })
	magLabel.Parent = ammoRow
	reserveLabel = Theme.label("/ 0", 14, { LayoutOrder = 2, TextColor3 = Colors.TextDim })
	reserveLabel.Parent = ammoRow

	modeLabel =
		Theme.label("", 12, { LayoutOrder = 3, TextColor3 = Colors.TextDim, FontFace = Theme.Fonts.Regular })
	modeLabel.Parent = content

	statusLabel = Theme.label("", 13, { LayoutOrder = 4, Visible = false })
	statusLabel.Parent = content

	local hints = Instance.new("Frame")
	hints.BackgroundTransparency = 1
	hints.AutomaticSize = Enum.AutomaticSize.XY
	hints.LayoutOrder = 5
	hints.Parent = content
	local hintLayout = Instance.new("UIListLayout")
	hintLayout.Padding = UDim.new(0, 4)
	hintLayout.Parent = hints
	local hintPadding = Instance.new("UIPadding")
	hintPadding.PaddingTop = UDim.new(0, 4)
	hintPadding.Parent = hints

	local reloadRow, cameraRow
	reloadRow, reloadKey, reloadAction = Theme.keyHint("R", "Reload")
	reloadRow.Parent = hints
	cameraRow, cameraKey = Theme.keyHint("V", "Camera")
	cameraRow.Parent = hints

	noticeLabel = Theme.label("", 14, {
		Name = "Notice",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 46),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Colors.AccentBright,
		TextStrokeTransparency = 0.6,
		Visible = false,
	})
	noticeLabel.Parent = gui
end

local function refreshKeys()
	if not reloadKey then
		return
	end
	local pad = usingGamepad()
	reloadKey.Text = if pad then "X" else "R"
	cameraKey.Text = if pad then "R3" else "V"
end

function WeaponHud.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "WeaponHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- so the crosshair sits on the exact screen center we aim at
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	buildCrosshair()
	buildInfoPanel()
	refreshKeys()
	UserInputService.LastInputTypeChanged:Connect(refreshKeys)
end

function WeaponHud.show(displayName: string, fireMode: string, ammoType: string)
	nameLabel.Text = string.upper(displayName)
	modeLabel.Text =
		string.upper((if fireMode == "Auto" then "Full-Auto" else "Semi-Auto") .. "  |  " .. ammoType)
	infoPanel.Visible = true
	gui.Enabled = true
	UserInputService.MouseIconEnabled = false
end

function WeaponHud.hide()
	infoPanel.Visible = false
	gui.Enabled = false
	UserInputService.MouseIconEnabled = true
end

function WeaponHud.setState(mag: number, reserve: number, jammed: boolean, action: string)
	magLabel.Text = tostring(mag)
	magLabel.TextColor3 = if mag == 0 then Colors.AccentBright else Colors.Text
	reserveLabel.Text = "/ " .. tostring(reserve)
	reloadAction.Text = if jammed then "CLEAR JAM" else "RELOAD"

	if jammed and action == "" then
		statusLabel.Text = "JAMMED"
		statusLabel.TextColor3 = Colors.AccentBright
		statusLabel.Visible = true
	elseif action ~= "" then
		statusLabel.Text = string.upper(action) .. "..."
		statusLabel.TextColor3 = Colors.Warn
		statusLabel.Visible = true
	else
		statusLabel.Visible = false
	end
end

function WeaponHud.hitmarker(headshot: boolean, killed: boolean)
	local color = if headshot or killed then Colors.AccentBright else Color3.new(1, 1, 1)
	for _, child in hitmarker:GetChildren() do
		if child:IsA("Frame") then
			child.BackgroundColor3 = color
			child.BackgroundTransparency = 0
		end
	end
	hitmarkerScale.Scale = if killed then 1.35 else 1
	hitmarker.Visible = true

	local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, child in hitmarker:GetChildren() do
		if child:IsA("Frame") then
			TweenService:Create(child, info, { BackgroundTransparency = 1 }):Play()
		end
	end
end

function WeaponHud.notice(text: string)
	noticeToken += 1
	local token = noticeToken
	noticeLabel.Text = string.upper(text)
	noticeLabel.Visible = true
	task.delay(1.5, function()
		if noticeToken == token then
			noticeLabel.Visible = false
		end
	end)
end

return WeaponHud
