--[[
	WeaponWatcher
	Plays equip and reload sounds for EVERY player's gun (yours included), positioned at the gun,
	so you can hear someone reloading behind a wall.

	It works only from things the server already shares: the gun Tool appearing in a character,
	and its "Action" attribute (written only by the server) changing to "Reloading".
]]

local Players = game:GetService("Players")

local Weapons = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Weapons)
local WeaponFx = require(script.Parent.WeaponFx)

local WeaponWatcher = {}

local function watchTool(tool: Tool)
	local def = Weapons.get(tool:GetAttribute("WeaponId") or "")
	if not def then
		return
	end
	local handle = tool:FindFirstChild("Handle") or tool
	WeaponFx.playSound(def.sounds.equip, handle, 0.6)

	local connection = tool:GetAttributeChangedSignal("Action"):Connect(function()
		if tool:GetAttribute("Action") == "Reloading" then
			WeaponFx.playSound(def.sounds.reload, handle, 0.8, 0)
		end
	end)
	-- stop listening when the gun is put away
	local ancestry
	ancestry = tool.AncestryChanged:Connect(function()
		if not tool.Parent or not tool.Parent:FindFirstChildOfClass("Humanoid") then
			connection:Disconnect()
			ancestry:Disconnect()
		end
	end)
end

local function watchCharacter(character: Model)
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and child:GetAttribute("WeaponId") then
			watchTool(child)
		end
	end)
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

function WeaponWatcher.init()
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

return WeaponWatcher
