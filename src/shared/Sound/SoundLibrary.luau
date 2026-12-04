--[[
	SoundLibrary
	Every sound in the game has a SLOT name ("Pistol_Fire", "Zombie_Groan", "Step_Grass"...).
	The sound that plays for a slot comes from:
	  1. SoundService > HollowSounds > a Sound named like the slot (you paste its SoundId in Studio), or
	  2. the default below (a few use sounds that come with Roblox), or nothing.
	Create the folder with every slot once (docs/15-SOUNDS-ANIMATIONS.md):
	  require(game.ServerScriptService.Server.Dev.SoundSetup).create()
	Then for each Sound: Toolbox > Audio > find a sound > right-click > Copy Asset ID > paste into SoundId.
]]

local SoundService = game:GetService("SoundService")

export type Slot = { name: string, about: string, default: string }

local STEP = "rbxasset://sounds/action_footsteps_plastic.mp3" -- comes with Roblox

local SLOTS: { Slot } = {
	-- guns (one set per gun; Gun_* are shared)
	{ name = "Gun_Empty", about = "dry click: empty or jammed", default = "" },
	{ name = "Gun_Equip", about = "taking a gun out", default = "" },
	-- zombies
	{ name = "Zombie_Groan", about = "every few seconds", default = "" },
	{ name = "Zombie_Alert", about = "when one spots you", default = "" },
	{ name = "Zombie_Attack", about = "a swipe / bite", default = "" },
	{ name = "Zombie_Death", about = "when one dies", default = "" },
	-- hits
	{ name = "Impact_Flesh", about = "bullet hits a body", default = "" },
	{ name = "Impact_Hard", about = "concrete / rock / brick", default = "" },
	{ name = "Impact_Soft", about = "grass / dirt / snow", default = "" },
	{ name = "Impact_Metal", about = "metal", default = "" },
	{ name = "Impact_Wood", about = "wood", default = "" },
	{ name = "Hitmarker", about = "you hit someone", default = "" },
	{ name = "Kill", about = "you killed someone", default = "" },
	-- footsteps by ground
	{ name = "Step_Grass", about = "walking on grass", default = STEP },
	{ name = "Step_Dirt", about = "dirt / mud / sand", default = STEP },
	{ name = "Step_Concrete", about = "concrete / asphalt / brick", default = STEP },
	{ name = "Step_Wood", about = "wooden floors", default = STEP },
	{ name = "Step_Metal", about = "metal", default = STEP },
	{ name = "Step_Snow", about = "snow (winter grass)", default = STEP },
	-- vehicles
	{ name = "Engine_Sedan", about = "car engine LOOP (pitch follows speed)", default = "" },
	{ name = "Engine_Motorcycle", about = "bike engine LOOP", default = "" },
	-- world
	{ name = "Door_Open", about = "door opens", default = "" },
	{ name = "Door_Close", about = "door closes", default = "" },
	{ name = "Loot_Search", about = "searching a container", default = "" },
	{ name = "Plane_Flyby", about = "supply plane LOOP", default = "" },
	{ name = "Supply_Land", about = "supply crate hits the ground", default = "" },
	{ name = "Ambience_Wind", about = "wind LOOP (day)", default = "" },
	{ name = "Ambience_Night", about = "crickets / night LOOP", default = "" },
	{ name = "Ambience_Crow", about = "a distant crow (random)", default = "" },
	{ name = "Ambience_Dog", about = "a distant dog barking once (random)", default = "" },
	{ name = "UI_Click", about = "menu buttons", default = "" },
	{ name = "Ping", about = "a faction mate pinged", default = "" },
}

local WEAPONS = {
	"Pistol",
	"Rifle",
	"Shotgun",
	"Crossbow",
	"M1911",
	"HandCannon",
	"Revolver",
	"SMG",
	"AssaultRifle",
	"BattleRifle",
	"HuntingRifle",
	"AntiMateriel",
	"CombatShotgun",
	"DoubleBarrel",
	"BullpupRifle",
	"BullpupCarbine",
	"Rifle20mm",
}
for _, id in WEAPONS do
	table.insert(SLOTS, 1, { name = id .. "_Reload", about = id .. " reload", default = "" })
	table.insert(SLOTS, 1, { name = id .. "_Fire", about = id .. " shot", default = "" })
end

local byName: { [string]: Slot } = {}
for _, slot in SLOTS do
	byName[slot.name] = slot
end

local SoundLibrary = {}
SoundLibrary.Slots = SLOTS
SoundLibrary.FolderName = "HollowSounds"

-- The sound id for a slot name. A full id ("rbxassetid://..." / "rbxasset://...") is returned as is.
function SoundLibrary.id(slotOrId: string?): string
	if not slotOrId or slotOrId == "" then
		return ""
	end
	if string.find(slotOrId, "://", 1, true) then
		return slotOrId
	end
	local folder = SoundService:FindFirstChild(SoundLibrary.FolderName)
	local custom = folder and folder:FindFirstChild(slotOrId)
	if custom and custom:IsA("Sound") and custom.SoundId ~= "" then
		return custom.SoundId
	end
	local slot = byName[slotOrId]
	return if slot then slot.default else ""
end

-- Volume set on the Sound in the folder (so you can make a loud sound quieter), else 1.
function SoundLibrary.volume(slotName: string): number
	local folder = SoundService:FindFirstChild(SoundLibrary.FolderName)
	local custom = folder and folder:FindFirstChild(slotName)
	return if custom and custom:IsA("Sound") then custom.Volume else 1
end

return SoundLibrary
