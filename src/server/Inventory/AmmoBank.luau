--[[
	AmmoBank  (TEMPORARY)
	Reserve ammo per player, kept in server memory. System #3 (inventory + saving) will replace
	the inside of this module, but keep the same functions (get / add / take) so the gun system
	does not need to change.

	The amounts are mirrored to Player attributes ("Ammo_9mm" etc.) so the HUD can show them.
	Clients cannot change these: attribute changes made on a client never reach the server.
]]

local Players = game:GetService("Players")

local banks: { [Player]: { [string]: number } } = {}

local AmmoBank = {}

local function bankOf(player: Player): { [string]: number }
	local bank = banks[player]
	if not bank then
		bank = {}
		banks[player] = bank
	end
	return bank
end

local function sync(player: Player, ammoType: string)
	player:SetAttribute("Ammo_" .. ammoType, bankOf(player)[ammoType] or 0)
end

function AmmoBank.get(player: Player, ammoType: string): number
	return bankOf(player)[ammoType] or 0
end

function AmmoBank.add(player: Player, ammoType: string, amount: number)
	local bank = bankOf(player)
	bank[ammoType] = math.max(0, (bank[ammoType] or 0) + math.floor(amount))
	sync(player, ammoType)
end

-- Removes up to `amount`; returns how much was actually taken.
function AmmoBank.take(player: Player, ammoType: string, amount: number): number
	local bank = bankOf(player)
	local available = bank[ammoType] or 0
	local taken = math.clamp(math.floor(amount), 0, available)
	bank[ammoType] = available - taken
	sync(player, ammoType)
	return taken
end

Players.PlayerRemoving:Connect(function(player)
	banks[player] = nil
end)

return AmmoBank
