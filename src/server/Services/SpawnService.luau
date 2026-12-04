--[[
	SpawnService
	Characters no longer respawn by themselves (Players.CharacterAutoLoads is off).
	  Joining   you are in the main menu (no character) until you press PLAY GAME: random spot
	  Dying     the death screen shows Life #, cause of death, days survived, and lets you pick:
	              "Spawn at banner"  your faction's banner, if it exists, after BannerRespawnDelay
	                                 seconds, and not more often than BannerSpawnCooldown
	              "Spawn randomly"   any time
	There is no automatic respawn: you stay on the death screen until you choose.
	The client only ASKS (SpawnRequest); the server checks the timers and picks the spot.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local FactionConfig = require(Shared.Config.Factions)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local ProfileService = require(Server.Services.ProfileService)
local FactionService = require(Server.Services.FactionService)
local BannerService = require(Server.Services.BannerService)

local SpawnService = {}

local diedAt: { [Player]: number } = {}
local lastBannerSpawn: { [Player]: number } = {}
local lifeStart: { [Player]: number } = {}
local spawning: { [Player]: boolean } = {}
local inMenu: { [Player]: boolean } = {} -- joined, hasn't pressed PLAY GAME yet
local deathRemote = Remotes.event("DeathInfo")
local rng = Random.new()

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundAt(x: number, z: number): Vector3?
	local ignore: { Instance } = {}
	for _, name in { "Zombies", "ClientFx", "GroundItems", "Bodies", "Banners" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			table.insert(ignore, found)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), groundParams)
	if not result or result.Material == Enum.Material.Water then
		return nil
	end
	return result.Position
end

local function randomSpot(): Vector3
	local tagged = CollectionService:GetTagged("RandomSpawn")
	if #tagged > 0 then
		local spot = tagged[rng:NextInteger(1, #tagged)]
		if spot:IsA("BasePart") then
			return spot.Position
		end
	end
	local radius = if RunService:IsStudio()
		then GameConfig.Spawn.StudioRandomRadius
		else GameConfig.Spawn.RandomRadius
	for _ = 1, 20 do
		local angle, distance = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, radius)
		local ground = groundAt(math.cos(angle) * distance, math.sin(angle) * distance)
		if ground then
			return ground
		end
	end
	return Vector3.new(0, 5, 0)
end

-- Seconds until this player may use the banner (0 = now), or nil if there is no banner for them.
local function bannerWait(player: Player): number?
	local factionId = FactionService.getFactionId(player)
	if not (factionId and BannerService.position(factionId)) then
		return nil
	end
	local now = os.clock()
	local afterDeath = FactionConfig.BannerRespawnDelay - (now - (diedAt[player] or now))
	local cooldown = FactionConfig.BannerSpawnCooldown - (now - (lastBannerSpawn[player] or -math.huge))
	return math.max(0, afterDeath, cooldown)
end

local function spawnAt(player: Player, position: Vector3)
	if spawning[player] then
		return
	end
	spawning[player] = true
	diedAt[player] = nil
	player:LoadCharacter()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- spawn protection: nobody can hurt you for a while (it ends early when you shoot)
		humanoid:SetAttribute(
			"ProtectedUntil",
			workspace:GetServerTimeNow() + GameConfig.Spawn.ProtectionSeconds
		)
	end
	if character then
		character:PivotTo(
			CFrame.new(position + Vector3.new(0, 3.5, 0))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		)
	end
	lifeStart[player] = os.clock()
	spawning[player] = false
end

local function onSpawnRequest(player: Player, mode: string)
	if mode == "Play" then
		if inMenu[player] and not spawning[player] then
			inMenu[player] = nil
			spawnAt(player, randomSpot())
		end
		return
	end
	if not diedAt[player] or spawning[player] then
		return -- only dead players choose where to spawn
	end
	if mode == "Banner" then
		local wait = bannerWait(player)
		local factionId = FactionService.getFactionId(player)
		local bannerPosition = factionId and BannerService.position(factionId)
		if wait == nil or wait > 0 or not bannerPosition then
			return
		end
		lastBannerSpawn[player] = os.clock()
		-- next to the banner, not on top of it
		local angle = rng:NextNumber(0, math.pi * 2)
		local spot = groundAt(bannerPosition.X + math.cos(angle) * 5, bannerPosition.Z + math.sin(angle) * 5)
		spawnAt(player, spot or bannerPosition)
	else
		spawnAt(player, randomSpot())
	end
end

local function daysSurvived(player: Player): number
	local dayLength = (GameConfig.DayNight.DayMinutes + GameConfig.DayNight.NightMinutes) * 60
	return math.floor((os.clock() - (lifeStart[player] or os.clock())) / dayLength)
end

local function onDied(player: Player, humanoid: Humanoid)
	diedAt[player] = os.clock()
	local cause = humanoid:GetAttribute("LastDamageCause") or "Unknown"
	local days = daysSurvived(player)
	local lives = 0
	ProfileService.update(player.UserId, function(profile)
		profile.lives += 1
		lives = profile.lives
	end)
	deathRemote:FireClient(player, {
		life = math.max(lives, 1),
		cause = cause,
		days = days,
		bannerWait = bannerWait(player), -- nil = no banner
	})
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			onDied(player, humanoid)
		end)
	end)
	ProfileService.get(player) -- load lives early
	inMenu[player] = true -- the main menu's PLAY GAME spawns you (SpawnRequest "Play")
end

function SpawnService.init()
	Guard.connect(Remotes.event("SpawnRequest"), {
		name = "SpawnRequest",
		rate = 2,
		burst = 4,
		args = { Guard.Check.enum({ "Play", "Banner", "Random" }) },
	}, onSpawnRequest)
end

function SpawnService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		diedAt[player] = nil
		lastBannerSpawn[player] = nil
		lifeStart[player] = nil
		spawning[player] = nil
		inMenu[player] = nil
	end)
end

return SpawnService
