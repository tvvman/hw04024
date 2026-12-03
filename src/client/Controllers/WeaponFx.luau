--[[
	WeaponFx
	Purely cosmetic effects that only exist on this client: tracers, muzzle flash, gunshot sound,
	and the visual crossbow bolt. Nothing here affects damage; the server already decided that.
]]

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local WeaponFx = {}

local folder = Instance.new("Folder")
folder.Name = "ClientFx"
folder.Parent = Workspace

local TRACER_COLOR = Color3.fromRGB(255, 226, 160)

-- Effects folder: exclude it from client raycasts so tracers never block aim.
function WeaponFx.folder(): Folder
	return folder
end

function WeaponFx.muzzlePosition(tool: Tool): Vector3?
	local handle = tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	if muzzle and muzzle:IsA("Attachment") then
		return muzzle.WorldPosition
	end
	if handle and handle:IsA("BasePart") then
		return handle.Position
	end
	return nil
end

local function effectPart(size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	part.CFrame = cframe
	part.Parent = folder
	return part
end

function WeaponFx.tracer(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local part = effectPart(
		Vector3.new(0.06, 0.06, length),
		CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2),
		TRACER_COLOR
	)
	part.Transparency = 0.2
	TweenService:Create(part, TweenInfo.new(0.12), { Transparency = 1 }):Play()
	Debris:AddItem(part, 0.15)
end

function WeaponFx.muzzleFlash(tool: Tool)
	local handle = tool:FindFirstChild("Handle")
	if not handle then
		return
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 120)
	light.Range = 10
	light.Brightness = 3
	light.Parent = handle
	Debris:AddItem(light, 0.05)
end

function WeaponFx.playSound(soundId: string, parent: Instance)
	if soundId == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.RollOffMaxDistance = 600
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, 4)
end

-- A visible bolt that follows the same physics as the server's bolt.
function WeaponFx.projectile(
	origin: Vector3,
	velocity: Vector3,
	gravity: number,
	lifetime: number,
	ignore: { Instance }
)
	local bolt = effectPart(
		Vector3.new(0.12, 0.12, 1.6),
		CFrame.lookAt(origin, origin + velocity),
		Color3.fromRGB(70, 60, 48)
	)
	bolt.Material = Enum.Material.Wood

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter = table.clone(ignore)
	table.insert(filter, folder)
	params.FilterDescendantsInstances = filter

	local position, currentVelocity, age = origin, velocity, 0
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		local step = currentVelocity * dt
		local result = Workspace:Raycast(position, step, params)
		if result then
			bolt.CFrame = CFrame.lookAt(result.Position - step.Unit * 0.6, result.Position)
			connection:Disconnect()
			Debris:AddItem(bolt, 5) -- leave it stuck in the wall for a moment
			return
		end
		position += step
		currentVelocity += Vector3.new(0, -gravity * dt, 0)
		age += dt
		if step.Magnitude > 0 then
			bolt.CFrame = CFrame.lookAt(position, position + step)
		end
		if age > lifetime then
			connection:Disconnect()
			bolt:Destroy()
		end
	end)
end

return WeaponFx
