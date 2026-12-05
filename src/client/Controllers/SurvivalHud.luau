--[[
	SurvivalHud  (bottom left + top right, docs/STYLE-GUIDE.md section 30)
	  Bottom left  three meters stacked like the reference: HEALTH, FOOD, WATER. Each is a short
	               label with a bar that fills from the bottom; it turns blood red under 25 %.
	  Top right    the starter quests list (from QuestService's "Quest_<id>" attributes) with the
	               nearest unvisited place and its distance in metres (1 stud = 0.28 m), and a
	               floating marker "Name - 120 M" over that place in the world.
	Display only: the server owns the numbers.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Island = require(Shared.World.Island)
local Theme = require(script.Parent.Parent.UI.Theme)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local METRES_PER_STUD = 0.28
local BLOOD = Color3.fromRGB(122, 31, 31)

local QUESTS = {
	{ id = "FoodWater", text = "Find food or water" },
	{ id = "Explore", text = "Explore a nearby location" },
	{ id = "Zombie", text = "Kill a zombie" },
	{ id = "Backpack", text = "Find a backpack" },
}

local SurvivalHud = {}

local meters: { [string]: { fill: Frame, value: TextLabel } } = {}
local questRows: { [string]: TextLabel } = {}
local questPanel: Frame
local nearestLabel: TextLabel
local waypoint: BillboardGui
local waypointText: TextLabel
local zoneLabel: TextLabel

local function meter(parent: Instance, name: string, order: number)
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.LayoutOrder = order
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(46, 70)
	holder.Parent = parent
	local back = Instance.new("Frame")
	back.BorderSizePixel = 0
	back.BackgroundColor3 = Colors.Panel
	back.BackgroundTransparency = 0.25
	back.Position = UDim2.fromOffset(15, 0)
	back.Size = UDim2.fromOffset(16, 52)
	back.ClipsDescendants = true
	back.Parent = holder
	Theme.corner(back)
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Colors.Text
	fill.Parent = back
	local value = Theme.label(name, 10, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 55),
		TextColor3 = Colors.TextDim,
		Parent = holder,
	})
	meters[name] = { fill = fill, value = value }
end

local function setMeter(name: string, percent: number)
	local m = meters[name]
	percent = math.clamp(percent, 0, 100)
	m.fill.Size = UDim2.fromScale(1, percent / 100)
	m.fill.BackgroundColor3 = if percent < 25 then BLOOD else Colors.Text
	m.value.TextColor3 = if percent < 25 then Colors.Warn else Colors.TextDim
end

local function nearestPlace(): (Island.Location?, number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil, 0
	end
	local best, bestDistance = nil, math.huge
	for _, location in Island.Locations do
		local distance = Vector2.new(root.Position.X - location.x, root.Position.Z - location.z).Magnitude
		if distance < bestDistance then
			best, bestDistance = location, distance
		end
	end
	return best, bestDistance
end

local function refresh()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	setMeter("HEALTH", if humanoid then humanoid.Health / humanoid.MaxHealth * 100 else 0)
	setMeter("FOOD", (player:GetAttribute("Hunger") :: number?) or 100)
	setMeter("WATER", (player:GetAttribute("Thirst") :: number?) or 100)

	-- which loot zone you're in (green / yellow / red)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local zone = Island.zoneAt(root.Position.X, root.Position.Z)
		zoneLabel.Text = string.upper(zone) .. " ZONE"
		zoneLabel.TextColor3 = Island.ZoneColors[zone]
	end

	local done = player:GetAttribute("StarterDone") == true
	questPanel.Visible = not done
	for _, quest in QUESTS do
		local finished = player:GetAttribute("Quest_" .. quest.id) == true
		questRows[quest.id].Text = (if finished then "[x] " else "[ ] ") .. quest.text
		questRows[quest.id].TextColor3 = if finished then Colors.TextDim else Colors.Text
	end
	local place, distance = nearestPlace()
	local exploring = not done and not player:GetAttribute("Quest_Explore") and place ~= nil
	if place and exploring then
		local text = string.format("%s - %d M", place.name, math.floor(distance * METRES_PER_STUD))
		nearestLabel.Text = "Nearest: " .. text
		waypointText.Text = text
		local y = Island.sample(place.x, place.z)
		waypoint.StudsOffsetWorldSpace = Vector3.new(place.x, y + 40, place.z)
	end
	nearestLabel.Visible = exploring
	waypoint.Enabled = exploring
end

function SurvivalHud.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SurvivalHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")

	local stack = Instance.new("Frame")
	stack.BackgroundTransparency = 1
	stack.AnchorPoint = Vector2.new(0, 1)
	stack.Position = UDim2.new(0, 14, 1, -14)
	stack.Size = UDim2.fromOffset(160, 70)
	stack.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = stack
	meter(stack, "HEALTH", 1)
	meter(stack, "FOOD", 2)
	meter(stack, "WATER", 3)
	zoneLabel = Theme.label("", 11, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -88),
		FontFace = Theme.Fonts.Bold,
		TextStrokeTransparency = 0.5,
		Parent = gui,
	})

	questPanel = Instance.new("Frame")
	questPanel.BackgroundTransparency = 1
	questPanel.AnchorPoint = Vector2.new(1, 0)
	questPanel.Position = UDim2.new(1, -12, 0, 52)
	questPanel.Size = UDim2.fromOffset(280, 120)
	questPanel.Parent = gui
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.Padding = UDim.new(0, 2)
	list.Parent = questPanel
	Theme.label("STARTER QUESTS", 12, {
		LayoutOrder = 0,
		FontFace = Theme.Fonts.Bold,
		TextColor3 = Colors.AccentBright,
		TextStrokeTransparency = 0.6,
		Parent = questPanel,
	})
	for index, quest in QUESTS do
		questRows[quest.id] = Theme.label(quest.text, 12, {
			LayoutOrder = index,
			TextStrokeTransparency = 0.6,
			Parent = questPanel,
		})
	end
	nearestLabel = Theme.label("", 11, {
		LayoutOrder = 10,
		TextColor3 = Colors.AccentBright,
		TextStrokeTransparency = 0.6,
		Parent = questPanel,
	})
	Theme.label("Finish all four for a starter pack", 10, {
		LayoutOrder = 11,
		TextColor3 = Colors.TextDim,
		Parent = questPanel,
	})

	-- the world marker over the nearest place
	waypoint = Instance.new("BillboardGui")
	waypoint.Name = "QuestWaypoint"
	waypoint.AlwaysOnTop = true
	waypoint.Size = UDim2.fromOffset(220, 46)
	waypoint.LightInfluence = 0
	waypoint.Enabled = false
	waypoint.Parent = gui
	Theme.label("⌂", 18, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		FontFace = Theme.Fonts.Bold,
		TextColor3 = Colors.AccentBright,
		Parent = waypoint,
	})
	waypointText = Theme.label("", 13, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 22),
		TextStrokeTransparency = 0.4,
		Parent = waypoint,
	})
	waypoint.Adornee = Workspace.Terrain

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= 0.25 then
			elapsed = 0
			refresh()
		end
	end)
end

return SurvivalHud
