--[[
	MovementService
	Sprint, crouch and sliding. The SERVER sets every player's WalkSpeed; the client only asks.

	  Sprint  hold Shift / L3          WalkSpeed = Movement.SprintSpeed
	  Crouch  C or Ctrl / B (toggle)   WalkSpeed = Movement.CrouchSpeed
	  Slide   crouch while sprinting   a short burst along the ground, then you are crouched

	Your own client moves the slide (on Roblox your character is simulated by your computer, which is
	why it feels instant). The server only allows a slide when you really are sprinting on the ground
	with the cooldown ready, and tells everyone with the character attribute "Stance"
	("Walk" / "Sprint" / "Crouch" / "Slide"), which every client uses for poses and dust.
	MovementService.maxSpeed(player) is how fast a player may legitimately move right now: the
	movement anti-cheat (speed / teleport / noclip, next on the roadmap) checks against it.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)

local Config = GameConfig.Movement
local SLIDE_GRACE = 0.5 -- seconds after a slide that its speed is still allowed (lag)
local SLIDE_SPEED_TOLERANCE = 0.6 -- the server sees your speed a little late: accept 60 % of SlideMinSpeed

type State = {
	sprint: boolean,
	crouch: boolean,
	prone: boolean,
	slideUntil: number,
	nextSlide: number,
	slideId: number,
	fastUntil: number, -- slide speed is allowed until here (stays even if the slide is cut short)
}

local states: { [Player]: State } = {}

local MovementService = {}

local function bodyOf(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

local function stanceOf(state: State): string
	if os.clock() < state.slideUntil then
		return "Slide"
	elseif state.prone then
		return "Prone"
	elseif state.crouch then
		return "Crouch"
	elseif state.sprint then
		return "Sprint"
	end
	return "Walk"
end

local function apply(player: Player)
	local state = states[player]
	local humanoid = bodyOf(player)
	if not state or not humanoid then
		return
	end
	local stance = stanceOf(state)
	humanoid.WalkSpeed = if stance == "Sprint"
		then Config.SprintSpeed
		elseif stance == "Walk" then Config.WalkSpeed
		elseif stance == "Prone" then Config.ProneSpeed
		else Config.CrouchSpeed
	local character = humanoid.Parent :: Model
	if character:GetAttribute("Stance") ~= stance then
		character:SetAttribute("Stance", stance)
	end
end

local function deny(player: Player)
	-- tells the client to stop the slide it already started on its screen
	local character = player.Character
	if character then
		character:SetAttribute("SlideDenied", ((character:GetAttribute("SlideDenied") :: number?) or 0) + 1)
	end
end

local function trySlide(player: Player, state: State)
	local humanoid, root = bodyOf(player)
	local now = os.clock()
	if not humanoid or not root then
		return deny(player)
	end
	local velocity = root.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local allowed = state.sprint
		and not state.crouch
		and now >= state.nextSlide
		and not humanoid.Sit
		and humanoid.FloorMaterial ~= Enum.Material.Air
		and flatSpeed >= Config.SlideMinSpeed * SLIDE_SPEED_TOLERANCE
	if not allowed then
		return deny(player)
	end

	state.slideId += 1
	local slideId = state.slideId
	state.slideUntil = now + Config.SlideDuration
	state.fastUntil = state.slideUntil + SLIDE_GRACE
	state.nextSlide = now + Config.SlideCooldown
	state.sprint = false
	state.crouch = true -- you end the slide crouched
	apply(player)
	task.delay(Config.SlideDuration, function()
		if states[player] == state and state.slideId == slideId then
			apply(player)
		end
	end)
end

local function onAction(player: Player, action: string, on: boolean?)
	local state = states[player]
	if not state then
		return
	end
	if action == "Slide" then
		trySlide(player, state)
		return
	end
	if os.clock() < state.slideUntil then
		-- the slide finishes on its own; a jump on the client ends it early and sends Crouch/Sprint
		state.slideUntil = 0
	end
	if action == "Prone" then
		state.prone = on == true
		if state.prone then
			state.sprint = false
			state.crouch = false
		end
	elseif action == "Sprint" then
		state.sprint = on == true
		if state.sprint then
			state.crouch = false -- sprinting stands you up
			state.prone = false
		end
	elseif action == "Crouch" then
		state.crouch = on == true
		if state.crouch then
			state.sprint = false
			state.prone = false
		end
	end
	apply(player)
end

-- How fast this player may be moving right now (studs/s, flat), for the movement anti-cheat.
function MovementService.maxSpeed(player: Player): number
	local state = states[player]
	if state and os.clock() < state.fastUntil then
		return Config.SlideSpeed
	end
	return Config.SprintSpeed
end

function MovementService.stance(player: Player): string
	local state = states[player]
	return if state then stanceOf(state) else "Walk"
end

local function onPlayerAdded(player: Player)
	states[player] = {
		sprint = false,
		crouch = false,
		prone = false,
		slideUntil = 0,
		nextSlide = 0,
		slideId = 0,
		fastUntil = 0,
	}
	player.CharacterAdded:Connect(function(character)
		local state = states[player]
		if not state then
			return
		end
		state.sprint = false
		state.crouch = false
		state.prone = false
		state.slideUntil = 0
		character:WaitForChild("Humanoid", 10)
		apply(player)
	end)
end

function MovementService.init()
	Guard.connect(Remotes.event("MovementAction"), {
		name = "MovementAction",
		rate = 10, -- key mashing must not count as spam
		burst = 20,
		args = {
			Guard.Check.enum({ "Sprint", "Crouch", "Slide", "Prone" }),
			Guard.Check.optional(Guard.Check.boolean()),
		},
	}, onAction)
end

function MovementService.start()
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return MovementService
