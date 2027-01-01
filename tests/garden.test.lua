local Plan=dofile("src/shared/GardenPlan.lua")
local Layout=dofile("src/shared/GardenLayout.lua")
local Random=dofile("src/shared/SeededRandom.lua")
local count=0
for seed=1,200 do
    local a=Plan.generate(Random.new(seed*7919),Layout)
    local b=Plan.generate(Random.new(seed*7919),Layout)
    assert(#a==#b and #a>=5)
    local before={}
    for i,p in ipairs(a) do
        assert(p.x==b[i].x and p.z==b[i].z and p.tint==b[i].tint and p.flowers==b[i].flowers)
        assert(Plan.clear(p.x,p.z,p.radius,Layout,before))
        table.insert(before,p)
        count=count+1
    end
end
assert(not Plan.clear(-27,19,1,Layout,{}))
assert(not Plan.clear(27,19,1,Layout,{}))
assert(not Plan.clear(-15,-25,1,Layout,{}))
assert(not Plan.clear(0,2,1,Layout,{}))
print(count.." generated plants across 200 seeds passed determinism and terminal, path, fixed-tree and mutual clearance checks.")
