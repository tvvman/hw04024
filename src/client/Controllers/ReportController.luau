--[[
	ReportController
	The "Report Player" tab of the TAB screen:
	  left    everyone on this server (click one)
	  right   reason (Cheating, Exploiting a bug, Harassment, Inappropriate name, Other),
	          what happened (up to 300 letters), SEND REPORT
	The server (ReportService) limits how often you can report, filters the text and saves it for the
	admins together with the player's anti-cheat flags. Reports never punish anyone automatically.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameInfo = require(Shared.Config.GameInfo)
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local Toast = require(script.Parent.Parent.UI.Toast)
local InventoryController = require(script.Parent.InventoryController)

local player = Players.LocalPlayer
local Colors = Theme.Colors

local ReportController = {}

local playerList: ScrollingFrame
local targetLabel: TextLabel
local detailsBox: TextBox
local reasonButtons: { [string]: TextButton } = {}
local selectedUserId: number? = nil
local selectedReason: string? = nil

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function header(text: string, parent: GuiObject)
	Theme.label(
		text,
		18,
		{ Position = UDim2.fromOffset(14, 10), FontFace = Theme.Fonts.Bold, Parent = parent }
	)
	frame({
		Position = UDim2.fromOffset(14, 36),
		Size = UDim2.new(1, -28, 0, 2),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Accent,
		Parent = parent,
	})
end

local function refreshPlayers()
	for _, child in playerList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local others = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			table.insert(others, other)
		end
	end
	table.sort(others, function(a, b)
		return a.Name < b.Name
	end)
	if selectedUserId and not Players:GetPlayerByUserId(selectedUserId) then
		selectedUserId = nil
	end
	for index, other in others do
		local selected = other.UserId == selectedUserId
		local button = Theme.button("", false, {
			LayoutOrder = index,
			Size = UDim2.new(1, -8, 0, 46),
			Parent = playerList,
		})
		Theme.setSelected(button, selected)
		local avatar = Instance.new("ImageLabel")
		avatar.BackgroundTransparency = 1
		avatar.Position = UDim2.fromOffset(6, 5)
		avatar.Size = UDim2.fromOffset(36, 36)
		avatar.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48", other.UserId)
		avatar.Parent = button
		Theme.label(other.DisplayName, 14, { Position = UDim2.fromOffset(50, 6), Parent = button })
		Theme.label("@" .. other.Name, 11, {
			Position = UDim2.fromOffset(50, 25),
			TextColor3 = Colors.TextDim,
			Parent = button,
		})
		button.Activated:Connect(function()
			selectedUserId = other.UserId
			targetLabel.Text = "Reporting: " .. other.DisplayName .. "  (@" .. other.Name .. ")"
			refreshPlayers()
		end)
	end
	if not selectedUserId then
		targetLabel.Text = if #others == 0
			then "Nobody else is on this server"
			else "Pick a player on the left"
	end
end

local function selectReason(reason: string)
	selectedReason = reason
	for name, button in reasonButtons do
		Theme.setSelected(button, name == reason)
	end
end

function ReportController.init()
	local page = frame({ Name = "ReportPage" })

	local left = Theme.panel({ Size = UDim2.new(0.34, -8, 1, 0), Parent = page })
	header("PLAYERS ON THIS SERVER", left)
	playerList = Instance.new("ScrollingFrame")
	playerList.BackgroundTransparency = 1
	playerList.BorderSizePixel = 0
	playerList.Position = UDim2.fromOffset(10, 48)
	playerList.Size = UDim2.new(1, -20, 1, -58)
	playerList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	playerList.CanvasSize = UDim2.new()
	playerList.ScrollBarThickness = 4
	playerList.ScrollBarImageColor3 = Colors.StrokeLight
	playerList.Parent = left
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = playerList

	local right = Theme.panel({
		Position = UDim2.new(0.34, 8, 0, 0),
		Size = UDim2.new(0.66, -8, 1, 0),
		Parent = page,
	})
	header("REPORT PLAYER", right)
	targetLabel = Theme.label("", 15, { Position = UDim2.fromOffset(14, 50), Parent = right })

	Theme.label(
		"Reason",
		13,
		{ Position = UDim2.fromOffset(14, 82), TextColor3 = Colors.TextDim, Parent = right }
	)
	local reasons = frame({
		Position = UDim2.fromOffset(14, 102),
		Size = UDim2.new(1, -28, 0, 72),
		Parent = right,
	})
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(190, 30)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = reasons
	for index, reason in GameInfo.ReportReasons do
		local button = Theme.button(reason, false, { LayoutOrder = index, Parent = reasons })
		button.TextSize = 12
		Theme.setSelected(button, false)
		reasonButtons[reason] = button
		button.Activated:Connect(function()
			selectReason(reason)
		end)
	end

	Theme.label("What happened? (optional)", 13, {
		Position = UDim2.fromOffset(14, 184),
		TextColor3 = Colors.TextDim,
		Parent = right,
	})
	detailsBox = Instance.new("TextBox")
	detailsBox.Position = UDim2.fromOffset(14, 204)
	detailsBox.Size = UDim2.new(1, -28, 0, 110)
	detailsBox.BackgroundColor3 = Colors.Panel
	detailsBox.BackgroundTransparency = 0.2
	detailsBox.BorderSizePixel = 0
	detailsBox.ClearTextOnFocus = false
	detailsBox.MultiLine = true
	detailsBox.TextWrapped = true
	detailsBox.TextXAlignment = Enum.TextXAlignment.Left
	detailsBox.TextYAlignment = Enum.TextYAlignment.Top
	detailsBox.FontFace = Theme.Fonts.Regular
	detailsBox.TextSize = 14
	detailsBox.TextColor3 = Colors.Text
	detailsBox.PlaceholderText = "e.g. flying around the gas station, shooting through walls"
	detailsBox.PlaceholderColor3 = Colors.TextDim
	detailsBox.Text = ""
	detailsBox.Parent = right
	Theme.stroke(detailsBox)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = detailsBox
	detailsBox:GetPropertyChangedSignal("Text"):Connect(function()
		if #detailsBox.Text > 300 then
			detailsBox.Text = string.sub(detailsBox.Text, 1, 300)
		end
	end)

	local send = Theme.button("SEND REPORT", true, {
		Position = UDim2.fromOffset(14, 326),
		Size = UDim2.fromOffset(220, 38),
		Parent = right,
	})
	send.Activated:Connect(function()
		if not selectedUserId then
			Toast.show("Pick a player first")
			return
		end
		if not selectedReason then
			Toast.show("Pick a reason")
			return
		end
		Remotes.event("ReportPlayer"):FireServer(selectedUserId, selectedReason, detailsBox.Text)
		detailsBox.Text = ""
		selectedUserId = nil
		selectReason("")
		refreshPlayers()
	end)
	Theme.label(
		"Reports go to the admins with the game's anti-cheat log. False reports can be punished.",
		11,
		{
			Position = UDim2.fromOffset(14, 374),
			TextColor3 = Colors.TextDim,
			Parent = right,
		}
	)

	InventoryController.addPage("Report Player", page)
	page:GetPropertyChangedSignal("Visible"):Connect(function()
		if page.Visible then
			refreshPlayers()
		end
	end)
	Players.PlayerAdded:Connect(function()
		if page.Visible then
			refreshPlayers()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if page.Visible then
				refreshPlayers()
			end
		end)
	end)
end

return ReportController
