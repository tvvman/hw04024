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
local SoundLibrary = require(game:GetService("ReplicatedStorage").Shared.Sound.SoundLibrary)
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

-- Realistic rotten look (style guide section 0): blotchy grey-green skin per body part, torn and
-- stained clothes of a few kinds of people, sunken eyes, a bloody mouth, a hunched pose.
local KINDS = {
	"Civilian",
	"Civilian",
	"Civilian",
	"Worker",
	"Hiker",
	"Soldier",
	"Patient",
	"Police",
	"Doctor",
	"Prisoner",
	"Firefighter",
	"Farmer",
	"Office",
}
-- how it moves / fights: most are normal "Walkers"; Runners are fast but frail, Brutes big and tough
local TYPES = {
	Walker = { speed = 1, health = 1, damage = 1 },
	Runner = { speed = 1.4, health = 0.7, damage = 0.9 },
	Brute = { speed = 0.8, health = 2.4, damage = 1.6 },
}
local rgb = Color3.fromRGB
local ROT =
	{ rgb(122, 128, 112), rgb(110, 116, 104), rgb(134, 132, 118), rgb(100, 108, 98), rgb(118, 112, 100) }
local BLOOD = rgb(74, 22, 20)

local function decorate(model: Model)
	local function bodyPart(name: string): BasePart?
		local found = model:FindFirstChild(name)
		return if found and found:IsA("BasePart") then found else nil
	end
	local function add(
		body: BasePart,
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.Fabric
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = body.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = body, p
		weld.Parent = p
		p.Parent = model
	end
	local head, upper, lower = bodyPart("Head"), bodyPart("UpperTorso"), bodyPart("LowerTorso")
	if not (head and upper and lower) then
		return
	end
	local kind = pick(KINDS)
	local skin = pick(ROT)
	local shirt = pick(Config.ShirtColors)
	local pants = pick(Config.PantsColors)
	if kind == "Worker" then
		shirt = rgb(150, 96, 50) -- faded hi-vis orange
	elseif kind == "Soldier" then
		shirt, pants = rgb(70, 74, 54), rgb(64, 66, 50)
	elseif kind == "Patient" then
		shirt, pants = rgb(138, 156, 164), rgb(138, 156, 164)
	elseif kind == "Police" then
		shirt, pants = rgb(40, 50, 74), rgb(30, 34, 46)
	elseif kind == "Doctor" then
		shirt, pants = rgb(206, 204, 196), rgb(90, 110, 120)
	elseif kind == "Prisoner" then
		shirt, pants = rgb(190, 96, 40), rgb(190, 96, 40)
	elseif kind == "Firefighter" then
		shirt, pants = rgb(150, 120, 70), rgb(150, 120, 70)
	elseif kind == "Farmer" then
		shirt, pants = rgb(130, 50, 40), rgb(60, 80, 110)
	elseif kind == "Office" then
		shirt, pants = rgb(36, 38, 44), rgb(36, 38, 44)
	end
	local function skinOf(): Color3
		return skin:Lerp(rgb(80, 90, 70), rng:NextNumber(0, 0.25))
	end
	for _, name in { "Head", "LeftHand", "RightHand" } do
		local p = bodyPart(name)
		if p then
			p.Color, p.Material = skinOf(), Enum.Material.SmoothPlastic
		end
	end
	-- sleeves: sometimes torn off, showing the arm
	for _, side in { "Left", "Right" } do
		local torn = rng:NextNumber() < 0.45
		for _, piece in { "UpperArm", "LowerArm" } do
			local p = bodyPart(side .. piece)
			if p then
				local bare = torn and (piece == "LowerArm" or rng:NextNumber() < 0.5)
				p.Color = if bare then skinOf() else shirt
				p.Material = if bare then Enum.Material.SmoothPlastic else Enum.Material.Fabric
			end
		end
	end
	upper.Color, upper.Material = shirt, Enum.Material.Fabric
	lower.Color = pants
	for _, name in { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } do
		local p = bodyPart(name)
		if p then
			p.Color, p.Material = pants:Lerp(rgb(40, 34, 28), rng:NextNumber(0, 0.3)), Enum.Material.Fabric
		end
	end
	for _, name in { "LeftFoot", "RightFoot" } do
		local p = bodyPart(name)
		if p then
			p.Color, p.Material = rgb(38, 32, 28), Enum.Material.Leather
		end
	end

	local hs, ts = head.Size, upper.Size
	-- sunken eyes + bloody mouth
	for _, x in { -0.22, 0.22 } do
		add(
			head,
			"EyeSocket",
			Vector3.new(0.24, 0.16, 0.05),
			CFrame.new(x, hs.Y * 0.1, -hs.Z / 2 - 0.01),
			rgb(26, 22, 20),
			Enum.Material.SmoothPlastic
		)
	end
	add(
		head,
		"Mouth",
		Vector3.new(0.4, 0.14, 0.05),
		CFrame.new(0, -hs.Y * 0.25, -hs.Z / 2 - 0.01),
		BLOOD,
		Enum.Material.SmoothPlastic
	)
	if rng:NextNumber() < 0.6 then
		add(
			head,
			"HairPatch",
			Vector3.new(hs.X * 0.7, 0.12, hs.Z * 0.6),
			CFrame.new(rng:NextNumber(-0.15, 0.15), hs.Y / 2, 0),
			rgb(40, 36, 30),
			Enum.Material.SmoothPlastic
		)
	end
	-- pale dead eyes in the sockets, broken teeth, a hanging jaw sometimes
	for _, x in { -0.22, 0.22 } do
		add(
			head,
			"Eye",
			Vector3.new(0.09, 0.07, 0.04),
			CFrame.new(x + rng:NextNumber(-0.03, 0.03), hs.Y * 0.1, -hs.Z / 2 - 0.03),
			rgb(196, 194, 170),
			Enum.Material.SmoothPlastic
		)
	end
	add(
		head,
		"Teeth",
		Vector3.new(0.32, 0.05, 0.04),
		CFrame.new(0, -hs.Y * 0.2, -hs.Z / 2 - 0.03),
		rgb(190, 180, 140),
		Enum.Material.SmoothPlastic
	)
	if rng:NextNumber() < 0.4 then
		add(
			head,
			"Jaw",
			Vector3.new(0.42, 0.12, 0.3),
			CFrame.new(0, -hs.Y * 0.42, -hs.Z / 2 + 0.1) * CFrame.Angles(math.rad(18), 0, 0),
			skinOf(),
			Enum.Material.SmoothPlastic
		)
	end
	-- wounds: a bite on the neck / cheek, gashes on the arms
	add(
		head,
		"Bite",
		Vector3.new(0.3, 0.25, 0.05),
		CFrame.new(if rng:NextNumber() < 0.5 then -hs.X / 2 - 0.01 else hs.X / 2 + 0.01, -hs.Y * 0.25, 0)
			* CFrame.Angles(0, math.rad(90), 0),
		rgb(70, 14, 14),
		Enum.Material.SmoothPlastic
	)
	for _, side in { "Left", "Right" } do
		local arm = bodyPart(side .. "LowerArm")
		if arm and rng:NextNumber() < 0.6 then
			add(
				arm,
				"Gash",
				Vector3.new(arm.Size.X + 0.04, 0.12, 0.25),
				CFrame.new(0, rng:NextNumber(-0.2, 0.2), 0)
					* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-25, 25))),
				rgb(90, 18, 16),
				Enum.Material.SmoothPlastic
			)
		end
		local hand = bodyPart(side .. "Hand")
		if hand then
			add(
				hand,
				"BloodyHand",
				hand.Size + Vector3.new(0.02, -hand.Size.Y * 0.5, 0.02),
				CFrame.new(0, -hand.Size.Y * 0.25, 0),
				BLOOD,
				Enum.Material.SmoothPlastic
			)
		end
	end
	-- clothes details: collar, buttons, belt with buckle, ripped flaps hanging off
	add(
		upper,
		"Collar",
		Vector3.new(ts.X * 0.55, 0.16, ts.Z + 0.06),
		CFrame.new(0, ts.Y / 2 - 0.05, 0),
		shirt:Lerp(rgb(0, 0, 0), 0.15)
	)
	for k = 1, 3 do
		add(
			upper,
			"Button",
			Vector3.new(0.08, 0.08, 0.04),
			CFrame.new(0, ts.Y / 2 - 0.3 - k * 0.35, -ts.Z / 2 - 0.02),
			rgb(200, 196, 180),
			Enum.Material.SmoothPlastic
		)
	end
	add(
		lower,
		"Belt",
		Vector3.new(lower.Size.X + 0.05, 0.16, lower.Size.Z + 0.05),
		CFrame.new(0, lower.Size.Y / 2 - 0.1, 0),
		rgb(40, 30, 22),
		Enum.Material.Leather
	)
	add(
		lower,
		"Buckle",
		Vector3.new(0.22, 0.16, 0.05),
		CFrame.new(0, lower.Size.Y / 2 - 0.1, -lower.Size.Z / 2 - 0.04),
		rgb(150, 140, 100),
		Enum.Material.Metal
	)
	for _ = 1, rng:NextInteger(1, 3) do
		add(
			upper,
			"Flap",
			Vector3.new(rng:NextNumber(0.25, 0.5), rng:NextNumber(0.4, 0.7), 0.05),
			CFrame.new(
				rng:NextNumber(-0.6, 0.6),
				-ts.Y / 2 - 0.2,
				if rng:NextNumber() < 0.5 then -ts.Z / 2 - 0.02 else ts.Z / 2 + 0.02
			) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-20, 20))),
			shirt:Lerp(rgb(20, 18, 16), 0.25)
		)
	end

	-- blood and dirt on the clothes
	for _ = 1, rng:NextInteger(1, 3) do
		add(
			upper,
			"Blood",
			Vector3.new(rng:NextNumber(0.3, 0.8), rng:NextNumber(0.3, 0.9), 0.04),
			CFrame.new(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.5, 0.4), -ts.Z / 2 - 0.02),
			BLOOD,
			Enum.Material.SmoothPlastic
		)
	end
	add(
		upper,
		"TornHem",
		Vector3.new(ts.X * 0.5, 0.3, 0.06),
		CFrame.new(rng:NextNumber(-0.3, 0.3), -ts.Y / 2 - 0.1, -ts.Z / 2 - 0.01)
			* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-15, 15))),
		shirt:Lerp(rgb(20, 18, 16), 0.3)
	)

	-- what kind of person they were
	if kind == "Worker" then
		add(
			upper,
			"HiVis",
			Vector3.new(ts.X + 0.06, ts.Y * 0.8, ts.Z + 0.06),
			CFrame.new(0, 0, 0),
			rgb(170, 160, 60)
		)
		add(
			head,
			"HardHat",
			Vector3.new(hs.X + 0.2, 0.45, hs.Z + 0.2),
			CFrame.new(0, hs.Y / 2 + 0.1, 0),
			rgb(170, 140, 40),
			Enum.Material.SmoothPlastic
		)
	elseif kind == "Hiker" then
		add(
			upper,
			"Pack",
			Vector3.new(ts.X * 0.8, ts.Y * 0.9, 0.55),
			CFrame.new(0, 0, ts.Z / 2 + 0.3),
			rgb(70, 80, 60)
		)
	elseif kind == "Soldier" then
		add(
			head,
			"Helmet",
			Vector3.new(hs.X + 0.22, 0.55, hs.Z + 0.22),
			CFrame.new(0, hs.Y / 2 + 0.05, 0.05),
			rgb(66, 70, 52),
			Enum.Material.SmoothPlastic
		)
		add(
			upper,
			"Vest",
			Vector3.new(ts.X * 0.9, ts.Y * 0.8, 0.3),
			CFrame.new(0, 0, -ts.Z / 2 - 0.12),
			rgb(60, 64, 48)
		)
	elseif kind == "Police" then
		add(
			head,
			"PoliceCap",
			Vector3.new(hs.X + 0.12, 0.3, hs.Z + 0.12),
			CFrame.new(0, hs.Y / 2 + 0.08, 0),
			rgb(30, 34, 46),
			Enum.Material.SmoothPlastic
		)
		add(
			head,
			"CapBrim",
			Vector3.new(hs.X * 0.8, 0.05, 0.35),
			CFrame.new(0, hs.Y / 2 - 0.04, -hs.Z / 2 - 0.12),
			rgb(20, 20, 22),
			Enum.Material.SmoothPlastic
		)
		add(
			upper,
			"Badge",
			Vector3.new(0.22, 0.26, 0.04),
			CFrame.new(-ts.X * 0.25, ts.Y * 0.2, -ts.Z / 2 - 0.03),
			rgb(190, 160, 70),
			Enum.Material.Metal
		)
		add(
			lower,
			"DutyBelt",
			Vector3.new(lower.Size.X + 0.12, 0.25, lower.Size.Z + 0.12),
			CFrame.new(0, lower.Size.Y / 2 - 0.12, 0),
			rgb(20, 20, 20),
			Enum.Material.Leather
		)
	elseif kind == "Doctor" then
		add(
			upper,
			"LabCoat",
			Vector3.new(ts.X + 0.08, ts.Y + 0.9, ts.Z + 0.08),
			CFrame.new(0, -0.45, 0),
			rgb(220, 220, 214)
		)
		add(
			upper,
			"Stethoscope",
			Vector3.new(ts.X * 0.5, 0.06, 0.06),
			CFrame.new(0, ts.Y / 2 - 0.25, -ts.Z / 2 - 0.06),
			rgb(30, 30, 30),
			Enum.Material.SmoothPlastic
		)
	elseif kind == "Prisoner" then
		add(
			upper,
			"Number",
			Vector3.new(0.5, 0.18, 0.04),
			CFrame.new(ts.X * 0.2, ts.Y * 0.2, -ts.Z / 2 - 0.03),
			rgb(20, 20, 20),
			Enum.Material.SmoothPlastic
		)
	elseif kind == "Firefighter" then
		add(
			head,
			"FireHelmet",
			Vector3.new(hs.X + 0.3, 0.5, hs.Z + 0.5),
			CFrame.new(0, hs.Y / 2 + 0.12, 0.1),
			rgb(150, 30, 26),
			Enum.Material.SmoothPlastic
		)
		for _, y in { -0.35, 0.15 } do
			add(
				upper,
				"ReflectStripe",
				Vector3.new(ts.X + 0.06, 0.12, ts.Z + 0.06),
				CFrame.new(0, y, 0),
				rgb(210, 200, 90),
				Enum.Material.SmoothPlastic
			)
		end
	elseif kind == "Farmer" then
		add(
			head,
			"StrawHat",
			Vector3.new(hs.X + 1.0, 0.08, hs.Z + 1.0),
			CFrame.new(0, hs.Y / 2 + 0.02, 0),
			rgb(190, 160, 90),
			Enum.Material.Fabric
		)
		add(
			head,
			"HatCrown",
			Vector3.new(hs.X + 0.1, 0.35, hs.Z + 0.1),
			CFrame.new(0, hs.Y / 2 + 0.2, 0),
			rgb(190, 160, 90),
			Enum.Material.Fabric
		)
		add(
			upper,
			"Overalls",
			Vector3.new(ts.X * 0.7, ts.Y * 0.6, ts.Z + 0.06),
			CFrame.new(0, -ts.Y * 0.2, 0),
			rgb(60, 80, 110)
		)
	elseif kind == "Office" then
		add(
			upper,
			"ShirtFront",
			Vector3.new(ts.X * 0.3, ts.Y * 0.8, 0.04),
			CFrame.new(0, ts.Y * 0.05, -ts.Z / 2 - 0.02),
			rgb(200, 200, 196),
			Enum.Material.SmoothPlastic
		)
		add(
			upper,
			"Tie",
			Vector3.new(0.12, ts.Y * 0.65, 0.05),
			CFrame.new(0, ts.Y * 0.05, -ts.Z / 2 - 0.05),
			rgb(120, 30, 30),
			Enum.Material.SmoothPlastic
		)
	elseif kind == "Patient" then
		add(
			lower,
			"Gown",
			Vector3.new(lower.Size.X + 0.1, 1.0, lower.Size.Z + 0.1),
			CFrame.new(0, -0.35, 0),
			rgb(138, 156, 164)
		)
	end

	-- hunched: lean forward at the waist, head hanging a little to one side
	local waist = upper:FindFirstChild("Waist")
	if waist and waist:IsA("Motor6D") then
		waist.C0 = waist.C0 * CFrame.Angles(math.rad(-rng:NextNumber(10, 22)), 0, 0)
	end
	local neck = head:FindFirstChild("Neck")
	if neck and neck:IsA("Motor6D") then
		neck.C0 = neck.C0
			* CFrame.Angles(math.rad(-rng:NextNumber(5, 15)), 0, math.rad(rng:NextNumber(-12, 12)))
	end
	model:SetAttribute("ZombieKind", kind)
	-- Walker / Runner / Brute (ZombieService reads these to set speed, health and damage)
	local roll = rng:NextNumber()
	local typeName = if roll < 0.12 then "Runner" elseif roll < 0.22 then "Brute" else "Walker"
	local stats = TYPES[typeName]
	model:SetAttribute("ZombieType", typeName)
	model:SetAttribute("TypeSpeed", stats.speed)
	model:SetAttribute("TypeHealth", stats.health)
	model:SetAttribute("TypeDamage", stats.damage)
	-- (no resizing: scaling the prepared rig crumpled the body. Brutes look bulkier instead)
	if typeName == "Brute" then
		add(upper, "Bulk", Vector3.new(ts.X + 0.35, ts.Y + 0.1, ts.Z + 0.3), CFrame.new(0, 0, 0), upper.Color)
		for _, side in { "Left", "Right" } do
			local arm = bodyPart(side .. "UpperArm")
			if arm then
				add(arm, "Bulk", arm.Size + Vector3.new(0.2, 0, 0.2), CFrame.new(), arm.Color, arm.Material)
			end
		end
	end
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
				decorate(variant)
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
function ZombieFactory.playSound(body: Body, slot: string, volume: number?)
	local soundId = SoundLibrary.id(slot) -- a slot name (SoundService > HollowSounds) or an id
	if soundId == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = (volume or 0.8) * SoundLibrary.volume(slot)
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
