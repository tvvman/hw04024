--[[
	InventoryController  (docs/STYLE-GUIDE.md section 8: Inventory screen, TAB)
	Full-screen overlay, world dimmed and blurred behind it. Three columns:
	  Vicinity   the crate / locker / body you're searching + "Ground" (items lying near you)
	  Equipment  character preview, 2 big gun slots (hotbar 1-2) + hotbar 3-7, Helmet / Vest / Backpack, Hands
	  Inventory  Direct Storage (used / capacity) + your backpack as its own section; Hands = held item

	Mouse:   drag a tile onto a column / hotbar slot to move it, drag it outside the panels to drop it
	         on the ground, click = quick move (take / put / to hotbar), right-click = menu (Use, Drop)
	Gamepad: move between tiles with the stick / D-pad, A = quick move, Y = menu, Back = close

	Nothing here changes your items directly: every action is a request to the server
	(InventoryAction), which checks it and sends back the new state (InventorySync).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Attachments = require(Shared.Config.Attachments)
local Items = require(Shared.Config.Items)
local Weapons = require(Shared.Config.Weapons)
local Remotes = require(Shared.Net.Remotes)
local ItemIcon = require(script.Parent.Parent.UI.ItemIcon)
local Theme = require(script.Parent.Parent.UI.Theme)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local actionRemote = Remotes.event("InventoryAction")

local CELL = 56 -- pixels per inventory cell
local DRAG_THRESHOLD = 6

type Location = "Pockets" | "Hotbar" | "Looting" | "Ground" | "Worn"
type Pressed = { item: any, location: Location, slot: number?, start: Vector2, tile: GuiObject }

local InventoryController = {}

local snapshot: any = nil
local isOpen = false

local gui: ScreenGui
local blur: BlurEffect
local lootPanel: Frame
local pocketsPanel: Frame
local equipmentPanel: Frame
local lootTitle: TextLabel
local lootFlow: Frame
local groundTitle: TextLabel
local groundFlow: Frame
local lootEmpty: TextLabel
local pocketsTitle: TextLabel
local bagTitle: TextLabel
local bagFlow: Frame
local handsLabel: TextLabel
local gearSlots: { [string]: Frame } = {}
local handsBox: Frame
local pocketsFlow: Frame
local hotbarSlots: { Frame } = {}
local viewport: ViewportFrame
local tooltip: Frame
local menu: Frame
local ghost: TextLabel

local pressed: Pressed? = nil
local dragging = false
local pages: { [string]: GuiObject } = {}
local tabButtons: { [string]: { button: TextButton, underline: Frame } } = {}
local tabActions: { [string]: () -> () } = {}
local currentPage = "Inventory"
local helpLine: TextLabel

---------------------------------------------------------------------------------------------------
-- small builders
---------------------------------------------------------------------------------------------------

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function list(
	parent: Instance,
	direction: Enum.FillDirection,
	padding: number,
	wraps: boolean?
): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.Padding = UDim.new(0, padding)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Wraps = wraps == true
	layout.Parent = parent
	return layout
end

local function columnPanel(title: string, xScale: number): (Frame, Frame)
	local panel = Theme.panel({
		Name = title,
		Position = UDim2.fromScale(xScale, 0),
		Size = UDim2.fromScale(0.32, 1),
		BackgroundTransparency = 0.2,
	})
	panel.Parent = gui:FindFirstChild("Body")
	Theme.label(title, 13, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = panel,
	})
	frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 30),
		Size = UDim2.new(0.6, 0, 0, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Accent,
		Parent = panel,
	})
	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Position = UDim2.fromOffset(10, 40)
	content.Size = UDim2.new(1, -20, 1, -50)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 3
	content.ScrollBarImageColor3 = Colors.Stroke
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.CanvasSize = UDim2.new()
	content.Parent = panel
	list(content, Enum.FillDirection.Vertical, 6)
	return panel, content :: any
end

local function sectionTitle(parent: Instance, order: number): TextLabel
	return Theme.label("", 12, {
		LayoutOrder = order,
		TextColor3 = Colors.TextDim,
		FontFace = Theme.Fonts.Regular,
		Parent = parent,
	})
end

local function flow(parent: Instance, order: number): Frame
	local f = frame({
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = parent,
	})
	list(f, Enum.FillDirection.Horizontal, 0, true)
	return f
end

-- empty grid cells after the items, so storage reads as a grid with free space (like the reference)
local function emptyCells(parent: Instance, count: number, firstOrder: number)
	for index = 1, math.max(0, count) do
		local cell = frame({
			Name = "Empty",
			LayoutOrder = firstOrder + index,
			Size = UDim2.fromOffset(CELL, CELL),
			BackgroundTransparency = 0.55,
			BackgroundColor3 = Color3.fromRGB(16, 17, 19),
			Parent = parent,
		})
		Theme.stroke(cell, Colors.Stroke, 1)
	end
end

local function mousePosition(): Vector2
	return UserInputService:GetMouseLocation()
end

local function inside(object: GuiObject, point: Vector2): boolean
	local position, size = object.AbsolutePosition, object.AbsoluteSize
	return point.X >= position.X
		and point.X <= position.X + size.X
		and point.Y >= position.Y
		and point.Y <= position.Y + size.Y
end

local function send(action: string, uid: string?, target: string?, slot: number?)
	actionRemote:FireServer(action, uid, target, slot)
end

---------------------------------------------------------------------------------------------------
-- tooltip + menu
---------------------------------------------------------------------------------------------------

local function itemTitle(item: any): string
	local def = Items.get(item.id)
	return if def then def.name else item.id
end

local function showTooltip(item: any)
	local def = Items.get(item.id)
	if not def then
		return
	end
	local lines = tooltip:FindFirstChild("Lines") :: Frame
	for _, child in lines:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local order = 0
	local function line(text: string, size: number, color: Color3, font: Font?)
		order += 1
		Theme.label(text, size, {
			LayoutOrder = order,
			TextColor3 = color,
			FontFace = font or Theme.Fonts.Regular,
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.fromOffset(220, 0),
			Parent = lines,
		})
	end

	line(
		def.name .. (if item.count > 1 then string.format("  x%d", item.count) else ""),
		14,
		Colors.Text,
		Theme.Fonts.Medium
	)
	line(
		def.category .. "  ·  " .. def.size .. (if def.size == 1 then " slot" else " slots"),
		11,
		Colors.TextDim
	)
	if item.condition then
		line(item.condition, 12, Theme.ConditionColors[item.condition] or Colors.Text, Theme.Fonts.Medium)
	end
	local weapon = def.weaponId and Weapons.get(def.weaponId)
	if weapon then
		line(
			string.format(
				"Damage %s  ·  %d rpm  ·  %s",
				if weapon.pellets > 1
					then weapon.damage .. " x" .. weapon.pellets
					else tostring(weapon.damage),
				weapon.fireRate,
				if weapon.fireMode == "Auto" then "Full-Auto" else "Semi-Auto"
			),
			12,
			Colors.Text
		)
		line(
			string.format(
				"Magazine %d / %d  ·  %s",
				item.mag or 0,
				weapon.magSize,
				Weapons.ammoName(weapon.ammoType)
			),
			12,
			Colors.Text
		)
	end
	if def.heal then
		line(string.format("Heals %d", def.heal), 12, Colors.Text)
	end
	if def.fuelCapacity then
		line(string.format("Fuel %d / %d L", item.fuel or 0, def.fuelCapacity), 12, Colors.Text)
	end
	line(def.description, 12, Colors.TextDim)
	tooltip.Visible = true
end

local function hideTooltip()
	tooltip.Visible = false
end

local function closeMenu()
	menu.Visible = false
	for _, child in menu:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
end

local function openMenu(item: any, location: Location, at: Vector2)
	closeMenu()
	hideTooltip()
	local def = Items.get(item.id)
	local own = location == "Pockets" or location == "Hotbar"
	local options: { { text: string, run: () -> () } } = {}
	if location == "Worn" then
		table.insert(options, {
			text = "Take off",
			run = function()
				send("TakeOff", item.uid)
			end,
		})
	end
	if own and def and def.category == "Repair" then
		table.insert(options, {
			text = if def.repairs == "Weapon" then "Repair worst gun" else "Repair worn armour",
			run = function()
				send("Use", item.uid)
			end,
		})
	end
	if own and def and def.wearSlot then
		table.insert(options, {
			text = "Wear",
			run = function()
				send("Use", item.uid)
			end,
		})
	end
	if own and def and def.category == "Fuel" then
		table.insert(options, {
			text = "Refuel nearby vehicle",
			run = function()
				send("Use", item.uid)
			end,
		})
	end
	if own and def and def.category == "Food" then
		table.insert(options, {
			text = if (def.thirst or 0) > (def.hunger or 0) then "Drink" else "Eat",
			run = function()
				send("Use", item.uid)
			end,
		})
	end
	if own and def and def.category == "Medical" then
		table.insert(options, {
			text = "Use",
			run = function()
				send("Use", item.uid)
			end,
		})
	end
	-- attachments: put one on a gun you carry / take one off
	if own and def and def.category == "Attachment" and def.attachmentId and snapshot then
		local carried = {}
		for _, other in snapshot.pockets.items do
			table.insert(carried, other)
		end
		for slotIndex = 1, 7 do
			local other = snapshot.hotbar[slotIndex]
			if other then
				table.insert(carried, other)
			end
		end
		for _, weapon in carried do
			local weaponDef = Items.get(weapon.id)
			if
				weaponDef
				and weaponDef.weaponId
				and Attachments.fits(def.attachmentId, weaponDef.weaponId)
			then
				table.insert(options, {
					text = "Attach to " .. weaponDef.name,
					run = function()
						send("Attach", item.uid, weapon.uid)
					end,
				})
			end
		end
	end
	if own and def and def.category == "Weapon" and item.attachments then
		for slotName, attachmentId in item.attachments do
			local attDef = Attachments.get(attachmentId)
			table.insert(options, {
				text = "Remove " .. (if attDef then attDef.name else attachmentId),
				run = function()
					send("Detach", item.uid, slotName)
				end,
			})
		end
	end
	local moveText = if location == "Looting" or location == "Ground"
		then "Take"
		elseif location == "Hotbar" then "Move to storage"
		elseif snapshot and snapshot.looting then "Put in " .. snapshot.looting.name
		else "Move to hotbar"
	if location ~= "Worn" then
		table.insert(options, {
			text = moveText,
			run = function()
				send("QuickMove", item.uid)
			end,
		})
	end
	if own then
		table.insert(options, {
			text = "Drop",
			run = function()
				send("Drop", item.uid)
			end,
		})
	end

	for index, option in options do
		local button = Theme.button(option.text, false, {
			LayoutOrder = index,
			Size = UDim2.fromOffset(170, 28),
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 10)
		padding.Parent = button
		button.Activated:Connect(function()
			closeMenu()
			option.run()
		end)
		button.Parent = menu
	end
	menu.Position = UDim2.fromOffset(at.X + 4, at.Y + 4)
	menu.Visible = true
	if GuiService.SelectedObject then
		GuiService.SelectedObject = menu:FindFirstChildWhichIsA("GuiButton")
	end
end

---------------------------------------------------------------------------------------------------
-- tiles
---------------------------------------------------------------------------------------------------

local TILE_COLORS = {
	Weapon = Color3.fromRGB(34, 35, 37),
	Ammo = Color3.fromRGB(58, 52, 38),
	Throwable = Color3.fromRGB(34, 44, 38),
	Medical = Color3.fromRGB(92, 26, 26), -- medical items have a red background (style guide)
	Fuel = Color3.fromRGB(64, 30, 26),
	Armour = Color3.fromRGB(44, 48, 40),
	Repair = Color3.fromRGB(48, 44, 36),
	Food = Color3.fromRGB(48, 44, 30),
	Backpack = Color3.fromRGB(40, 44, 34),
}

local function makeTile(item: any, location: Location, slot: number?, fill: boolean?): Frame
	local def = Items.get(item.id)
	local shape = if fill then Vector2.new(1, 1) else Items.tileShape(def and def.size or 1)
	local holder = frame({
		Name = item.uid,
		Size = if fill then UDim2.fromScale(1, 1) else UDim2.fromOffset(shape.X * CELL, shape.Y * CELL),
	})

	local tile = Instance.new("TextButton")
	tile.Name = "Tile"
	tile.AutoButtonColor = false
	tile.Text = ""
	tile.Position = UDim2.fromOffset(2, 2)
	tile.Size = UDim2.new(1, -4, 1, -4)
	tile.BackgroundColor3 = TILE_COLORS[def and def.category or "Weapon"] or TILE_COLORS.Weapon
	tile.BorderSizePixel = 0
	tile.Selectable = true
	tile.Parent = holder
	local stroke = Theme.stroke(tile)

	if def and def.icon ~= "" then
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = def.icon
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Size = UDim2.new(1, -8, 1, -14)
		icon.Position = UDim2.fromOffset(4, 4)
		icon.Parent = tile
	elseif ItemIcon.attach(tile, item.id) then
		-- 3D picture + the name small in the corner
		Theme.label(itemTitle(item), 9, {
			Position = UDim2.fromOffset(4, 2),
			Size = UDim2.new(1, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			TextColor3 = Colors.TextDim,
			TextStrokeTransparency = 0.6,
			FontFace = Theme.Fonts.Regular,
			ZIndex = 2,
			Parent = tile,
		})
	else
		Theme.label(itemTitle(item), 10, {
			Position = UDim2.fromOffset(4, 3),
			Size = UDim2.new(1, -8, 1, -16),
			AutomaticSize = Enum.AutomaticSize.None,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			FontFace = Theme.Fonts.Regular,
			Parent = tile,
		})
	end
	if def and def.fuelCapacity then
		Theme.label(string.format("%d%%", math.floor((item.fuel or 0) / def.fuelCapacity * 100)), 10, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -4, 1, -3),
			TextColor3 = Colors.TextDim,
			Parent = tile,
		})
	end
	if item.count > 1 then
		Theme.label("x" .. item.count, 10, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -4, 1, -3),
			TextColor3 = Colors.TextDim,
			Parent = tile,
		})
	end
	if item.condition then
		frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundTransparency = 0,
			BackgroundColor3 = Theme.ConditionColors[item.condition] or Colors.Text,
			Parent = tile,
		})
	end

	tile.MouseEnter:Connect(function()
		stroke.Color = Colors.StrokeLight
		if not dragging then
			showTooltip(item)
		end
	end)
	tile.MouseLeave:Connect(function()
		stroke.Color = Colors.Stroke
		hideTooltip()
	end)
	tile.SelectionGained:Connect(function()
		showTooltip(item)
	end)
	tile.SelectionLost:Connect(hideTooltip)

	tile.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			closeMenu()
			pressed = { item = item, location = location, slot = slot, start = mousePosition(), tile = tile }
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			openMenu(item, location, mousePosition())
		end
	end)
	-- gamepad A: quick move
	tile.Activated:Connect(function(input)
		if input and input.UserInputType.Name:find("Gamepad") then
			send(if location == "Worn" then "TakeOff" else "QuickMove", item.uid)
		end
	end)
	tile:SetAttribute("Location", location)
	return holder
end

---------------------------------------------------------------------------------------------------
-- render
---------------------------------------------------------------------------------------------------

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function render()
	if not (isOpen and snapshot) then
		return
	end
	local selectedName = GuiService.SelectedObject
		and GuiService.SelectedObject.Parent
		and GuiService.SelectedObject.Parent.Name

	-- Inventory column
	-- Direct Storage first; with a backpack the overflow is shown as the bag's own section
	clear(pocketsFlow)
	clear(bagFlow)
	local pockets = snapshot.pockets
	local base = pockets.base or pockets.capacity
	local hasBag = pockets.bag ~= nil and pockets.capacity > base
	pocketsTitle.Text = string.format("Direct Storage (%d/%d)", math.min(pockets.used, base), base)
	bagTitle.Visible = hasBag
	bagFlow.Visible = hasBag
	if hasBag then
		bagTitle.Text = string.format(
			"%s (%d/%d)",
			pockets.bag,
			math.max(0, pockets.used - base),
			pockets.capacity - base
		)
	end
	local filled = 0
	for index, item in pockets.items do
		local tile = makeTile(item, "Pockets")
		tile.LayoutOrder = index
		local def = Items.get(item.id)
		filled += def and def.size or 1
		tile.Parent = if hasBag and filled > base then bagFlow else pocketsFlow
	end
	emptyCells(pocketsFlow, base - math.min(pockets.used, base), 10000)
	if hasBag then
		emptyCells(bagFlow, (pockets.capacity - base) - math.max(0, pockets.used - base), 10000)
	end

	-- Helmet / Vest / Backpack slots: what you wear
	for _, box in gearSlots do
		clear(box:FindFirstChild("Item") :: Frame)
	end
	for _, item in snapshot.worn or {} do
		local def = Items.get(item.id)
		local box = def and def.wearSlot and gearSlots[def.wearSlot]
		if box then
			makeTile(item, "Worn", nil, true).Parent = box:FindFirstChild("Item")
		end
	end

	-- Hands: the item you're holding right now
	clear(handsBox:FindFirstChild("Item") :: Frame)
	local held = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local heldUid = held and held:GetAttribute("ItemUid")
	handsLabel.Text = if held then "" else "Empty"
	for _, item in snapshot.hotbar do
		if item and item.uid == heldUid then
			makeTile(item, "Hotbar", nil, true).Parent = handsBox:FindFirstChild("Item")
		end
	end

	-- Looting column
	clear(lootFlow)
	clear(groundFlow)
	local looting = snapshot.looting
	lootTitle.Visible = looting ~= nil
	lootFlow.Visible = looting ~= nil
	lootEmpty.Visible = looting == nil
	if looting then
		lootTitle.Text = if looting.isBody
			then looting.name
			else string.format("%s (%d/%d)", looting.name, looting.used, looting.capacity)
		for index, item in looting.items do
			local tile = makeTile(item, "Looting")
			tile.LayoutOrder = index
			tile.Parent = lootFlow
		end
	end
	groundTitle.Text = string.format("Ground (%d)", #snapshot.ground)
	local groundCells = 0
	for index, item in snapshot.ground do
		local tile = makeTile(item, "Ground")
		tile.LayoutOrder = index
		tile.Parent = groundFlow
		local def = Items.get(item.id)
		groundCells += def and def.size or 1
	end
	emptyCells(groundFlow, 8 - groundCells, 10000)

	-- Hotbar slots
	for slot, slotFrame in hotbarSlots do
		clear(slotFrame:FindFirstChild("Item") :: Frame)
		local item = snapshot.hotbar[slot]
		if item then
			makeTile(item, "Hotbar", slot, true).Parent = slotFrame:FindFirstChild("Item")
		end
	end

	-- keep the gamepad selection on the same item if it still exists
	if selectedName and GuiService.SelectedObject == nil then
		local again = gui:FindFirstChild(selectedName, true)
		if again and again:FindFirstChild("Tile") then
			GuiService.SelectedObject = again:FindFirstChild("Tile") :: GuiObject
		end
	end
end

local function refreshPreview()
	for _, child in viewport:GetChildren() do
		if not child:IsA("Camera") then
			child:Destroy()
		end
	end
	local character = player.Character
	if not character then
		return
	end
	local wasArchivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = wasArchivable
	if not copy then
		return
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Tool") or item:IsA("Sound") then
			item:Destroy()
		elseif item:IsA("Motor6D") then
			item.Transform = CFrame.identity -- standing straight, not frozen mid-animation
		elseif item:IsA("BasePart") then
			item.LocalTransparencyModifier = 0 -- first person hides your own body; show it here
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	-- facing the camera, turned a little so it doesn't look flat
	copy:PivotTo(CFrame.new(0, 3, 0) * CFrame.Angles(0, math.rad(-18), 0))
	copy.Parent = world
	local camera = viewport:FindFirstChildOfClass("Camera") or Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 4.4, -14), Vector3.new(0, 3, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

---------------------------------------------------------------------------------------------------
-- open / close / drag
---------------------------------------------------------------------------------------------------

local function setOpen(open: boolean, tellServer: boolean)
	if open == isOpen then
		return
	end
	isOpen = open
	gui.Enabled = open
	blur.Size = if open then 14 else 0
	CameraController.setUiOpen(open)
	closeMenu()
	hideTooltip()
	if open then
		refreshPreview()
		render()
		if tellServer then
			send("Refresh")
		end
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = pocketsFlow:FindFirstChild("Tile", true) :: GuiObject?
		end
	else
		GuiService.SelectedObject = nil
		if tellServer then
			send("Close")
		end
	end
end

function InventoryController.toggle()
	setOpen(not isOpen, true)
end

function InventoryController.close()
	if isOpen then
		setOpen(false, true)
	end
end

function InventoryController.isOpen(): boolean
	return isOpen
end

-- The page a tab shows (the main menu borrows Faction / Settings from here).
function InventoryController.getPage(name: string): GuiObject?
	return pages[name]
end

-- A tab that does something instead of showing a page (e.g. "Main Menu").
function InventoryController.setTabAction(name: string, action: () -> ())
	tabActions[name] = action
	local tab = tabButtons[name]
	if tab then
		tab.button.TextColor3 = Colors.TextDim
	end
end

-- Other screens (Faction...) add their page here: a Frame placed like the inventory columns.
function InventoryController.addPage(name: string, page: GuiObject)
	page.Visible = false
	page.Position = UDim2.fromOffset(40, 62)
	page.Size = UDim2.new(1, -80, 1, -104)
	page.Parent = gui
	pages[name] = page
end

function InventoryController.showPage(name: string)
	if not pages[name] then
		return -- tab not built yet (Settings, Friends... come later)
	end
	currentPage = name
	for pageName, page in pages do
		page.Visible = pageName == name
	end
	for tabName, tab in tabButtons do
		local active = tabName == name
		tab.underline.Visible = active
		tab.button.TextColor3 = if active
			then Colors.Text
			elseif pages[tabName] or tabActions[tabName] then Colors.TextDim
			else Colors.Stroke
		tab.button.FontFace = if active then Theme.Fonts.Medium else Theme.Fonts.Regular
	end
	helpLine.Visible = name == "Inventory"
	closeMenu()
	hideTooltip()
end

function InventoryController.openPage(name: string)
	setOpen(true, true)
	InventoryController.showPage(name)
end

function InventoryController.getScreen(): ScreenGui
	return gui
end

function InventoryController.currentPage(): string
	return currentPage
end

local function finishDrag(at: Vector2)
	local info = pressed
	pressed = nil
	ghost.Visible = false
	local wasDragging = dragging
	dragging = false
	if not info then
		return
	end
	if not wasDragging then
		send(if info.location == "Worn" then "TakeOff" else "QuickMove", info.item.uid) -- a simple click
		return
	end

	for slot, slotFrame in hotbarSlots do
		if inside(slotFrame, at) then
			send("Move", info.item.uid, "Hotbar", slot)
			return
		end
	end
	for _, box in gearSlots do
		if inside(box, at) then
			send("Use", info.item.uid) -- wear it (the server checks it fits that slot)
			return
		end
	end
	if inside(pocketsPanel, at) then
		if info.location ~= "Pockets" then
			send("Move", info.item.uid, "Pockets")
		end
	elseif inside(lootPanel, at) then
		if info.location == "Pockets" or info.location == "Hotbar" then
			send("Move", info.item.uid, "Looting")
		end
	elseif not inside(equipmentPanel, at) then
		-- dropped outside every panel -> on the ground
		if info.location == "Pockets" or info.location == "Hotbar" then
			send("Drop", info.item.uid)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- build
---------------------------------------------------------------------------------------------------

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Inventory"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	blur = Instance.new("BlurEffect")
	blur.Name = "InventoryBlur"
	blur.Size = 0
	blur.Parent = Lighting

	frame({
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.45,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Parent = gui,
	})

	-- top tab bar
	local tabs = frame({
		Name = "Tabs",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(760, 34),
		Parent = gui,
	})
	local tabLayout = list(tabs, Enum.FillDirection.Horizontal, 34)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	for index, name in
		{
			"Inventory",
			"Gunsmith",
			"Character",
			"Faction",
			"Settings",
			"Friends",
			"Report Player",
			"Main Menu",
		}
	do
		local button = Instance.new("TextButton")
		button.Name = name
		button.LayoutOrder = index
		button.AutoButtonColor = false
		button.BackgroundTransparency = 1
		button.AutomaticSize = Enum.AutomaticSize.XY
		button.Size = UDim2.new()
		button.Text = string.upper(name)
		button.TextSize = 13
		button.FontFace = Theme.Fonts.Regular
		button.TextColor3 = Colors.TextDim
		button.Parent = tabs
		local underline = frame({
			Name = "Underline",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 6),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundTransparency = 0,
			BackgroundColor3 = Colors.AccentBright,
			Visible = false,
			Parent = button,
		})
		tabButtons[name] = { button = button, underline = underline }
		button.Activated:Connect(function()
			local action = tabActions[name]
			if action then
				action()
			else
				InventoryController.showPage(name)
			end
		end)
	end

	pages.Inventory = frame({
		Name = "Body",
		Position = UDim2.fromOffset(40, 62),
		Size = UDim2.new(1, -80, 1, -104),
		Parent = gui,
	})

	-- Looting
	local lootContent
	lootPanel, lootContent = columnPanel("Vicinity", 0)
	lootTitle = sectionTitle(lootContent, 1)
	lootFlow = flow(lootContent, 2)
	lootEmpty = Theme.label("Nothing open. Search a crate, locker or body with [E].", 12, {
		LayoutOrder = 3,
		TextColor3 = Colors.TextDim,
		FontFace = Theme.Fonts.Regular,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromScale(1, 0),
		Parent = lootContent,
	})
	groundTitle = sectionTitle(lootContent, 4)
	groundFlow = flow(lootContent, 5)

	-- Equipment
	local equipContent
	equipmentPanel, equipContent = columnPanel("Equipment", 0.34)
	viewport = Instance.new("ViewportFrame")
	viewport.LayoutOrder = 1
	viewport.Size = UDim2.new(1, 0, 0, 250)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(150, 150, 150)
	viewport.LightColor = Color3.fromRGB(230, 230, 225)
	viewport.Parent = equipContent
	-- like the owner's reference: two big gun slots (hotbar 1 + 2), the other hotbar slots small,
	-- then Helmet / Vest / Backpack, then what's in your Hands
	local function slotBox(parent: Instance, order: number, size: UDim2, number: string?): Frame
		local box = Theme.panel({ LayoutOrder = order, Size = size, BackgroundTransparency = 0.5 })
		box.Parent = parent
		if number then
			local tag = Theme.label(number, 10, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -4, 0, 3),
				TextColor3 = Colors.Text,
				ZIndex = 3,
				Parent = box,
			})
			Theme.stroke(tag, Colors.Stroke, 1)
		end
		frame({ Name = "Item", Size = UDim2.fromScale(1, 1), Parent = box })
		return box
	end
	local bigRow = frame({ LayoutOrder = 2, Size = UDim2.new(1, 0, 0, CELL + 30), Parent = equipContent })
	list(bigRow, Enum.FillDirection.Horizontal, 6).HorizontalAlignment = Enum.HorizontalAlignment.Center
	for slot = 1, 2 do
		hotbarSlots[slot] = slotBox(bigRow, slot, UDim2.new(0.5, -4, 1, 0), tostring(slot))
	end
	local smallRow = frame({ LayoutOrder = 3, Size = UDim2.new(1, 0, 0, CELL), Parent = equipContent })
	list(smallRow, Enum.FillDirection.Horizontal, 6).HorizontalAlignment = Enum.HorizontalAlignment.Center
	for slot = 3, 7 do
		hotbarSlots[slot] = slotBox(smallRow, slot, UDim2.fromOffset(CELL, CELL), tostring(slot))
	end
	local gearRow = frame({ LayoutOrder = 4, Size = UDim2.new(1, 0, 0, CELL + 16), Parent = equipContent })
	list(gearRow, Enum.FillDirection.Horizontal, 6).HorizontalAlignment = Enum.HorizontalAlignment.Center
	for index, gear in { { "Hat", "Helmet" }, { "Eyes", "NVG" }, { "Vest", "Vest" }, { "Back", "Backpack" } } do
		local box = slotBox(gearRow, index, UDim2.fromOffset(CELL + 16, CELL + 16))
		Theme.label(gear[2], 9, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -3),
			TextColor3 = Colors.TextDim,
			Parent = box,
		})
		gearSlots[gear[1]] = box
	end
	sectionTitle(equipContent, 5).Text = "Hands"
	handsBox = slotBox(equipContent, 6, UDim2.new(1, 0, 0, CELL + 30))
	handsLabel = Theme.label("Empty", 12, {
		Position = UDim2.fromOffset(8, 6),
		TextColor3 = Colors.TextDim,
		Parent = handsBox,
	})

	-- Inventory
	local pocketsContent
	pocketsPanel, pocketsContent = columnPanel("Inventory", 0.68)
	pocketsTitle = sectionTitle(pocketsContent, 1)
	pocketsFlow = flow(pocketsContent, 2)
	bagTitle = sectionTitle(pocketsContent, 3)
	bagFlow = flow(pocketsContent, 4)

	-- help line under the columns
	helpLine = Theme.label(
		"Drag between columns  ·  click = quick move  ·  right-click = options  ·  drag outside to drop  ·  [TAB] close",
		11,
		{
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -12),
			TextColor3 = Colors.TextDim,
			FontFace = Theme.Fonts.Regular,
			Parent = gui,
		}
	)

	-- tooltip, context menu, drag ghost (drawn above everything)
	tooltip =
		Theme.panel({ Name = "Tooltip", AutomaticSize = Enum.AutomaticSize.XY, Visible = false, ZIndex = 20 })
	tooltip.Parent = gui
	local tooltipPadding = Instance.new("UIPadding")
	tooltipPadding.PaddingTop = UDim.new(0, 8)
	tooltipPadding.PaddingBottom = UDim.new(0, 8)
	tooltipPadding.PaddingLeft = UDim.new(0, 10)
	tooltipPadding.PaddingRight = UDim.new(0, 10)
	tooltipPadding.Parent = tooltip
	local lines =
		frame({ Name = "Lines", AutomaticSize = Enum.AutomaticSize.XY, ZIndex = 20, Parent = tooltip })
	list(lines, Enum.FillDirection.Vertical, 3)

	menu = Theme.panel({ Name = "Menu", AutomaticSize = Enum.AutomaticSize.XY, Visible = false, ZIndex = 30 })
	menu.Parent = gui
	list(menu, Enum.FillDirection.Vertical, 0)

	ghost = Theme.label("", 11, {
		Name = "Ghost",
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.None,
		Size = UDim2.fromOffset(CELL, CELL),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0.25,
		BackgroundColor3 = Colors.PanelLight,
		Visible = false,
		ZIndex = 40,
		Parent = gui,
	})
end

function InventoryController.init()
	build()
	InventoryController.showPage("Inventory")

	-- TAB opens the inventory, so the Roblox player list (also on TAB) is turned off
	task.spawn(function()
		for _ = 1, 10 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false) then
				break
			end
			task.wait(0.5)
		end
	end)

	ContextActionService:BindActionAtPriority("HC_Inventory", function(_, state)
		if state == Enum.UserInputState.Begin then
			InventoryController.toggle()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Tab, Enum.KeyCode.ButtonSelect)

	-- gamepad Y: options for the selected item
	ContextActionService:BindActionAtPriority("HC_InventoryMenu", function(_, state)
		if state ~= Enum.UserInputState.Begin or not isOpen then
			return Enum.ContextActionResult.Pass
		end
		local selected = GuiService.SelectedObject
		local holder = selected and selected.Parent
		if selected and holder and selected.Name == "Tile" then
			local location = selected:GetAttribute("Location")
			local found
			for _, group in
				{ snapshot.pockets.items, snapshot.ground, snapshot.looting and snapshot.looting.items or {} }
			do
				for _, item in group do
					if item.uid == holder.Name then
						found = item
					end
				end
			end
			for _, item in snapshot.hotbar do
				if item and item.uid == holder.Name then
					found = item
				end
			end
			if found then
				openMenu(found, location, selected.AbsolutePosition + selected.AbsoluteSize / 2)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonY)

	Remotes.event("InventorySync").OnClientEvent:Connect(function(newSnapshot, openScreen: boolean?)
		snapshot = newSnapshot
		if openScreen and not isOpen then
			setOpen(true, false)
		end
		render()
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement or not isOpen then
			return
		end
		local at = mousePosition()
		tooltip.Position = UDim2.fromOffset(at.X + 16, at.Y + 12)
		local info = pressed
		if info and not dragging and (at - info.start).Magnitude > DRAG_THRESHOLD then
			dragging = true
			hideTooltip()
			ghost.Text = itemTitle(info.item)
			ghost.Visible = true
		end
		if dragging then
			ghost.Position = UDim2.fromOffset(at.X, at.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and isOpen then
			finishDrag(mousePosition())
		end
	end)

	-- close when you respawn
	player.CharacterAdded:Connect(function()
		setOpen(false, false)
	end)
end

return InventoryController
