--[[
	InventoryService  (System #3)
	Your items exist ONLY here on the server:
	  Direct Storage   20 slots (backpacks that add more storage come later)
	  Hotbar           5 slots for weapons and throwables; each hotbar item becomes a Tool you can hold
	The client gets a copy to draw the inventory screen (InventorySync) and can only ASK to move,
	drop, use or loot items (InventoryAction). Every request is checked: does the item exist, is it
	yours, is the container close enough, is there room?

	Death: everything you carry goes into your body, which others can search. You respawn empty
	(in Studio you get the test kit again).
	Saving: DataService, on leave, every 90 s and when the server shuts down.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameInfo = require(Shared.Config.GameInfo)
local GameConfig = require(Shared.Config.GameConfig)
local Items = require(Shared.Config.Items)
local Clothing = require(Shared.Config.Clothing)
local ItemModelBuilder = require(Shared.World.ItemModelBuilder)
local Attachments = require(Shared.Config.Attachments)
local WeaponSkins = require(Shared.Config.WeaponSkins)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local FlagLog = require(Server.Security.FlagLog)
local Container = require(Server.Inventory.Container)
local DataService = require(Server.Services.DataService)
local LootService = require(Server.Services.LootService)

local POCKETS_CAPACITY = 20
local HOTBAR_SIZE = 7
local GROUND_RADIUS = 10
local AUTOSAVE_INTERVAL = 90

type Item = Container.Item

type ToolKind = {
	make: (player: Player, item: Item) -> Tool?,
	save: ((tool: Tool, item: Item) -> ())?, -- copy the tool's state (e.g. magazine) back into the item
}

type State = {
	pockets: Container.Container,
	hotbar: { Item | false },
	worn: { [string]: Item }, -- clothes & gear you have on (Clothing slot -> item)
	tools: { [string]: Tool }, -- item uid -> its Tool
	open: LootService.LootContainer?,
	loaded: boolean,
	saveEnabled: boolean,
	syncQueued: boolean,
	openUiNext: boolean,
}

local InventoryService = {}

-- worn armour protects less the more beaten up it is
local ARMOUR_QUALITY = { Pristine = 1, Worn = 0.8, Damaged = 0.55, Broken = 0.25 }
local WEAR_CHANCE = 0.15 -- each hit the armour takes
local CONDITIONS = Items.Conditions -- best first

local function shiftCondition(condition: string?, steps: number): string
	local index = table.find(CONDITIONS, condition or "Pristine") or 1
	return CONDITIONS[math.clamp(index + steps, 1, #CONDITIONS)]
end
local wornCallbacks: { (Player, { [string]: { number } }) -> () } = {}

local states: { [Player]: State } = {}
local toolKinds: { [string]: ToolKind } = {}
-- "Use" for item categories other systems own (e.g. Fuel -> VehicleService refuels a vehicle)
local useHandlers: { [string]: (Player, Item) -> boolean } = {}
local syncRemote = Remotes.event("InventorySync")

---------------------------------------------------------------------------------------------------
-- tools (hotbar items you can hold)
---------------------------------------------------------------------------------------------------

-- Another system handles "Use" for a category; return true if something changed.
function InventoryService.registerUseHandler(category: string, handler: (Player, Item) -> boolean)
	useHandlers[category] = handler
end

-- Re-send after another system changed an item in place (e.g. fuel poured out of a can).
-- run(player, worn) whenever what a player wears changes (ClothingService dresses them)
function InventoryService.onWornChanged(run: (Player, { [string]: { number } }) -> ())
	table.insert(wornCallbacks, run)
end

local function wornLook(state: State): { [string]: { number } }
	local look = {}
	for slot, item in state.worn do
		local def = Items.get(item.id)
		local slotDef = def and def.wearSlot and Clothing.slot(def.wearSlot)
		local style = slotDef and def and table.find(slotDef.styles, def.wearStyle)
		if def and style and def.wearColor then
			look[slot] = { style, def.wearColor }
		end
	end
	return look
end

-- armour: the humanoid's ArmorHead / ArmorBody (0..1) are read by Damage
local function applyArmour(player: Player, state: State)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local head, body = 0, 0
	for _, item in state.worn do
		local def = Items.get(item.id)
		local quality = ARMOUR_QUALITY[item.condition or "Pristine"] or 1
		head = math.max(head, (def and def.armorHead or 0) * quality)
		body = math.max(body, (def and def.armorBody or 0) * quality)
	end
	humanoid:SetAttribute("ArmorHead", head)
	humanoid:SetAttribute("ArmorBody", body)
	player:SetAttribute("HasNVG", state.worn.Eyes ~= nil) -- NightVisionController (Y)
	-- the goggles sit on your forehead (everyone sees them)
	local character = humanoid.Parent :: Model
	local headPart = character:FindFirstChild("Head")
	local old = character:FindFirstChild("WornNVG")
	if old then
		old:Destroy()
	end
	local model = state.worn.Eyes and headPart and headPart:IsA("BasePart") and ItemModelBuilder.build("NVG")
	if model and headPart and headPart:IsA("BasePart") then
		model.Name = "WornNVG"
		model:PivotTo(
			head.CFrame
				* CFrame.new(0, head.Size.Y * 0.45, -head.Size.Z / 2 - 0.15)
				* CFrame.Angles(math.rad(-20), 0, 0)
		)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.Massless = true
			end
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = headPart
		weld.Part1 = model.PrimaryPart
		weld.Parent = model
		model.Parent = character
	end
end

local function wornChanged(player: Player, state: State)
	applyArmour(player, state)
	local look = wornLook(state)
	for _, run in wornCallbacks do
		task.spawn(run, player, look)
	end
end

function InventoryService.wornLook(player: Player): { [string]: { number } }
	local state = states[player]
	return if state then wornLook(state) else {}
end

function InventoryService.changed(player: Player)
	InventoryService.sync(player)
end

-- Everything the player carries (hotbar + pockets). The items can be edited in place: call
-- InventoryService.changed(player) afterwards. Empty until the inventory has loaded.
function InventoryService.items(player: Player): { Item }
	local state = states[player]
	local list = {}
	if state and state.loaded then
		for _, item in state.hotbar do
			if item then
				table.insert(list, item)
			end
		end
		for _, item in state.pockets.items do
			table.insert(list, item)
		end
		for _, item in state.worn do
			table.insert(list, item)
		end
	end
	return list
end

-- WeaponService / ThrowableService tell us how to turn their items into Tools.
function InventoryService.registerToolKind(category: string, kind: ToolKind)
	toolKinds[category] = kind
end

local function kindOf(item: Item): ToolKind?
	local def = Items.get(item.id)
	return def and toolKinds[def.category]
end

local function saveToolState(item: Item, tool: Tool?)
	local kind = kindOf(item)
	if tool and kind and kind.save then
		kind.save(tool, item)
	end
end

-- Copies the state of every held tool (magazine etc.) back into the items.
local function flushTools(state: State)
	for _, item in state.hotbar do
		if item then
			saveToolState(item, state.tools[item.uid])
		end
	end
end

local function destroyTool(state: State, uid: string)
	local tool = state.tools[uid]
	state.tools[uid] = nil
	if tool then
		tool:Destroy()
	end
end

-- Makes sure every hotbar item has a Tool (in the right slot) and nothing else does.
local function refreshTools(player: Player, state: State)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local keep: { [string]: boolean } = {}
	for slot, item in state.hotbar do
		if item then
			keep[item.uid] = true
			local tool = state.tools[item.uid]
			if not tool or not tool.Parent then
				local kind = kindOf(item)
				tool = kind and kind.make(player, item)
				if tool and backpack then
					tool:SetAttribute("ItemUid", item.uid)
					tool:SetAttribute("HotbarSlot", slot)
					tool.Parent = backpack
					state.tools[item.uid] = tool
				end
			elseif tool then
				tool:SetAttribute("HotbarSlot", slot)
			end
		end
	end
	for uid, tool in state.tools do
		if not keep[uid] then
			state.tools[uid] = nil
			tool:Destroy()
		end
	end
end

---------------------------------------------------------------------------------------------------
-- sync to the client
---------------------------------------------------------------------------------------------------

local function updateAmmoAttributes(player: Player, state: State)
	local totals: { [string]: number } = {}
	for _, item in state.pockets.items do
		local def = Items.get(item.id)
		if def and def.ammoType then
			totals[def.ammoType] = (totals[def.ammoType] or 0) + item.count
		end
	end
	for _, def in Items.all() do
		if def.ammoType then
			player:SetAttribute("Ammo_" .. def.ammoType, totals[def.ammoType] or 0)
		end
	end
end

-- the name of the backpack that gives your extra space (the biggest one), or nil
local function bagName(state: State): string?
	local bag = state.worn.Back
	local def = bag and Items.get(bag.id)
	return def and def.name
end

local function wornSnapshot(state: State)
	local list = {}
	for _, item in state.worn do
		table.insert(list, table.clone(item))
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

local function buildSnapshot(player: Player, state: State)
	local hotbar = {}
	for slot = 1, HOTBAR_SIZE do
		local item = state.hotbar[slot]
		hotbar[slot] = if item then table.clone(item) else false
	end

	local looting = nil
	local open = state.open
	if open then
		looting = {
			key = open.key,
			name = open.name,
			isBody = open.isBody,
			used = open.container:used(),
			capacity = if open.isBody then 0 else open.container.capacity,
			items = open.container:snapshot(),
		}
	end

	local groundItems = {}
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		for _, entry in LootService.groundNear(root.Position, GROUND_RADIUS) do
			table.insert(groundItems, table.clone(entry.item))
		end
	end

	return {
		pockets = {
			used = state.pockets:used(),
			capacity = state.pockets.capacity,
			base = POCKETS_CAPACITY, -- the rest of the capacity comes from the backpack
			bag = bagName(state),
			items = state.pockets:snapshot(),
		},
		hotbar = hotbar,
		worn = wornSnapshot(state),
		looting = looting,
		ground = groundItems,
	}
end

-- Sends the player a fresh copy of their inventory (batched: many changes in one frame = one message).
-- a backpack in your pockets gives more pocket space (the biggest one counts)
local function refreshCapacity(state: State)
	-- the backpack you WEAR (Equipment > Backpack slot) gives the extra space
	local bag = state.worn.Back
	local def = bag and Items.get(bag.id)
	state.pockets.capacity = POCKETS_CAPACITY + (def and def.extraSlots or 0)
end

function InventoryService.sync(player: Player, openUi: boolean?)
	local state = states[player]
	if not state then
		return
	end
	state.openUiNext = state.openUiNext or openUi == true
	if state.syncQueued then
		return
	end
	state.syncQueued = true
	task.defer(function()
		state.syncQueued = false
		if player.Parent ~= Players then
			return
		end
		refreshCapacity(state)
		local hasRadio = false
		for _, item in InventoryService.items(player) do
			hasRadio = hasRadio or item.id == "Radio"
		end
		player:SetAttribute("HasRadio", hasRadio) -- the [T] slot on the hotbar lights up
		updateAmmoAttributes(player, state)
		refreshTools(player, state)
		local open = state.openUiNext
		state.openUiNext = false
		syncRemote:FireClient(player, buildSnapshot(player, state), open)
	end)
end

-- Re-sends everyone who has this container open (someone else took something out of it).
local function syncViewers(container: LootService.LootContainer)
	for viewer in container.viewers do
		InventoryService.sync(viewer)
	end
end

---------------------------------------------------------------------------------------------------
-- giving / ammo (used by other systems)
---------------------------------------------------------------------------------------------------

local function isEquippable(item: Item): boolean
	local def = Items.get(item.id)
	return def ~= nil
		and (
			def.category == "Weapon"
			or def.category == "Throwable"
			or def.category == "Melee"
			or def.category == "Medical"
		)
end

local function firstFreeHotbarSlot(state: State): number?
	for slot = 1, HOTBAR_SIZE do
		if not state.hotbar[slot] then
			return slot
		end
	end
	return nil
end

-- Puts an item in the player's inventory. Returns how many didn't fit (0 = all good).
function InventoryService.give(player: Player, item: Item, toHotbar: boolean?): number
	local state = states[player]
	if not state then
		return item.count
	end
	if toHotbar and isEquippable(item) then
		-- stack onto the same throwable already in the hotbar
		local def = Items.get(item.id)
		for _, other in state.hotbar do
			if other and def and other.id == item.id and other.count < def.stack then
				local moved = math.min(def.stack - other.count, item.count)
				other.count += moved
				item.count -= moved
			end
		end
		local slot = firstFreeHotbarSlot(state)
		if item.count > 0 and slot then
			state.hotbar[slot] = item
			item = Container.newItem(item.id, 0)
		end
	end
	local leftover = if item.count > 0 then state.pockets:add(item) else 0
	InventoryService.sync(player)
	return leftover
end

function InventoryService.countAmmo(player: Player, ammoType: string): number
	local state = states[player]
	if not state then
		return 0
	end
	local total = 0
	for _, item in state.pockets.items do
		local def = Items.get(item.id)
		if def and def.ammoType == ammoType then
			total += item.count
		end
	end
	return total
end

function InventoryService.takeAmmo(player: Player, ammoType: string, amount: number): number
	local state = states[player]
	if not state then
		return 0
	end
	local taken = 0
	for index = #state.pockets.items, 1, -1 do
		local item = state.pockets.items[index]
		local def = Items.get(item.id)
		if taken < amount and def and def.ammoType == ammoType then
			local take = math.min(item.count, amount - taken)
			item.count -= take
			taken += take
			if item.count <= 0 then
				table.remove(state.pockets.items, index)
			end
		end
	end
	if taken > 0 then
		InventoryService.sync(player)
	end
	return taken
end

-- A held tool changed its item (e.g. a bottle was thrown): update or remove the hotbar item.
function InventoryService.toolCountChanged(player: Player, tool: Tool, count: number)
	local state = states[player]
	local uid = tool:GetAttribute("ItemUid")
	if not state or not uid then
		return
	end
	for slot, item in state.hotbar do
		if item and item.uid == uid then
			item.count = count
			if count <= 0 then
				state.hotbar[slot] = false
				state.tools[uid] = nil
			end
		end
	end
	InventoryService.sync(player)
end

---------------------------------------------------------------------------------------------------
-- finding items for actions
---------------------------------------------------------------------------------------------------

type Location = "Pockets" | "Hotbar" | "Looting" | "Ground"

-- Where is this item (from this player's point of view)? Returns location + item + extra info.
local function locate(player: Player, state: State, uid: string): (Location?, Item?, any)
	local _, pocketItem = state.pockets:find(uid)
	if pocketItem then
		return "Pockets", pocketItem, nil
	end
	for slot, item in state.hotbar do
		if item and item.uid == uid then
			return "Hotbar", item, slot
		end
	end
	local open = state.open
	if open then
		local _, lootItem = open.container:find(uid)
		if lootItem then
			if not LootService.inReach(player, open) then
				return nil, nil, nil
			end
			return "Looting", lootItem, open
		end
	end
	local entry = LootService.findGround(uid)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if entry and root and (entry.part.Position - root.Position).Magnitude <= GROUND_RADIUS + 2 then
		return "Ground", entry.item, entry
	end
	return nil, nil, nil
end

-- Takes `item` out of where it is now (does nothing for Ground until the move succeeded).
local function detach(state: State, location: Location, item: Item, extra: any)
	if location == "Pockets" then
		state.pockets:remove(item.uid)
	elseif location == "Hotbar" then
		saveToolState(item, state.tools[item.uid])
		destroyTool(state, item.uid)
		state.hotbar[extra :: number] = false
	elseif location == "Looting" then
		local open = extra :: LootService.LootContainer
		open.container:remove(item.uid)
		LootService.markLooted(open)
	end
end

-- Finishes taking a ground item: whole item moved -> remove it from the world; partly -> update.
local function finishGround(entry: any, leftover: number)
	if leftover <= 0 then
		LootService.takeGround(entry)
	else
		entry.item.count = leftover
		LootService.refreshGround(entry)
	end
end

---------------------------------------------------------------------------------------------------
-- actions
---------------------------------------------------------------------------------------------------

local function moveTo(player: Player, state: State, uid: string, target: string, slot: number?): boolean
	local location, item, extra = locate(player, state, uid)
	if not (location and item) then
		return false
	end
	if location == target and target ~= "Hotbar" then
		return false
	end

	if target == "Pockets" then
		if location == "Hotbar" then
			if state.pockets:used() + Container.sizeOf(item) > state.pockets.capacity then
				return false
			end
			detach(state, location, item, extra)
			state.pockets:add(item)
			return true
		end
		-- from a container / the ground: move as much as fits (a copy with its own id)
		local moving = table.clone(item)
		moving.uid = Container.newItem(item.id).uid
		local leftover = state.pockets:add(moving)
		if leftover == item.count then
			return false -- nothing fitted
		end
		if location == "Ground" then
			finishGround(extra, leftover)
		elseif leftover > 0 then
			item.count = leftover -- the rest stays in the container
			LootService.markLooted(extra)
		else
			detach(state, location, item, extra)
		end
		return true
	elseif target == "Hotbar" then
		if not (slot and slot >= 1 and slot <= HOTBAR_SIZE and isEquippable(item)) then
			return false
		end
		local occupant = state.hotbar[slot]
		if occupant and occupant.uid == item.uid then
			return false
		end
		if occupant then
			-- swap: the item already in that slot goes to where the new one came from
			if location == "Hotbar" then
				state.hotbar[extra :: number] = occupant
				state.hotbar[slot] = item
				return true
			end
			if state.pockets:used() + Container.sizeOf(occupant) > state.pockets.capacity then
				return false
			end
			saveToolState(occupant, state.tools[occupant.uid])
			destroyTool(state, occupant.uid)
			state.hotbar[slot] = false
			state.pockets:add(occupant)
		end
		if location == "Ground" then
			finishGround(extra, 0)
		else
			detach(state, location, item, extra)
		end
		state.hotbar[slot] = item
		return true
	elseif target == "Looting" then
		local open = state.open
		if not open or not LootService.inReach(player, open) then
			return false
		end
		if location ~= "Pockets" and location ~= "Hotbar" then
			return false
		end
		if open.container:used() + Container.sizeOf(item) > open.container.capacity and not open.isBody then
			return false
		end
		detach(state, location, item, extra)
		open.container:add(item, open.isBody)
		return true
	end
	return false
end

local function quickMove(player: Player, state: State, uid: string): boolean
	local location, item = locate(player, state, uid)
	if not (location and item) then
		return false
	end
	if location == "Looting" or location == "Ground" then
		-- weapons / throwables straight into a free hotbar slot, everything else into storage
		local slot = if isEquippable(item) then firstFreeHotbarSlot(state) else nil
		if slot then
			return moveTo(player, state, uid, "Hotbar", slot)
		end
		return moveTo(player, state, uid, "Pockets")
	elseif location == "Pockets" then
		if state.open and LootService.inReach(player, state.open) then
			return moveTo(player, state, uid, "Looting")
		end
		local slot = if isEquippable(item) then firstFreeHotbarSlot(state) else nil
		return slot ~= nil and moveTo(player, state, uid, "Hotbar", slot)
	else -- Hotbar
		return moveTo(player, state, uid, "Pockets")
	end
end

local function dropItem(player: Player, state: State, uid: string): boolean
	local location, item, extra = locate(player, state, uid)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (item and root) or (location ~= "Pockets" and location ~= "Hotbar") then
		return false
	end
	detach(state, location, item, extra)
	LootService.dropPlayerItem(root.Position + root.CFrame.LookVector * 2, item)
	return true
end

local function takeOff(player: Player, state: State, uid: string): boolean
	for slot, item in state.worn do
		if item.uid == uid then
			if slot == "Back" then
				-- taking the bag off: everything must fit in your pockets without it
				local def = Items.get(item.id)
				if state.pockets:used() + (def and def.size or 1) > POCKETS_CAPACITY then
					return false
				end
				state.worn[slot] = nil
				refreshCapacity(state)
				state.pockets:add(item)
				wornChanged(player, state)
				return true
			end
			if state.pockets:add(item) > 0 then
				return false -- pockets full
			end
			state.worn[slot] = nil
			wornChanged(player, state)
			return true
		end
	end
	return false
end

local function useItem(player: Player, state: State, uid: string): boolean
	local location, item, extra = locate(player, state, uid)
	local def = item and Items.get(item.id)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not (item and def and humanoid) or (location ~= "Pockets" and location ~= "Hotbar") then
		return false
	end
	if def.category == "Repair" then
		-- fix the most worn gun you carry / armour you wear by two steps
		local worst, worstIndex = nil, 1
		local pool = {}
		if def.repairs == "Weapon" then
			for _, other in InventoryService.items(player) do
				local otherDef = Items.get(other.id)
				if otherDef and otherDef.category == "Weapon" then
					table.insert(pool, other)
				end
			end
		else
			for _, other in state.worn do
				local otherDef = Items.get(other.id)
				if otherDef and otherDef.category == "Armour" then
					table.insert(pool, other)
				end
			end
		end
		for _, other in pool do
			local index = table.find(CONDITIONS, other.condition or "Pristine") or 1
			if index > worstIndex then
				worst, worstIndex = other, index
			end
		end
		if not worst then
			return false -- nothing to repair
		end
		worst.condition = shiftCondition(worst.condition, -2)
		local tool = state.tools[worst.uid]
		if tool then
			tool:SetAttribute("Condition", worst.condition)
		end
		detach(state, location :: Location, item, extra)
		wornChanged(player, state)
		return true
	end
	if (def.category == "Armour" or def.category == "Backpack") and def.wearSlot then
		-- put it on; what you wore in that slot goes back into your pockets (needs the space)
		detach(state, location :: Location, item, extra)
		local old = state.worn[def.wearSlot]
		if old and state.pockets:add(old) > 0 then
			state.pockets:add(item, true) -- no room for the old one: undo
			return false
		end
		state.worn[def.wearSlot] = item
		refreshCapacity(state)
		wornChanged(player, state)
		return true
	end
	if def.category ~= "Medical" then
		local handler = useHandlers[def.category]
		local used = handler ~= nil and humanoid.Health > 0 and handler(player, item)
		if used and item.count <= 0 then
			detach(state, location :: Location, item, extra) -- eaten / worn: it's gone from here
		end
		return used
	end
	if humanoid.Health <= 0 or humanoid.Health >= humanoid.MaxHealth then
		return false
	end
	local now = workspace:GetServerTimeNow()
	if ((humanoid:GetAttribute("HealingUntil") :: number?) or 0) > now then
		return false -- already patching yourself up
	end
	-- the health comes in bit by bit over useTime (bandage 2 s, IFAK 4 s, medkit 7 s)
	local duration = def.useTime or 0
	local total = def.heal or 0
	if duration <= 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + total)
	else
		humanoid:SetAttribute("HealingUntil", now + duration)
		humanoid:SetAttribute("HealingItem", def.name)
		task.spawn(function()
			local steps = math.ceil(duration / 0.25)
			for _ = 1, steps do
				task.wait(duration / steps)
				if humanoid.Health <= 0 or humanoid.Parent == nil then
					break
				end
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + total / steps)
			end
			humanoid:SetAttribute("HealingUntil", nil)
		end)
	end
	item.count -= 1
	if item.count <= 0 then
		detach(state, location, item, extra)
	end
	return true
end

---------------------------------------------------------------------------------------------------
-- attachments (both items must be in YOUR pockets / hotbar)
---------------------------------------------------------------------------------------------------

local function giveBack(player: Player, state: State, attachmentId: string)
	local back = Container.newItem(attachmentId, 1)
	if state.pockets:add(back) > 0 then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			LootService.dropPlayerItem(root.Position, back) -- pockets full: it falls at your feet
		end
	end
end

local function rebuildTool(state: State, item: Item)
	if state.tools[item.uid] then
		saveToolState(item, state.tools[item.uid])
		destroyTool(state, item.uid) -- the next sync builds it again with the new parts
	end
end

local function attachItem(player: Player, state: State, uid: string, weaponUid: string): boolean
	local aLoc, aItem, aExtra = locate(player, state, uid)
	local wLoc, wItem = locate(player, state, weaponUid)
	if
		not (
			aItem
			and wItem
			and (aLoc == "Pockets" or aLoc == "Hotbar")
			and (wLoc == "Pockets" or wLoc == "Hotbar")
		)
	then
		return false
	end
	local aDef, wDef = Items.get(aItem.id), Items.get(wItem.id)
	local attachmentId = aDef and aDef.attachmentId
	local att = attachmentId and Attachments.get(attachmentId)
	if not (att and wDef and wDef.weaponId and Attachments.fits(att.id, wDef.weaponId)) then
		return false
	end
	detach(state, aLoc :: Location, aItem, aExtra)
	local attachments = wItem.attachments or {}
	local old = attachments[att.slot]
	attachments[att.slot] = att.id
	wItem.attachments = attachments
	if old then
		giveBack(player, state, old)
	end
	rebuildTool(state, wItem)
	return true
end

local function detachAttachment(player: Player, state: State, weaponUid: string, slotName: string): boolean
	local wLoc, wItem = locate(player, state, weaponUid)
	if not (wItem and (wLoc == "Pockets" or wLoc == "Hotbar") and wItem.attachments) then
		return false
	end
	local id = wItem.attachments[slotName]
	if not id then
		return false
	end
	wItem.attachments[slotName] = nil
	if next(wItem.attachments) == nil then
		wItem.attachments = nil
	end
	giveBack(player, state, id)
	rebuildTool(state, wItem)
	return true
end

local function paintItem(player: Player, state: State, weaponUid: string, skinId: string): boolean
	local location, item = locate(player, state, weaponUid)
	local def = item and Items.get(item.id)
	if
		not (
			item
			and def
			and def.weaponId
			and (location == "Pockets" or location == "Hotbar")
			and WeaponSkins.get(skinId)
		)
	then
		return false
	end
	item.skin = if skinId == "Factory" then nil else skinId
	rebuildTool(state, item)
	return true
end

local function onAction(player: Player, action: string, uid: string?, target: string?, slot: number?)
	local state = states[player]
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not (state and state.loaded and humanoid and humanoid.Health > 0) then
		return
	end

	if action == "Refresh" then
		InventoryService.sync(player)
		return
	elseif action == "Close" then
		if state.open then
			state.open.viewers[player] = nil
			state.open = nil
		end
		InventoryService.sync(player)
		return
	end
	if not uid then
		return
	end

	local openBefore = state.open
	local changed = false
	if action == "Move" and target then
		changed = moveTo(player, state, uid, target, slot)
	elseif action == "QuickMove" then
		changed = quickMove(player, state, uid)
	elseif action == "Drop" then
		changed = dropItem(player, state, uid)
	elseif action == "Use" then
		changed = useItem(player, state, uid)
	elseif action == "TakeOff" then
		changed = takeOff(player, state, uid)
	elseif action == "Attach" and target then
		changed = attachItem(player, state, uid, target)
	elseif action == "Skin" and target then
		changed = paintItem(player, state, uid, target)
	elseif action == "Detach" and target then
		changed = detachAttachment(player, state, uid, target)
	end

	if not changed then
		-- normal when clicking faster than the server answers; repeated nonsense gets noticed
		FlagLog.strike(player, "BadInventoryAction", action .. " " .. tostring(target))
	end
	InventoryService.sync(player)
	if openBefore then
		syncViewers(openBefore)
	end
end

---------------------------------------------------------------------------------------------------
-- save data
---------------------------------------------------------------------------------------------------

local function serializeItem(item: Item)
	return {
		id = item.id,
		count = item.count,
		mag = item.mag,
		condition = item.condition,
		fuel = item.fuel,
		attachments = item.attachments,
		skin = item.skin,
	}
end

local function serialize(state: State)
	flushTools(state)
	local pockets = {}
	for _, item in state.pockets.items do
		table.insert(pockets, serializeItem(item))
	end
	local hotbar = {}
	for slot = 1, HOTBAR_SIZE do
		local item = state.hotbar[slot]
		hotbar[slot] = if item then serializeItem(item) else false
	end
	local worn = {}
	for _, item in state.worn do
		table.insert(worn, serializeItem(item))
	end
	return { version = 1, pockets = pockets, hotbar = hotbar, worn = worn }
end

local function deserializeItem(saved: any): Item?
	if type(saved) ~= "table" or type(saved.id) ~= "string" or not Items.get(saved.id) then
		return nil
	end
	local count = if type(saved.count) == "number" then math.max(1, math.floor(saved.count)) else 1
	return Container.newItem(saved.id, count, {
		mag = if type(saved.mag) == "number" then saved.mag else nil,
		condition = if type(saved.condition) == "string" then saved.condition else nil,
		fuel = if type(saved.fuel) == "number" then saved.fuel else nil,
		attachments = Attachments.clean(saved.attachments, saved.id),
		skin = if WeaponSkins.get(saved.skin) then saved.skin else nil,
	})
end

local function giveStudioKit(state: State)
	local kit = GameConfig.Dev.StudioKit
	for slot, entry in kit.hotbar do
		if slot <= HOTBAR_SIZE and Items.get(entry.id) then
			state.hotbar[slot] =
				Container.newItem(entry.id, entry.count or 1, { condition = entry.condition })
		end
	end
	for _, entry in kit.pockets do
		if Items.get(entry.id) then
			state.pockets:add(Container.newItem(entry.id, entry.count or 1, { fuel = entry.fuel }))
		end
	end
end

local function isEmpty(state: State): boolean
	if #state.pockets.items > 0 then
		return false
	end
	for _, item in state.hotbar do
		if item then
			return false
		end
	end
	return next(state.worn) == nil
end

local function save(player: Player, release: boolean)
	local state = states[player]
	if state and state.loaded and state.saveEnabled then
		DataService.save(player, serialize(state), release)
	end
end

---------------------------------------------------------------------------------------------------
-- players
---------------------------------------------------------------------------------------------------

local function onDied(player: Player, character: Model)
	local state = states[player]
	if not state or not state.loaded then
		return
	end
	flushTools(state)
	local carried: { Item } = {}
	for _, item in state.pockets.items do
		table.insert(carried, item)
	end
	for slot, item in state.hotbar do
		if item then
			table.insert(carried, item)
			state.hotbar[slot] = false
		end
	end
	for _, item in state.worn do
		table.insert(carried, item)
	end
	table.clear(state.worn)
	table.clear(state.pockets.items)
	for uid in state.tools do
		destroyTool(state, uid)
	end
	if state.open then
		state.open.viewers[player] = nil
		state.open = nil
	end
	-- Lose Inventory: everything stays on your body for others to loot
	LootService.createPlayerBody(character, carried, player.DisplayName)
	character:Destroy()
	InventoryService.sync(player)
	task.spawn(save, player, false)
end

local function onCharacter(player: Player, character: Model)
	local state = states[player]
	if not state then
		return
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.BreakJointsOnDeath = false -- keep the body in one piece so it can become a lootable body
	humanoid.Died:Connect(function()
		onDied(player, character)
	end)
	-- armour wears down from hits (Damage counts them on the humanoid)
	for _, pair in { { "ArmorHitHead", "Hat" }, { "ArmorHitBody", "Vest" } } do
		humanoid:GetAttributeChangedSignal(pair[1]):Connect(function()
			local piece = state.worn[pair[2]]
			if piece and math.random() < WEAR_CHANCE and piece.condition ~= "Broken" then
				piece.condition = shiftCondition(piece.condition, 1)
				applyArmour(player, state)
				InventoryService.sync(player)
			end
		end)
	end
	if RunService:IsStudio() and GameConfig.Dev.GiveAllWeaponsInStudio and isEmpty(state) then
		giveStudioKit(state)
	end
	table.clear(state.tools) -- the old Backpack (and its tools) is gone after respawning
	wornChanged(player, state) -- armour + look on the new body
	player:WaitForChild("Backpack")
	InventoryService.sync(player)
end

local function onPlayerAdded(player: Player)
	local state: State = {
		pockets = Container.new("Direct Storage", POCKETS_CAPACITY),
		hotbar = table.create(HOTBAR_SIZE, false),
		worn = {},
		tools = {},
		open = nil,
		loaded = false,
		saveEnabled = false,
		syncQueued = false,
		openUiNext = false,
	}
	states[player] = state

	local data, status = DataService.load(player)
	if player.Parent ~= Players then
		return
	end
	if status == "locked" then
		player:Kick("Your data is still being saved on another server. Please rejoin in a minute.")
		return
	end
	state.saveEnabled = status == "ok"
	if type(data) == "table" then
		for _, saved in (if type(data.pockets) == "table" then data.pockets else {}) do
			local item = deserializeItem(saved)
			if item then
				state.pockets:add(item, true)
			end
		end
		if type(data.hotbar) == "table" then
			for slot = 1, HOTBAR_SIZE do
				local item = deserializeItem(data.hotbar[slot])
				state.hotbar[slot] = if item and isEquippable(item) then item else false
			end
		end
	end
	if type(data) == "table" and type(data.worn) == "table" then
		for _, saved in data.worn do
			local item = deserializeItem(saved)
			local def = item and Items.get(item.id)
			if item and def and def.wearSlot and not state.worn[def.wearSlot] then
				state.worn[def.wearSlot] = item
			end
		end
	end
	state.loaded = true
	wornChanged(player, state)

	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

---------------------------------------------------------------------------------------------------

function InventoryService.init()
	Guard.connect(Remotes.event("InventoryAction"), {
		name = "InventoryAction",
		rate = 10,
		burst = 15,
		args = {
			Guard.Check.enum({
				"Move",
				"QuickMove",
				"Drop",
				"Use",
				"Refresh",
				"Close",
				"Attach",
				"Detach",
				"Skin",
			}),
			Guard.Check.optional(Guard.Check.string(64)),
			Guard.Check.optional(Guard.Check.enum({ "Pockets", "Hotbar", "Looting" })),
			Guard.Check.optional(Guard.Check.integer(1, HOTBAR_SIZE)),
		},
	}, onAction)

	LootService.onOpened(function(player, container)
		local state = states[player]
		if not (state and state.loaded and LootService.inReach(player, container)) then
			return
		end
		if state.open then
			state.open.viewers[player] = nil
		end
		state.open = container
		container.viewers[player] = true
		InventoryService.sync(player, true)
	end)

	LootService.onPickup(function(player, entry)
		local state = states[player]
		if not (state and state.loaded) then
			return
		end
		local item = entry.item
		local slot = if isEquippable(item) then firstFreeHotbarSlot(state) else nil
		if slot then
			moveTo(player, state, item.uid, "Hotbar", slot)
		else
			moveTo(player, state, item.uid, "Pockets")
		end
		-- still on the ground = no room: open the inventory screen so the player sees why
		InventoryService.sync(player, LootService.findGround(item.uid) ~= nil)
	end)
end

function InventoryService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		-- COMBAT LOG: leaving within CombatSeconds of a fight leaves your body (and all your gear)
		-- behind for the others, exactly as if you had died
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local combatAt = humanoid and humanoid:GetAttribute("CombatAt") :: number?
		if
			character
			and humanoid
			and humanoid.Health > 0
			and combatAt
			and os.clock() - combatAt < GameInfo.ServerBrowser.CombatSeconds
		then
			FlagLog.add(player, "CombatLog", "left the game during a fight")
			onDied(player, character)
		end
		local state = states[player]
		if state and state.open then
			state.open.viewers[player] = nil
		end
		save(player, true)
		states[player] = nil
	end)

	-- close containers you walked away from
	task.spawn(function()
		while true do
			task.wait(1)
			for player, state in states do
				local open = state.open
				if open and not LootService.inReach(player, open) then
					open.viewers[player] = nil
					state.open = nil
					InventoryService.sync(player)
				end
			end
		end
	end)

	-- autosave
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player in states do
				task.spawn(save, player, false)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in states do
			pending += 1
			task.spawn(function()
				save(player, true)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.2)
		end
	end)
end

return InventoryService
