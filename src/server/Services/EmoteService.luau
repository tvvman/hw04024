--[[
	EmoteService
	[ALT] Emotes: the client asks for one of EMOTES; the server sets the character attribute "Emote"
	(everyone's PoseAnimator draws it). Moving, jumping, shooting or taking damage ends it on the client.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)

local EMOTES = { "", "Wave", "Salute", "Point", "HandsUp", "Sit", "Shrug" }

local EmoteService = {}

function EmoteService.init()
	Guard.connect(Remotes.event("Emote"), {
		name = "Emote",
		rate = 2,
		burst = 4,
		args = { Guard.Check.enum(EMOTES) },
	}, function(player: Player, name: string)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and humanoid and humanoid.Health > 0 then
			if name ~= "" then
				humanoid:UnequipTools() -- put the weapon away so the hands are free for the emote
			end
			character:SetAttribute("Emote", if name == "" then nil else name)
			if name == "Sit" then
				humanoid.Sit = true -- sit on the ground (Roblox's own sitting pose)
			end
		end
	end)
end

function EmoteService.start()
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			character:SetAttribute("Emote", nil)
		end)
	end)
end

return EmoteService
