--[[
	GameInfo
	Text for the main menu: logo, "Latest Update" changelog, credits, and the words used to give every
	server its own name in the server browser. Add a changelog entry (at the TOP) for every update.
]]

local GameInfo = {}

GameInfo.TitleTop = "HOLLOW"
GameInfo.TitleBottom = "COUNTY"
GameInfo.Version = "0.6"

export type ChangelogEntry = { version: string, date: string, title: string, items: { string } }

-- newest first
GameInfo.Changelog = {
	{
		version = "0.6",
		date = "04/12/2026",
		title = "MAIN MENU + SLIDING",
		items = {
			"Added the main menu and server browser",
			"Join any server from the list, or a friend's server",
			"Added Settings, Friends and Report Player screens",
			"Added sprinting, crouching and sliding",
			"New look for the sedan and the dirt bike",
		},
	},
	{
		version = "0.5",
		date = "04/12/2026",
		title = "VEHICLES",
		items = {
			"Added the Old Sedan and the Dirt Bike",
			"Vehicles need fuel: find Jerry Cans in houses",
			"Running engines attract the Hollow",
			"New pixel style menus and font",
		},
	},
	{
		version = "0.4",
		date = "04/12/2026",
		title = "FACTIONS",
		items = {
			"Create a faction with your own ranks",
			"Place your banner and respawn at it",
			"Ping a spot for your faction with G",
			"Choose where to spawn after you die",
		},
	},
	{
		version = "0.3",
		date = "04/12/2026",
		title = "LOOT + SAVING",
		items = {
			"Search houses, crates and bodies for loot",
			"Inventory screen with drag and drop",
			"Your gear is saved between sessions",
		},
	},
	{
		version = "0.2",
		date = "04/12/2026",
		title = "THE HOLLOW",
		items = {
			"The dead now roam the county",
			"They hear gunshots and see you in the open",
			"Throw bottles and rocks to lure them away",
		},
	},
	{
		version = "0.1",
		date = "03/12/2026",
		title = "FIRST BUILD",
		items = { "Pistol, rifle, shotgun and crossbow", "Seasons, day and night" },
	},
} :: { ChangelogEntry }

-- Credits screen: { heading, { lines } }
GameInfo.Credits = {
	{ "HOLLOW COUNTY", { "An open-world survival game for Roblox" } },
	{ "MADE BY", { "The Hollow County team" } },
	{ "BUILT WITH", { "Rojo", "Forma (gun models)" } },
	{ "THANKS TO", { "Everyone who playtested and sent feedback" } },
}

-- Every server gets a name from its id: "<Adjective> <Place>" (original names, see CLAUDE.md)
local ADJECTIVES = {
	"Silent",
	"Rotten",
	"Burned",
	"Flooded",
	"Frozen",
	"Broken",
	"Rusted",
	"Quiet",
	"Forgotten",
	"Sunken",
	"Lonely",
	"Ashen",
	"Overgrown",
	"Crooked",
	"Bleak",
	"Fallow",
}
local PLACES = {
	"Orchard",
	"Crossing",
	"Mill",
	"Quarry",
	"Chapel",
	"Junction",
	"Pines",
	"Ridge",
	"Depot",
	"Marsh",
	"Overpass",
	"Silo",
	"Ferry",
	"Lumberyard",
	"Creek",
	"Hollow",
}

function GameInfo.serverName(jobId: string): string
	if jobId == "" then
		return "Studio Test"
	end
	local hash = 0
	for index = 1, #jobId do
		hash = (hash * 31 + string.byte(jobId, index)) % 1000003
	end
	local adjective = ADJECTIVES[hash % #ADJECTIVES + 1]
	local place = PLACES[(hash // #ADJECTIVES) % #PLACES + 1]
	if adjective == place then
		place = "Fields"
	end
	return adjective .. " " .. place
end

-- Report Player screen: the reasons you can pick
GameInfo.ReportReasons = { "Cheating", "Exploiting a bug", "Harassment", "Inappropriate name", "Other" }

-- Server browser
GameInfo.ServerBrowser = {
	PublishSeconds = 30, -- every server writes its info this often
	ExpireSeconds = 100, -- a server that stopped writing disappears after this
	ListCacheSeconds = 8, -- the list is read from Roblox at most this often per server
	CombatSeconds = 20, -- you can't switch servers this soon after hurting / being hurt (no combat logging)
}

return GameInfo
