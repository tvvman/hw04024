--[[
	ItemIcon
	A small 3D picture of an item (from Config/ItemModels) inside a tile: a ViewportFrame with a
	copy of the part-built model, seen from its right side and a little from above.
	  ItemIcon.attach(parent, itemId) -> true when a picture was added (false: no model, use text)
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ItemModelBuilder = require(Shared.World.ItemModelBuilder)

local ItemIcon = {}

local FOV = 28
-- from the right side, a touch from above: guns read as a clean silhouette (like the reference)
local VIEW_DIRECTION = Vector3.new(1, 0.12, -0.05).Unit
local templates: { [string]: Model } = {}

local function template(id: string): Model?
	local cached = templates[id]
	if cached then
		return cached
	end
	local model = ItemModelBuilder.build(id)
	if model then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		templates[id] = model
	end
	return model
end

function ItemIcon.attach(parent: GuiObject, id: string): boolean
	local source = template(id)
	if not source then
		return false
	end
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Icon"
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.new(1, -4, 1, -4)
	viewport.Position = UDim2.fromOffset(2, 2)
	viewport.Ambient = Color3.fromRGB(190, 190, 195)
	viewport.LightColor = Color3.fromRGB(255, 248, 236)
	viewport.LightDirection = Vector3.new(-1, -1, -0.3)
	viewport.Active = false
	viewport.Parent = parent

	local model = source:Clone()
	model.Parent = viewport
	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	local radius = size.Magnitude / 2
	local distance = radius / math.tan(math.rad(FOV / 2)) * 0.82 -- a little zoomed in: fills the tile
	camera.CFrame = CFrame.lookAt(box.Position + VIEW_DIRECTION * distance, box.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return true
end

return ItemIcon
