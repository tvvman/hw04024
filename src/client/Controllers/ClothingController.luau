--[[
	ClothingController  (Character screen, docs/STYLE-GUIDE.md section 31)
	Laid out like the reference: on the left a scrolling panel of tiles for one category, a column of
	big category buttons (HEAD / SHIRT / PANTS / GEAR) next to it, your survivor turning in the middle
	and "Equipped Items" on the right.
	  every slot = a grid of style tiles + a grid of colour squares (skin tones are big squares)
	  locked tiles show "LOCKED 12/25": zombie kills needed (all-time, saved; the server checks)
	Every change goes to the server (ClothingService), which dresses your character and saves the
	outfit, so it's the same on every server. Shown in the TAB screen and in the main menu.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Clothing = require(Shared.Config.Clothing)
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local InventoryController = require(script.Parent.InventoryController)
local Toast = require(script.Parent.Parent.UI.Toast)
local OutfitBuilder = require(Shared.World.OutfitBuilder)

local Colors = Theme.Colors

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

local refreshTilesLater: () -> () = function() end -- set once the tiles exist (below)

local function send()
	sendToken += 1
	local mine = sendToken
	task.delay(0.35, function() -- many quick clicks = one message
		if mine == sendToken then
			Remotes.event("ClothingChange"):FireServer(outfit)
			refreshPreview()
			refreshTilesLater() -- the tiles show the new colour too
		end
	end)
end

local function refreshAll()
	for _, refresh in refreshers do
		refresh()
	end
end

local player = Players.LocalPlayer

-- little 3D pictures on the style tiles: YOUR character wearing that style, close up on the
-- body part it changes (OutfitBuilder draws exactly what the server will)
type TilePreview = { slot: Clothing.Slot, style: number, viewport: ViewportFrame, section: string }
local tilePreviews: { TilePreview } = {}
local currentSection = "Head"
local previewsToken = 0
local FOCUS: { [string]: { part: string, distance: number, back: boolean? } } = {
	Build = { part = "UpperTorso", distance = 9 },
	Brows = { part = "Head", distance = 2.6 },
	Beard = { part = "Head", distance = 2.8 },
	Scar = { part = "Head", distance = 2.6 },
	Hair = { part = "Head", distance = 3.2 },
	Hat = { part = "Head", distance = 3.6 },
	Face = { part = "Head", distance = 3.0 },
	Top = { part = "UpperTorso", distance = 5 },
	Vest = { part = "UpperTorso", distance = 5 },
	Back = { part = "UpperTorso", distance = 5.5, back = true },
	Gloves = { part = "RightHand", distance = 2.4 },
	Pants = { part = "LowerTorso", distance = 6 },
	Shoes = { part = "LeftFoot", distance = 3 },
}

local function cleanCopy(character: Model): Model?
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	if not copy then
		return nil
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Tool") or item:IsA("Sound") then
			item:Destroy()
		elseif item:IsA("Motor6D") then
			item.Transform = CFrame.identity
		elseif item:IsA("BasePart") then
			item.LocalTransparencyModifier = 0
		end
	end
	return copy
end

local function refreshTilePreviews()
	previewsToken += 1
	local mine = previewsToken
	task.delay(0.3, function()
		if mine ~= previewsToken then
			return
		end
		local character = player.Character
		local template = character and cleanCopy(character)
		if not template then
			return
		end
		template:PivotTo(CFrame.new())
		for _, tilePreview in tilePreviews do
			if tilePreview.section ~= currentSection then
				continue
			end
			tilePreview.viewport:ClearAllChildren()
			local copy = template:Clone()
			local look = table.clone(outfit)
			look[tilePreview.slot.id] = { tilePreview.style, outfit[tilePreview.slot.id][2] }
			OutfitBuilder.dress(copy, look)
			for _, part in copy:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored = true
				end
			end
			local tileWorld = Instance.new("WorldModel")
			copy.Parent = tileWorld
			tileWorld.Parent = tilePreview.viewport
			local focus = FOCUS[tilePreview.slot.id] or FOCUS.Build
			local target = copy:FindFirstChild(focus.part) :: BasePart?
			local at = if target then target.Position else Vector3.new(0, 2, 0)
			local camera = Instance.new("Camera")
			camera.FieldOfView = 30
			local side = if focus.back then 1 else -1
			camera.CFrame = CFrame.lookAt(
				at + Vector3.new(focus.distance * 0.3, focus.distance * 0.15, side * focus.distance),
				at
			)
			camera.Parent = tilePreview.viewport
			tilePreview.viewport.CurrentCamera = camera
		end
		template:Destroy()
	end)
end
refreshTilesLater = refreshTilePreviews

local sectionPages: { [string]: ScrollingFrame } = {}
local sectionButtons: { [string]: TextButton } = {}
local equippedGrid: Frame

local function kills(): number
	return (player:GetAttribute("ZombieKills") :: number?) or 0
end

local function lockIcon(parent: Instance)
	Theme.label("LOCKED", 9, {
		Name = "Lock",
		Position = UDim2.fromOffset(4, 3),
		FontFace = Theme.Fonts.Bold,
		TextColor3 = Colors.Text,
		TextStrokeTransparency = 0.3,
		Parent = parent,
	})
end

local function tile(parent: Instance, order: number, size: Vector2, color: Color3, text: string?): TextButton
	local button = Instance.new("TextButton")
	button.Text = ""
	button.AutoButtonColor = false
	button.LayoutOrder = order
	button.Size = UDim2.fromOffset(size.X, size.Y)
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	Theme.stroke(button, Colors.Stroke, 1)
	button.Parent = parent
	if text then
		Theme.label(text, 11, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -4),
			Size = UDim2.new(1, -6, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = button,
		})
	end
	return button
end

local function grid(parent: Instance, order: number, cell: Vector2): Frame
	local holder = frame({
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = parent,
	})
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	layout.CellPadding = UDim2.fromOffset(4, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder
	return holder
end

local function highlight(button: TextButton, on: boolean)
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if on then Color3.new(1, 1, 1) else Colors.Stroke
		stroke.Thickness = if on then 2 else 1
	end
end

-- one slot: title, style tiles, colour squares
local function buildSlot(slot: Clothing.Slot, order: number, parent: Instance)
	Theme.label(slot.label, 15, {
		LayoutOrder = order * 10,
		FontFace = Theme.Fonts.Bold,
		Parent = parent,
	})
	local styleTiles: { TextButton } = {}
	if #slot.styles > 1 then
		local styles = grid(parent, order * 10 + 1, Vector2.new(104, 72))
		for index, name in slot.styles do
			local button = tile(styles, index, Vector2.new(104, 72), Colors.PanelLight, name)
			local picture = Instance.new("ViewportFrame")
			picture.Name = "Picture"
			picture.BackgroundTransparency = 1
			picture.Size = UDim2.new(1, 0, 1, -14)
			picture.Ambient = Color3.fromRGB(170, 170, 170)
			picture.LightDirection = Vector3.new(-0.5, -1, -1)
			picture.ZIndex = 0
			picture.Parent = button
			table.insert(
				tilePreviews,
				{ slot = slot, style = index, viewport = picture, section = slot.section }
			)
			if (slot.lockedStyles and slot.lockedStyles[name]) or Clothing.ArmourStyles[name] then
				lockIcon(button)
			end
			button.Activated:Connect(function()
				if Clothing.ArmourStyles[name] then
					Toast.show(Clothing.ArmourText)
					return
				end
				local need = slot.lockedStyles and slot.lockedStyles[name] or 0
				if kills() < need then
					Toast.show(
						string.format("Kill %d zombies to unlock %s (%d/%d)", need, name, kills(), need)
					)
					return
				end
				outfit[slot.id][1] = index
				refreshAll()
				send()
			end)
			styleTiles[index] = button
		end
	end
	local big = slot.id == "Skin"
	local cell = if big then Vector2.new(70, 70) else Vector2.new(36, 36)
	local colorTiles: { TextButton } = {}
	if #slot.colors > 1 then
		local colors = grid(parent, order * 10 + 2, cell)
		for index, color in slot.colors do
			local button = tile(colors, index, cell, color)
			if slot.lockedColors and slot.lockedColors[index] then
				lockIcon(button)
			end
			button.Activated:Connect(function()
				local need = slot.lockedColors and slot.lockedColors[index] or 0
				if kills() < need then
					Toast.show(
						string.format("Kill %d zombies to unlock this colour (%d/%d)", need, kills(), need)
					)
					return
				end
				outfit[slot.id][2] = index
				refreshAll()
				send()
			end)
			colorTiles[index] = button
		end
	end
	table.insert(refreshers, function()
		local entry = outfit[slot.id]
		local have = kills()
		for index, button in styleTiles do
			highlight(button, index == entry[1])
			local lock = button:FindFirstChild("Lock") :: TextLabel?
			if lock then
				local name = slot.styles[index]
				local need = slot.lockedStyles and slot.lockedStyles[name] or 0
				if Clothing.ArmourStyles[name] then
					lock.Text = "ARMOUR"
					lock.Visible = true
				else
					lock.Text = string.format("LOCKED %d/%d", math.min(have, need), need)
					lock.Visible = have < need
				end
			end
			-- the chosen colour tints the style tiles, so you see it before you pick
			button.BackgroundColor3 = if slot.id == "Skin" or slot.id == "Build"
				then Colors.PanelLight
				else Colors.PanelLight:Lerp(slot.colors[entry[2]], 0.55)
		end
		for index, button in colorTiles do
			highlight(button, index == entry[2])
			local lock = button:FindFirstChild("Lock") :: TextLabel?
			if lock then
				local need = slot.lockedColors and slot.lockedColors[index] or 0
				lock.Text = string.format("%d/%d", math.min(have, need), need)
				lock.Visible = have < need
			end
		end
	end)
end

local function showSection(name: string)
	currentSection = name
	refreshTilePreviews()
	for section, page in sectionPages do
		page.Visible = section == name
		Theme.setSelected(sectionButtons[section], section == name)
	end
end

local function refreshEquipped()
	for _, child in equippedGrid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local order = 0
	for _, slot in Clothing.Slots do
		local entry = outfit[slot.id]
		local style = slot.styles[entry[1]]
		if style ~= "None" and slot.id ~= "Build" and slot.id ~= "Skin" then
			order += 1
			local chip = tile(
				equippedGrid,
				order,
				Vector2.new(96, 64),
				slot.colors[entry[2]]:Lerp(Colors.Panel, 0.35),
				style
			)
			chip.Active = false
		end
	end
end

function ClothingController.init()
	local page = frame({ Name = "ClothesPage" })
	local panel = frame({ Size = UDim2.fromScale(1, 1), Parent = page })

	-- left: the tiles of one category
	local left =
		Theme.panel({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0, 500, 1, 0), Parent = panel })
	for index, section in Clothing.Sections do
		local list = Instance.new("ScrollingFrame")
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.Position = UDim2.fromOffset(14, 12)
		list.Size = UDim2.new(1, -20, 1, -24)
		list.AutomaticCanvasSize = Enum.AutomaticSize.Y
		list.CanvasSize = UDim2.new()
		list.ScrollBarThickness = 4
		list.Visible = index == 1
		list.Parent = left
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 8)
		layout.Parent = list
		sectionPages[section] = list
	end
	for index, slot in Clothing.Slots do
		buildSlot(slot, index, sectionPages[slot.section] or sectionPages.Head)
	end

	-- the category column
	local column =
		frame({ Position = UDim2.fromOffset(522, 0), Size = UDim2.new(0, 110, 1, 0), Parent = panel })
	local columnLayout = Instance.new("UIListLayout")
	columnLayout.SortOrder = Enum.SortOrder.LayoutOrder
	columnLayout.Padding = UDim.new(0, 12)
	columnLayout.Parent = column
	for index, section in Clothing.Sections do
		local button = Theme.button(string.upper(section), false, {
			LayoutOrder = index,
			Size = UDim2.fromOffset(110, 110),
			Parent = column,
		})
		button.TextSize = 16
		button.Activated:Connect(function()
			showSection(section)
		end)
		sectionButtons[section] = button
	end
	showSection(Clothing.Sections[1])

	-- right: Equipped Items
	local right = frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 60),
		Size = UDim2.fromOffset(310, 400),
		Parent = panel,
	})
	Theme.label("Equipped Items", 15, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		FontFace = Theme.Fonts.Bold,
		Parent = right,
	})
	equippedGrid =
		frame({ Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 1, -30), Parent = right })
	local equippedLayout = Instance.new("UIGridLayout")
	equippedLayout.CellSize = UDim2.fromOffset(96, 64)
	equippedLayout.CellPadding = UDim2.fromOffset(4, 4)
	equippedLayout.SortOrder = Enum.SortOrder.LayoutOrder
	equippedLayout.Parent = equippedGrid
	table.insert(refreshers, refreshEquipped)
	refreshAll()
	player:GetAttributeChangedSignal("ZombieKills"):Connect(refreshAll)

	-- live 3D preview in the middle
	viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Position = UDim2.fromOffset(644, 0)
	viewport.Size = UDim2.new(1, -644 - 330, 1, 0)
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
			refreshTilePreviews()
		end
	end)

	InventoryController.addPage("Character", page)

	Remotes.event("MenuSync").OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "Clothing" then
			outfit = Clothing.clean(data)
			refreshAll()
		end
	end)
end

return ClothingController
