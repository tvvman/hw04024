--[[
	BuildingService
	Puts lootable buildings in the world and makes their doors and fuel pumps work.

	  Placing    a part tagged "BuildingSpawn" with attribute BuildingType (Farmhouse, GasStation,
	             Clinic, SheriffOutpost, Garage, MilitaryCheckpoint) becomes that building, standing on
	             the ground under the part, its front facing the part's front. The ground under it is
	             flattened and nothing of the terrain pokes inside. In Studio a small test town is
	             built south of the spawn (GameConfig.Dev.SpawnTestTownInStudio).
	  Doors      every part tagged "Door": [F] Open / Close. Closed doors block zombies too.
	  Fuel pumps every part tagged "FuelPump": hold [F] to fill the Jerry Cans you carry. Each pump has
	             a limited amount of fuel (shown on the prompt) that slowly comes back.
	Everything is decided here on the server; prompts only say "this player pressed F".
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Items = require(Shared.Config.Items)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local BuildingFactory = require(Server.World.BuildingFactory)
local InventoryService = require(Server.Services.InventoryService)
local WorldSound = require(Server.Util.WorldSound)

local PUMP_MIN, PUMP_MAX = 15, 60 -- litres a pump starts with
local PUMP_REFILL_PER_MINUTE = 1
local DOOR_TIME = 0.35

local BuildingService = {}

local folder: Folder
local pumps: { [BasePart]: { fuel: number, max: number, prompt: ProximityPrompt } } = {}
local rng = Random.new()

-- the Studio test town: { type, x, z } (fronts face the spawn at 0, 0)
local TEST_TOWN = {
	{ "Farmhouse", -60, 72 },
	{ "GasStation", 0, 84 },
	{ "Clinic", 60, 72 },
	{ "SheriffOutpost", -60, 128 },
	{ "Garage", 0, 136 },
	{ "MilitaryCheckpoint", 60, 128 },
	{ "TwoStoryHouse", -120, 100 },
}

local function prompt(parent: Instance, action: string, object: string, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.F
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = hold
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	p.Style = Enum.ProximityPromptStyle.Custom -- drawn by Client/Controllers/PromptController
	p.Parent = parent
	return p
end

---------------------------------------------------------------------------------------------------
-- placing
---------------------------------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundHeight(x: number, z: number): number?
	local ignore: { Instance } = { folder }
	for _, name in { "Zombies", "ClientFx", "GroundItems", "Bodies", "Banners", "Vehicles" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			table.insert(ignore, found)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(Vector3.new(x, 500, z), Vector3.new(0, -1000, 0), groundParams)
	return result and result.Position.Y
end

-- Builds `buildingType` at (x, z) facing `rotation`, on the highest ground under its footprint.
function BuildingService.place(buildingType: string, x: number, z: number, rotation: CFrame?): Model?
	local footprint = BuildingFactory.Footprints[buildingType]
	if not footprint then
		warn("[Buildings] unknown building type: " .. tostring(buildingType))
		return nil
	end
	local turn = rotation or CFrame.identity
	local offset = BuildingFactory.FootprintOffset[buildingType] or Vector3.zero
	local center = Vector3.new(x, 0, z) + turn:VectorToWorldSpace(offset)

	-- the highest of 9 ground samples, so nothing is buried
	local highest: number? = nil
	for _, sx in { -0.5, 0, 0.5 } do
		for _, sz in { -0.5, 0, 0.5 } do
			local point = center + turn:VectorToWorldSpace(Vector3.new(sx * footprint.X, 0, sz * footprint.Y))
			local height = groundHeight(point.X, point.Z)
			if height and (not highest or height > highest) then
				highest = height
			end
		end
	end
	if not highest then
		warn(string.format("[Buildings] no ground at %d, %d for %s", x, z, buildingType))
		return nil
	end

	local origin = CFrame.new(x, highest + 0.2, z) * turn
	-- flatten the terrain: dirt underneath, nothing inside
	local terrain = Workspace.Terrain
	local area = Vector3.new(footprint.X + 6, 0, footprint.Y + 6)
	local areaCenter = CFrame.new(center.X, origin.Y, center.Z) * turn
	terrain:FillBlock(areaCenter * CFrame.new(0, 12, 0), area + Vector3.new(0, 24, 0), Enum.Material.Air)
	terrain:FillBlock(areaCenter * CFrame.new(0, -4.2, 0), area + Vector3.new(0, 8, 0), Enum.Material.Ground)

	local model = BuildingFactory.build(buildingType, origin, rng:NextInteger(1, 1e6))
	if model then
		model.Parent = folder
	end
	return model
end

local function placeAtMarker(marker: Instance)
	if not marker:IsA("BasePart") then
		return
	end
	local buildingType = marker:GetAttribute("BuildingType")
	if type(buildingType) ~= "string" then
		warn("[Buildings] " .. marker:GetFullName() .. " needs a BuildingType attribute")
		return
	end
	local look = marker.CFrame.LookVector
	local rotation = CFrame.lookAt(Vector3.zero, Vector3.new(look.X, 0, look.Z))
	marker.Transparency = 1
	marker.CanCollide = false
	marker.CanQuery = false
	BuildingService.place(buildingType, marker.Position.X, marker.Position.Z, rotation)
end

---------------------------------------------------------------------------------------------------
-- doors
---------------------------------------------------------------------------------------------------

local function setupDoor(door: Instance)
	if not door:IsA("BasePart") then
		return
	end
	local closed = door.CFrame
	local size = door.Size
	local alongX = size.X >= size.Z
	local half = (if alongX then size.X else size.Z) / 2
	local toHinge = if alongX then CFrame.new(-half, 0, 0) else CFrame.new(0, 0, -half)
	local hinge = closed * toHinge
	local opened = hinge * CFrame.Angles(0, math.rad(95), 0) * toHinge:Inverse()

	local isOpen = door:GetAttribute("StartOpen") == true
	local busy = false
	local p = prompt(door, if isOpen then "Close" else "Open", "Door", 0)
	door.CFrame = if isOpen then opened else closed

	p.Triggered:Connect(function()
		if busy then
			return
		end
		busy = true
		isOpen = not isOpen
		p.ActionText = if isOpen then "Close" else "Open"
		WorldSound.play(if isOpen then "Door_Open" else "Door_Close", door, 0.7, 60)
		TweenService:Create(door, TweenInfo.new(DOOR_TIME, Enum.EasingStyle.Quad), {
			CFrame = if isOpen then opened else closed,
		}):Play()
		task.delay(DOOR_TIME, function()
			busy = false
		end)
	end)
end

---------------------------------------------------------------------------------------------------
-- fuel pumps
---------------------------------------------------------------------------------------------------

local function pumpLabel(state: { fuel: number, max: number, prompt: ProximityPrompt })
	state.prompt.ObjectText = string.format("Fuel Pump (%d L left)", math.floor(state.fuel))
end

local function fillCans(player: Player, pump: BasePart)
	local state = pumps[pump]
	if not state then
		return
	end
	local notice = Remotes.event("MenuSync")
	local capacity = (Items.get("JerryCan") :: any).fuelCapacity or 20
	local filled, anyCan = 0, false
	for _, item in InventoryService.items(player) do
		if item.id == "JerryCan" then
			anyCan = true
			local room = capacity - (item.fuel or 0)
			local amount = math.min(room, state.fuel)
			if amount > 0 then
				item.fuel = (item.fuel or 0) + amount
				state.fuel -= amount
				filled += amount
			end
		end
	end
	if not anyCan then
		notice:FireClient(player, "Notice", "You need a Jerry Can")
	elseif filled > 0 then
		InventoryService.changed(player)
		notice:FireClient(player, "Notice", string.format("Filled %d L", math.floor(filled)))
	elseif state.fuel < 1 then
		notice:FireClient(player, "Notice", "This pump is dry. Try again later.")
	else
		notice:FireClient(player, "Notice", "Your Jerry Cans are already full")
	end
	pumpLabel(state)
end

local function setupPump(pump: Instance)
	if not pump:IsA("BasePart") or pumps[pump] then
		return
	end
	local max = rng:NextNumber(PUMP_MIN, PUMP_MAX)
	local state = { fuel = max, max = max, prompt = prompt(pump, "Fill Jerry Cans", "Fuel Pump", 1.5) }
	pumps[pump] = state
	pumpLabel(state)
	state.prompt.Triggered:Connect(function(player)
		fillCans(player, pump)
	end)
	pump.Destroying:Connect(function()
		pumps[pump] = nil
	end)
end

---------------------------------------------------------------------------------------------------

function BuildingService.init()
	folder = Instance.new("Folder")
	folder.Name = "Buildings"
	folder.Parent = Workspace
end

function BuildingService.start()
	-- doors / pumps first, so buildings placed below get them through the tag signals
	for _, door in CollectionService:GetTagged("Door") do
		setupDoor(door)
	end
	CollectionService:GetInstanceAddedSignal("Door"):Connect(setupDoor)
	for _, pump in CollectionService:GetTagged("FuelPump") do
		setupPump(pump)
	end
	CollectionService:GetInstanceAddedSignal("FuelPump"):Connect(setupPump)

	for _, marker in CollectionService:GetTagged("BuildingSpawn") do
		task.spawn(placeAtMarker, marker)
	end
	CollectionService:GetInstanceAddedSignal("BuildingSpawn"):Connect(placeAtMarker)

	if
		RunService:IsStudio()
		and GameConfig.Dev.SpawnTestTownInStudio
		and not Workspace:GetAttribute("IslandMap")
	then
		for _, entry in TEST_TOWN do
			BuildingService.place(entry[1], entry[2], entry[3])
		end
	end

	-- pumps slowly get fuel back
	task.spawn(function()
		while true do
			task.wait(60)
			for _, state in pumps do
				if state.fuel < state.max then
					state.fuel = math.min(state.max, state.fuel + PUMP_REFILL_PER_MINUTE)
					pumpLabel(state)
				end
			end
		end
	end)
end

return BuildingService
