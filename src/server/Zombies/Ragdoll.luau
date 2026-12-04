--[[
	Ragdoll
	Turns a dead character's joints into loose ball sockets so the body collapses naturally and
	stays in the world (later: lootable corpses).
]]

local Ragdoll = {}

function Ragdoll.apply(model: Model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.BreakJointsOnDeath = false
		humanoid.RequiresNeck = false
	end

	for _, motor in model:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 then
			local a0 = Instance.new("Attachment")
			a0.Name = "RagdollA0"
			a0.CFrame = motor.C0
			a0.Parent = motor.Part0
			local a1 = Instance.new("Attachment")
			a1.Name = "RagdollA1"
			a1.CFrame = motor.C1
			a1.Parent = motor.Part1

			local socket = Instance.new("BallSocketConstraint")
			socket.Attachment0 = a0
			socket.Attachment1 = a1
			socket.LimitsEnabled = true
			socket.UpperAngle = 50
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -40
			socket.TwistUpperAngle = 40
			socket.Parent = motor.Parent
			motor.Enabled = false
		end
	end

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if part.Name == "HumanoidRootPart" then
				part.CanCollide = false
				part.Massless = true
			elseif not part:FindFirstAncestorOfClass("Accessory") then
				part.CanCollide = true -- limbs rest on the ground instead of falling through
			end
		end
	end
end

return Ragdoll
