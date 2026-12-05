--[[
	MovementController
	  [Shift] hold         sprint            (gamepad: click L3; stops when you let go of the stick)
	  [C] or [Ctrl]        crouch on / off   (gamepad: B)
	  crouch while sprinting = SLIDE: a quick burst along the ground, then you are crouched.
	  [Space] while sliding or crouched stands you up (and jumps).

	The server (MovementService) sets your WalkSpeed; this only sends requests. Your slide starts
	on your screen right away (no waiting for the server); if the server says no ("SlideDenied")
	it stops.
	Every client also bends the legs of every crouching / sliding R15 character and puffs dust under
	sliders, from the "Stance" attribute the server sets. If you put animation ids in
	Effects.Animations, those are played instead of the built-in pose.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Effects = require(Shared.Config.Effects)
local Remotes = require(Shared.Net.Remotes)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer
local Config = GameConfig.Movement
local remote = Remotes.event("MovementAction")
local rad = math.rad

local MovementController = {}

-- built-in poses (rotation of each R15 joint, about its sideways axis)
local POSES: { [string]: { [string]: CFrame } } = {
	Prone = {
		Root = CFrame.Angles(rad(-82), 0, 0), -- lying face down
		Waist = CFrame.Angles(rad(12), 0, 0), -- head up to look forward
		LeftHip = CFrame.Angles(rad(-6), 0, rad(6)),
		RightHip = CFrame.Angles(rad(-6), 0, rad(-6)),
	},
	-- a low ready crouch: hips back, back bent forward, knees bent, feet flat on the ground
	Crouch = {
		Waist = CFrame.Angles(rad(-20), 0, 0), -- lean over the knees
		LeftHip = CFrame.Angles(rad(62), 0, rad(-4)), -- thighs forward, knees slightly apart
		RightHip = CFrame.Angles(rad(48), 0, rad(4)),
		LeftKnee = CFrame.Angles(rad(-95), 0, 0), -- shins back
		RightKnee = CFrame.Angles(rad(-82), 0, 0),
		LeftAnkle = CFrame.Angles(rad(33), 0, 0), -- feet flat again (thigh + knee + ankle = 0)
		RightAnkle = CFrame.Angles(rad(34), 0, 0),
	},
	Slide = {
		Root = CFrame.Angles(rad(35), 0, 0), -- whole body leans back
		Waist = CFrame.Angles(rad(-10), 0, 0),
		RightHip = CFrame.Angles(rad(45), 0, 0), -- front leg straight out
		RightKnee = CFrame.identity,
		LeftHip = CFrame.Angles(rad(-10), 0, 0), -- back leg tucked under
		LeftKnee = CFrame.Angles(rad(-80), 0, 0),
	},
}
local JOINTS = {
	Root = "LowerTorso",
	Waist = "UpperTorso",
	LeftHip = "LeftUpperLeg",
	RightHip = "RightUpperLeg",
	LeftKnee = "LeftLowerLeg",
	RightKnee = "RightLowerLeg",
	LeftAnkle = "LeftFoot",
	RightAnkle = "RightFoot",
}

type Slide = {
	started: number,
	direction: Vector3,
	mover: LinearVelocity,
	attachment: Attachment,
	denied: number,
}
type Pose = { weight: number, stance: string, motors: { [string]: Motor6D }?, dust: ParticleEmitter? }

local sprintHeld = false
local padSprint = false
local crouched = false
local prone = false
local sent = { Sprint = false, Crouch = false, Prone = false } -- what the server believes
local nextSlide = 0
local slide: Slide? = nil
local localStance = "Walk" -- my own stance, predicted (the server's attribute arrives a bit later)
local defaultHipHeight: number? = nil
local poses: { [Model]: Pose } = setmetatable({}, { __mode = "k" }) :: any
local tracks: { [string]: AnimationTrack } = {}

local function body(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

local function flatSpeed(root: BasePart): number
	local v = root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function send(action: string, on: boolean, force: boolean?)
	if force or (sent :: any)[action] ~= on then
		(sent :: any)[action] = on
		remote:FireServer(action, on)
	end
end

-- keeps the server in step with what the keys say (only sends changes)
local function sync()
	local humanoid = body()
	if not humanoid or slide then
		return
	end
	local sprint = (sprintHeld or padSprint)
		and not crouched
		and not prone
		and not humanoid.Sit
		and not CameraController.isAiming()
	send("Prone", prone)
	send("Crouch", crouched) -- stand up first, then sprint (the server applies them in order)
	send("Sprint", sprint)
	localStance = if prone then "Prone" elseif crouched then "Crouch" elseif sprint then "Sprint" else "Walk"
end

local function canSlide(humanoid: Humanoid, root: BasePart): boolean
	return slide == nil
		and os.clock() >= nextSlide
		and sent.Sprint
		and not crouched
		and not humanoid.Sit
		and humanoid.FloorMaterial ~= Enum.Material.Air
		and flatSpeed(root) >= Config.SlideMinSpeed
end

local function startSlide(humanoid: Humanoid, root: BasePart)
	remote:FireServer("Slide")
	local now = os.clock()
	nextSlide = now + Config.SlideCooldown
	crouched = true
	sent.Sprint = false -- this is what the server does when it allows the slide
	sent.Crouch = true

	local v = root.AssemblyLinearVelocity
	local direction = Vector3.new(v.X, 0, v.Z).Unit
	local attachment = Instance.new("Attachment")
	attachment.Name = "SlideAttachment"
	attachment.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Name = "Slide"
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane -- only along the ground: gravity still works
	mover.PrimaryTangentAxis = Vector3.xAxis
	mover.SecondaryTangentAxis = Vector3.zAxis
	mover.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	mover.MaxForce = root.AssemblyMass * 400
	mover.PlaneVelocity = Vector2.new(direction.X, direction.Z) * Config.SlideSpeed
	mover.Parent = root

	local character = humanoid.Parent :: Model
	slide = {
		started = now,
		direction = direction,
		mover = mover,
		attachment = attachment,
		denied = (character:GetAttribute("SlideDenied") :: number?) or 0,
	}
	localStance = "Slide"
end

local function endSlide(standUp: boolean)
	local current = slide
	if not current then
		return
	end
	slide = nil
	current.mover:Destroy()
	current.attachment:Destroy()
	if standUp then
		crouched = false
	end
	send("Crouch", crouched, true) -- also ends the server's slide if we stopped early
	sync()
end

local function updateSlide(dt: number, humanoid: Humanoid, root: BasePart)
	local current = slide
	if not current then
		return
	end
	local character = humanoid.Parent :: Model
	local elapsed = os.clock() - current.started
	local t = elapsed / Config.SlideDuration
	local denied = ((character:GetAttribute("SlideDenied") :: number?) or 0) ~= current.denied
	if t >= 1 or humanoid.Sit or denied then
		endSlide(false)
		return
	end

	-- steer a little towards where you push
	local move = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z)
	if move.Magnitude > 0.1 and move.Unit:Dot(current.direction) > -0.3 then
		current.direction = current.direction:Lerp(move.Unit, math.min(1, dt * 2)).Unit
	end
	-- fast at first, slows down to crouch speed
	local speed = Config.SlideSpeed + (Config.CrouchSpeed - Config.SlideSpeed) * t
	current.mover.PlaneVelocity = Vector2.new(current.direction.X, current.direction.Z) * speed

	-- ran into a wall: stop
	if elapsed > 0.15 and flatSpeed(root) < speed * 0.35 then
		endSlide(false)
	end
end

local function isR15(humanoid: Humanoid): boolean
	return humanoid.RigType == Enum.HumanoidRigType.R15
end

-- my hips go down while crouching / sliding (my character's physics run on my computer)
local function updateHipHeight(dt: number, humanoid: Humanoid)
	if not defaultHipHeight or not isR15(humanoid) then
		return
	end
	local factor = if localStance == "Slide"
		then Config.SlideHipHeight
		elseif localStance == "Crouch" then Config.CrouchHipHeight
		elseif localStance == "Prone" then Config.ProneHipHeight
		else 1
	local target = defaultHipHeight * factor
	if math.abs(humanoid.HipHeight - target) > 0.01 then
		humanoid.HipHeight += (target - humanoid.HipHeight) * math.min(1, dt * 14)
	end
end

-- optional uploaded animations (Effects.Animations) for my own character; they replicate by themselves
local function updateTracks(humanoid: Humanoid)
	for stance, id in Effects.Animations do
		if id == "" then
			continue
		end
		local track = tracks[stance]
		if not track then
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if not animator then
				continue
			end
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			local ok, loaded = pcall(function()
				return animator:LoadAnimation(animation)
			end)
			if not ok then
				warn(`[MovementController] could not load {stance} animation ({id})`)
				continue
			end
			loaded.Priority = Enum.AnimationPriority.Action
			loaded.Looped = true
			tracks[stance] = loaded
			track = loaded
		end
		local want = localStance == stance
		if want and not track.IsPlaying then
			track:Play(0.15)
		elseif not want and track.IsPlaying then
			track:Stop(0.2)
		end
	end
end

local function poseFor(character: Model): Pose
	local pose = poses[character]
	if not pose then
		pose = { weight = 0, stance = "Walk" }
		local motors = {}
		for joint, partName in JOINTS do
			local part = character:FindFirstChild(partName)
			local motor = part and part:FindFirstChild(joint)
			if motor and motor:IsA("Motor6D") then
				motors[joint] = motor
			end
		end
		-- R6 characters (or anything odd) don't get the built-in pose
		pose.motors = if motors.LeftHip and motors.RightKnee then motors else nil
		poses[character] = pose
	end
	return pose
end

local function updateDust(pose: Pose, character: Model, sliding: boolean)
	if not Effects.SlideDust then
		return
	end
	if not pose.dust and sliding then
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not (root and root:IsA("BasePart") and humanoid) then
			return
		end
		local attachment = Instance.new("Attachment")
		attachment.Name = "SlideDust"
		attachment.Position = Vector3.new(0, -root.Size.Y / 2 - humanoid.HipHeight, 0)
		attachment.Parent = root
		local dust = Instance.new("ParticleEmitter")
		dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
		dust.Color = ColorSequence.new(Color3.fromRGB(150, 138, 118))
		dust.Size = NumberSequence.new(0.6, 2.2)
		dust.Transparency = NumberSequence.new(0.45, 1)
		dust.Lifetime = NumberRange.new(0.35, 0.7)
		dust.Speed = NumberRange.new(2, 4)
		dust.SpreadAngle = Vector2.new(70, 70)
		dust.Acceleration = Vector3.new(0, 3, 0)
		dust.Rate = 45
		dust.Enabled = false
		dust.Parent = attachment
		pose.dust = dust
	end
	if pose.dust then
		pose.dust.Enabled = sliding
	end
end

-- runs after the animations each frame, so the bent legs win over the walk / run animation
local function updatePoses(dt: number)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local stance = if other == player then localStance else character:GetAttribute("Stance") :: string?
		if humanoid.Sit then
			stance = "Walk"
		end
		local pose = poseFor(character)
		updateDust(pose, character, stance == "Slide")

		local posed = stance == "Crouch" or stance == "Slide" or stance == "Prone"
		if posed and Effects.Animations[stance :: string] ~= "" then
			posed = false -- an uploaded animation does it
		end
		if posed then
			pose.stance = stance :: string
		end
		local target = if posed then 1 else 0
		pose.weight += (target - pose.weight) * math.min(1, dt * 12)
		local motors = pose.motors
		if motors and pose.weight > 0.01 then
			-- crouch-walking: the legs take short steps instead of sliding along frozen
			local step = 0
			if pose.stance == "Crouch" and humanoid.MoveDirection.Magnitude > 0.1 then
				step = math.sin(os.clock() * 7) * 18
			end
			for joint, angle in POSES[pose.stance] do
				local motor = motors[joint]
				if motor then
					if step ~= 0 then
						local swing = if joint == "LeftHip"
							then step
							elseif joint == "RightHip" then -step
							elseif joint == "LeftKnee" then -math.max(0, step)
							elseif joint == "RightKnee" then -math.max(0, -step)
							else 0
						angle *= CFrame.Angles(rad(swing), 0, 0)
					end
					motor.Transform = motor.Transform:Lerp(angle, pose.weight)
				end
			end
		end
	end
end

local function onCharacter(character: Model)
	slide = nil -- its parts went with the old character
	crouched = false
	prone = false
	padSprint = false
	sent.Sprint = false
	sent.Crouch = false
	localStance = "Walk"
	defaultHipHeight = nil
	table.clear(tracks)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	-- the avatar's scale can change the hip height while it loads (nothing lowers it before this)
	task.wait(1)
	if humanoid.Parent then
		defaultHipHeight = humanoid.HipHeight
	end
end

local function onSprint(_, state: Enum.UserInputState, input: InputObject)
	if input.KeyCode == Enum.KeyCode.ButtonL3 then
		if state == Enum.UserInputState.Begin then
			padSprint = not padSprint
			if padSprint and (crouched or prone) and not slide then
				crouched = false -- sprinting stands you up
				prone = false
			end
		end
	else
		sprintHeld = state == Enum.UserInputState.Begin
		if sprintHeld and (crouched or prone) and not slide then
			crouched = false
			prone = false
		end
	end
	sync()
	return Enum.ContextActionResult.Pass -- other things may also listen to Shift
end

local function onCrouch(_, state: Enum.UserInputState)
	local humanoid, root = body()
	if state ~= Enum.UserInputState.Begin or not humanoid or not root or humanoid.Sit then
		return Enum.ContextActionResult.Pass
	end
	if slide then
		return Enum.ContextActionResult.Sink
	end
	if prone then
		prone = false
		crouched = true -- from lying down you get up to a crouch
	elseif crouched then
		crouched = false
	elseif canSlide(humanoid, root) then
		startSlide(humanoid, root)
		return Enum.ContextActionResult.Sink
	else
		crouched = true
	end
	sync()
	return Enum.ContextActionResult.Sink
end

local function onProne(_, state: Enum.UserInputState)
	local humanoid = body()
	if state ~= Enum.UserInputState.Begin or not humanoid or humanoid.Sit or slide then
		return Enum.ContextActionResult.Pass
	end
	prone = not prone
	crouched = false
	sync()
	return Enum.ContextActionResult.Sink
end

function MovementController.init()
	ContextActionService:BindAction("HC_Prone", onProne, false, Enum.KeyCode.X, Enum.KeyCode.ButtonY)
	ContextActionService:BindAction(
		"HC_Sprint",
		onSprint,
		false,
		Enum.KeyCode.LeftShift,
		Enum.KeyCode.ButtonL3
	)
	ContextActionService:BindAction(
		"HC_Crouch",
		onCrouch,
		false,
		Enum.KeyCode.C,
		Enum.KeyCode.LeftControl,
		Enum.KeyCode.ButtonB
	)

	UserInputService.JumpRequest:Connect(function()
		if slide then
			endSlide(true)
		elseif crouched or prone then
			crouched = false
			prone = false
			sync()
		end
	end)

	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)

	RunService.Heartbeat:Connect(function(dt)
		local humanoid, root = body()
		if not humanoid or not root then
			return
		end
		if padSprint and humanoid.MoveDirection.Magnitude < 0.1 then
			padSprint = false -- gamepad sprint ends when you let go of the stick
		end
		updateSlide(dt, humanoid, root)
		sync()
		updateHipHeight(dt, humanoid)
		updateTracks(humanoid)
	end)
	RunService.Stepped:Connect(function(_, dt)
		updatePoses(dt)
	end)
end

return MovementController
