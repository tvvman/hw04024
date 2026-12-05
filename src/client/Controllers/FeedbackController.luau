--[[
	FeedbackController  (docs/STYLE-GUIDE.md section 0, realistic style)
	Screen feedback that only exists on your screen:
	  Damage vignette   when you lose health the screen edges go dark red and the colours drain,
	                    in fast (0.3 s), out slowly (1.5 s)
	  Hit direction     a thin amber arc at the screen edge pointing at the player who shot you
	                    (from the server's "creator" tag), fades in 0.8 s
	  Loot outline      a soft amber outline on the nearest container you can search (not empty)
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Parent.UI.Theme)

local player = Players.LocalPlayer
local BLOOD = Color3.fromRGB(122, 31, 31)
local AMBER = Theme.Colors.AccentBright
local LOOT_RANGE = 9

local FeedbackController = {}

local gui: ScreenGui
local edges: { Frame } = {}
local grade: ColorCorrectionEffect
local arcHolder: Frame
local outline: Highlight
local protectedLabel: TextLabel
local lastHealth = 100

local function vignette(strength: number)
	for _, edge in edges do
		edge.BackgroundTransparency = 1 - strength
		TweenService:Create(edge, TweenInfo.new(0.3), { BackgroundTransparency = 1 - strength }):Play()
		task.delay(0.3, function()
			TweenService:Create(edge, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
		end)
	end
	grade.Saturation = -0.5 * strength
	TweenService:Create(grade, TweenInfo.new(1.8), { Saturation = 0 }):Play()
end

local function hitArc(from: Vector3)
	local camera = Workspace.CurrentCamera
	local look = camera.CFrame.LookVector
	local toward = from - camera.CFrame.Position
	local angle = math.atan2(toward.X, -toward.Z) - math.atan2(look.X, -look.Z)
	local arc = Instance.new("Frame")
	arc.AnchorPoint = Vector2.new(0.5, 0.5)
	arc.Size = UDim2.fromOffset(120, 4)
	arc.BorderSizePixel = 0
	arc.BackgroundColor3 = AMBER
	local radius = 180
	arc.Position = UDim2.new(0.5, math.sin(angle) * radius, 0.5, -math.cos(angle) * radius)
	arc.Rotation = math.deg(angle)
	Theme.corner(arc)
	arc.Parent = arcHolder
	TweenService:Create(arc, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	task.delay(0.85, function()
		arc:Destroy()
	end)
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	lastHealth = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		local lost = lastHealth - health
		lastHealth = health
		if lost <= 0.5 or health <= 0 then
			return
		end
		vignette(math.clamp(0.35 + lost / 60, 0.35, 0.85))
		local tag = humanoid:FindFirstChild("creator")
		local attacker = tag and tag:IsA("ObjectValue") and tag.Value
		if attacker and attacker:IsA("Player") and attacker ~= player then
			local root = attacker.Character and attacker.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				hitArc(root.Position)
			end
		end
	end)
end

local function nearestLoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil
	end
	local best, bestDistance = nil, LOOT_RANGE
	for _, instance in CollectionService:GetTagged("LootContainer") do
		if instance:IsA("BasePart") then
			local distance = (instance.Position - root.Position).Magnitude
			if distance < bestDistance then
				local prompt = instance:FindFirstChildOfClass("ProximityPrompt")
				if not (prompt and string.find(prompt.ObjectText, "(empty)", 1, true)) then
					best, bestDistance = instance, distance
				end
			end
		end
	end
	return best
end

function FeedbackController.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "Feedback"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	gui.Parent = player:WaitForChild("PlayerGui")

	-- four soft red edges (darkest at the border)
	for _, side in
		{ { 0, 0, 1, 0.22, 90 }, { 0, 0.78, 1, 0.22, -90 }, { 0, 0, 0.18, 1, 0 }, { 0.82, 0, 0.18, 1, 180 } }
	do
		local edge = Instance.new("Frame")
		edge.BorderSizePixel = 0
		edge.BackgroundColor3 = BLOOD
		edge.BackgroundTransparency = 1
		edge.Position = UDim2.fromScale(side[1], side[2])
		edge.Size = UDim2.fromScale(side[3], side[4])
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = side[5]
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent = edge
		edge.Parent = gui
		table.insert(edges, edge)
	end
	arcHolder = Instance.new("Frame")
	arcHolder.BackgroundTransparency = 1
	arcHolder.Size = UDim2.fromScale(1, 1)
	arcHolder.Parent = gui

	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "DamageGrade"
	grade.Parent = Lighting

	outline = Instance.new("Highlight")
	outline.Name = "LootOutline"
	outline.FillTransparency = 1
	outline.OutlineColor = AMBER
	outline.OutlineTransparency = 0.35
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Enabled = false
	outline.Parent = gui

	-- spawn protection: "PROTECTED" in the middle of the screen while it lasts
	protectedLabel = Theme.label("PROTECTED", 14, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		TextColor3 = Theme.Colors.TextDim,
		TextStrokeTransparency = 0.6,
		Visible = false,
		Parent = gui,
	})

	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.2 then
			return
		end
		elapsed = 0
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local protectedUntil = humanoid and humanoid:GetAttribute("ProtectedUntil") :: number?
		local left = if protectedUntil then protectedUntil - workspace:GetServerTimeNow() else 0
		protectedLabel.Visible = left > 0
		if left > 0 then
			protectedLabel.Text = string.format("PROTECTED  %ds", math.ceil(left))
		end
		-- healing: "BANDAGE 1.4s" while a bandage / IFAK / medkit works
		local healingUntil = humanoid and humanoid:GetAttribute("HealingUntil") :: number?
		local healLeft = if healingUntil then healingUntil - workspace:GetServerTimeNow() else 0
		if healLeft > 0 and left <= 0 then
			protectedLabel.Visible = true
			protectedLabel.Text = string.format(
				"%s  %.1fs",
				string.upper(tostring(humanoid and humanoid:GetAttribute("HealingItem") or "Healing")),
				healLeft
			)
		end
		local target = nearestLoot()
		outline.Adornee = target
		outline.Enabled = target ~= nil
	end)
end

return FeedbackController
