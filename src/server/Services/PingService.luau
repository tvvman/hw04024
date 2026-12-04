--[[
	PingService  (System #5: team ping on G)
	Press G to mark the spot under your crosshair. Only YOUR FACTION sees it (on this server):
	a marker in the world and on the compass, with your name and the distance. Not in a faction?
	Then only you see it. Each player has one ping at a time; it fades after PING_SECONDS.

	The client only sends the position; the server checks it (sane value, not absurdly far away,
	not spammed) and decides who receives it, so enemies can never see your pings.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local FactionService = require(Server.Services.FactionService)

local MAX_DISTANCE = 1500 -- studs from the pinging player
local PING_SECONDS = 12

local PingService = {}

local pingFx = Remotes.event("PingFx")

local function onPing(player: Player, position: Vector3)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid and humanoid.Health > 0) then
		return
	end
	if (root.Position - position).Magnitude > MAX_DISTANCE then
		return
	end
	local factionId = FactionService.getFactionId(player)
	for _, other in Players:GetPlayers() do
		if other == player or (factionId ~= nil and FactionService.getFactionId(other) == factionId) then
			pingFx:FireClient(other, player, position, PING_SECONDS)
		end
	end
end

function PingService.init()
	Guard.connect(Remotes.event("PingRequest"), {
		name = "PingRequest",
		rate = 1,
		burst = 3,
		args = { Guard.Check.vector3() },
	}, onPing)
end

return PingService
