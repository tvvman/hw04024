--[[
	Theme
	One look for every piece of UI in the game: dark, gritty, military.
	  - sharp corners (no UICorner, ever)
	  - near-black see-through panels with a thin 1px grey border
	  - small UPPERCASE condensed text
	  - dark red for important / primary things
	  - key prompts drawn as a small bordered box with the key inside: [R] RELOAD
	Build new menus with these helpers so the whole game stays consistent.
]]

local Theme = {}

Theme.Colors = {
	Panel = Color3.fromRGB(12, 12, 12),
	PanelLight = Color3.fromRGB(28, 28, 28),
	Stroke = Color3.fromRGB(62, 62, 62),
	StrokeLight = Color3.fromRGB(150, 150, 145),
	Text = Color3.fromRGB(222, 220, 214),
	TextDim = Color3.fromRGB(135, 133, 128),
	Accent = Color3.fromRGB(140, 22, 22),
	AccentBright = Color3.fromRGB(196, 38, 38),
	Warn = Color3.fromRGB(214, 140, 52),
	Good = Color3.fromRGB(116, 186, 98),
}

Theme.PanelTransparency = 0.3

Theme.Fonts = {
	Bold = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold),
	Regular = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium),
}

local function apply(instance: Instance, props: { [string]: any }?)
	if props then
		for key, value in props do
			(instance :: any)[key] = value
		end
	end
end

function Theme.stroke(parent: GuiObject, color: Color3?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color or Theme.Colors.Stroke
	stroke.Thickness = thickness or 1
	stroke.Parent = parent
	return stroke
end

function Theme.panel(props: { [string]: any }?): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Theme.Colors.Panel
	frame.BackgroundTransparency = Theme.PanelTransparency
	frame.BorderSizePixel = 0
	Theme.stroke(frame)
	apply(frame, props)
	return frame
end

function Theme.label(text: string, size: number, props: { [string]: any }?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.FontFace = Theme.Fonts.Bold
	label.TextSize = size
	label.TextColor3 = Theme.Colors.Text
	label.Text = string.upper(text)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.Size = UDim2.new()
	apply(label, props)
	return label
end

-- [R] RELOAD : a small square key box followed by the action name.
function Theme.keyHint(key: string, action: string): (Frame, TextLabel, TextLabel)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.Size = UDim2.new()

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = row

	local keyLabel = Theme.label(key, 11, {
		Name = "Key",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(16, 16),
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0.2,
		BackgroundColor3 = Theme.Colors.Panel,
	})
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 4)
	padding.Parent = keyLabel
	Theme.stroke(keyLabel, Theme.Colors.StrokeLight)
	keyLabel.Parent = row

	local actionLabel = Theme.label(action, 12, { Name = "Action", FontFace = Theme.Fonts.Regular })
	actionLabel.Parent = row

	return row, keyLabel, actionLabel
end

-- Buttons: primary = dark red bar (like a JOIN button), secondary = dark panel. Flat, sharp, thin border.
function Theme.button(text: string, primary: boolean?, props: { [string]: any }?): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BorderSizePixel = 0
	button.FontFace = Theme.Fonts.Bold
	button.TextSize = 14
	button.Text = string.upper(text)
	button.TextColor3 = Theme.Colors.Text
	button.Size = UDim2.fromOffset(140, 32)

	local base = if primary then Theme.Colors.Accent else Theme.Colors.Panel
	local hover = if primary then Theme.Colors.AccentBright else Theme.Colors.PanelLight
	button.BackgroundColor3 = base
	button.BackgroundTransparency = if primary then 0 else Theme.PanelTransparency
	Theme.stroke(button, if primary then Color3.fromRGB(90, 14, 14) else Theme.Colors.Stroke)

	if primary then
		-- subtle top-to-bottom shading, like worn metal
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
		gradient.Parent = button
	end

	button.MouseEnter:Connect(function()
		button.BackgroundColor3 = hover
	end)
	button.MouseLeave:Connect(function()
		button.BackgroundColor3 = base
	end)

	apply(button, props)
	return button
end

return Theme
