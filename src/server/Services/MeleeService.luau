--[[
	MeleeService  (knife, machete, crowbar, bat, fire axe) + medical items in the hotbar
	Melee: click to swing. The client sends where you look; the server checks the cooldown,
	sweeps a short ball in front of your head (Items.luau melee.range) and hurts the first player /
	zombie it touches (headshots hit harder). Every swing sets the character attribute "SwingAt" so
	all clients play the swing (PoseAnimator). Quiet: zombies only hear it close by.
	Medical (bandage / IFAK / medkit): in the hotbar, click = use (InventoryService "Use").
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local Items = require(Shared.Config.Items)
local Remotes = require(Shared.Net.Remotes)
local ItemModelBuilder = require(Shared.World.ItemModelBuilder)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local Damage = require(Server.Weapons.Damage)
local HitResolver = require(Server.Weapons.HitResolver)
local InventoryService = require(Server.Services.InventoryService)
local NoiseService = require(Server.Services.NoiseService)

local SWEEP_RADIUS = 1.4
local FISTS = { id = "Fists", melee = { damage = 10, range = 4.5, cooldown = 0.5, headMultiplier = 1.5 } }

local MeleeService = {}

local lastSwing: { [Player]: number } = {}

local function makeTool(item: any): Tool?
	local def = Items.get(item.id)
	local model = ItemModelBuilder.build(item.id)
	local data = ItemModelBuilder.data(item.id)
	if not (def and model and data) then
		return nil
	end
	local tool = Instance.new("Tool")
	tool.Name = if item.count > 1 then string.format("%s x%d", def.name, item.count) else def.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			part.Anchored = false
			part.Parent = tool
		end
	end
	model:Destroy()
	tool.Grip = CFrame.new(data.grip[1], data.grip[2], data.grip[3])
	-- an imported realistic model (ReplicatedStorage > WeaponModels) brings its own grip
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("WeaponModels")
	local source = folder and folder:FindFirstChild(item.id)
	if source and source:IsA("Tool") then
		tool.Grip = source.Grip
	end
	tool:SetAttribute("ItemId", item.id)
	if def.category == "Melee" then
		tool:SetAttribute("MeleeId", item.id)
	else
		tool:SetAttribute("MedicalId", item.id)
	end
	return tool
end

local function onSwing(player: Player, direction: Vector3)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local tool = character and character:FindFirstChildOfClass("Tool")
	local def = tool and Items.get(tool:GetAttribute("MeleeId") :: string)
	local melee = def and def.melee
	if not tool then
		def, melee = FISTS, FISTS.melee -- empty hands: punch
	end
	if not (character and humanoid and humanoid.Health > 0 and head and melee) then
		return
	end
	local now = os.clock()
	if now - (lastSwing[player] or 0) < melee.cooldown * 0.9 then
		return
	end
	lastSwing[player] = now
	character:SetAttribute("SwingAt", Workspace:GetServerTimeNow())
	NoiseService.emit(head.Position, 18, "Melee")

	local flat = Vector3.new(direction.X, math.clamp(direction.Y, -0.7, 0.7), direction.Z)
	if flat.Magnitude < 0.1 then
		return
	end
	local params = HitResolver.newParams({ character })
	local result = Workspace:Spherecast(head.Position, SWEEP_RADIUS, flat.Unit * melee.range, params)
	local hit = result and result.Instance
	local model = hit and hit:FindFirstAncestorOfClass("Model")
	local victim = model and model:FindFirstChildOfClass("Humanoid")
	if not (hit and model and victim and victim.Health > 0) or not Damage.canDamage(player, model) then
		return
	end
	local isHead = HitResolver.isHead(hit)
	local amount = melee.damage * (if isHead then melee.headMultiplier else 1)
	local dealt, killed = Damage.apply(player, victim, amount, (def :: any).id, isHead)
	if dealt > 0 then
		Remotes.event("HitConfirm"):FireClient(player, math.floor(dealt + 0.5), isHead, killed)
	end
end

function MeleeService.init()
	Guard.connect(Remotes.event("MeleeSwing"), {
		name = "MeleeSwing",
		rate = 4,
		burst = 4,
		args = { Guard.Check.unitVector() },
	}, onSwing)
end

function MeleeService.start()
	local kind = {
		make = function(_player, item)
			return makeTool(item)
		end,
	}
	InventoryService.registerToolKind("Melee", kind)
	InventoryService.registerToolKind("Medical", kind)
	Players.PlayerRemoving:Connect(function(player)
		lastSwing[player] = nil
	end)
end

return MeleeService
