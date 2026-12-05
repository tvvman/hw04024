--[[
	Clothing
	Everything on the Clothes tab. Players never wear their Roblox avatar: everyone gets the same plain
	survivor body (StarterPlayer.LoadCharacterAppearance = false) and ClothingService dresses it from
	the outfit you chose. Your outfit is saved with your profile, so it's the same on every server.

	Each slot has a list of styles and a list of colours; an outfit is { [slot] = { style, colour } }
	(numbers = positions in these lists). The server checks every number.
]]

export type Slot = {
	id: string,
	label: string,
	section: string, -- which category button on the Character screen shows it
	styles: { string },
	colors: { Color3 },
	lockedStyles: { [string]: boolean }?, -- unlocked by finishing the starter quests
	lockedColors: { [number]: boolean }?,
}

local rgb = Color3.fromRGB

local SKIN = {
	rgb(255, 224, 196),
	rgb(240, 200, 160),
	rgb(222, 176, 132),
	rgb(196, 146, 104),
	rgb(160, 112, 74),
	rgb(128, 86, 56),
	rgb(96, 62, 40),
	rgb(70, 46, 32),
	rgb(176, 120, 80),
	rgb(120, 104, 90),
	rgb(84, 66, 56),
}
local CLOTH = {
	rgb(40, 40, 42),
	rgb(84, 84, 86),
	rgb(150, 150, 146),
	rgb(214, 210, 200), -- black, grey, light, off-white
	rgb(60, 66, 48),
	rgb(96, 100, 66),
	rgb(120, 110, 80),
	rgb(150, 130, 96), -- olive, khaki, tan, sand
	rgb(46, 58, 82),
	rgb(70, 92, 126),
	rgb(36, 46, 60), -- navy, denim, dark denim
	rgb(110, 34, 30),
	rgb(150, 70, 40),
	rgb(170, 140, 60),
	rgb(60, 90, 70), -- red, rust, mustard, forest
	rgb(96, 60, 40),
	rgb(70, 50, 36), -- brown, dark brown
}
local HAIR = {
	rgb(20, 18, 16),
	rgb(60, 40, 26),
	rgb(110, 76, 44),
	rgb(170, 130, 80),
	rgb(210, 190, 140),
	rgb(130, 50, 30),
	rgb(150, 150, 150),
	rgb(230, 230, 226),
	rgb(150, 30, 30), -- the bright ones are locked (lockedColors)
	rgb(170, 60, 160),
	rgb(40, 60, 170),
	rgb(40, 150, 170),
	rgb(60, 150, 60),
}
local BRIGHT_HAIR = { [9] = true, [10] = true, [11] = true, [12] = true, [13] = true }
local GEAR = {
	["Helmet"] = true,
	["Plate Carrier"] = true,
	["Chest Rig"] = true,
	["Gas Mask"] = true,
	["Duffel"] = true,
}

local SLOTS: { Slot } = {
	{ id = "Skin", label = "Skin", section = "Head", styles = { "Skin" }, colors = SKIN },
	{
		id = "Build",
		label = "Body",
		section = "Head",
		styles = { "Average", "Slim", "Heavy", "Tall", "Short" },
		colors = { rgb(120, 120, 120) },
	},
	{
		id = "Brows",
		label = "Eyebrows",
		section = "Head",
		styles = { "Normal", "Thick", "Thin" },
		colors = HAIR,
		lockedColors = BRIGHT_HAIR,
	},
	{
		id = "Beard",
		label = "Facial Hair",
		section = "Head",
		styles = { "None", "Stubble", "Full Beard", "Mustache", "Goatee", "Long Beard", "Chin Strap" },
		colors = HAIR,
		lockedColors = BRIGHT_HAIR,
	},
	{
		id = "Scar",
		label = "Scar",
		section = "Head",
		styles = { "None", "Cheek", "Eye" },
		colors = { rgb(150, 80, 70), rgb(120, 60, 54) },
	},
	{
		id = "Hair",
		label = "Hair",
		section = "Head",
		styles = { "None", "Short", "Long", "Ponytail", "Buzz", "Messy", "Curly", "Bun", "Side Part" },
		colors = HAIR,
		lockedColors = BRIGHT_HAIR,
	},
	{
		id = "Top",
		label = "Top",
		section = "Shirt",
		styles = { "T-Shirt", "Long Sleeve", "Hoodie", "Jacket", "Field Coat" },
		colors = CLOTH,
	},
	{
		id = "Pants",
		label = "Pants",
		section = "Pants",
		styles = { "Jeans", "Cargo Pants", "Work Pants" },
		colors = CLOTH,
	},
	{ id = "Shoes", label = "Boots", section = "Pants", styles = { "Boots", "Sneakers" }, colors = CLOTH },
	{
		id = "Hat",
		label = "Hat",
		section = "Gear",
		lockedStyles = GEAR,
		styles = { "None", "Cap", "Beanie", "Boonie Hat", "Helmet" },
		colors = CLOTH,
	},
	{
		id = "Vest",
		label = "Vest",
		section = "Gear",
		lockedStyles = GEAR,
		styles = { "None", "Plate Carrier", "Hunting Vest", "Chest Rig" },
		colors = CLOTH,
	},
	{
		id = "Face",
		label = "Face",
		section = "Gear",
		lockedStyles = GEAR,
		styles = { "None", "Bandana", "Balaclava", "Gas Mask" },
		colors = CLOTH,
	},
	{
		id = "Back",
		label = "Back",
		section = "Gear",
		lockedStyles = GEAR,
		styles = { "None", "Daypack", "Hiking Pack", "Duffel" },
		colors = CLOTH,
	},
	{ id = "Gloves", label = "Gloves", section = "Gear", styles = { "None", "Gloves" }, colors = CLOTH },
}

local byId: { [string]: Slot } = {}
for _, slot in SLOTS do
	byId[slot.id] = slot
end

local DEFAULT: { [string]: { number } } = {
	Skin = { 1, 3 },
	Build = { 1, 1 },
	Brows = { 1, 2 },
	Beard = { 1, 2 },
	Scar = { 1, 1 },
	Hair = { 2, 2 },
	-- what you wear with nothing found yet: a plain grey t-shirt, jeans, black boots
	Top = { 1, 2 },
	Pants = { 1, 10 },
	Shoes = { 1, 1 },
	Hat = { 1, 1 },
	Vest = { 1, 1 },
	Face = { 1, 1 },
	Back = { 1, 1 },
	Gloves = { 1, 1 },
}

local Clothing = {}
Clothing.Slots = SLOTS
Clothing.Default = DEFAULT
-- The Character screen only changes your body (the "Head" section). Clothes and gear are ITEMS
-- you find on the map (Items.luau makes one per style + colour below) and wear from the inventory.
Clothing.Sections = { "Head" }
Clothing.Wearable =
	{ Top = true, Pants = true, Shoes = true, Hat = true, Vest = true, Face = true, Gloves = true }
Clothing.ColorNames = {
	"Black",
	"Grey",
	"Light Grey",
	"Off-White",
	"Olive",
	"Khaki",
	"Tan",
	"Sand",
	"Navy",
	"Denim",
	"Dark Denim",
	"Red",
	"Rust",
	"Mustard",
	"Forest",
	"Brown",
	"Dark Brown",
}
-- which colours each wearable slot comes in as loot (positions in the slot's colour list)
Clothing.WearColors = {
	Top = { 1, 5, 10, 12, 16 },
	Pants = { 10, 1, 7, 5 },
	Shoes = { 1, 16 },
	Hat = { 1, 5, 13 },
	Vest = { 5, 1, 7 },
	Face = { 1, 12, 5 },
	Gloves = { 1, 16 },
}

-- the item id of a wearable: "Wear_Top_3_12" = Top style 3 in colour 12
function Clothing.itemId(slot: string, style: number, color: number): string
	return string.format("Wear_%s_%d_%d", slot, style, color)
end

-- Your look from the Character screen (body only) + what you wear (slot -> { style, colour }).
function Clothing.compose(appearance: any, worn: { [string]: { number } }?): { [string]: { number } }
	local outfit = Clothing.clean(appearance)
	for id in Clothing.Wearable do
		outfit[id] = table.clone(DEFAULT[id])
	end
	outfit.Back = table.clone(DEFAULT.Back)
	for id, entry in worn or {} do
		local slot = byId[id]
		if slot and slot.styles[entry[1]] and slot.colors[entry[2]] then
			outfit[id] = { entry[1], entry[2] }
		end
	end
	return outfit
end
Clothing.LockText = "Finish the starter quests"

function Clothing.isLocked(slot: Slot, style: number, color: number): boolean
	return (slot.lockedStyles ~= nil and slot.lockedStyles[slot.styles[style]] == true)
		or (slot.lockedColors ~= nil and slot.lockedColors[color] == true)
end

function Clothing.slot(id: string): Slot?
	return byId[id]
end

-- A clean outfit: only known slots, numbers in range; anything missing = the default.
-- unlocked = false: locked picks (lockedStyles / lockedColors) go back to the default too.
function Clothing.clean(outfit: any, unlocked: boolean?): { [string]: { number } }
	local result = {}
	for _, slot in SLOTS do
		local entry = type(outfit) == "table" and outfit[slot.id]
		local style = type(entry) == "table" and tonumber(entry[1])
		local color = type(entry) == "table" and tonumber(entry[2])
		if
			style
			and color
			and style % 1 == 0
			and color % 1 == 0
			and style >= 1
			and style <= #slot.styles
			and color >= 1
			and color <= #slot.colors
			and (unlocked ~= false or not Clothing.isLocked(slot, style, color))
		then
			result[slot.id] = { style, color }
		else
			result[slot.id] = table.clone(DEFAULT[slot.id])
		end
	end
	return result
end

return Clothing
