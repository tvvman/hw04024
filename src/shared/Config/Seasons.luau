--[[
	Seasons  (docs/STYLE-GUIDE.md: Seasons)
	How the world looks in each season (Spring, Summer, Autumn, Winter). The server picks the season
	(SeasonService, one per server); every client draws it: terrain colours, tall grass, falling snow.

	The terrain is painted once with grass materials (TerrainBuilder). Seasons only RECOLOUR it:
	white grass = snow-covered ground in winter, dark green in summer, yellow-brown in autumn.
]]

export type GrassStyle = {
	density: number, -- 0..1, how many grass cells get a tuft
	minHeight: number, -- studs
	maxHeight: number,
	colors: { Color3 }, -- each blade picks one of these
}

export type Season = {
	name: string,
	terrain: { [Enum.Material]: Color3 },
	grass: GrassStyle,
	snowfall: boolean,
}

local M = Enum.Material
local rgb = Color3.fromRGB

local SEASONS: { [string]: Season } = {
	Spring = {
		name = "Spring",
		terrain = {
			[M.Grass] = rgb(70, 86, 52),
			[M.LeafyGrass] = rgb(60, 78, 46),
			[M.Ground] = rgb(82, 70, 56),
			[M.Mud] = rgb(50, 44, 38),
			[M.Asphalt] = rgb(48, 49, 51),
			[M.Snow] = rgb(214, 219, 224),
		},
		grass = {
			density = 0.6,
			minHeight = 1.8,
			maxHeight = 3.2,
			colors = { rgb(58, 78, 44), rgb(68, 86, 48), rgb(80, 94, 56), rgb(96, 100, 66) },
		},
		snowfall = false,
	},

	Summer = {
		name = "Summer",
		terrain = {
			[M.Grass] = rgb(58, 74, 42),
			[M.LeafyGrass] = rgb(48, 64, 36),
			[M.Ground] = rgb(86, 72, 54),
			[M.Mud] = rgb(54, 46, 38),
			[M.Asphalt] = rgb(48, 49, 51),
			[M.Snow] = rgb(214, 219, 224),
		},
		grass = {
			density = 0.75,
			minHeight = 2.4,
			maxHeight = 4.2,
			colors = { rgb(44, 62, 32), rgb(52, 70, 36), rgb(62, 78, 42), rgb(70, 80, 46) },
		},
		snowfall = false,
	},

	Autumn = {
		name = "Autumn",
		terrain = {
			[M.Grass] = rgb(104, 98, 64),
			[M.LeafyGrass] = rgb(116, 96, 60),
			[M.Ground] = rgb(90, 76, 60),
			[M.Mud] = rgb(56, 48, 40),
			[M.Asphalt] = rgb(50, 51, 53),
			[M.Snow] = rgb(214, 219, 224),
		},
		grass = {
			density = 0.6,
			minHeight = 2.0,
			maxHeight = 3.6,
			colors = { rgb(118, 104, 64), rgb(132, 112, 70), rgb(98, 90, 58), rgb(140, 124, 84) },
		},
		snowfall = false,
	},

	Winter = {
		name = "Winter",
		terrain = {
			[M.Grass] = rgb(208, 213, 218), -- snow lying on the grass
			[M.LeafyGrass] = rgb(166, 168, 156), -- frosted tall weeds
			[M.Ground] = rgb(94, 88, 80),
			[M.Mud] = rgb(56, 51, 46),
			[M.Asphalt] = rgb(50, 51, 54),
			[M.Snow] = rgb(214, 219, 224),
		},
		grass = {
			density = 0.35,
			minHeight = 1.4,
			maxHeight = 2.6,
			colors = { rgb(176, 178, 166), rgb(196, 198, 190), rgb(150, 150, 136), rgb(214, 216, 212) },
		},
		snowfall = true,
	},
}

local module = {}

module.Names = { "Spring", "Summer", "Autumn", "Winter" }

function module.get(name: string?): Season
	return SEASONS[name or ""] or SEASONS.Winter
end

return table.freeze(module)
