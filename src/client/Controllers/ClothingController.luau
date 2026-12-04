--[[
	ClothingController
	The "Clothes" tab (TAB screen and main menu). One row per slot (Skin, Hair, Top, Pants, Boots,
	Hat, Vest, Face, Back, Gloves): "< style >" to change the style, and a row of colour squares.
	Every change is sent to the server (ClothingService), which dresses your character right away
	and saves the outfit so it's the same on every server. Press V for third person to look at it.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Clothing = require(Shared.Config.Clothing)
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local InventoryController = require(script.Parent.InventoryController)

local Colors = Theme.Colors
local ROW = 52

local ClothingController = {}

local outfit = Clothing.clean(nil)
local viewport: ViewportFrame
local world: WorldModel
local previewHint: TextLabel
local preview: Model? = nil
local previewToken = 0
local turn = 0

-- a copy of your character turning in the preview (the server dresses the real one)
local function refreshPreview()
	previewToken += 1
	local mine = previewToken
	task.delay(0.6, function() -- give the server a moment to dress you
		if mine ~= previewToken then
			return
		end
		if preview then
			preview:Destroy()
			preview = nil
		end
		local character = Players.LocalPlayer.Character
		previewHint.Visible = character == nil
		if not character then
			return
		end
		character.Archivable = true
		local copy = character:Clone()
		if not copy then
			return
		end
		for _, item in copy:GetDescendants() do
			if item:IsA("LuaSourceContainer") or item:IsA("Tool") or item:IsA("Sound") then
				item:Destroy()
			elseif item:IsA("BasePart") then
				item.Anchored = item.Name == "HumanoidRootPart"
			end
		end
		copy:PivotTo(CFrame.new())
		copy.Parent = world
		preview = copy
	end)
end
local refreshers: { () -> () } = {}
local sendToken = 0

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function send()
	sendToken += 1
	local mine = sendToken
	task.delay(0.35, function() -- many quick clicks = one message
		if mine == sendToken then
			Remotes.event("ClothingChange"):FireServer(outfit)
			refreshPreview()
		end
	end)
end

local function refreshAll()
	for _, refresh in refreshers do
		refresh()
	end
end

local function buildRow(slot: Clothing.Slot, order: number, parent: Instance)
	local row = frame({
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, ROW),
		BackgroundTransparency = 0.5,
		BackgroundColor3 = Colors.PanelLight,
		Parent = parent,
	})
	Theme.corner(row)
	Theme.label(
		slot.label,
		14,
		{ Position = UDim2.fromOffset(12, 8), FontFace = Theme.Fonts.Bold, Parent = row }
	)

	local styleButton: TextButton? = nil
	if #slot.styles > 1 then
		styleButton = Theme.button("", false, {
			Position = UDim2.fromOffset(12, 26),
			Size = UDim2.fromOffset(170, 22),
			Parent = row,
		})
		local button = styleButton :: TextButton
		button.TextSize = 12
		button.Activated:Connect(function()
			local entry = outfit[slot.id]
			entry[1] = entry[1] % #slot.styles + 1
			refreshAll()
			send()
		end)
	end

	local swatches =
		frame({ Position = UDim2.fromOffset(200, 10), Size = UDim2.new(1, -212, 0, 32), Parent = row })
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(22, 22)
	grid.CellPadding = UDim2.fromOffset(5, 5)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = swatches
	local swatchButtons: { TextButton } = {}
	for index, color in slot.colors do
		local swatch = Instance.new("TextButton")
		swatch.Text = ""
		swatch.AutoButtonColor = false
		swatch.LayoutOrder = index
		swatch.BackgroundColor3 = color
		swatch.BorderSizePixel = 0
		Theme.corner(swatch)
		Theme.stroke(swatch, Colors.Stroke, 1)
		swatch.Parent = swatches
		swatch.Activated:Connect(function()
			outfit[slot.id][2] = index
			refreshAll()
			send()
		end)
		swatchButtons[index] = swatch
	end

	table.insert(refreshers, function()
		local entry = outfit[slot.id]
		if styleButton then
			styleButton.Text = "<  " .. slot.styles[entry[1]] .. "  >"
		end
		for index, swatch in swatchButtons do
			local stroke = swatch:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if index == entry[2] then Colors.AccentBright else Colors.Stroke
				stroke.Thickness = if index == entry[2] then 2 else 1
			end
		end
	end)
end

function ClothingController.init()
	local page = frame({ Name = "ClothesPage" })
	local panel = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0, 1040, 1, 0),
		Parent = page,
	})
	Theme.label(
		"CLOTHES",
		22,
		{ Position = UDim2.fromOffset(16, 12), FontFace = Theme.Fonts.Bold, Parent = panel }
	)
	Theme.label("Saved on every server. Press V to see yourself in third person.", 12, {
		Position = UDim2.fromOffset(16, 42),
		TextColor3 = Colors.TextDim,
		Parent = panel,
	})
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(12, 66)
	list.Size = UDim2.new(0, 700, 1, -78)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 4
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = list

	for index, slot in Clothing.Slots do
		buildRow(slot, index, list)
	end
	refreshAll()

	-- live 3D preview on the right
	viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 0.6
	viewport.BackgroundColor3 = Colors.PanelLight
	viewport.Position = UDim2.new(0, 724, 0, 66)
	viewport.Size = UDim2.new(1, -736, 1, -78)
	viewport.Ambient = Color3.fromRGB(140, 140, 140)
	viewport.LightColor = Color3.fromRGB(255, 244, 228)
	viewport.LightDirection = Vector3.new(-1, -1, -1)
	viewport.Parent = panel
	Theme.corner(viewport)
	world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 1.2, -11), Vector3.new(0, 0.4, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	previewHint = Theme.label("Spawn to see your survivor here", 12, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		TextColor3 = Colors.TextDim,
		Parent = viewport,
	})
	RunService.RenderStepped:Connect(function(dt)
		local model = preview
		if model and viewport.Visible and page.Visible then
			turn += dt * 0.5
			model:PivotTo(CFrame.Angles(0, turn, 0))
		end
	end)
	page:GetPropertyChangedSignal("Visible"):Connect(function()
		if page.Visible then
			refreshPreview()
		end
	end)

	InventoryController.addPage("Clothes", page)

	Remotes.event("MenuSync").OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "Clothing" then
			outfit = Clothing.clean(data)
			refreshAll()
		end
	end)
end

return ClothingController
