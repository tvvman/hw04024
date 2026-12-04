--[[
	AmmoBank
	The guns' view of your reserve ammo. Since system #3 the ammo is real items in your inventory
	(e.g. "9mm Rounds" stacks); this module just counts and removes them for WeaponService.
	The totals are mirrored to Player attributes ("Ammo_9mm" etc.) for the HUD by InventoryService.
]]

local InventoryService = require(script.Parent.Parent.Services.InventoryService)
local Items = require(game:GetService("ReplicatedStorage").Shared.Config.Items)
local Container = require(script.Parent.Container)

local AmmoBank = {}

function AmmoBank.get(player: Player, ammoType: string): number
	return InventoryService.countAmmo(player, ammoType)
end

-- Removes up to `amount`; returns how much was actually taken.
function AmmoBank.take(player: Player, ammoType: string, amount: number): number
	return InventoryService.takeAmmo(player, ammoType, amount)
end

-- Adds ammo as inventory items (whatever doesn't fit is lost; callers check room first).
function AmmoBank.add(player: Player, ammoType: string, amount: number)
	local itemId = Items.ammoItemFor(ammoType)
	if itemId and amount > 0 then
		InventoryService.give(player, Container.newItem(itemId, math.floor(amount)))
	end
end

return AmmoBank
