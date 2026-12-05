--[[
	NightVisionController  (Y)
	Wearing Night Vision Goggles (Equipment > NVG slot) lets you press Y (or D-pad Left) to see in the
	dark: the screen goes bright green with grain at the edges. Visual only, on your screen.
	Also: with empty hands, left click punches (MeleeService "fists").
]]

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local Toast = require(script.Parent.Parent.UI.Toast)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer

local NightVisionController = {}

local on = false
local grade: ColorCorrectionEffect
local hint: TextLabel
local savedExposure = 0
local lastPunch = 0

local function set(value: boolean)
	on = value
	grade.Enabled = value
	if value then
		savedExposure = Lighting.ExposureCompensation
		Lighting.ExposureCompensation = savedExposure + 2.2
	else
		Lighting.ExposureCompensation = savedExposure
	end
end

function NightVisionController.init()
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "NightVision"
	grade.TintColor = Color3.fromRGB(120, 255, 140)
	grade.Brightness = 0.12
	grade.Contrast = 0.25
	grade.Saturation = -0.6
	grade.Enabled = false
	grade.Parent = Lighting

	local gui = Instance.new("ScreenGui")
	gui.Name = "NightVisionHint"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	hint = Theme.label("[Y] Toggle NVGs", 13, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -180),
		TextStrokeTransparency = 0.5,
		Visible = false,
		Parent = gui,
	})
	local function refresh()
		local has = player:GetAttribute("HasNVG") == true
		hint.Visible = has
		if not has and on then
			set(false)
		end
	end
	player:GetAttributeChangedSignal("HasNVG"):Connect(refresh)
	refresh()

	ContextActionService:BindAction("HC_NightVision", function(_, state)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if player:GetAttribute("HasNVG") ~= true then
			Toast.show("You need Night Vision Goggles on (Equipment > NVG)")
			return Enum.ContextActionResult.Sink
		end
		set(not on)
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Y, Enum.KeyCode.DPadLeft)

	-- fists: left click with nothing in your hands
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local character = player.Character
		if not character or character:FindFirstChildOfClass("Tool") or CameraController.isUiOpen() then
			return
		end
		if os.clock() - lastPunch < 0.5 then
			return
		end
		lastPunch = os.clock()
		Remotes.event("MeleeSwing"):FireServer(Workspace.CurrentCamera.CFrame.LookVector)
	end)
	player.CharacterAdded:Connect(function()
		if on then
			set(false)
		end
	end)
end

return NightVisionController
