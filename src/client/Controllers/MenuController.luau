--[[
	MenuController  (docs/STYLE-GUIDE.md sections 16 + 17)
	The main menu. It opens when you join (you have no character until you press PLAY GAME) and from
	TAB -> MAIN MENU. Behind it the camera slowly circles the map (or looks through a part tagged
	"MenuCamera" if you place one).

	  HOME      logo, current server, PLAY GAME, your survivor, "Latest Update" (Shared/Config/GameInfo)
	  SERVERS   server browser: every live server with PvP, up time, season, players; search + filters;
	            JOIN SERVER teleports you there (the server checks it: ServerListService)
	  FACTION   your faction page (the same page as TAB -> Faction)
	  SETTINGS  the same page as TAB -> Settings
	  CREDITS

	PLAY GAME: first time -> spawns you at a random spot ("Generating Spawn Location");
	           alive -> back to the game; dead -> back to the death screen.
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local GameInfo = require(Shared.Config.GameInfo)
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local Toast = require(script.Parent.Parent.UI.Toast)
local InventoryController = require(script.Parent.InventoryController)
local DeathController = require(script.Parent.DeathController)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local YELLOW = Color3.fromRGB(226, 196, 84)
local TABS = { "Home", "Servers", "Character", "Faction", "Settings", "Credits" }
local LIST_REFRESH = 15 -- seconds between automatic server list refreshes while you look at it

local MenuController = {}

type ServerInfo = {
	jobId: string,
	name: string,
	pvp: boolean,
	started: number,
	season: string,
	players: number,
	maxPlayers: number,
	version: string,
}

local gui: ScreenGui
local content: Frame
local pages: { [string]: Frame } = {}
local tabButtons: { [string]: { button: TextButton, underline: Frame } } = {}
local currentTab = "Home"
local isOpen = false
local hiddenGuis: { ScreenGui } = {}
local borrowed: { page: GuiObject, name: string, parent: Instance?, position: UDim2, size: UDim2 }? = nil
local orbitAngle = 0

-- home
local playButton: TextButton
local survivorLabels: { [string]: TextLabel } = {}
local lives: number? = nil
local factionName: string? = nil

-- servers
local servers: { ServerInfo } = {}
local serverTime = os.time()
local selectedJobId: string? = nil
local filters = { name = "", pvp = "Any", population = "Any" }
local rowsFrame: ScrollingFrame
local serverCountLabel: TextLabel
local joinButton: TextButton
local lastListRequest = -math.huge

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

local function vlist(parent: Instance, padding: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, padding)
	layout.Parent = parent
	return layout
end

local function wrapped(text: string, size: number, order: number, color: Color3, parent: Instance): TextLabel
	return Theme.label(text, size, {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextColor3 = color,
		Parent = parent,
	})
end

local function scroller(props: { [string]: any }): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Colors.StrokeLight
	for key, value in props do
		(scroll :: any)[key] = value
	end
	return scroll
end

local function formatUptime(seconds: number): string
	seconds = math.max(0, seconds)
	return string.format("%02dh%02dm", seconds // 3600, (seconds % 3600) // 60)
end

local function isAlive(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

---------------------------------------------------------------------------------------------------
-- HOME
---------------------------------------------------------------------------------------------------

local function refreshSurvivor()
	survivorLabels.Life.Text = if lives then string.format("Lives lived: %d", lives) else "Lives lived: -"
	survivorLabels.Faction.Text = "Faction: " .. (factionName or "None")
	survivorLabels.Season.Text = "Season: " .. tostring(Workspace:GetAttribute("Season") or "-")
	survivorLabels.PvP.Text = "PvP: " .. (if GameConfig.PvPEnabled then "Enabled" else "Disabled")
	playButton.Text = if isAlive() then "RESUME  >" else "PLAY GAME  >"
end

local function buildHome(page: Frame)
	local left =
		frame({ Position = UDim2.fromOffset(56, 18), Size = UDim2.new(0, 380, 1, -36), Parent = page })
	vlist(left, 6)
	Theme.label(GameInfo.TitleTop, 84, { LayoutOrder = 1, FontFace = Theme.Fonts.Bold, Parent = left })
	Theme.label(GameInfo.TitleBottom, 70, {
		LayoutOrder = 2,
		FontFace = Theme.Fonts.Bold,
		TextColor3 = Colors.AccentBright,
		Parent = left,
	})
	frame({ LayoutOrder = 3, Size = UDim2.fromOffset(10, 26), Parent = left })
	Theme.label("CURRENT SERVER:", 16, { LayoutOrder = 4, TextColor3 = Colors.TextDim, Parent = left })
	Theme.label("Server: " .. GameInfo.serverName(game.JobId), 20, { LayoutOrder = 5, Parent = left })
	frame({
		LayoutOrder = 6,
		Size = UDim2.new(0, 320, 0, 1),
		BackgroundTransparency = 0.4,
		BackgroundColor3 = Colors.Stroke,
		Parent = left,
	})
	frame({ LayoutOrder = 7, Size = UDim2.fromOffset(10, 8), Parent = left })
	playButton = Theme.button(
		"PLAY GAME  >",
		true,
		{ LayoutOrder = 8, Size = UDim2.fromOffset(320, 64), Parent = left }
	)
	playButton.TextSize = 28
	playButton.Activated:Connect(function()
		MenuController.play()
	end)
	frame({ LayoutOrder = 9, Size = UDim2.fromOffset(10, 22), Parent = left })
	Theme.label("YOUR SURVIVOR", 24, { LayoutOrder = 10, FontFace = Theme.Fonts.Bold, Parent = left })
	local card = Theme.panel({ LayoutOrder = 11, Size = UDim2.fromOffset(320, 112), Parent = left })
	local cardList =
		frame({ Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 1, -24), Parent = card })
	vlist(cardList, 6)
	for index, key in { "Life", "Faction", "Season", "PvP" } do
		survivorLabels[key] = Theme.label("", 14, {
			LayoutOrder = index,
			TextColor3 = if index == 1 then Colors.Text else Colors.TextDim,
			Parent = cardList,
		})
	end

	-- Latest Update (changelog)
	local updates = Theme.panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -40, 0, 18),
		Size = UDim2.new(0, 340, 1, -40),
		Parent = page,
	})
	Theme.label(
		"Latest Update",
		26,
		{ Position = UDim2.fromOffset(16, 14), FontFace = Theme.Fonts.Bold, Parent = updates }
	)
	local list =
		scroller({ Position = UDim2.fromOffset(16, 54), Size = UDim2.new(1, -24, 1, -66), Parent = updates })
	vlist(list, 3)
	local order = 0
	local function add(text: string, size: number, color: Color3)
		order += 1
		wrapped(text, size, order, color, list)
	end
	for index, entry in GameInfo.Changelog do
		if index > 1 then
			order += 1
			frame({ LayoutOrder = order, Size = UDim2.fromOffset(10, 12), Parent = list })
		end
		add(string.format("Build %s (%s)", entry.version, entry.date), 12, Colors.Warn)
		add(entry.title, 15, YELLOW)
		for _, item in entry.items do
			add("- " .. item, 12, Colors.TextDim)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- SERVERS
---------------------------------------------------------------------------------------------------

local COLUMNS = {
	{ title = "Server", width = 0.42 },
	{ title = "PvP", width = 0.13 },
	{ title = "Up Time", width = 0.15 },
	{ title = "Season", width = 0.15 },
	{ title = "Players", width = 0.15 },
}

local function cells(parent: GuiObject, texts: { string }, colors: { Color3 }, size: number)
	local x = 0
	for index, column in COLUMNS do
		Theme.label(texts[index], size, {
			Position = UDim2.new(x, if index == 1 then 14 else 0, 0, 0),
			Size = UDim2.new(column.width, if index == 1 then -14 else 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.None,
			TextXAlignment = if index == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
			TextColor3 = colors[index] or Colors.Text,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = parent,
		})
		x += column.width
	end
end

local function passesFilters(info: ServerInfo): boolean
	if
		filters.name ~= "" and not string.find(string.lower(info.name), string.lower(filters.name), 1, true)
	then
		return false
	end
	if filters.pvp == "Enabled" and not info.pvp or filters.pvp == "Disabled" and info.pvp then
		return false
	end
	if filters.population == "Not full" and info.players >= info.maxPlayers then
		return false
	end
	if filters.population == "Has players" and info.players == 0 then
		return false
	end
	return true
end

local function refreshJoinButton()
	local joiningOther = selectedJobId ~= nil and selectedJobId ~= game.JobId
	joinButton.Text = if joiningOther then "JOIN SERVER" elseif isAlive() then "RESUME" else "PLAY"
end

local function renderServers()
	for _, child in rowsFrame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local shown = 0
	for index, info in servers do
		if not passesFilters(info) then
			continue
		end
		shown += 1
		local here = info.jobId == game.JobId
		local row = Theme.button("", false, {
			LayoutOrder = index,
			Size = UDim2.new(1, -6, 0, 40),
			Parent = rowsFrame,
		})
		Theme.setSelected(row, info.jobId == selectedJobId)
		local fill = info.players / math.max(1, info.maxPlayers)
		cells(row, {
			info.name .. (if here then "  (you are here)" else ""),
			if info.pvp then "Enabled" else "Disabled",
			formatUptime(serverTime - info.started),
			info.season,
			string.format("%d/%d", info.players, info.maxPlayers),
		}, {
			if here then YELLOW else Colors.Text,
			if info.pvp then Colors.Warn else Colors.Good,
			Colors.Text,
			Colors.Text,
			if fill >= 0.66 then Colors.Warn elseif fill >= 0.5 then YELLOW else Colors.Text,
		}, 14)
		Theme.label("Build " .. info.version, 9, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(COLUMNS[1].width, -6, 0, 3),
			TextColor3 = Colors.TextDim,
			Parent = row,
		})
		row.Activated:Connect(function()
			selectedJobId = info.jobId
			renderServers()
			refreshJoinButton()
		end)
	end
	serverCountLabel.Text = string.format("%d servers  (%d shown)", #servers, shown)
	refreshJoinButton()
end

local function requestList()
	if os.clock() - lastListRequest < 2 then
		return -- the server allows a few requests at a time; mashing REFRESH does nothing
	end
	lastListRequest = os.clock()
	Remotes.event("ServerAction"):FireServer("List")
end

local function cycler(
	title: string,
	options: { string },
	order: number,
	parent: Instance,
	onChange: (string) -> ()
)
	Theme.label(title, 12, { LayoutOrder = order, TextColor3 = Colors.TextDim, Parent = parent })
	local index = 1
	local button = Theme.button("<  " .. options[1] .. "  >", false, {
		LayoutOrder = order + 1,
		Size = UDim2.new(1, 0, 0, 30),
		Parent = parent,
	})
	button.TextSize = 13
	button.Activated:Connect(function()
		index = index % #options + 1
		button.Text = "<  " .. options[index] .. "  >"
		onChange(options[index])
	end)
end

local function buildServers(page: Frame)
	Theme.label("OFFICIAL", 16, { Position = UDim2.fromOffset(40, 14), Parent = page })
	frame({
		Position = UDim2.fromOffset(40, 36),
		Size = UDim2.fromOffset(84, 2),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.AccentBright,
		Parent = page,
	})
	Theme.label(
		"Server Browser",
		34,
		{ Position = UDim2.fromOffset(150, 4), FontFace = Theme.Fonts.Bold, Parent = page }
	)

	local tablePanel = Theme.panel({
		Position = UDim2.fromOffset(40, 56),
		Size = UDim2.new(1, -440, 1, -76),
		Parent = page,
	})
	local headerRow = frame({
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Accent,
		Parent = tablePanel,
	})
	local titles, colors = {}, {}
	for index, column in COLUMNS do
		titles[index] = column.title
		colors[index] = Colors.Text
	end
	cells(headerRow, titles, colors, 13)
	rowsFrame =
		scroller({ Position = UDim2.fromOffset(4, 40), Size = UDim2.new(1, -8, 1, -44), Parent = tablePanel })
	vlist(rowsFrame, 4)

	-- search / filters
	local side = Theme.panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -40, 0, 56),
		Size = UDim2.new(0, 340, 1, -170),
		Parent = page,
	})
	Theme.label(
		"Search",
		20,
		{ Position = UDim2.fromOffset(14, 10), FontFace = Theme.Fonts.Bold, Parent = side }
	)
	local controls =
		frame({ Position = UDim2.fromOffset(14, 44), Size = UDim2.new(1, -28, 1, -54), Parent = side })
	vlist(controls, 6)
	Theme.label("Name", 12, { LayoutOrder = 1, TextColor3 = Colors.TextDim, Parent = controls })
	local nameBox = Instance.new("TextBox")
	nameBox.LayoutOrder = 2
	nameBox.Size = UDim2.new(1, 0, 0, 30)
	nameBox.BackgroundColor3 = Colors.Panel
	nameBox.BackgroundTransparency = 0.2
	nameBox.BorderSizePixel = 0
	nameBox.ClearTextOnFocus = false
	nameBox.FontFace = Theme.Fonts.Regular
	nameBox.TextSize = 14
	nameBox.TextColor3 = Colors.Text
	nameBox.PlaceholderText = "Type here"
	nameBox.PlaceholderColor3 = Colors.TextDim
	nameBox.Text = ""
	nameBox.Parent = controls
	Theme.stroke(nameBox)
	nameBox:GetPropertyChangedSignal("Text"):Connect(function()
		filters.name = string.sub(nameBox.Text, 1, 30)
		renderServers()
	end)
	cycler("PvP", { "Any", "Enabled", "Disabled" }, 3, controls, function(value)
		filters.pvp = value
		renderServers()
	end)
	cycler("Population", { "Any", "Not full", "Has players" }, 5, controls, function(value)
		filters.population = value
		renderServers()
	end)
	frame({ LayoutOrder = 7, Size = UDim2.fromOffset(10, 6), Parent = controls })
	local refresh =
		Theme.button("REFRESH", false, { LayoutOrder = 8, Size = UDim2.new(1, 0, 0, 30), Parent = controls })
	refresh.Activated:Connect(requestList)
	serverCountLabel =
		Theme.label("", 12, { LayoutOrder = 9, TextColor3 = Colors.TextDim, Parent = controls })
	if RunService:IsStudio() then
		wrapped(
			"Studio only shows this server. The list fills up in the published game.",
			11,
			10,
			Colors.TextDim,
			controls
		)
	end

	joinButton = Theme.button("PLAY", true, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -40, 1, -20),
		Size = UDim2.fromOffset(340, 64),
		Parent = page,
	})
	joinButton.TextSize = 28
	joinButton.Activated:Connect(function()
		if selectedJobId and selectedJobId ~= game.JobId then
			Remotes.event("ServerAction"):FireServer("Join", selectedJobId)
		else
			MenuController.play()
		end
	end)
end

---------------------------------------------------------------------------------------------------
-- CREDITS
---------------------------------------------------------------------------------------------------

local function buildCredits(page: Frame)
	local column = frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.06),
		Size = UDim2.new(0, 520, 1, -40),
		Parent = page,
	})
	local layout = vlist(column, 6)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local order = 0
	for _, section in GameInfo.Credits do
		order += 1
		Theme.label(section[1], 22, {
			LayoutOrder = order,
			FontFace = Theme.Fonts.Bold,
			TextColor3 = Colors.AccentBright,
			Parent = column,
		})
		for _, line in section[2] do
			order += 1
			Theme.label(line, 15, { LayoutOrder = order, TextColor3 = Colors.Text, Parent = column })
		end
		order += 1
		frame({ LayoutOrder = order, Size = UDim2.fromOffset(10, 18), Parent = column })
	end
	order += 1
	Theme.label(
		"Build " .. GameInfo.Version,
		12,
		{ LayoutOrder = order, TextColor3 = Colors.TextDim, Parent = column }
	)
end

---------------------------------------------------------------------------------------------------
-- tabs, borrowing pages from the TAB screen
---------------------------------------------------------------------------------------------------

local function returnBorrowed()
	local current = borrowed
	if not current then
		return
	end
	borrowed = nil
	current.page.Parent = current.parent
	current.page.Position = current.position
	current.page.Size = current.size
	current.page.Visible = InventoryController.isOpen() and InventoryController.currentPage() == current.name
end

local function borrow(name: string)
	local page = InventoryController.getPage(name)
	if not page then
		return
	end
	borrowed = { page = page, name = name, parent = page.Parent, position = page.Position, size = page.Size }
	page.Parent = content
	page.Position = UDim2.fromOffset(40, 16)
	page.Size = UDim2.new(1, -80, 1, -40)
	page.Visible = true
end

local function showTab(name: string)
	currentTab = name
	returnBorrowed()
	for pageName, page in pages do
		page.Visible = pageName == name
	end
	if name == "Faction" or name == "Settings" then
		borrow(name)
	elseif name == "Character" then
		borrow("Character")
	elseif name == "Servers" then
		requestList()
	elseif name == "Home" then
		refreshSurvivor()
	end
	for tabName, tab in tabButtons do
		local active = tabName == name
		tab.underline.Visible = active
		tab.button.TextColor3 = if active then Colors.Text else Colors.TextDim
	end
end

---------------------------------------------------------------------------------------------------
-- open / close
---------------------------------------------------------------------------------------------------

local BLOCKED_KEYS: { Enum.KeyCode | Enum.UserInputType } = {
	Enum.KeyCode.Tab,
	Enum.KeyCode.ButtonSelect,
	Enum.KeyCode.G,
	Enum.KeyCode.W,
	Enum.KeyCode.A,
	Enum.KeyCode.S,
	Enum.KeyCode.D,
	Enum.KeyCode.Space,
	Enum.KeyCode.LeftShift,
	Enum.KeyCode.LeftControl,
	Enum.KeyCode.C,
	Enum.KeyCode.F,
	Enum.KeyCode.R,
	Enum.KeyCode.V,
	Enum.KeyCode.X,
	Enum.KeyCode.Z,
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Thumbstick1,
	Enum.KeyCode.ButtonX,
	Enum.KeyCode.ButtonY,
	Enum.KeyCode.ButtonL1,
	Enum.KeyCode.ButtonR1,
	Enum.KeyCode.ButtonL2,
	Enum.KeyCode.ButtonR2,
	Enum.KeyCode.ButtonL3,
	Enum.KeyCode.ButtonR3,
	Enum.KeyCode.DPadUp,
	Enum.KeyCode.DPadDown,
	Enum.KeyCode.M,
	Enum.UserInputType.MouseButton1,
	Enum.UserInputType.MouseButton2,
}

local function setInputBlocked(blocked: boolean)
	if blocked then
		-- the game's own keys do nothing while the menu is open (the menu's buttons still work)
		ContextActionService:BindActionAtPriority("HC_MenuBlock", function()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 100, table.unpack(BLOCKED_KEYS))
	else
		ContextActionService:UnbindAction("HC_MenuBlock")
	end
end

local function setOtherGuisHidden(hidden: boolean)
	if hidden then
		for _, other in player:WaitForChild("PlayerGui"):GetChildren() do
			if other:IsA("ScreenGui") and other ~= gui and other.Name ~= "Toast" and other.Enabled then
				other.Enabled = false
				table.insert(hiddenGuis, other)
			end
		end
	else
		for _, other in hiddenGuis do
			if other.Parent then
				other.Enabled = true
			end
		end
		table.clear(hiddenGuis)
	end
end

function MenuController.isOpen(): boolean
	return isOpen
end

function MenuController.open()
	if isOpen then
		return
	end
	InventoryController.close()
	isOpen = true
	setOtherGuisHidden(true)
	gui.Enabled = true
	CameraController.setUiOpen(true)
	setInputBlocked(true)
	showTab("Home")
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = playButton
	end
end

function MenuController.close()
	if not isOpen then
		return
	end
	isOpen = false
	returnBorrowed()
	gui.Enabled = false
	GuiService.SelectedObject = nil
	setInputBlocked(false)
	setOtherGuisHidden(false)

	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	if isAlive() then
		CameraController.setUiOpen(false)
	end
end

function MenuController.play()
	if player.Character then
		MenuController.close() -- alive: back to the game; dead: the death screen is still there
		return
	end
	MenuController.close()
	DeathController.showLoading()
	Remotes.event("SpawnRequest"):FireServer("Play")
	task.delay(10, function()
		if not player.Character then
			DeathController.hideLoading()
			MenuController.open()
			Toast.show("Couldn't spawn. Press PLAY GAME again.")
		end
	end)
end

local function updateCamera(dt: number)
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local marker = CollectionService:GetTagged("MenuCamera")[1]
	if marker and marker:IsA("BasePart") then
		local sway = math.sin(os.clock() * 0.25) * math.rad(2)
		camera.CFrame = marker.CFrame * CFrame.Angles(0, sway, 0)
	else
		orbitAngle += dt * 0.035
		local center = Vector3.new(0, 4, 0)
		local eye = center + Vector3.new(math.cos(orbitAngle) * 70, 26, math.sin(orbitAngle) * 70)
		camera.CFrame = CFrame.lookAt(eye, center)
	end
end

---------------------------------------------------------------------------------------------------
-- init
---------------------------------------------------------------------------------------------------

function MenuController.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "MainMenu"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- darken the left side (like a vignette) so the text reads well over the 3D view
	local shade = frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Active = true, -- clicks on the background don't reach the game
		Parent = gui,
	})
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.45, 0.55),
		NumberSequenceKeypoint.new(0.75, 0.75),
		NumberSequenceKeypoint.new(1, 0.45),
	})
	gradient.Parent = shade

	-- top tab bar
	local bar = frame({
		Size = UDim2.new(1, 0, 0, 58),
		BackgroundTransparency = 0.25,
		BackgroundColor3 = Color3.fromRGB(8, 8, 8),
		Parent = gui,
	})
	Theme.stroke(bar)
	local tabRow = frame({ Size = UDim2.fromScale(1, 1), Parent = bar })
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Padding = UDim.new(0, 56)
	tabLayout.Parent = tabRow
	for index, name in TABS do
		local button = Instance.new("TextButton")
		button.Name = name
		button.LayoutOrder = index
		button.AutoButtonColor = false
		button.BackgroundTransparency = 1
		button.AutomaticSize = Enum.AutomaticSize.XY
		button.Size = UDim2.new()
		button.Text = string.upper(name)
		button.TextSize = 20
		button.FontFace = Theme.Fonts.Bold
		button.TextColor3 = Colors.TextDim
		button.Parent = tabRow
		local underline = frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 10),
			Size = UDim2.new(1, 0, 0, 3),
			BackgroundTransparency = 0,
			BackgroundColor3 = Colors.AccentBright,
			Visible = false,
			Parent = button,
		})
		tabButtons[name] = { button = button, underline = underline }
		button.Activated:Connect(function()
			showTab(name)
		end)
	end

	content = frame({ Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 1, -70), Parent = gui })
	for _, name in { "Home", "Servers", "Credits" } do
		pages[name] = frame({ Name = name, Size = UDim2.fromScale(1, 1), Visible = false, Parent = content })
	end
	buildHome(pages.Home)
	buildServers(pages.Servers)
	buildCredits(pages.Credits)

	-- data from the server
	Remotes.event("MenuSync").OnClientEvent:Connect(function(kind: string, data: any, time: any)
		if kind == "Servers" and type(data) == "table" then
			servers = data
			serverTime = if type(time) == "number" then time else os.time()
			if selectedJobId then
				local stillThere = false
				for _, info in servers do
					stillThere = stillThere or info.jobId == selectedJobId
				end
				if not stillThere then
					selectedJobId = nil
				end
			end
			renderServers()
		elseif kind == "Profile" and type(data) == "table" then
			lives = tonumber(data.lives)
			if isOpen and currentTab == "Home" then
				refreshSurvivor()
			end
		end
	end)
	Remotes.event("DeathInfo").OnClientEvent:Connect(function(info: any)
		lives = tonumber(info.life) or lives
	end)
	Remotes.event("FactionSync").OnClientEvent:Connect(function(view: any)
		factionName = if type(view) == "table" and view.faction then tostring(view.faction.name) else nil
		if isOpen and currentTab == "Home" then
			refreshSurvivor()
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		if not isOpen then
			return
		end
		updateCamera(dt)
		if currentTab == "Servers" and os.clock() - lastListRequest > LIST_REFRESH then
			requestList()
		end
	end)

	InventoryController.setTabAction("Main Menu", MenuController.open)

	-- you join with no character: start in the menu
	if not player.Character then
		MenuController.open()
	end
end

return MenuController
