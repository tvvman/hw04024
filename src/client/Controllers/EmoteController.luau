--[[
	EmoteController  ([ALT] Emotes)
	Press Left Alt to open a small list in the middle of the screen: Wave, Salute, Point, Hands Up, Sit, Shrug. Click one. Moving, jumping or picking up a weapon
	stops it. The pose itself is drawn by PoseAnimator from the character attribute "Emote".
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer

local EMOTES = {
	{ "Wave", "Wave" },
	{ "Salute", "Salute" },
	{ "Point", "Point" },
	{ "HandsUp", "Hands Up" },
	{ "Sit", "Sit" },
	{ "Shrug", "Shrug" },
}

local EmoteController = {}

local panel: Frame
local open = false
local startedAt = 0

local function setOpen(value: boolean)
	open = value
	panel.Visible = value
	CameraController.setUiOpen(value)
end

local function play(name: string)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:UnequipTools() -- hands free (the server does it too)
	end
	startedAt = os.clock()
	Remotes.event("Emote"):FireServer(name)
	setOpen(false)
end

function EmoteController.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Emotes"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.Parent = player:WaitForChild("PlayerGui")
	panel = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(360, 180),
		Visible = false,
		Parent = gui,
	})
	Theme.label(
		"EMOTES",
		14,
		{ Position = UDim2.fromOffset(12, 8), FontFace = Theme.Fonts.Bold, Parent = panel }
	)
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromOffset(12, 36)
	grid.Size = UDim2.new(1, -24, 1, -48)
	grid.Parent = panel
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(106, 56)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	for index, emote in EMOTES do
		local button = Theme.button(emote[2], false, { LayoutOrder = index, Parent = grid })
		button.Activated:Connect(function()
			play(emote[1])
		end)
	end

	ContextActionService:BindAction("HC_Emotes", function(_, state)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		setOpen(not open)
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.LeftAlt)

	-- moving / jumping / holding a tool ends the emote
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (character and humanoid and character:GetAttribute("Emote")) then
			return
		end
		if os.clock() - startedAt < 0.6 then
			return -- give the server a moment (it puts the weapon away first)
		end
		if
			humanoid.MoveDirection.Magnitude > 0.1
			or humanoid.Jump
			or character:FindFirstChildOfClass("Tool")
		then
			Remotes.event("Emote"):FireServer("")
			character:SetAttribute("Emote", nil) -- right away on my screen
		end
	end)
end

return EmoteController
