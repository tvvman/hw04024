--[[
	Container
	A list of items with a slot capacity: your Direct Storage, a crate, a body, ...
	Each item takes Items.size slots (a whole stack counts once). Server only.
]]

local HttpService = game:GetService("HttpService")

local Items = require(game:GetService("ReplicatedStorage").Shared.Config.Items)

export type Item = {
	uid: string,
	id: string,
	count: number,
	mag: number?, -- weapons: rounds in the magazine
	condition: string?, -- weapons: Pristine / Worn / Damaged / Broken
	fuel: number?, -- jerry cans: litres inside
	attachments: { [string]: string }?, -- weapons: slot -> attachment id (Attachments.luau)
	skin: string?, -- weapons: paint job id (WeaponSkins.luau)
}

local Container = {}
Container.__index = Container

export type Container = typeof(setmetatable(
	{} :: { name: string, capacity: number, items: { Item } },
	Container
))

function Container.new(name: string, capacity: number): Container
	return setmetatable({ name = name, capacity = capacity, items = {} }, Container)
end

function Container.newItem(
	id: string,
	count: number?,
	extra: {
		mag: number?,
		condition: string?,
		fuel: number?,
		attachments: { [string]: string }?,
		skin: string?,
	}?
): Item
	return {
		uid = HttpService:GenerateGUID(false),
		id = id,
		count = count or 1,
		mag = extra and extra.mag,
		condition = extra and extra.condition,
		fuel = extra and extra.fuel,
		attachments = extra and extra.attachments,
		skin = extra and extra.skin,
	}
end

function Container.sizeOf(item: Item): number
	local def = Items.get(item.id)
	return if def then def.size else 1
end

function Container.used(self: Container): number
	local used = 0
	for _, item in self.items do
		used += Container.sizeOf(item)
	end
	return used
end

function Container.find(self: Container, uid: string): (number?, Item?)
	for index, item in self.items do
		if item.uid == uid then
			return index, item
		end
	end
	return nil, nil
end

function Container.remove(self: Container, uid: string): Item?
	local index, item = self:find(uid)
	if index then
		table.remove(self.items, index)
	end
	return item
end

-- Adds an item: first tops up existing stacks of the same kind, then takes a new spot if there is
-- room. Returns how many could NOT be added (0 = everything fitted). `item.count` is updated.
function Container.add(self: Container, item: Item, unlimited: boolean?): number
	local def = Items.get(item.id)
	if not def then
		return item.count
	end
	if def.stack > 1 then
		for _, other in self.items do
			if other.id == item.id and other.count < def.stack then
				local moved = math.min(def.stack - other.count, item.count)
				other.count += moved
				item.count -= moved
				if item.count <= 0 then
					return 0
				end
			end
		end
	end
	if unlimited or self:used() + def.size <= self.capacity then
		table.insert(self.items, item)
		return 0
	end
	return item.count
end

-- Plain copies for sending to a client / saving.
function Container.snapshot(self: Container): { Item }
	local list = {}
	for _, item in self.items do
		table.insert(list, table.clone(item))
	end
	return list
end

return Container
