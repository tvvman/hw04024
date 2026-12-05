--[[
	Items
	Every item that can exist in an inventory, container or on the ground.

	size       how many inventory slots it takes (Direct Storage has 20). Also its tile shape:
	           1 = 1x1, 2 = 2x1, 3 = 3x1, 4 = 2x2
	stack      how many fit in one stack (1 = no stacking)
	category   Weapon / Ammo / Throwable / Medical / Fuel decides what you can do with it:
	           Weapon + Throwable can go in the hotbar; Medical can be used (heals);
	           Ammo feeds guns of the same ammoType; Fuel refuels a vehicle next to you
	icon       optional Roblox image id for the tile ("" = text tile)
]]

export type Category =
	"Weapon"
	| "Ammo"
	| "Throwable"
	| "Medical"
	| "Fuel"
	| "Attachment"
	| "Food"
	| "Backpack"
	| "Armour"
	| "Radio"
	| "Melee"
	| "Repair"

export type ItemDef = {
	id: string,
	name: string,
	description: string,
	category: Category,
	size: number,
	stack: number,
	icon: string,
	weaponId: string?, -- Weapon: id in Weapons.luau
	throwableId: string?, -- Throwable: id in Throwables.luau
	ammoType: string?, -- Ammo: matches Weapons.luau ammoType
	heal: number?, -- Medical: health restored per use
	fuelCapacity: number?, -- Fuel: litres when full
	attachmentId: string?, -- Attachment: id in Attachments.luau
	melee: { damage: number, range: number, cooldown: number, headMultiplier: number }?, -- Melee
	repairs: string?, -- Repair: "Weapon" or "Armour"
	useTime: number?, -- Medical: seconds the healing takes (health comes in bit by bit)
	hunger: number?, -- Food: hunger restored (0-100)
	thirst: number?, -- Food: thirst restored (0-100)
	extraSlots: number?, -- Backpack: more pocket space while you wear it
	wearSlot: string?, -- Armour: the look slot it covers (Hat / Vest)
	wearStyle: string?, -- Armour: style name in Clothing.luau
	wearColor: number?, -- Armour: colour position in that slot
	armorHead: number?, -- Armour: 0..1 less damage to the head
	armorBody: number?, -- Armour: 0..1 less damage everywhere else (also zombie bites),
}

local ITEMS: { [string]: ItemDef } = {
	-- weapons (item id = weapon id)
	Pistol = {
		id = "Pistol",
		name = "Glock 17",
		description = "Reliable semi-auto sidearm. Takes 9mm.",
		category = "Weapon",
		size = 2,
		stack = 1,
		icon = "",
		weaponId = "Pistol",
	},
	Rifle = {
		id = "Rifle",
		name = "AK-47",
		description = "Full-auto rifle. Loud. Takes 5.56mm.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "Rifle",
	},
	Shotgun = {
		id = "Shotgun",
		name = "Remington 870",
		description = "Devastating up close, useless far away. Takes 12 gauge shells.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "Shotgun",
	},
	Crossbow = {
		id = "Crossbow",
		name = "Hunting Crossbow",
		description = "Almost silent. The Hollow won't hear it. Takes bolts.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "Crossbow",
	},

	-- more guns (stand-in models until the Forma models are imported: docs/08-GUN-MODELS.md)
	M1911 = {
		id = "M1911",
		name = "M1911",
		description = "Old steel sidearm. Hits hard, holds 7. Takes .45 ACP.",
		category = "Weapon",
		size = 2,
		stack = 1,
		icon = "",
		weaponId = "M1911",
	},
	HandCannon = {
		id = "HandCannon",
		name = "Desert Eagle .50",
		description = "Huge semi-auto pistol. Brutal recoil. Takes .50 AE.",
		category = "Weapon",
		size = 2,
		stack = 1,
		icon = "",
		weaponId = "HandCannon",
	},
	Revolver = {
		id = "Revolver",
		name = "Colt Python .357",
		description = "Six shots, never jams. Slow to reload. Takes .357.",
		category = "Weapon",
		size = 2,
		stack = 1,
		icon = "",
		weaponId = "Revolver",
	},
	SMG = {
		id = "SMG",
		name = "MP5",
		description = "Fast-firing 9mm submachine gun. Great up close.",
		category = "Weapon",
		size = 2,
		stack = 1,
		icon = "",
		weaponId = "SMG",
	},
	AssaultRifle = {
		id = "AssaultRifle",
		name = "M16A2",
		description = "Military rifle, full auto. Takes 5.56mm.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "AssaultRifle",
	},
	BattleRifle = {
		id = "BattleRifle",
		name = "SCAR-H",
		description = "Heavy 7.62mm rifle. Hits like a truck. Takes 7.62mm.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "BattleRifle",
	},
	HuntingRifle = {
		id = "HuntingRifle",
		name = "M40",
		description = "Bolt-action rifle with a scope. One shot, one kill. Takes 7.62mm.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "HuntingRifle",
	},
	AntiMateriel = {
		id = "AntiMateriel",
		name = "Barrett M82A1",
		description = "Enormous .50 rifle. Deafening. The rarest gun on the island.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "AntiMateriel",
	},
	CombatShotgun = {
		id = "CombatShotgun",
		name = "SPAS-12",
		description = "Semi-auto shotgun with a folding stock. Takes 12 gauge.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "CombatShotgun",
	},
	DoubleBarrel = {
		id = "DoubleBarrel",
		name = "Double-Barrel",
		description = "Two barrels, two shots, very loud. Takes 12 gauge.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "DoubleBarrel",
	},
	-- more guns 2
	BullpupRifle = {
		id = "BullpupRifle",
		name = "Steyr AUG",
		description = "Compact bullpup rifle with a built-in scope. Takes 5.56mm.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "BullpupRifle",
	},
	BullpupCarbine = {
		id = "BullpupCarbine",
		name = "FAMAS F1",
		description = "Very fast-firing bullpup carbine. Takes 5.56mm.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "BullpupCarbine",
	},
	Rifle20mm = {
		id = "Rifle20mm",
		name = "Anzio 20mm",
		description = "A monster of a rifle. One shot stops anything. The rarest gun on the island.",
		category = "Weapon",
		size = 4,
		stack = 1,
		icon = "",
		weaponId = "Rifle20mm",
	},
	-- attachments (right-click -> Attach to ...)
	Suppressor = {
		id = "Suppressor",
		name = "Suppressor",
		description = "Screws on the muzzle. The dead hear your shots from much less far.",
		category = "Attachment",
		size = 1,
		stack = 1,
		icon = "",
		attachmentId = "Suppressor",
	},
	RedDot = {
		id = "RedDot",
		name = "Red Dot Sight",
		description = "A small reflex sight for a clearer aim.",
		category = "Attachment",
		size = 1,
		stack = 1,
		icon = "",
		attachmentId = "RedDot",
	},
	Scope4x = {
		id = "Scope4x",
		name = "4x Scope",
		description = "Strong zoom for rifles.",
		category = "Attachment",
		size = 1,
		stack = 1,
		icon = "",
		attachmentId = "Scope4x",
	},
	ExtendedMag = {
		id = "ExtendedMag",
		name = "Extended Magazine",
		description = "50% more rounds per magazine.",
		category = "Attachment",
		size = 1,
		stack = 1,
		icon = "",
		attachmentId = "ExtendedMag",
	},
	Foregrip = {
		id = "Foregrip",
		name = "Foregrip",
		description = "A grip under the barrel: 30% less recoil.",
		category = "Attachment",
		size = 1,
		stack = 1,
		icon = "",
		attachmentId = "Foregrip",
	},
	-- food & water (right-click -> Eat / Drink)
	CannedBeans = {
		id = "CannedBeans",
		name = "Canned Beans",
		description = "Salty and filling.",
		category = "Food",
		size = 1,
		stack = 4,
		icon = "",
		hunger = 35,
		thirst = -3,
	},
	MRE = {
		id = "MRE",
		name = "MRE Ration",
		description = "A full military meal.",
		category = "Food",
		size = 2,
		stack = 2,
		icon = "",
		hunger = 60,
		thirst = 10,
	},
	Chips = {
		id = "Chips",
		name = "Bag of Chips",
		description = "Better than nothing.",
		category = "Food",
		size = 1,
		stack = 5,
		icon = "",
		hunger = 15,
		thirst = -5,
	},
	WaterBottle = {
		id = "WaterBottle",
		name = "Water Bottle",
		description = "Clean drinking water.",
		category = "Food",
		size = 1,
		stack = 4,
		icon = "",
		thirst = 45,
	},
	Soda = {
		id = "Soda",
		name = "Can of Soda",
		description = "Warm and flat, but wet.",
		category = "Food",
		size = 1,
		stack = 6,
		icon = "",
		thirst = 25,
		hunger = 5,
	},
	-- radio: carry one and press T to talk to your faction (no faction: the open channel)
	Radio = {
		id = "Radio",
		name = "Hand Radio",
		description = "Press [T] to talk. Your faction hears you; with no faction, every survivor with a radio does.",
		category = "Radio",
		size = 1,
		stack = 1,
		icon = "",
	},
	-- melee weapons (hotbar, click to swing): quiet, never run out
	Knife = {
		id = "Knife",
		name = "Combat Knife",
		description = "Fast and quiet. 25 damage.",
		category = "Melee",
		size = 1,
		stack = 1,
		icon = "",
		melee = { damage = 25, range = 5, cooldown = 0.45, headMultiplier = 1.5 },
	},
	Machete = {
		id = "Machete",
		name = "Machete",
		description = "40 damage, good reach.",
		category = "Melee",
		size = 2,
		stack = 1,
		icon = "",
		melee = { damage = 40, range = 6, cooldown = 0.7, headMultiplier = 1.6 },
	},
	Crowbar = {
		id = "Crowbar",
		name = "Crowbar",
		description = "35 damage. Heavy steel.",
		category = "Melee",
		size = 2,
		stack = 1,
		icon = "",
		melee = { damage = 35, range = 6, cooldown = 0.75, headMultiplier = 1.8 },
	},
	BaseballBat = {
		id = "BaseballBat",
		name = "Baseball Bat",
		description = "45 damage, slow swing.",
		category = "Melee",
		size = 3,
		stack = 1,
		icon = "",
		melee = { damage = 45, range = 6.5, cooldown = 0.9, headMultiplier = 1.8 },
	},
	FireAxe = {
		id = "FireAxe",
		name = "Fire Axe",
		description = "70 damage. Very slow.",
		category = "Melee",
		size = 3,
		stack = 1,
		icon = "",
		melee = { damage = 70, range = 7, cooldown = 1.3, headMultiplier = 2 },
	},
	-- repair kits (right-click -> Use): +2 condition steps (Broken -> Worn, Damaged -> Pristine)
	WeaponRepairKit = {
		id = "WeaponRepairKit",
		name = "Weapon Repair Kit",
		description = "Fixes the most worn gun you carry by 2 steps (fewer jams).",
		category = "Repair",
		size = 2,
		stack = 1,
		icon = "",
		repairs = "Weapon",
	},
	ArmorRepairKit = {
		id = "ArmorRepairKit",
		name = "Armor Repair Kit",
		description = "Fixes the most worn armour you wear by 2 steps (more protection).",
		category = "Repair",
		size = 2,
		stack = 1,
		icon = "",
		repairs = "Armour",
	},
	-- night vision: wear it (NVG slot), press Y to switch it on / off
	NVG = {
		id = "NVG",
		name = "Night Vision Goggles",
		description = "Wear it, then [Y] to see in the dark.",
		category = "Armour",
		size = 2,
		stack = 1,
		icon = "",
		wearSlot = "Eyes",
	},
	-- armour (right-click -> Wear): less damage while worn; dropped on your body when you die
	CombatHelmet = {
		id = "CombatHelmet",
		name = "Combat Helmet",
		description = "-45% damage to the head.",
		category = "Armour",
		size = 2,
		stack = 1,
		icon = "",
		wearSlot = "Hat",
		wearStyle = "Helmet",
		wearColor = 5,
		armorHead = 0.45,
	},
	RiotHelmet = {
		id = "RiotHelmet",
		name = "Riot Helmet",
		description = "-30% damage to the head.",
		category = "Armour",
		size = 2,
		stack = 1,
		icon = "",
		wearSlot = "Hat",
		wearStyle = "Helmet",
		wearColor = 1,
		armorHead = 0.3,
	},
	PlateCarrier = {
		id = "PlateCarrier",
		name = "Plate Carrier",
		description = "-40% damage to the body.",
		category = "Armour",
		size = 4,
		stack = 1,
		icon = "",
		wearSlot = "Vest",
		wearStyle = "Plate Carrier",
		wearColor = 5,
		armorBody = 0.4,
	},
	PoliceVest = {
		id = "PoliceVest",
		name = "Police Vest",
		description = "-25% damage to the body.",
		category = "Armour",
		size = 3,
		stack = 1,
		icon = "",
		wearSlot = "Vest",
		wearStyle = "Plate Carrier",
		wearColor = 1,
		armorBody = 0.25,
	},
	ChestRig = {
		id = "ChestRig",
		name = "Chest Rig",
		description = "-10% damage to the body. Light.",
		category = "Armour",
		size = 2,
		stack = 1,
		icon = "",
		wearSlot = "Vest",
		wearStyle = "Chest Rig",
		wearColor = 5,
		armorBody = 0.1,
	},
	-- backpacks (right-click -> Wear): more pocket space
	Daypack = {
		id = "Daypack",
		name = "Daypack",
		description = "A small backpack: +10 pocket space.",
		category = "Backpack",
		size = 3,
		stack = 1,
		icon = "",
		extraSlots = 10,
		wearSlot = "Back",
		wearStyle = "Daypack",
		wearColor = 7,
	},
	HikingPack = {
		id = "HikingPack",
		name = "Hiking Pack",
		description = "A big backpack: +20 pocket space.",
		category = "Backpack",
		size = 4,
		stack = 1,
		icon = "",
		extraSlots = 20,
		wearSlot = "Back",
		wearStyle = "Hiking Pack",
		wearColor = 7,
	},
	-- ammo
	Ammo20mm = {
		id = "Ammo20mm",
		name = "20mm Shells",
		description = "Huge 20mm rifle shells. Almost impossible to find.",
		category = "Ammo",
		size = 1,
		stack = 6,
		icon = "",
		ammoType = "20mm",
	},
	Ammo45 = {
		id = "Ammo45",
		name = ".45 ACP Rounds",
		description = "Heavy pistol ammunition.",
		category = "Ammo",
		size = 1,
		stack = 42,
		icon = "",
		ammoType = "45",
	},
	Ammo50AE = {
		id = "Ammo50AE",
		name = ".50 AE Rounds",
		description = "Hand cannon ammunition.",
		category = "Ammo",
		size = 1,
		stack = 21,
		icon = "",
		ammoType = "50AE",
	},
	Ammo357 = {
		id = "Ammo357",
		name = ".357 Rounds",
		description = "Revolver ammunition.",
		category = "Ammo",
		size = 1,
		stack = 36,
		icon = "",
		ammoType = "357",
	},
	Ammo762 = {
		id = "Ammo762",
		name = "7.62mm Rounds",
		description = "Battle and hunting rifle ammunition.",
		category = "Ammo",
		size = 1,
		stack = 40,
		icon = "",
		ammoType = "762",
	},
	Ammo50BMG = {
		id = "Ammo50BMG",
		name = ".50 BMG Rounds",
		description = "Anti-materiel rifle ammunition.",
		category = "Ammo",
		size = 1,
		stack = 10,
		icon = "",
		ammoType = "50BMG",
	},
	Ammo9mm = {
		id = "Ammo9mm",
		name = "9mm Rounds",
		description = "Pistol ammunition.",
		category = "Ammo",
		size = 1,
		stack = 60,
		icon = "",
		ammoType = "9mm",
	},
	Ammo556 = {
		id = "Ammo556",
		name = "5.56mm Rounds",
		description = "Rifle ammunition.",
		category = "Ammo",
		size = 1,
		stack = 60,
		icon = "",
		ammoType = "556",
	},
	Ammo12ga = {
		id = "Ammo12ga",
		name = "12 Gauge Shells",
		description = "Shotgun shells.",
		category = "Ammo",
		size = 1,
		stack = 24,
		icon = "",
		ammoType = "12ga",
	},
	Bolts = {
		id = "Bolts",
		name = "Crossbow Bolts",
		description = "Steel-tipped bolts.",
		category = "Ammo",
		size = 1,
		stack = 12,
		icon = "",
		ammoType = "Bolt",
	},

	-- throwables
	Bottle = {
		id = "Bottle",
		name = "Glass Bottle",
		description = "Throw it to make noise and pull the Hollow away from you.",
		category = "Throwable",
		size = 1,
		stack = 5,
		icon = "",
		throwableId = "Bottle",
	},
	Rock = {
		id = "Rock",
		name = "Rock",
		description = "A quieter distraction than a bottle.",
		category = "Throwable",
		size = 1,
		stack = 5,
		icon = "",
		throwableId = "Rock",
	},

	-- vehicles
	JerryCan = {
		id = "JerryCan",
		name = "Jerry Can",
		description = "Fuel for vehicles. Stand next to a vehicle and choose Refuel.",
		category = "Fuel",
		size = 3,
		stack = 1,
		icon = "",
		fuelCapacity = 20,
	},

	-- medical
	Bandage = {
		id = "Bandage",
		name = "Bandage",
		description = "+20 health over 2 s.",
		category = "Medical",
		size = 1,
		stack = 5,
		icon = "",
		heal = 20,
		useTime = 2,
	},
	IFAK = {
		id = "IFAK",
		name = "IFAK",
		description = "Individual first aid kit: +50 health over 4 s.",
		category = "Medical",
		size = 2,
		stack = 2,
		icon = "",
		heal = 50,
		useTime = 4,
	},
	FirstAidKit = {
		id = "FirstAidKit",
		name = "Medkit",
		description = "Full medkit: +100 health over 7 s.",
		category = "Medical",
		size = 4,
		stack = 1,
		icon = "",
		heal = 100,
		useTime = 7,
	},
}

for _, def in ITEMS do
	table.freeze(def)
end

-- Weapon condition (style guide section 6): worse condition = more jams.
local CONDITIONS = { "Pristine", "Worn", "Damaged", "Broken" }
local JAM_MULTIPLIER = { Pristine = 1, Worn = 2, Damaged = 4, Broken = 10 }

local module = {}

module.Conditions = CONDITIONS

function module.get(id: string): ItemDef?
	return ITEMS[id]
end

function module.all(): { [string]: ItemDef }
	return ITEMS
end

function module.jamMultiplier(condition: string?): number
	return JAM_MULTIPLIER[condition or "Pristine"] or 1
end

-- The ammo item that feeds guns with this ammoType.
function module.ammoItemFor(ammoType: string): string?
	for id, def in ITEMS do
		if def.ammoType == ammoType then
			return id
		end
	end
	return nil
end

-- Tile shape in the inventory grid (columns, rows).
function module.tileShape(size: number): Vector2
	if size >= 4 then
		return Vector2.new(2, 2)
	end
	return Vector2.new(math.max(size, 1), 1)
end

return table.freeze(module)
