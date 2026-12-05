--[[
	RadioService
	Carry a Hand Radio (loot: police, military, stores, garages) and press T to talk.
	  in a faction  -> everyone in your faction who carries a radio hears you
	  no faction    -> the open channel: every survivor without a faction who carries a radio
	Messages go through Roblox's text filter (required for player text) and are rate limited by Guard.
]]

local Players = game:GetService("Players")
local TextService = game:GetService("TextService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local InventoryService = require(Server.Services.InventoryService)

local MAX_LENGTH = 120

local RadioService = {}

local function hasRadio(player: Player): boolean
	for _, item in InventoryService.items(player) do
		if item.id == "Radio" then
			return true
		end
	end
	return false
end

local function onSend(player: Player, text: string)
	text = string.sub(string.gsub(text, "%s+", " "), 1, MAX_LENGTH)
	if text == "" or text == " " or not hasRadio(player) then
		return
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId)
	end)
	if not ok then
		return
	end
	local channel = player:GetAttribute("FactionId")
	local label = if channel then tostring(player:GetAttribute("FactionName")) else "Open channel"
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("FactionId") == channel and hasRadio(other) then
			pcall(function()
				local message = result:GetChatForUserAsync(other.UserId)
				Remotes.event("RadioMessage"):FireClient(other, player.DisplayName, message, label)
			end)
		end
	end
end

function RadioService.init()
	Guard.connect(Remotes.event("RadioSend"), {
		name = "RadioSend",
		rate = 0.5,
		burst = 3,
		args = { Guard.Check.string(MAX_LENGTH * 2) },
	}, onSend)
end

return RadioService
