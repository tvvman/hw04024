--[[
	Damage
	Every bit of weapon damage in the game goes through Damage.apply, so rules like PvP on/off,
	friendly fire for factions (system #4) and kill credit live in one place.
]]

local Players = game:GetService("Players")

local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)

local Damage = {}

-- Can `attacker` hurt the character `victim`?
function Damage.canDamage(attacker: Player, victim: Model): boolean
	local victimPlayer = Players:GetPlayerFromCharacter(victim)
	if victimPlayer then
		if victimPlayer == attacker then
			return false
		end
		if not GameConfig.PvPEnabled then
			return false
		end
		-- System #4 (factions) will add: no damage to faction members if friendly fire is off.
	end
	return true
end

-- Applies damage and records who did it. Returns (damage actually dealt, killed?).
function Damage.apply(
	attacker: Player,
	humanoid: Humanoid,
	amount: number,
	weaponId: string
): (number, boolean)
	if humanoid.Health <= 0 or amount <= 0 then
		return 0, false
	end

	-- "creator" tag: the standard Roblox way to remember the last attacker (kill feed, stats).
	local tag = humanoid:FindFirstChild("creator")
	if not (tag and tag:IsA("ObjectValue")) then
		tag = Instance.new("ObjectValue")
		tag.Name = "creator"
		tag.Parent = humanoid
	end
	local creator = tag :: ObjectValue
	creator.Value = attacker
	creator:SetAttribute("WeaponId", weaponId)

	local before = humanoid.Health
	humanoid:TakeDamage(amount) -- respects ForceField (spawn protection)
	return before - humanoid.Health, humanoid.Health <= 0
end

return Damage
