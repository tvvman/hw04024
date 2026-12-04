--[[
	SoundscapeController
	Sounds that only your computer needs to make (docs/15-SOUNDS-ANIMATIONS.md):
	  Footsteps  every character's running sound follows the ground under them:
	             grass (snow in winter), dirt, concrete, wood, metal (slots Step_*)
	  Ambience   a wind loop, crickets at night, and now and then a distant crow or dog
	             from a random direction (slots Ambience_*)
	All sounds come from SoundService > HollowSounds (Shared/Sound/SoundLibrary).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local SoundLibrary = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Sound.SoundLibrary)

local M = Enum.Material

local SoundscapeController = {}

local STEP_SLOTS: { [Enum.Material]: string } = {
	[M.Grass] = "Step_Grass",
	[M.LeafyGrass] = "Step_Grass",
	[M.Ground] = "Step_Dirt",
	[M.Mud] = "Step_Dirt",
	[M.Sand] = "Step_Dirt",
	[M.Fabric] = "Step_Dirt",
	[M.Concrete] = "Step_Concrete",
	[M.Asphalt] = "Step_Concrete",
	[M.Brick] = "Step_Concrete",
	[M.Slate] = "Step_Concrete",
	[M.Rock] = "Step_Concrete",
	[M.Pavement] = "Step_Concrete",
	[M.Cobblestone] = "Step_Concrete",
	[M.SmoothPlastic] = "Step_Concrete",
	[M.Wood] = "Step_Wood",
	[M.WoodPlanks] = "Step_Wood",
	[M.Metal] = "Step_Metal",
	[M.DiamondPlate] = "Step_Metal",
	[M.CorrodedMetal] = "Step_Metal",
	[M.Snow] = "Step_Snow",
	[M.Glacier] = "Step_Snow",
	[M.Ice] = "Step_Snow",
}

local function stepSlot(material: Enum.Material): string
	local slot = STEP_SLOTS[material] or "Step_Concrete"
	if slot == "Step_Grass" and Workspace:GetAttribute("Season") == "Winter" then
		slot = "Step_Snow" -- winter grass is white = snow
	end
	return slot
end

local function updateFootsteps()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local running = root and root:FindFirstChild("Running")
		if humanoid and running and running:IsA("Sound") and humanoid.FloorMaterial ~= M.Air then
			local id = SoundLibrary.id(stepSlot(humanoid.FloorMaterial))
			if id ~= "" and running.SoundId ~= id then
				running.SoundId = id
			end
		end
	end
end

local function loop(slot: string): Sound?
	local id = SoundLibrary.id(slot)
	if id == "" then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	sound:Play()
	return sound
end

local function distant(slot: string)
	local id = SoundLibrary.id(slot)
	local camera = Workspace.CurrentCamera
	if id == "" or not camera then
		return
	end
	local angle = math.random() * math.pi * 2
	local at = Instance.new("Attachment")
	at.WorldPosition = camera.CFrame.Position + Vector3.new(math.cos(angle) * 90, 10, math.sin(angle) * 90)
	at.Parent = Workspace.Terrain
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = 0.5 * SoundLibrary.volume(slot)
	sound.RollOffMaxDistance = 300
	sound.PlaybackSpeed = 0.9 + math.random() * 0.2
	sound.Parent = at
	sound:Play()
	task.delay(20, function()
		at:Destroy()
	end)
end

function SoundscapeController.init()
	local wind = loop("Ambience_Wind")
	local night = loop("Ambience_Night")
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.25 then
			return
		end
		elapsed = 0
		updateFootsteps()
		local isNight = Lighting.ClockTime < 6 or Lighting.ClockTime > 18.5
		if wind then
			wind.Volume = (if isNight then 0.25 else 0.4) * SoundLibrary.volume("Ambience_Wind")
		end
		if night then
			night.Volume = (if isNight then 0.45 else 0) * SoundLibrary.volume("Ambience_Night")
		end
	end)
	task.spawn(function()
		while true do
			task.wait(40 + math.random() * 80)
			local isNight = Lighting.ClockTime < 6 or Lighting.ClockTime > 18.5
			distant(if isNight and math.random() < 0.6 then "Ambience_Dog" else "Ambience_Crow")
		end
	end)
end

return SoundscapeController
