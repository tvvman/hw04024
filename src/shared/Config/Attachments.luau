--[[
	Attachments
	Things you put on a gun (TAB: right-click the attachment -> "Attach to ..."; right-click the gun ->
	"Remove ..."). One per slot. The SERVER applies the effects (noise, magazine size); the client
	only uses them for the view (zoom, recoil feel, the parts you see on the gun).

	  Suppressor    Muzzle       zombies hear the shot much less far (noise x0.35)
	  Red Dot       Optic        clearer, slightly closer aim
	  4x Scope      Optic        strong zoom when aiming (rifles)
	  Extended Mag  Magazine     +50% rounds per magazine
	  Foregrip      Underbarrel  30% less recoil
]]

export type Def = {
	id: string,
	name: string,
	slot: string,
	fits: { string },
	noise: number?,
	aimFov: number?,
	magMultiplier: number?,
	recoil: number?,
}

local PISTOLS = { "Pistol", "M1911", "HandCannon" }
local AUTO = { "SMG", "Rifle", "AssaultRifle", "BattleRifle", "BullpupRifle", "BullpupCarbine" }
local SNIPERS = { "HuntingRifle", "AntiMateriel", "Rifle20mm" }

local function join(...: { string }): { string }
	local list = {}
	for _, part in { ... } do
		for _, id in part do
			table.insert(list, id)
		end
	end
	return list
end

local DEFS: { [string]: Def } = {
	Suppressor = {
		id = "Suppressor",
		name = "Suppressor",
		slot = "Muzzle",
		fits = join(PISTOLS, AUTO, { "HuntingRifle" }),
		noise = 0.35,
	},
	RedDot = {
		id = "RedDot",
		name = "Red Dot",
		slot = "Optic",
		fits = join(PISTOLS, AUTO, { "CombatShotgun", "Shotgun", "Revolver" }),
		aimFov = 46,
	},
	Scope4x = { id = "Scope4x", name = "4x Scope", slot = "Optic", fits = join(AUTO, SNIPERS), aimFov = 20 },
	ExtendedMag = {
		id = "ExtendedMag",
		name = "Extended Mag",
		slot = "Magazine",
		fits = join(PISTOLS, AUTO, { "AntiMateriel" }),
		magMultiplier = 1.5,
	},
	Foregrip = {
		id = "Foregrip",
		name = "Foregrip",
		slot = "Underbarrel",
		fits = join(AUTO, { "CombatShotgun" }),
		recoil = 0.7,
	},
}

local Attachments = {}
Attachments.Slots = { "Muzzle", "Optic", "Magazine", "Underbarrel" }

function Attachments.get(id: string): Def?
	return DEFS[id]
end

function Attachments.fits(id: string, weaponId: string): boolean
	local def = DEFS[id]
	return def ~= nil and table.find(def.fits, weaponId) ~= nil
end

-- Only real attachments, in their own slot, that fit this gun (for loading saves).
function Attachments.clean(saved: any, weaponId: string): { [string]: string }?
	if type(saved) ~= "table" then
		return nil
	end
	local result = {}
	local any = false
	for slot, id in saved do
		local def = type(id) == "string" and DEFS[id]
		if def and def.slot == slot and Attachments.fits(id, weaponId) then
			result[slot] = id
			any = true
		end
	end
	return if any then result else nil
end

function Attachments.magSize(baseSize: number, attachments: { [string]: string }?): number
	local id = attachments and attachments.Magazine
	local def = id and DEFS[id]
	return if def and def.magMultiplier then math.floor(baseSize * def.magMultiplier) else baseSize
end

return Attachments
