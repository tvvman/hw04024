--[[
	VehicleController  (System #6, client)
	When YOU drive, your computer simulates the vehicle (smooth driving even with lag):
	  - 4 raycast "wheels" push the chassis up like springs (suspension)
	  - throttle / brake from W/S (gamepad triggers) only while the engine runs and there is fuel
	  - steering turns the front wheels; wheel grip stops the car sliding sideways
	The server checks speed and position (VehicleService) and owns fuel, engine and seats.

	Keys while seated:  [F] hold = start / stop engine (gamepad Y hold)   [X] = exit (gamepad B)
	HUD on the left: vehicle name, speed, fuel, key hints. Everyone in your vehicle gets a thin blue
	outline (style guide section 14).
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Vehicles = require(Shared.Config.Vehicles)
local Remotes = require(Shared.Net.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)

local player = Players.LocalPlayer
local Colors = Theme.Colors
local actionRemote = Remotes.event("VehicleAction")

local ENGINE_HOLD = 0.8 -- seconds to hold F
local OUTLINE = Color3.fromRGB(90, 160, 255)

local VehicleController = {}

local current: { model: Model, def: Vehicles.VehicleDef, seat: Seat, driving: boolean }? = nil
local holdStart: number? = nil
local panel: Frame
local nameLabel: TextLabel
local speedLabel: TextLabel
local fuelLabel: TextLabel
local engineHint: TextLabel
local outlines: { Highlight } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

---------------------------------------------------------------------------------------------------
-- driving physics
---------------------------------------------------------------------------------------------------

local function simulate(dt: number)
	local info = current
	if not (info and info.driving) then
		return
	end
	local model, def, seat = info.model, info.def, info.seat :: VehicleSeat
	local chassis = model.PrimaryPart
	if not chassis or chassis.Anchored then
		return
	end

	local ignore: { Instance } = { model }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore

	local mass = chassis.AssemblyMass
	local wheels = #def.wheels
	local gravity = Workspace.Gravity
	-- spring: at rest the suspension is half compressed; damping just under critical
	local stiffness = mass * gravity / (wheels * def.suspension * 0.5)
	local damping = 2 * math.sqrt(stiffness * mass / wheels) * 0.45
	local share = mass / wheels
	local gripFactor = 1 - (1 - def.grip) ^ (dt * 60)

	local cframe = chassis.CFrame
	local up, forward = cframe.UpVector, cframe.LookVector
	local velocity = chassis.AssemblyLinearVelocity
	local forwardSpeed = velocity:Dot(forward)

	local throttle = seat.ThrottleFloat
	local steer = seat.SteerFloat
	local engineOn = model:GetAttribute("EngineOn") == true and (model:GetAttribute("Fuel") or 0) > 0
	-- less steering at high speed
	local steerScale = math.clamp(1 - math.abs(forwardSpeed) / def.maxSpeed * 0.6, 0.4, 1)
	local steerAngle = -math.rad(def.steerAngle) * steer * steerScale

	local normalSum = Vector3.zero
	local grounded = 0
	for index, offset in def.wheels do
		local origin = cframe:PointToWorldSpace(offset)
		local result = Workspace:Raycast(origin, -up * (def.suspension + def.wheelRadius), rayParams)
		if result then
			grounded += 1
			normalSum += result.Normal
			local pointVelocity = chassis:GetVelocityAtPosition(origin)

			-- suspension
			local compression = def.suspension + def.wheelRadius - result.Distance
			local force = math.max(0, stiffness * compression - damping * pointVelocity:Dot(up))
			chassis:ApplyImpulseAtPosition(up * force * dt, origin)

			-- this wheel's direction (front wheels steer)
			local wheelForward = forward
			if table.find(def.steerWheels, index) then
				wheelForward = CFrame.fromAxisAngle(up, steerAngle):VectorToWorldSpace(forward)
			end
			local wheelRight = wheelForward:Cross(up)

			-- grip: stop sideways sliding
			local sideways = pointVelocity:Dot(wheelRight)
			chassis:ApplyImpulseAtPosition(-wheelRight * sideways * share * gripFactor, origin)

			-- engine / brakes / rolling resistance on the driven wheels
			if table.find(def.driveWheels, index) then
				local driveShare = mass / #def.driveWheels
				local braking = (throttle > 0.05 and forwardSpeed < -1)
					or (throttle < -0.05 and forwardSpeed > 1)
				if braking then
					local brake = math.min(def.brake * dt, math.abs(forwardSpeed))
					chassis:ApplyImpulseAtPosition(
						-forward * math.sign(forwardSpeed) * brake * driveShare,
						origin
					)
				elseif engineOn and math.abs(throttle) > 0.05 then
					local limit = if throttle > 0 then def.maxSpeed else def.reverseSpeed
					if math.abs(forwardSpeed) < limit then
						chassis:ApplyImpulseAtPosition(
							wheelForward * throttle * def.acceleration * dt * driveShare,
							origin
						)
					end
				else
					chassis:ApplyImpulseAtPosition(-forward * forwardSpeed * 0.5 * dt * driveShare, origin)
				end
			end
		end
	end

	-- stay upright: align to the ground under the wheels (or straight up while in the air)
	local align = chassis:FindFirstChild("Upright")
	if align and align:IsA("AlignOrientation") then
		align.PrimaryAxis = if grounded > 0 then (normalSum / grounded).Unit else Vector3.yAxis
	end
end

---------------------------------------------------------------------------------------------------
-- seat / HUD
---------------------------------------------------------------------------------------------------

local function clearOutlines()
	for _, outline in outlines do
		outline:Destroy()
	end
	table.clear(outlines)
end

local outlinedKey = ""

local function occupantsOf(model: Model): { Humanoid }
	local list = {}
	for _, seat in model:GetChildren() do
		if seat:IsA("Seat") or seat:IsA("VehicleSeat") then
			local occupant = (seat :: any).Occupant
			if occupant and occupant.Parent then
				table.insert(list, occupant)
			end
		end
	end
	return list
end

local function refreshOutlines()
	local info = current
	if not info then
		clearOutlines()
		outlinedKey = ""
		return
	end
	-- only rebuild when someone got in or out (no flicker)
	local occupants = occupantsOf(info.model)
	local parts = {}
	for _, occupant in occupants do
		table.insert(parts, occupant:GetFullName())
	end
	local key = table.concat(parts, "|")
	if key == outlinedKey and #outlines == #occupants then
		return
	end
	outlinedKey = key
	clearOutlines()
	for _, occupant in occupants do
		local outline = Instance.new("Highlight")
		outline.FillTransparency = 1
		outline.OutlineColor = OUTLINE
		outline.OutlineTransparency = 0.2
		outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		outline.Parent = occupant.Parent
		table.insert(outlines, outline)
	end
end

local function onSeated(active: boolean, seatPart: BasePart?)
	current = nil
	clearOutlines()
	outlinedKey = ""
	panel.Visible = false
	if not (active and seatPart) then
		return
	end
	local model = seatPart.Parent
	local vehicleId = model and model:GetAttribute("VehicleType")
	local def = vehicleId and Vehicles.get(vehicleId)
	if not (model and model:IsA("Model") and def) then
		return
	end
	current = { model = model, def = def, seat = seatPart :: any, driving = seatPart:IsA("VehicleSeat") }
	nameLabel.Text = def.displayName .. (if seatPart:IsA("VehicleSeat") then "" else "  (passenger)")
	engineHint.Visible = seatPart:IsA("VehicleSeat")
	panel.Visible = true
	refreshOutlines()
end

local function updateHud()
	local info = current
	if not info then
		return
	end
	local chassis = info.model.PrimaryPart
	local speed = if chassis then chassis.AssemblyLinearVelocity.Magnitude else 0
	speedLabel.Text = string.format("%d km/h", math.floor(speed + 0.5)) -- 1 stud/s ≈ 1 km/h
	local fuel = info.model:GetAttribute("Fuel") or 0
	local capacity = info.model:GetAttribute("FuelCapacity") or info.def.fuelCapacity
	fuelLabel.Text = string.format("Fuel %.1f / %d L", fuel, capacity)
	fuelLabel.TextColor3 = if fuel <= capacity * 0.15 then Colors.AccentBright else Colors.TextDim
	local on = info.model:GetAttribute("EngineOn") == true
	engineHint.Text = if holdStart
		then string.format("[F] %s engine...", if on then "Stopping" else "Starting")
		else string.format("[F] %s engine (HOLD)", if on then "Stop" else "Start")
end

local function buildHud()
	local gui = Instance.new("ScreenGui")
	gui.Name = "VehicleHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	panel = Theme.panel({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.42, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Visible = false,
	})
	panel.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 7)
	padding.PaddingBottom = UDim.new(0, 7)
	padding.PaddingLeft = UDim.new(0, 9)
	padding.PaddingRight = UDim.new(0, 9)
	padding.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 3)
	layout.Parent = panel

	nameLabel = Theme.label("", 14, { LayoutOrder = 1, Parent = panel })
	speedLabel = Theme.label("", 13, { LayoutOrder = 2, Parent = panel })
	fuelLabel = Theme.label("", 12, { LayoutOrder = 3, TextColor3 = Colors.TextDim, Parent = panel })
	engineHint = Theme.label("", 12, { LayoutOrder = 4, TextColor3 = Colors.TextDim, Parent = panel })
	Theme.label("[X] Exit vehicle", 12, { LayoutOrder = 5, TextColor3 = Colors.TextDim, Parent = panel })
end

---------------------------------------------------------------------------------------------------

local function watchCharacter(character: Model)
	onSeated(false, nil)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(onSeated)
end

function VehicleController.init()
	buildHud()

	ContextActionService:BindActionAtPriority("HC_VehicleEngine", function(_, state)
		local info = current
		if not (info and info.driving) then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			holdStart = os.clock()
		else
			holdStart = nil
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.F, Enum.KeyCode.ButtonY)

	ContextActionService:BindActionAtPriority("HC_VehicleExit", function(_, state)
		if not current or state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Sit = false
			humanoid.Jump = true
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.X, Enum.KeyCode.ButtonB)

	RunService.Heartbeat:Connect(function(dt)
		simulate(dt)
		if holdStart and os.clock() - holdStart >= ENGINE_HOLD then
			holdStart = nil
			actionRemote:FireServer("Engine")
		end
	end)
	RunService.RenderStepped:Connect(updateHud)

	-- seat changes of other people in my vehicle -> outlines
	task.spawn(function()
		while true do
			task.wait(1)
			if current then
				refreshOutlines()
			end
		end
	end)

	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return VehicleController
