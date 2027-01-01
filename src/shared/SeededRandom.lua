-- Park-Miller generator. Local state keeps garden regeneration deterministic.
local SeededRandom = {}
SeededRandom.__index = SeededRandom
function SeededRandom.new(seed)
    assert(type(seed) == "number" and seed == seed and seed % 1 == 0)
    return setmetatable({state = math.max(1, seed % 2147483647)}, SeededRandom)
end
function SeededRandom:next()
    self.state = self.state * 16807 % 2147483647
    return (self.state - 1) / 2147483646
end
function SeededRandom:integer(low, high)
    return low + math.floor(self:next() * (high - low + 1))
end
return SeededRandom
