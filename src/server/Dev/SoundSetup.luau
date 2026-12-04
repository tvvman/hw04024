--[[
	SoundSetup  (run ONCE in Studio edit mode)
	Creates SoundService > HollowSounds with one empty Sound per slot (Shared/Sound/SoundLibrary).
	Then fill them in: click a Sound > Properties > SoundId: paste "rbxassetid://<id>" (Toolbox >
	Audio > right-click a sound > Copy Asset ID). Volume works too. File > Save. Sounds you leave
	empty are silent (or use the Roblox default). Running it again only adds missing slots.

	  require(game.ServerScriptService.Server.Dev.SoundSetup).create()
]]

local SoundService = game:GetService("SoundService")
local SoundLibrary = require(game:GetService("ReplicatedStorage").Shared.Sound.SoundLibrary)

local SoundSetup = {}

function SoundSetup.create()
	local folder = SoundService:FindFirstChild(SoundLibrary.FolderName)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = SoundLibrary.FolderName
		folder.Parent = SoundService
	end
	local added = 0
	for _, slot in SoundLibrary.Slots do
		if not folder:FindFirstChild(slot.name) then
			local sound = Instance.new("Sound")
			sound.Name = slot.name
			sound.SoundId = ""
			sound.Volume = 1
			sound:SetAttribute("About", slot.about)
			sound.Parent = folder
			added += 1
		end
	end
	print(
		`[SoundSetup] {added} new sound slots in SoundService > {SoundLibrary.FolderName}. Paste SoundIds, then File > Save.`
	)
end

return SoundSetup
