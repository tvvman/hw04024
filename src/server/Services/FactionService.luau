--[[
	FactionService  (System #4)
	Factions are saved in their own DataStore, so they exist on every server. Every change is applied
	with UpdateAsync to the newest saved copy (two servers editing at once can't overwrite each
	other), then other servers are told to reload (MessagingService).

	Ranks: the owner (Leader) can create ranks and give each one permissions:
	  Invite · Kick · Place banner · Edit name/motto/icon · Manage ranks
	Ranks have an order (1 = highest). You can only kick / promote / demote people BELOW your rank.

	All text players type (names, mottos, rank names, posts) goes through Roblox's text filter
	before anyone else sees it (required by Roblox rules).

	The client only sends requests (FactionAction); everything is checked here.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.Factions)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local ProfileService = require(Server.Services.ProfileService)
local BannerService = require(Server.Services.BannerService)

type Rank = { id: string, name: string, order: number, permissions: { [string]: boolean } }
type Member = { rank: string, name: string }
type Post = { author: string, text: string, time: number }
export type Faction = {
	id: string,
	name: string,
	motto: string,
	icon: string,
	created: number,
	ownerId: number,
	ranks: { Rank },
	members: { [string]: Member }, -- key = tostring(userId)
	board: { Post },
}

local FactionService = {}

local factionStore: DataStore? = nil
local nameStore: DataStore? = nil
pcall(function()
	factionStore = DataStoreService:GetDataStore("Factions_v1")
	nameStore = DataStoreService:GetDataStore("FactionNames_v1")
end)

local cache: { [string]: Faction } = {}
local playerFaction: { [Player]: string } = {}
local invites: { [Player]: { [string]: { expires: number, from: string } } } = {}
local lastBannerPlaced: { [string]: number } = {}
local syncRemote = Remotes.event("FactionSync")
local inviteRemote = Remotes.event("FactionInvite")
local noticeRemote = Remotes.event("FactionNotice")

---------------------------------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------------------------------

local function notice(player: Player, text: string)
	noticeRemote:FireClient(player, text)
end

-- Roblox text filter. Returns nil if the text can't be shown (filter failed or empty).
local function filter(text: string, userId: number): string?
	text = (text:gsub("^%s+", ""):gsub("%s+$", ""))
	if text == "" then
		return nil
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, userId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else nil
end

local function rankOf(faction: Faction, userId: number): Rank?
	local member = faction.members[tostring(userId)]
	if not member then
		return nil
	end
	for _, rank in faction.ranks do
		if rank.id == member.rank then
			return rank
		end
	end
	return nil
end

local function can(faction: Faction, userId: number, permission: string): boolean
	local rank = rankOf(faction, userId)
	return rank ~= nil and (rank.id == "leader" or rank.permissions[permission] == true)
end

local function findRank(faction: Faction, rankId: string): Rank?
	for _, rank in faction.ranks do
		if rank.id == rankId then
			return rank
		end
	end
	return nil
end

local function lowestRank(faction: Faction): Rank
	local lowest = faction.ranks[1]
	for _, rank in faction.ranks do
		if rank.order > lowest.order then
			lowest = rank
		end
	end
	return lowest
end

local function memberCount(faction: Faction): number
	local count = 0
	for _ in faction.members do
		count += 1
	end
	return count
end

---------------------------------------------------------------------------------------------------
-- storage
---------------------------------------------------------------------------------------------------

local function load(id: string): Faction?
	if cache[id] then
		return cache[id]
	end
	local dataStore = factionStore
	if not dataStore then
		return nil
	end
	local ok, data = pcall(function()
		return dataStore:GetAsync(id)
	end)
	if ok and type(data) == "table" then
		cache[id] = data
		return data
	end
	return nil
end

-- Applies `change` to the newest copy of the faction and saves it. `change` returns an error
-- message to cancel. Returns (faction or nil, error or nil).
local function mutate(id: string, change: (Faction) -> string?): (Faction?, string?)
	local dataStore = factionStore
	if not dataStore then
		-- no DataStore (Studio without API access): work in memory only
		local faction = cache[id]
		if not faction then
			return nil, "Faction not found."
		end
		local err = change(faction)
		return if err then nil else faction, err
	end

	local failure: string? = nil
	local ok, result = pcall(function()
		return dataStore:UpdateAsync(id, function(old)
			if type(old) ~= "table" then
				failure = "Faction not found."
				return nil
			end
			failure = change(old)
			if failure then
				return nil
			end
			return old
		end)
	end)
	if not ok then
		return nil, "Couldn't save, try again."
	end
	if failure then
		return nil, failure
	end
	if result then
		cache[id] = result
		pcall(function()
			MessagingService:PublishAsync("FactionChanged", id)
		end)
	end
	return result, nil
end

local function claimName(name: string, id: string): boolean
	local key = string.lower(name)
	local dataStore = nameStore
	if not dataStore then
		for _, faction in cache do
			if string.lower(faction.name) == key and faction.id ~= id then
				return false
			end
		end
		return true
	end
	local taken = false
	local ok = pcall(function()
		dataStore:UpdateAsync(key, function(owner)
			if owner and owner ~= id then
				taken = true
				return nil
			end
			return id
		end)
	end)
	return ok and not taken
end

local function releaseName(name: string)
	local dataStore = nameStore
	if dataStore then
		pcall(function()
			dataStore:RemoveAsync(string.lower(name))
		end)
	end
end

---------------------------------------------------------------------------------------------------
-- sync to clients
---------------------------------------------------------------------------------------------------

local function setPlayerFaction(player: Player, faction: Faction?)
	if faction then
		playerFaction[player] = faction.id
		player:SetAttribute("FactionId", faction.id)
		player:SetAttribute("FactionName", faction.name)
	else
		playerFaction[player] = nil
		player:SetAttribute("FactionId", nil)
		player:SetAttribute("FactionName", nil)
	end
end

function FactionService.sync(player: Player)
	local id = playerFaction[player]
	local faction = id and cache[id]
	if not faction then
		local list = {}
		for factionId, invite in invites[player] or {} do
			if invite.expires > os.clock() and cache[factionId] then
				table.insert(
					list,
					{ factionId = factionId, name = cache[factionId].name, from = invite.from }
				)
			end
		end
		syncRemote:FireClient(player, { faction = nil, invites = list })
		return
	end

	local members = {}
	for key, member in faction.members do
		local userId = tonumber(key) :: number
		table.insert(members, {
			userId = userId,
			name = member.name,
			rank = member.rank,
			online = Players:GetPlayerByUserId(userId) ~= nil,
		})
	end
	local myRank = rankOf(faction, player.UserId)
	local permissions = {}
	for _, permission in Config.Permissions do
		permissions[permission] = can(faction, player.UserId, permission)
	end
	local cooldown =
		math.max(0, Config.BannerPlaceCooldown - (os.clock() - (lastBannerPlaced[faction.id] or -math.huge)))
	syncRemote:FireClient(player, {
		faction = {
			id = faction.id,
			name = faction.name,
			motto = faction.motto,
			icon = faction.icon,
			created = faction.created,
			ownerId = faction.ownerId,
			ranks = faction.ranks,
			members = members,
			board = faction.board,
		},
		myRank = myRank and myRank.id,
		permissions = permissions,
		banner = { placed = BannerService.position(faction.id) ~= nil, cooldown = math.ceil(cooldown) },
	})
end

local function syncFaction(id: string)
	for player, factionId in playerFaction do
		if factionId == id then
			FactionService.sync(player)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- public API (other systems)
---------------------------------------------------------------------------------------------------

function FactionService.getFactionId(player: Player): string?
	return playerFaction[player]
end

function FactionService.sameFaction(a: Player, b: Player): boolean
	local fa = playerFaction[a]
	return fa ~= nil and fa == playerFaction[b]
end

---------------------------------------------------------------------------------------------------
-- actions
---------------------------------------------------------------------------------------------------

local actions: { [string]: (Player, string?, string?, string?) -> () } = {}

local function myFaction(player: Player): Faction?
	local id = playerFaction[player]
	return id and cache[id]
end

local function validIcon(icon: string?): string?
	if icon == nil or icon == "" then
		return ""
	end
	local digits = string.match(icon, "(%d+)")
	return if digits and #digits <= 20 then digits else nil
end

actions.Create = function(player, name, motto, icon)
	if playerFaction[player] then
		return notice(player, "Leave your faction first.")
	end
	if not name or #name < Config.NameMin or #name > Config.NameMax then
		return notice(player, string.format("Name must be %d-%d characters.", Config.NameMin, Config.NameMax))
	end
	local cleanName = filter(name, player.UserId)
	local cleanMotto = if motto and motto ~= ""
		then filter(string.sub(motto, 1, Config.MottoMax), player.UserId)
		else ""
	local cleanIcon = validIcon(icon)
	if not cleanName or cleanName:find("#") or cleanMotto == nil or cleanIcon == nil then
		return notice(player, "That name, motto or icon isn't allowed.")
	end

	local id = string.sub(HttpService:GenerateGUID(false), 1, 18)
	if not claimName(cleanName, id) then
		return notice(player, "That faction name is already taken.")
	end
	local ranks = {}
	for _, rank in Config.DefaultRanks do
		table.insert(ranks, {
			id = rank.id,
			name = rank.name,
			order = rank.order,
			permissions = table.clone(rank.permissions),
		})
	end
	local faction: Faction = {
		id = id,
		name = cleanName,
		motto = cleanMotto or "",
		icon = cleanIcon,
		created = os.time(),
		ownerId = player.UserId,
		ranks = ranks,
		members = { [tostring(player.UserId)] = { rank = "leader", name = player.Name } },
		board = {},
	}
	local dataStore = factionStore
	if dataStore then
		local ok = pcall(function()
			dataStore:SetAsync(id, faction)
		end)
		if not ok then
			releaseName(cleanName)
			return notice(player, "Couldn't create the faction, try again.")
		end
	end
	cache[id] = faction
	ProfileService.update(player.UserId, function(profile)
		profile.factionId = id
	end)
	setPlayerFaction(player, faction)
	FactionService.sync(player)
	notice(player, "Faction created.")
end

actions.Invite = function(player, userIdText)
	local faction = myFaction(player)
	local target = userIdText and Players:GetPlayerByUserId(tonumber(userIdText) or 0)
	if not (faction and target and target ~= player) then
		return
	end
	if not can(faction, player.UserId, "Invite") then
		return notice(player, "Your rank can't invite players.")
	end
	if playerFaction[target] then
		return notice(player, target.Name .. " is already in a faction.")
	end
	if memberCount(faction) >= Config.MaxMembers then
		return notice(player, "Your faction is full.")
	end
	invites[target] = invites[target] or {}
	invites[target][faction.id] = { expires = os.clock() + Config.InviteSeconds, from = player.Name }
	inviteRemote:FireClient(target, faction.id, faction.name, player.Name)
	FactionService.sync(target)
	notice(player, "Invite sent to " .. target.Name .. ".")
end

actions.Respond = function(player, factionId, answer)
	local invite = factionId and invites[player] and invites[player][factionId]
	if not invite then
		return
	end
	invites[player][factionId :: string] = nil
	if answer ~= "Accept" then
		FactionService.sync(player)
		return
	end
	if invite.expires < os.clock() then
		return notice(player, "That invite has expired.")
	end
	if playerFaction[player] then
		return notice(player, "Leave your faction first.")
	end
	local faction, err = mutate(factionId :: string, function(data)
		if memberCount(data) >= Config.MaxMembers then
			return "That faction is full."
		end
		data.members[tostring(player.UserId)] = { rank = lowestRank(data).id, name = player.Name }
		return nil
	end)
	if not faction then
		return notice(player, err or "Couldn't join.")
	end
	ProfileService.update(player.UserId, function(profile)
		profile.factionId = faction.id
	end)
	invites[player] = nil
	setPlayerFaction(player, faction)
	syncFaction(faction.id)
end

local function removeMember(faction: Faction, userId: number)
	local online = Players:GetPlayerByUserId(userId)
	ProfileService.update(userId, function(profile)
		if profile.factionId == faction.id then
			profile.factionId = nil
		end
	end)
	if online then
		setPlayerFaction(online, nil)
		FactionService.sync(online)
	end
end

actions.Leave = function(player)
	local faction = myFaction(player)
	if not faction then
		return
	end
	local isLeader = rankOf(faction, player.UserId) ~= nil
		and (rankOf(faction, player.UserId) :: Rank).id == "leader"
	if isLeader and memberCount(faction) > 1 then
		return notice(player, "Make someone else Leader first (Members → click a member).")
	end
	if isLeader then
		-- last member: disband
		local dataStore = factionStore
		if dataStore then
			pcall(function()
				dataStore:RemoveAsync(faction.id)
			end)
		end
		releaseName(faction.name)
		BannerService.remove(faction.id)
		cache[faction.id] = nil
		removeMember(faction, player.UserId)
		return notice(player, "Faction disbanded.")
	end
	local updated = mutate(faction.id, function(data)
		data.members[tostring(player.UserId)] = nil
		return nil
	end)
	removeMember(faction, player.UserId)
	if updated then
		syncFaction(faction.id)
	end
end

-- Checks that `player` may manage `targetId` (target ranks below them).
local function outranks(faction: Faction, actorId: number, targetId: number): boolean
	local actor, target = rankOf(faction, actorId), rankOf(faction, targetId)
	return actor ~= nil and target ~= nil and actor.order < target.order
end

actions.Kick = function(player, userIdText)
	local faction = myFaction(player)
	local targetId = tonumber(userIdText or "")
	if not (faction and targetId) then
		return
	end
	if not can(faction, player.UserId, "Kick") or not outranks(faction, player.UserId, targetId) then
		return notice(player, "You can't kick that member.")
	end
	local updated, err = mutate(faction.id, function(data)
		if not outranks(data, player.UserId, targetId) then
			return "You can't kick that member."
		end
		data.members[tostring(targetId)] = nil
		return nil
	end)
	if not updated then
		return notice(player, err or "Couldn't kick.")
	end
	removeMember(updated, targetId)
	syncFaction(updated.id)
end

actions.SetRank = function(player, userIdText, rankId)
	local faction = myFaction(player)
	local targetId = tonumber(userIdText or "")
	if not (faction and targetId and rankId) or rankId == "leader" then
		return
	end
	local updated, err = mutate(faction.id, function(data)
		local actor, newRank = rankOf(data, player.UserId), findRank(data, rankId)
		if
			not (
				actor
				and newRank
				and can(data, player.UserId, "ManageRanks")
				and outranks(data, player.UserId, targetId)
			)
		then
			return "You can't change that member's rank."
		end
		if newRank.order <= actor.order then
			return "You can only give ranks below your own."
		end
		data.members[tostring(targetId)].rank = rankId
		return nil
	end)
	if not updated then
		return notice(player, err or "Couldn't change rank.")
	end
	syncFaction(updated.id)
end

actions.MakeLeader = function(player, userIdText)
	local faction = myFaction(player)
	local targetId = tonumber(userIdText or "")
	if
		not (
			faction
			and targetId
			and faction.ownerId == player.UserId
			and faction.members[tostring(targetId)]
		)
	then
		return
	end
	local updated, err = mutate(faction.id, function(data)
		if data.ownerId ~= player.UserId or not data.members[tostring(targetId)] then
			return "Only the Leader can do that."
		end
		data.members[tostring(targetId)].rank = "leader"
		-- old leader becomes the next rank down
		local second = nil
		for _, rank in data.ranks do
			if rank.id ~= "leader" and (second == nil or rank.order < second.order) then
				second = rank
			end
		end
		data.members[tostring(player.UserId)].rank = if second then second.id else lowestRank(data).id
		data.ownerId = targetId
		return nil
	end)
	if not updated then
		return notice(player, err or "Couldn't transfer leadership.")
	end
	syncFaction(updated.id)
end

actions.CreateRank = function(player, name)
	local faction = myFaction(player)
	if not (faction and name and can(faction, player.UserId, "ManageRanks")) then
		return
	end
	local clean = filter(string.sub(name, 1, 20), player.UserId)
	if not clean then
		return notice(player, "That rank name isn't allowed.")
	end
	local updated, err = mutate(faction.id, function(data)
		if #data.ranks >= Config.MaxRanks then
			return "Too many ranks (max " .. Config.MaxRanks .. ")."
		end
		-- new ranks go just above the lowest rank
		local lowest = lowestRank(data)
		local order = lowest.order
		lowest.order += 1
		table.insert(data.ranks, {
			id = string.sub(HttpService:GenerateGUID(false), 1, 8),
			name = clean,
			order = order,
			permissions = {},
		})
		return nil
	end)
	if not updated then
		return notice(player, err or "Couldn't add the rank.")
	end
	syncFaction(updated.id)
end

actions.RenameRank = function(player, rankId, name)
	local faction = myFaction(player)
	if not (faction and rankId and name and can(faction, player.UserId, "ManageRanks")) then
		return
	end
	local clean = filter(string.sub(name, 1, 20), player.UserId)
	if not clean then
		return notice(player, "That rank name isn't allowed.")
	end
	local updated = mutate(faction.id, function(data)
		local rank, actor = findRank(data, rankId), rankOf(data, player.UserId)
		if not (rank and actor and can(data, player.UserId, "ManageRanks")) then
			return "You can't rename that rank."
		end
		-- the Leader may rename any rank; everyone else only ranks below their own
		if actor.id ~= "leader" and rank.order <= actor.order then
			return "You can only rename ranks below your own."
		end
		rank.name = clean
		return nil
	end)
	if updated then
		syncFaction(updated.id)
	end
end

actions.SetPermission = function(player, rankId, permission, value)
	local faction = myFaction(player)
	if not (faction and rankId and permission and table.find(Config.Permissions, permission)) then
		return
	end
	local updated, err = mutate(faction.id, function(data)
		local rank, actor = findRank(data, rankId), rankOf(data, player.UserId)
		if not (rank and actor and can(data, player.UserId, "ManageRanks")) or rank.id == "leader" then
			return "You can't change that rank."
		end
		if rank.order <= actor.order then
			return "You can only change ranks below your own."
		end
		rank.permissions[permission :: string] = value == "on"
		return nil
	end)
	if not updated then
		return notice(player, err or "Couldn't change the permission.")
	end
	syncFaction(updated.id)
end

actions.DeleteRank = function(player, rankId)
	local faction = myFaction(player)
	if not (faction and rankId) or rankId == "leader" then
		return
	end
	local updated, err = mutate(faction.id, function(data)
		local rank, actor = findRank(data, rankId), rankOf(data, player.UserId)
		if not (rank and actor and can(data, player.UserId, "ManageRanks")) or rank.order <= actor.order then
			return "You can't delete that rank."
		end
		if #data.ranks <= 2 then
			return "A faction needs at least 2 ranks."
		end
		table.remove(data.ranks, table.find(data.ranks, rank) :: number)
		local fallback = lowestRank(data)
		for _, member in data.members do
			if member.rank == rankId then
				member.rank = fallback.id
			end
		end
		return nil
	end)
	if not updated then
		return notice(player, err or "Couldn't delete the rank.")
	end
	syncFaction(updated.id)
end

actions.Edit = function(player, field, value)
	local faction = myFaction(player)
	if not (faction and field and value and can(faction, player.UserId, "EditInfo")) then
		return
	end
	local newValue: string?
	if field == "name" then
		if #value < Config.NameMin or #value > Config.NameMax then
			return notice(
				player,
				string.format("Name must be %d-%d characters.", Config.NameMin, Config.NameMax)
			)
		end
		newValue = filter(value, player.UserId)
		if not newValue or not claimName(newValue, faction.id) then
			return notice(player, "That name isn't allowed or is already taken.")
		end
	elseif field == "motto" then
		newValue = if value == "" then "" else filter(string.sub(value, 1, Config.MottoMax), player.UserId)
	elseif field == "icon" then
		newValue = validIcon(value)
	end
	if newValue == nil then
		return notice(player, "That isn't allowed.")
	end
	local oldName = faction.name
	local updated = mutate(faction.id, function(data)
		(data :: any)[field] = newValue
		return nil
	end)
	if updated then
		if field == "name" and string.lower(oldName) ~= string.lower(updated.name) then
			releaseName(oldName)
		end
		for member, id in playerFaction do
			if id == updated.id then
				setPlayerFaction(member, updated)
			end
		end
		syncFaction(updated.id)
	end
end

actions.Post = function(player, text)
	local faction = myFaction(player)
	if not (faction and text) then
		return
	end
	local clean = filter(string.sub(text, 1, Config.PostMax), player.UserId)
	if not clean then
		return
	end
	local updated = mutate(faction.id, function(data)
		table.insert(data.board, { author = player.Name, text = clean, time = os.time() })
		while #data.board > Config.BoardSize do
			table.remove(data.board, 1)
		end
		return nil
	end)
	if updated then
		syncFaction(updated.id)
	end
end

actions.PlaceBanner = function(player)
	local faction = myFaction(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (faction and humanoid and root and humanoid.Health > 0) then
		return
	end
	if not can(faction, player.UserId, "PlaceBanner") then
		return notice(player, "Your rank can't place the banner.")
	end
	if humanoid.FloorMaterial == Enum.Material.Air then
		return notice(player, "Stand on the ground to place the banner.")
	end
	local since = os.clock() - (lastBannerPlaced[faction.id] or -math.huge)
	if since < Config.BannerPlaceCooldown then
		return notice(
			player,
			string.format(
				"You can place the banner again in %ds.",
				math.ceil(Config.BannerPlaceCooldown - since)
			)
		)
	end
	lastBannerPlaced[faction.id] = os.clock()
	local position = root.Position
		+ root.CFrame.LookVector * 3
		- Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	BannerService.place({ factionId = faction.id, name = faction.name, icon = faction.icon }, position)
	syncFaction(faction.id)
	notice(player, "Banner placed. Your faction can respawn here.")
end

---------------------------------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	local profile = ProfileService.get(player)
	local id = profile.factionId
	if id then
		local faction = load(id)
		if faction and faction.members[tostring(player.UserId)] then
			-- keep the stored name up to date (username changes)
			if faction.members[tostring(player.UserId)].name ~= player.Name then
				mutate(id, function(data)
					local member = data.members[tostring(player.UserId)]
					if member then
						member.name = player.Name
					end
					return nil
				end)
			end
			setPlayerFaction(player, cache[id])
			syncFaction(id) -- others see you come online
		else
			-- kicked or disbanded while you were away
			ProfileService.update(player.UserId, function(p)
				p.factionId = nil
			end)
		end
	end
	FactionService.sync(player)
end

function FactionService.init()
	Guard.connect(Remotes.event("FactionAction"), {
		name = "FactionAction",
		rate = 4,
		burst = 8,
		args = {
			Guard.Check.enum({
				"Create",
				"Invite",
				"Respond",
				"Leave",
				"Kick",
				"SetRank",
				"MakeLeader",
				"CreateRank",
				"RenameRank",
				"SetPermission",
				"DeleteRank",
				"Edit",
				"Post",
				"PlaceBanner",
				"Refresh",
			}),
			Guard.Check.optional(Guard.Check.string(200)),
			Guard.Check.optional(Guard.Check.string(200)),
			Guard.Check.optional(Guard.Check.string(200)),
		},
	}, function(player, action, a, b, c)
		if action == "Refresh" then
			FactionService.sync(player)
			return
		end
		local handler = actions[action]
		if handler then
			handler(player, a, b, c)
		end
	end)

	BannerService.onTearDown(function(player, factionId)
		if playerFaction[player] == factionId then
			return -- your own banner: move it with "Place Banner" instead
		end
		BannerService.remove(factionId)
		syncFaction(factionId)
	end)
end

function FactionService.start()
	pcall(function()
		MessagingService:SubscribeAsync("FactionChanged", function(message)
			local id = message.Data
			if type(id) ~= "string" or not cache[id] then
				return
			end
			cache[id] = nil
			local faction = load(id)
			for player, factionId in playerFaction do
				if factionId == id then
					if faction and faction.members[tostring(player.UserId)] then
						setPlayerFaction(player, faction)
					else
						setPlayerFaction(player, nil)
					end
					FactionService.sync(player)
				end
			end
		end)
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local id = playerFaction[player]
		playerFaction[player] = nil
		invites[player] = nil
		if id then
			syncFaction(id) -- others see you go offline
		end
	end)
end

return FactionService
