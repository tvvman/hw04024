--[[
	Effects
	Settings for purely visual / audio feedback. Clients read this; nothing here changes gameplay.
]]

return table.freeze({
	-- Blood particles, wounds on characters and splats on the ground.
	-- If you keep this on, answer "blood" honestly in the Roblox Maturity & Compliance questionnaire
	-- (Creator Dashboard > your experience > Audience > Maturity & Compliance).
	Blood = true,

	-- Bullet holes on hard surfaces (concrete, wood, metal...)
	BulletHoleLifetime = 25, -- seconds
	MaxBulletHoles = 80, -- oldest disappear first

	TracerSpeed = 1200, -- studs per second (visual only; hits are instant)
	TracerColor = Color3.fromRGB(255, 214, 150),

	-- Tall grass tufts around you on grass terrain (amount / colour follow the season)
	TallGrass = true,
	TallGrassRadius = 70, -- studs; lower = better performance on weak devices

	-- Falling snow around the camera in winter (turns off under a roof)
	Snow = true,
	SnowRate = 320, -- flakes per second around you (lower = lighter snowfall, faster on weak devices)

	CameraShake = true,
	AimFieldOfView = 52, -- right mouse / L2 zoom (normal is 70)

	-- Character animations for crouching / sliding (Roblox animation ids, "" = built-in pose:
	-- the legs are bent by code instead). Upload your own in Studio: Avatar > Animation Editor.
	Animations = table.freeze({
		Crouch = "",
		Slide = "",
	}),
	SlideDust = true, -- dust puff under anyone sliding

	-- Shared sounds (Roblox audio ids, "" = silent). Gun-specific sounds are in Weapons.luau.
	Sounds = table.freeze({
		Ping = "Ping", -- a faction mate pinged a spot (G)
		Hitmarker = "Hitmarker", -- you hit someone
		Headshot = "Hitmarker", -- you hit a head
		Kill = "Kill", -- you killed someone
		ImpactFlesh = "Impact_Flesh", -- bullet hits a body (heard by everyone nearby)
		ImpactHard = "Impact_Hard", -- concrete, rock, brick
		ImpactSoft = "Impact_Soft", -- grass, dirt, mud
		ImpactMetal = "Impact_Metal", -- metal
		ImpactWood = "Impact_Wood", -- wood
	}),
})
