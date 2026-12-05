--[[
	ClothingService
	Dresses every character from the outfit its player chose on the Clothes tab (Shared/Config/Clothing).
	Nobody wears their Roblox avatar (StarterPlayer.LoadCharacterAppearance = false): the plain body is
	coloured part by part (skin, sleeves, pants, boots, gloves) and the rest (hair, hats, vests, packs,
	masks, hoods) are small parts welded to the body. Outfits are saved with the profile (every server).
	The client only sends "I want this outfit"; the server cleans every number before using it.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local Clothing = require(Shared.Config.Clothing)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local ProfileService = require(Server.Services.ProfileService)
local InventoryService = require(Server.Services.InventoryService)

local SAVE_DELAY = 4

local ClothingService = {}

local pending: { [Player]: boolean } = {}

local function pick(outfit: any, slotId: string): (string, Color3)
	local slot = Clothing.slot(slotId) :: Clothing.Slot
	local entry = outfit[slotId]
	return slot.styles[entry[1]], slot.colors[entry[2]]
end

local function accessory(
	folder: Folder,
	body: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.Fabric
	p.CanCollide = false
	p.CanQuery = false -- bullets hit the body, not the clothes
	p.CanTouch = false
	p.Massless = true
	p.CFrame = body.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = p
	weld.Parent = p
	p.Parent = folder
	return p
end

local function dress(character: Model, outfit: any)
	local function part(name: string): BasePart?
		local found = character:FindFirstChild(name)
		return if found and found:IsA("BasePart") then found else nil
	end
	local head, upper, lower = part("Head"), part("UpperTorso"), part("LowerTorso")
	if not (head and upper and lower) then
		return -- not an R15 body
	end
	for _, child in character:GetChildren() do
		if
			child:IsA("BodyColors")
			or child:IsA("Shirt")
			or child:IsA("Pants")
			or child:IsA("ShirtGraphic")
			or child:IsA("Accessory")
		then
			child:Destroy()
		end
	end
	local old = character:FindFirstChild("Outfit")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Outfit"
	folder.Parent = character
	local face = head:FindFirstChild("face")
	if face then
		face:Destroy()
	end

	local _, skin = pick(outfit, "Skin")

	-- body build (Roblox rescales the R15 body from these values)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local buildStyle = pick(outfit, "Build")
	local BUILDS = {
		Average = { 1, 1, 1 },
		Slim = { 1, 0.85, 0.85 },
		Heavy = { 1, 1.2, 1.15 },
		Tall = { 1.1, 0.95, 0.95 },
		Short = { 0.9, 1, 1 },
	}
	local scales = BUILDS[buildStyle] or BUILDS.Average
	if humanoid then
		for index, name in { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale" } do
			local value = humanoid:FindFirstChild(name)
			if not value then
				value = Instance.new("NumberValue")
				value.Name = name
				value.Parent = humanoid
			end
			(value :: NumberValue).Value = scales[index]
		end
		task.wait() -- let the body resize before parts are placed on it
	end
	local topStyle, topColor = pick(outfit, "Top")
	local pantsStyle, pantsColor = pick(outfit, "Pants")
	local shoeStyle, shoeColor = pick(outfit, "Shoes")
	local gloveStyle, gloveColor = pick(outfit, "Gloves")

	local function color(names: { string }, c: Color3, material: Enum.Material?)
		for _, name in names do
			local p = part(name)
			if p then
				p.Color = c
				p.Material = material or Enum.Material.Fabric
			end
		end
	end
	color({ "Head" }, skin, Enum.Material.SmoothPlastic)
	color({ "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" }, topColor)
	local longSleeves = topStyle ~= "T-Shirt"
	color(
		{ "LeftLowerArm", "RightLowerArm" },
		if longSleeves then topColor else skin,
		if longSleeves then nil else Enum.Material.SmoothPlastic
	)
	color(
		{ "LeftHand", "RightHand" },
		if gloveStyle == "Gloves" then gloveColor else skin,
		if gloveStyle == "Gloves" then Enum.Material.Leather else Enum.Material.SmoothPlastic
	)
	color({ "LowerTorso" }, pantsColor)
	color(
		{ "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" },
		pantsColor,
		if pantsStyle == "Jeans" then Enum.Material.Fabric else Enum.Material.Fabric
	)
	color(
		{ "LeftFoot", "RightFoot" },
		shoeColor,
		if shoeStyle == "Boots" then Enum.Material.Leather else Enum.Material.Fabric
	)

	-- simple eyes so the plain head isn't blank
	local eyes = Instance.new("Decal")
	eyes.Name = "face"
	eyes.Texture = "rbxasset://textures/face.png"
	eyes.Face = Enum.NormalId.Front
	eyes.Parent = head

	local hs = head.Size
	local ts = upper.Size

	-- face: eyebrows, facial hair, scars
	local browStyle, browColor = pick(outfit, "Brows")
	local browHeight = if browStyle == "Thick" then 0.1 elseif browStyle == "Thin" then 0.04 else 0.07
	for _, x in { -0.22, 0.22 } do
		accessory(
			folder,
			head,
			"Brow",
			Vector3.new(0.3, browHeight, 0.04),
			CFrame.new(x, hs.Y * 0.22, -hs.Z / 2 - 0.02),
			browColor,
			Enum.Material.SmoothPlastic
		)
	end
	local beardStyle, beardColor = pick(outfit, "Beard")
	if beardStyle == "Stubble" then
		local stubble = accessory(
			folder,
			head,
			"Stubble",
			Vector3.new(hs.X * 0.9, hs.Y * 0.35, 0.04),
			CFrame.new(0, -hs.Y * 0.3, -hs.Z / 2 - 0.01),
			beardColor,
			Enum.Material.SmoothPlastic
		)
		stubble.Transparency = 0.55
	elseif beardStyle == "Full Beard" then
		accessory(
			folder,
			head,
			"Beard",
			Vector3.new(hs.X * 0.95, hs.Y * 0.45, 0.25),
			CFrame.new(0, -hs.Y * 0.32, -hs.Z / 2 + 0.05),
			beardColor,
			Enum.Material.SmoothPlastic
		)
	elseif beardStyle == "Mustache" then
		accessory(
			folder,
			head,
			"Mustache",
			Vector3.new(0.5, 0.08, 0.06),
			CFrame.new(0, -hs.Y * 0.14, -hs.Z / 2 - 0.03),
			beardColor,
			Enum.Material.SmoothPlastic
		)
	elseif beardStyle == "Long Beard" then
		accessory(
			folder,
			head,
			"Beard",
			Vector3.new(hs.X * 0.95, hs.Y * 0.8, 0.3),
			CFrame.new(0, -hs.Y * 0.5, -hs.Z / 2 + 0.05),
			beardColor,
			Enum.Material.SmoothPlastic
		)
	elseif beardStyle == "Chin Strap" then
		accessory(
			folder,
			head,
			"ChinStrap",
			Vector3.new(hs.X * 0.95, 0.12, hs.Z * 0.7),
			CFrame.new(0, -hs.Y * 0.48, -hs.Z * 0.1),
			beardColor,
			Enum.Material.SmoothPlastic
		)
	elseif beardStyle == "Goatee" then
		accessory(
			folder,
			head,
			"Goatee",
			Vector3.new(0.26, 0.28, 0.1),
			CFrame.new(0, -hs.Y * 0.4, -hs.Z / 2 - 0.02),
			beardColor,
			Enum.Material.SmoothPlastic
		)
		accessory(
			folder,
			head,
			"Mustache",
			Vector3.new(0.45, 0.07, 0.06),
			CFrame.new(0, -hs.Y * 0.14, -hs.Z / 2 - 0.03),
			beardColor,
			Enum.Material.SmoothPlastic
		)
	end
	local scarStyle, scarColor = pick(outfit, "Scar")
	if scarStyle == "Cheek" then
		accessory(
			folder,
			head,
			"Scar",
			Vector3.new(0.05, 0.3, 0.03),
			CFrame.new(0.28, -hs.Y * 0.05, -hs.Z / 2 - 0.01) * CFrame.Angles(0, 0, math.rad(25)),
			scarColor,
			Enum.Material.SmoothPlastic
		)
	elseif scarStyle == "Eye" then
		accessory(
			folder,
			head,
			"Scar",
			Vector3.new(0.05, 0.45, 0.03),
			CFrame.new(-0.22, hs.Y * 0.12, -hs.Z / 2 - 0.025) * CFrame.Angles(0, 0, math.rad(-10)),
			scarColor,
			Enum.Material.SmoothPlastic
		)
	end

	-- pants details
	if pantsStyle == "Cargo Pants" then
		for _, name in { "LeftUpperLeg", "RightUpperLeg" } do
			local leg = part(name)
			if leg then
				local side = if name == "LeftUpperLeg" then -1 else 1
				accessory(
					folder,
					leg,
					"CargoPocket",
					Vector3.new(0.12, 0.5, 0.45),
					CFrame.new(side * (leg.Size.X / 2 + 0.05), -0.1, 0),
					pantsColor:Lerp(Color3.new(0, 0, 0), 0.15)
				)
			end
		end
	elseif pantsStyle == "Work Pants" then
		accessory(
			folder,
			lower,
			"Belt",
			Vector3.new(lower.Size.X + 0.06, 0.14, lower.Size.Z + 0.06),
			CFrame.new(0, lower.Size.Y / 2 - 0.08, 0),
			Color3.fromRGB(46, 34, 26),
			Enum.Material.Leather
		)
	end

	-- top details
	if topStyle == "Hoodie" then
		accessory(
			folder,
			upper,
			"Hood",
			Vector3.new(ts.X * 0.7, 0.35, 0.5),
			CFrame.new(0, ts.Y / 2 + 0.05, ts.Z / 2 + 0.15),
			topColor:Lerp(Color3.new(0, 0, 0), 0.1)
		)
		accessory(
			folder,
			upper,
			"Pocket",
			Vector3.new(ts.X * 0.55, 0.35, 0.06),
			CFrame.new(0, -ts.Y / 2 + 0.3, -ts.Z / 2 - 0.03),
			topColor:Lerp(Color3.new(0, 0, 0), 0.12)
		)
	elseif topStyle == "Jacket" or topStyle == "Field Coat" then
		accessory(
			folder,
			upper,
			"Collar",
			Vector3.new(ts.X * 0.75, 0.25, ts.Z + 0.1),
			CFrame.new(0, ts.Y / 2 + 0.05, 0),
			topColor:Lerp(Color3.new(0, 0, 0), 0.15)
		)
		accessory(
			folder,
			upper,
			"Zip",
			Vector3.new(0.06, ts.Y, 0.06),
			CFrame.new(0, 0, -ts.Z / 2 - 0.03),
			Color3.fromRGB(30, 30, 30),
			Enum.Material.Metal
		)
		if topStyle == "Field Coat" then
			accessory(
				folder,
				lower,
				"CoatTail",
				Vector3.new(lower.Size.X + 0.12, 0.9, lower.Size.Z + 0.12),
				CFrame.new(0, -0.35, 0),
				topColor
			)
		end
	end

	-- small clothing details everyone has (owner: "better models on everything")
	local darkTop = topColor:Lerp(Color3.new(0, 0, 0), 0.25)
	if topStyle ~= "Hoodie" then
		accessory(
			folder,
			upper,
			"Collar",
			Vector3.new(ts.X * 0.5, 0.14, ts.Z + 0.05),
			CFrame.new(0, ts.Y / 2 - 0.04, 0),
			darkTop
		)
	end
	if topStyle == "Long Sleeve" or topStyle == "Jacket" or topStyle == "Field Coat" then
		for k = 1, 4 do
			accessory(
				folder,
				upper,
				"Button",
				Vector3.new(0.07, 0.07, 0.04),
				CFrame.new(0, ts.Y / 2 - 0.25 - k * 0.3, -ts.Z / 2 - 0.03),
				Color3.fromRGB(190, 186, 170),
				Enum.Material.SmoothPlastic
			)
		end
		for _, side in { "Left", "Right" } do
			local arm = part(side .. "LowerArm")
			if arm then
				accessory(
					folder,
					arm,
					"Cuff",
					Vector3.new(arm.Size.X + 0.04, 0.16, arm.Size.Z + 0.04),
					CFrame.new(0, -arm.Size.Y / 2 + 0.1, 0),
					darkTop
				)
			end
		end
	elseif topStyle == "T-Shirt" then
		for _, side in { "Left", "Right" } do
			local arm = part(side .. "UpperArm")
			if arm then
				accessory(
					folder,
					arm,
					"SleeveHem",
					Vector3.new(arm.Size.X + 0.04, 0.1, arm.Size.Z + 0.04),
					CFrame.new(0, -arm.Size.Y / 2 + 0.06, 0),
					darkTop
				)
			end
		end
	end
	if lower then
		local ls = lower.Size
		accessory(
			folder,
			lower,
			"Belt",
			Vector3.new(ls.X + 0.04, 0.16, ls.Z + 0.04),
			CFrame.new(0, ls.Y / 2 - 0.1, 0),
			Color3.fromRGB(42, 32, 24),
			Enum.Material.Leather
		)
		accessory(
			folder,
			lower,
			"Buckle",
			Vector3.new(0.2, 0.14, 0.05),
			CFrame.new(0, ls.Y / 2 - 0.1, -ls.Z / 2 - 0.03),
			Color3.fromRGB(150, 140, 100),
			Enum.Material.Metal
		)
		for _, x in { -0.3, 0.3 } do
			accessory(
				folder,
				lower,
				"BackPocket",
				Vector3.new(0.45, 0.4, 0.04),
				CFrame.new(x, -0.05, ls.Z / 2 + 0.02),
				pantsColor:Lerp(Color3.new(0, 0, 0), 0.15)
			)
		end
	end
	for _, side in { "Left", "Right" } do
		local leg = part(side .. "UpperLeg")
		if leg then
			accessory(
				folder,
				leg,
				"Seam",
				Vector3.new(0.04, leg.Size.Y, 0.06),
				CFrame.new((if side == "Left" then -1 else 1) * (leg.Size.X / 2 + 0.01), 0, 0),
				pantsColor:Lerp(Color3.new(0, 0, 0), 0.2)
			)
		end
		local foot = part(side .. "Foot")
		if foot then
			local fs = foot.Size
			accessory(
				folder,
				foot,
				"Sole",
				Vector3.new(fs.X + 0.04, 0.1, fs.Z + 0.04),
				CFrame.new(0, -fs.Y / 2 + 0.04, 0),
				Color3.fromRGB(24, 22, 20),
				Enum.Material.Rubber
			)
			if shoeStyle == "Boots" then
				for k = 0, 2 do
					accessory(
						folder,
						foot,
						"Lace",
						Vector3.new(fs.X * 0.5, 0.03, 0.05),
						CFrame.new(0, fs.Y / 2 - 0.02, -fs.Z / 2 + 0.15 + k * 0.12),
						Color3.fromRGB(150, 130, 100)
					)
				end
			else
				accessory(
					folder,
					foot,
					"Stripe",
					Vector3.new(fs.X + 0.03, 0.08, fs.Z * 0.6),
					CFrame.new(0, -fs.Y / 2 + 0.16, 0),
					Color3.fromRGB(220, 220, 214),
					Enum.Material.SmoothPlastic
				)
			end
		end
	end
	if gloveStyle == "Gloves" then
		for _, side in { "Left", "Right" } do
			local hand = part(side .. "Hand")
			if hand then
				accessory(
					folder,
					hand,
					"Knuckles",
					Vector3.new(hand.Size.X + 0.04, 0.12, hand.Size.Z * 0.7),
					CFrame.new(0, -hand.Size.Y * 0.2, 0),
					gloveColor:Lerp(Color3.new(0, 0, 0), 0.3),
					Enum.Material.Leather
				)
			end
		end
	end

	-- hair
	local hairStyle, hairColor = pick(outfit, "Hair")
	local hatStyle, hatColor = pick(outfit, "Hat")
	local hairMaterial = Enum.Material.SmoothPlastic
	if hairStyle ~= "None" and hatStyle ~= "Helmet" then
		local thickness = if hairStyle == "Buzz"
			then 0.06
			elseif hairStyle == "Messy" or hairStyle == "Curly" then 0.34
			else 0.2
		if hairStyle == "Curly" then
			hairMaterial = Enum.Material.Fabric
		end
		accessory(
			folder,
			head,
			"Hair",
			Vector3.new(hs.X + 0.08, thickness, hs.Z + 0.08),
			CFrame.new(0, hs.Y / 2 + thickness / 2 - 0.02, 0.02),
			hairColor,
			hairMaterial
		)
		if hairStyle ~= "Buzz" then
			accessory(
				folder,
				head,
				"HairBack",
				Vector3.new(hs.X + 0.08, hs.Y * 0.6, 0.16),
				CFrame.new(0, hs.Y * 0.15, hs.Z / 2 + 0.06),
				hairColor,
				hairMaterial
			)
		end
		if hairStyle == "Long" then
			accessory(
				folder,
				head,
				"HairLong",
				Vector3.new(hs.X + 0.06, 0.9, 0.18),
				CFrame.new(0, -hs.Y * 0.45, hs.Z / 2 + 0.08),
				hairColor,
				hairMaterial
			)
		elseif hairStyle == "Bun" then
			accessory(
				folder,
				head,
				"Bun",
				Vector3.new(0.38, 0.38, 0.38),
				CFrame.new(0, hs.Y * 0.45, hs.Z / 2 + 0.1),
				hairColor,
				hairMaterial
			)
		elseif hairStyle == "Side Part" then
			accessory(
				folder,
				head,
				"Fringe",
				Vector3.new(hs.X * 0.6, 0.16, 0.14),
				CFrame.new(-hs.X * 0.18, hs.Y * 0.4, -hs.Z / 2 - 0.02) * CFrame.Angles(0, 0, math.rad(8)),
				hairColor,
				hairMaterial
			)
		elseif hairStyle == "Messy" or hairStyle == "Curly" then
			for _, side in { -1, 1 } do
				accessory(
					folder,
					head,
					"HairSide",
					Vector3.new(0.14, hs.Y * 0.5, hs.Z * 0.8),
					CFrame.new(side * (hs.X / 2 + 0.05), hs.Y * 0.2, 0.05),
					hairColor,
					hairMaterial
				)
			end
		elseif hairStyle == "Ponytail" then
			accessory(
				folder,
				head,
				"Ponytail",
				Vector3.new(0.25, 0.7, 0.25),
				CFrame.new(0, -0.1, hs.Z / 2 + 0.2) * CFrame.Angles(math.rad(-20), 0, 0),
				hairColor,
				hairMaterial
			)
		end
	end

	-- hats
	if hatStyle == "Cap" then
		accessory(
			folder,
			head,
			"Cap",
			Vector3.new(hs.X + 0.1, 0.35, hs.Z + 0.1),
			CFrame.new(0, hs.Y / 2 + 0.1, 0),
			hatColor
		)
		accessory(
			folder,
			head,
			"Brim",
			Vector3.new(hs.X * 0.85, 0.06, 0.5),
			CFrame.new(0, hs.Y / 2 - 0.02, -hs.Z / 2 - 0.22),
			hatColor
		)
	elseif hatStyle == "Beanie" then
		accessory(
			folder,
			head,
			"Beanie",
			Vector3.new(hs.X + 0.12, 0.5, hs.Z + 0.12),
			CFrame.new(0, hs.Y / 2 + 0.05, 0),
			hatColor
		)
	elseif hatStyle == "Boonie Hat" then
		accessory(
			folder,
			head,
			"Boonie",
			Vector3.new(hs.X + 0.06, 0.32, hs.Z + 0.06),
			CFrame.new(0, hs.Y / 2 + 0.1, 0),
			hatColor
		)
		accessory(
			folder,
			head,
			"BoonieBrim",
			Vector3.new(hs.X + 0.7, 0.05, hs.Z + 0.7),
			CFrame.new(0, hs.Y / 2 - 0.04, 0),
			hatColor
		)
	elseif hatStyle == "Helmet" then
		accessory(
			folder,
			head,
			"Helmet",
			Vector3.new(hs.X + 0.22, 0.6, hs.Z + 0.22),
			CFrame.new(0, hs.Y / 2 + 0.02, 0.02),
			hatColor,
			Enum.Material.SmoothPlastic
		)
		accessory(
			folder,
			head,
			"HelmetRim",
			Vector3.new(hs.X + 0.3, 0.12, hs.Z + 0.3),
			CFrame.new(0, hs.Y / 2 - 0.22, 0.02),
			hatColor,
			Enum.Material.SmoothPlastic
		)
	end

	-- face cover
	local faceStyle, faceColor = pick(outfit, "Face")
	if faceStyle == "Bandana" then
		accessory(
			folder,
			head,
			"Bandana",
			Vector3.new(hs.X + 0.06, hs.Y * 0.42, 0.1),
			CFrame.new(0, -hs.Y * 0.25, -hs.Z / 2 - 0.03),
			faceColor
		)
	elseif faceStyle == "Balaclava" then
		accessory(
			folder,
			head,
			"Balaclava",
			Vector3.new(hs.X + 0.05, hs.Y + 0.05, hs.Z + 0.05),
			CFrame.new(0, 0, 0),
			faceColor
		).Transparency =
			0
		accessory(
			folder,
			head,
			"EyeSlit",
			Vector3.new(hs.X * 0.7, 0.22, 0.04),
			CFrame.new(0, hs.Y * 0.1, -hs.Z / 2 - 0.04),
			skin,
			Enum.Material.SmoothPlastic
		)
	elseif faceStyle == "Gas Mask" then
		accessory(
			folder,
			head,
			"Mask",
			Vector3.new(hs.X * 0.8, hs.Y * 0.6, 0.25),
			CFrame.new(0, -hs.Y * 0.12, -hs.Z / 2 - 0.1),
			faceColor,
			Enum.Material.Rubber
		)
		for _, side in { -1, 1 } do
			accessory(
				folder,
				head,
				"Lens",
				Vector3.new(0.28, 0.28, 0.06),
				CFrame.new(side * 0.22, hs.Y * 0.1, -hs.Z / 2 - 0.2),
				Color3.fromRGB(30, 36, 40),
				Enum.Material.Glass
			)
		end
		accessory(
			folder,
			head,
			"Filter",
			Vector3.new(0.3, 0.3, 0.3),
			CFrame.new(0, -hs.Y * 0.3, -hs.Z / 2 - 0.32),
			Color3.fromRGB(40, 40, 40),
			Enum.Material.Metal
		)
	end

	-- vests
	local vestStyle, vestColor = pick(outfit, "Vest")
	if vestStyle == "Plate Carrier" then
		accessory(
			folder,
			upper,
			"FrontPlate",
			Vector3.new(ts.X * 0.9, ts.Y * 0.8, 0.3),
			CFrame.new(0, 0, -ts.Z / 2 - 0.12),
			vestColor
		)
		accessory(
			folder,
			upper,
			"BackPlate",
			Vector3.new(ts.X * 0.9, ts.Y * 0.8, 0.25),
			CFrame.new(0, 0, ts.Z / 2 + 0.1),
			vestColor
		)
		for _, x in { -0.4, 0, 0.4 } do
			accessory(
				folder,
				upper,
				"MagPouch",
				Vector3.new(0.3, 0.4, 0.2),
				CFrame.new(x, -0.2, -ts.Z / 2 - 0.35),
				vestColor:Lerp(Color3.new(0, 0, 0), 0.1)
			)
		end
	elseif vestStyle == "Hunting Vest" then
		accessory(
			folder,
			upper,
			"Vest",
			Vector3.new(ts.X + 0.1, ts.Y * 0.85, ts.Z + 0.1),
			CFrame.new(0, -0.05, 0),
			vestColor
		)
	elseif vestStyle == "Chest Rig" then
		accessory(
			folder,
			upper,
			"Rig",
			Vector3.new(ts.X * 0.85, ts.Y * 0.45, 0.3),
			CFrame.new(0, -ts.Y * 0.2, -ts.Z / 2 - 0.12),
			vestColor
		)
		for _, side in { -1, 1 } do
			accessory(
				folder,
				upper,
				"Strap",
				Vector3.new(0.18, ts.Y * 0.6, ts.Z + 0.08),
				CFrame.new(side * ts.X * 0.3, ts.Y * 0.2, 0),
				vestColor
			)
		end
	end

	-- backpacks
	local backStyle, backColor = pick(outfit, "Back")
	if backStyle == "Daypack" then
		accessory(
			folder,
			upper,
			"Pack",
			Vector3.new(ts.X * 0.8, ts.Y * 0.85, 0.55),
			CFrame.new(0, -0.05, ts.Z / 2 + 0.3),
			backColor
		)
	elseif backStyle == "Hiking Pack" then
		accessory(
			folder,
			upper,
			"Pack",
			Vector3.new(ts.X * 0.9, ts.Y * 1.3, 0.75),
			CFrame.new(0, 0.3, ts.Z / 2 + 0.4),
			backColor
		)
		accessory(
			folder,
			upper,
			"Bedroll",
			Vector3.new(ts.X * 1.05, 0.4, 0.4),
			CFrame.new(0, -ts.Y / 2 - 0.05, ts.Z / 2 + 0.45),
			backColor:Lerp(Color3.new(0, 0, 0), 0.25)
		)
	elseif backStyle == "Duffel" then
		accessory(
			folder,
			upper,
			"Duffel",
			Vector3.new(ts.X * 1.1, 0.6, 0.6),
			CFrame.new(0, -0.2, ts.Z / 2 + 0.35) * CFrame.Angles(0, 0, math.rad(20)),
			backColor
		)
	end
end

local wornBy: { [Player]: { [string]: { number } } } = {}

-- your body from the Character screen + the clothes & gear you wear (InventoryService)
local function outfitOf(player: Player): any
	return Clothing.compose(ProfileService.get(player).clothing, wornBy[player])
end

local function appearanceOf(player: Player): any
	return Clothing.clean(ProfileService.get(player).clothing)
end

local function onCharacter(player: Player, character: Model)
	character:WaitForChild("Humanoid", 10)
	character:WaitForChild("UpperTorso", 10)
	dress(character, outfitOf(player))
end

local function onChange(player: Player, outfit: any)
	local clean = Clothing.clean(outfit, (player:GetAttribute("ZombieKills") :: number?) or 0)
	local profile = ProfileService.get(player)
	profile.clothing = clean
	if player.Character then
		dress(player.Character, outfitOf(player))
	end
	if not pending[player] then
		pending[player] = true
		task.delay(SAVE_DELAY, function()
			pending[player] = nil
			local latest = ProfileService.get(player).clothing
			ProfileService.update(player.UserId, function(saved)
				saved.clothing = latest
			end)
		end)
	end
end

local function onPlayerAdded(player: Player)
	Remotes.event("MenuSync"):FireClient(player, "Clothing", appearanceOf(player))
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

function ClothingService.init()
	InventoryService.onWornChanged(function(player, worn)
		wornBy[player] = worn
		if player.Character and player.Character:FindFirstChild("UpperTorso") then
			dress(player.Character, outfitOf(player))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		wornBy[player] = nil
	end)
	Guard.connect(Remotes.event("ClothingChange"), {
		name = "ClothingChange",
		rate = 2,
		burst = 6,
		args = {
			function(value)
				return type(value) == "table"
			end,
		},
	}, onChange)
end

function ClothingService.start()
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
end

return ClothingService
