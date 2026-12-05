--[[
	Hotbar  (docs/STYLE-GUIDE.md section 7)
	Replaces Roblox's default backpack bar with 5 square slots at the bottom centre. The server decides
	which item sits in which slot (InventoryService, tool attribute "HotbarSlot"); drag items onto
	the slots in the inventory screen (TAB) to change them.
	Keys 1-5 take an item out / put it away; on gamepad L1 / R1 switch item.

	Equipping only moves a Tool you already own into your hands; the server still checks that any
	gun you shoot with is a real one it gave you. When the inventory system (#3) arrives it will
	fill these slots from the server inventory instead of the Roblox Backpack.
	(Radio and map slots from the style guide come with those features.)
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local Theme = require(script.Parent.Parent.UI.Theme)
local ItemIcon = require(script.Parent.Parent.UI.ItemIcon)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local Layout = Theme.Layout

local SLOT_COUNT = 7
local KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
}

type Slot = { frame: Frame, stroke: UIStroke, name: TextLabel, icon: ImageLabel, tool: Tool?, shown: string? }

local Hotbar = {}

local slots: { Slot } = {}
local connections: { RBXScriptConnection } = {}

local function equippedTool(): Tool?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Tool")
end

local function refresh()
	local current = equippedTool()
	for _, slot in slots do
		local tool = slot.tool
		local isEquipped = tool ~= nil and tool == current
		slot.stroke.Color = if isEquipped then Color3.new(1, 1, 1) else Colors.Stroke
		slot.stroke.Thickness = if isEquipped then 1.5 else 1
		slot.frame.BackgroundTransparency = if isEquipped then 0.15 else Theme.PanelTransparency
		if tool and tool.TextureId ~= "" then
			slot.icon.Image = tool.TextureId
			slot.icon.Visible = true
			slot.name.Visible = false
		else
			slot.icon.Visible = false
			-- 3D picture of the gun / item (ItemIcon); text when there's no model
			local id = tool and (tool:GetAttribute("WeaponId") or tool:GetAttribute("ItemId")) :: string?
			if id ~= slot.shown then
				local old = slot.frame:FindFirstChild("Icon")
				if old then
					old:Destroy()
				end
				slot.shown = id
				if id then
					ItemIcon.attach(slot.frame, id)
				end
			end
			slot.name.Text = if tool then tool.Name else ""
			slot.name.Visible = tool ~= nil and slot.frame:FindFirstChild("Icon") == nil
		end
	end
end

local function isOwned(tool: Tool): boolean
	local backpack = player:FindFirstChildOfClass("Backpack")
	return tool.Parent ~= nil and (tool.Parent == backpack or tool.Parent == player.Character)
end

local watched: { [Tool]: boolean } = {}

-- Puts a tool in the slot the server chose (attribute "HotbarSlot"), or the first free slot.
local function placeTool(tool: Tool)
	for _, slot in slots do
		if slot.tool == tool then
			slot.tool = nil
		end
	end
	local wanted = tool:GetAttribute("HotbarSlot")
	local target = if type(wanted) == "number" then slots[wanted] else nil
	if target then
		target.tool = tool
	else
		for _, slot in slots do
			if slot.tool == nil then
				slot.tool = tool
				break
			end
		end
	end
	refresh()
end

local function addTool(tool: Tool)
	if not watched[tool] then
		watched[tool] = true
		-- names change ("Glass Bottle (2)") and items can be moved to another slot -> redraw
		table.insert(connections, tool:GetPropertyChangedSignal("Name"):Connect(refresh))
		table.insert(
			connections,
			tool:GetAttributeChangedSignal("HotbarSlot"):Connect(function()
				placeTool(tool)
			end)
		)
		tool.Destroying:Connect(function()
			watched[tool] = nil
		end)
	end
	placeTool(tool)
end

-- A tool left both the backpack and the character (dropped / destroyed): free its slot.
local function cleanUp()
	task.defer(function()
		for _, slot in slots do
			if slot.tool and not isOwned(slot.tool) then
				slot.tool = nil
			end
		end
		refresh()
	end)
end

local function toggleSlot(index: number)
	local slot = slots[index]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (slot and humanoid and humanoid.Health > 0) then
		return
	end
	if slot.tool and slot.tool == equippedTool() then
		humanoid:UnequipTools()
	elseif slot.tool and isOwned(slot.tool) then
		humanoid:EquipTool(slot.tool)
	end
end

local function cycle(step: number)
	local current = equippedTool()
	local start = 0
	for index, slot in slots do
		if slot.tool and slot.tool == current then
			start = index
		end
	end
	for offset = 1, SLOT_COUNT do
		local index = (start + offset * step - 1) % SLOT_COUNT + 1
		if slots[index].tool then
			toggleSlot(index)
			return
		end
	end
end

local function watch(container: Instance)
	table.insert(
		connections,
		container.ChildAdded:Connect(function(child)
			if child:IsA("Tool") then
				addTool(child)
			end
		end)
	)
	table.insert(
		connections,
		container.ChildRemoved:Connect(function(child)
			if child:IsA("Tool") then
				cleanUp()
			end
		end)
	)
	for _, child in container:GetChildren() do
		if child:IsA("Tool") then
			addTool(child)
		end
	end
end

local function onCharacter(character: Model)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(watched)
	for _, slot in slots do
		slot.tool = nil
	end
	watch(player:WaitForChild("Backpack"))
	watch(character)
	refresh()
end

local function build(gui: ScreenGui)
	local size, gap = Layout.HotbarSlot, Layout.HotbarGap
	local width = (SLOT_COUNT + 2) * size + (SLOT_COUNT + 1) * gap + 8 -- + the [T] radio and [M] map slots
	local bar = Instance.new("Frame")
	bar.Name = "Hotbar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -Layout.HotbarBottom)
	bar.Size = UDim2.fromOffset(width, size)
	bar.BackgroundTransparency = 1
	bar.Parent = gui

	for index = 1, SLOT_COUNT do
		local slotFrame = Theme.panel({
			Name = "Slot" .. index,
			Position = UDim2.fromOffset((index - 1) * (size + gap), 0),
			Size = UDim2.fromOffset(size, size),
		})
		slotFrame.Parent = bar
		local stroke = slotFrame:FindFirstChildOfClass("UIStroke") :: UIStroke

		Theme.label(tostring(index), 10, {
			Position = UDim2.fromOffset(4, 2),
			TextColor3 = Colors.TextDim,
			FontFace = Theme.Fonts.Regular,
			Parent = slotFrame,
		})

		local nameLabel = Theme.label("", 10, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.58),
			AutomaticSize = Enum.AutomaticSize.None,
			Size = UDim2.new(1, -6, 0, 30),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			FontFace = Theme.Fonts.Regular,
			Parent = slotFrame,
		})

		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.55)
		icon.Size = UDim2.new(1, -10, 1, -14)
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Visible = false
		icon.Parent = slotFrame

		slots[index] = { frame = slotFrame, stroke = stroke, name = nameLabel, icon = icon, tool = nil }
	end

	-- like the reference: two fixed slots at the end, [T] radio (lit when you carry one) and [M] map
	for k, info in { { "T", "Radio" }, { "M", "Map" } } do
		local extra = Theme.panel({
			Name = info[2] .. "Slot",
			Position = UDim2.fromOffset(SLOT_COUNT * (size + gap) + 8 + (k - 1) * (size + gap), 0),
			Size = UDim2.fromOffset(size, size),
		})
		extra.Parent = bar
		local key = Theme.label(info[1], 10, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 2),
			TextColor3 = Colors.Text,
			ZIndex = 3,
			Parent = extra,
		})
		Theme.stroke(key, Colors.Stroke, 1)
		if info[2] == "Radio" then
			ItemIcon.attach(extra, "Radio")
			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromOffset(6, 6)
			dot.Position = UDim2.fromOffset(5, 5)
			dot.BorderSizePixel = 0
			dot.Parent = extra
			Theme.corner(dot)
			local function refreshRadio()
				local has = player:GetAttribute("HasRadio") == true
				dot.BackgroundColor3 = if has then Color3.fromRGB(80, 200, 90) else Color3.fromRGB(70, 70, 70)
				extra.BackgroundTransparency = if has then Theme.PanelTransparency else 0.7
			end
			player:GetAttributeChangedSignal("HasRadio"):Connect(refreshRadio)
			refreshRadio()
		else
			Theme.label("MAP", 12, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.55),
				FontFace = Theme.Fonts.Bold,
				TextColor3 = Color3.fromRGB(150, 190, 140),
				Parent = extra,
			})
		end
	end
end

function Hotbar.init()
	-- hide Roblox's own backpack bar (retry: it can fail if called too early)
	task.spawn(function()
		for _ = 1, 10 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
				break
			end
			task.wait(0.5)
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "Hotbar"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	build(gui)

	for index, key in KEYS do
		ContextActionService:BindAction("HC_Hotbar" .. index, function(_, state)
			if state == Enum.UserInputState.Begin then
				toggleSlot(index)
			end
			return Enum.ContextActionResult.Sink
		end, false, key)
	end
	ContextActionService:BindAction("HC_HotbarCycle", function(_, state, input)
		if state == Enum.UserInputState.Begin then
			cycle(if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)

	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

return Hotbar
