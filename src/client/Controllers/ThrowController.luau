--[[
	ThrowController
	With a bottle or rock in your hands, click (or R2) to throw it where your crosshair points.
	No aiming needed. The server does the real throw and makes the noise; this only sends the
	request and draws the flying object, the glass shattering / the rock thud.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Throwables = require(Shared.Config.Throwables)
local Remotes = require(Shared.Net.Remotes)
local WeaponFx = require(script.Parent.WeaponFx)

local player = Players.LocalPlayer
local throwRemote = Remotes.event("Throw")

local ThrowController = {}

local function aimDirection(): Vector3?
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not (character and head) then
		return nil
	end
	local camera = Workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local ray = camera:ViewportPointToRay(viewport.X / 2, viewport.Y / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, WeaponFx.folder() }
	local skip = math.max(0, (head.Position - ray.Origin):Dot(ray.Direction))
	local start = ray.Origin + ray.Direction * skip
	local hit = Workspace:Raycast(start, ray.Direction * 300, params)
	local target = if hit then hit.Position else start + ray.Direction * 300
	local direction = target - head.Position
	return if direction.Magnitude > 0.5 then direction.Unit else ray.Direction
end

local function watchTool(tool: Tool)
	local connection = tool.Activated:Connect(function()
		local direction = aimDirection()
		if direction then
			throwRemote:FireServer(direction)
		end
	end)
	tool.AncestryChanged:Connect(function()
		if tool.Parent ~= player.Character then
			connection:Disconnect()
		end
	end)
end

-- the flying bottle / rock (same physics as the server's)
local function drawFlight(id: string, origin: Vector3, velocity: Vector3, thrower: Player?)
	local def = Throwables.get(id)
	if not def then
		return
	end
	local part = Instance.new("Part")
	part.Size = def.size
	part.Color = def.color
	part.Material = def.material
	part.Transparency = def.transparency
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = CFrame.new(origin)
	part.Parent = WeaponFx.folder()
	WeaponFx.playSound(def.sounds.throw, origin, 0.6)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { WeaponFx.folder() }
	if thrower and thrower.Character then
		table.insert(ignore, thrower.Character)
	end
	params.FilterDescendantsInstances = ignore

	local position, currentVelocity, age, spin = origin, velocity, 0, 0
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		local step = currentVelocity * dt
		local result = Workspace:Raycast(position, step, params)
		age += dt
		if result or age > 6 then
			connection:Disconnect()
			part:Destroy() -- the server's Impact message draws the landing
			return
		end
		position += step
		currentVelocity += Vector3.new(0, -def.gravity * dt, 0)
		spin += dt * 12
		part.CFrame = CFrame.new(position) * CFrame.Angles(spin, spin * 0.6, 0)
	end)
end

local function drawImpact(id: string, position: Vector3)
	local def = Throwables.get(id)
	if not def then
		return
	end
	WeaponFx.playSound(def.sounds.impact, position, 0.9, 0.08)

	local attachment = Instance.new("Attachment")
	attachment.Parent = Workspace.Terrain
	attachment.WorldPosition = position + Vector3.new(0, 0.2, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	if def.breaks then
		-- glass shards
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(def.color:Lerp(Color3.new(1, 1, 1), 0.4))
		emitter.Size = NumberSequence.new(0.12, 0.05)
		emitter.Speed = NumberRange.new(8, 16)
		emitter.Lifetime = NumberRange.new(0.3, 0.7)
		emitter.Acceleration = Vector3.new(0, -50, 0)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Parent = attachment
		emitter:Emit(18)
	else
		-- a small puff of dirt
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(110, 100, 86))
		emitter.Size = NumberSequence.new(0.4, 1.4)
		emitter.Transparency = NumberSequence.new(0.4, 1)
		emitter.Speed = NumberRange.new(2, 4)
		emitter.Lifetime = NumberRange.new(0.5, 0.9)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Parent = attachment
		emitter:Emit(6)
	end
	task.delay(2, function()
		attachment:Destroy()
	end)
end

function ThrowController.init()
	local function watchCharacter(character: Model)
		character.ChildAdded:Connect(function(child)
			if child:IsA("Tool") and child:GetAttribute("ThrowableId") then
				watchTool(child)
			end
		end)
	end
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end

	Remotes.unreliable("ThrowFx").OnClientEvent
		:Connect(function(kind: string, thrower: Player?, id: string, a: Vector3, b: Vector3?)
			if kind == "Launch" and b then
				drawFlight(id, a, b, thrower)
			elseif kind == "Impact" then
				drawImpact(id, a)
			end
		end)
end

return ThrowController
