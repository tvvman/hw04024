--[[
	ItemModelBuilder
	Turns a model from Config/ItemModels (data) into real parts. Used by the server for the guns in
	your hands and by the client for the 3D pictures on inventory tiles.
	  build(id)  -> Model with a small invisible "Handle" at the model origin (all parts welded to it),
	                or nil when there is no model for that item
]]

local ItemModels = require(script.Parent.Parent.Config.ItemModels)

local ItemModelBuilder = {}

local rad = math.rad

function ItemModelBuilder.has(id: string): boolean
	return ItemModels[id] ~= nil or ItemModelBuilder.hasImported(id)
end

function ItemModelBuilder.data(id: string): ItemModels.Model?
	return ItemModels[id]
end

-- A real (mesh) model the owner imported: ReplicatedStorage > WeaponModels > <item id> (a Tool or a
-- Model with a part named "Handle"). Scripts inside are removed. Used before the part-built one, so
-- icons, the ground and your hands all show the realistic model (docs/16-REALISTIC-WEAPONS.md).
local function imported(id: string): Model?
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("WeaponModels")
	local source = folder and folder:FindFirstChild(id)
	if not (source and (source:IsA("Tool") or source:IsA("Model")) and source:FindFirstChild("Handle")) then
		return nil
	end
	local copy = source:Clone() -- clone it whole so its parts stay together
	local model = Instance.new("Model")
	model.Name = id
	for _, child in copy:GetChildren() do
		if child:IsA("BasePart") or child:IsA("Model") or child:IsA("Folder") then
			child.Parent = model
		end
	end
	copy:Destroy()
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("JointInstance") or item:IsA("WeldConstraint") then
			item:Destroy() -- never run a model's code; re-weld below
		end
	end
	local handle = model:FindFirstChild("Handle") :: BasePart?
	if not handle then
		model:Destroy()
		return nil
	end
	-- put the Handle at the origin like the part-built models
	local offset = handle.CFrame:Inverse()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = offset * part.CFrame
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = part
			weld.Parent = part
		end
	end
	model.PrimaryPart = handle
	return model
end

function ItemModelBuilder.hasImported(id: string): boolean
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("WeaponModels")
	return folder ~= nil and folder:FindFirstChild(id) ~= nil
end

function ItemModelBuilder.build(id: string): Model?
	local real = imported(id)
	if real then
		return real
	end
	local data = ItemModels[id]
	if not data then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = id
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CFrame = CFrame.new()
	handle.Parent = model
	for _, spec in data.parts do
		local name, shape, size, pos, rot, color, material = table.unpack(spec)
		local part = Instance.new("Part")
		part.Name = name
		part.Color = Color3.fromRGB(color[1], color[2], color[3])
		part.Material = (Enum.Material :: any)[material] or Enum.Material.SmoothPlastic
		if material == "Glass" then
			part.Transparency = 0.4
		end
		local place = CFrame.new(pos[1], pos[2], pos[3])
			* CFrame.Angles(rad(rot[1]), rad(rot[2]), rad(rot[3]))
		if shape == "C" then
			-- Roblox cylinders are round around X; the data's cylinders run along Z
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(size[3], size[1], size[2])
			part.CFrame = place * CFrame.Angles(0, rad(90), 0)
		elseif shape == "S" then
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.new(size[1], size[1], size[1])
			part.CFrame = place
		else
			part.Size = Vector3.new(size[1], size[2], size[3])
			part.CFrame = place
		end
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end
	model.PrimaryPart = handle
	return model
end

return ItemModelBuilder
