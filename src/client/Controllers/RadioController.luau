--[[
	RadioController  (T)
	Press T (or D-pad Right) to open the radio box bottom left, type, Enter to send, Esc to cancel.
	You need a Hand Radio in your inventory (the server checks). Incoming radio messages appear above
	the box as "[Faction] Name: text" and fade out after a while.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local SHOW_SECONDS = 12

local RadioController = {}

local box: TextBox
local log: Frame
local order = 0

local function addLine(text: string)
	order += 1
	local line = Theme.label(text, 13, {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextStrokeTransparency = 0.4,
		Parent = log,
	})
	task.delay(SHOW_SECONDS, function()
		TweenService:Create(line, TweenInfo.new(1.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
			:Play()
		task.wait(1.6)
		line:Destroy()
	end)
	local lines = {}
	for _, child in log:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(lines, child)
		end
	end
	if #lines > 6 then
		table.sort(lines, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		lines[1]:Destroy()
	end
end

function RadioController.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Radio"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	log = Instance.new("Frame")
	log.BackgroundTransparency = 1
	log.AnchorPoint = Vector2.new(0, 1)
	log.Position = UDim2.new(0, 14, 1, -150)
	log.Size = UDim2.fromOffset(380, 160)
	log.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Parent = log

	box = Instance.new("TextBox")
	box.AnchorPoint = Vector2.new(0, 1)
	box.Position = UDim2.new(0, 14, 1, -120)
	box.Size = UDim2.fromOffset(380, 26)
	box.BackgroundColor3 = Colors.Panel
	box.BackgroundTransparency = 0.2
	box.TextColor3 = Colors.Text
	box.PlaceholderText = "[T] Radio: type and press Enter (needs a Hand Radio)"
	box.PlaceholderColor3 = Colors.TextDim
	box.FontFace = Theme.Fonts.Regular
	box.TextSize = 13
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.ClearTextOnFocus = true
	box.Text = ""
	box.Visible = false
	box.Parent = gui
	Theme.corner(box)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.Parent = box

	box.FocusLost:Connect(function(enter)
		if enter and box.Text ~= "" then
			Remotes.event("RadioSend"):FireServer(box.Text)
		end
		box.Text = ""
		box.Visible = false
	end)

	ContextActionService:BindAction("HC_Radio", function(_, state)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		box.Visible = true
		task.defer(function()
			box:CaptureFocus()
		end)
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.T, Enum.KeyCode.DPadRight)

	Remotes.event("RadioMessage").OnClientEvent:Connect(function(from: string, text: string, channel: string)
		addLine(string.format("[%s] %s: %s", channel, from, text))
	end)
end

return RadioController
