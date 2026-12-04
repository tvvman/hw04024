--[[
	FriendsController
	The "Friends" tab of the TAB screen: your Roblox friends who are online.
	  On this server        just shown
	  In Hollow County      JOIN: the server checks you are friends and teleports you to their server
	                        (not right after a fight: no combat logging)
	  Online elsewhere      shown dim
	INVITE FRIENDS opens Roblox's invite window. The list refreshes every time you open the tab.
]]

local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local Toast = require(script.Parent.Parent.UI.Toast)
local InventoryController = require(script.Parent.InventoryController)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local IN_GAME = 4 -- LocationType: playing an experience

local FriendsController = {}

local listFrame: ScrollingFrame
local countLabel: TextLabel
local loading = false

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function row(friend: any, order: number)
	local here = friend.GameId == game.JobId and friend.PlaceId == game.PlaceId
	local inHollow = friend.LocationType == IN_GAME and friend.PlaceId == game.PlaceId
	local entry = frame({
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 52),
		BackgroundTransparency = 0.4,
		BackgroundColor3 = Colors.PanelLight,
		Parent = listFrame,
	})
	Theme.stroke(entry)
	local avatar = Instance.new("ImageLabel")
	avatar.BackgroundTransparency = 1
	avatar.Position = UDim2.fromOffset(8, 6)
	avatar.Size = UDim2.fromOffset(40, 40)
	avatar.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48", friend.VisitorId)
	avatar.Parent = entry
	Theme.label(friend.DisplayName or friend.UserName, 15, {
		Position = UDim2.fromOffset(58, 8),
		TextColor3 = if inHollow then Colors.Text else Colors.TextDim,
		Parent = entry,
	})
	Theme.label(if here then "On this server" elseif inHollow then "In Hollow County" else "Online", 12, {
		Position = UDim2.fromOffset(58, 28),
		TextColor3 = if here then Colors.Good elseif inHollow then Colors.Warn else Colors.TextDim,
		Parent = entry,
	})
	if inHollow and not here then
		local join = Theme.button("JOIN", true, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(90, 30),
			Parent = entry,
		})
		join.Activated:Connect(function()
			Remotes.event("ServerAction"):FireServer("JoinFriend", friend.VisitorId)
		end)
	end
end

local function refresh()
	if loading then
		return
	end
	loading = true
	countLabel.Text = "Loading..."
	local ok, friends = pcall(player.GetFriendsOnline, player, 200)
	loading = false
	for _, child in listFrame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if not ok or type(friends) ~= "table" then
		countLabel.Text = "Couldn't load your friends. Try again later."
		return
	end
	-- Hollow County first, then everyone else
	table.sort(friends, function(a, b)
		local aIn = a.PlaceId == game.PlaceId
		local bIn = b.PlaceId == game.PlaceId
		if aIn ~= bIn then
			return aIn
		end
		return tostring(a.UserName) < tostring(b.UserName)
	end)
	local inGame = 0
	for index, friend in friends do
		if friend.PlaceId == game.PlaceId then
			inGame += 1
		end
		row(friend, index)
	end
	countLabel.Text = string.format("%d online  -  %d in Hollow County", #friends, inGame)
end

function FriendsController.init()
	local page = frame({ Name = "FriendsPage" })
	local panel = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0, 560, 1, 0),
		Parent = page,
	})
	Theme.label(
		"FRIENDS",
		22,
		{ Position = UDim2.fromOffset(16, 12), FontFace = Theme.Fonts.Bold, Parent = panel }
	)
	countLabel = Theme.label("", 12, {
		Position = UDim2.fromOffset(16, 40),
		TextColor3 = Colors.TextDim,
		Parent = panel,
	})
	local invite = Theme.button("INVITE FRIENDS", true, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 12),
		Size = UDim2.fromOffset(170, 32),
		Parent = panel,
	})
	invite.Activated:Connect(function()
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can then
			pcall(SocialService.PromptGameInvite, SocialService, player)
		else
			Toast.show("Invites aren't available right now")
		end
	end)
	local refreshButton = Theme.button("REFRESH", false, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -196, 0, 12),
		Size = UDim2.fromOffset(100, 32),
		Parent = panel,
	})
	refreshButton.Activated:Connect(function()
		task.spawn(refresh)
	end)

	listFrame = Instance.new("ScrollingFrame")
	listFrame.BackgroundTransparency = 1
	listFrame.BorderSizePixel = 0
	listFrame.Position = UDim2.fromOffset(12, 64)
	listFrame.Size = UDim2.new(1, -24, 1, -76)
	listFrame.CanvasSize = UDim2.new()
	listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listFrame.ScrollBarThickness = 4
	listFrame.ScrollBarImageColor3 = Colors.StrokeLight
	listFrame.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = listFrame

	InventoryController.addPage("Friends", page)
	page:GetPropertyChangedSignal("Visible"):Connect(function()
		if page.Visible then
			task.spawn(refresh)
		end
	end)
end

return FriendsController
