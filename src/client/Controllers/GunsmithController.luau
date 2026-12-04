--[[
	GunsmithController
	The "Gunsmith" tab of the TAB screen: customise the guns you carry.
	  left    your guns (hotbar + pockets)
	  middle  a turning 3D preview of the selected gun with its attachments and paint
	          (guns in your hotbar; a gun only in your pockets shows its name)
	  right   the 4 attachment slots (Muzzle / Optic / Magazine / Underbarrel): what's on it, Remove,
	          and every fitting attachment you carry to put on
	  bottom  paint jobs (Shared/Config/WeaponSkins)
	Every button only asks the server (InventoryAction "Attach" / "Detach" / "Skin"); the server checks it.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Attachments = require(Shared.Config.Attachments)
local Items = require(Shared.Config.Items)
local WeaponSkins = require(Shared.Config.WeaponSkins)
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local InventoryController = require(script.Parent.InventoryController)

local player = Players.LocalPlayer
local Colors = Theme.Colors

local GunsmithController = {}

local page: Frame
local gunList: ScrollingFrame
local slotsFrame: Frame
local skinsFrame: Frame
local titleLabel: TextLabel
local viewport: ViewportFrame
local viewCamera: Camera
local previewModel: Model? = nil
local snapshot: any = nil
local selectedUid: string? = nil
local spin = 0

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function send(action: string, uid: string, target: string)
	Remotes.event("InventoryAction"):FireServer(action, uid, target)
end

local function carried(): { any }
	local list = {}
	if not snapshot then
		return list
	end
	for slot = 1, 5 do
		local item = snapshot.hotbar[slot]
		if item then
			table.insert(list, item)
		end
	end
	for _, item in snapshot.pockets.items do
		table.insert(list, item)
	end
	return list
end

local function guns(): { any }
	local list = {}
	for _, item in carried() do
		local def = Items.get(item.id)
		if def and def.weaponId then
			table.insert(list, item)
		end
	end
	return list
end

local function findGun(uid: string?): any
	for _, item in guns() do
		if item.uid == uid then
			return item
		end
	end
	return nil
end

local function toolFor(uid: string): Tool?
	for _, holder in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if holder then
			for _, tool in holder:GetChildren() do
				if tool:IsA("Tool") and tool:GetAttribute("ItemUid") == uid then
					return tool
				end
			end
		end
	end
	return nil
end

local function refreshPreview(item: any)
	if previewModel then
		previewModel:Destroy()
		previewModel = nil
	end
	local tool = item and toolFor(item.uid)
	if not tool then
		return
	end
	local model = Instance.new("Model")
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") then
			local copy = part:Clone()
			for _, child in copy:GetChildren() do
				if not (child:IsA("SpecialMesh") or child:IsA("SurfaceAppearance")) then
					child:Destroy()
				end
			end
			copy.Anchored = true
			copy.Parent = model
		end
	end
	model.Parent = viewport
	-- centre it at the origin, lying the way its own bounding box lies
	local box, size = model:GetBoundingBox()
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CFrame = box:ToObjectSpace(part.CFrame)
		end
	end
	local holder = Instance.new("Part")
	holder.Name = "Pivot"
	holder.Transparency = 1
	holder.Anchored = true
	holder.Size = Vector3.new(0.1, 0.1, 0.1)
	holder.Parent = model
	model.PrimaryPart = holder
	viewCamera.CFrame = CFrame.new(Vector3.new(0, size.Magnitude * 0.25, size.Magnitude * 1.1), Vector3.zero)
	previewModel = model
end

local function render()
	local list = guns()
	if selectedUid and not findGun(selectedUid) then
		selectedUid = nil
	end
	if not selectedUid and list[1] then
		selectedUid = list[1].uid
	end

	-- gun list
	clear(gunList)
	for index, item in list do
		local def = Items.get(item.id)
		local button = Theme.button(if def then def.name else item.id, false, {
			LayoutOrder = index,
			Size = UDim2.new(1, -6, 0, 34),
			Parent = gunList,
		})
		button.TextSize = 13
		Theme.setSelected(button, item.uid == selectedUid)
		button.Activated:Connect(function()
			selectedUid = item.uid
			render()
		end)
	end
	if #list == 0 then
		Theme.label("You carry no guns.", 13, { TextColor3 = Colors.TextDim, Parent = gunList })
	end

	local gun = findGun(selectedUid)
	local def = gun and Items.get(gun.id)
	titleLabel.Text = if def then def.name else "No gun selected"
	refreshPreview(gun)

	-- slots
	clear(slotsFrame)
	if gun and def and def.weaponId then
		local mine = carried()
		for order, slot in Attachments.Slots do
			local box = Theme.panel({
				LayoutOrder = order,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Parent = slotsFrame,
			})
			local inner =
				frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = box })
			local layout = Instance.new("UIListLayout")
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Padding = UDim.new(0, 4)
			layout.Parent = inner
			local padding = Instance.new("UIPadding")
			padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
			padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 6), UDim.new(0, 8)
			padding.Parent = inner
			local current = gun.attachments and gun.attachments[slot]
			local currentDef = current and Attachments.get(current)
			Theme.label(slot:upper() .. ":  " .. (if currentDef then currentDef.name else "empty"), 13, {
				LayoutOrder = 1,
				FontFace = Theme.Fonts.Bold,
				TextColor3 = if currentDef then Colors.AccentBright else Colors.TextDim,
				Parent = inner,
			})
			local order2 = 2
			if currentDef then
				local remove = Theme.button(
					"Remove " .. currentDef.name,
					false,
					{ LayoutOrder = order2, Size = UDim2.new(1, 0, 0, 26), Parent = inner }
				)
				remove.TextSize = 12
				remove.Activated:Connect(function()
					send("Detach", gun.uid, slot)
				end)
				order2 += 1
			end
			local any = false
			for _, item in mine do
				local itemDef = Items.get(item.id)
				local att = itemDef and itemDef.attachmentId and Attachments.get(itemDef.attachmentId)
				if att and att.slot == slot and Attachments.fits(att.id, def.weaponId) then
					any = true
					local put = Theme.button(
						"Attach " .. att.name,
						true,
						{ LayoutOrder = order2, Size = UDim2.new(1, 0, 0, 26), Parent = inner }
					)
					put.TextSize = 12
					put.Activated:Connect(function()
						send("Attach", item.uid, gun.uid)
					end)
					order2 += 1
				end
			end
			if not any and not currentDef then
				local fitting = {}
				for _, id in { "Suppressor", "RedDot", "Scope4x", "ExtendedMag", "Foregrip" } do
					local a = Attachments.get(id)
					if a and a.slot == slot and Attachments.fits(id, def.weaponId) then
						table.insert(fitting, a.name)
					end
				end
				Theme.label(
					if #fitting > 0
						then "Fits: " .. table.concat(fitting, ", ") .. " (find one as loot)"
						else "Nothing fits this gun here",
					11,
					{
						LayoutOrder = order2,
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						TextWrapped = true,
						TextColor3 = Colors.TextDim,
						Parent = inner,
					}
				)
			end
		end
	end

	-- paint
	clear(skinsFrame)
	if gun then
		for order, skin in WeaponSkins.List do
			local swatch = Instance.new("TextButton")
			swatch.LayoutOrder = order
			swatch.Text = if skin.color then "" else "F"
			swatch.FontFace = Theme.Fonts.Bold
			swatch.TextSize = 14
			swatch.TextColor3 = Colors.Text
			swatch.AutoButtonColor = false
			swatch.BackgroundColor3 = skin.color or Colors.PanelLight
			swatch.BorderSizePixel = 0
			Theme.corner(swatch)
			local stroke = Theme.stroke(swatch, Colors.Stroke, 1)
			local active = (gun.skin or "Factory") == skin.id
			stroke.Color = if active then Colors.AccentBright else Colors.Stroke
			stroke.Thickness = if active then 2 else 1
			swatch.Parent = skinsFrame
			local tip = Theme.label(skin.name, 10, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 1, 2),
				TextColor3 = Colors.TextDim,
				Visible = false,
				Parent = swatch,
			})
			swatch.MouseEnter:Connect(function()
				tip.Visible = true
			end)
			swatch.MouseLeave:Connect(function()
				tip.Visible = false
			end)
			swatch.Activated:Connect(function()
				send("Skin", gun.uid, skin.id)
			end)
		end
	end
end

function GunsmithController.init()
	page = frame({ Name = "GunsmithPage" })

	local left = Theme.panel({ Size = UDim2.new(0.22, -8, 1, 0), Parent = page })
	Theme.label(
		"YOUR GUNS",
		16,
		{ Position = UDim2.fromOffset(12, 10), FontFace = Theme.Fonts.Bold, Parent = left }
	)
	gunList = Instance.new("ScrollingFrame")
	gunList.BackgroundTransparency = 1
	gunList.BorderSizePixel = 0
	gunList.Position = UDim2.fromOffset(10, 40)
	gunList.Size = UDim2.new(1, -20, 1, -50)
	gunList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gunList.CanvasSize = UDim2.new()
	gunList.ScrollBarThickness = 4
	gunList.Parent = left
	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 4)
	listLayout.Parent = gunList

	local middle =
		Theme.panel({ Position = UDim2.new(0.22, 0, 0, 0), Size = UDim2.new(0.46, -8, 1, 0), Parent = page })
	titleLabel = Theme.label(
		"",
		20,
		{ Position = UDim2.fromOffset(14, 10), FontFace = Theme.Fonts.Bold, Parent = middle }
	)
	viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Position = UDim2.fromOffset(10, 44)
	viewport.Size = UDim2.new(1, -20, 1, -140)
	viewport.Ambient = Color3.fromRGB(150, 150, 150)
	viewport.LightColor = Color3.fromRGB(255, 244, 228)
	viewport.LightDirection = Vector3.new(-1, -1, -0.6)
	viewport.Parent = middle
	viewCamera = Instance.new("Camera")
	viewCamera.FieldOfView = 30
	viewCamera.Parent = viewport
	viewport.CurrentCamera = viewCamera
	Theme.label("Put a gun in your hotbar to see it here.", 11, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -92),
		TextColor3 = Colors.TextDim,
		Parent = middle,
	})
	Theme.label(
		"PAINT",
		13,
		{ Position = UDim2.new(0, 14, 1, -80), FontFace = Theme.Fonts.Bold, Parent = middle }
	)
	skinsFrame =
		frame({ Position = UDim2.new(0, 14, 1, -58), Size = UDim2.new(1, -28, 0, 40), Parent = middle })
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(30, 30)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = skinsFrame

	local right =
		Theme.panel({ Position = UDim2.new(0.68, 0, 0, 0), Size = UDim2.new(0.32, 0, 1, 0), Parent = page })
	Theme.label(
		"ATTACHMENTS",
		16,
		{ Position = UDim2.fromOffset(12, 10), FontFace = Theme.Fonts.Bold, Parent = right }
	)
	local slotsScroll = Instance.new("ScrollingFrame")
	slotsScroll.BackgroundTransparency = 1
	slotsScroll.BorderSizePixel = 0
	slotsScroll.Position = UDim2.fromOffset(10, 40)
	slotsScroll.Size = UDim2.new(1, -20, 1, -50)
	slotsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	slotsScroll.CanvasSize = UDim2.new()
	slotsScroll.ScrollBarThickness = 4
	slotsScroll.Parent = right
	slotsFrame =
		frame({ Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = slotsScroll })
	local slotLayout = Instance.new("UIListLayout")
	slotLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotLayout.Padding = UDim.new(0, 8)
	slotLayout.Parent = slotsFrame

	InventoryController.addPage("Gunsmith", page)

	Remotes.event("InventorySync").OnClientEvent:Connect(function(data: any)
		snapshot = data
		if page.Visible then
			task.defer(render) -- the tool is rebuilt right after: wait a moment for the preview
			task.delay(0.4, function()
				if page.Visible then
					render()
				end
			end)
		end
	end)
	page:GetPropertyChangedSignal("Visible"):Connect(function()
		if page.Visible then
			render()
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		local model = previewModel
		if model and page.Visible then
			spin += dt * 0.6
			model:PivotTo(CFrame.Angles(0, spin, 0))
		end
	end)
end

return GunsmithController
