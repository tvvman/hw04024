--[[
	LootTables
	What can be found where. A container or ground spawn names a table (attribute "LootTable");
	when it (re)fills, it rolls `rolls` times and picks entries by weight.

	weight     higher = more common (relative to the other entries)
	count      how many of the item (stackable items)
	condition  weapons only: chances for Pristine / Worn / Damaged / Broken (default below)
]]

export type Entry = {
	item: string,
	weight: number,
	countMin: number?,
	countMax: number?,
}

export type LootTable = {
	rollsMin: number,
	rollsMax: number,
	entries: { Entry },
}

local TABLES: { [string]: LootTable } = {
	-- houses, sheds, cars
	Residential = {
		rollsMin = 1,
		rollsMax = 3,
		entries = {
			{ item = "WaterBottle", weight = 10 },
			{ item = "CannedBeans", weight = 8 },
			{ item = "Daypack", weight = 3 },
			{ item = "M1911", weight = 3 },
			{ item = "Revolver", weight = 3 },
			{ item = "DoubleBarrel", weight = 2 },
			{ item = "Ammo45", weight = 8, countMin = 5, countMax = 14 },
			{ item = "Ammo357", weight = 6, countMin = 4, countMax = 12 },
			{ item = "Bandage", weight = 30, countMin = 1, countMax = 3 },
			{ item = "Bottle", weight = 25, countMin = 1, countMax = 2 },
			{ item = "Rock", weight = 10, countMin = 1, countMax = 2 },
			{ item = "Ammo9mm", weight = 18, countMin = 6, countMax = 18 },
			{ item = "Ammo12ga", weight = 10, countMin = 3, countMax = 8 },
			{ item = "Pistol", weight = 6 },
			{ item = "Shotgun", weight = 3 },
			{ item = "Crossbow", weight = 2 },
			{ item = "JerryCan", weight = 6 },
		},
	},

	-- military crates, checkpoints
	Military = {
		rollsMin = 2,
		rollsMax = 4,
		entries = {
			{ item = "MRE", weight = 12 },
			{ item = "HikingPack", weight = 3 },
			{ item = "Suppressor", weight = 4 },
			{ item = "RedDot", weight = 5 },
			{ item = "Scope4x", weight = 3 },
			{ item = "ExtendedMag", weight = 4 },
			{ item = "Foregrip", weight = 5 },
			{ item = "BullpupRifle", weight = 4 },
			{ item = "BullpupCarbine", weight = 4 },
			{ item = "AssaultRifle", weight = 9 },
			{ item = "SMG", weight = 6 },
			{ item = "BattleRifle", weight = 4 },
			{ item = "Ammo762", weight = 12, countMin = 10, countMax = 30 },
			{ item = "Ammo556", weight = 30, countMin = 15, countMax = 45 },
			{ item = "Ammo9mm", weight = 15, countMin = 12, countMax = 30 },
			{ item = "Rifle", weight = 10 },
			{ item = "Pistol", weight = 8 },
			{ item = "FirstAidKit", weight = 12 },
			{ item = "Bandage", weight = 15, countMin = 2, countMax = 4 },
			{ item = "Bolts", weight = 6, countMin = 3, countMax = 8 },
		},
	},

	-- hospital cabinets, first aid boxes
	Medical = {
		rollsMin = 1,
		rollsMax = 3,
		entries = {
			{ item = "Bandage", weight = 60, countMin = 1, countMax = 4 },
			{ item = "FirstAidKit", weight = 25 },
		},
	},

	-- kitchen cabinets, fridges (often empty)
	Kitchen = {
		rollsMin = 0,
		rollsMax = 2,
		entries = {
			{ item = "CannedBeans", weight = 30, countMin = 1, countMax = 2 },
			{ item = "Chips", weight = 20 },
			{ item = "WaterBottle", weight = 30 },
			{ item = "Soda", weight = 20, countMin = 1, countMax = 2 },
			{ item = "Bottle", weight = 45, countMin = 1, countMax = 3 },
			{ item = "Bandage", weight = 15, countMin = 1, countMax = 2 },
			{ item = "Rock", weight = 6, countMin = 1, countMax = 1 },
			{ item = "Ammo9mm", weight = 8, countMin = 4, countMax = 10 },
		},
	},

	-- gas station / shop shelves
	Store = {
		rollsMin = 1,
		rollsMax = 3,
		entries = {
			{ item = "Chips", weight = 20, countMin = 1, countMax = 3 },
			{ item = "Soda", weight = 20, countMin = 1, countMax = 3 },
			{ item = "WaterBottle", weight = 18, countMin = 1, countMax = 2 },
			{ item = "CannedBeans", weight = 14 },
			{ item = "Ammo45", weight = 8, countMin = 6, countMax = 14 },
			{ item = "Ammo357", weight = 6, countMin = 6, countMax = 12 },
			{ item = "Bottle", weight = 30, countMin = 1, countMax = 3 },
			{ item = "Bandage", weight = 25, countMin = 1, countMax = 3 },
			{ item = "FirstAidKit", weight = 5 },
			{ item = "Ammo9mm", weight = 12, countMin = 6, countMax = 15 },
			{ item = "Ammo12ga", weight = 10, countMin = 4, countMax = 10 },
			{ item = "JerryCan", weight = 12 },
		},
	},

	-- sheriff's outpost: weapon lockers, evidence boxes
	Police = {
		rollsMin = 1,
		rollsMax = 3,
		entries = {
			{ item = "RedDot", weight = 4 },
			{ item = "ExtendedMag", weight = 3 },
			{ item = "Foregrip", weight = 3 },
			{ item = "M1911", weight = 8 },
			{ item = "SMG", weight = 5 },
			{ item = "CombatShotgun", weight = 3 },
			{ item = "Ammo45", weight = 12, countMin = 7, countMax = 21 },
			{ item = "Pistol", weight = 14 },
			{ item = "Shotgun", weight = 10 },
			{ item = "Rifle", weight = 3 },
			{ item = "Ammo9mm", weight = 26, countMin = 8, countMax = 24 },
			{ item = "Ammo12ga", weight = 18, countMin = 4, countMax = 12 },
			{ item = "Ammo556", weight = 7, countMin = 10, countMax = 30 },
			{ item = "Bandage", weight = 10, countMin = 1, countMax = 3 },
			{ item = "FirstAidKit", weight = 4 },
		},
	},

	-- garages, barns, sheds, workbenches
	Garage = {
		rollsMin = 1,
		rollsMax = 2,
		entries = {
			{ item = "Daypack", weight = 4 },
			{ item = "HikingPack", weight = 2 },
			{ item = "WaterBottle", weight = 8 },
			{ item = "Scope4x", weight = 2 },
			{ item = "HuntingRifle", weight = 2 },
			{ item = "Ammo762", weight = 5, countMin = 5, countMax = 12 },
			{ item = "JerryCan", weight = 30 },
			{ item = "Rock", weight = 15, countMin = 1, countMax = 3 },
			{ item = "Bottle", weight = 15, countMin = 1, countMax = 2 },
			{ item = "Bolts", weight = 8, countMin = 3, countMax = 8 },
			{ item = "Crossbow", weight = 4 },
			{ item = "Ammo12ga", weight = 8, countMin = 3, countMax = 8 },
		},
	},

	-- prison cells: whatever the inmates hid
	Prison = {
		rollsMin = 0,
		rollsMax = 2,
		entries = {
			{ item = "Rock", weight = 20, countMin = 1, countMax = 2 },
			{ item = "Bottle", weight = 20, countMin = 1, countMax = 2 },
			{ item = "Bandage", weight = 25, countMin = 1, countMax = 3 },
			{ item = "Ammo9mm", weight = 18, countMin = 3, countMax = 9 },
			{ item = "Pistol", weight = 4 },
		},
	},

	-- BIG LOOT: supply drops and the prison armory (always worth the risk)
	HighTier = {
		rollsMin = 3,
		rollsMax = 5,
		entries = {
			{ item = "Suppressor", weight = 8 },
			{ item = "Scope4x", weight = 8 },
			{ item = "ExtendedMag", weight = 6 },
			{ item = "BullpupRifle", weight = 7 },
			{ item = "BullpupCarbine", weight = 7 },
			{ item = "Rifle20mm", weight = 1 }, -- the rarest gun
			{ item = "Ammo20mm", weight = 2, countMin = 2, countMax = 4 },
			{ item = "AntiMateriel", weight = 4 },
			{ item = "HandCannon", weight = 7 },
			{ item = "BattleRifle", weight = 10 },
			{ item = "AssaultRifle", weight = 10 },
			{ item = "Ammo50BMG", weight = 6, countMin = 5, countMax = 10 },
			{ item = "Ammo50AE", weight = 8, countMin = 7, countMax = 21 },
			{ item = "Ammo762", weight = 12, countMin = 20, countMax = 40 },
			{ item = "Rifle", weight = 16 },
			{ item = "Shotgun", weight = 10 },
			{ item = "Ammo556", weight = 30, countMin = 30, countMax = 60 },
			{ item = "Ammo12ga", weight = 14, countMin = 8, countMax = 24 },
			{ item = "FirstAidKit", weight = 18 },
			{ item = "Bandage", weight = 10, countMin = 3, countMax = 5 },
			{ item = "Crossbow", weight = 4 },
			{ item = "Bolts", weight = 6, countMin = 6, countMax = 12 },
		},
	},

	-- what a dead zombie might still carry (mostly nothing)
	Zombie = {
		rollsMin = 0,
		rollsMax = 1,
		entries = {
			{ item = "Chips", weight = 10 },
			{ item = "Soda", weight = 10 },
			{ item = "Bandage", weight = 40, countMin = 1, countMax = 1 },
			{ item = "Ammo9mm", weight = 30, countMin = 2, countMax = 7 },
			{ item = "Bottle", weight = 30, countMin = 1, countMax = 1 },
		},
	},
}

-- clothes & gear as loot: { slot, style, weight } (the weight is shared by its colours)
local Clothing = require(script.Parent.Clothing)
local CLOTHES: { [string]: { { any } } } = {
	Residential = {
		{ "Top", "T-Shirt", 10 },
		{ "Top", "Long Sleeve", 8 },
		{ "Top", "Hoodie", 8 },
		{ "Pants", "Jeans", 10 },
		{ "Shoes", "Sneakers", 6 },
		{ "Hat", "Cap", 6 },
		{ "Hat", "Beanie", 6 },
		{ "Face", "Bandana", 4 },
	},
	Store = {
		{ "Top", "T-Shirt", 8 },
		{ "Top", "Hoodie", 6 },
		{ "Hat", "Cap", 6 },
		{ "Shoes", "Sneakers", 5 },
		{ "Gloves", "Gloves", 4 },
	},
	Garage = {
		{ "Pants", "Work Pants", 10 },
		{ "Top", "Jacket", 6 },
		{ "Gloves", "Gloves", 8 },
		{ "Shoes", "Boots", 6 },
	},
	Police = {
		{ "Vest", "Hunting Vest", 6 },
		{ "Vest", "Plate Carrier", 3 },
		{ "Hat", "Helmet", 3 },
		{ "Top", "Jacket", 6 },
	},
	Prison = {
		{ "Top", "Long Sleeve", 8 },
		{ "Face", "Balaclava", 4 },
	},
	Military = {
		{ "Vest", "Plate Carrier", 8 },
		{ "Vest", "Chest Rig", 8 },
		{ "Hat", "Helmet", 8 },
		{ "Hat", "Boonie Hat", 6 },
		{ "Top", "Field Coat", 8 },
		{ "Pants", "Cargo Pants", 8 },
		{ "Face", "Gas Mask", 4 },
		{ "Face", "Balaclava", 4 },
	},
	HighTier = {
		{ "Vest", "Plate Carrier", 6 },
		{ "Hat", "Helmet", 6 },
		{ "Face", "Gas Mask", 4 },
	},
	Zombie = {
		{ "Top", "T-Shirt", 4 },
		{ "Hat", "Cap", 3 },
	},
}
for tableName, list in CLOTHES do
	local lootTable = TABLES[tableName]
	if lootTable then
		for _, entry in list do
			local slot = Clothing.slot(entry[1])
			local style = slot and table.find(slot.styles, entry[2])
			local colors = Clothing.WearColors[entry[1]]
			if slot and style and colors then
				for _, color in colors do
					table.insert(lootTable.entries, {
						item = Clothing.itemId(entry[1], style, color),
						weight = entry[3] / #colors,
					})
				end
			end
		end
	end
end

-- Chances (%) of each weapon condition when a gun spawns as loot.
local CONDITION_WEIGHTS = { Pristine = 15, Worn = 45, Damaged = 30, Broken = 10 }

local module = {}

module.ConditionWeights = CONDITION_WEIGHTS

function module.get(name: string): LootTable?
	return TABLES[name]
end

return table.freeze(module)
