--[[
	MeleeController
	Holding a melee weapon: click (or R2) swings toward the middle of the screen; the server decides
	what you hit (MeleeService). Holding a bandage / IFAK / medkit from the hotbar: click uses it.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Items = require(Shared.Config.Items)
local Remotes = require(Shared.Net.Remotes)
local WeaponFx = require(script.Parent.WeaponFx)

local player = Players.LocalPlayer

local MeleeController = {}

local lastSwing = 0

local function watch(tool: Tool)
	local meleeId = tool:GetAttribute("MeleeId") :: string?
	local medicalId = tool:GetAttribute("MedicalId") :: string?
	if not (meleeId or medicalId) then
		return
	end
	local connection = tool.Activated:Connect(function()
		if medicalId then
			local uid = tool:GetAttribute("ItemUid")
			if uid then
				Remotes.event("InventoryAction"):FireServer("Use", uid)
			end
			return
		end
		local def = Items.get(meleeId :: string)
		local cooldown = def and def.melee and def.melee.cooldown or 0.8
		if os.clock() - lastSwing < cooldown then
			return
		end
		lastSwing = os.clock()
		local camera = Workspace.CurrentCamera
		Remotes.event("MeleeSwing"):FireServer(camera.CFrame.LookVector)
		WeaponFx.playSound("MeleeSwing", tool:FindFirstChild("Handle") or tool, 0.6, 0.1)
	end)
	local character = tool.Parent
	local moved
	moved = tool.AncestryChanged:Connect(function()
		if tool.Parent ~= character then -- put away: the next equip watches it again
			connection:Disconnect()
			moved:Disconnect()
		end
	end)
end

local function onCharacter(character: Model)
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			watch(child)
		end
	end)
end

function MeleeController.init()
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
end

return MeleeController
