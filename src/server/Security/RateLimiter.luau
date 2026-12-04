--[[
	RateLimiter (token bucket)
	Each player has a bucket that holds up to `burst` tokens and refills at `ratePerSecond`.
	Every request costs one token. No token = request dropped.
]]

local Players = game:GetService("Players")

type Bucket = { tokens: number, last: number }

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: { rate: number, burst: number, buckets: { [Player]: Bucket } },
	RateLimiter
))

function RateLimiter.new(ratePerSecond: number, burst: number): RateLimiter
	local self = setmetatable({
		rate = ratePerSecond,
		burst = burst,
		buckets = {},
	}, RateLimiter)

	Players.PlayerRemoving:Connect(function(player)
		self.buckets[player] = nil
	end)

	return self
end

function RateLimiter.allow(self: RateLimiter, player: Player): boolean
	local now = os.clock()
	local bucket = self.buckets[player]
	if not bucket then
		bucket = { tokens = self.burst, last = now }
		self.buckets[player] = bucket
	end

	bucket.tokens = math.min(self.burst, bucket.tokens + (now - bucket.last) * self.rate)
	bucket.last = now

	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

return RateLimiter
