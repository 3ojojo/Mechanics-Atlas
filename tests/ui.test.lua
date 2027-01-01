-- Drive the actual UI handlers in Lua with stand-ins for GUI objects and input signals.
-- No layout renderer, physics, device driver or real network is used here.
local function signal()
    local callbacks={}
    return {
        Connect=function(_,f)
            table.insert(callbacks,f)
            local i=#callbacks
            return {Disconnect=function() callbacks[i]=function()end end}
        end,
        fire=function(_,...)
            for _,f in ipairs(callbacks) do f(...) end
        end
    }
end
local enums=setmetatable({}, {__index=function(t,name)
    local set=setmetatable({},{__index=function(_,v) return name.."."..v end})
    t[name]=set
    return set
end})
local function value(x,y) return {X=x,Y=y,Lerp=function(a) return a end} end
local function dimensions(x,y,z,w) return {x,y,z,w} end
local kinds={TextLabel=true,TextButton=true,Frame=true,ScrollingFrame=true}
local calls,walkers={},{}
local methods={}
local function object(kind)
    local o={ClassName=kind,Name=kind,children={},props={},attributes={},signals={},AbsoluteSize=value(1024,650)}
    for _,n in ipairs({"MouseEnter","MouseLeave","SelectionGained","SelectionLost","Activated","OnClientEvent",
        "InputBegan","WindowFocusReleased","CharacterAdded","ChildAdded","RenderStepped"}) do o[n]=signal() end
    return setmetatable(o,{
        __index=function(t,k) return methods[k] or t.props[k] end,
        __newindex=function(t,k,v)
            if k=="Parent" then
                if v and t.props[k]~=v then table.insert(v.children,t) end
            end
            t.props[k]=v
        end})
end
function methods:GetChildren()
    local r={}
    for _,o in ipairs(self.children) do if o.Parent==self then table.insert(r,o) end end
    return r
end
function methods:GetAttribute(k) return self.attributes[k] end
function methods:GetPropertyChangedSignal(k)
    if not self.signals[k] then self.signals[k]=signal() end
    return self.signals[k]
end
methods.GetAttributeChangedSignal=methods.GetPropertyChangedSignal
function methods:WaitForChild(name) return assert(self[name],name) end
function methods:IsA(k) return self.ClassName==k or k=="GuiObject" and kinds[self.ClassName] end
function methods:Destroy() self.Parent=nil end
function methods:FindFirstChildOfClass(k)
    for _,child in ipairs(self:GetChildren()) do if child:IsA(k) then return child end end
end
function methods:FindFirstChildWhichIsA(k,rec)
    for _,child in ipairs(self:GetChildren()) do
        if child:IsA(k) then return child end
        if rec then
            local o=child:FindFirstChildWhichIsA(k,true)
            if o then return o end
        end
    end
end
function methods:IsDescendantOf(other)
    return self.Parent==other or self.Parent and self.Parent:IsDescendantOf(other)
end
function methods:FireServer(...) table.insert(calls,{...}) end
function methods:GetLastInputType() return self.last or enums.UserInputType.Keyboard end
function methods:GetFocusedTextBox() return nil end
function methods:BindAction() end
function methods:SetPosition() end
function methods:SetTitle() end
function methods:Create(o,_,target)
    return {Play=function() for k,v in pairs(target) do o[k]=v end end}
end
function methods:JSONDecode(d) return type(d)=="table" and d or {} end
local Zones=dofile("src/shared/Zones.lua")
local Catalog=dofile("src/shared/Catalog.lua")
local player=object("Player")
player.PlayerGui,player.Backpack=object("PlayerGui"),object("Backpack")
local services=setmetatable({Players={LocalPlayer=player}},{__index=function(t,k) t[k]=object(k) return t[k] end})
local remote=object("AtlasNet")
remote.Action,remote.Event=object("Action"),object("Event")
services.ReplicatedStorage.AtlasNet=remote
services.ReplicatedStorage.AtlasShared=object("Shared")
services.ReplicatedStorage.AtlasShared.Zones,services.ReplicatedStorage.AtlasShared.Catalog=Zones,Catalog
local ws=object("Workspace")
ws.AtlasWorld=object("AtlasWorld")
function ws:GetServerTimeNow() return 100 end
local function advance(thread)
    local ok,err=coroutine.resume(thread)
    assert(ok,err)
end
local function run(f)
    local t=coroutine.create(f)
    table.insert(walkers,t)
    advance(t)
end
local env=setmetatable({
    game={GetService=function(_,n)return services[n] end},workspace=ws,Enum=enums,
    Instance={new=object},Color3={fromRGB=value},UDim={new=value},Vector2={new=value,zero=value(0,0)},
    UDim2={fromScale=dimensions,fromOffset=dimensions,new=dimensions},TweenInfo={new=dimensions},
    require=function(m) return m end,
    task={wait=coroutine.yield,spawn=run,defer=function(f,...)f(...)end,delay=function()end}
},{__index=_G})
math.clamp=math.clamp or function(x,min,max) return math.max(min,math.min(x,max)) end
assert(loadfile("src/client/Main.client.lua","t",env))()
local gui=assert(player.PlayerGui:FindFirstChildOfClass("ScreenGui"))
local scroll=assert(gui:FindFirstChildWhichIsA("ScrollingFrame",true))
local window=scroll.Parent
assert(window.Visible==false,"Boot should reveal the plaza")
local function key(k)services.UserInputService.InputBegan:fire({KeyCode=enums.KeyCode[k]},false)end
local function event(...)remote.Event.OnClientEvent:fire(...)end
local function textPresent(o,text)
    if o.Text==text then return true end
    for _,child in ipairs(o:GetChildren()) do if textPresent(child,text) then return true end end
    return false
end
local travelCount=0
for _,size in ipairs({{1280,720},{375,760},{770,335}}) do
    gui.AbsoluteSize=value(size[1],size[2])
    gui:GetPropertyChangedSignal("AbsoluteSize"):fire()
    for j,id in ipairs({"Traversal","Combat","AI","Systems","Hub","Workshop","Worlds","Puzzle","Physics"}) do
        key("M")
        assert(window.Visible and textPresent(window,"Island map"))
        local map=assert(scroll:FindFirstChildOfClass("Frame"))
        assert(#map:GetChildren()==9,"Route cell count")
        local pick=map:GetChildren()[j]
        pick.MouseEnter:fire()
        pick.MouseLeave:fire()
        pick.Activated:fire()
        assert(calls[#calls][1]=="Travel" and calls[#calls][2]==id,"Map callback for "..id)
        assert(not window.Visible)
        travelCount=travelCount+1
    end
end
for i,z in ipairs(Zones) do
    event("Inspect",z.id)
    assert(textPresent(window,z.name))
    event("Stamp",z.id,i)
    player.attributes.Zone=z.id
    advance(walkers[1])
end
player.attributes.OwnedJson={MeridianTrail=true}
player.attributes.Zone="Workshop"
key("I")
assert(textPresent(window,"Gear"))
assert(textPresent(window,"Equip Meridian trail   •   Tour prize"))
key("I")
assert(not window.Visible)
key("J")
assert(textPresent(window,"Journal"))
key("Escape")
event("Systems")
advance(walkers[1])
assert(textPresent(window,"Save checkpoint"))
event("Dialogue")
assert(textPresent(window,"Wayfinder"))
event("Notice","Example")
event("Hit",nil,50,true,50)
assert(textPresent(gui,"HEADSHOT   −50"))
event("Hit",nil,75,false,25)
assert(textPresent(gui,"HIT   −25"))
event("Dash",nil,1.5)
player.attributes.TrialStarted=95
advance(walkers[1])
key("H")
assert(not gui.Enabled)
key("H")
assert(gui.Enabled)
services.UserInputService.last=enums.UserInputType.Gamepad1
key("DPadUp")
assert(services.GuiService.SelectedObject and services.GuiService.SelectedObject:IsA("TextButton"))
key("ButtonB")
assert(not window.Visible)
print("Mocked HUD checks passed: "..travelCount.." map selections, eight info panels, gear, journal, dialogue, diagnostics, HUD toggle and controller focus.")

-- Only exercise camera switching and teardown. Transform math belongs to Studio.
local frame={}
local frameMeta={__mul=function() return frame end}
setmetatable(frame,frameMeta)
function frame:PointToWorldSpace(a)return a end
env.CFrame={new=function()return frame end,Angles=function()return frame end,lookAt=function()return frame end}
env.Vector3={new=value}
ws.CurrentCamera={CameraType="PlayerCamera",FieldOfView=70,CFrame="Initial",Focus="Focus",ViewportSize=value(1280,720)}
local character=object("Character")
local hum=object("Humanoid")
hum.Health,hum.MoveDirection=100,{Magnitude=0}
hum.Parent=character
player.Character=character
services.UserInputService.last=enums.UserInputType.Keyboard
local function step(dt)services.RunService.RenderStepped:fire(dt)end
key("V")
for i=1,10 do
    step(i==1 and .75 or 4)
    assert(ws.CurrentCamera.CameraType==enums.CameraType.Scriptable and not gui.Enabled)
    assert(ws.CurrentCamera.FieldOfView>=35 and ws.CurrentCamera.FieldOfView<=96)
end
step(4)
assert(ws.CurrentCamera.CameraType=="PlayerCamera" and ws.CurrentCamera.FieldOfView==70)
assert(ws.CurrentCamera.CFrame=="Initial" and ws.CurrentCamera.Focus=="Focus" and gui.Enabled)
key("V")
step(.5)
hum.MoveDirection.Magnitude=1
step(.1)
assert(ws.CurrentCamera.CameraType=="PlayerCamera" and gui.Enabled)
hum.MoveDirection.Magnitude=0
key("V")
key("ButtonB")
assert(ws.CurrentCamera.CameraType=="PlayerCamera" and gui.Enabled)
print("Mock flyover checks passed: ten shots, completion, movement cancellation and controller exit.")
