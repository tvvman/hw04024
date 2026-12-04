--[[
	PromptController  (docs/STYLE-GUIDE.md section 7: interaction prompts)
	Draws every "Custom" style ProximityPrompt as a small dark pill next to the object:
	  [F] Search · Wooden Crate      [F] Pick up · 9mm Rounds (24)
	The server creates the prompts (LootService) and decides what happens when they're used.
]]

local ProximityPromptService = game:GetService("ProximityPromptService")
local Players = game:GetService("Players")

local Theme = require(script.Parent.Parent.UI.Theme)

local player = Players.LocalPlayer
local Colors = Theme.Colors

local PromptController = {}

local shown: { [ProximityPrompt]: BillboardGui } = {}

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		return (prompt.GamepadKeyCode.Name:gsub("^Button", ""))
	end
	return prompt.KeyboardKeyCode.Name
end

local function build(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Prompt"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(240, 30)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.2, 0)
	gui.Adornee = prompt.Parent :: any
	gui.ResetOnSpawn = false

	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, 26)
	pill.BackgroundColor3 = Colors.Panel
	pill.BackgroundTransparency = 0.25
	pill.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill
	Theme.stroke(pill)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 5)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = pill
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.Padding = UDim.new(0, 7)
	row.Parent = pill

	local key = Theme.label(keyText(prompt, inputType), 11, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(18, 18),
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0.1,
		BackgroundColor3 = Colors.PanelLight,
		LayoutOrder = 1,
		Parent = pill,
	})
	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(1, 0)
	keyCorner.Parent = key
	local keyPadding = Instance.new("UIPadding")
	keyPadding.PaddingLeft = UDim.new(0, 5)
	keyPadding.PaddingRight = UDim.new(0, 5)
	keyPadding.Parent = key
	Theme.stroke(key, Colors.StrokeLight)

	local text = if prompt.ObjectText ~= ""
		then prompt.ActionText .. "  ·  " .. prompt.ObjectText
		else prompt.ActionText
	local label = Theme.label(text, 12, { LayoutOrder = 2, FontFace = Theme.Fonts.Regular, Parent = pill })
	label.Name = "Text"

	prompt:GetPropertyChangedSignal("ObjectText"):Connect(function()
		label.Text = if prompt.ObjectText ~= ""
			then prompt.ActionText .. "  ·  " .. prompt.ObjectText
			else prompt.ActionText
	end)
	-- hold-to-use prompts: the key box lights up while the key is held
	prompt.PromptButtonHoldBegan:Connect(function()
		key.BackgroundColor3 = Colors.Text
		key.TextColor3 = Colors.Panel
	end)
	prompt.PromptButtonHoldEnded:Connect(function()
		key.BackgroundColor3 = Colors.PanelLight
		key.TextColor3 = Colors.Text
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

function PromptController.init()
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		if shown[prompt] then
			shown[prompt]:Destroy()
		end
		shown[prompt] = build(prompt, inputType)
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		local gui = shown[prompt]
		shown[prompt] = nil
		if gui then
			gui:Destroy()
		end
	end)
end

return PromptController
