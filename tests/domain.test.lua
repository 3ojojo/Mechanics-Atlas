local Catalog = dofile("src/shared/Catalog.lua")
local Zones = dofile("src/shared/Zones.lua")
local Account = dofile("src/server/Account.lua")
local RateLimiter = dofile("src/server/RateLimiter.lua")
local LeaseStore = dofile("src/server/LeaseStore.lua")
local SeededRandom = dofile("src/shared/SeededRandom.lua")
local count = 0
local function expect(actual, wanted, label)
    count = count + 1
    assert(actual == wanted, label .. ": expected " .. tostring(wanted) .. ", got " .. tostring(actual))
end
local function account(saved) return Account.new(Catalog, Zones, saved) end
local a = account()
expect(a.credits, 20, "Starting credits")
expect(a:craft("PulseCharge"), false, "Missing ingredients reject crafting")
expect(a:addItem("Ore", 3), true, "Add ore")
expect(a:craft("PulseCharge"), false, "Missing circuit rejects crafting")
expect(a.items.Ore, 3, "Failed recipe consumes nothing")
expect(a:addItem("Circuit", 1), true, "Add circuit")
expect(a:craft("PulseCharge"), true, "Complete recipe succeeds")
expect(a.items.Ore, 0, "Recipe consumes ore")
expect(a.items.Circuit, 0, "Recipe consumes circuit")
expect(a.items.PulseCharge, 1, "Recipe awards exactly one output")
expect(a:craft("Unknown"), false, "Unknown recipe rejects")
expect(a:addItem("Ore", -3), false, "Negative quantities reject")
expect(a:addItem("Ore", 0/0), false, "NaN quantities reject")
expect(a:addItem("Ore", math.huge), false, "Infinite quantities reject")
expect(a:addItem("Ore", 1.5), false, "Fractional quantities reject")
expect(a:addItem("Unknown", 1), false, "Unknown item rejects")
expect(a:addItem("Ore", 99), true, "Stack reaches cap")
expect(a:addItem("Ore", 1), false, "Stack cap enforced")
local capped = account({items={Ore=8,Circuit=4,PulseCharge=20}})
expect(capped:craft("PulseCharge"), false, "Full output stack rejects")
expect(capped.items.Ore, 8, "Full output does not consume ingredients")
expect(a:useCharge(), false, "Full stamina does not waste a charge")
a.stamina=15
expect(a:useCharge(), true, "Consumable restores stamina")
expect(a.stamina, 75, "Restoration amount")
expect(a.items.PulseCharge, 0, "Consumable used once")
expect(a:useCharge(), false, "Empty consumable rejects")

local buyer = account()
expect(buyer:buy("CyanTrail"), false, "Insufficient funds reject")
expect(buyer.credits, 20, "Failed purchase does not charge")
expect(buyer:markStation("Combat"), true, "First exhibit completion")
expect(buyer:markStation("Combat"), false, "Repeat exhibit cannot farm credits")
expect(buyer:markStation("made-up"), false, "Unknown station rejected")
expect(buyer.credits, 30, "Exhibit reward awarded once")
expect(buyer:buy("CyanTrail"), true, "Purchase succeeds")
expect(buyer.credits, 5, "Server price deducted")
expect(buyer:buy("CyanTrail"), false, "Duplicate purchase rejected")
expect(buyer.credits, 5, "Duplicate purchase not charged")
expect(buyer:equip("GoldTrail"), false, "Cannot equip unowned item")
expect(buyer:equip("None"), true, "Can remove equipped cosmetic")
expect(buyer:equip("CyanTrail"), true, "Can equip owned cosmetic")
expect(buyer:buy("free-money"), false, "Unknown product rejected")

local tourist = account()
expect(tourist:questState(), "Available", "Quest initial state")
expect(tourist:claimQuest(), false, "Cannot claim unaccepted quest")
expect(tourist:acceptQuest(), true, "Quest accepted")
expect(tourist:acceptQuest(), false, "Quest cannot be accepted twice")
expect(tourist:questState(), "Active", "Quest active")
for index = 1, 4 do tourist:markStation(Zones[index].id) end
expect(tourist:claimQuest(), false, "Incomplete quest cannot claim")
tourist:markStation(Zones[5].id)
expect(tourist:questState(), "Ready", "Quest becomes ready")
expect(tourist:claimQuest(), true, "Quest claim succeeds")
expect(tourist.credits, 130, "Five exhibits plus quest reward")
expect(tourist:claimQuest(), false, "Quest reward cannot repeat")
expect(tourist.credits, 130, "Repeated claim leaves balance unchanged")
expect(tourist:questState(), "Claimed", "Quest claimed state")

local puzzle = account()
expect(puzzle:pressSwitch(4), "Invalid", "Invalid switch rejected")
expect(puzzle:pressSwitch(2), "Progress", "Sequence first input")
expect(puzzle:pressSwitch(3), "Wrong", "Wrong input resets")
expect(puzzle.puzzleIndex, 0, "Sequence reset cursor")
expect(puzzle:pressSwitch(2), "Progress", "Sequence restarts")
expect(puzzle:pressSwitch(2), "Wrong", "Repeated prefix handled")
expect(puzzle.puzzleIndex, 1, "New prefix retained")
expect(puzzle:pressSwitch(1), "Progress", "Sequence second input")
expect(puzzle:pressSwitch(3), "Solved", "Complete sequence accepted")
expect(puzzle.puzzleIndex, 0, "Solved sequence resets cursor")

local mover = account()
expect(mover:dash(0), true, "First dash succeeds")
expect(mover.stamina, 75, "Dash consumes stamina")
expect(mover:dash(.4), false, "Dash cooldown enforced")
expect(mover:dash(1.5), true, "Dash cooldown expires")
expect(mover:dash(0/0), false, "Invalid dash time rejects")
mover.stamina = 20
expect(mover:dash(3), false, "Insufficient stamina rejects")
mover.wantsSprint = true
mover.stamina = 1
expect(mover:tick(.1,true), true, "Sprint consumes remaining stamina")
expect(mover.exhausted, true, "Exhaustion recorded")
expect(mover:tick(.2,true), false, "Holding sprint cannot flicker exhausted state")
mover.wantsSprint=false
for _ = 1, 20 do mover:tick(.2,false) end
expect(mover.exhausted, false, "Releasing and recovering clears exhaustion")
expect(mover.stamina <= 100, true, "Stamina never exceeds cap")
expect(mover:tick(-1,false), false, "Negative time step rejected")

local racer = account()
racer:startTrial(100)
expect(racer:checkpoint(2,101), false, "Cannot skip a checkpoint")
expect(racer:checkpoint(1,100.1), false, "Instant checkpoint rejected")
expect(racer:checkpoint(1,101), true, "First checkpoint accepted")
expect(racer:checkpoint(1,102), false, "Checkpoint replay rejected")
expect(racer:finishTrial(104,5), false, "Cannot finish early")
for index=2,5 do expect(racer:checkpoint(index,100+index),true,"Ordered checkpoint "..index) end
local finished,elapsed=racer:finishTrial(110,5)
expect(finished,true,"Trial finishes")
expect(elapsed,10,"Trial elapsed time")
expect(racer.bestTrial,10,"Trial best recorded")
racer:startTrial(200)
for index=1,5 do racer:checkpoint(index,200+index) end
racer:finishTrial(220,5)
expect(racer.bestTrial,10,"Slower run does not replace best")

local snapshot=tourist:snapshot()
snapshot.items.Ore=40
expect(tourist.items.Ore,0,"Snapshots do not alias live inventory")
local restored=account(snapshot)
expect(restored.items.Ore,40,"Inventory restores")
expect(restored:questState(),"Claimed","Claim state survives serialization")
expect(restored.stamina,100,"Ephemeral stamina does not persist")
expect(restored.trial,nil,"Active trial does not persist")
local sanitized=account({credits=math.huge,items={Ore=-5,Circuit=1.2,PulseCharge=999,Unknown=20},owned={GoldTrail=true},equipped="CyanTrail",bestTrial=0/0})
expect(sanitized.credits,20,"Invalid balance defaults safely")
expect(sanitized.items.Ore,0,"Negative saved item removed")
expect(sanitized.items.Circuit,0,"Fractional saved item removed")
expect(sanitized.items.PulseCharge,20,"Saved stack capped")
expect(sanitized.items.Unknown,nil,"Unknown saved item ignored")
expect(sanitized.equipped,"None","Unowned saved cosmetic not equipped")
expect(sanitized.bestTrial,0,"NaN trial best ignored")
expect(account().credits,20,"Accounts remain independent")

local limiter=RateLimiter.new(2,2)
expect(limiter:allow("one",0),true,"First token")
expect(limiter:allow("one",0),true,"Second token")
expect(limiter:allow("one",0),false,"Burst cap")
expect(limiter:allow("one",.5),true,"Token refill")
expect(limiter:allow("two",0),true,"Independent token bucket")
expect(limiter:allow("one",-.1),false,"Backwards clock rejected")
expect(limiter:allow("one",0/0),false,"NaN clock rejected")
limiter:forget("one")
expect(limiter:allow("one",0),true,"Leaving player bucket cleared")

local first,second=SeededRandom.new(12345),SeededRandom.new(12345)
for index=1,20 do expect(first:integer(-35,35),second:integer(-35,35),"Deterministic garden sample "..index) end
local random=SeededRandom.new(54321)
for index=1,20 do
    local sample=random:integer(4,11)
    expect(sample>=4 and sample<=11,true,"Generator bounds "..index)
end

local function clone(value)
    if type(value)~="table" then return value end
    local result={}
    for k,v in pairs(value) do result[k]=clone(v) end
    return result
end
local backend={values={},fail=false,calls=0}
function backend:UpdateAsync(key,transform)
    self.calls=self.calls+1
    if self.fail then error("simulated backend outage") end
    local nextValue=transform(clone(self.values[key]))
    if nextValue~=nil then self.values[key]=clone(nextValue) end
    return nextValue and clone(nextValue) or nil
end
local now=1000
local cloud=LeaseStore.new(backend,"session-a",function() return now end,function() end)
local handle,loaded=cloud:acquire("User_1")
expect(handle.writable,true,"New cloud profile leased")
expect(loaded.version,1,"New cloud schema")
expect(cloud:save(handle,tourist:snapshot(),false),true,"Cloud save succeeds")
expect(backend.values.User_1.data.credits,130,"Cloud snapshot stored")
local other=LeaseStore.new(backend,"session-b",function() return now end,function() end)
local blocked=other:acquire("User_1")
expect(blocked.writable,false,"Concurrent server lease denied")
local priorCalls=backend.calls
expect(other:save(blocked,account():snapshot(),false),false,"Fallback cannot overwrite cloud profile")
expect(backend.calls,priorCalls,"Fallback makes no write request")
expect(backend.values.User_1.data.credits,130,"Existing data preserved")
handle.busy=true
expect(cloud:save(handle,account():snapshot(),false),false,"Concurrent saves serialized")
handle.busy=false
expect(cloud:save(handle,tourist:snapshot(),true),true,"Release saves profile")
expect(handle.writable,false,"Released handle disabled")
expect(backend.values.User_1.lease,nil,"Lease removed on release")
local newHandle,newData=other:acquire("User_1")
expect(newHandle.writable,true,"New server acquires released profile")
expect(newData.credits,130,"Saved data survives new session")
now=now+181
local successor=cloud:acquire("User_1")
expect(successor.writable,true,"Expired lease can be recovered")
expect(other:save(newHandle,account():snapshot(),false),false,"Old lease cannot overwrite new owner")
expect(newHandle.writable,false,"Lost lease disables writes")
backend.fail=true
local fallback,failedData=cloud:acquire("User_2")
expect(fallback.writable,false,"Failed load returns read-only fallback")
expect(failedData,nil,"Failed load never invents saved data")
expect(cloud:save(fallback,account():snapshot(),false),false,"Failed-load defaults cannot be saved")
backend.fail=false
backend.values.User_3={schema=2,data={version=2,credits=999}}
local future=cloud:acquire("User_3")
expect(future.writable,false,"Unknown future schema protected")
expect(backend.values.User_3.data.credits,999,"Future data not overwritten")
local collector=account({owned={MeridianTrail=true},equipped="MeridianTrail",credits=250})
expect(collector.owned.MeridianTrail,false,"Reject a prize without stamps")
expect(collector.equipped,"None","Reject invalid equipped prize")
expect(collector:buy("MeridianTrail"),false,"Cannot purchase the milestone")
expect(collector.credits,250,"Milestone buy attempt costs nothing")
for i=1,7 do collector:markStation(Zones[i].id) end
expect(collector:equip("MeridianTrail"),false,"Seven islands keep prize locked")
expect(collector:markStation(Zones[8].id),true,"Finish all islands")
expect(collector:equip("MeridianTrail"),true,"Eighth island unlock")
expect(collector:markStation(Zones[8].id),false,"No duplicate prize")
local restored=account(collector:snapshot())
expect(restored.owned.MeridianTrail,true,"Rebuild unlock from stamps")
expect(restored.equipped,"MeridianTrail","Restore worn prize")
expect(restored.credits,330,"Only one ten-credit reward per stamp")
print(count.." domain checks passed")
