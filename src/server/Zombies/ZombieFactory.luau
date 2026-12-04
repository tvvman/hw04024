--[[
	ZombieFactory
	Builds zombie bodies ("the Hollow"): R15 rigs with grey skin and dirty, dark clothes colours,
	a few size variations, Roblox's zombie walk/run animations and optional groan sounds.

	Custom models: put Models in ServerStorage > ZombieModels (each with a Humanoid and a
	HumanoidRootPart, scripts removed!). If that folder has any, they are used instead.
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config.Zombies)
local HitResolver = require(script.Parent.Parent.Weapons.HitResolver)

export type Body = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	head: BasePart,
	tracks: { [string]: AnimationTrack },
}

local templates: { Model } = {}
local rng = Random.new()

local ZombieFactory = {}

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function stripScripts(model: Instance)
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		end
	end
end

local function buildVariant(): Model?
	local description = Instance.new("HumanoidDescription")
	local skin = pick(Config.SkinColors)
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.TorsoColor = pick(Config.ShirtColors)
	description.LeftLegColor = pick(Config.PantsColors)
	description.RightLegColor = description.LeftLegColor
	description.HeightScale = rng:NextNumber(0.94, 1.06)
	description.WidthScale = rng:NextNumber(0.9, 1.05)
	description.BodyTypeScale = 0
	description.ProportionScale = 0

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[ZombieFactory] could not build a zombie body:", model)
		return nil
	end
	stripScripts(model)

	local head = model:FindFirstChild("Head")
	local face = head and head:FindFirstChildOfClass("Decal")
	if face then
		if Config.FaceTexture ~= "" then
			face.Texture = Config.FaceTexture
		else
			face:Destroy() -- a smiling default face would look silly
		end
	end
	if #Config.ShirtTemplates > 0 then
		local shirt = Instance.new("Shirt")
		shirt.ShirtTemplate = pick(Config.ShirtTemplates)
		shirt.Parent = model
	end
	if #Config.PantsTemplates > 0 then
		local pants = Instance.new("Pants")
		pants.PantsTemplate = pick(Config.PantsTemplates)
		pants.Parent = model
	end
	return model
end

-- Call once at server start (it takes a moment).
function ZombieFactory.init()
	local custom = ServerStorage:FindFirstChild("ZombieModels")
	if custom then
		for _, model in custom:GetChildren() do
			if
				model:IsA("Model")
				and model:FindFirstChildOfClass("Humanoid")
				and model:FindFirstChild("HumanoidRootPart")
			then
				local copy = model:Clone()
				stripScripts(copy)
				table.insert(templates, copy)
			end
		end
	end
	if #templates == 0 then
		for _ = 1, Config.VariantCount do
			local variant = buildVariant()
			if variant then
				table.insert(templates, variant)
			end
		end
	end
end

function ZombieFactory.ready(): boolean
	return #templates > 0
end

function ZombieFactory.create(position: Vector3, parent: Instance): Body?
	if #templates == 0 then
		return nil
	end
	local model = pick(templates):Clone()
	model.Name = "Hollow"

	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = (model:FindFirstChild("Head") or root) :: BasePart

	humanoid.MaxHealth = Config.Health
	humanoid.Health = Config.Health
	humanoid.WalkSpeed = Config.WanderSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 34
	humanoid:SetAttribute("Zombie", true)

	model:PivotTo(
		CFrame.new(position + Vector3.new(0, 3, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	)
	HitResolver.prepareCharacter(model)
	model.Parent = parent
	root:SetNetworkOwner(nil) -- the server moves zombies; players can't push them around with exploits

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		local newAnimator = Instance.new("Animator")
		newAnimator.Parent = humanoid
		animator = newAnimator
	end
	local tracks: { [string]: AnimationTrack } = {}
	for name, id in Config.Animations do
		if id ~= "" then
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			local ok, track = pcall(function()
				return (animator :: Animator):LoadAnimation(animation)
			end)
			if ok and track then
				track.Priority = if name == "attack"
					then Enum.AnimationPriority.Action
					else Enum.AnimationPriority.Movement
				track.Looped = name ~= "attack"
				tracks[name] = track
			end
		end
	end

	return { model = model, humanoid = humanoid, root = root, head = head, tracks = tracks }
end

-- Plays a zombie sound from its head (everyone nearby hears it).
function ZombieFactory.playSound(body: Body, soundId: string, volume: number?)
	if soundId == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume or 0.8
	sound.RollOffMinDistance = 10
	sound.RollOffMaxDistance = 120
	sound.PlaybackSpeed = rng:NextNumber(0.85, 1.1)
	sound.Parent = body.head
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

return ZombieFactory
