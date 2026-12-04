--[[
	DeathController  (docs/STYLE-GUIDE.md sections 17 + 18)
	When you die the world turns grey and the death screen fades in:
	  YOU DIED · skull · Life #N · Cause of Death · Days Survived
	  [Spawn at banner]  (counts down; only if your faction has a banner)
	  [Spawn randomly]
	After choosing: black screen "Generating Spawn Location" with a small spinner until you spawn.
	The server checks every request (SpawnService).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local spawnRemote = Remotes.event("SpawnRequest")

local DeathController = {}

local gui: ScreenGui
local deathFrame: Frame
local loadingFrame: Frame
local spinner: Frame
local lifeLabel: TextLabel
local causeLabel: TextLabel
local daysLabel: TextLabel
local bannerButton: TextButton
local grade: ColorCorrectionEffect
local bannerReadyAt: number? = nil

local function frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for key, value in props do
		(f :: any)[key] = value
	end
	return f
end

local function round(object: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = object
end

-- A simple white skull drawn from shapes.
local function skull(parent: Instance, order: number)
	local holder = frame({ LayoutOrder = order, Size = UDim2.fromOffset(110, 120), Parent = parent })
	local white = Color3.fromRGB(235, 235, 232)
	local dark = Color3.fromRGB(10, 10, 10)
	local head = frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(100, 86),
		BackgroundTransparency = 0,
		BackgroundColor3 = white,
		Parent = holder,
	})
	round(head)
	local jaw = frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(60, 44),
		BackgroundTransparency = 0,
		BackgroundColor3 = white,
		Parent = holder,
	})
	local jawCorner = Instance.new("UICorner")
	jawCorner.CornerRadius = UDim.new(0, 10)
	jawCorner.Parent = jaw
	for _, x in { 0.3, 0.7 } do
		local eye = frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 0.5),
			Size = UDim2.fromOffset(26, 28),
			BackgroundTransparency = 0,
			BackgroundColor3 = dark,
			Parent = head,
		})
		round(eye)
	end
	frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.78),
		Size = UDim2.fromOffset(10, 10),
		Rotation = 45,
		BackgroundTransparency = 0,
		BackgroundColor3 = dark,
		Parent = head,
	})
	for index = 1, 3 do
		frame({
			Position = UDim2.new(index * 0.25, -1, 0.45, 0),
			Size = UDim2.new(0, 2, 0.55, 0),
			BackgroundTransparency = 0,
			BackgroundColor3 = dark,
			Parent = jaw,
		})
	end
end

local function line(parent: Instance, order: number, size: number, color: Color3): TextLabel
	return Theme.label("", size, {
		LayoutOrder = order,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = color,
		FontFace = Theme.Fonts.Regular,
		Parent = parent,
	})
end

local function hideAll()
	deathFrame.Visible = false
	loadingFrame.Visible = false
	bannerReadyAt = nil
	TweenService:Create(grade, TweenInfo.new(0.6), { Saturation = 0, Brightness = 0 }):Play()
end

local function request(mode: string)
	deathFrame.Visible = false
	loadingFrame.Visible = true
	spawnRemote:FireServer(mode)
	-- if the server refused (e.g. banner gone), show the choices again
	task.delay(6, function()
		if loadingFrame.Visible then
			loadingFrame.Visible = false
			deathFrame.Visible = true
		end
	end)
end

local function showDeath(info: any)
	CameraController.setUiOpen(true) -- free the mouse to click
	lifeLabel.Text = "Life #" .. tostring(info.life)
	causeLabel.Text = "Cause of Death: " .. tostring(info.cause)
	daysLabel.Text = "Days Survived: " .. tostring(info.days)
	if info.bannerWait == nil then
		bannerButton.Visible = false
		bannerReadyAt = nil
	else
		bannerButton.Visible = true
		bannerReadyAt = os.clock() + info.bannerWait
	end
	deathFrame.Visible = true
	loadingFrame.Visible = false
	for _, child in deathFrame:GetDescendants() do
		if child:IsA("TextLabel") or child:IsA("TextButton") then
			child.TextTransparency = 1
			TweenService:Create(child, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
		end
	end
	TweenService:Create(grade, TweenInfo.new(1.5), { Saturation = -1, Brightness = -0.05 }):Play()
end

-- The black "Generating Spawn Location" screen (main menu PLAY GAME); it hides when you spawn.
function DeathController.showLoading()
	deathFrame.Visible = false
	loadingFrame.Visible = true
end

function DeathController.hideLoading()
	loadingFrame.Visible = false
end

function DeathController.init()
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "DeathGrade"
	grade.Parent = Lighting

	gui = Instance.new("ScreenGui")
	gui.Name = "Death"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.Parent = player:WaitForChild("PlayerGui")

	deathFrame = frame({ Size = UDim2.fromScale(1, 1), Visible = false, Parent = gui })
	local shade = frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Parent = deathFrame,
	})
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(1, 0.8),
	})
	fade.Parent = shade

	local column = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.XY,
		Parent = deathFrame,
	})
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = column

	Theme.label("YOU DIED", 54, {
		LayoutOrder = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Theme.Fonts.Bold,
		Parent = column,
	})
	skull(column, 2)
	lifeLabel = line(column, 3, 18, Colors.Text)
	causeLabel = line(column, 4, 15, Colors.TextDim)
	daysLabel = line(column, 5, 15, Colors.TextDim)
	frame({ LayoutOrder = 6, Size = UDim2.fromOffset(10, 10), Parent = column })

	bannerButton =
		Theme.button("Spawn at banner", true, { LayoutOrder = 7, Size = UDim2.fromOffset(260, 36) })
	bannerButton.Parent = column
	bannerButton.Activated:Connect(function()
		if bannerReadyAt and os.clock() >= bannerReadyAt then
			request("Banner")
		end
	end)
	local randomButton =
		Theme.button("Spawn randomly", false, { LayoutOrder = 8, Size = UDim2.fromOffset(260, 36) })
	randomButton.Parent = column
	randomButton.Activated:Connect(function()
		request("Random")
	end)

	-- "Generating Spawn Location" black screen
	loadingFrame = frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Visible = false,
		Parent = gui,
	})
	Theme.label("Generating Spawn Location", 16, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		TextColor3 = Colors.Text,
		FontFace = Theme.Fonts.Regular,
		Parent = loadingFrame,
	})
	spinner = frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 34),
		Size = UDim2.fromOffset(18, 18),
		Parent = loadingFrame,
	})
	local ring = Instance.new("UIStroke")
	ring.Color = Colors.Text
	ring.Thickness = 2
	ring.Parent = spinner
	local spinnerGradient = Instance.new("UIGradient")
	spinnerGradient.Transparency = NumberSequence.new(0, 1)
	spinnerGradient.Parent = ring
	round(spinner)

	RunService.RenderStepped:Connect(function(dt)
		if loadingFrame.Visible then
			spinner.Rotation = (spinner.Rotation + dt * 360) % 360
		end
		if deathFrame.Visible and bannerButton.Visible and bannerReadyAt then
			local left = math.ceil(bannerReadyAt - os.clock())
			bannerButton.Text = if left > 0
				then string.format("Spawn at banner  -  %ds", left)
				else "Spawn at banner"
			bannerButton.AutoButtonColor = false
			bannerButton.BackgroundTransparency = if left > 0 then 0.5 else 0
		end
	end)

	Remotes.event("DeathInfo").OnClientEvent:Connect(showDeath)
	player.CharacterAdded:Connect(function()
		hideAll()
		CameraController.setUiOpen(false)
	end)
end

return DeathController
