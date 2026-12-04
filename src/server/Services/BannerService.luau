--[[
	BannerService
	Faction banners: a flag on a pole that faction members can respawn at (SpawnService).
	One banner per faction per server. Enemies can tear it down by holding [F] for a few seconds;
	members with the "Place banner" permission can put it somewhere else.
]]

local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config.Factions)

export type BannerInfo = { factionId: string, name: string, icon: string }

local BannerService = {}

local banners: { [string]: Model } = {}
local folder: Folder
local tearDownCallback: ((Player, string) -> ())? = nil

local function colorFor(factionId: string): Color3
	local sum = 0
	for index = 1, #factionId do
		sum += string.byte(factionId, index)
	end
	return Config.BannerColors[sum % #Config.BannerColors + 1]
end

local function part(
	model: Model,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = model
	return p
end

function BannerService.place(info: BannerInfo, position: Vector3)
	BannerService.remove(info.factionId)
	local model = Instance.new("Model")
	model.Name = "Banner_" .. info.name
	local base = CFrame.new(position)
	local wood = Color3.fromRGB(70, 54, 38)
	local pole = part(
		model,
		"Pole",
		Vector3.new(0.35, 9, 0.35),
		base * CFrame.new(0, 4.5, 0),
		wood,
		Enum.Material.Wood
	)
	part(model, "Bar", Vector3.new(3.2, 0.25, 0.25), base * CFrame.new(1.4, 8.6, 0), wood, Enum.Material.Wood)
	local cloth = part(
		model,
		"Cloth",
		Vector3.new(3, 3.8, 0.06),
		base * CFrame.new(1.4, 6.6, 0),
		colorFor(info.factionId),
		Enum.Material.Fabric
	)
	cloth.CanCollide = false
	if info.icon ~= "" then
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local decal = Instance.new("Decal")
			decal.Texture = "rbxassetid://" .. info.icon
			decal.Face = face
			decal.Parent = cloth
		end
	end
	model.PrimaryPart = pole

	local label = Instance.new("BillboardGui")
	label.Size = UDim2.fromOffset(160, 20)
	label.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
	label.MaxDistance = 60
	label.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = info.name
	text.TextColor3 = Color3.fromRGB(230, 230, 228)
	text.TextStrokeTransparency = 0.5
	text.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
	text.TextSize = 14
	text.Parent = label
	label.Parent = pole

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Tear down"
	prompt.ObjectText = info.name .. " banner"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = Config.BannerTearDownSeconds
	prompt.MaxActivationDistance = 8
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = pole
	prompt.Triggered:Connect(function(player)
		if tearDownCallback then
			tearDownCallback(player, info.factionId)
		end
	end)

	model.Parent = folder
	banners[info.factionId] = model
end

function BannerService.remove(factionId: string)
	local model = banners[factionId]
	banners[factionId] = nil
	if model then
		model:Destroy()
	end
end

function BannerService.position(factionId: string): Vector3?
	local model = banners[factionId]
	return if model and model.PrimaryPart then model.PrimaryPart.Position - Vector3.new(0, 4.5, 0) else nil
end

-- FactionService decides who may tear it down (enemies) or ignore it (own members).
function BannerService.onTearDown(callback: (Player, string) -> ())
	tearDownCallback = callback
end

function BannerService.init()
	folder = Instance.new("Folder")
	folder.Name = "Banners"
	folder.Parent = Workspace
end

return BannerService
