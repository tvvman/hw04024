--[[
	AttachmentVisuals
	Puts a gun's attachments on its Tool: the parts you see (suppressor on the muzzle, a sight on top,
	a grip underneath, a longer magazine) and attributes the client reads for the view:
	  Att_Muzzle / Att_Optic / Att_Magazine / Att_Underbarrel = attachment id
	  AimFov     zoom while aiming (optics)
	  RecoilMult recoil multiplier (foregrip)
	The server's own effects (noise, magazine size) are in WeaponService.
]]

local Attachments = require(game:GetService("ReplicatedStorage").Shared.Config.Attachments)
local WeaponSkins = require(game:GetService("ReplicatedStorage").Shared.Config.WeaponSkins)

local AttachmentVisuals = {}

local DARK = Color3.fromRGB(26, 26, 28)

local function add(
	tool: Tool,
	handle: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	cylinder: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Color = DARK
	p.Material = Enum.Material.Metal
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	if cylinder then
		p.Shape = Enum.PartType.Cylinder -- round around X: turn it along the barrel (Z)
		p.Size = Vector3.new(size.Z, size.Y, size.X)
		p.CFrame = handle.CFrame * offset * CFrame.Angles(0, math.rad(90), 0)
	else
		p.Size = size
		p.CFrame = handle.CFrame * offset
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = handle, p
	weld.Parent = p
	p.Parent = tool
	return p
end

-- Paint job: every visible part except glass/lenses and wood, a little of the old shading kept.
function AttachmentVisuals.paint(tool: Tool, skinId: string?)
	local skin = WeaponSkins.get(skinId)
	if not (skin and skin.color) then
		return
	end
	tool:SetAttribute("Skin", skin.id)
	for _, part in tool:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.Transparency < 1
			and part.Material ~= Enum.Material.Glass
			and part.Material ~= Enum.Material.Neon
			and part.Material ~= Enum.Material.Wood
		then
			part.Color = skin.color:Lerp(part.Color, 0.2)
			if skin.material then
				part.Material = skin.material
			end
		end
	end
end

function AttachmentVisuals.apply(tool: Tool, attachments: { [string]: string }?)
	if not attachments then
		return
	end
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		return
	end
	local muzzle = handle:FindFirstChild("Muzzle")
	local muzzlePos = if muzzle and muzzle:IsA("Attachment") then muzzle.Position else Vector3.new(0, 0, -1.5)
	local recoil = 1
	for slot, id in attachments do
		local def = Attachments.get(id)
		if not def then
			continue
		end
		tool:SetAttribute("Att_" .. slot, id)
		if def.aimFov then
			tool:SetAttribute("AimFov", def.aimFov)
		end
		if def.recoil then
			recoil *= def.recoil
		end
		if id == "Suppressor" then
			-- a fat round can on the muzzle with grip rings and a darker end cap
			local can = add(
				tool,
				handle,
				"Suppressor",
				Vector3.new(0.2, 0.2, 1.0),
				CFrame.new(muzzlePos + Vector3.new(0, 0, -0.5)),
				true
			)
			can.Color = Color3.fromRGB(30, 30, 32)
			for _, dz in { -0.15, -0.45, -0.75 } do
				add(
					tool,
					handle,
					"SuppressorRing",
					Vector3.new(0.21, 0.21, 0.04),
					CFrame.new(muzzlePos + Vector3.new(0, 0, dz)),
					true
				).Color =
					Color3.fromRGB(56, 56, 60)
			end
			add(
				tool,
				handle,
				"SuppressorCap",
				Vector3.new(0.17, 0.17, 0.05),
				CFrame.new(muzzlePos + Vector3.new(0, 0, -1.02)),
				true
			).Color =
				Color3.fromRGB(14, 14, 14)
			if muzzle and muzzle:IsA("Attachment") then
				muzzle.Position = muzzlePos + Vector3.new(0, 0, -1.05) -- the flash comes out of the end
			end
		elseif id == "RedDot" then
			add(
				tool,
				handle,
				"RedDot",
				Vector3.new(0.14, 0.16, 0.24),
				CFrame.new(0, muzzlePos.Y + 0.17, muzzlePos.Z * 0.25)
			)
		elseif id == "Scope4x" then
			add(
				tool,
				handle,
				"Scope",
				Vector3.new(0.14, 0.14, 0.9),
				CFrame.new(0, muzzlePos.Y + 0.2, muzzlePos.Z * 0.2),
				true
			)
		elseif id == "Foregrip" then
			add(
				tool,
				handle,
				"Foregrip",
				Vector3.new(0.12, 0.4, 0.14),
				CFrame.new(0, muzzlePos.Y - 0.32, muzzlePos.Z * 0.6)
			)
		elseif id == "ExtendedMag" then
			add(
				tool,
				handle,
				"ExtendedMag",
				Vector3.new(0.14, 0.5, 0.22),
				CFrame.new(0, -0.55, muzzlePos.Z * 0.18)
			)
		end
	end
	tool:SetAttribute("RecoilMult", recoil)
end

return AttachmentVisuals
