--[[
	FactionVisualsController  (docs/STYLE-GUIDE.md section 25)
	Your faction mates get a thin blue outline that shows through walls and their name above their
	head, so you never shoot your own people. Only on your screen; based on the "FactionId" attribute
	the server puts on every player.
]]

local Players = game:GetService("Players")

local Theme = require(script.Parent.Parent.UI.Theme)

local player = Players.LocalPlayer
local OUTLINE = Color3.fromRGB(90, 160, 255)

local FactionVisualsController = {}

local function clear(character: Model)
	for _, name in { "FactionOutline", "FactionTag" } do
		local existing = character:FindFirstChild(name, true)
		if existing then
			existing:Destroy()
		end
	end
end

local function decorate(other: Player)
	local character = other.Character
	if not character then
		return
	end
	clear(character)
	local mine = player:GetAttribute("FactionId")
	if other == player or mine == nil or other:GetAttribute("FactionId") ~= mine then
		return
	end

	local outline = Instance.new("Highlight")
	outline.Name = "FactionOutline"
	outline.FillTransparency = 1
	outline.OutlineColor = OUTLINE
	outline.OutlineTransparency = 0.25
	outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	outline.Parent = character

	local head = character:FindFirstChild("Head")
	if head then
		local tag = Instance.new("BillboardGui")
		tag.Name = "FactionTag"
		tag.Size = UDim2.fromOffset(160, 18)
		tag.StudsOffset = Vector3.new(0, 2.2, 0)
		tag.AlwaysOnTop = true
		tag.MaxDistance = 400
		tag.LightInfluence = 0
		Theme.label(other.Name, 12, {
			Size = UDim2.fromScale(1, 1),
			AutomaticSize = Enum.AutomaticSize.None,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = OUTLINE:Lerp(Color3.new(1, 1, 1), 0.45),
			TextStrokeTransparency = 0.5,
			Parent = tag,
		})
		tag.Parent = head
	end
end

local function refreshAll()
	for _, other in Players:GetPlayers() do
		decorate(other)
	end
end

local function watch(other: Player)
	other.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 5)
		decorate(other)
	end)
	other:GetAttributeChangedSignal("FactionId"):Connect(function()
		if other == player then
			refreshAll()
		else
			decorate(other)
		end
	end)
	decorate(other)
end

function FactionVisualsController.init()
	Players.PlayerAdded:Connect(watch)
	for _, other in Players:GetPlayers() do
		watch(other)
	end
end

return FactionVisualsController
