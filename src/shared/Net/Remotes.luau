--[[
	Remotes
	The ONE place where all RemoteEvents are listed. The server creates them on startup;
	clients wait for them. Use Remotes.event("Name") or Remotes.unreliable("Name").

	Remember: anything a client sends can be faked by a cheater. Every client -> server
	remote MUST be connected through Server/Security/Guard (rate limit + type checks).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local DEFINITIONS: { [string]: string } = {
	-- client -> server (requests)
	WeaponFire = "RemoteEvent", -- (origin: Vector3, direction: Vector3, claimedPart: BasePart?)
	WeaponAction = "RemoteEvent", -- (action: "Reload" | "Unjam")
	Throw = "RemoteEvent", -- (direction: Vector3) throw the bottle / rock in your hands
	InventoryAction = "RemoteEvent", -- (action, itemUid?, target?, hotbarSlot?) move / drop / use / loot
	FactionAction = "RemoteEvent", -- (action, a?, b?, c?) create / invite / kick / ranks / post / banner ...
	SpawnRequest = "RemoteEvent", -- ("Play") from the main menu, ("Banner" | "Random") after dying
	PingRequest = "RemoteEvent", -- (position) G: mark this spot for my faction
	VehicleAction = "RemoteEvent", -- ("Engine") driver toggles the engine
	MovementAction = "RemoteEvent", -- ("Sprint" | "Crouch", on) or ("Slide")
	ServerAction = "RemoteEvent", -- ("List") / ("Join", jobId) / ("JoinFriend", userId) server browser
	ReportPlayer = "RemoteEvent", -- (userId, reason, details)
	SettingChange = "RemoteEvent", -- (key, value) Settings screen
	ClothingChange = "RemoteEvent", -- (outfit) Clothes tab
	AdminAction = "RemoteEvent", -- (action, userId?, value?) admin panel; the server checks you are an admin
	Emote = "RemoteEvent", -- (name | "") play an emote / stop it
	MeleeSwing = "RemoteEvent", -- (direction: Vector3) swing the melee weapon in your hands
	RadioSend = "RemoteEvent", -- (text) talk on the radio (needs a Radio item)

	-- server -> client (results / effects)
	RadioMessage = "RemoteEvent", -- (fromName, text, channel) a radio message you can hear
	HitConfirm = "RemoteEvent", -- (damage: number, headshot: boolean, killed: boolean)
	InventorySync = "RemoteEvent", -- (snapshot, openScreen) your inventory, the open container, ground items
	FactionSync = "RemoteEvent", -- (view) your faction (or invites if you have none)
	FactionInvite = "RemoteEvent", -- (factionId, factionName, fromName) popup
	FactionNotice = "RemoteEvent", -- (text) short feedback ("Name already taken", ...)
	AdminSync = "RemoteEvent", -- (kind, data) to admins only: players, flags, reports, notices
	MenuSync = "RemoteEvent", -- ("Servers", list) / ("Profile", info) / ("Settings", table) / ("Notice", text)
	DeathInfo = "RemoteEvent", -- (info) death screen: life #, cause, days survived, banner availability
	PingFx = "RemoteEvent", -- (fromPlayer, position, seconds) a faction mate's ping
	WeaponNotice = "RemoteEvent", -- (notice: string)
	ShotFx = "UnreliableRemoteEvent", -- (shooter, weaponId, origin, endPoints) to everyone but the shooter
	ProjectileFx = "UnreliableRemoteEvent", -- (shooter, weaponId, origin, velocity) to everyone but the shooter
	BloodFx = "UnreliableRemoteEvent", -- (positions) to everyone: where the SERVER says bullets hit a body
	ThrowFx = "UnreliableRemoteEvent", -- ("Launch", thrower, id, origin, velocity) / ("Impact", nil, id, position)
}

local folder: Folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for name, className in DEFINITIONS do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

local function find(name: string): Instance
	assert(DEFINITIONS[name], "Unknown remote '" .. name .. "'. Add it to DEFINITIONS in Shared/Net/Remotes.")
	local remote = folder:FindFirstChild(name)
	if not remote then
		remote = folder:WaitForChild(name, 10)
	end
	assert(remote, "Remote '" .. name .. "' was not created by the server")
	return remote
end

local Remotes = {}

function Remotes.event(name: string): RemoteEvent
	return find(name) :: RemoteEvent
end

function Remotes.unreliable(name: string): UnreliableRemoteEvent
	return find(name) :: UnreliableRemoteEvent
end

return Remotes
