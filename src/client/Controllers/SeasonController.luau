--[[
	SeasonController
	Recolours the terrain for the season the server chose (Workspace attribute "Season").
	Other season visuals listen to the same attribute: TallGrassController (grass) and
	SnowController (snowfall).
]]

local Workspace = game:GetService("Workspace")

local Seasons = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Seasons)

local SeasonController = {}

-- The season to draw right now (falls back to Winter until the server has set one).
function SeasonController.current(): Seasons.Season
	return Seasons.get(Workspace:GetAttribute("Season"))
end

-- Calls `callback(season)` now and whenever the season changes.
function SeasonController.observe(callback: (Seasons.Season) -> ())
	task.spawn(callback, SeasonController.current())
	Workspace:GetAttributeChangedSignal("Season"):Connect(function()
		callback(SeasonController.current())
	end)
end

function SeasonController.init()
	SeasonController.observe(function(season)
		for material, color in season.terrain do
			Workspace.Terrain:SetMaterialColor(material, color)
		end
	end)
end

return SeasonController
