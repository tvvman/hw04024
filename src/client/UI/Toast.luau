--[[
	Toast
	A short message at the top of the screen, above every menu ("Report sent", "That server is full").
	Toast.show(text). Messages from the server arrive as MenuSync ("Notice", text).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Theme)

local Toast = {}

local gui: ScreenGui? = nil
local label: TextLabel
local border: UIStroke
local token = 0

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "Toast"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 200
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	label = Theme.label("", 15, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 74),
		BackgroundTransparency = 0.15,
		BackgroundColor3 = Theme.Colors.Panel,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = screen,
	})
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.Parent = label
	border = Theme.stroke(label, Theme.Colors.StrokeLight)
	gui = screen
end

function Toast.show(text: string, seconds: number?)
	if not gui then
		build()
	end
	token += 1
	local mine = token
	label.Text = text
	label.TextTransparency = 0
	label.BackgroundTransparency = 0.15
	border.Transparency = 0
	label.Visible = true
	task.delay(seconds or 3, function()
		if token == mine then
			TweenService
				:Create(label, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
				:Play()
			TweenService:Create(border, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		end
	end)
end

Remotes.event("MenuSync").OnClientEvent:Connect(function(kind: string, text: any)
	if kind == "Notice" and type(text) == "string" then
		Toast.show(text)
	end
end)

return Toast
