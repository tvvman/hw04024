--[[
	Damage
	Every bit of weapon damage in the game goes through Damage.apply, so rules like PvP on/off,
	friendly fire for factions (system #4) and kill credit live in one place.
]]

local Players = game:GetService("Players")

local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)
local FactionConfig = require(game:GetService("ReplicatedStorage").Shared.Config.Factions)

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
		-- faction mates can't hurt each other unless friendly fire is on (Factions.luau)
		local attackerFaction = attacker:GetAttribute("FactionId")
		if
			not FactionConfig.FriendlyFire
			and attackerFaction ~= nil
			and attackerFaction == victimPlayer:GetAttribute("FactionId")
		then
			return false
		end
	end
	return true
end

-- Applies damage and records who did it. Returns (damage actually dealt, killed?).
function Damage.apply(
	attacker: Player,
	humanoid: Humanoid,
	amount: number,
	weaponId: string,
	isHead: boolean?
): (number, boolean)
	if humanoid.Health <= 0 or amount <= 0 then
		return 0, false
	end
	-- armour (InventoryService sets these while you wear a helmet / vest)
	local armour = humanoid:GetAttribute(if isHead then "ArmorHead" else "ArmorBody") :: number?
	amount *= 1 - math.clamp(armour or 0, 0, 0.9)
	if armour and armour > 0 then
		-- the armour took the hit: InventoryService may wear it down a step
		local key = if isHead then "ArmorHitHead" else "ArmorHitBody"
		humanoid:SetAttribute(key, ((humanoid:GetAttribute(key) :: number?) or 0) + 1)
	end
	local protectedUntil = humanoid:GetAttribute("ProtectedUntil") :: number?
	if protectedUntil and workspace:GetServerTimeNow() < protectedUntil then
		return 0, false -- spawn protection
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

	humanoid:SetAttribute("LastDamageCause", "Human Violence") -- for the death screen later
	-- "in combat" for both sides: you can't switch servers right after a fight (ServerListService)
	humanoid:SetAttribute("CombatAt", os.clock())
	local attackerHumanoid = attacker.Character and attacker.Character:FindFirstChildOfClass("Humanoid")
	if attackerHumanoid then
		attackerHumanoid:SetAttribute("CombatAt", os.clock())
	end

	local before = humanoid.Health
	humanoid:TakeDamage(amount) -- respects ForceField (spawn protection)
	return before - humanoid.Health, humanoid.Health <= 0
end

-- Damage that no player caused (zombie bites, falling, bleeding...). `cause` is shown on the death
-- screen later, e.g. "Zombie". Returns (damage dealt, killed?).
function Damage.applyEnvironment(humanoid: Humanoid, amount: number, cause: string): (number, boolean)
	if humanoid.Health <= 0 or amount <= 0 then
		return 0, false
	end
	local protectedUntil = humanoid:GetAttribute("ProtectedUntil") :: number?
	if protectedUntil and workspace:GetServerTimeNow() < protectedUntil then
		return 0, false -- spawn protection
	end
	amount *= 1 - math.clamp((humanoid:GetAttribute("ArmorBody") :: number?) or 0, 0, 0.9) * 0.5 -- vests help a bit vs bites
	humanoid:SetAttribute("LastDamageCause", cause)
	humanoid:SetAttribute("CombatAt", os.clock())
	local before = humanoid.Health
	humanoid:TakeDamage(amount)
	return before - humanoid.Health, humanoid.Health <= 0
end

return Damage
