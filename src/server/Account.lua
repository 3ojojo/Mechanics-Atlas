-- Data and gameplay rules without engine dependencies.
local Account = {}
Account.__index = Account

local function finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function integer(value, fallback, maximum)
    if not finite(value) or value < 0 or value % 1 ~= 0 then return fallback end
    return math.min(value, maximum)
end

local function copy(source)
    local result = {}
    for key, value in pairs(source) do result[key] = value end
    return result
end

function Account.new(catalog, zones, saved)
    saved = type(saved) == "table" and saved or {}
    local self = setmetatable({}, Account)
    self.catalog = catalog
    self.validStations = {}
    for _, zone in ipairs(zones) do self.validStations[zone.id] = true end
    self.credits = integer(saved.credits, 20, 1000000)
    self.items = {}
    local storedItems = type(saved.items) == "table" and saved.items or {}
    for id, definition in pairs(catalog.Items) do
        self.items[id] = integer(storedItems[id], 0, definition.cap)
    end
    self.owned = {}
    local storedOwned = type(saved.owned) == "table" and saved.owned or {}
    for id in pairs(catalog.Shop) do self.owned[id] = storedOwned[id] == true end
    self.equipped = self.owned[saved.equipped] and saved.equipped or "None"
    self.stations = {}
    local storedStations = type(saved.stations) == "table" and saved.stations or {}
    for id in pairs(self.validStations) do self.stations[id] = storedStations[id] == true end
    -- The tour prize is derived from verified station flags, never a purchase request.
    self.owned.MeridianTrail = self:stationCount() == #zones
    if self.equipped == "MeridianTrail" and not self.owned.MeridianTrail then self.equipped = "None" end
    self.questClaimed = saved.questClaimed == true
    self.questAccepted = saved.questAccepted == true or self.questClaimed
    self.bestTrial = finite(saved.bestTrial) and saved.bestTrial >= 1 and saved.bestTrial <= 3600 and saved.bestTrial or 0
    self.stamina = 100
    self.wantsSprint = false
    self.exhausted = false
    self.lastDash = -math.huge
    self.puzzleIndex = 0
    self.trial = nil
    return self
end

function Account:addItem(id, count)
    local definition = self.catalog.Items[id]
    if not definition or not finite(count) or count < 1 or count % 1 ~= 0 then return false, "Invalid item" end
    if self.items[id] + count > definition.cap then return false, "Inventory is full" end
    self.items[id] = self.items[id] + count
    return true
end

function Account:craft(id)
    local recipe = self.catalog.Recipes[id]
    if not recipe then return false, "Unknown recipe" end
    if self.items[recipe.output] + recipe.count > self.catalog.Items[recipe.output].cap then return false, "Inventory is full" end
    for ingredient, count in pairs(recipe.ingredients) do
        if self.items[ingredient] < count then return false, "Need 3 ore and 1 circuit" end
    end
    -- Check every requirement before modifying any quantity.
    for ingredient, count in pairs(recipe.ingredients) do self.items[ingredient] = self.items[ingredient] - count end
    self.items[recipe.output] = self.items[recipe.output] + recipe.count
    return true, "Pulse Charge crafted"
end

function Account:buy(id)
    local product = self.catalog.Shop[id]
    if not product then return false, "Unknown product" end
    if product.milestone then return false, "Earn all eight island stamps to unlock this trail" end
    if self.owned[id] then return false, "Already owned" end
    if self.credits < product.price then return false, "Not enough demo credits" end
    self.credits = self.credits - product.price
    self.owned[id] = true
    self.equipped = id
    return true, product.name .. " equipped"
end

function Account:equip(id)
    if id == "None" or self.owned[id] then self.equipped = id return true end
    return false
end

function Account:useCharge()
    if self.items.PulseCharge < 1 then return false, "Craft a charge in the workshop first" end
    if self.stamina >= 100 then return false, "Stamina is already full" end
    self.items.PulseCharge = self.items.PulseCharge - 1
    self.stamina = math.min(100, self.stamina + 60)
    return true, "Stamina restored"
end

function Account:dash(now)
    if not finite(now) or now - self.lastDash < self.catalog.DashCooldown then return false end
    if self.stamina < self.catalog.DashCost then return false end
    self.lastDash = now
    self.stamina = self.stamina - self.catalog.DashCost
    return true
end

function Account:tick(dt, moving)
    if not finite(dt) or dt <= 0 then return false end
    dt = math.min(dt, 0.5)
    if not self.wantsSprint and self.stamina >= 30 then self.exhausted = false end
    local sprinting = self.wantsSprint and moving and not self.exhausted and self.stamina > 0
    if sprinting then
        self.stamina = math.max(0, self.stamina - 20 * dt)
        if self.stamina == 0 then self.exhausted = true end
    else
        self.stamina = math.min(100, self.stamina + 16 * dt)
    end
    return sprinting
end

function Account:markStation(id)
    if not self.validStations[id] or self.stations[id] then return false end
    self.stations[id] = true
    if self:stationCount() == 8 then self.owned.MeridianTrail = true end
    self.credits = math.min(1000000, self.credits + 10)
    return true
end

function Account:stationCount()
    local count = 0
    for _, done in pairs(self.stations) do if done then count = count + 1 end end
    return count
end

function Account:questState()
    if self.questClaimed then return "Claimed" end
    if not self.questAccepted then return "Available" end
    return self:stationCount() >= self.catalog.QuestGoal and "Ready" or "Active"
end

function Account:acceptQuest()
    if self.questAccepted then return false, "Tour contract already accepted" end
    self.questAccepted = true
    return true, "Complete five different exhibits, then return to the guide"
end

function Account:claimQuest()
    if self:questState() ~= "Ready" then return false, "Finish five exhibits first" end
    self.questClaimed = true
    self.credits = math.min(1000000, self.credits + self.catalog.QuestReward)
    return true, "Tour contract complete: +60 demo credits"
end

function Account:pressSwitch(index)
    if not finite(index) or index % 1 ~= 0 or index < 1 or index > 3 then return "Invalid" end
    local expected = self.catalog.PuzzleSequence[self.puzzleIndex + 1]
    if index ~= expected then
        self.puzzleIndex = index == self.catalog.PuzzleSequence[1] and 1 or 0
        return "Wrong"
    end
    self.puzzleIndex = self.puzzleIndex + 1
    if self.puzzleIndex == #self.catalog.PuzzleSequence then
        self.puzzleIndex = 0
        return "Solved"
    end
    return "Progress"
end

function Account:startTrial(now)
    self.trial = {started = now, checkpoint = 0, touchedAt = now}
end

function Account:checkpoint(index, now)
    if not self.trial or index ~= self.trial.checkpoint + 1 or not finite(now) then return false end
    if now - self.trial.touchedAt < 0.2 then return false end
    self.trial.checkpoint = index
    self.trial.touchedAt = now
    return true
end

function Account:finishTrial(now, count)
    if not self.trial or self.trial.checkpoint ~= count then return false end
    local elapsed = now - self.trial.started
    if not finite(elapsed) or elapsed < 1 or elapsed > 3600 then return false end
    if self.bestTrial == 0 or elapsed < self.bestTrial then self.bestTrial = elapsed end
    self.trial = nil
    return true, elapsed
end

function Account:snapshot()
    return {
        version = 1, credits = self.credits, items = copy(self.items), owned = copy(self.owned),
        equipped = self.equipped, stations = copy(self.stations), questAccepted = self.questAccepted,
        questClaimed = self.questClaimed, bestTrial = self.bestTrial,
    }
end

return Account
