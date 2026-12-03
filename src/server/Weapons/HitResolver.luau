--[[
	HitResolver
	Server-side raycasting. Decides what a shot actually hit.

	How a hitscan shot is resolved:
	1. The server fires its own ray from the validated origin along the requested direction.
	   Walls block it. If it hits a living character -> that's the hit.
	2. If the server ray missed, the client may have claimed a body part it saw under its
	   crosshair (the target moved a little because of lag). The claim is accepted ONLY if:
	     - the part belongs to a living character (not the shooter),
	     - it lies in front of the shooter and inside weapon range,
	     - it is within a small distance of the bullet line (more slack for fast targets
	       and higher ping, with a hard cap),
	     - a second ray from the origin to that part is NOT blocked by anything else (no wall hits).
	Otherwise it's a miss.
]]

local Workspace = game:GetService("Workspace")

export type Hit = {
	position: Vector3,
	distance: number,
	part: BasePart?,
	model: Model?,
	humanoid: Humanoid?,
	isHead: boolean,
	lagCompensated: boolean,
}

local HitResolver = {}

-- Finds the character Model + living Humanoid that owns a part (nil if not a character).
function HitResolver.getCharacter(part: Instance?): (Model?, Humanoid?)
	if not part then
		return nil, nil
	end
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			if humanoid.Health > 0 then
				return model, humanoid
			end
			return nil, nil
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil, nil
end

function HitResolver.isHead(part: BasePart?): boolean
	return part ~= nil and part.Name == "Head"
end

-- Hats/hair should not stop bullets (they would make heads bigger and "eat" headshots).
-- Call this once for every character / zombie / dummy.
function HitResolver.prepareCharacter(model: Model)
	local function fix(descendant: Instance)
		if descendant:IsA("BasePart") and descendant:FindFirstAncestorOfClass("Accessory") then
			descendant.CanQuery = false
		end
	end
	for _, descendant in model:GetDescendants() do
		fix(descendant)
	end
	model.DescendantAdded:Connect(fix)
end

function HitResolver.newParams(ignore: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	return params
end

local function verifyClaim(
	origin: Vector3,
	direction: Vector3,
	range: number,
	params: RaycastParams,
	shooterCharacter: Model,
	claimedPart: BasePart,
	lagWindow: number,
	baseTolerance: number
): Hit?
	if not claimedPart:IsDescendantOf(Workspace) or claimedPart:IsDescendantOf(shooterCharacter) then
		return nil
	end
	local model, humanoid = HitResolver.getCharacter(claimedPart)
	if not model or not humanoid then
		return nil
	end

	local toPart = claimedPart.Position - origin
	local along = toPart:Dot(direction) -- distance along the bullet line
	if along <= 0 or along > range then
		return nil
	end

	-- More slack for targets moving fast (running, in cars) and for laggy shooters, but capped.
	local root = model:FindFirstChild("HumanoidRootPart")
	local speed = if root and root:IsA("BasePart") then root.AssemblyLinearVelocity.Magnitude else 0
	local tolerance = baseTolerance + speed * lagWindow
	local offset = (claimedPart.Position - (origin + direction * along)).Magnitude
	if offset > tolerance then
		return nil
	end

	-- Line of sight: the first thing between us and the part must be the target itself.
	local los = Workspace:Raycast(origin, toPart, params)
	if los and not los.Instance:IsDescendantOf(model) then
		return nil
	end

	return {
		position = if los then los.Position else claimedPart.Position,
		distance = toPart.Magnitude,
		part = claimedPart,
		model = model,
		humanoid = humanoid,
		isHead = HitResolver.isHead(claimedPart),
		lagCompensated = true,
	}
end

function HitResolver.hitscan(
	origin: Vector3,
	direction: Vector3,
	range: number,
	params: RaycastParams,
	shooterCharacter: Model,
	claimedPart: BasePart?,
	lagWindow: number,
	baseTolerance: number
): Hit
	local result = Workspace:Raycast(origin, direction * range, params)
	if result then
		local part = result.Instance :: BasePart
		local model, humanoid = HitResolver.getCharacter(part)
		if model and humanoid and model ~= shooterCharacter then
			return {
				position = result.Position,
				distance = result.Distance,
				part = part,
				model = model,
				humanoid = humanoid,
				isHead = HitResolver.isHead(part),
				lagCompensated = false,
			}
		end
	end

	if claimedPart then
		local claimed = verifyClaim(
			origin,
			direction,
			range,
			params,
			shooterCharacter,
			claimedPart,
			lagWindow,
			baseTolerance
		)
		if claimed and (not result or claimed.distance <= result.Distance + 2) then
			return claimed
		end
	end

	return {
		position = if result then result.Position else origin + direction * range,
		distance = if result then result.Distance else range,
		part = if result then result.Instance :: BasePart else nil,
		model = nil,
		humanoid = nil,
		isHead = false,
		lagCompensated = false,
	}
end

return HitResolver
