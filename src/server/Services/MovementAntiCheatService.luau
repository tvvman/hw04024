--[[
	MovementAntiCheatService  (core rule: the server checks movement)
	Your character is moved by your own computer (that's how Roblox works), so the server checks the
	result every CHECK_INTERVAL seconds:

	  Speed     moved further than MovementService.maxSpeed allows (sprint / slide aware) + lag slack
	  Teleport  jumped more than TELEPORT_STUDS in one check
	  Noclip    the straight path from the last good spot goes through a wall (a solid part >= 6 studs tall)
	  Fly       in the air for more than FLY_SECONDS without coming down

	Caught -> rubber-band: you're put back on your last good spot, and a strike goes to the FlagLog
	(admins see it in the admin panel, F2). Seated players (vehicles) are checked by VehicleService.
	Server moves (spawning, banner respawn, admin teleports) call MovementAntiCheatService.allow(player).
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Server = script.Parent.Parent
local FlagLog = require(Server.Security.FlagLog)
local MovementService = require(Server.Services.MovementService)

local CHECK_INTERVAL = 0.5
local SPEED_SLACK = 1.35 -- allowed speed x this (network jitter)
local SPEED_EXTRA = 6 -- + this many studs per check
local TELEPORT_STUDS = 80
local FLY_SECONDS = 3.5
local WALL_HEIGHT = 6
local FALL_SPEED_OK = 60 -- falling fast is fine (gravity), only sideways speed is checked

type Track = {
	lastGood: CFrame?,
	lastPos: Vector3?,
	lastTime: number,
	airSince: number?,
	airY: number?,
	graceUntil: number,
}

local MovementAntiCheatService = {}

local tracks: { [Player]: Track } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- A move the SERVER made (spawn, teleport): don't treat it as cheating.
function MovementAntiCheatService.allow(player: Player, seconds: number?)
	local track = tracks[player]
	if track then
		track.lastPos = nil
		track.lastGood = nil
		track.graceUntil = os.clock() + (seconds or 2)
	end
end

local function rubberBand(player: Player, track: Track, root: BasePart, category: string, details: string)
	FlagLog.strike(player, category, details)
	local character = player.Character
	if character and track.lastGood then
		character:PivotTo(track.lastGood)
		root.AssemblyLinearVelocity = Vector3.zero
		track.lastPos = track.lastGood.Position
	end
end

local function wallBetween(character: Model, from: Vector3, to: Vector3): BasePart?
	local ignore: { Instance } = { character }
	for _, name in { "Zombies", "GroundItems", "Bodies", "ClientFx", "SupplyDrops", "Vehicles" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			table.insert(ignore, found)
		end
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(from, to - from, params)
	local hit = result and result.Instance
	if
		hit
		and hit:IsA("BasePart")
		and hit ~= Workspace.Terrain -- walking over a hill is fine
		and hit.CanCollide
		and hit.Size.Y >= WALL_HEIGHT
		and hit.Name ~= "Door"
	then
		return hit
	end
	return nil
end

local function check(player: Player, track: Track, now: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and humanoid and root and root:IsA("BasePart")) or humanoid.Health <= 0 then
		track.lastPos, track.lastGood = nil, nil
		return
	end
	if humanoid.Sit or now < track.graceUntil or character:GetAttribute("AdminNoclip") then
		track.lastPos, track.lastGood = nil, nil
		return
	end
	local position = root.Position
	local last = track.lastPos
	local elapsed = now - track.lastTime
	track.lastTime = now
	if not last then
		track.lastPos = position
		track.lastGood = root.CFrame
		return
	end

	local flat = Vector3.new(position.X - last.X, 0, position.Z - last.Z).Magnitude
	-- teleport
	if (position - last).Magnitude > TELEPORT_STUDS then
		rubberBand(
			player,
			track,
			root,
			"Teleport",
			string.format("moved %.0f studs in %.1f s", (position - last).Magnitude, elapsed)
		)
		return
	end
	-- speed (sideways only; falling is gravity)
	local allowed = MovementService.maxSpeed(player) * SPEED_SLACK * elapsed + SPEED_EXTRA
	if flat > allowed then
		rubberBand(
			player,
			track,
			root,
			"Speed",
			string.format("%.0f studs in %.1f s (allowed %.0f)", flat, elapsed, allowed)
		)
		return
	end
	-- noclip
	if flat > 1.5 then
		local wall = wallBetween(character, last, position)
		if wall then
			rubberBand(player, track, root, "Noclip", "went through " .. wall:GetFullName())
			return
		end
	end
	-- fly: in the air too long and not coming down
	local inAir = humanoid.FloorMaterial == Enum.Material.Air
	if inAir then
		if not track.airSince then
			track.airSince, track.airY = now, position.Y
		elseif now - track.airSince > FLY_SECONDS and position.Y >= (track.airY or position.Y) - 2 then
			track.airSince = nil
			rubberBand(player, track, root, "Fly", string.format("in the air for %.1f s", FLY_SECONDS))
			return
		end
		if root.AssemblyLinearVelocity.Y < -FALL_SPEED_OK then
			track.airSince = nil -- really falling
		end
	else
		track.airSince = nil
		track.lastGood = root.CFrame -- only standing spots are "good"
	end
	track.lastPos = position
end

function MovementAntiCheatService.start()
	local function add(player: Player)
		tracks[player] = { lastTime = os.clock(), graceUntil = os.clock() + 3 }
		player.CharacterAdded:Connect(function(character)
			MovementAntiCheatService.allow(player, 3)
			local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
			if humanoid then
				-- getting into / out of a moving vehicle is not cheating
				humanoid.Seated:Connect(function()
					MovementAntiCheatService.allow(player, 2)
				end)
			end
		end)
	end
	for _, player in Players:GetPlayers() do
		add(player)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			local now = os.clock()
			for player, track in tracks do
				local ok, err = pcall(check, player, track, now)
				if not ok then
					warn("[AntiCheat] " .. tostring(err))
				end
			end
		end
	end)
end

return MovementAntiCheatService
