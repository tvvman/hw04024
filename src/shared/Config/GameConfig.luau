--[[
	GameConfig
	Global tuning values. Change numbers here instead of inside the systems.
	Shared = both the server and the clients can read it (never put secrets here).
]]

local GameConfig = {
	PvPEnabled = true,

	-- Helpers that ONLY work inside Roblox Studio playtests. They are ignored in the live game.
	Dev = {
		GiveAllWeaponsInStudio = false, -- true = the Studio test kit below; false = start with nothing (like the real game)
		SpawnShootingRangeInStudio = true,
		SpawnTestTownInStudio = true, -- 6 lootable buildings south of the spawn (BuildingService)
		-- What you get in Studio when your inventory is empty (fresh start / after dying).
		StudioKit = {
			hotbar = {
				{ id = "Pistol", condition = "Pristine" },
				{ id = "Rifle", condition = "Worn" },
				{ id = "Shotgun", condition = "Pristine" },
				{ id = "Crossbow", condition = "Pristine" },
				{ id = "Bottle", count = 3 },
			},
			pockets = {
				{ id = "Ammo9mm", count = 60 },
				{ id = "Ammo556", count = 60 },
				{ id = "Ammo556", count = 60 },
				{ id = "Ammo12ga", count = 24 },
				{ id = "Bolts", count = 12 },
				{ id = "Bandage", count = 3 },
				{ id = "JerryCan", fuel = 20 }, -- to test refuelling the Studio test vehicles
			},
		},
	},

	-- Where "Spawn randomly" puts you: a part tagged "RandomSpawn" if the map has any, otherwise a
	-- random spot on the ground within this many studs of the map centre.
	Spawn = {
		RandomRadius = 420,
		StudioRandomRadius = 25, -- stay near the shooting range while testing
		ProtectionSeconds = 30, -- "PROTECTED" after spawning (ends early when you shoot)
	},

	-- Loot / danger zones (Island.zoneAt): Green = countryside and small towns, Yellow = bigger places,
	-- Red = prison, fort, radio tower. Better loot comes with more and tougher zombies.
	Zones = {
		Green = { extraRolls = 0, highTierChance = 0, zombies = 1, health = 1, speed = 1, damage = 1 },
		Yellow = {
			extraRolls = 1,
			highTierChance = 0.08,
			zombies = 1.5,
			health = 1.4,
			speed = 1.1,
			damage = 1.25,
		},
		Red = { extraRolls = 2, highTierChance = 0.3, zombies = 2.2, health = 2, speed = 1.2, damage = 1.6 },
	},

	-- Hunger & thirst (SurvivalService): minutes from full to empty, x faster when sprinting
	Survival = {
		HungerMinutes = 45,
		ThirstMinutes = 30,
		SprintMultiplier = 1.6,
		EmptyDamage = 0.5, -- health per second while starving or dry
	},

	-- Starter quests (QuestService): the pack you get once for finishing all four
	Quests = {
		Reward = {
			{ id = "M1911", count = 1 },
			{ id = "Ammo45", count = 21 },
			{ id = "Bandage", count = 2 },
			{ id = "WaterBottle", count = 1 },
			{ id = "CannedBeans", count = 1 },
		},
	},

	-- Sprint, crouch and sliding (MovementService decides; studs per second, players walk at 16)
	Movement = {
		WalkSpeed = 16,
		SprintSpeed = 24, -- hold Shift / L3
		CrouchSpeed = 8, -- C or Ctrl / B (toggle)
		ProneSpeed = 3.5, -- X / Y: lay down (toggle)
		ProneHipHeight = 0.12,
		-- Slide: crouch while sprinting. You shoot forward along the ground, slow down, end up crouched.
		SlideSpeed = 40, -- speed at the start of the slide
		SlideDuration = 0.8, -- seconds
		SlideCooldown = 1.2, -- seconds from the start of one slide to the next
		SlideMinSpeed = 18, -- you must already be running at least this fast
		-- How low your hips go (part of the normal height). Only R15 characters bend their legs.
		CrouchHipHeight = 0.66, -- matches the crouch pose: the feet stay on the ground
		SlideHipHeight = 0.35,
	},

	-- Admins (F2 panel). The game's owner (or its group's owner) is always an admin.
	Admin = {
		UserIds = {}, -- e.g. { 12345678, 87654321 }
		EveryoneInStudio = true, -- in Studio playtests everybody is an admin (for testing)
	},

	-- Supply drops: a plane drops a crate of BIG loot somewhere on the island (SupplyDropService)
	SupplyDrop = {
		Enabled = true,
		MinutesBetween = 20, -- 3 in Studio
		CrateMinutes = 10, -- the crate disappears this long after landing
		FallSeconds = 18, -- how long it floats down under its parachute
		MinPlayers = 1, -- no drops on an empty server
	},

	-- Day / night cycle (see docs/STYLE-GUIDE.md section 2). Day = 06:00-18:00, night = 18:00-06:00.
	DayNight = {
		Enabled = true,
		DayMinutes = 20, -- real minutes for the whole day
		NightMinutes = 8, -- real minutes for the whole night (very dark!)
		StartClockTime = 9, -- the time a new server starts at (0-24)
	},

	-- Seasons (see Shared/Config/Seasons.luau for how each one looks)
	Season = {
		Start = "Winter", -- "Spring", "Summer", "Autumn" or "Winter" (each server can have its own)
		CycleMinutes = 0, -- 0 = the season never changes; e.g. 60 = next season every hour
	},

	AntiCheat = {
		-- Extra shots a player may "bank" to absorb network jitter. The long-run fire rate is still exact.
		FireRateBurstAllowance = 2,
		-- How far (studs) the shot origin may be from where the server sees the player's head.
		MaxOriginOffset = 5,
		-- Lag compensation window cap in seconds (fast movers + high ping get a bit more slack, up to this).
		MaxLagCompensation = 0.4,
		-- Lag compensation for hits the client reports: max distance from the bullet line to the body part.
		ClaimedHitTolerance = 3.5,
		-- How many suspicious events within StrikeWindow seconds before a flag is written to the log.
		StrikeThreshold = 3,
		StrikeWindow = 10,
	},
}

return GameConfig
