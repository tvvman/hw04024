--[[
	Guard
	The ONLY way the server listens to a client -> server RemoteEvent.

	Guard.connect(remote, {
		name = "WeaponFire",
		rate = 15, burst = 20,                -- requests per second, max burst
		args = { Check.vector3(), Check.unitVector(), Check.optional(Check.instanceOf("BasePart")) },
	}, function(player, origin, direction, claimedPart) ... end)

	A request is dropped (and a strike recorded) if it:
	  - arrives too fast (rate limit)
	  - has more arguments than expected
	  - has any argument of the wrong type / out of range / NaN / infinite
	The handler only ever sees clean, validated values.
]]

local Players = game:GetService("Players")

local FlagLog = require(script.Parent.FlagLog)
local RateLimiter = require(script.Parent.RateLimiter)

export type Validator = (value: any) -> boolean

export type Options = {
	name: string,
	rate: number,
	burst: number,
	args: { Validator },
}

local MAX_COORDINATE = 1e6

local function isFiniteNumber(value: any): boolean
	-- NaN is the only value not equal to itself; also reject +/- infinity
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function isFiniteVector(value: any): boolean
	return typeof(value) == "Vector3"
		and isFiniteNumber(value.X)
		and isFiniteNumber(value.Y)
		and isFiniteNumber(value.Z)
end

local Check = {}

function Check.number(min: number, max: number): Validator
	return function(value)
		return isFiniteNumber(value) and value >= min and value <= max
	end
end

function Check.integer(min: number, max: number): Validator
	return function(value)
		return isFiniteNumber(value) and value % 1 == 0 and value >= min and value <= max
	end
end

function Check.boolean(): Validator
	return function(value)
		return type(value) == "boolean"
	end
end

function Check.string(maxLength: number): Validator
	return function(value)
		return type(value) == "string" and #value <= maxLength and utf8.len(value) ~= nil
	end
end

function Check.enum(allowed: { string }): Validator
	local set = {}
	for _, item in allowed do
		set[item] = true
	end
	return function(value)
		return type(value) == "string" and set[value] == true
	end
end

-- A world position (finite, inside a sane box)
function Check.vector3(): Validator
	return function(value)
		return isFiniteVector(value) and value.Magnitude < MAX_COORDINATE
	end
end

-- A direction with length 1
function Check.unitVector(): Validator
	return function(value)
		return isFiniteVector(value) and math.abs(value.Magnitude - 1) < 0.01
	end
end

function Check.instanceOf(className: string): Validator
	return function(value)
		return typeof(value) == "Instance" and value:IsA(className)
	end
end

function Check.optional(validator: Validator): Validator
	return function(value)
		return value == nil or validator(value)
	end
end

local Guard = {}
Guard.Check = Check

function Guard.connect(remote: RemoteEvent, options: Options, handler: (Player, ...any) -> ())
	local limiter = RateLimiter.new(options.rate, options.burst)
	local expected = #options.args

	remote.OnServerEvent:Connect(function(player: Player, ...)
		if not limiter:allow(player) then
			FlagLog.strike(player, "RemoteSpam", options.name)
			return
		end

		local count = select("#", ...)
		if count > expected then
			FlagLog.strike(
				player,
				"BadRemoteArgs",
				string.format("%s: %d args (expected %d)", options.name, count, expected)
			)
			return
		end

		local args = { ... }
		for index, validator in options.args do
			if not validator(args[index]) then
				FlagLog.strike(
					player,
					"BadRemoteArgs",
					string.format("%s: argument #%d rejected (%s)", options.name, index, typeof(args[index]))
				)
				return
			end
		end

		local ok, err = pcall(handler, player, table.unpack(args, 1, expected))
		if not ok then
			warn(
				string.format("[Guard] %s handler error for %s: %s", options.name, player.Name, tostring(err))
			)
		end
	end)
end

-- Players can leave while a handler runs; use this before touching their data.
function Guard.isConnected(player: Player): boolean
	return player.Parent == Players
end

return Guard
