--[[
	Factions
	Rules and limits for factions, ranks, banners and respawning.
]]

return table.freeze({
	MaxMembers = 30,
	MaxRanks = 8,
	NameMin = 3,
	NameMax = 24,
	MottoMax = 60,
	PostMax = 200,
	BoardSize = 30, -- message board keeps the newest posts
	InviteSeconds = 120, -- an invite expires after this

	-- What a rank can be allowed to do. The Leader rank can always do everything.
	Permissions = { "Invite", "Kick", "PlaceBanner", "EditInfo", "ManageRanks" },
	PermissionNames = {
		Invite = "Invite players",
		Kick = "Kick members",
		PlaceBanner = "Place banner",
		EditInfo = "Edit name / motto / icon",
		ManageRanks = "Manage ranks",
	},

	-- Ranks every new faction starts with (order 1 = highest)
	DefaultRanks = {
		{ id = "leader", name = "Leader", order = 1, permissions = {} }, -- leader: all permissions
		{
			id = "officer",
			name = "Officer",
			order = 2,
			permissions = { Invite = true, Kick = true, PlaceBanner = true },
		},
		{ id = "member", name = "Member", order = 3, permissions = {} },
	},

	-- Banners & respawning (docs/STYLE-GUIDE.md: Factions, Death screen)
	BannerRespawnDelay = 30, -- seconds after dying before you may spawn at your banner (no instant re-peek)
	BannerSpawnCooldown = 300, -- seconds between two banner spawns for the same player
	BannerPlaceCooldown = 120, -- seconds between placing banners (per faction)
	BannerTearDownSeconds = 5, -- enemies hold [F] this long to tear a banner down
	FriendlyFire = false, -- faction members can't hurt each other

	-- Muted banner colours (picked from the faction id)
	BannerColors = {
		Color3.fromRGB(110, 32, 30),
		Color3.fromRGB(48, 62, 46),
		Color3.fromRGB(38, 48, 70),
		Color3.fromRGB(96, 80, 44),
		Color3.fromRGB(60, 40, 64),
		Color3.fromRGB(70, 70, 72),
	},
})
