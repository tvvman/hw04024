--[[
	SeasonService
	Owns the current season (Summer / Autumn / Winter). It is server state, so later systems can use
	it for gameplay (cold, food spoiling...). Clients read it from the Workspace attribute "Season"
	and draw it themselves: terrain colours, tall grass, snowfall (Client/Controllers/Season*).

	Settings: GameConfig.Season. Change it while testing (Studio command bar, Server):
	  require(game.ServerScriptService.Server.Services.SeasonService).setSeason("Summer")
]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Seasons = require(Shared.Config.Seasons)

local SeasonService = {}

function SeasonService.getSeason(): string
	return Workspace:GetAttribute("Season") or GameConfig.Season.Start
end

function SeasonService.setSeason(name: string)
	assert(table.find(Seasons.Names, name), "Unknown season: " .. tostring(name))
	Workspace:SetAttribute("Season", name)
end

function SeasonService.start()
	SeasonService.setSeason(Seasons.get(GameConfig.Season.Start).name)

	local minutes = GameConfig.Season.CycleMinutes
	if minutes > 0 then
		task.spawn(function()
			while true do
				task.wait(minutes * 60)
				local index = table.find(Seasons.Names, SeasonService.getSeason()) or 1
				SeasonService.setSeason(Seasons.Names[index % #Seasons.Names + 1])
			end
		end)
	end
end

return SeasonService
