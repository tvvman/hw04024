--[[
	ScopeOverlay  (docs/STYLE-GUIDE.md section 31)
	Aiming with a strong optic (a gun whose AimFov is SCOPE_FOV or less, e.g. the 4x Scope or a sniper's
	built-in scope) shows the full-screen scope instead of the gun:
	  - black around a round lens with a dark ring, a duplex reticle (thick outer bars, thin centre)
	  - "Sensitivity: 0.25" (the mouse slows down with the zoom so aiming stays steady)
	  - "[LCTRL / B] Hold Breath": the view drifts slowly (breathing); hold the key to steady it for
	    BREATH_SECONDS, then it shakes a bit more until you've got your breath back
	Visual only. The sway moves the camera, so your bullets go where the reticle is.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Parent.UI.Theme)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer
local SCOPE_FOV = 30
local NORMAL_FOV = 70
local BREATH_SECONDS = 4
local RECOVER_SECONDS = 3

local ScopeOverlay = {}

local gui: ScreenGui
local sensitivityLabel: TextLabel
local scoped = false
local holding = false
local breath = BREATH_SECONDS
local swayTime = 0
local lastPitch, lastYaw = 0, 0
local savedSensitivity = 1

local function bar(parent: Instance, props: { [string]: any })
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	for key, value in props do
		(f :: any)[key] = value
	end
	f.Parent = parent
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Scope"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- the lens: a square the height of the screen; black fills the sides
	local lens = Instance.new("Frame")
	lens.BackgroundTransparency = 1
	lens.AnchorPoint = Vector2.new(0.5, 0.5)
	lens.Position = UDim2.fromScale(0.5, 0.5)
	lens.Size = UDim2.fromScale(1, 1)
	lens.Parent = gui
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = lens
	-- round black surround: a very thick UIStroke around the lens circle
	local ring = Instance.new("Frame")
	ring.BackgroundTransparency = 1
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Parent = gui
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 0 -- set from the screen size (see resize)
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Parent = ring
	local edge = Instance.new("Frame")
	edge.BackgroundTransparency = 1
	edge.AnchorPoint = Vector2.new(0.5, 0.5)
	edge.Position = UDim2.fromScale(0.5, 0.5)
	edge.Size = UDim2.fromScale(0.86, 0.86)
	edge.Parent = lens
	local edgeRound = round:Clone()
	edgeRound.Parent = edge
	local edgeStroke = Instance.new("UIStroke")
	edgeStroke.Thickness = 14
	edgeStroke.Color = Color3.fromRGB(42, 40, 34)
	edgeStroke.Parent = edge
	local function resize()
		-- UIStroke draws outside the circle: lens hole = 0.86 of the screen height, the stroke
		-- is wide enough to reach past the screen corners
		local size = gui.AbsoluteSize
		ring.Size = UDim2.fromOffset(size.Y * 0.86, size.Y * 0.86)
		stroke.Thickness = math.max(size.X, size.Y)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()

	-- duplex reticle: thick outer posts, thin centre cross
	local thick, thin = 5, 1
	bar(lens, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.07, 0.5),
		Size = UDim2.new(0.33, 0, 0, thick),
	})
	bar(lens, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.93, 0.5),
		Size = UDim2.new(0.33, 0, 0, thick),
	})
	bar(lens, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.93),
		Size = UDim2.new(0, thick, 0.33, 0),
	})
	bar(lens, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.3, 0, 0, thin),
	})
	bar(lens, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, thin, 0.3, 0),
	})
	-- small range marks under the centre
	for index = 1, 4 do
		bar(lens, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5 + index * 0.045),
			Size = UDim2.new(0.03 + index * 0.012, 0, 0, thin),
		})
	end

	sensitivityLabel = Theme.label("", 14, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -130),
		TextStrokeTransparency = 0.5,
		ZIndex = 5,
		Parent = gui,
	})
	Theme.label("[LCTRL / B] Hold Breath", 13, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		TextStrokeTransparency = 0.5,
		ZIndex = 5,
		Parent = gui,
	})
end

local function wantsScope(): boolean
	if not CameraController.isAiming() then
		return false
	end
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local fov = tool and tool:GetAttribute("AimFov") :: number?
	return fov ~= nil and fov <= SCOPE_FOV
end

local function setScoped(value: boolean)
	if value == scoped then
		return
	end
	scoped = value
	gui.Enabled = value
	Workspace.CurrentCamera:SetAttribute("Scoped", value)
	if value then
		savedSensitivity = UserInputService.MouseDeltaSensitivity
		local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
		local fov = (tool and tool:GetAttribute("AimFov") :: number?) or SCOPE_FOV
		local sensitivity = math.max(0.02, savedSensitivity * fov / NORMAL_FOV)
		UserInputService.MouseDeltaSensitivity = sensitivity
		sensitivityLabel.Text = string.format("Sensitivity: %.2f", sensitivity)
	else
		UserInputService.MouseDeltaSensitivity = savedSensitivity
		holding = false
	end
end

local function update(dt: number)
	setScoped(wantsScope())
	local pitch, yaw = 0, 0
	if scoped then
		if holding and breath > 0 then
			breath -= dt
		elseif not holding then
			breath = math.min(BREATH_SECONDS, breath + dt * BREATH_SECONDS / RECOVER_SECONDS)
		end
		local steady = holding and breath > 0
		local amount = if steady then 0.02 elseif breath <= 0 then 0.5 else 0.22 -- degrees
		swayTime += dt
		pitch = math.sin(swayTime * 1.1) * amount
		yaw = math.sin(swayTime * 0.7 + 1.3) * amount * 1.4
	end
	-- add only the change, like the recoil does, so the view comes back to where you aimed
	local camera = Workspace.CurrentCamera
	camera.CFrame *= CFrame.Angles(math.rad(pitch - lastPitch), math.rad(yaw - lastYaw), 0)
	lastPitch, lastYaw = pitch, yaw
end

function ScopeOverlay.init()
	build()
	ContextActionService:BindActionAtPriority("HC_HoldBreath", function(_, state)
		if not scoped then
			holding = false
			return Enum.ContextActionResult.Pass -- Ctrl / B crouch as usual
		end
		holding = state == Enum.UserInputState.Begin
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB)
	RunService:BindToRenderStep("HC_Scope", Enum.RenderPriority.Camera.Value + 3, update)
end

return ScopeOverlay
