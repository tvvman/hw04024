--[[
	VehicleService  (System #6)
	Cars and motorcycles. Smooth driving needs the DRIVER's computer to simulate the vehicle
	(Roblox "network ownership"), so the server watches what comes back:
	  - speed above the vehicle's limit, or a jump in position that's too big -> the server takes
	    the vehicle back for a moment, puts it where it last was legit, and records a strike
	  - fuel, the engine switch, headlights and seats are decided ONLY here
	A running engine is loud: zombies within the vehicle's noiseRadius come to look.

	Seats: [F] Drive / [F] Ride prompts. Exit: [X] (gamepad B) on the client.
	Fuel: right-click a Jerry Can in the inventory -> "Refuel nearby vehicle".
	Spawns: parts tagged "VehicleSpawn" with attribute VehicleType ("Sedan" / "Pickup" / "Motorcycle"),
	plus two test vehicles near the spawn in Studio.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local Vehicles = require(Shared.Config.Vehicles)
local SoundLibrary = require(Shared.Sound.SoundLibrary)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local FlagLog = require(Server.Security.FlagLog)
local VehicleFactory = require(Server.Vehicles.VehicleFactory)
local NoiseService = require(Server.Services.NoiseService)
local InventoryService = require(Server.Services.InventoryService)

local CHECK_INTERVAL = 0.5 -- seconds between anti-cheat checks
local PARK_AFTER = 3 -- seconds standing still without a driver -> anchored (no physics cost)
local REFUEL_DISTANCE = 12

type Vehicle = {
	model: Model,
	def: Vehicles.VehicleDef,
	chassis: BasePart,
	seat: VehicleSeat,
	driver: Player?,
	fuel: number,
	lastGoodCFrame: CFrame,
	lastCheck: number,
	stillSince: number?,
	nextNoise: number,
	returnOwnershipAt: number?,
}

local VehicleService = {}

local vehicles: { [Model]: Vehicle } = {}
local folder: Folder

---------------------------------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------------------------------

local function setWheelsCollide(vehicle: Vehicle, collide: boolean)
	for _, part in vehicle.model:GetChildren() do
		if part:IsA("BasePart") and (string.find(part.Name, "^Wheel") or string.find(part.Name, "^Hub")) then
			part.CanCollide = collide
		end
	end
end

local function engineSound(vehicle: Vehicle): Sound?
	local existing = vehicle.chassis:FindFirstChild("Engine")
	if existing and existing:IsA("Sound") then
		return existing
	end
	local slot = "Engine_" .. vehicle.def.id
	local id = SoundLibrary.id(slot)
	if id == "" then
		return nil -- no engine sound chosen yet (SoundService > HollowSounds)
	end
	local sound = Instance.new("Sound")
	sound.Name = "Engine"
	sound.SoundId = id
	sound.Looped = true
	sound.Volume = 0.6 * SoundLibrary.volume(slot)
	sound.RollOffMinDistance = 12
	sound.RollOffMaxDistance = vehicle.def.noiseRadius * 2
	sound.Parent = vehicle.chassis
	return sound
end

local function setEngine(vehicle: Vehicle, on: boolean)
	on = on and vehicle.fuel > 0
	vehicle.model:SetAttribute("EngineOn", on)
	local sound = engineSound(vehicle)
	if sound then
		sound.Playing = on
	end
	for _, item in vehicle.model:GetDescendants() do
		if item:IsA("SpotLight") then
			item.Enabled = on -- no headlights unless the engine runs (style guide)
		end
	end
end

local function setFuel(vehicle: Vehicle, fuel: number)
	vehicle.fuel = math.clamp(fuel, 0, vehicle.def.fuelCapacity)
	vehicle.model:SetAttribute("Fuel", math.floor(vehicle.fuel * 10 + 0.5) / 10)
	if vehicle.fuel <= 0 and vehicle.model:GetAttribute("EngineOn") then
		setEngine(vehicle, false)
	end
end

local function giveToDriver(vehicle: Vehicle)
	local driver = vehicle.driver
	if driver and vehicle.chassis.Parent then
		vehicle.chassis.Anchored = false
		pcall(function()
			vehicle.chassis:SetNetworkOwner(driver)
		end)
	end
end

local function onDriverChanged(vehicle: Vehicle)
	local occupant = vehicle.seat.Occupant
	local player = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
	vehicle.driver = player
	vehicle.model:SetAttribute("Driver", if player then player.UserId else nil)
	vehicle.lastGoodCFrame = vehicle.chassis.CFrame
	vehicle.lastCheck = os.clock()
	if player then
		vehicle.stillSince = nil
		setWheelsCollide(vehicle, false) -- the driver's suspension holds it up now
		giveToDriver(vehicle)
	else
		setEngine(vehicle, false)
		setWheelsCollide(vehicle, true) -- rest on the wheels while parked / rolling out
		vehicle.chassis.Anchored = false
		pcall(function()
			vehicle.chassis:SetNetworkOwner(nil)
		end)
	end
end

local function seatPrompt(vehicle: Vehicle, seat: Seat, action: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = vehicle.def.displayName
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = seat
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and not humanoid.SeatPart and seat.Occupant == nil then
			seat:Sit(humanoid)
		end
	end)
	-- hide the prompt while someone sits there
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
	end)
end

---------------------------------------------------------------------------------------------------
-- public API
---------------------------------------------------------------------------------------------------

function VehicleService.spawn(vehicleId: string, groundCFrame: CFrame, fuel: number?): Model
	local def = Vehicles.get(vehicleId)
	assert(def, "Unknown vehicle " .. vehicleId)
	local model = VehicleFactory.build(vehicleId, groundCFrame)
	local chassis = model.PrimaryPart :: BasePart
	local seat = model:FindFirstChild("DriverSeat") :: VehicleSeat
	chassis.Anchored = true
	model.Parent = folder

	local vehicle: Vehicle = {
		model = model,
		def = def,
		chassis = chassis,
		seat = seat,
		driver = nil,
		fuel = 0,
		lastGoodCFrame = chassis.CFrame,
		lastCheck = os.clock(),
		stillSince = nil,
		nextNoise = 0,
		returnOwnershipAt = nil,
	}
	vehicles[model] = vehicle
	model:SetAttribute("FuelCapacity", def.fuelCapacity)
	setFuel(vehicle, fuel or def.fuelCapacity * Random.new():NextNumber(0.1, 0.4)) -- abandoned: little fuel
	setEngine(vehicle, false)
	setWheelsCollide(vehicle, true)

	seatPrompt(vehicle, seat, "Drive")
	for _, child in model:GetChildren() do
		if child:IsA("Seat") then
			seatPrompt(vehicle, child, "Ride")
		end
	end
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		onDriverChanged(vehicle)
	end)
	model.Destroying:Connect(function()
		vehicles[model] = nil
	end)
	return model
end

-- Pours fuel from a Jerry Can item into the nearest vehicle. Returns true if any fuel moved.
local function refuelFromItem(player: Player, item: any): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (item.fuel or 0) <= 0 then
		return false
	end
	local nearest, nearestDistance = nil, REFUEL_DISTANCE
	for _, vehicle in vehicles do
		local distance = (vehicle.chassis.Position - root.Position).Magnitude
		if distance < nearestDistance then
			nearest, nearestDistance = vehicle, distance
		end
	end
	if not nearest then
		return false
	end
	local amount = math.min(item.fuel, nearest.def.fuelCapacity - nearest.fuel)
	if amount <= 0 then
		return false
	end
	setFuel(nearest, nearest.fuel + amount)
	item.fuel -= amount
	return true
end

---------------------------------------------------------------------------------------------------
-- remotes
---------------------------------------------------------------------------------------------------

local function onAction(player: Player, action: string)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local vehicle = seat and vehicles[seat.Parent :: Model]
	if not (vehicle and vehicle.driver == player) then
		return -- only the driver controls the engine
	end
	if action == "Engine" then
		setEngine(vehicle, not vehicle.model:GetAttribute("EngineOn"))
	end
end

---------------------------------------------------------------------------------------------------
-- every frame: fuel, noise, parking, anti-cheat
---------------------------------------------------------------------------------------------------

local function check(vehicle: Vehicle, now: number)
	local driver = vehicle.driver
	if not driver then
		return
	end
	local elapsed = now - vehicle.lastCheck
	vehicle.lastCheck = now
	local cframe = vehicle.chassis.CFrame
	local speed = vehicle.chassis.AssemblyLinearVelocity.Magnitude
	local speedLimit = vehicle.def.maxSpeed * 1.35 + 8 -- slack for downhill and bumps
	local moved = (cframe.Position - vehicle.lastGoodCFrame.Position).Magnitude
	local moveLimit = (vehicle.def.maxSpeed * 1.5 + 15) * elapsed

	if speed > speedLimit or moved > moveLimit then
		-- take control back, put it where it last was legit, give it back a second later
		FlagLog.strike(
			driver,
			if speed > speedLimit then "VehicleSpeed" else "VehicleTeleport",
			string.format(
				"%s: speed %.0f (max %.0f), moved %.0f in %.2fs",
				vehicle.def.id,
				speed,
				speedLimit,
				moved,
				elapsed
			)
		)
		pcall(function()
			vehicle.chassis:SetNetworkOwner(nil)
		end)
		vehicle.model:PivotTo(vehicle.lastGoodCFrame)
		vehicle.chassis.AssemblyLinearVelocity = Vector3.zero
		vehicle.chassis.AssemblyAngularVelocity = Vector3.zero
		vehicle.returnOwnershipAt = now + 1
		return
	end
	vehicle.lastGoodCFrame = cframe
end

local function update(dt: number)
	local now = os.clock()
	for _, vehicle in vehicles do
		if not vehicle.chassis.Parent then
			continue
		end
		local engineOn = vehicle.model:GetAttribute("EngineOn") == true

		if engineOn then
			-- idle uses a little, full throttle uses fuelPerSecond
			local throttle = math.abs(vehicle.seat.ThrottleFloat)
			setFuel(vehicle, vehicle.fuel - vehicle.def.fuelPerSecond * (0.1 + 0.9 * throttle) * dt)
			if now >= vehicle.nextNoise then
				vehicle.nextNoise = now + 2
				NoiseService.emit(vehicle.chassis.Position, vehicle.def.noiseRadius, "Engine")
			end
			-- the engine sound rises with speed
			local sound = vehicle.chassis:FindFirstChild("Engine")
			if sound and sound:IsA("Sound") then
				local speed = vehicle.chassis.AssemblyLinearVelocity.Magnitude
				sound.PlaybackSpeed = 0.8 + math.clamp(speed / vehicle.def.maxSpeed, 0, 1) * 0.9
			end
		end

		if vehicle.returnOwnershipAt and now >= vehicle.returnOwnershipAt then
			vehicle.returnOwnershipAt = nil
			giveToDriver(vehicle)
		end

		if vehicle.driver then
			if now - vehicle.lastCheck >= CHECK_INTERVAL and not vehicle.returnOwnershipAt then
				check(vehicle, now)
			end
		elseif not vehicle.chassis.Anchored then
			-- no driver: park it once it has stopped
			if vehicle.chassis.AssemblyLinearVelocity.Magnitude < 0.5 then
				vehicle.stillSince = vehicle.stillSince or now
				if now - (vehicle.stillSince :: number) > PARK_AFTER then
					vehicle.chassis.Anchored = true
				end
			else
				vehicle.stillSince = nil
			end
		end
	end
end

---------------------------------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function spawnAtMarker(marker: Instance)
	if not marker:IsA("BasePart") then
		return
	end
	marker.Transparency = 1
	marker.CanCollide = false
	marker.CanQuery = false
	local vehicleId = marker:GetAttribute("VehicleType") or "Sedan"
	if not Vehicles.get(vehicleId) then
		warn("[VehicleService] unknown VehicleType on", marker:GetFullName())
		return
	end
	groundParams.FilterDescendantsInstances = { marker, folder }
	local result =
		Workspace:Raycast(marker.Position + Vector3.new(0, 20, 0), Vector3.new(0, -100, 0), groundParams)
	local ground = if result then result.Position else marker.Position
	VehicleService.spawn(vehicleId, CFrame.new(ground) * marker.CFrame.Rotation, marker:GetAttribute("Fuel"))
end

function VehicleService.init()
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = Workspace

	Guard.connect(Remotes.event("VehicleAction"), {
		name = "VehicleAction",
		rate = 2,
		burst = 3,
		args = { Guard.Check.enum({ "Engine" }) },
	}, onAction)

	InventoryService.registerUseHandler("Fuel", refuelFromItem)
end

function VehicleService.start()
	for _, marker in CollectionService:GetTagged("VehicleSpawn") do
		spawnAtMarker(marker)
	end
	CollectionService:GetInstanceAddedSignal("VehicleSpawn"):Connect(spawnAtMarker)

	if RunService:IsStudio() and not Workspace:GetAttribute("IslandMap") then
		-- test vehicles next to the spawn (with some fuel so you can drive right away)
		for index, vehicleId in { "Sedan", "Motorcycle", "Pickup" } do
			local x = 30 + (index - 1) * 12
			groundParams.FilterDescendantsInstances = { folder }
			local result = Workspace:Raycast(Vector3.new(x, 60, 6), Vector3.new(0, -200, 0), groundParams)
			if result then
				VehicleService.spawn(
					vehicleId,
					CFrame.new(result.Position) * CFrame.Angles(0, math.rad(180), 0),
					Vehicles.get(vehicleId).fuelCapacity * 0.6
				)
			end
		end
	end

	RunService.Heartbeat:Connect(update)
	Players.PlayerRemoving:Connect(function(player)
		for _, vehicle in vehicles do
			if vehicle.driver == player then
				vehicle.driver = nil
			end
		end
	end)
end

return VehicleService
