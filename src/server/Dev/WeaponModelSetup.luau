--[[
	WeaponModelSetup  (run in Studio edit mode, NOT during play)
	Turns the imported Forma gun models (assets/forma/*.glb) into ready-to-use weapon Tools in
	ReplicatedStorage > WeaponModels, which WeaponFactory (and the inventory icons) then use instead of
	the part-built models.

	Steps (see docs/08-GUN-MODELS.md):
	  1. Import Pistol.glb, Rifle.glb, Shotgun.glb, Crossbow.glb (Home > Import 3D). Each arrives in
	     Workspace as a Model named after the file.
	  2. Command Bar:  require(game.ServerScriptService.Server.Dev.WeaponModelSetup).setup()
	  3. File > Save.

	For each model it: scales it to the right length, colours every part with a real Roblox material,
	puts an invisible Handle where the hand holds it (marker "GripPoint") facing along the barrel,
	adds the "Muzzle" attachment at the barrel tip (marker "MuzzlePoint"), and moves it into a Tool.
]]

local Workspace = game:GetService("Workspace")

local M = Enum.Material

type Look = { color: Color3, material: Enum.Material }

local LOOKS: { [string]: Look } = {
	steel = { color = Color3.fromRGB(44, 45, 48), material = M.Metal },
	metal = { color = Color3.fromRGB(32, 32, 35), material = M.Metal },
	polymer = { color = Color3.fromRGB(22, 22, 23), material = M.Plastic },
	furniture = { color = Color3.fromRGB(58, 60, 48), material = M.Plastic },
	wood = { color = Color3.fromRGB(94, 60, 36), material = M.Wood },
	rubber = { color = Color3.fromRGB(14, 14, 14), material = M.Plastic },
	brass = { color = Color3.fromRGB(190, 152, 82), material = M.Metal },
	lens = { color = Color3.fromRGB(110, 30, 30), material = M.Glass },
	limb = { color = Color3.fromRGB(48, 52, 40), material = M.Plastic },
	string = { color = Color3.fromRGB(200, 196, 182), material = M.Fabric },
	fletch = { color = Color3.fromRGB(130, 28, 22), material = M.Fabric },
	tan = { color = Color3.fromRGB(140, 120, 86), material = M.Plastic },
	chrome = { color = Color3.fromRGB(150, 150, 152), material = M.Metal },
}

-- target length in studs + which look each part (named in the .forma script) gets
local WEAPONS: { [string]: { length: number, parts: { [string]: string } } } = {
	Pistol = {
		length = 1.3,
		parts = {
			slide = "steel",
			barrel = "metal",
			frontsight = "metal",
			rearsight = "metal",
			frame = "polymer",
			guard = "polymer",
			trigger = "metal",
			grip = "polymer",
			magplate = "metal",
		},
	},
	Rifle = {
		length = 3.6,
		parts = {
			upper = "metal",
			lower = "metal",
			handguard = "furniture",
			rail = "metal",
			barrel = "steel",
			brake = "steel",
			gasblock = "steel",
			optic = "metal",
			lens = "lens",
			magazine = "furniture",
			pistolgrip = "polymer",
			guard = "polymer",
			trigger = "metal",
			buffer = "metal",
			stock = "polymer",
			buttpad = "rubber",
		},
	},
	Shotgun = {
		length = 3.7,
		parts = {
			receiver = "steel",
			barrel = "steel",
			bead = "brass",
			tube = "steel",
			cap = "metal",
			pump = "wood",
			guard = "steel",
			trigger = "steel",
			wrist = "wood",
			stock = "wood",
			buttpad = "rubber",
		},
	},
	M1911 = {
		length = 1.3,
		parts = {
			slide = "steel",
			barrel = "metal",
			frame = "steel",
			guard = "steel",
			grip = "wood",
			hammer = "metal",
		},
	},
	HandCannon = {
		length = 1.5,
		parts = {
			slide = "chrome",
			barreltop = "chrome",
			frame = "steel",
			guard = "steel",
			grip = "polymer",
		},
	},
	Revolver = {
		length = 1.35,
		parts = {
			barrel = "steel",
			drum = "steel",
			frame = "steel",
			guard = "steel",
			grip = "wood",
			hammer = "metal",
		},
	},
	SMG = {
		length = 2.4,
		parts = {
			receiver = "metal",
			handguard = "polymer",
			barrel = "steel",
			magazine = "metal",
			grip = "polymer",
			guard = "polymer",
			stock = "metal",
			sight = "metal",
		},
	},
	AssaultRifle = {
		length = 3.5,
		parts = {
			receiver = "metal",
			carryhandle = "metal",
			handguard = "polymer",
			barrel = "steel",
			frontsight = "metal",
			magazine = "metal",
			grip = "polymer",
			stock = "polymer",
		},
	},
	BattleRifle = {
		length = 3.4,
		parts = {
			upper = "tan",
			rail = "metal",
			lower = "tan",
			barrel = "steel",
			magazine = "metal",
			grip = "polymer",
			stock = "tan",
			optic = "metal",
		},
	},
	HuntingRifle = {
		length = 3.9,
		parts = {
			stock = "wood",
			action = "steel",
			barrel = "steel",
			bolt = "steel",
			scope = "metal",
			guard = "steel",
		},
	},
	AntiMateriel = {
		length = 4.8,
		parts = {
			receiver = "metal",
			barrel = "steel",
			brake = "metal",
			rail = "metal",
			scope = "metal",
			magazine = "metal",
			grip = "polymer",
			stock = "polymer",
			bipod = "metal",
		},
	},
	CombatShotgun = {
		length = 3.6,
		parts = {
			receiver = "metal",
			barrel = "steel",
			shield = "metal",
			tube = "steel",
			pump = "polymer",
			grip = "polymer",
			stock = "metal",
		},
	},
	DoubleBarrel = {
		length = 3.7,
		parts = {
			barrels = "steel",
			rib = "steel",
			receiver = "steel",
			forend = "wood",
			stock = "wood",
			guard = "steel",
		},
	},
	BullpupRifle = {
		length = 3.0,
		parts = {
			body = "furniture",
			barrel = "steel",
			optic = "metal",
			grip = "polymer",
			foregrip = "polymer",
			magazine = "metal",
			buttpad = "rubber",
		},
	},
	BullpupCarbine = {
		length = 3.0,
		parts = {
			body = "polymer",
			carryhandle = "polymer",
			barrel = "steel",
			grip = "polymer",
			magazine = "metal",
			bipod = "metal",
			buttpad = "rubber",
		},
	},
	Rifle20mm = {
		length = 6.2,
		parts = {
			receiver = "metal",
			barrel = "steel",
			brake = "metal",
			scope = "metal",
			magazine = "metal",
			grip = "polymer",
			stock = "polymer",
			bipod = "metal",
			cheek = "polymer",
		},
	},
	Crossbow = {
		length = 2.5,
		parts = {
			rail = "polymer",
			riser = "polymer",
			stirrup = "metal",
			limbL = "limb",
			limbR = "limb",
			camL = "metal",
			camR = "metal",
			string = "string",
			bolt = "metal",
			fletch = "fletch",
			scope = "metal",
			grip = "polymer",
			guard = "polymer",
			stock = "polymer",
		},
	},
}

local WeaponModelSetup = {}

local function convert(weaponId: string, model: Model): boolean
	local spec = WEAPONS[weaponId]

	-- 1. right size (also fixes any unit mix-up during import)
	local size = model:GetExtentsSize()
	local current = math.max(size.X, size.Z)
	if current > 0 then
		model:ScaleTo(model:GetScale() * spec.length / current)
	end

	local grip = model:FindFirstChild("GripPoint", true)
	local muzzle = model:FindFirstChild("MuzzlePoint", true)
	if not (grip and grip:IsA("BasePart") and muzzle and muzzle:IsA("BasePart")) then
		warn(
			`[WeaponModelSetup] {weaponId}: GripPoint / MuzzlePoint not found. Import the .glb from assets/forma.`
		)
		return false
	end

	-- 2. the Handle: invisible, at the grip, its front (-Z) pointing along the barrel
	local gripPosition, muzzlePosition = grip.Position, muzzle.Position
	local forward = Vector3.new(muzzlePosition.X - gripPosition.X, 0, muzzlePosition.Z - gripPosition.Z)
	forward = if forward.Magnitude > 0.01 then forward.Unit else Vector3.new(0, 0, -1)

	local tool = Instance.new("Tool")
	tool.Name = weaponId
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CFrame = CFrame.lookAt(gripPosition, gripPosition + forward)
	handle.Parent = tool

	local attachment = Instance.new("Attachment")
	attachment.Name = "Muzzle"
	attachment.Parent = handle
	attachment.WorldPosition = muzzlePosition

	-- 3. move every visible part into the tool with its material
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item ~= grip and item ~= muzzle then
			local look = LOOKS[spec.parts[item.Name] or ""] or LOOKS.metal
			item.Color = look.color
			item.Material = look.material
			item.Anchored = false
			item.CanCollide = false
			-- textures from the import would fight the colours above
			for _, child in item:GetChildren() do
				if child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
			item.Parent = tool
		end
	end
	model:Destroy()

	-- ReplicatedStorage so the inventory icons can show the real model too
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("WeaponModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "WeaponModels"
		folder.Parent = game:GetService("ReplicatedStorage")
	end
	local old = folder:FindFirstChild(weaponId)
	if old then
		old:Destroy()
	end
	tool.Parent = folder
	print(`[WeaponModelSetup] {weaponId}: ready ({#tool:GetChildren() - 1} parts, {spec.length} studs long)`)
	return true
end

function WeaponModelSetup.setup()
	local done = 0
	for weaponId in WEAPONS do
		local model = Workspace:FindFirstChild(weaponId)
		if model and model:IsA("Model") then
			if convert(weaponId, model) then
				done += 1
			end
		else
			print(
				`[WeaponModelSetup] {weaponId}: no model named "{weaponId}" in Workspace (not imported yet?)`
			)
		end
	end
	pcall(function()
		game:GetService("ChangeHistoryService"):SetWaypoint("Weapon models set up")
	end)
	print(`[WeaponModelSetup] done: {done} weapon(s) in ReplicatedStorage > WeaponModels. Now File > Save.`)
end

return WeaponModelSetup
