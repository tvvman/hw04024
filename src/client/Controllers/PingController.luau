--[[
	PingController  (System #5)
	G (gamepad: D-pad up) marks the spot under your crosshair for your faction.
	Every ping you can see (yours + faction mates') shows:
	  - a marker in the world (visible through walls) with the name and distance, e.g. "Alex · 54m"
	  - a matching marker on the compass
	It fades after a few seconds. The server decides who receives each ping (PingService).
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Effects = require(Shared.Config.Effects)
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)
local WeaponFx = require(script.Parent.WeaponFx)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer
local PING_COLOR = Color3.fromRGB(90, 160, 255) -- same blue as faction outlines
local MY_COLOR = Color3.fromRGB(235, 235, 232)
local STUDS_PER_METRE = 1 / 0.28

local PingController = {}

type Ping = {
	gui: BillboardGui,
	anchor: Part,
	label: TextLabel,
	expires: number,
	position: Vector3,
	owner: string,
}

local pings: { [Player]: Ping } = {}
local pingRemote = Remotes.event("PingRequest")
local lastSent = 0

local function removePing(owner: Player)
	local ping = pings[owner]
	pings[owner] = nil
	if ping then
		ping.anchor:Destroy()
		HudController.removeCompassMarker("ping_" .. owner.UserId)
	end
end

local function showPing(owner: Player, position: Vector3, seconds: number)
	removePing(owner)
	local color = if owner == player then MY_COLOR else PING_COLOR

	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = position
	anchor.Parent = WeaponFx.folder()

	local gui = Instance.new("BillboardGui")
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(180, 46)
	gui.Adornee = anchor
	gui.Parent = anchor

	local diamond = Instance.new("Frame")
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.new(0.5, 0, 1, -10)
	diamond.Size = UDim2.fromOffset(12, 12)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = color
	diamond.BorderSizePixel = 0
	diamond.Parent = gui
	Theme.stroke(diamond, Color3.new(0, 0, 0), 1).Transparency = 0.4

	local label = Theme.label("", 12, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = color,
		TextStrokeTransparency = 0.4,
		Parent = gui,
	})

	pings[owner] = {
		gui = gui,
		anchor = anchor,
		label = label,
		expires = os.clock() + seconds,
		position = position,
		owner = owner.Name,
	}
	HudController.setCompassMarker("ping_" .. owner.UserId, position, color)
	if owner ~= player then
		WeaponFx.playSound(Effects.Sounds.Ping, Workspace.CurrentCamera, 0.5, 0)
	end
end

local function sendPing()
	if os.clock() - lastSent < 1 or CameraController.isUiOpen() then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	local camera = Workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local ray = camera:ViewportPointToRay(viewport.X / 2, viewport.Y / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, WeaponFx.folder() }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	if not hit then
		return
	end
	lastSent = os.clock()
	pingRemote:FireServer(hit.Position)
end

function PingController.init()
	ContextActionService:BindAction("HC_Ping", function(_, state)
		if state == Enum.UserInputState.Begin then
			sendPing()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.G, Enum.KeyCode.DPadUp)

	Remotes.event("PingFx").OnClientEvent:Connect(function(owner: Player?, position: Vector3, seconds: number)
		if owner then
			showPing(owner, position, seconds)
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local cameraPosition = Workspace.CurrentCamera.CFrame.Position
		for owner, ping in pings do
			local left = ping.expires - now
			if left <= 0 or owner.Parent ~= Players then
				removePing(owner)
			else
				local metres = (ping.position - cameraPosition).Magnitude / STUDS_PER_METRE
				ping.label.Text = string.format("%s  ·  %dm", ping.owner, math.floor(metres + 0.5))
				-- fade out over the last 2 seconds
				local fade = math.clamp(1 - left / 2, 0, 1)
				ping.label.TextTransparency = fade
				for _, child in ping.gui:GetChildren() do
					if child:IsA("Frame") then
						child.BackgroundTransparency = fade
					end
				end
			end
		end
	end)
end

return PingController
