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
	sounds        sound SLOT names (Shared/Sound/SoundLibrary): fill them in SoundService > HollowSounds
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
	scopeFov: number?, -- built-in scope zoom (snipers): full-screen scope view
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
	recoil: { kick: number, shake: number, side: number?, climb: number? }, -- side = sideways wobble, climb = extra kick per shot in a burst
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
		sounds = { fire = "Pistol_Fire", reload = "Pistol_Reload", empty = "Gun_Empty", equip = "Gun_Equip" },
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 1.2, shake = 0.25, side = 0.3, climb = 0 },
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
		sounds = { fire = "Rifle_Fire", reload = "Rifle_Reload", empty = "Gun_Empty", equip = "Gun_Equip" },
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 0.7, shake = 0.2, side = 0.35, climb = 0.05 },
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
		sounds = {
			fire = "Shotgun_Fire",
			reload = "Shotgun_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 3.5, shake = 0.7, side = 0.25, climb = 0 },
	},

	M1911 = {
		id = "M1911",
		displayName = "M1911 .45",
		ammoType = "45",
		fireMode = "Semi",
		fireRate = 350,
		damage = 30,
		headshotMultiplier = 2,
		magSize = 7,
		reloadTime = 1.7,
		range = 260,
		falloffStart = 50,
		minDamageMultiplier = 0.5,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.01,
		unjamTime = 1.0,
		noiseRadius = 130,
		sounds = { fire = "M1911_Fire", reload = "M1911_Reload", empty = "Gun_Empty", equip = "Gun_Equip" },
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 1.8, shake = 0.3 },
	},

	HandCannon = {
		id = "HandCannon",
		displayName = ".50 Hand Cannon",
		ammoType = "50AE",
		fireMode = "Semi",
		fireRate = 170,
		damage = 48,
		headshotMultiplier = 2,
		magSize = 7,
		reloadTime = 2.1,
		range = 320,
		falloffStart = 70,
		minDamageMultiplier = 0.5,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.012,
		unjamTime = 1.2,
		noiseRadius = 180,
		sounds = {
			fire = "HandCannon_Fire",
			reload = "HandCannon_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 3.6, shake = 0.6, side = 0.55, climb = 0 },
	},

	Revolver = {
		id = "Revolver",
		displayName = ".357 Revolver",
		ammoType = "357",
		fireMode = "Semi",
		fireRate = 200,
		damage = 40,
		headshotMultiplier = 2,
		magSize = 6,
		reloadTime = 3.2,
		range = 300,
		falloffStart = 60,
		minDamageMultiplier = 0.5,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.001,
		unjamTime = 0.6,
		noiseRadius = 150,
		sounds = {
			fire = "Revolver_Fire",
			reload = "Revolver_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 2.6, shake = 0.45, side = 0.3, climb = 0 },
	},

	SMG = {
		id = "SMG",
		displayName = "Compact SMG",
		ammoType = "9mm",
		fireMode = "Auto",
		fireRate = 800,
		damage = 18,
		headshotMultiplier = 1.7,
		magSize = 30,
		reloadTime = 2.0,
		range = 260,
		falloffStart = 50,
		minDamageMultiplier = 0.45,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.006,
		unjamTime = 1.1,
		noiseRadius = 140,
		sounds = { fire = "SMG_Fire", reload = "SMG_Reload", empty = "Gun_Empty", equip = "Gun_Equip" },
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 0.5, shake = 0.15, side = 0.55, climb = 0.03 },
	},

	AssaultRifle = {
		id = "AssaultRifle",
		displayName = "M16 Rifle",
		ammoType = "556",
		fireMode = "Auto",
		fireRate = 700,
		damage = 27,
		headshotMultiplier = 1.8,
		magSize = 30,
		reloadTime = 2.3,
		range = 650,
		falloffStart = 160,
		minDamageMultiplier = 0.6,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.006,
		unjamTime = 1.4,
		noiseRadius = 230,
		sounds = {
			fire = "AssaultRifle_Fire",
			reload = "AssaultRifle_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 0.65, shake = 0.18, side = 0.4, climb = 0.05 },
	},

	BattleRifle = {
		id = "BattleRifle",
		displayName = "Battle Rifle",
		ammoType = "762",
		fireMode = "Auto",
		fireRate = 550,
		damage = 38,
		headshotMultiplier = 1.9,
		magSize = 20,
		reloadTime = 2.6,
		range = 750,
		falloffStart = 220,
		minDamageMultiplier = 0.6,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.007,
		unjamTime = 1.5,
		noiseRadius = 250,
		sounds = {
			fire = "BattleRifle_Fire",
			reload = "BattleRifle_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 1.2, shake = 0.3, side = 0.5, climb = 0.08 },
	},

	HuntingRifle = {
		scopeFov = 14, -- built-in scope: full-screen scope view when aiming
		id = "HuntingRifle",
		displayName = "Bolt Hunting Rifle",
		ammoType = "762",
		fireMode = "Semi",
		fireRate = 45,
		damage = 75,
		headshotMultiplier = 2.2,
		magSize = 5,
		reloadTime = 3.0,
		range = 1000,
		falloffStart = 350,
		minDamageMultiplier = 0.7,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.004,
		unjamTime = 1.2,
		noiseRadius = 300,
		sounds = {
			fire = "HuntingRifle_Fire",
			reload = "HuntingRifle_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 3.5, shake = 0.5, side = 0.2, climb = 0 },
	},

	AntiMateriel = {
		scopeFov = 14, -- built-in scope: full-screen scope view when aiming
		id = "AntiMateriel",
		displayName = ".50 Anti-Materiel Rifle",
		ammoType = "50BMG",
		fireMode = "Semi",
		fireRate = 50,
		damage = 120,
		headshotMultiplier = 2.5,
		magSize = 5,
		reloadTime = 4.2,
		range = 1500,
		falloffStart = 600,
		minDamageMultiplier = 0.8,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.006,
		unjamTime = 2.0,
		noiseRadius = 420,
		sounds = {
			fire = "AntiMateriel_Fire",
			reload = "AntiMateriel_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 6, shake = 1.0, side = 0.3, climb = 0 },
	},

	CombatShotgun = {
		id = "CombatShotgun",
		displayName = "Combat Shotgun",
		ammoType = "12ga",
		fireMode = "Semi",
		fireRate = 150,
		damage = 11,
		headshotMultiplier = 1.5,
		magSize = 8,
		reloadTime = 3.6,
		range = 90,
		falloffStart = 20,
		minDamageMultiplier = 0.25,
		pellets = 8,
		pelletSpread = 6,
		jamChance = 0.01,
		unjamTime = 1.6,
		noiseRadius = 210,
		sounds = {
			fire = "CombatShotgun_Fire",
			reload = "CombatShotgun_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 3.2, shake = 0.65, side = 0.4, climb = 0.02 },
	},

	DoubleBarrel = {
		id = "DoubleBarrel",
		displayName = "Double-Barrel Shotgun",
		ammoType = "12ga",
		fireMode = "Semi",
		fireRate = 300,
		damage = 12,
		headshotMultiplier = 1.5,
		magSize = 2,
		reloadTime = 2.4,
		range = 80,
		falloffStart = 18,
		minDamageMultiplier = 0.25,
		pellets = 9,
		pelletSpread = 6.5,
		jamChance = 0.002,
		unjamTime = 1.0,
		noiseRadius = 220,
		sounds = {
			fire = "DoubleBarrel_Fire",
			reload = "DoubleBarrel_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 4, shake = 0.8, side = 0.35, climb = 0 },
	},

	BullpupRifle = {
		id = "BullpupRifle",
		displayName = "Bullpup Rifle",
		ammoType = "556",
		fireMode = "Auto",
		fireRate = 680,
		damage = 27,
		headshotMultiplier = 1.8,
		magSize = 30,
		reloadTime = 2.4,
		range = 650,
		falloffStart = 170,
		minDamageMultiplier = 0.6,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.009,
		unjamTime = 1.4,
		noiseRadius = 230,
		sounds = {
			fire = "BullpupRifle_Fire",
			reload = "BullpupRifle_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 0.6, shake = 0.18, side = 0.4, climb = 0.05 },
	},

	BullpupCarbine = {
		id = "BullpupCarbine",
		displayName = "Bullpup Carbine",
		ammoType = "556",
		fireMode = "Auto",
		fireRate = 950,
		damage = 24,
		headshotMultiplier = 1.8,
		magSize = 25,
		reloadTime = 2.3,
		range = 550,
		falloffStart = 140,
		minDamageMultiplier = 0.55,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.008,
		unjamTime = 1.4,
		noiseRadius = 230,
		sounds = {
			fire = "BullpupCarbine_Fire",
			reload = "BullpupCarbine_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 0.55, shake = 0.16, side = 0.5, climb = 0.06 },
	},

	Rifle20mm = {
		scopeFov = 14, -- built-in scope: full-screen scope view when aiming
		id = "Rifle20mm",
		displayName = "20mm Rifle",
		ammoType = "20mm",
		fireMode = "Semi",
		fireRate = 30,
		damage = 220,
		headshotMultiplier = 2.5,
		magSize = 3,
		reloadTime = 5.5,
		range = 2000,
		falloffStart = 900,
		minDamageMultiplier = 0.85,
		pellets = 1,
		pelletSpread = 0,
		jamChance = 0.004,
		unjamTime = 2.4,
		noiseRadius = 600,
		sounds = {
			fire = "Rifle20mm_Fire",
			reload = "Rifle20mm_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 9, shake = 1.5, side = 0.35, climb = 0 },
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
		sounds = {
			fire = "Crossbow_Fire",
			reload = "Crossbow_Reload",
			empty = "Gun_Empty",
			equip = "Gun_Equip",
		},
		animations = { idle = "", aim = "", reload = "", fire = "" },
		recoil = { kick = 0.8, shake = 0.1, side = 0.1, climb = 0 },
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
