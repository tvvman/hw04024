--[[
	FactionController  (docs/STYLE-GUIDE.md sections 19 + 25)
	The "Faction" tab of the TAB screen, the invite popup and short faction notices.

	No faction:  "Create Faction" form (name, motto, icon image id, shield preview, CREATE FACTION)
	             + any invites you have (Accept / Decline)
	In a faction: three panels
	  Message Board   posts from your faction + a box to write one
	  (centre)        emblem, name, motto, "Established on", edit buttons, Place Banner, Leave,
	                  Manage ranks (create / rename / delete ranks, toggle permissions)
	  Members (n)     avatars, names, ranks, online dot; click a member for Set rank / Kick / Make Leader;
	                  below: players on this server you can Invite
	Every button only sends a request (FactionAction); the server checks permissions.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.Factions)
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local InventoryController = require(script.Parent.InventoryController)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local actionRemote = Remotes.event("FactionAction")

local FactionController = {}

local view: any = nil
local page: Frame
local popupGui: ScreenGui
local noticeLabel: TextLabel
local invitePopup: Frame
local memberMenu: Frame
local showRanks = false
local noticeToken = 0

---------------------------------------------------------------------------------------------------
-- builders
---------------------------------------------------------------------------------------------------

local function send(action: string, a: string?, b: string?, c: string?)
	actionRemote:FireServer(action, a, b, c)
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

local function vlist(parent: Instance, padding: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, padding)
	layout.Parent = parent
	return layout
end

local function hlist(parent: Instance, padding: number): UIListLayout
	local layout = vlist(parent, padding)
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	return layout
end

local function text(value: string, size: number, props: { [string]: any }?): TextLabel
	local label = Theme.label(value, size, { FontFace = Theme.Fonts.Regular })
	for key, v in props or {} do
		(label :: any)[key] = v
	end
	return label
end

local function textBox(placeholder: string, props: { [string]: any }?): TextBox
	local box = Instance.new("TextBox")
	box.PlaceholderText = placeholder
	box.PlaceholderColor3 = Colors.TextDim
	box.Text = ""
	box.ClearTextOnFocus = false
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.FontFace = Theme.Fonts.Regular
	box.TextSize = 13
	box.TextColor3 = Colors.Text
	box.BackgroundColor3 = Colors.Panel
	box.BackgroundTransparency = 0.2
	box.BorderSizePixel = 0
	box.Size = UDim2.new(1, 0, 0, 30)
	Theme.stroke(box)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = box
	for key, value in props or {} do
		(box :: any)[key] = value
	end
	return box
end

local function panel(title: string, xScale: number, width: number): (Frame, Frame)
	local p = Theme.panel({
		Position = UDim2.fromScale(xScale, 0),
		Size = UDim2.fromScale(width, 1),
		BackgroundTransparency = 0.2,
	})
	text(title, 13, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		FontFace = Theme.Fonts.Medium,
		Parent = p,
	})
	frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 30),
		Size = UDim2.new(0.6, 0, 0, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Accent,
		Parent = p,
	})
	local content = Instance.new("ScrollingFrame")
	content.Position = UDim2.fromOffset(10, 40)
	content.Size = UDim2.new(1, -20, 1, -50)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 3
	content.ScrollBarImageColor3 = Colors.Stroke
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.CanvasSize = UDim2.new()
	content.Parent = p
	vlist(content, 6)
	p.Parent = page
	return p, content :: any
end

-- The default emblem: a plain shield drawn from shapes (or the faction's own icon image).
local function emblem(icon: string, size: number): Frame
	local holder = frame({ Size = UDim2.fromOffset(size, size * 1.15) })
	if icon ~= "" then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.ScaleType = Enum.ScaleType.Fit
		image.Image = "rbxassetid://" .. icon
		image.Parent = holder
		return holder
	end
	local color = Color3.fromRGB(190, 190, 186)
	local top = frame({
		Size = UDim2.fromScale(1, 0.62),
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		Parent = holder,
	})
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.12, 0)
	corner.Parent = top
	frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromScale(0.62, 0.54),
		Rotation = 45,
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		Parent = holder,
	})
	local inner = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.5, 0.36),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Panel,
		ZIndex = 2,
		Parent = holder,
	})
	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UDim.new(1, 0)
	innerCorner.Parent = inner
	return holder
end

local function button(label: string, primary: boolean, width: number, onClick: () -> ()): TextButton
	local b = Theme.button(label, primary, { Size = UDim2.fromOffset(width, 30), TextSize = 13 })
	b.Activated:Connect(onClick)
	return b
end

---------------------------------------------------------------------------------------------------
-- notices + invite popup (visible even with TAB closed)
---------------------------------------------------------------------------------------------------

local function showNotice(message: string)
	noticeToken += 1
	local token = noticeToken
	noticeLabel.Text = message
	noticeLabel.Visible = true
	task.delay(3, function()
		if token == noticeToken then
			noticeLabel.Visible = false
		end
	end)
end

local function showInvite(factionId: string, factionName: string, fromName: string)
	for _, child in invitePopup:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	text(string.format("%s has invited you to their faction %s", fromName, factionName), 13, {
		LayoutOrder = 1,
		TextColor3 = Colors.Text,
		Parent = invitePopup,
	})
	local row = frame({ LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.XY, Parent = invitePopup })
	hlist(row, 8)
	button("Accept", true, 110, function()
		invitePopup.Visible = false
		send("Respond", factionId, "Accept")
	end).Parent =
		row
	button("Decline", false, 110, function()
		invitePopup.Visible = false
		send("Respond", factionId, "Decline")
	end).Parent =
		row
	invitePopup.Visible = true
	task.delay(Config.InviteSeconds, function()
		invitePopup.Visible = false
	end)
end

---------------------------------------------------------------------------------------------------
-- page contents
---------------------------------------------------------------------------------------------------

local function clearPage()
	for _, child in page:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	memberMenu.Visible = false
end

local function renderCreate()
	local _, content = panel("Create Faction", 0.3, 0.4)
	local nameBox = textBox("Faction Name", { LayoutOrder = 1, Parent = content })
	local mottoBox = textBox("Faction Motto (optional)", { LayoutOrder = 2, Parent = content })
	local iconBox = textBox("Faction Icon (Roblox image ID, optional)", { LayoutOrder = 3, Parent = content })

	local previewRow = frame({ LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 130), Parent = content })
	local preview = emblem("", 90)
	preview.AnchorPoint = Vector2.new(0.5, 0.5)
	preview.Position = UDim2.fromScale(0.5, 0.5)
	preview.Parent = previewRow
	iconBox.FocusLost:Connect(function()
		preview:Destroy()
		preview = emblem(string.match(iconBox.Text, "%d+") or "", 90)
		preview.AnchorPoint = Vector2.new(0.5, 0.5)
		preview.Position = UDim2.fromScale(0.5, 0.5)
		preview.Parent = previewRow
	end)

	local create = button("CREATE FACTION", true, 220, function()
		send("Create", nameBox.Text, mottoBox.Text, iconBox.Text)
	end)
	create.LayoutOrder = 5
	create.Parent = content

	text(
		"Names are checked by Roblox's text filter. Icon: upload an image (Create > Decals), then use its IMAGE id.",
		11,
		{
			LayoutOrder = 6,
			TextWrapped = true,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextColor3 = Colors.TextDim,
			Parent = content,
		}
	)

	if view and view.invites and #view.invites > 0 then
		text("Invites", 12, { LayoutOrder = 7, TextColor3 = Colors.TextDim, Parent = content })
		for index, invite in view.invites do
			local row = frame({ LayoutOrder = 7 + index, Size = UDim2.new(1, 0, 0, 32), Parent = content })
			hlist(row, 8)
			text(string.format("%s (from %s)", invite.name, invite.from), 13, { Parent = row })
			button("Accept", true, 80, function()
				send("Respond", invite.factionId, "Accept")
			end).Parent =
				row
			button("Decline", false, 80, function()
				send("Respond", invite.factionId, "Decline")
			end).Parent =
				row
		end
	end
end

local function rankById(rankId: string): any
	for _, rank in view.faction.ranks do
		if rank.id == rankId then
			return rank
		end
	end
	return nil
end

local function openMemberMenu(member: any, at: Vector2)
	for _, child in memberMenu:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local faction, permissions = view.faction, view.permissions
	local myRank = rankById(view.myRank or "")
	local theirRank = rankById(member.rank)
	local below = myRank and theirRank and myRank.order < theirRank.order
	local order = 0
	local function option(label: string, run: () -> ())
		order += 1
		local b = Theme.button(
			label,
			false,
			{ LayoutOrder = order, Size = UDim2.fromOffset(190, 28), TextSize = 12 }
		)
		b.Activated:Connect(function()
			memberMenu.Visible = false
			run()
		end)
		b.Parent = memberMenu
	end
	if below and permissions.ManageRanks then
		for _, rank in faction.ranks do
			if rank.id ~= "leader" and rank.order > myRank.order and rank.id ~= member.rank then
				option("Set rank: " .. rank.name, function()
					send("SetRank", tostring(member.userId), rank.id)
				end)
			end
		end
	end
	if below and permissions.Kick then
		option("Kick from faction", function()
			send("Kick", tostring(member.userId))
		end)
	end
	if faction.ownerId == player.UserId and member.userId ~= player.UserId then
		option("Make Leader", function()
			send("MakeLeader", tostring(member.userId))
		end)
	end
	if order == 0 then
		return
	end
	memberMenu.Position = UDim2.fromOffset(at.X, at.Y)
	memberMenu.Visible = true
end

local function renderRanks(content: Frame)
	local faction = view.faction
	local ranks = table.clone(faction.ranks)
	table.sort(ranks, function(a, b)
		return a.order < b.order
	end)
	for index, rank in ranks do
		local box = Theme.panel({
			LayoutOrder = index,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		})
		box.Parent = content
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 6)
		padding.PaddingBottom = UDim.new(0, 6)
		padding.PaddingLeft = UDim.new(0, 6)
		padding.PaddingRight = UDim.new(0, 6)
		padding.Parent = box
		vlist(box, 4)
		local nameBox = textBox("Rank name", { LayoutOrder = 1, Text = rank.name, Parent = box })
		nameBox.FocusLost:Connect(function(enter)
			if enter and nameBox.Text ~= rank.name then
				send("RenameRank", rank.id, nameBox.Text)
			end
		end)
		if rank.id == "leader" then
			text(
				"Leader: can do everything",
				11,
				{ LayoutOrder = 2, TextColor3 = Colors.TextDim, Parent = box }
			)
			continue
		end
		for pIndex, permission in Config.Permissions do
			local on = rank.permissions[permission] == true
			local toggle =
				Theme.button((if on then "[x] " else "[  ] ") .. Config.PermissionNames[permission], false, {
					LayoutOrder = 1 + pIndex,
					Size = UDim2.new(1, 0, 0, 24),
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = if on then Colors.Text else Colors.TextDim,
				})
			toggle.Activated:Connect(function()
				send("SetPermission", rank.id, permission, if on then "off" else "on")
			end)
			toggle.Parent = box
		end
		local delete = Theme.button(
			"Delete rank",
			false,
			{ LayoutOrder = 20, Size = UDim2.fromOffset(110, 24), TextSize = 12 }
		)
		delete.Activated:Connect(function()
			send("DeleteRank", rank.id)
		end)
		delete.Parent = box
	end
	local newRank = textBox("New rank name (Enter to add)", { LayoutOrder = 100, Parent = content })
	newRank.FocusLost:Connect(function(enter)
		if enter and newRank.Text ~= "" then
			send("CreateRank", newRank.Text)
		end
	end)
	local back = button("Back", false, 100, function()
		showRanks = false
		FactionController.render()
	end)
	back.LayoutOrder = 101
	back.Parent = content
end

local function editableLine(
	value: string,
	size: number,
	field: string,
	canEdit: boolean,
	order: number,
	parent: Instance
)
	local row = frame({ LayoutOrder = order, Size = UDim2.new(1, 0, 0, size + 10), Parent = parent })
	local label = text(value, size, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = if size >= 16 then Theme.Fonts.Medium else Theme.Fonts.Regular,
		TextColor3 = if size >= 16 then Colors.Text else Colors.TextDim,
		Parent = row,
	})
	if not canEdit then
		return
	end
	local edit = Theme.button("Edit", false, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(44, 22),
		TextSize = 11,
	})
	edit.Parent = row
	edit.Activated:Connect(function()
		label.Visible = false
		edit.Visible = false
		local box = textBox(value, { Text = value, Size = UDim2.new(1, 0, 1, 0), Parent = row })
		box:CaptureFocus()
		box.FocusLost:Connect(function(enter)
			if enter and box.Text ~= value then
				send("Edit", field, box.Text)
			end
			box:Destroy()
			label.Visible = true
			edit.Visible = true
		end)
	end)
end

local function renderFaction()
	local faction, permissions = view.faction, view.permissions

	-- Message Board
	local _, board = panel("Message Board", 0, 0.3)
	for index, post in faction.board do
		local entry = text(
			string.format("%s  ·  %s\n%s", post.author, os.date("%d %b %H:%M", post.time), post.text),
			12,
			{
				LayoutOrder = index,
				TextWrapped = true,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextColor3 = Colors.Text,
				Parent = board,
			}
		)
		entry.RichText = false
	end
	if #faction.board == 0 then
		text("No posts yet.", 12, { LayoutOrder = 0, TextColor3 = Colors.TextDim, Parent = board })
	end
	local postBox = textBox("Write a message, press Enter", { LayoutOrder = 1000, Parent = board })
	postBox.FocusLost:Connect(function(enter)
		if enter and postBox.Text ~= "" then
			send("Post", postBox.Text)
			postBox.Text = ""
		end
	end)

	-- centre
	local _, centre = panel(faction.name, 0.33, 0.34)
	if showRanks and permissions.ManageRanks then
		renderRanks(centre)
	else
		local emblemRow = frame({ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 150), Parent = centre })
		local shield = emblem(faction.icon, 110)
		shield.AnchorPoint = Vector2.new(0.5, 0.5)
		shield.Position = UDim2.fromScale(0.5, 0.5)
		shield.Parent = emblemRow
		editableLine(faction.name, 18, "name", permissions.EditInfo, 2, centre)
		editableLine(
			if faction.motto ~= "" then faction.motto else "(no motto)",
			13,
			"motto",
			permissions.EditInfo,
			3,
			centre
		)
		if permissions.EditInfo then
			editableLine(
				"Icon: " .. (if faction.icon ~= "" then faction.icon else "default shield"),
				11,
				"icon",
				true,
				4,
				centre
			)
		end
		text(string.format("Established on %s\n%s", os.date("%Y-%m-%d", faction.created), faction.id), 10, {
			LayoutOrder = 5,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextColor3 = Colors.TextDim,
			Parent = centre,
		})
		local actions = frame({
			LayoutOrder = 6,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Parent = centre,
		})
		local layout = vlist(actions, 6)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		if permissions.PlaceBanner then
			local label = if view.banner.cooldown > 0
				then string.format("Place Banner (%ds)", view.banner.cooldown)
				elseif view.banner.placed then "Move Banner here"
				else "Place Banner"
			button(label, true, 200, function()
				send("PlaceBanner")
			end).Parent = actions
		end
		text(
			if view.banner.placed
				then "Banner placed: your faction can respawn there."
				else "No banner placed.",
			11,
			{
				TextColor3 = Colors.TextDim,
				Parent = actions,
			}
		)
		if permissions.ManageRanks then
			button("Manage ranks", false, 200, function()
				showRanks = true
				FactionController.render()
			end).Parent =
				actions
		end
		button("Leave faction", false, 200, function()
			send("Leave")
		end).Parent = actions
	end

	-- Members
	local _, membersContent = panel(string.format("Members (%d)", #faction.members), 0.7, 0.3)
	local members = table.clone(faction.members)
	table.sort(members, function(a, b)
		local ra, rb = rankById(a.rank), rankById(b.rank)
		if (ra and ra.order or 99) ~= (rb and rb.order or 99) then
			return (ra and ra.order or 99) < (rb and rb.order or 99)
		end
		return a.name < b.name
	end)
	for index, member in members do
		local row = Instance.new("TextButton")
		row.LayoutOrder = index
		row.Text = ""
		row.AutoButtonColor = false
		row.Size = UDim2.new(1, 0, 0, 40)
		row.BackgroundColor3 = Colors.Panel
		row.BackgroundTransparency = if member.online then 0.2 else 0.6
		row.BorderSizePixel = 0
		row.Parent = membersContent
		Theme.stroke(row)
		local avatar = Instance.new("ImageLabel")
		avatar.Size = UDim2.fromOffset(30, 30)
		avatar.Position = UDim2.fromOffset(6, 5)
		avatar.BackgroundColor3 = Colors.PanelLight
		avatar.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48", member.userId)
		avatar.ImageTransparency = if member.online then 0 else 0.5
		avatar.Parent = row
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = avatar
		local rank = rankById(member.rank)
		text("@" .. member.name, 12, {
			Position = UDim2.fromOffset(44, 5),
			TextColor3 = if member.online then Colors.Text else Colors.TextDim,
			FontFace = Theme.Fonts.Medium,
			Parent = row,
		})
		text(
			rank and rank.name or "?",
			11,
			{ Position = UDim2.fromOffset(44, 21), TextColor3 = Colors.TextDim, Parent = row }
		)
		local dot = frame({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(7, 7),
			BackgroundTransparency = 0,
			BackgroundColor3 = if member.online then Theme.ConditionColors.Pristine else Colors.Stroke,
			Parent = row,
		})
		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UDim.new(1, 0)
		dotCorner.Parent = dot
		row.Activated:Connect(function()
			openMemberMenu(
				member,
				row.AbsolutePosition + Vector2.new(row.AbsoluteSize.X * 0.4, row.AbsoluteSize.Y)
			)
		end)
	end

	-- players on this server you can invite
	if permissions.Invite then
		text(
			"Invite players",
			12,
			{ LayoutOrder = 500, TextColor3 = Colors.TextDim, Parent = membersContent }
		)
		local order = 500
		for _, other in Players:GetPlayers() do
			if other ~= player and other:GetAttribute("FactionId") == nil then
				order += 1
				local row =
					frame({ LayoutOrder = order, Size = UDim2.new(1, 0, 0, 30), Parent = membersContent })
				text(
					"@" .. other.Name,
					12,
					{ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Parent = row }
				)
				local invite = Theme.button("Invite", false, {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(1, 0.5),
					Size = UDim2.fromOffset(70, 24),
					TextSize = 12,
				})
				invite.Activated:Connect(function()
					send("Invite", tostring(other.UserId))
				end)
				invite.Parent = row
			end
		end
		if order == 500 then
			text(
				"Nobody without a faction is on this server.",
				11,
				{ LayoutOrder = 501, TextColor3 = Colors.TextDim, Parent = membersContent }
			)
		end
	end
end

function FactionController.render()
	if not page then
		return
	end
	clearPage()
	if view and view.faction then
		renderFaction()
	else
		renderCreate()
	end
end

---------------------------------------------------------------------------------------------------

function FactionController.init()
	page = frame({ Name = "FactionPage" })
	InventoryController.addPage("Faction", page)

	memberMenu = Theme.panel({
		Name = "MemberMenu",
		AutomaticSize = Enum.AutomaticSize.XY,
		Visible = false,
		ZIndex = 30,
	})
	memberMenu.Parent = InventoryController.getScreen()
	vlist(memberMenu, 0)

	popupGui = Instance.new("ScreenGui")
	popupGui.Name = "FactionPopup"
	popupGui.ResetOnSpawn = false
	popupGui.IgnoreGuiInset = true
	popupGui.DisplayOrder = 20
	popupGui.Parent = player:WaitForChild("PlayerGui")

	noticeLabel = text("", 13, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 50),
		TextColor3 = Colors.Text,
		TextStrokeTransparency = 0.5,
		Visible = false,
		Parent = popupGui,
	})

	invitePopup = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 80),
		AutomaticSize = Enum.AutomaticSize.XY,
		Visible = false,
	})
	invitePopup.Parent = popupGui
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = invitePopup
	local layout = vlist(invitePopup, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center

	Remotes.event("FactionSync").OnClientEvent:Connect(function(newView)
		view = newView
		if not (newView.permissions and newView.permissions.ManageRanks) then
			showRanks = false
		end
		FactionController.render()
	end)
	Remotes.event("FactionInvite").OnClientEvent:Connect(showInvite)
	Remotes.event("FactionNotice").OnClientEvent:Connect(showNotice)

	-- players joining / leaving change the "Invite players" list
	Players.PlayerAdded:Connect(FactionController.render)
	Players.PlayerRemoving:Connect(function()
		task.defer(FactionController.render)
	end)

	FactionController.render()
	send("Refresh")
end

return FactionController
