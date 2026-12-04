--[[
	WeaponAnimator
	Plays the gun animations on YOUR character. Roblox automatically shows animations played on
	your own character to everyone else, so no server code is needed (and they change nothing
	about hits: the server ignores animations completely).

	Animation ids come from Weapons.luau  ->  animations = { idle, aim, reload, fire }.
	Leave an id "" and that animation is skipped. If `fire` is empty, a small code-driven
	recoil kick of the gun is used instead so shooting still feels punchy.

	Priorities (higher wins where they animate the same joints):
	  idle   Action    looped   gun held at the ready
	  aim    Action2   looped   gun raised to the eye (right mouse / L2)
	  reload Action3   once     speed is matched to the weapon's reloadTime
	  fire   Action4   once     short recoil
	See docs/03-VISUALS.md for how to make them in the Animation Editor.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Weapons = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Weapons)

local player = Players.LocalPlayer

local PRIORITIES = {
	idle = Enum.AnimationPriority.Action,
	aim = Enum.AnimationPriority.Action2,
	reload = Enum.AnimationPriority.Action3,
	fire = Enum.AnimationPriority.Action4,
}
local LOOPED = { idle = true, aim = true }

local WeaponAnimator = {}

local tracks: { [string]: AnimationTrack } = {}
local currentTool: Tool? = nil
local baseGrip: CFrame? = nil
local kick = 0 -- procedural recoil amount, decays to 0

local function getAnimator(): Animator?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid:FindFirstChildOfClass("Animator")
end

local function stopAll()
	for _, track in tracks do
		track:Stop(0.15)
		track:Destroy()
	end
	table.clear(tracks)
end

function WeaponAnimator.equip(tool: Tool, def: Weapons.WeaponDef)
	WeaponAnimator.unequip()
	currentTool = tool
	baseGrip = tool.Grip
	kick = 0

	local animator = getAnimator()
	if not animator then
		return
	end

	for name, id in def.animations do
		if id ~= "" then
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			local ok, track = pcall(function()
				return animator:LoadAnimation(animation)
			end)
			if ok and track then
				track.Priority = PRIORITIES[name] or Enum.AnimationPriority.Action
				track.Looped = LOOPED[name] == true
				tracks[name] = track
			else
				warn(`[WeaponAnimator] could not load {def.id}.{name} ({id}): {track}`)
			end
		end
	end

	if tracks.idle then
		tracks.idle:Play(0.2)
	end
end

function WeaponAnimator.unequip()
	stopAll()
	if currentTool and baseGrip then
		currentTool.Grip = baseGrip
	end
	currentTool = nil
	baseGrip = nil
end

function WeaponAnimator.setAiming(aiming: boolean)
	local track = tracks.aim
	if not track then
		return
	end
	if aiming and not track.IsPlaying then
		track:Play(0.15)
	elseif not aiming and track.IsPlaying then
		track:Stop(0.15)
	end
end

function WeaponAnimator.playReload(duration: number)
	local track = tracks.reload
	if not track then
		return
	end
	track:Play(0.1)
	-- stretch / squeeze the animation so it ends exactly when the server finishes the reload
	if track.Length > 0 then
		track:AdjustSpeed(track.Length / duration)
	end
end

function WeaponAnimator.stopReload()
	local track = tracks.reload
	if track and track.IsPlaying then
		track:Stop(0.1)
	end
end

function WeaponAnimator.fire(strength: number)
	local track = tracks.fire
	if track then
		track:Play(0.02)
	else
		kick = math.min(kick + strength, 1.5)
	end
end

function WeaponAnimator.init()
	-- Procedural recoil: push the gun back and tilt the barrel up for a moment.
	-- Changing Tool.Grip on the client only moves the gun on this screen.
	RunService.RenderStepped:Connect(function(dt)
		local tool, grip = currentTool, baseGrip
		if not (tool and grip) or tracks.fire then
			return
		end
		if kick > 0.001 then
			kick = math.max(0, kick - dt * kick * 14 - dt * 0.5)
			tool.Grip = grip * CFrame.new(0, 0, -0.35 * kick) * CFrame.Angles(math.rad(-9 * kick), 0, 0)
		elseif tool.Grip ~= grip then
			tool.Grip = grip
		end
	end)
end

return WeaponAnimator
