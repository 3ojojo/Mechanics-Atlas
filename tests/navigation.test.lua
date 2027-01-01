-- Test navigation lifecycle and barrier state with injected path/clock stand-ins.
-- The engine still has to compute and follow real paths in Studio.
local V={}
local mt={}
function mt.__index(v,k)
    if k=="Magnitude" then return math.sqrt(v.X^2+v.Y^2+v.Z^2) end
end
function mt.__sub(a,b)return V.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z)end
function mt.__add(a,b)return V.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z)end
function V.new(x,y,z)return setmetatable({X=x,Y=y,Z=z},mt)end
local function frame(p)
    return setmetatable({Position=p,PointToObjectSpace=function(_,v)return v-p end},{__add=function(_,v)return frame(p+v)end})
end
local time,scheduled=10,{}
local behavior="arrive"
local alivePath,drawn
local actors={}
local players={GetPlayers=function()return actors end}
local points={{Position=V.new(0,1,21)},{Position=V.new(0,1,7)},{Position=V.new(0,1,-10)},{Position=V.new(0,1,-23)}}
local agent
local function attributes()
    return {SetAttribute=function(s,k,v)s[k]=v end}
end
local service={CreatePath=function(_,config)
    assert(config.AgentRadius>=2 and config.AgentCanJump==false)
    local path={Status="Success",destroyed=false,disconnected=false}
    path.Blocked={Connect=function(_,callback)
        path.blocked=callback
        return {Disconnect=function()path.disconnected=true end}
    end}
    function path:ComputeAsync()
        if behavior=="compute_error" then error("Unavailable") end
        if behavior=="no_path" then self.Status="NoPath" end
        if behavior=="supersede" then agent.jobVersion=agent.jobVersion+1 end
    end
    function path:GetWaypoints()return points end
    function path:Destroy()self.destroyed=true end
    alivePath=path
    return path
end}
local services={Players=players,PathfindingService=service,
    TweenService={Create=function(_,o,_,props)return {Play=function()for k,v in pairs(props)do o[k]=v end end}end}}
local env=setmetatable({
    game={GetService=function(_,n)return services[n]end},script={Parent={Util="util"}},
    require=function()return {character=function(p)return p,p.root end}end,
    Vector3=V,Enum={PathStatus={Success="Success"},EasingStyle={Quad=1},EasingDirection={InOut=1}},
    TweenInfo={new=function()return {}end},os={clock=function()return time end},
    task={wait=function(dt)time=time+(dt or .1)end,delay=function(_,cb)table.insert(scheduled,cb)end}
},{__index=_G})
local Navigator=assert(loadfile("src/server/Navigator.lua","t",env))()
local root={Position=V.new(0,4,21)}
local moves=0
local humanoid={WalkSpeed=10,MoveTo=function(_,p)
    moves=moves+1
    root.Position=p
    if behavior=="barrier_change" then agent.navVersion=agent.navVersion+1 end
    if behavior=="block_ahead" then alivePath.blocked(2)end
    if behavior=="block_behind" then alivePath.blocked(1)end
end}
local notices={}
agent=setmetatable({running=true,jobVersion=1,navVersion=0,paths=0,steps=0,replans=0,
    root=root,humanoid=humanoid,model=attributes(),label={},board={},gateOpen=false,
    gate={CanCollide=true},face={Signage={Legend={}}},gateHome=frame(V.new(0,5,0)),faceHome=frame(V.new(0,7,1)),
    context={state=attributes(),notice=function(_,message)table.insert(notices,message)end},
    lastGate=-math.huge,lastRequest=-math.huge,
    draw=function(_,p)drawn=p end},{__index=Navigator})
local goal=V.new(0,4,-23)
assert(agent:walk(goal,1)=="Arrived" and moves==3 and drawn==points)
assert(alivePath.destroyed and alivePath.disconnected)
for _,case in ipairs({"barrier_change","block_ahead","block_behind","no_path","compute_error","supersede"}) do
    behavior=case
    agent.jobVersion=1
    root.Position=V.new(0,4,21)
    local result=agent:walk(goal,1)
    assert(result==((case=="supersede") and "Cancelled" or (case=="block_behind" and "Arrived" or "Retry")),case)
    assert(alivePath.destroyed,case)
    if alivePath.blocked then assert(alivePath.disconnected,case)end
end
local player={}
agent.owner=nil
agent:request(player)
assert(agent.owner==player)
local serial=agent.jobVersion
agent:request({})
assert(agent.owner==player and agent.jobVersion==serial)
agent:forget(player)
assert(not agent.owner and agent.jobVersion>serial)
behavior="arrive"
root.Position=V.new(25,4,20)
agent:toggleGate(player)
assert(agent.gateOpen and not agent.gate.CanCollide and agent.gateBusy)
scheduled[#scheduled]()
assert(not agent.gateBusy and not agent.gate.CanCollide and agent.face.Signage.Legend.Text=="ROUTE OPEN")
time=time+2
root.Position=V.new(0,4,0)
agent:toggleGate(player)
assert(agent.gateOpen and not agent.gateBusy,"Robot clearance rejects closing")
root.Position=V.new(25,4,20)
actors={{root=V.new(0,4,0)}}
actors[1].root={Position=V.new(0,4,0)}
agent:toggleGate(player)
assert(agent.gateOpen,"Player clearance rejects closing")
actors={}
agent:toggleGate(player)
assert(not agent.gateOpen and not agent.gate.CanCollide and agent.gateBusy)
scheduled[#scheduled]()
assert(agent.gate.CanCollide and not agent.gateBusy)
time=time+2
agent:toggleGate(player)
scheduled[#scheduled]()
time=time+2
agent:toggleGate(player)
root.Position=V.new(0,4,0)
scheduled[#scheduled]()
assert(agent.gateOpen and not agent.gate.CanCollide,"Late arrival prevents closing")
print("Navigation lifecycle checks passed: supplied waypoints, cleanup, path errors, blocked paths, gate changes, request ownership and barrier clearance.")
