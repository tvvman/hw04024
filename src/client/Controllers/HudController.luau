--[[
	HudController  (docs/STYLE-GUIDE.md section 7): the always-on HUD
	  - top centre: compass strip (N, NE, E ... + degree ticks, a triangle marks where you face)
	  - top right: FPS and "Server: players/max"
	  - bottom: one row of small grey key hints under the hotbar (only keys that already work)
	  - a light vignette around the screen edges
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Parent.UI.Theme)
local Settings = require(script.Parent.Parent.Settings)

local player = Players.LocalPlayer
local Colors = Theme.Colors

local COMPASS_WIDTH = 380
local COMPASS_RANGE = 80 -- degrees visible to each side of the centre
local LETTERS =
	{ [0] = "N", [45] = "NE", [90] = "E", [135] = "SE", [180] = "S", [225] = "SW", [270] = "W", [315] = "NW" }

local HudController = {}

local gui: ScreenGui
local hintsLabel: Frame
local compassStrip: Frame
-- markers on the compass pointing at places in the world (pings, later: banner, map markers)
local compassMarkers: { [string]: { position: Vector3, frame: Frame } } = {}

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

-- Facing direction in degrees: 0 = north (-Z), 90 = east (+X).
local function cameraHeading(): number
	local look = Workspace.CurrentCamera.CFrame.LookVector
	return math.deg(math.atan2(look.X, -look.Z)) % 360
end

local function buildCompass()
	local strip = frame({
		Name = "Compass",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(COMPASS_WIDTH, 30),
		ClipsDescendants = true,
		BackgroundTransparency = 0.55,
		BackgroundColor3 = Colors.Panel,
		Parent = gui,
	})
	-- fade the ends of the strip
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0),
		NumberSequenceKeypoint.new(0.85, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = strip

	-- facing marker: a small triangle (a rotated square, half hidden above the strip)
	local marker = frame({
		Name = "Facing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(7, 7),
		Rotation = 45,
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Text,
		Parent = gui,
	})
	marker.ZIndex = 2

	local marks: { { degrees: number, tick: Frame, label: TextLabel? } } = {}
	for degrees = 0, 345, 15 do
		local letter = LETTERS[degrees]
		local tickFrame = frame({
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromOffset(1, if letter then 7 else 4),
			Position = UDim2.fromOffset(0, 2),
			BackgroundTransparency = if letter then 0.1 else 0.45,
			BackgroundColor3 = Colors.Text,
			Parent = strip,
		})
		local label: TextLabel? = nil
		local text = letter or tostring(degrees)
		label = Theme.label(text, if letter then 13 else 10, {
			AnchorPoint = Vector2.new(0.5, 0),
			AutomaticSize = Enum.AutomaticSize.None,
			Size = UDim2.fromOffset(30, 14),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = if letter then Colors.Text else Colors.TextDim,
			FontFace = if letter then Theme.Fonts.Medium else Theme.Fonts.Regular,
			Parent = strip,
		})
		table.insert(marks, { degrees = degrees, tick = tickFrame, label = label })
	end

	compassStrip = strip
	RunService.RenderStepped:Connect(function()
		local heading = cameraHeading()
		local cameraPosition = Workspace.CurrentCamera.CFrame.Position
		for _, pinned in compassMarkers do
			local offset = pinned.position - cameraPosition
			local bearing = math.deg(math.atan2(offset.X, -offset.Z)) % 360
			local delta = (bearing - heading + 540) % 360 - 180
			-- outside the visible range: stick to the edge, dimmed
			local inside = math.abs(delta) <= COMPASS_RANGE
			local x = math.clamp(0.5 + delta / (COMPASS_RANGE * 2), 0.04, 0.96)
			pinned.frame.Position = UDim2.new(x, 0, 1, -4)
			pinned.frame.BackgroundTransparency = if inside then 0 else 0.5
		end
		for _, mark in marks do
			local delta = (mark.degrees - heading + 540) % 360 - 180
			local show = math.abs(delta) <= COMPASS_RANGE
			local x = 0.5 + delta / (COMPASS_RANGE * 2)
			mark.tick.Visible = show
			mark.tick.Position = UDim2.new(x, 0, 0, 1)
			if mark.label then
				mark.label.Visible = show
				mark.label.Position = UDim2.new(x, 0, 0, 11)
			end
		end
	end)
end

local function buildStats()
	local stats = Theme.label("", 11, {
		Name = "Stats",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Colors.TextDim,
		FontFace = Theme.Fonts.Regular,
		Parent = gui,
	})

	local frames, elapsed = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		frames += 1
		elapsed += dt
		if elapsed >= 0.5 then
			stats.Text = string.format(
				"FPS %d\nServer: %d/%d",
				math.floor(frames / elapsed + 0.5),
				#Players:GetPlayers(),
				Players.MaxPlayers
			)
			frames, elapsed = 0, 0
		end
	end)
end

-- the key bar above the hotbar: [L-SHIFT] Sprint (Hold)  [C] Crouch  [X] Lay Down ...
local KEYBOARD_HINTS = {
	{ "L-SHIFT", "Sprint (Hold)" },
	{ "C", "Crouch" },
	{ "X", "Lay Down" },
	{ "V", "Perspective" },
	{ "M", "Map" },
	{ "TAB", "Inventory" },
	{ "G", "Ping" },
}
local PAD_HINTS = {
	{ "L3", "Sprint" },
	{ "B", "Crouch" },
	{ "Y", "Lay Down" },
	{ "R3", "Perspective" },
	{ "D-DOWN", "Map" },
	{ "BACK", "Inventory" },
	{ "D-UP", "Ping" },
}

local function refreshHints()
	for _, child in hintsLabel:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local pad = UserInputService:GetLastInputType().Name:find("Gamepad") ~= nil
	for index, hint in (if pad then PAD_HINTS else KEYBOARD_HINTS) do
		local box = Theme.panel({
			LayoutOrder = index,
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			Parent = hintsLabel,
		})
		local row = Instance.new("UIListLayout")
		row.FillDirection = Enum.FillDirection.Horizontal
		row.VerticalAlignment = Enum.VerticalAlignment.Center
		row.Padding = UDim.new(0, 8)
		row.Parent = box
		local padding = Instance.new("UIPadding")
		padding.PaddingRight = UDim.new(0, 10)
		padding.Parent = box
		local key = Theme.label(hint[1], 11, {
			LayoutOrder = 1,
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			FontFace = Theme.Fonts.Bold,
			BackgroundTransparency = 0,
			BackgroundColor3 = Colors.PanelLight,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = box,
		})
		local keyPadding = Instance.new("UIPadding")
		keyPadding.PaddingLeft = UDim.new(0, 7)
		keyPadding.PaddingRight = UDim.new(0, 7)
		keyPadding.Parent = key
		Theme.label(hint[2], 12, { LayoutOrder = 2, TextColor3 = Colors.TextDim, Parent = box })
	end
end

local function buildHints()
	hintsLabel = frame({
		Name = "KeyHints",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -(Theme.Layout.HotbarBottom + Theme.Layout.HotbarSlot + 12)),
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = gui,
	})
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = hintsLabel
	refreshHints()
	UserInputService.LastInputTypeChanged:Connect(refreshHints)
	hintsLabel.Visible = Settings.get("KeyHints")
	Settings.onChanged("KeyHints", function(on)
		hintsLabel.Visible = on
	end)
end

local function buildVignette()
	local holder = frame({ Name = "Vignette", Size = UDim2.fromScale(1, 1), Parent = gui })
	holder.ZIndex = -10
	-- four soft dark edges; each fades from ~45% black at the edge to clear
	local edges = {
		{ size = UDim2.new(1, 0, 0.22, 0), position = UDim2.fromScale(0, 0), rotation = 90 },
		{ size = UDim2.new(1, 0, 0.22, 0), position = UDim2.new(0, 0, 0.78, 0), rotation = -90 },
		{ size = UDim2.new(0.16, 0, 1, 0), position = UDim2.fromScale(0, 0), rotation = 0 },
		{ size = UDim2.new(0.16, 0, 1, 0), position = UDim2.new(0.84, 0, 0, 0), rotation = 180 },
	}
	for _, edge in edges do
		local f = frame({
			Size = edge.size,
			Position = edge.position,
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.new(0, 0, 0),
			Parent = holder,
		})
		f.ZIndex = -10
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = edge.rotation
		gradient.Transparency = NumberSequence.new(0.55, 1)
		gradient.Parent = f
	end
end

-- Shows a coloured marker on the compass pointing at `position` (replaces a marker with the same id).
function HudController.setCompassMarker(id: string, position: Vector3, color: Color3)
	HudController.removeCompassMarker(id)
	if not compassStrip then
		return
	end
	local marker = frame({
		Name = "Marker_" .. id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(8, 8),
		Rotation = 45,
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		Parent = compassStrip,
	})
	marker.ZIndex = 3
	compassMarkers[id] = { position = position, frame = marker }
end

function HudController.removeCompassMarker(id: string)
	local marker = compassMarkers[id]
	compassMarkers[id] = nil
	if marker then
		marker.frame:Destroy()
	end
end

function HudController.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = -1 -- under menus and the weapon HUD
	gui.Parent = player:WaitForChild("PlayerGui")

	buildVignette()
	buildCompass()
	buildStats()
	buildHints()
end

return HudController
