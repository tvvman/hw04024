--[[
	ZombieService  (System #2: "the Hollow")
	Everything about zombies runs on the SERVER: spawning, senses, movement, attacks.
	Clients only see the result (the server owns the zombies' physics), so exploits can't teleport,
	freeze or steer them.

	Each zombie is always in one of three states:
	  Wander       shuffles around its home spot, stops now and then, groans
	  Investigate  heard something (gunshot, bottle) or was called by another zombie -> walks there
	  Chase        sees a player -> runs at them, attacks when close, calls nearby zombies (hordes)
	A chaser that loses sight of you for LoseTargetAfter seconds goes to where it last saw you,
	searches a bit, then wanders again.

	Senses:
	  Sight    in front (SightAngle), up to SightRange, needs a clear line (walls block it);
	           very close (CloseSenseRange) it notices you from any side.
	  Hearing  any NoiseService noise within its radius (gunshots use each gun's noiseRadius).

	Settings: Shared/Config/Zombies.luau.
]]

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config.Zombies)
local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)
local Island = require(game:GetService("ReplicatedStorage").Shared.World.Island)

local Server = script.Parent.Parent
local NoiseService = require(Server.Services.NoiseService)
local Damage = require(Server.Weapons.Damage)
local ZombieFactory = require(Server.Zombies.ZombieFactory)
local Ragdoll = require(Server.Zombies.Ragdoll)

type State = "Wander" | "Investigate" | "Chase"

type Zombie = {
	body: ZombieFactory.Body,
	state: State,
	home: Vector3,
	goal: Vector3?,
	target: Player?,
	lastSeen: number,
	lastKnown: Vector3?,
	idleUntil: number,
	searchUntil: number,
	nextThink: number,
	lastAttack: number,
	nextGroan: number,
	farSince: number?,
	-- pathfinding
	path: { PathWaypoint }?,
	pathIndex: number,
	pathGoal: Vector3?,
	pathPending: boolean,
	nextPathTime: number,
	-- stuck detection
	lastPosition: Vector3,
	lastMoveCheck: number,
	label: TextLabel?,
}

local ZombieService = {}
local killedCallbacks: { (Player) -> () } = {}

-- run(player) whenever a player kills a zombie (quests, stats)
function ZombieService.onKilled(run: (Player) -> ())
	table.insert(killedCallbacks, run)
end

local zombies: { Zombie } = {}
local deathCallbacks: { (Model) -> () } = {}
local folder: Folder
local rng = Random.new()
local sightCos = math.cos(math.rad(Config.SightAngle / 2))
local pathTokens = Config.MaxPathRequestsPerSecond
local debugLabels = RunService:IsStudio() and Config.DebugLabelsInStudio

---------------------------------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function livingCharacters(): { { player: Player, character: Model, root: BasePart, head: BasePart } }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local head = character and character:FindFirstChild("Head")
		if character and humanoid and humanoid.Health > 0 and root and head then
			table.insert(
				list,
				{ player = player, character = character, root = root :: BasePart, head = head :: BasePart }
			)
		end
	end
	return list
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude

-- Can this zombie see that character? (walls, buildings and terrain block the view)
local function canSee(zombie: Zombie, character: Model, targetPart: BasePart): boolean
	local from = zombie.body.head.Position
	losParams.FilterDescendantsInstances = { folder }
	local result = Workspace:Raycast(from, targetPart.Position - from, losParams)
	return result == nil or result.Instance:IsDescendantOf(character)
end

local function setState(zombie: Zombie, state: State)
	if zombie.state == state then
		return
	end
	zombie.state = state
	zombie.path = nil
	if zombie.label then
		zombie.label.Text = state
		zombie.label.TextColor3 = if state == "Chase"
			then Color3.fromRGB(230, 70, 60)
			elseif state == "Investigate" then Color3.fromRGB(230, 190, 80)
			else Color3.fromRGB(200, 200, 200)
	end
end

local function addDebugLabel(zombie: Zombie)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(110, 22)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 150
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextStrokeTransparency = 0.4
	label.TextScaled = true
	label.Font = Enum.Font.RobotoMono
	label.Text = zombie.state
	label.TextColor3 = Color3.fromRGB(200, 200, 200)
	label.Parent = gui
	gui.Parent = zombie.body.head
	zombie.label = label
end

---------------------------------------------------------------------------------------------------
-- movement
---------------------------------------------------------------------------------------------------

local function requestPath(zombie: Zombie, goal: Vector3)
	if zombie.pathPending or pathTokens < 1 then
		return
	end
	pathTokens -= 1
	zombie.pathPending = true
	zombie.pathGoal = goal
	task.spawn(function()
		local path = PathfindingService:CreatePath({
			AgentRadius = 2,
			AgentHeight = 5.5,
			AgentCanJump = true,
			WaypointSpacing = 5,
		})
		local ok = pcall(function()
			path:ComputeAsync(zombie.body.root.Position, goal)
		end)
		zombie.pathPending = false
		if ok and path.Status == Enum.PathStatus.Success then
			zombie.path = path:GetWaypoints()
			zombie.pathIndex = 2
		else
			zombie.path = nil
		end
	end)
end

-- Walks towards `goal`. Straight line when it's close or visible, a computed path otherwise.
local function moveTo(zombie: Zombie, goal: Vector3, speed: number, direct: boolean, now: number)
	local body = zombie.body
	body.humanoid.WalkSpeed = speed * ((body.model:GetAttribute("SpeedMult") :: number?) or 1)

	if direct or (flat(goal) - flat(body.root.Position)).Magnitude < 12 then
		zombie.path = nil
		body.humanoid:MoveTo(goal)
		return
	end

	local pathGoal = zombie.pathGoal
	if not zombie.path or now >= zombie.nextPathTime or (pathGoal and (pathGoal - goal).Magnitude > 10) then
		zombie.nextPathTime = now + 2
		requestPath(zombie, goal)
	end

	local path = zombie.path
	if path and zombie.pathIndex <= #path then
		local waypoint = path[zombie.pathIndex]
		if (flat(waypoint.Position) - flat(body.root.Position)).Magnitude < 3 then
			zombie.pathIndex += 1
			waypoint = path[math.min(zombie.pathIndex, #path)]
		end
		if waypoint.Action == Enum.PathWaypointAction.Jump then
			body.humanoid.Jump = true
		end
		body.humanoid:MoveTo(waypoint.Position)
	else
		body.humanoid:MoveTo(goal) -- no path yet: head that way anyway
	end
end

local function stop(zombie: Zombie)
	zombie.body.humanoid:MoveTo(zombie.body.root.Position)
end

local function checkStuck(zombie: Zombie, now: number)
	if now - zombie.lastMoveCheck < 1.5 then
		return
	end
	local position = zombie.body.root.Position
	local moved = (position - zombie.lastPosition).Magnitude
	local wantsToMove = zombie.body.humanoid.MoveDirection.Magnitude > 0.1
	if wantsToMove and moved < 0.6 then
		zombie.body.humanoid.Jump = true
		zombie.path = nil -- try a new path next time
		zombie.nextPathTime = 0
	end
	zombie.lastPosition = position
	zombie.lastMoveCheck = now
end

---------------------------------------------------------------------------------------------------
-- alerts
---------------------------------------------------------------------------------------------------

local function investigate(zombie: Zombie, position: Vector3, now: number)
	if zombie.state == "Chase" then
		return
	end
	setState(zombie, "Investigate")
	zombie.goal = position + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
	zombie.searchUntil = 0
	zombie.idleUntil = 0
	zombie.nextThink = math.min(zombie.nextThink, now + rng:NextNumber(0, 0.4))
end

-- A zombie spotted someone: nearby zombies come to help (that's how hordes form).
local function alertNeighbours(source: Zombie, position: Vector3, now: number)
	local from = source.body.root.Position
	for _, other in zombies do
		if other ~= source and (other.body.root.Position - from).Magnitude <= Config.HordeAlertRadius then
			investigate(other, position, now)
		end
	end
end

NoiseService.listen(function(position, radius, _kind)
	local now = os.clock()
	for _, zombie in zombies do
		if (zombie.body.root.Position - position).Magnitude <= radius then
			investigate(zombie, position, now)
		end
	end
end)

---------------------------------------------------------------------------------------------------
-- brain
---------------------------------------------------------------------------------------------------

local function findTarget(zombie: Zombie, characters): (any?, number)
	local root = zombie.body.root
	local look = flat(root.CFrame.LookVector)
	look = if look.Magnitude > 0 then look.Unit else Vector3.zAxis
	local best, bestDistance = nil, math.huge

	for _, entry in characters do
		local offset = entry.root.Position - root.Position
		local distance = offset.Magnitude
		if distance < bestDistance and distance <= Config.SightRange then
			local inView = distance <= Config.CloseSenseRange
			if not inView then
				local direction = flat(offset)
				inView = direction.Magnitude > 0 and look:Dot(direction.Unit) >= sightCos
			end
			-- already chasing this one? keep tracking it even if it steps slightly out of view
			if not inView and zombie.state == "Chase" and zombie.target == entry.player then
				inView = true
			end
			if inView and canSee(zombie, entry.character, entry.head) then
				best, bestDistance = entry, distance
			end
		end
	end
	return best, bestDistance
end

local function tryAttack(zombie: Zombie, entry, distance: number, now: number)
	if distance > Config.AttackRange or now - zombie.lastAttack < Config.AttackCooldown then
		return
	end
	if not canSee(zombie, entry.character, entry.root) then
		return
	end
	local humanoid = entry.character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	zombie.lastAttack = now
	local attackTrack = zombie.body.tracks.attack
	if attackTrack then
		attackTrack:Play(0.05)
	end
	ZombieFactory.playSound(zombie.body, Config.Sounds.Attack)
	zombie.body.humanoid:SetAttribute("AttackAt", workspace:GetServerTimeNow()) -- clients swing the arms
	Damage.applyEnvironment(
		humanoid,
		Config.AttackDamage * ((zombie.body.model:GetAttribute("DamageMult") :: number?) or 1),
		"Zombie"
	)
end

local function think(zombie: Zombie, now: number, characters)
	local body = zombie.body

	-- far from every player for a while -> remove (only when not hunting someone)
	local nearest = math.huge
	for _, entry in characters do
		nearest = math.min(nearest, (entry.root.Position - body.root.Position).Magnitude)
	end
	if nearest > Config.DespawnDistance and zombie.state ~= "Chase" then
		zombie.farSince = zombie.farSince or now
		if now - (zombie.farSince :: number) > Config.DespawnAfter then
			body.model:Destroy()
			return
		end
	else
		zombie.farSince = nil
	end

	-- groan now and then
	if now >= zombie.nextGroan then
		zombie.nextGroan = now + rng:NextNumber(Config.GroanIntervalMin, Config.GroanIntervalMax)
		ZombieFactory.playSound(body, Config.Sounds.Groan, 0.6)
	end

	-- sight
	local seen, distance = findTarget(zombie, characters)
	if seen then
		if zombie.state ~= "Chase" or zombie.target ~= seen.player then
			if zombie.state ~= "Chase" then
				ZombieFactory.playSound(body, Config.Sounds.Alert)
			end
			setState(zombie, "Chase")
			alertNeighbours(zombie, seen.root.Position, now)
		end
		zombie.target = seen.player
		zombie.lastSeen = now
		zombie.lastKnown = seen.root.Position
		moveTo(zombie, seen.root.Position, Config.ChaseSpeed, true, now)
		tryAttack(zombie, seen, distance, now)
		checkStuck(zombie, now)
		return
	end

	if zombie.state == "Chase" then
		if now - zombie.lastSeen > Config.LoseTargetAfter then
			zombie.target = nil
			setState(zombie, "Investigate") -- leave Chase first, or investigate() would ignore it
			investigate(zombie, zombie.lastKnown or body.root.Position, now)
		elseif zombie.lastKnown then
			-- lost sight a moment ago: run to where they were last seen
			moveTo(zombie, zombie.lastKnown, Config.ChaseSpeed, false, now)
		end
	elseif zombie.state == "Investigate" then
		local goal = zombie.goal or body.root.Position
		if (flat(goal) - flat(body.root.Position)).Magnitude < 4 then
			if zombie.searchUntil == 0 then
				zombie.searchUntil = now + rng:NextNumber(3, 6) -- look around for a bit
				stop(zombie)
			elseif now >= zombie.searchUntil then
				zombie.home = body.root.Position -- settle down here
				zombie.goal = nil
				setState(zombie, "Wander")
			end
		else
			moveTo(zombie, goal, Config.InvestigateSpeed, false, now)
		end
	else -- Wander
		if now < zombie.idleUntil then
			return
		end
		local goal = zombie.goal
		if not goal or (flat(goal) - flat(body.root.Position)).Magnitude < 3 then
			if goal and rng:NextNumber() < 0.5 then
				zombie.goal = nil
				zombie.idleUntil = now + rng:NextNumber(3, 9) -- stand still and sway
				stop(zombie)
				return
			end
			local angle = rng:NextNumber(0, math.pi * 2)
			local radius = rng:NextNumber(5, Config.WanderRadius)
			goal = zombie.home + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			zombie.goal = goal
		end
		moveTo(zombie, goal :: Vector3, Config.WanderSpeed, true, now)
	end
	checkStuck(zombie, now)
end

---------------------------------------------------------------------------------------------------
-- spawning
---------------------------------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

-- Finds solid ground below a point (terrain or a part), not water.
local function groundAt(x: number, z: number): Vector3?
	local ignore: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), groundParams)
	if not result or result.Material == Enum.Material.Water then
		return nil
	end
	return result.Position
end

local function animate(body: ZombieFactory.Body)
	local tracks = body.tracks
	local current: AnimationTrack? = nil
	local function play(track: AnimationTrack?, speed: number)
		if track ~= current then
			if current then
				current:Stop(0.25)
			end
			if track then
				track:Play(0.25)
			end
			current = track
		end
		if track then
			track:AdjustSpeed(speed)
		end
	end
	body.humanoid.Running:Connect(function(speed)
		if speed > 9 then
			play(tracks.run or tracks.walk, speed / 16)
		elseif speed > 0.5 then
			play(tracks.walk, math.max(speed / 6, 0.5))
		else
			play(tracks.idle, 1)
		end
	end)
	play(tracks.idle, 1)
end

function ZombieService.spawn(position: Vector3): Zombie?
	local body = ZombieFactory.create(position, folder)
	if not body then
		return nil
	end
	-- tougher in Yellow / Red zones (GameConfig.Zones); the zone is remembered on the model
	local zoneName = Island.zoneAt(position.X, position.Z)
	local zone = GameConfig.Zones[zoneName]
	body.model:SetAttribute("Zone", zoneName)
	local function typeStat(name: string): number
		return (body.model:GetAttribute(name) :: number?) or 1
	end
	body.model:SetAttribute("SpeedMult", zone.speed * typeStat("TypeSpeed"))
	body.model:SetAttribute("DamageMult", zone.damage * typeStat("TypeDamage"))
	body.humanoid.MaxHealth *= zone.health * typeStat("TypeHealth")
	body.humanoid.Health = body.humanoid.MaxHealth
	local now = os.clock()
	local zombie: Zombie = {
		body = body,
		state = "Wander",
		home = position,
		goal = nil,
		target = nil,
		lastSeen = 0,
		lastKnown = nil,
		idleUntil = now + rng:NextNumber(0, 3),
		searchUntil = 0,
		nextThink = now + rng:NextNumber(0, Config.ThinkInterval),
		lastAttack = 0,
		nextGroan = now + rng:NextNumber(Config.GroanIntervalMin, Config.GroanIntervalMax),
		farSince = nil,
		path = nil,
		pathIndex = 1,
		pathGoal = nil,
		pathPending = false,
		nextPathTime = 0,
		lastPosition = position,
		lastMoveCheck = now,
		label = nil,
	}
	table.insert(zombies, zombie)
	animate(body)
	if debugLabels then
		addDebugLabel(zombie)
	end

	body.humanoid.Died:Connect(function()
		local tag = body.humanoid:FindFirstChild("creator")
		local killer = tag and tag:IsA("ObjectValue") and tag.Value
		if killer and killer:IsA("Player") then
			for _, callback in killedCallbacks do
				task.spawn(callback, killer)
			end
		end
		local index = table.find(zombies, zombie)
		if index then
			table.remove(zombies, index)
		end
		if zombie.label then
			zombie.label.Parent.Parent = nil
		end
		ZombieFactory.playSound(body, Config.Sounds.Death)
		for _, track in body.tracks do
			track:Stop(0.1)
		end
		Ragdoll.apply(body.model)
		for _, callback in deathCallbacks do
			task.spawn(callback, body.model)
		end
		task.delay(Config.CorpseLifetime, function()
			body.model:Destroy()
		end)
	end)
	body.model.Destroying:Connect(function()
		local index = table.find(zombies, zombie)
		if index then
			table.remove(zombies, index)
		end
	end)
	return zombie
end

-- Spawns a group around a point. Returns how many were spawned.
function ZombieService.spawnHorde(center: Vector3, size: number): number
	local spawned = 0
	for _ = 1, size do
		local ground = groundAt(center.X + rng:NextNumber(-8, 8), center.Z + rng:NextNumber(-8, 8))
		if ground and ZombieService.spawn(ground) then
			spawned += 1
		end
	end
	return spawned
end

-- Called with the zombie's body every time one dies (LootService uses it for zombie loot).
function ZombieService.onDeath(callback: (Model) -> ())
	table.insert(deathCallbacks, callback)
end

function ZombieService.count(): number
	return #zombies
end

local function spawnTick(characters)
	if #characters == 0 or #zombies >= Config.MaxZombies then
		return
	end
	local entry = characters[rng:NextInteger(1, #characters)]
	local around = 0
	for _, zombie in zombies do
		if (zombie.body.root.Position - entry.root.Position).Magnitude < Config.SpawnDistanceMax + 40 then
			around += 1
		end
	end
	local here = GameConfig.Zones[Island.zoneAt(entry.root.Position.X, entry.root.Position.Z)]
	if around >= math.round(Config.MaxPerPlayer * here.zombies) then
		return
	end

	local angle = rng:NextNumber(0, math.pi * 2)
	local distance = rng:NextNumber(Config.SpawnDistanceMin, Config.SpawnDistanceMax)
	local x = entry.root.Position.X + math.cos(angle) * distance
	local z = entry.root.Position.Z + math.sin(angle) * distance
	-- never right next to anybody
	for _, other in characters do
		if (flat(other.root.Position) - Vector3.new(x, 0, z)).Magnitude < Config.SpawnDistanceMin then
			return
		end
	end
	local ground = groundAt(x, z)
	if not ground then
		return
	end
	local zone = GameConfig.Zones[Island.zoneAt(x, z)]
	local size = math.min(
		math.round(rng:NextInteger(Config.HordeSizeMin, Config.HordeSizeMax) * zone.zombies),
		Config.MaxZombies - #zombies
	)
	ZombieService.spawnHorde(ground, size)
end

---------------------------------------------------------------------------------------------------

function ZombieService.init()
	folder = Instance.new("Folder")
	folder.Name = "Zombies"
	folder.Parent = Workspace
end

function ZombieService.start()
	ZombieFactory.init() -- builds the body variants (takes a moment)

	local studio = RunService:IsStudio()
	local autoSpawn = not studio or Config.SpawnInStudio
	if studio and Config.TestHordeInStudio then
		local ground = groundAt(60, -150)
		if ground then
			ZombieService.spawnHorde(ground, 5)
		end
	end

	local spawnTimer = 0
	local characters = {}
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		pathTokens =
			math.min(Config.MaxPathRequestsPerSecond, pathTokens + dt * Config.MaxPathRequestsPerSecond)
		characters = livingCharacters()

		spawnTimer += dt
		if autoSpawn and spawnTimer >= Config.SpawnInterval then
			spawnTimer = 0
			spawnTick(characters)
		end

		-- each zombie thinks every ThinkInterval seconds; spread out so not all think on one frame
		for index = #zombies, 1, -1 do
			local zombie = zombies[index]
			if zombie and now >= zombie.nextThink then
				zombie.nextThink = now + Config.ThinkInterval
				if zombie.body.humanoid.Health > 0 and zombie.body.model.Parent then
					think(zombie, now, characters)
				end
			end
		end
	end)
end

return ZombieService
