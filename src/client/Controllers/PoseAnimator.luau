--[[
	PoseAnimator  (animations made by code: no uploaded animation ids needed)
	Runs on every screen, after Roblox's own animations each frame, and bends R15 joints:
	  Gun hold   anyone holding a gun: both hands on it (rifle: left hand on the front,
	             pistol: two-handed grip); reloading: the left hand goes down to the magazine
	  Recoil     your own shots kick your arms up a little (PoseAnimator.kick)
	  Zombies    arms reaching forward with a slow uneven sway; a sweeping swing when they attack
	             (the server sets the "AttackAt" attribute on the zombie's Humanoid)
	If you upload real animations (Weapons.luau animations / Zombies.luau Animations), those play
	underneath and this only adds the arm poses. Far-away characters are skipped.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Weapons = require(Shared.Config.Weapons)

local player = Players.LocalPlayer
local rad = math.rad
local MAX_DISTANCE = 160
local PISTOLS = { Pistol = true, M1911 = true, HandCannon = true, Revolver = true }

local PoseAnimator = {}

type Joints = { [string]: Motor6D }
local jointCache: { [Model]: Joints } = setmetatable({}, { __mode = "k" }) :: any
local weights: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local kick = 0

local JOINTS = {
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	Neck = "Head",
}

local function jointsOf(model: Model): Joints?
	local cached = jointCache[model]
	if cached then
		return cached
	end
	local joints = {}
	for joint, partName in JOINTS do
		local part = model:FindFirstChild(partName)
		local motor = part and part:FindFirstChild(joint)
		if motor and motor:IsA("Motor6D") then
			joints[joint] = motor
		end
	end
	if not (joints.RightShoulder and joints.LeftShoulder) then
		return nil -- not R15
	end
	jointCache[model] = joints
	return joints
end

local function pose(joints: Joints, targets: { [string]: CFrame }, weight: number)
	for name, target in targets do
		local motor = joints[name]
		if motor then
			motor.Transform = motor.Transform:Lerp(target, weight)
		end
	end
end

-- Your own shot: arms kick up (amount = the gun's recoil kick).
function PoseAnimator.kick(amount: number)
	kick = math.min(kick + amount * 2.2, 14)
end

-- melee: weapon held up by the shoulder; a swing (character "SwingAt") chops it down across
local SWING_TIME = 0.32
local function meleePose(tool: Tool): { [string]: CFrame }?
	if not tool:GetAttribute("MeleeId") then
		return nil
	end
	local character = tool.Parent
	local swingAt = character and (character:GetAttribute("SwingAt") :: number?)
	local since = if swingAt then workspace:GetServerTimeNow() - swingAt else math.huge
	if since >= 0 and since < SWING_TIME then
		local p = since / SWING_TIME
		local wind = math.clamp(p / 0.25, 0, 1) -- raise
		local chop = math.clamp((p - 0.25) / 0.45, 0, 1) -- bring it down
		local angle = 70 + wind * 80 - chop * 140
		return {
			RightShoulder = CFrame.Angles(rad(angle), rad(10 - chop * 30), rad(-20 + chop * 25)),
			Waist = CFrame.Angles(0, rad(-15 + chop * 30), 0),
		}
	end
	return { RightShoulder = CFrame.Angles(rad(70), rad(10), rad(-20)) }
end

local function gunPose(tool: Tool, isMe: boolean, t: number): { [string]: CFrame }?
	local def = Weapons.get(tool:GetAttribute("WeaponId") :: string)
	if not def then
		return meleePose(tool)
	end
	local up = if isMe then kick else 0
	local reloading = tool:GetAttribute("Action") == "Reloading"
	local targets: { [string]: CFrame }
	if PISTOLS[def.id] then
		targets = {
			RightShoulder = CFrame.Angles(rad(86 + up), rad(18), 0),
			RightElbow = CFrame.Angles(rad(4), 0, 0),
			LeftShoulder = CFrame.Angles(rad(84 + up), rad(-32), 0),
			LeftElbow = CFrame.Angles(rad(12), 0, 0),
		}
	else
		targets = {
			RightShoulder = CFrame.Angles(rad(78 + up), rad(14), 0),
			RightElbow = CFrame.Angles(rad(22), 0, 0),
			LeftShoulder = CFrame.Angles(rad(86 + up), rad(-38), 0),
			LeftElbow = CFrame.Angles(rad(14), 0, 0),
		}
	end
	if reloading then
		local wave = math.sin(t * 6) * 10
		targets.LeftShoulder = CFrame.Angles(rad(38 + wave), rad(-22), 0)
		targets.LeftElbow = CFrame.Angles(rad(55), 0, 0)
		targets.Neck = CFrame.Angles(rad(-12), 0, 0) -- looking down at the gun
	end
	return targets
end

local function zombiePose(humanoid: Humanoid, seed: number, t: number): { [string]: CFrame }
	local attackAt = humanoid:GetAttribute("AttackAt") :: number?
	local since = if attackAt then Workspace:GetServerTimeNow() - attackAt else math.huge
	if since >= 0 and since < 0.45 then
		-- swing: arms come down from high up
		local p = since / 0.45
		local angle = 120 - p * 110
		return {
			RightShoulder = CFrame.Angles(rad(angle), rad(10), 0),
			LeftShoulder = CFrame.Angles(rad(angle - 10), rad(-10), 0),
			RightElbow = CFrame.Angles(rad(20), 0, 0),
			LeftElbow = CFrame.Angles(rad(25), 0, 0),
		}
	end
	local sway = math.sin(t * 1.3 + seed) * 8
	local sway2 = math.sin(t * 1.1 + seed * 2) * 8
	return {
		RightShoulder = CFrame.Angles(rad(68 + sway), rad(8), rad(sway2 * 0.5)),
		LeftShoulder = CFrame.Angles(rad(62 + sway2), rad(-8), rad(-sway * 0.5)),
		RightElbow = CFrame.Angles(rad(12 + sway * 0.5), 0, 0),
		LeftElbow = CFrame.Angles(rad(18), 0, 0),
		Neck = CFrame.Angles(rad(-8 + sway2 * 0.4), 0, rad(sway * 0.6)),
	}
end

local function blend(model: Model, want: boolean, dt: number): number
	local w = weights[model] or 0
	w += ((if want then 1 else 0) - w) * math.min(1, dt * 10)
	weights[model] = w
	return w
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position or Vector3.zero
	local t = os.clock()
	kick -= kick * math.min(1, dt * 12)

	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (character and root and root:IsA("BasePart") and humanoid) or humanoid.Health <= 0 then
			continue
		end
		if (root.Position - eye).Magnitude > MAX_DISTANCE then
			continue
		end
		local joints = jointsOf(character)
		if not joints then
			continue
		end
		local tool = character:FindFirstChildOfClass("Tool")
		local targets = if tool and not humanoid.Sit then gunPose(tool, other == player, t) else nil
		local emote = character:GetAttribute("Emote") :: string?
		if emote and not tool then
			local wave = math.sin(t * 8)
			local poses: { [string]: { [string]: CFrame } } = {
				Wave = {
					RightShoulder = CFrame.Angles(rad(160), 0, rad(wave * 20)),
					RightElbow = CFrame.Angles(rad(20), 0, 0),
				},
				Salute = {
					RightShoulder = CFrame.Angles(rad(100), rad(-40), rad(-20)),
					RightElbow = CFrame.Angles(rad(120), 0, 0),
				},
				Point = { RightShoulder = CFrame.Angles(rad(90), rad(5), 0) },
				HandsUp = {
					RightShoulder = CFrame.Angles(rad(170), 0, rad(-10)),
					LeftShoulder = CFrame.Angles(rad(170), 0, rad(10)),
					RightElbow = CFrame.Angles(rad(15), 0, 0),
					LeftElbow = CFrame.Angles(rad(15), 0, 0),
				},
				Shrug = {
					RightShoulder = CFrame.Angles(rad(20), 0, rad(-25)),
					LeftShoulder = CFrame.Angles(rad(20), 0, rad(25)),
					RightElbow = CFrame.Angles(rad(70), 0, 0),
					LeftElbow = CFrame.Angles(rad(70), 0, 0),
					Neck = CFrame.Angles(0, 0, rad(10)),
				},
				Sit = {
					RightShoulder = CFrame.Angles(rad(15), 0, 0),
					LeftShoulder = CFrame.Angles(rad(15), 0, 0),
				},
			}
			targets = poses[emote]
		end
		if not tool and not humanoid.Sit and not emote then
			-- fists: a quick jab with the right arm when "SwingAt" is fresh
			local swingAt = character:GetAttribute("SwingAt") :: number?
			local since = if swingAt then workspace:GetServerTimeNow() - swingAt else math.huge
			if since >= 0 and since < 0.25 then
				local reach = math.sin(since / 0.25 * math.pi)
				targets = {
					RightShoulder = CFrame.Angles(rad(40 + reach * 50), rad(-10), 0),
					RightElbow = CFrame.Angles(rad(60 - reach * 60), 0, 0),
				}
			end
		end
		local w = blend(character, targets ~= nil, dt)
		if targets and w > 0.01 then
			pose(joints, targets, w)
		end
	end

	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		for index, zombie in zombies:GetChildren() do
			if not zombie:IsA("Model") then
				continue
			end
			local humanoid = zombie:FindFirstChildOfClass("Humanoid")
			local root = zombie:FindFirstChild("HumanoidRootPart")
			if not (humanoid and humanoid.Health > 0 and root and root:IsA("BasePart")) then
				continue
			end
			if (root.Position - eye).Magnitude > MAX_DISTANCE then
				continue
			end
			local joints = jointsOf(zombie)
			if joints then
				pose(joints, zombiePose(humanoid, index * 1.7, t), blend(zombie, true, dt))
			end
		end
	end
end

function PoseAnimator.init()
	RunService.Stepped:Connect(function(_, dt)
		step(dt)
	end)
end

return PoseAnimator
