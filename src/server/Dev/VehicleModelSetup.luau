--[[
	VehicleModelSetup  (run in Studio edit mode, NOT during play)
	Turns the imported Forma vehicle models (assets/forma/Sedan.glb, Motorcycle.glb) into models in
	ServerStorage > VehicleModels. VehicleFactory then puts them on every Sedan / Motorcycle instead of
	the blocky parts (the physics stay the same: the blocky parts become invisible collision).

	Steps (docs/09-VEHICLES.md):
	  1. Home > Import 3D: import Sedan.glb and Motorcycle.glb (from assets/forma). Each arrives in
	     Workspace as a Model named after the file.
	  2. Command Bar:  require(game.ServerScriptService.Server.Dev.VehicleModelSetup).setup()
	  3. File > Save.
]]

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local M = Enum.Material

-- the length (studs, front bumper to back) each model must have in the game
local LENGTHS = { Sedan = 11.96, Motorcycle = 6.0 }

-- Roblox material per part name from the .forma scripts (colours come from the import)
local MATERIALS: { [string]: Enum.Material } = {
	body = M.SmoothPlastic,
	roof = M.SmoothPlastic,
	pillars = M.SmoothPlastic,
	cabin = M.Glass,
	bumpers = M.Metal,
	grille = M.Metal,
	headlights = M.Glass,
	taillights = M.Glass,
	mirrors = M.Metal,
	handles = M.Metal,
	tyres = M.Rubber,
	rims = M.Metal,
	hubs = M.Metal,
	spokes = M.Metal,
	frame = M.Metal,
	fork = M.Metal,
	handlebar = M.Metal,
	grips = M.Rubber,
	engine = M.Metal,
	tank = M.SmoothPlastic,
	seat = M.Leather,
	fenders = M.SmoothPlastic,
	exhaust = M.CorrodedMetal,
	headlight = M.Glass,
}

local VehicleModelSetup = {}

local function convert(vehicleId: string, model: Model): boolean
	local size = model:GetExtentsSize()
	local current = math.max(size.X, size.Z)
	if current > 0 then
		model:ScaleTo(model:GetScale() * LENGTHS[vehicleId] / current)
	end

	local chassisPoint = model:FindFirstChild("ChassisPoint", true)
	local frontPoint = model:FindFirstChild("FrontPoint", true)
	if not (chassisPoint and chassisPoint:IsA("BasePart") and frontPoint and frontPoint:IsA("BasePart")) then
		warn(
			`[VehicleModelSetup] {vehicleId}: ChassisPoint / FrontPoint not found. Import the .glb from assets/forma.`
		)
		return false
	end

	-- invisible root at the chassis centre, its front (-Z) towards FrontPoint
	local forward = frontPoint.Position - chassisPoint.Position
	forward = Vector3.new(forward.X, 0, forward.Z).Unit
	local result = Instance.new("Model")
	result.Name = vehicleId
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.CanCollide = false
	root.Anchored = true
	root.CFrame = CFrame.lookAt(chassisPoint.Position, chassisPoint.Position + forward)
	root.Parent = result
	result.PrimaryPart = root

	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item ~= chassisPoint and item ~= frontPoint then
			item.Material = MATERIALS[item.Name] or M.Metal
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.Massless = true
			for _, child in item:GetChildren() do
				if child:IsA("SurfaceAppearance") then
					child:Destroy() -- keep the plain colours + Roblox materials
				end
			end
			item.Parent = result
		end
	end
	model:Destroy()

	local folder = ServerStorage:FindFirstChild("VehicleModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "VehicleModels"
		folder.Parent = ServerStorage
	end
	local old = folder:FindFirstChild(vehicleId)
	if old then
		old:Destroy()
	end
	result.Parent = folder
	print(`[VehicleModelSetup] {vehicleId}: ready ({#result:GetChildren() - 1} parts)`)
	return true
end

function VehicleModelSetup.setup()
	local done = 0
	for vehicleId in LENGTHS do
		local model = Workspace:FindFirstChild(vehicleId)
		if model and model:IsA("Model") then
			if convert(vehicleId, model) then
				done += 1
			end
		else
			warn(
				`[VehicleModelSetup] {vehicleId}: no model named "{vehicleId}" in Workspace (not imported yet?)`
			)
		end
	end
	print(`[VehicleModelSetup] done: {done} vehicle(s) in ServerStorage > VehicleModels. Now File > Save.`)
end

return VehicleModelSetup
