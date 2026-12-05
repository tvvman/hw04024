--[[
	LootService
	Where items live outside your inventory:
	  Containers  crates, lockers, cabinets... any part/model tagged "LootContainer" in Studio
	              (see docs/06-LOOT-INVENTORY.md). They fill from a loot table and refill later.
	              Attributes: DisplayName, LootTable, Capacity, SearchTime (seconds to hold [F]).
	              The prompt says "(empty)" once everything has been taken.
	  Ground      items lying in the world: dropped by players, or spawned at parts tagged "LootSpawn".
	  Bodies      dead players (everything they carried) and some dead zombies.

	All of it is server-side. A "[F] Search" / "[F] Pick up" prompt opens it; InventoryService then
	does the actual moving of items (with distance checks).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Island = require(Shared.World.Island)
local ItemModelBuilder = require(Shared.World.ItemModelBuilder)
local Items = require(Shared.Config.Items)
local LootTables = require(Shared.Config.LootTables)

local Server = script.Parent.Parent
local Container = require(Server.Inventory.Container)
local Ragdoll = require(Server.Zombies.Ragdoll)
local WorldSound = require(Server.Util.WorldSound)

local RESPAWN_MINUTES = if RunService:IsStudio() then 1 else 15 -- containers / ground spawns refill
local NO_PLAYERS_RADIUS = 60 -- only refill when nobody is this close (no loot popping up in your face)
local DROPPED_LIFETIME = 10 * 60 -- dropped items vanish after this
local PLAYER_BODY_LIFETIME = 10 * 60
local INTERACT_DISTANCE = 12

export type LootContainer = {
	key: string,
	name: string,
	anchor: BasePart,
	container: Container.Container,
	lootTable: string?,
	isBody: boolean,
	lastLooted: number?,
	viewers: { [Player]: boolean },
	prompt: ProximityPrompt?,
}

type GroundItem = {
	item: Container.Item,
	part: BasePart,
	spawnMarker: BasePart?,
	expires: number?,
}

local LootService = {}

local containers: { [string]: LootContainer } = {}
local ground: { [BasePart]: GroundItem } = {}
local spawnMarkers: { [BasePart]: { lastTaken: number?, current: BasePart? } } = {}
local groundFolder: Folder
local bodyFolder: Folder
local rng = Random.new()
local nextKey = 0

local openedCallback: ((Player, LootContainer) -> ())? = nil
local pickupCallback: ((Player, GroundItem) -> ())? = nil

---------------------------------------------------------------------------------------------------
-- rolling loot
---------------------------------------------------------------------------------------------------

local function pickWeighted<T>(list: { T }, weightOf: (T) -> number): T?
	local total = 0
	for _, entry in list do
		total += weightOf(entry)
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber(0, total)
	for _, entry in list do
		roll -= weightOf(entry)
		if roll <= 0 then
			return entry
		end
	end
	return list[#list]
end

local function rollCondition(): string
	return pickWeighted(Items.Conditions, function(name)
		return LootTables.ConditionWeights[name] or 0
	end) or "Worn"
end

-- New items from a loot table (not placed anywhere yet). With a position, the zone there counts:
-- Yellow / Red zones give extra rolls and a chance at the HighTier table (GameConfig.Zones).
function LootService.roll(tableName: string, position: Vector3?): { Container.Item }
	local lootTable = LootTables.get(tableName)
	local results = {}
	if not lootTable then
		warn("[LootService] unknown loot table", tableName)
		return results
	end
	local zone = if position then GameConfig.Zones[Island.zoneAt(position.X, position.Z)] else nil
	local rolls = rng:NextInteger(lootTable.rollsMin, lootTable.rollsMax)
	if zone and tableName ~= "Zombie" then
		rolls += zone.extraRolls
	end
	local highTier = LootTables.get("HighTier")
	for _ = 1, rolls do
		local from = lootTable
		if zone and highTier and rng:NextNumber() < zone.highTierChance then
			from = highTier
		end
		local entry = pickWeighted(from.entries, function(e)
			return e.weight
		end)
		local def = entry and Items.get(entry.item)
		if entry and def then
			local count = rng:NextInteger(entry.countMin or 1, entry.countMax or entry.countMin or 1)
			local extra = nil
			if def.category == "Weapon" then
				extra = { condition = rollCondition(), mag = 0 }
			elseif def.category == "Armour" then
				extra = { condition = rollCondition() }
			elseif def.category == "Fuel" then
				extra = { fuel = math.floor(rng:NextNumber(0.15, 1) * (def.fuelCapacity or 20)) } -- partly full
			end
			table.insert(results, Container.newItem(def.id, count, extra))
		end
	end
	return results
end

---------------------------------------------------------------------------------------------------
-- prompts
---------------------------------------------------------------------------------------------------

local function makePrompt(parent: Instance, action: string, object: string, hold: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = true
	prompt.HoldDuration = hold or 0
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by Client/Controllers/PromptController
	prompt.Parent = parent
	return prompt
end

local function anchorOf(instance: Instance): BasePart?
	if instance:IsA("BasePart") then
		return instance
	elseif instance:IsA("Model") then
		return instance.PrimaryPart or instance:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

---------------------------------------------------------------------------------------------------
-- containers
---------------------------------------------------------------------------------------------------

local function register(
	anchor: BasePart,
	name: string,
	capacity: number,
	lootTable: string?,
	isBody: boolean,
	searchTime: number?
): LootContainer
	nextKey += 1
	local container: LootContainer = {
		key = "c" .. nextKey,
		name = name,
		anchor = anchor,
		container = Container.new(name, capacity),
		lootTable = lootTable,
		isBody = isBody,
		lastLooted = nil,
		viewers = {},
	}
	containers[container.key] = container

	local prompt = makePrompt(anchor, "Search", name, searchTime or (if isBody then 0.6 else 0.3))
	container.prompt = prompt
	prompt.PromptButtonHoldBegan:Connect(function()
		WorldSound.play("Loot_Search", anchor, 0.6, 40)
	end)
	prompt.Triggered:Connect(function(player)
		if openedCallback then
			openedCallback(player, container)
		end
	end)
	anchor.Destroying:Connect(function()
		containers[container.key] = nil
		table.clear(container.viewers)
	end)
	return container
end

-- "(empty)" on the prompt once everything is gone (nobody wastes time searching it again)
local function refreshLabel(container: LootContainer)
	local prompt = container.prompt
	if not prompt then
		return
	end
	local text = if #container.container.items == 0 then container.name .. "  (empty)" else container.name
	if prompt.ObjectText ~= text then
		prompt.ObjectText = text
	end
end

local function fill(container: LootContainer)
	table.clear(container.container.items)
	if container.lootTable then
		for _, item in LootService.roll(container.lootTable, container.anchor.Position) do
			container.container:add(item)
		end
	end
	container.lastLooted = nil
	refreshLabel(container)
end

local function setupTaggedContainer(instance: Instance)
	local anchor = anchorOf(instance)
	if not anchor then
		return
	end
	local name = instance:GetAttribute("DisplayName") or instance.Name
	local capacity = instance:GetAttribute("Capacity") or 12
	local lootTable = instance:GetAttribute("LootTable") or "Residential"
	local searchTime = instance:GetAttribute("SearchTime")
	fill(
		register(
			anchor,
			name,
			capacity,
			lootTable,
			false,
			if type(searchTime) == "number" then searchTime else nil
		)
	)
end

function LootService.getContainer(key: string): LootContainer?
	return containers[key]
end

-- Can this player reach this container right now?
function LootService.inReach(player: Player, container: LootContainer): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil
		and container.anchor.Parent ~= nil
		and (root.Position - container.anchor.Position).Magnitude <= INTERACT_DISTANCE
end

-- Call after taking something out of a container (starts its refill timer).
function LootService.markLooted(container: LootContainer)
	container.lastLooted = os.clock()
	refreshLabel(container)
end

---------------------------------------------------------------------------------------------------
-- ground items
---------------------------------------------------------------------------------------------------

local CATEGORY_LOOKS = {
	Weapon = {
		size = Vector3.new(0.5, 0.4, 2.6),
		color = Color3.fromRGB(38, 38, 40),
		material = Enum.Material.Metal,
	},
	Ammo = {
		size = Vector3.new(0.7, 0.45, 0.5),
		color = Color3.fromRGB(120, 96, 52),
		material = Enum.Material.Cardboard,
	},
	Throwable = {
		size = Vector3.new(0.35, 0.9, 0.35),
		color = Color3.fromRGB(62, 92, 66),
		material = Enum.Material.Glass,
	},
	Medical = {
		size = Vector3.new(0.8, 0.35, 0.6),
		color = Color3.fromRGB(200, 196, 190),
		material = Enum.Material.Plastic,
	},
	Fuel = {
		size = Vector3.new(0.6, 1.1, 0.9),
		color = Color3.fromRGB(110, 34, 30),
		material = Enum.Material.Metal,
	},
}

local function itemLabel(item: Container.Item): string
	local def = Items.get(item.id)
	local name = if def then def.name else item.id
	return if item.count > 1 then string.format("%s (%d)", name, item.count) else name
end

-- Puts an item on the ground near `position` (a physical object with a "Pick up" prompt).
function LootService.dropItem(
	position: Vector3,
	item: Container.Item,
	lifetime: number?,
	marker: BasePart?
): BasePart
	local def = Items.get(item.id)
	local look = CATEGORY_LOOKS[def and def.category or "Ammo"] or CATEGORY_LOOKS.Ammo
	local part = Instance.new("Part")
	part.Name = item.id
	part.Size = look.size
	part.Color = look.color
	part.Material = look.material
	part.CanCollide = true
	part.CanQuery = true
	part.CFrame = CFrame.new(position + Vector3.new(rng:NextNumber(-1, 1), 1.5, rng:NextNumber(-1, 1)))
		* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	-- the item's 3D model (Config/ItemModels) on top of an invisible box that does the physics;
	-- guns lie on their side
	local model = ItemModelBuilder.build(item.id)
	if model then
		local lying = if def and def.category == "Weapon"
			then CFrame.Angles(0, 0, math.rad(90))
			else CFrame.identity
		model:PivotTo(lying)
		local box, size = model:GetBoundingBox()
		part.Size = Vector3.new(math.max(size.X, 0.4), math.max(size.Y, 0.4), math.max(size.Z, 0.4))
		part.Transparency = 1
		local offset = box:Inverse()
		for _, piece in model:GetChildren() do
			if piece:IsA("BasePart") and piece.Name ~= "Handle" then
				piece.CFrame = part.CFrame * offset * piece.CFrame
				piece.CanCollide = false
				piece.CanQuery = false
				piece.CanTouch = false
				piece.Massless = true
				for _, weld in piece:GetChildren() do
					if weld:IsA("WeldConstraint") then
						weld:Destroy()
					end
				end
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = part
				weld.Part1 = piece
				weld.Parent = piece
				piece.Parent = part
			end
		end
		model:Destroy()
	end
	part.Parent = groundFolder
	part:SetNetworkOwner(nil)

	local entry: GroundItem = {
		item = item,
		part = part,
		spawnMarker = marker,
		expires = if lifetime then os.clock() + lifetime else nil,
	}
	ground[part] = entry
	local prompt = makePrompt(part, "Pick up", itemLabel(item))
	prompt.Triggered:Connect(function(player)
		if pickupCallback and ground[part] then
			pickupCallback(player, entry)
		end
	end)
	part.Destroying:Connect(function()
		ground[part] = nil
	end)
	return part
end

function LootService.dropPlayerItem(position: Vector3, item: Container.Item)
	LootService.dropItem(position, item, DROPPED_LIFETIME)
end

-- Ground items within `radius` of a position (for the "Ground" section of the inventory screen).
function LootService.groundNear(position: Vector3, radius: number): { GroundItem }
	local list = {}
	for part, entry in ground do
		if (part.Position - position).Magnitude <= radius then
			table.insert(list, entry)
		end
	end
	return list
end

function LootService.findGround(uid: string): GroundItem?
	for _, entry in ground do
		if entry.item.uid == uid then
			return entry
		end
	end
	return nil
end

-- Removes a ground item from the world (after it was picked up).
function LootService.takeGround(entry: GroundItem)
	local marker = entry.spawnMarker
	if marker and spawnMarkers[marker] then
		spawnMarkers[marker].lastTaken = os.clock()
		spawnMarkers[marker].current = nil
	end
	ground[entry.part] = nil
	entry.part:Destroy()
end

-- The item's count changed (part of a stack was picked up): update its prompt text.
function LootService.refreshGround(entry: GroundItem)
	local prompt = entry.part:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ObjectText = itemLabel(entry.item)
	end
end

local function spawnAtMarker(marker: BasePart)
	local items = LootService.roll(marker:GetAttribute("LootTable") or "Residential", marker.Position)
	local item = items[1]
	if item then
		spawnMarkers[marker].current = LootService.dropItem(marker.Position, item, nil, marker)
	else
		spawnMarkers[marker].lastTaken = os.clock() -- nothing this time; try again later
	end
end

local function setupSpawnMarker(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	instance.Transparency = 1
	instance.CanCollide = false
	instance.CanQuery = false
	spawnMarkers[instance] = { lastTaken = nil, current = nil }
	spawnAtMarker(instance)
end

---------------------------------------------------------------------------------------------------
-- bodies
---------------------------------------------------------------------------------------------------

-- A dead player's body: a ragdoll copy of their character holding everything they carried.
function LootService.createPlayerBody(character: Model, items: { Container.Item }, ownerName: string)
	local wasArchivable = character.Archivable
	character.Archivable = true
	local body = character:Clone()
	character.Archivable = wasArchivable
	if not body then
		return
	end
	for _, item in body:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Tool") or item:IsA("ForceField") then
			item:Destroy()
		end
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	body.Name = "Body"
	Ragdoll.apply(body)
	body.Parent = bodyFolder
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = (body:FindFirstChild("UpperTorso") or root) :: BasePart?
	if not torso then
		body:Destroy()
		return
	end
	if root then
		root:SetNetworkOwner(nil)
	end

	local container = register(torso, ownerName .. "'s body", 1000, nil, true)
	for _, item in items do
		container.container:add(item, true)
	end
	task.delay(PLAYER_BODY_LIFETIME, function()
		body:Destroy()
	end)
end

-- A dead zombie may carry a little something (uses the "Zombie" loot table).
function LootService.lootZombie(model: Model)
	local items = LootService.roll("Zombie")
	if #items == 0 then
		return
	end
	local torso = (model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end
	local container = register(torso, "Dead walker", 20, nil, true)
	for _, item in items do
		container.container:add(item, true)
	end
end

---------------------------------------------------------------------------------------------------

function LootService.onOpened(callback: (Player, LootContainer) -> ())
	openedCallback = callback
end

function LootService.onPickup(callback: (Player, GroundItem) -> ())
	pickupCallback = callback
end

local function nobodyNear(position: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - position).Magnitude < NO_PLAYERS_RADIUS then
			return false
		end
	end
	return true
end

function LootService.init()
	groundFolder = Instance.new("Folder")
	groundFolder.Name = "GroundItems"
	groundFolder.Parent = Workspace
	bodyFolder = Instance.new("Folder")
	bodyFolder.Name = "Bodies"
	bodyFolder.Parent = Workspace
end

function LootService.start()
	-- some dead zombies carry a little loot
	require(Server.Services.ZombieService).onDeath(LootService.lootZombie)

	for _, instance in CollectionService:GetTagged("LootContainer") do
		setupTaggedContainer(instance)
	end
	CollectionService:GetInstanceAddedSignal("LootContainer"):Connect(setupTaggedContainer)
	for _, instance in CollectionService:GetTagged("LootSpawn") do
		setupSpawnMarker(instance)
	end
	CollectionService:GetInstanceAddedSignal("LootSpawn"):Connect(setupSpawnMarker)

	-- refill containers / spawns, remove old dropped items
	task.spawn(function()
		while true do
			task.wait(10)
			local now = os.clock()
			local respawn = RESPAWN_MINUTES * 60
			for _, container in containers do
				refreshLabel(container) -- items can also be put back in
				if
					not container.isBody
					and container.lastLooted
					and now - container.lastLooted > respawn
					and next(container.viewers) == nil
					and nobodyNear(container.anchor.Position)
				then
					fill(container)
				end
			end
			for marker, state in spawnMarkers do
				if
					marker.Parent
					and state.current == nil
					and state.lastTaken
					and now - state.lastTaken > respawn
					and nobodyNear(marker.Position)
				then
					spawnAtMarker(marker)
				end
			end
			for part, entry in ground do
				if entry.expires and now > entry.expires then
					part:Destroy()
				end
			end
		end
	end)
end

return LootService
