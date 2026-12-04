--[[
	Weapons
	Every gun's stats live here. The SERVER uses these numbers to validate and apply shots;
	the client only uses them for visuals (crosshair, local cooldown, HUD, animations, sounds).

	fireRate      rounds per minute
	damage        per bullet (per pellet for shotguns)
	range         studs; shots past this do nothing
	falloffStart  studs; damage starts dropping after this, down to minDamageMultiplier at max range
	pellets       > 1 means shotgun (each pellet is validated separately)
	pelletSpread  degrees, cone half-angle (server rolls the spread, not the client)
	jamChance     0..1 chance per trigger pull; a jammed gun must be cleared (R) before it fires again
	noiseRadius   studs; zombies (system #2) will hear shots inside this radius
	projectile    if set, the weapon fires a real projectile simulated on the server (crossbow)

	VISUAL / AUDIO ONLY (client side, never affects gameplay):
	sounds        Roblox audio ids, e.g. "rbxassetid://1234567". "" = silent.
	animations    Roblox animation ids from the Animation Editor (see docs/03-VISUALS.md). "" = none.
	recoil        camera kick (degrees up) and shake strength for each shot.
]]

export type FireMode = "Semi" | "Auto"

export type ProjectileDef = {
	speed: number,
	gravity: number,
	maxLifetime: number,
}

export type WeaponSounds = {
	fire: string, -- each shot
	reload: string, -- plays when a reload starts (everyone nearby hears it)
	empty: string, -- dry-fire click when the magazine is empty or jammed
	equip: string, -- taking the gun out
}

export type WeaponAnimations = {
	idle: string, -- holding the gun (looped)
	aim: string, -- aiming down sights, right mouse / L2 (looped)
	reload: string, -- reload; automatically sped up/slowed to match reloadTime
	fire: string, -- recoil, one short kick per shot
}

export type WeaponDef = {
	id: string,
	displayName: string,
	ammoType: string,
	fireMode: FireMode,
	fireRate: number,
	damage: number,
	headshotMultiplier: number,
	magSize: number,
	reloadTime: number,
	range: number,
	falloffStart: number,
	minDamageMultiplier: number,
	pellets: number,
	pelletSpread: number,
	jamChance: number,
	unjamTime: number,
	noiseRadius: number,
	projectile: ProjectileDef?,
	sounds: WeaponSounds,
	animations: WeaponAnimations,
	recoil: { kick: number, shake: number },
}

local Weapons: { [string]: WeaponDef } = {
	Pistol = {
		id = "Pistol",
		displayName = "Service Pistol",
		ammoType = "9mm",
		fireMode = "Semi",
		fireRate = 400,
		damage = 22,
		headshotMultiplier = 2,
		magSize = 12,
		reloadTime = 1.6,
		range = 300,
		falloffStart = 60,
		minDamageMultiplier = 0.5,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.008,
		unjamTime = 1.0,
		noiseRadius = 120,
		sounds = { fire = "", reload = "", empty = "", equip = "" },
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 1.2, shake = 0.25 },
	},

	Rifle = {
		id = "Rifle",
		displayName = "Patrol Rifle",
		ammoType = "556",
		fireMode = "Auto",
		fireRate = 600,
		damage = 28,
		headshotMultiplier = 1.8,
		magSize = 30,
		reloadTime = 2.4,
		range = 600,
		falloffStart = 150,
		minDamageMultiplier = 0.6,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.005,
		unjamTime = 1.4,
		noiseRadius = 220,
		sounds = { fire = "", reload = "", empty = "", equip = "" },
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 0.7, shake = 0.2 },
	},

	Shotgun = {
		id = "Shotgun",
		displayName = "Pump Shotgun",
		ammoType = "12ga",
		fireMode = "Semi",
		fireRate = 70,
		damage = 12,
		headshotMultiplier = 1.5,
		magSize = 6,
		reloadTime = 3.0,
		range = 90,
		falloffStart = 20,
		minDamageMultiplier = 0.25,
		pellets = 8,
		pelletSpread = 5,
		jamChance = 0.012,
		unjamTime = 1.6,
		noiseRadius = 200,
		sounds = { fire = "", reload = "", empty = "", equip = "" },
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 3.5, shake = 0.7 },
	},

	Crossbow = {
		id = "Crossbow",
		displayName = "Hunting Crossbow",
		ammoType = "Bolt",
		fireMode = "Semi",
		fireRate = 40,
		damage = 75,
		headshotMultiplier = 2,
		magSize = 1,
		reloadTime = 2.2,
		range = 400,
		falloffStart = 400,
		minDamageMultiplier = 1,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0,
		unjamTime = 0,
		noiseRadius = 15, -- almost silent: perfect for sneaking past zombies
		projectile = {
			speed = 220,
			gravity = 40,
			maxLifetime = 3,
		},
		sounds = { fire = "", reload = "", empty = "", equip = "" },
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 0.8, shake = 0.1 },
	},
}

for _, def in Weapons do
	table.freeze(def.sounds)
	table.freeze(def.animations)
	table.freeze(def.recoil)
	table.freeze(def)
end

-- Ammo ids must be letters/digits only (they become attribute names like "Ammo_556").
local AMMO_NAMES: { [string]: string } = {
	["9mm"] = "9mm",
	["556"] = "5.56mm",
	["12ga"] = "12 Gauge",
	["Bolt"] = "Bolts",
}

local module = {}

function module.ammoName(ammoType: string): string
	return AMMO_NAMES[ammoType] or ammoType
end

function module.get(id: string): WeaponDef?
	return Weapons[id]
end

function module.all(): { [string]: WeaponDef }
	return Weapons
end

-- Damage after distance falloff (does not include headshot bonus).
function module.damageAtDistance(def: WeaponDef, distance: number): number
	if distance <= def.falloffStart then
		return def.damage
	end
	local span = math.max(def.range - def.falloffStart, 1)
	local t = math.clamp((distance - def.falloffStart) / span, 0, 1)
	return def.damage * (1 + (def.minDamageMultiplier - 1) * t)
end

return table.freeze(module)
