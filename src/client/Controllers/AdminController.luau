--[[
	AdminController  (F2, admins only)
	The admin panel. Every button only ASKS the server (AdminService checks you are an admin).
	  left    players on this server + their anti-cheat flag counts (click one)
	  middle  actions on that player: Kick, Ban 1 day / 7 days / forever, TP to, Bring, Spectate,
	          Heal, Kill; and Unban by user id, Supply drop, Noclip, Refresh
	  right   live flag log (newest first) and today's player reports
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local Toast = require(script.Parent.Parent.UI.Toast)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer
local Colors = Theme.Colors

local AdminController = {}

local gui: ScreenGui
local playersList: ScrollingFrame
local flagsList: ScrollingFrame
local reportsList: ScrollingFrame
local selectedLabel: TextLabel
local players: { any } = {}
local selected: number? = nil
local spectating: number? = nil
local flagEntries: { any } = {}

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function scroller(parent: Instance, position: UDim2, size: UDim2): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Position = position
	s.Size = size
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollBarThickness = 4
	s.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = s
	return s
end

local function clear(list: Instance)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function line(list: Instance, text: string, color: Color3, order: number)
	Theme.label(text, 12, {
		LayoutOrder = order,
		Size = UDim2.new(1, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextColor3 = color,
		Parent = list,
	})
end

local function send(action: string, userId: number?, value: any)
	Remotes.event("AdminAction"):FireServer(action, userId, value)
end

local function flagSummary(flags: any): string
	local parts = {}
	for category, count in flags or {} do
		table.insert(parts, category .. " " .. count)
	end
	table.sort(parts)
	return if #parts > 0 then table.concat(parts, ", ") else "no flags"
end

local function renderPlayers()
	clear(playersList)
	for index, info in players do
		local button = Theme.button(
			"",
			false,
			{ LayoutOrder = index, Size = UDim2.new(1, -6, 0, 44), Parent = playersList }
		)
		Theme.setSelected(button, info.userId == selected)
		Theme.label(
			info.displayName .. (if info.admin then "  [admin]" else ""),
			13,
			{ Position = UDim2.fromOffset(8, 4), Parent = button }
		)
		local summary = flagSummary(info.flags)
		Theme.label(summary, 11, {
			Position = UDim2.fromOffset(8, 24),
			TextColor3 = if summary == "no flags" then Colors.TextDim else Colors.Warn,
			Parent = button,
		})
		button.Activated:Connect(function()
			selected = info.userId
			selectedLabel.Text = "Selected: "
				.. info.displayName
				.. " (@"
				.. info.name
				.. ", "
				.. info.userId
				.. ")"
			renderPlayers()
		end)
	end
end

local function renderFlags()
	clear(flagsList)
	for index = #flagEntries, math.max(1, #flagEntries - 80), -1 do
		local entry = flagEntries[index]
		line(
			flagsList,
			string.format(
				"%s  %s: %s %s",
				os.date("%H:%M:%S", entry.time),
				entry.name,
				entry.category,
				entry.details
			),
			Colors.Warn,
			#flagEntries - index
		)
	end
end

local function setSpectate(userId: number?)
	local camera = Workspace.CurrentCamera
	spectating = userId
	local target = userId and Players:GetPlayerByUserId(userId)
	local humanoid = if target and target.Character
		then target.Character:FindFirstChildOfClass("Humanoid")
		else player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

local function open(state: boolean)
	gui.Enabled = state
	CameraController.setUiOpen(state)
	if state then
		send("Refresh")
	end
end

function AdminController.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "AdminPanel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.82),
		Parent = gui,
	})
	Theme.label("ADMIN  (F2)", 20, {
		Position = UDim2.fromOffset(14, 10),
		FontFace = Theme.Fonts.Bold,
		TextColor3 = Colors.AccentBright,
		Parent = panel,
	})

	-- players
	Theme.label("Players", 14, { Position = UDim2.fromOffset(14, 44), Parent = panel })
	playersList = scroller(panel, UDim2.fromOffset(14, 66), UDim2.new(0.3, -20, 1, -80))

	-- actions
	local middle =
		frame({ Position = UDim2.new(0.3, 0, 0, 44), Size = UDim2.new(0.3, -10, 1, -58), Parent = panel })
	selectedLabel = Theme.label("Select a player on the left", 13, {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		Parent = middle,
	})
	local buttons =
		frame({ Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -44), Parent = middle })
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -4, 0, 32)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = buttons
	local function action(order: number, text: string, primary: boolean, run: () -> ())
		local button = Theme.button(text, primary, { LayoutOrder = order, Parent = buttons })
		button.TextSize = 12
		button.Activated:Connect(run)
	end
	local function onSelected(run: (number) -> ()): () -> ()
		return function()
			if selected then
				run(selected)
			else
				Toast.show("Select a player first")
			end
		end
	end
	action(
		1,
		"Kick",
		true,
		onSelected(function(id)
			send("Kick", id, "rule breaking")
		end)
	)
	action(
		2,
		"Ban 1 day",
		true,
		onSelected(function(id)
			send("Ban", id, 24)
		end)
	)
	action(
		3,
		"Ban 7 days",
		true,
		onSelected(function(id)
			send("Ban", id, 168)
		end)
	)
	action(
		4,
		"Ban forever",
		true,
		onSelected(function(id)
			send("Ban", id, -1)
		end)
	)
	action(
		5,
		"TP to",
		false,
		onSelected(function(id)
			send("TpTo", id)
		end)
	)
	action(
		6,
		"Bring",
		false,
		onSelected(function(id)
			send("Bring", id)
		end)
	)
	action(
		7,
		"Spectate / stop",
		false,
		onSelected(function(id)
			setSpectate(if spectating == id then nil else id)
		end)
	)
	action(
		8,
		"Heal",
		false,
		onSelected(function(id)
			send("Heal", id)
		end)
	)
	action(
		9,
		"Kill",
		false,
		onSelected(function(id)
			send("Kill", id)
		end)
	)
	action(10, "Supply drop now", false, function()
		send("SupplyDrop")
	end)
	action(11, "Noclip (me)", false, function()
		send("Noclip")
	end)
	action(12, "Refresh", false, function()
		send("Refresh")
	end)

	local unbanBox = Instance.new("TextBox")
	unbanBox.LayoutOrder = 13
	unbanBox.PlaceholderText = "User id to unban"
	unbanBox.Text = ""
	unbanBox.FontFace = Theme.Fonts.Regular
	unbanBox.TextSize = 12
	unbanBox.TextColor3 = Colors.Text
	unbanBox.BackgroundColor3 = Colors.Panel
	unbanBox.Parent = buttons
	Theme.corner(unbanBox)
	action(14, "Unban", false, function()
		local id = tonumber(unbanBox.Text)
		if id then
			send("Unban", id)
		end
	end)

	-- flags + reports
	Theme.label("Flag log (live)", 14, { Position = UDim2.new(0.6, 0, 0, 44), Parent = panel })
	flagsList = scroller(panel, UDim2.new(0.6, 0, 0, 66), UDim2.new(0.4, -14, 0.5, -70))
	Theme.label("Today's reports", 14, { Position = UDim2.new(0.6, 0, 0.5, 4), Parent = panel })
	reportsList = scroller(panel, UDim2.new(0.6, 0, 0.5, 26), UDim2.new(0.4, -14, 0.5, -40))

	Remotes.event("AdminSync").OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "Players" then
			players = data
			renderPlayers()
		elseif kind == "Flags" then
			flagEntries = data
			renderFlags()
		elseif kind == "Flag" then
			table.insert(flagEntries, data)
			if gui.Enabled then
				renderFlags()
			end
		elseif kind == "Reports" then
			clear(reportsList)
			for index, report in data do
				line(
					reportsList,
					string.format(
						'%s reported %s: %s  "%s"  flags: %s',
						tostring(report.reporterName),
						tostring(report.targetName),
						tostring(report.reason),
						tostring(report.details),
						flagSummary(report.flags)
					),
					Colors.Text,
					index
				)
			end
		elseif kind == "Notice" then
			Toast.show(tostring(data))
		end
	end)

	ContextActionService:BindAction("HC_AdminPanel", function(_, state)
		if state ~= Enum.UserInputState.Begin or not player:GetAttribute("IsAdmin") then
			return Enum.ContextActionResult.Pass
		end
		open(not gui.Enabled)
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.F2)
end

return AdminController
