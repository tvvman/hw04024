--[[
	GameConfig
	Global tuning values. Change numbers here instead of inside the systems.
	Shared = both the server and the clients can read it (never put secrets here).
]]

local GameConfig = {
	PvPEnabled = true,

	-- Helpers that ONLY work inside Roblox Studio playtests. They are ignored in the live game.
	Dev = {
		GiveAllWeaponsInStudio = true,
		SpawnShootingRangeInStudio = true,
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
