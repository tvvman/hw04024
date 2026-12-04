--[[
	Settings (client)
	The current values of the Settings screen (Shared/Config/PlayerSettings) for this player.
	  Settings.get("Blood")                     -> value (default until the server sends yours)
	  Settings.set("Blood", false)              -> changes it now and asks the server to save it
	  Settings.onChanged("Blood", function(v))  -> called on every change
	The server sends your saved values when you join (MenuSync "Settings").
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PlayerSettings = require(Shared.Config.PlayerSettings)
local Remotes = require(Shared.Net.Remotes)

local Settings = {}

local values: { [string]: any } = {}
local listeners: { [string]: { (any) -> () } } = {}
for _, def in PlayerSettings.List do
	values[def.key] = def.default
end

local function fire(key: string)
	for _, callback in listeners[key] or {} do
		task.spawn(callback, values[key])
	end
end

function Settings.get(key: string): any
	return values[key]
end

function Settings.onChanged(key: string, callback: (any) -> ())
	local list = listeners[key] or {}
	listeners[key] = list
	table.insert(list, callback)
end

-- `save` = false while dragging a slider (only the final value is sent)
function Settings.set(key: string, value: any, save: boolean?)
	if not PlayerSettings.isValid(key, value) or values[key] == value and save == false then
		return
	end
	values[key] = value
	fire(key)
	if save ~= false then
		Remotes.event("SettingChange"):FireServer(key, value)
	end
end

Remotes.event("MenuSync").OnClientEvent:Connect(function(kind: string, data: any)
	if kind ~= "Settings" or type(data) ~= "table" then
		return
	end
	for key, value in data do
		if PlayerSettings.isValid(key, value) and values[key] ~= value then
			values[key] = value
			fire(key)
		end
	end
end)

return Settings
