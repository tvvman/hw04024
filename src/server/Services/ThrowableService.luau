--[[
	ThrowableService
	Glass bottles and rocks you throw to distract zombies.

	The client only says "I threw in THIS direction". The server checks you are holding a real
	throwable it gave you, that you have one left and aren't spamming, starts the throw from YOUR
	head (the client can't choose where), simulates the flight, and makes the noise where it lands.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local Throwables = require(Shared.Config.Throwables)
local Items = require(Shared.Config.Items)
local Remotes = require(Shared.Net.Remotes)

local Server = script.Parent.Parent
local Guard = require(Server.Security.Guard)
local Projectiles = require(Server.Weapons.Projectiles)
local HitResolver = require(Server.Weapons.HitResolver)
local NoiseService = require(Server.Services.NoiseService)
local InventoryService = require(Server.Services.InventoryService)

local THROW_COOLDOWN = 0.8 -- seconds between throws

type Info = { owner: Player, id: string, count: number }

local registry: { [Tool]: Info } = {}
local lastThrow: { [Player]: number } = {}
local throwFx = Remotes.unreliable("ThrowFx")

local ThrowableService = {}

local function updateTool(tool: Tool, info: Info)
	local def = Throwables.get(info.id)
	local name = if def then def.displayName else info.id
	tool.Name = string.format("%s (%d)", name, info.count)
	tool.ToolTip = tool.Name
	tool:SetAttribute("Count", info.count)
end

-- Builds the Tool for a throwable item stack (InventoryService puts it in the Backpack).
function ThrowableService.makeTool(player: Player, id: string, count: number): Tool
	local def = Throwables.get(id)
	assert(def, "Unknown throwable " .. id)

	local tool = Instance.new("Tool")
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = def.size
	handle.Color = def.color
	handle.Material = def.material
	handle.Transparency = def.transparency
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool
	tool:SetAttribute("ThrowableId", id)

	local info = { owner = player, id = id, count = math.min(count, def.maxCarry) }
	registry[tool] = info
	updateTool(tool, info)
	tool.Destroying:Connect(function()
		registry[tool] = nil
	end)
	return tool
end

local function onThrow(player: Player, direction: Vector3)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not (character and humanoid and humanoid.Health > 0 and head) then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local info = tool and registry[tool]
	if not (tool and info and info.owner == player and info.count > 0) then
		return
	end
	local def = Throwables.get(info.id)
	if not def then
		return
	end
	local now = os.clock()
	if now - (lastThrow[player] or 0) < THROW_COOLDOWN then
		return
	end
	lastThrow[player] = now

	-- start just in front of the head, but never inside a wall
	local params = HitResolver.newParams({ character })
	local origin = head.Position + direction * 1.5
	if workspace:Raycast(head.Position, direction * 1.5, params) then
		origin = head.Position
	end
	local velocity = direction * def.speed + Vector3.new(0, def.lift, 0)

	local function landed(position: Vector3)
		NoiseService.emit(position, def.noiseRadius, "Throwable")
		throwFx:FireAllClients("Impact", nil, def.id, position)
	end
	Projectiles.launch({
		origin = origin,
		velocity = velocity,
		gravity = def.gravity,
		maxLifetime = 6,
		maxDistance = 500,
		params = params,
		onHit = function(result)
			landed(result.Position)
		end,
		onExpire = landed,
	})
	throwFx:FireAllClients("Launch", player, def.id, origin, velocity)

	info.count -= 1
	InventoryService.toolCountChanged(player, tool, info.count) -- the inventory item loses one too
	if info.count <= 0 then
		tool:Destroy()
	else
		updateTool(tool, info)
	end
end

function ThrowableService.init()
	Guard.connect(Remotes.event("Throw"), {
		name = "Throw",
		rate = 3,
		burst = 3,
		args = { Guard.Check.unitVector() },
	}, onThrow)
end

function ThrowableService.start()
	-- throwables are inventory items: tell InventoryService how to turn a stack into a Tool
	InventoryService.registerToolKind("Throwable", {
		make = function(player, item)
			local def = Items.get(item.id)
			return if def and def.throwableId
				then ThrowableService.makeTool(player, def.throwableId, item.count)
				else nil
		end,
	})
	Players.PlayerRemoving:Connect(function(player)
		lastThrow[player] = nil
	end)
end

return ThrowableService
