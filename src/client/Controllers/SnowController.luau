--[[
	SnowController
	Light snowfall that follows your camera: small soft flakes falling slowly with a slight drift.
	Only in seasons with snowfall (Winter, see Shared/Config/Seasons.luau).
	Only exists on your screen (cheap, and every player sees snow around themselves).
	Stops when something is above the camera (inside a building / under a roof).
	Settings: Effects.Snow, Effects.SnowRate.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Effects = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Effects)
local Settings = require(script.Parent.Parent.Settings)
local SeasonController = require(script.Parent.SeasonController)

local AREA = 110 -- studs: size of the snowing square around the camera
local HEIGHT = 32 -- studs above the camera where flakes appear
local ROOF_CHECK_INTERVAL = 0.3

local SnowController = {}

function SnowController.init()
	if not Effects.Snow then
		return
	end

	local emitterPart = Instance.new("Part")
	emitterPart.Name = "Snowfall"
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.CanTouch = false
	emitterPart.Transparency = 1
	emitterPart.Size = Vector3.new(AREA, 1, AREA)
	emitterPart.Parent = Workspace

	local flakes = Instance.new("ParticleEmitter")
	flakes.Texture = "rbxasset://textures/particles/smoke_main.dds" -- soft round blob = snowflake
	flakes.Color = ColorSequence.new(Color3.fromRGB(245, 247, 250))
	flakes.LightInfluence = 1 -- dark at night, like everything else
	flakes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16, 0.06),
		NumberSequenceKeypoint.new(1, 0.16, 0.06),
	})
	flakes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.15),
		NumberSequenceKeypoint.new(0.85, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	flakes.EmissionDirection = Enum.NormalId.Bottom
	flakes.Speed = NumberRange.new(4, 7)
	flakes.SpreadAngle = Vector2.new(12, 12)
	flakes.Acceleration = Vector3.new(1.2, 0, 0.6) -- slight wind drift
	flakes.Lifetime = NumberRange.new(6, 8)
	flakes.Rotation = NumberRange.new(0, 360)
	flakes.RotSpeed = NumberRange.new(-30, 30)
	flakes.Rate = Effects.SnowRate
	flakes.Parent = emitterPart

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	local seasonSnow = false
	SeasonController.observe(function(season)
		seasonSnow = season.snowfall
		flakes.Enabled = seasonSnow and Settings.get("Snow")
	end)

	local sinceCheck = ROOF_CHECK_INTERVAL
	RunService.RenderStepped:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		local position = camera.CFrame.Position
		emitterPart.CFrame = CFrame.new(position + Vector3.new(0, HEIGHT, 0))

		sinceCheck += dt
		if sinceCheck >= ROOF_CHECK_INTERVAL then
			sinceCheck = 0
			local ignore: { Instance } = { emitterPart }
			local character = game:GetService("Players").LocalPlayer.Character
			if character then
				table.insert(ignore, character)
			end
			params.FilterDescendantsInstances = ignore
			local roof = Workspace:Raycast(position, Vector3.new(0, 60, 0), params)
			flakes.Enabled = seasonSnow and roof == nil and Settings.get("Snow")
		end
	end)
end

return SnowController
