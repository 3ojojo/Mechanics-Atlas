local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(capacity, refillPerSecond)
    return setmetatable({capacity = capacity, refill = refillPerSecond, buckets = {}}, RateLimiter)
end

function RateLimiter:allow(key, now)
    if type(now) ~= "number" or now ~= now or now == math.huge or now == -math.huge then return false end
    local bucket = self.buckets[key]
    if not bucket then bucket = {tokens = self.capacity, at = now} self.buckets[key] = bucket end
    if now < bucket.at then return false end
    bucket.tokens = math.min(self.capacity, bucket.tokens + (now - bucket.at) * self.refill)
    bucket.at = now
    if bucket.tokens < 1 then return false end
    bucket.tokens = bucket.tokens - 1
    return true
end

function RateLimiter:forget(key) self.buckets[key] = nil end
return RateLimiter
