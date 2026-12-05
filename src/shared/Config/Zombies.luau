--[[
	Zombies ("the Hollow")  (docs/STYLE-GUIDE.md section 29)
	Slow shambling walkers in torn dirty clothes with grey skin. Alone they're slow and weak; the
	danger is groups. They see you in front of them, hear gunshots and thrown bottles, and call
	nearby zombies when they spot you.

	All numbers are used by Server/Services/ZombieService. Players walk at 16 studs/s, so you can
	outrun them, but not forever if you bump into a horde.
]]

local rgb = Color3.fromRGB

return table.freeze({
	-- Population
	MaxZombies = 24, -- whole server
	MaxPerPlayer = 6, -- zombies around one player (not crowded: a few stragglers, sometimes a pair)
	SpawnInterval = 9, -- seconds between spawn attempts
	SpawnDistanceMin = 90, -- studs from the nearest player (out of sight in the fog)
	SpawnDistanceMax = 180,
	HordeSizeMin = 1,
	HordeSizeMax = 3,
	DespawnDistance = 320, -- far from every player for DespawnAfter seconds -> removed
	DespawnAfter = 25,

	-- Body
	Health = 100,
	CorpseLifetime = 60, -- seconds the body stays after death

	-- Movement (studs per second)
	WanderSpeed = 3.5,
	InvestigateSpeed = 6.5,
	ChaseSpeed = 12.5,
	WanderRadius = 35,

	-- Senses
	SightRange = 75,
	SightAngle = 130, -- degrees, field of view in front of them
	CloseSenseRange = 7, -- notices you this close even from behind
	LoseTargetAfter = 7, -- seconds without seeing you before they give up and search
	HordeAlertRadius = 30, -- a zombie that spots you alerts others this close

	-- Attack
	AttackRange = 4.5,
	AttackDamage = 14,
	AttackCooldown = 1.3,

	-- AI cost control
	ThinkInterval = 0.25, -- seconds between decisions per zombie
	MaxPathRequestsPerSecond = 8,

	-- Look: grey skin, torn dirty clothes (body colours; add clothing templates for real torn outfits)
	SkinColors = { rgb(128, 132, 126), rgb(118, 120, 112), rgb(140, 138, 128), rgb(106, 112, 108) },
	ShirtColors = { rgb(70, 62, 54), rgb(56, 60, 64), rgb(84, 74, 60), rgb(48, 50, 46), rgb(96, 88, 78) },
	PantsColors = { rgb(44, 48, 56), rgb(58, 52, 44), rgb(40, 40, 38), rgb(66, 62, 54) },
	-- Optional Roblox clothing templates, e.g. "rbxassetid://123" (torn shirts / dirty jeans you made or own)
	ShirtTemplates = {},
	PantsTemplates = {},
	FaceTexture = "", -- optional decal id for a zombie face ("" = no face)
	VariantCount = 30, -- different looks prepared at server start (13 kinds x Walker / Runner / Brute)

	-- Roblox's own free "Zombie" animation pack. Replace with your own ids if you like.
	Animations = {
		idle = "rbxassetid://616158929",
		walk = "rbxassetid://616168032",
		run = "rbxassetid://616163682",
		attack = "", -- your own attack animation (Action priority)
	},

	-- Sounds (Roblox audio ids, "" = silent). Played in the zombie's head so nearby players hear them.
	Sounds = {
		Groan = "Zombie_Groan", -- every few seconds
		Alert = "Zombie_Alert", -- when it spots you
		Attack = "Zombie_Attack",
		Death = "Zombie_Death",
	},
	GroanIntervalMin = 6,
	GroanIntervalMax = 15,

	-- Studio testing helpers (ignored in the live game)
	SpawnInStudio = true, -- set false to test guns without zombies
	TestHordeInStudio = true, -- a small horde waiting behind the shooting range
	DebugLabelsInStudio = false, -- state text above each zombie (Wander / Investigate / Chase)
})
