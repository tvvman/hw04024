--[[
	MapController  (docs/STYLE-GUIDE.md section 9, docs/13-ISLAND.md)
	[M] (gamepad D-pad down) opens the island map: drawn from Shared/World/Island in big pixels, so it
	always matches the world. Main roads red, side roads yellow, the river and lake blue, an A-H x 1-8
	grid, the names of every place, a scribbled note, and you (the white arrow) with your grid square.
	Also: when you walk into a place its name fades in at the top of the screen.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Island = require(Shared.World.Island)
local Theme = require(script.Parent.Parent.UI.Theme)
local CameraController = require(script.Parent.CameraController)
local HudController = require(script.Parent.HudController)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local CELLS = 64 -- map pixels per side
local SIZE = Island.Half * 2

local MapController = {}

local KIND_COLORS: { [string]: Color3 } = {
	sea = Color3.fromRGB(52, 84, 92),
	water = Color3.fromRGB(54, 90, 110),
	road = Color3.fromRGB(196, 196, 186),
	track = Color3.fromRGB(176, 150, 86),
	sand = Color3.fromRGB(176, 164, 122),
	rock = Color3.fromRGB(118, 114, 106),
	town = Color3.fromRGB(128, 118, 100),
	field = Color3.fromRGB(138, 126, 84),
	forest = Color3.fromRGB(58, 84, 50),
	grass = Color3.fromRGB(92, 118, 70),
}

local gui: ScreenGui
local mapFrame: Frame
local youMarker: Frame
local dropMarker: TextLabel
local youLabel: TextLabel
local titleLabel: TextLabel
local built = false
local isOpen = false
local currentPlace: string? = nil

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function toMap(x: number, z: number): (number, number)
	return (x + Island.Half) / SIZE, (z + Island.Half) / SIZE
end

local function line(a: Vector2, b: Vector2, thickness: number, color: Color3, z: number)
	local ax, ay = toMap(a.X, a.Y)
	local bx, by = toMap(b.X, b.Y)
	local length = (b - a).Magnitude / SIZE
	frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale((ax + bx) / 2, (ay + by) / 2),
		Size = UDim2.new(length, thickness, 0, thickness),
		Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X)),
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		ZIndex = z,
		Parent = mapFrame,
	})
end

local function build()
	built = true
	-- land and sea in big pixels, a little lighter on high ground
	for cx = 0, CELLS - 1 do
		for cz = 0, CELLS - 1 do
			local x = -Island.Half + (cx + 0.5) * SIZE / CELLS
			local z = -Island.Half + (cz + 0.5) * SIZE / CELLS
			local height, kind = Island.sample(x, z)
			if kind == "road" or kind == "track" then
				kind = "grass" -- roads are drawn as lines below
			end
			local color = KIND_COLORS[kind] or KIND_COLORS.grass
			if kind ~= "sea" and kind ~= "water" then
				color = color:Lerp(Color3.fromRGB(200, 196, 170), math.clamp(height / 120, 0, 0.35))
			end
			frame({
				Position = UDim2.fromScale(cx / CELLS, cz / CELLS),
				Size = UDim2.fromScale(1 / CELLS + 0.001, 1 / CELLS + 0.001),
				BackgroundTransparency = 0,
				BackgroundColor3 = color,
				Parent = mapFrame,
			})
		end
	end

	-- river, roads
	for index = 1, #Island.River.points - 1 do
		line(Island.River.points[index], Island.River.points[index + 1], 4, KIND_COLORS.water, 2)
	end
	for _, roads in { { Island.SideRoads, KIND_COLORS.track, 2 }, { Island.MainRoads, KIND_COLORS.road, 4 } } do
		for _, points in roads[1].lines do
			for index = 1, #points - 1 do
				line(points[index], points[index + 1], roads[3], roads[2], 3)
			end
		end
	end

	-- grid A-H x 1-8
	for index = 0, 8 do
		local t = index / 8
		frame({
			Position = UDim2.fromScale(t, 0),
			Size = UDim2.new(0, 1, 1, 0),
			BackgroundTransparency = 0.6,
			BackgroundColor3 = Color3.new(0, 0, 0),
			ZIndex = 4,
			Parent = mapFrame,
		})
		frame({
			Position = UDim2.fromScale(0, t),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundTransparency = 0.6,
			BackgroundColor3 = Color3.new(0, 0, 0),
			ZIndex = 4,
			Parent = mapFrame,
		})
		if index < 8 then
			Theme.label(string.char(65 + index), 16, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(t + 1 / 16, 0, 0, -4),
				Parent = mapFrame,
			})
			Theme.label(tostring(index + 1), 16, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(0, -6, t + 1 / 16, 0),
				Parent = mapFrame,
			})
		end
	end

	-- places, each on a coloured zone circle (green / yellow / red loot + danger, Island.zoneAt)
	for _, location in Island.Locations do
		local u, v = toMap(location.x, location.z)
		local reach = math.max(location.radius, 80) * 2.2 / (Island.Half * 2)
		local zone = frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(u, v),
			Size = UDim2.fromScale(reach * 2, reach * 2),
			BackgroundTransparency = 0.72,
			BackgroundColor3 = Island.ZoneColors[location.zone],
			ZIndex = 4,
			Parent = mapFrame,
		})
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = zone
		local ring = Instance.new("UIStroke")
		ring.Color = Island.ZoneColors[location.zone]
		ring.Thickness = 2
		ring.Transparency = 0.2
		ring.Parent = zone
		frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(u, v),
			Size = UDim2.fromOffset(6, 6),
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.fromRGB(20, 20, 20),
			ZIndex = 5,
			Parent = mapFrame,
		})
		local label = Theme.label(string.upper(location.name), 12, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(u, 0, v, -6),
			TextColor3 = Color3.fromRGB(240, 236, 220),
			TextStrokeTransparency = 0.2,
			ZIndex = 6,
			Parent = mapFrame,
		})
		label.TextStrokeColor3 = Color3.new(0, 0, 0)
	end

	-- a scribbled note in the corner
	local note = Theme.label(Island.Note, 12, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -12),
		Size = UDim2.fromOffset(180, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		Rotation = -4,
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(214, 206, 176),
		TextColor3 = Color3.fromRGB(60, 40, 30),
		ZIndex = 7,
		Parent = mapFrame,
	})
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = note

	-- supply drop (red X)
	dropMarker = Theme.label("X", 22, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextColor3 = Color3.fromRGB(255, 60, 50),
		FontFace = Theme.Fonts.Bold,
		TextStrokeTransparency = 0,
		Visible = false,
		ZIndex = 8,
		Parent = mapFrame,
	})

	-- you
	youMarker = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(34, 34),
		BackgroundTransparency = 0.35,
		BackgroundColor3 = Colors.AccentBright,
		ZIndex = 9,
		Parent = mapFrame,
	})
	local ring = Instance.new("UICorner")
	ring.CornerRadius = UDim.new(1, 0)
	ring.Parent = youMarker
	Theme.stroke(youMarker, Color3.new(1, 1, 1), 2)
	Theme.label("^", 30, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.6),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Theme.Fonts.Bold,
		TextStrokeTransparency = 0,
		ZIndex = 9,
		Parent = youMarker,
	})
end

local function setOpen(open: boolean)
	if open == isOpen then
		return
	end
	isOpen = open
	if open and not built then
		build()
	end
	gui.Enabled = open
	CameraController.setUiOpen(open)
end

local function updateYou()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		youMarker.Visible = false
		youLabel.Text = ""
		return
	end
	local u, v = toMap(root.Position.X, root.Position.Z)
	youMarker.Visible = true
	youMarker.Position = UDim2.fromScale(u, v)
	local look = Workspace.CurrentCamera.CFrame.LookVector
	youMarker.Rotation = math.deg(math.atan2(look.X, -look.Z))
	youLabel.Text = "You are in " .. Island.gridLabel(root.Position.X, root.Position.Z)
	local drop = Workspace:GetAttribute("SupplyDrop")
	dropMarker.Visible = typeof(drop) == "Vector3"
	if typeof(drop) == "Vector3" then
		local du, dv = toMap(drop.X, drop.Z)
		dropMarker.Position = UDim2.fromScale(du, dv)
	end
end

-- big place name at the top when you walk into somewhere new
local function checkPlace()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not Workspace:GetAttribute("IslandMap") then
		return -- only on the island, not on the old test ground
	end
	local found: string? = nil
	local zone = Island.zoneAt(root.Position.X, root.Position.Z)
	for _, location in Island.Locations do
		local reach = math.max(location.radius, if location.kind == "lake" then 140 else 120) + 30
		if
			(Vector2.new(root.Position.X, root.Position.Z) - Vector2.new(location.x, location.z)).Magnitude
			< reach
		then
			found = location.name
		end
	end
	if found and found ~= currentPlace then
		titleLabel.Text = string.upper(found) .. "\n" .. string.upper(zone) .. " ZONE"
		titleLabel.TextTransparency = 1
		titleLabel.Visible = true
		TweenService:Create(titleLabel, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
		task.delay(3.5, function()
			if string.find(titleLabel.Text, string.upper(found), 1, true) == 1 then
				TweenService:Create(titleLabel, TweenInfo.new(1.2), { TextTransparency = 1 }):Play()
			end
		end)
	end
	currentPlace = found
end

function MapController.init()
	local playerGui = player:WaitForChild("PlayerGui")
	gui = Instance.new("ScreenGui")
	gui.Name = "IslandMap"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui.Enabled = false
	gui.Parent = playerGui

	frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.25,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Active = true,
		Parent = gui,
	})
	mapFrame = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.82, 0.82),
		BackgroundTransparency = 0,
		BackgroundColor3 = KIND_COLORS.sea,
		ClipsDescendants = false,
		Parent = gui,
	})
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = mapFrame
	Theme.stroke(mapFrame, Colors.StrokeLight, 2)

	Theme.label("HOLLOW COUNTY", 28, {
		Position = UDim2.fromOffset(30, 20),
		FontFace = Theme.Fonts.Bold,
		Parent = gui,
	})
	youLabel = Theme.label(
		"",
		16,
		{ Position = UDim2.fromOffset(30, 56), TextColor3 = Colors.TextDim, Parent = gui }
	)
	Theme.label("[M] Close", 13, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -30, 0, 26),
		TextColor3 = Colors.TextDim,
		Parent = gui,
	})

	-- place names fade in on their own screen (always on)
	local titleGui = Instance.new("ScreenGui")
	titleGui.Name = "PlaceTitle"
	titleGui.ResetOnSpawn = false
	titleGui.DisplayOrder = 5
	titleGui.Parent = playerGui
	titleLabel = Theme.label("", 30, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 90),
		FontFace = Theme.Fonts.Bold,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		Visible = false,
		Parent = titleGui,
	})

	ContextActionService:BindAction("HC_Map", function(_, state)
		if state == Enum.UserInputState.Begin then
			setOpen(not isOpen)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.M, Enum.KeyCode.DPadDown)

	RunService.RenderStepped:Connect(function()
		if isOpen then
			updateYou()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			checkPlace()
		end
	end)
	-- supply drop on the compass
	local function onDrop()
		local drop = Workspace:GetAttribute("SupplyDrop")
		if typeof(drop) == "Vector3" then
			HudController.setCompassMarker("SupplyDrop", drop, Color3.fromRGB(255, 60, 50))
		else
			HudController.removeCompassMarker("SupplyDrop")
		end
	end
	Workspace:GetAttributeChangedSignal("SupplyDrop"):Connect(onDrop)
	onDrop()

	player.CharacterAdded:Connect(function()
		setOpen(false)
		currentPlace = nil
	end)
end

return MapController
