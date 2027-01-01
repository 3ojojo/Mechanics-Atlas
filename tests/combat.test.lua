-- Run the actual server fire handler with a controlled raycast result and clock.
local vector = {}
local vectorMT = {}
function vectorMT.__index(v,k)
    if k=="Magnitude" then return math.sqrt(v.X^2+v.Y^2+v.Z^2) end
    if k=="Unit" then return v/v.Magnitude end
end
function vectorMT.__sub(a,b) return vector.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
function vectorMT.__add(a,b) return vector.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
function vectorMT.__mul(a,b) return vector.new(a.X*b,a.Y*b,a.Z*b) end
function vectorMT.__div(a,b) return vector.new(a.X/b,a.Y/b,a.Z/b) end
function vector.new(x,y,z) return setmetatable({X=x,Y=y,Z=z},vectorMT) end
local function isVector(v) return getmetatable(v)==vectorMT end
local clock,pending,nowHit,emitted,paid=10,{},nil,{},0
local tool={FindFirstChild=function()return nil end}
local root={Position=vector.new(0,4,0)}
local head={Position=vector.new(0,5.5,0)}
local character={FindFirstChild=function(_,id)
    return id=="HumanoidRootPart" and root or (id=="Head" and head or (id=="AtlasBlaster" and tool))
end,FindFirstChildOfClass=function()return {Health=100}end}
character.AtlasBlaster=tool
local player={Character=character}
local model={Parent=true}
local targetBody,targetHead,visor={},{},{}
for _,part in ipairs({targetBody,targetHead,visor}) do
    part.FindFirstAncestorOfClass=function()return model end
end
local target={health=100,alive=true,core=targetBody,head=targetHead,headParts={[targetHead]=true,[visor]=true},
    parts={targetBody,targetHead,visor},meter={{},{},{},{}}}
local account={credits=20}
local services={}
local ctx={accounts={[player]=account},centers={Combat=vector.new(0,0,0)},
    event={FireClient=function(_,_,...)table.insert(emitted,{...})end,FireAllClients=function()end},
    mark=function()paid=paid+1 end,sync=function()end,notice=function()end}
local env=setmetatable({
    Vector3=vector,Color3={fromRGB=function(r,g,b)return r..","..g..","..b end},
    RaycastParams={new=function()return {} end},Enum={RaycastFilterType={Exclude=1}},
    script={Parent={RateLimiter="limit",Util="util"}},
    game={GetService=function(_,id)return services[id]end},
    workspace={Raycast=function()return nowHit end},
    os={clock=function()return clock end},
    typeof=function(v)return isVector(v) and "Vector3" or type(v)end,
    task={delay=function(_,cb)table.insert(pending,cb)end},
},{__index=_G})
local util=assert(loadfile("src/server/Util.lua","t",env))()
local limiter=dofile("src/server/RateLimiter.lua")
env.require=function(module)return module=="util" and util or limiter end
local Combat=assert(loadfile("src/server/Combat.lua","t",env))()
local combat=setmetatable({targets={[model]=target},limiter=limiter.new(1,4),context=ctx},{__index=Combat})
local function shot(part)
    clock=clock+.3
    nowHit=part and {Instance=part,Position=vector.new(0,4,20)} or nil
    return combat:fire(player,vector.new(0,4,21))
end
assert(shot(targetBody) and target.health==75)
assert(target.meter[4].Color=="45,57,70" and target.meter[3].Color=="255,246,210")
assert(emitted[#emitted][1]=="Hit" and emitted[#emitted][4]==false and emitted[#emitted][5]==25)
assert(shot(targetHead) and target.health==25)
assert(target.meter[1].Color=="255,246,210" and target.meter[2].Color=="45,57,70")
assert(emitted[#emitted][4]==true and emitted[#emitted][5]==50)
assert(shot(visor) and target.health==0 and not target.alive)
assert(paid==1 and account.credits==25 and #pending==1)
assert(emitted[#emitted][4]==true and emitted[#emitted][5]==25)
assert(shot(targetHead) and paid==1 and #pending==1)
pending[1]()
assert(target.alive and target.health==100 and target.meter[4].Color=="255,246,210")
assert(shot(targetHead) and target.health==50)
assert(shot(targetHead) and target.health==0 and paid==2)
pending[2]()
for _=1,4 do assert(shot(targetBody)) end
assert(target.health==0 and paid==3)
clock=clock+1
assert(not combat:fire(player,{damage=999,headshot=true}))
assert(not combat:fire(player,vector.new(0/0,4,10)))
assert(not combat:fire(player,vector.new(math.huge,4,10)))
assert(paid==3)
pending[3]()
root.Position=vector.new(100,4,0)
assert(not shot(targetHead) and target.health==100)
root.Position=vector.new(0,4,0)
assert(shot(nil) and target.health==100)
nowHit={Instance=targetHead,Position=vector.new(0,4,20)}
assert(not combat:fire(player,vector.new(0,4,21)) and target.health==100)
print("Combat fire checks passed: 25 body / 50 head damage, face hits, all health lamps, mixed hits, respawn, single rewards, limits and invalid payloads.")
