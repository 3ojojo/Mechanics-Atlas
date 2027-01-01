-- Small Lua test double for the place integration test. No path solver, physics,
-- streaming, rendering, real input or network. Objects come from the built XML.
local function signal()
    local callbacks={}
    local s={}
    function s:Connect(fn)
        local i=#callbacks+1
        callbacks[i]=fn
        return {Disconnect=function() callbacks[i]=function() end end}
    end
    function s:fire(...)
        for _,fn in ipairs(callbacks) do fn(...) end
    end
    return s
end

local vectors,frames={},{}
local function V(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},vectors) end
local function F(x,y,z)
    return setmetatable({Position=type(x)=="table" and x or V(x,y,z),yaw=0},frames)
end
local function yaw(angle)
    local frame=F()
    frame.yaw=angle
    return frame
end
local function rotate(v,a)
    local c,s=math.cos(a),math.sin(a)
    return V(c*v.X+s*v.Z,v.Y,-s*v.X+c*v.Z)
end
function vectors.__add(a,b) return V(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
function vectors.__sub(a,b) return V(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
function vectors.__mul(a,b) return V(a.X*b,a.Y*b,a.Z*b) end
function vectors.__div(a,b) return a*(1/b) end
function vectors.__index(v,k)
    if k=="Magnitude" then return math.sqrt(v.X^2+v.Y^2+v.Z^2) end
    if k=="Unit" then return v/v.Magnitude end
    if k=="Lerp" then return function(a,b,t) return a+(b-a)*t end end
end
function frames.__add(a,v) local f=F(a.Position+v) f.yaw=a.yaw return f end
function frames.__sub(a,v) return a+(v*-1) end
function frames.__mul(a,b)
    local f=a+rotate(b.Position,a.yaw)
    f.yaw=a.yaw+b.yaw
    return f
end
function frames.__index(f,k)
    if k=="LookVector" then return rotate(V(0,0,-1),f.yaw) end
    if k=="Rotation" then return yaw(f.yaw) end
    return frames[k]
end
function frames:PointToWorldSpace(v) return self.Position+rotate(v,self.yaw) end
function frames:PointToObjectSpace(v) return rotate(v-self.Position,-self.yaw) end
function frames:VectorToWorldSpace(v) return rotate(v,self.yaw) end
local function tuple(...) return {...} end
local enum=setmetatable({},{__index=function(t,k)
    local group=setmetatable({},{__index=function(_,v)return k.."."..v end})
    t[k]=group
    return group
end})

local events={}
for k in ("Triggered Activated Touched Died ChildAdded DescendantAdded DescendantRemoving CharacterAdded "..
    "PlayerAdded PlayerRemoving OnServerEvent OnClientEvent Heartbeat RenderStepped InputBegan "..
    "WindowFocusReleased MouseEnter MouseLeave SelectionGained SelectionLost PromptShown PromptHidden"):gmatch("%S+") do
    events[k]=true
end
local function createRuntime(rows,failNavigation)
    local rt={now=100,pending={},warnings={},actions={},sent={},outputs={},paths={}}
    local function resume(thread,...)
        local ok,delay=coroutine.resume(thread,...)
        if not ok then error(debug.traceback(thread,tostring(delay)),0) end
        if coroutine.status(thread)=="suspended" then
            table.insert(rt.pending,{at=rt.now+(delay or .01),thread=thread})
        end
        return thread
    end
    local task={wait=coroutine.yield}
    function task.spawn(fn,...) return resume(coroutine.create(fn),...) end
    function task.delay(dt,fn,...)
        local args=table.pack(...)
        table.insert(rt.pending,{at=rt.now+dt,thread=coroutine.create(function() fn(table.unpack(args,1,args.n)) end)})
    end
    function task.defer(fn,...) task.delay(0,fn,...) end
    function rt:advance(seconds)
        local stop=self.now+seconds
        for _=1,2000 do
            local j
            for i,e in ipairs(self.pending) do
                if e.at<=stop and (not j or e.at<self.pending[j].at) then j=i end
            end
            if not j then self.now=stop return end
            local job=table.remove(self.pending,j)
            self.now=job.at
            resume(job.thread)
        end
        error("Timed out running scheduled callbacks")
    end
    local methods,meta={},{}
    local function object(class,parent,name)
        local o=setmetatable({_kids={},_attr={},_signals={},_props={Name=name or class,ClassName=class}},meta)
        if class=="Part" or class=="SpawnLocation" then
            o.CFrame=F()
            o.AssemblyLinearVelocity,o.AssemblyAngularVelocity=V(),V()
            o.AssemblyMass=1
        elseif class=="Humanoid" then
            o.Health,o.MaxHealth,o.MoveDirection=100,100,V()
        elseif class=="ProximityPrompt" or class=="ScreenGui" or class=="Frame" then
            o.Enabled=true
            o.AbsoluteSize=V(1280,720)
        end
        if parent then o.Parent=parent end
        return o
    end
    function meta.__index(t,k)
        if methods[k] then return methods[k] end
        local v=t._props[k]
        if v~=nil then return v end
        if events[k] then t._props[k]=signal() return t._props[k] end
        for _,child in ipairs(t._kids) do if child.Name==k then return child end end
    end
    function meta.__newindex(t,k,v)
        local p=t._props
        if p[k]==v then return end
        if k=="Parent" then
            if p.Parent then
                local children=p.Parent._kids
                for i,c in ipairs(children) do if c==t then table.remove(children,i) break end end
            end
            p.Parent=v
            if v then
                table.insert(v._kids,t)
                if v._props.ChildAdded then v.ChildAdded:fire(t) end
            end
        elseif k=="CFrame" then p.CFrame,p.Position=v,v.Position
        elseif k=="Position" and p.CFrame then p.Position,p.CFrame=v,F(v)
        else p[k]=v end
        if t._signals[k] then t._signals[k]:fire() end
    end
    function methods:GetChildren() return {table.unpack(self._kids)} end
    function methods:GetDescendants()
        local all={}
        local function visit(parent)
            for _,c in ipairs(parent._kids) do all[#all+1]=c visit(c) end
        end
        visit(self)
        return all
    end
    function methods:FindFirstChild(name,recursive)
        for _,c in ipairs(self._kids) do if c.Name==name then return c end end
        if recursive then
            for _,c in ipairs(self._kids) do
                local item=c:FindFirstChild(name,true)
                if item then return item end
            end
        end
    end
    function methods:WaitForChild(name) return assert(self:FindFirstChild(name),self.Name.." missing "..name) end
    function methods:FindFirstChildOfClass(class)
        for _,c in ipairs(self._kids) do if c.ClassName==class then return c end end
    end
    function methods:FindFirstAncestorOfClass(class)
        local p=self.Parent
        while p do if p.ClassName==class then return p end p=p.Parent end
    end
    function methods:IsA(class)
        local k=self.ClassName
        return class==k or class=="BasePart" and (k=="Part" or k=="SpawnLocation") or
            class=="GuiObject" and (k=="Frame" or k=="TextLabel" or k=="TextButton" or k=="ScrollingFrame")
    end
    function methods:IsDescendantOf(parent)
        return self.Parent==parent or self.Parent and self.Parent:IsDescendantOf(parent)
    end
    function methods:GetPropertyChangedSignal(k)
        self._signals[k]=self._signals[k] or signal()
        return self._signals[k]
    end
    function methods:GetAttributeChangedSignal(k) return self:GetPropertyChangedSignal("attr_"..k) end
    function methods:SetAttribute(k,v)
        if self._attr[k]==v then return end
        self._attr[k]=v
        local s=self._signals["attr_"..k]
        if s then s:fire() end
    end
    function methods:GetAttribute(k) return self._attr[k] end
    function methods:Destroy()
        self:ClearAllChildren()
        self.Parent=nil
    end
    function methods:ClearAllChildren() while self._kids[1] do self._kids[1]:Destroy() end end
    function methods:PivotTo(frame) self.PrimaryPart.CFrame=frame end
    function methods:GetPivot() return self.PrimaryPart.CFrame end
    function methods:SetNetworkOwner() assert(not self.Anchored) end
    function methods:MoveTo(p) self.Parent.PrimaryPart.Position=p end
    function methods:EquipTool(t)
        assert(t:IsA("Tool") and t:FindFirstChild("Handle"))
        t.Parent=self.Parent
    end
    function methods:ApplyImpulse(v) self.AssemblyLinearVelocity=self.AssemblyLinearVelocity+v/self.AssemblyMass end
    function methods:FireServer(...)
        table.insert(rt.sent,{...})
        self.OnServerEvent:fire(rt.player,...)
    end
    function methods:FireClient(player,...)
        table.insert(rt.outputs,{player=player,...})
        if player==rt.player then self.OnClientEvent:fire(...) end
    end
    function methods:FireAllClients(...) self.OnClientEvent:fire(...) end
    function methods:BindAction(name,fn,touch,...)
        for _,code in ipairs({...}) do rt.actions[code]={name=name,fn=fn,touch=touch} end
    end
    function methods:SetTitle() end
    function methods:SetPosition() end
    function methods:GetLastInputType() return enum.UserInputType.Keyboard end
    function methods:GetFocusedTextBox() return nil end
    function methods:GetMouseLocation() return V(540,360) end
    function methods:ViewportPointToRay() return {Origin=self.CFrame.Position,Direction=V(0,0,-1)} end
    function methods:Raycast() return rt.hit end
    function methods:GetServerTimeNow() return rt.now end
    function methods:GetTextSize(text,fontSize) return V(#text*fontSize*.6,fontSize) end
    function methods:Create(o,_,properties)
        return {Play=function() for k,v in pairs(properties) do o[k]=v end end,Cancel=function() end}
    end
    function methods:AddItem(item,dt) task.delay(dt,function() item:Destroy() end) end
    function methods:JSONEncode(t)
        local data={}
        for k,v in pairs(t) do data[k]=v end
        return data
    end
    function methods:JSONDecode(t) return type(t)=="table" and t or {} end
    function methods:CreatePath()
        -- Return two supplied waypoints. The test checks the requested endpoints only.
        local path={Status=enum.PathStatus.Success,Blocked=signal()}
        function path:ComputeAsync(from,to)
            table.insert(rt.paths,{from=from,to=to})
            self.points={{Position=from},{Position=to}}
        end
        function path:GetWaypoints() return self.points end
        function path:Destroy() self.destroyed=true end
        return path
    end
    local game=object("DataModel")
    local nodes={[0]=game}
    for i,r in ipairs(rows) do
        local o=object(r[2],assert(nodes[r[1]]),r[3])
        nodes[i]=o
        if o:IsA("BasePart") then
            o.CFrame=F(r[4],r[5],r[6])*yaw(r[10])
            o.Size=V(r[7],r[8],r[9])
            o.CanTouch,o.CanCollide,o.Anchored=r[11],r[12],r[13]
        elseif o:IsA("TextLabel") then
            o.Text,o.TextColor3=r[4],V(1,1,1)
        elseif r[4] then o.Source=r[4] end
    end
    function game:GetService(key) return self:FindFirstChild(key) or object(key,self) end
    function game:BindToClose(fn) rt.shutdown=fn end
    local workspace=game.Workspace
    workspace.Gravity=196.2
    workspace.CurrentCamera=workspace.Camera
    workspace.Camera.CFrame=F(0,8,40)
    workspace.Camera.ViewportSize=V(1280,720)
    local players=game:GetService("Players")
    function players:GetPlayers() return self:GetChildren() end
    function players:GetPlayerFromCharacter(c)
        for _,p in ipairs(self._kids) do if p.Character==c then return p end end
    end
    function rt:character(player)
        local model=object("Model",workspace,player.Name)
        model.PrimaryPart=object("Part",model,"HumanoidRootPart")
        object("Humanoid",model)
        object("Part",model,"Head")
        player.Character=model
        player.CharacterAdded:fire(model)
        return model
    end
    function rt:add(name)
        local player=object("Player",players,name)
        object("PlayerGui",player)
        object("Backpack",player)
        if not rt.player then rt.player=player players.LocalPlayer=player end
        rt:character(player)
        players.PlayerAdded:fire(player)
        return player
    end
    local loaded={}
    local runtimeMath=setmetatable({clamp=function(x,a,b) return math.min(b,math.max(a,x)) end},{__index=math})
    local env=setmetatable({math=runtimeMath,
        game=game,workspace=workspace,Enum=enum,Instance={new=object},task=task,
        os={clock=function() return rt.now end,time=os.time},
        warn=function(s) table.insert(rt.warnings,s) end,
        Vector3={new=V,zero=V()},Vector2={new=V,zero=V()},
        CFrame={new=F,Angles=function(_,a)return yaw(a)end,lookAt=function(a)return F(a) end},
        Color3={new=V,fromRGB=V},TweenInfo={new=tuple},RaycastParams={new=tuple},
        UDim2={fromScale=tuple,fromOffset=tuple,new=tuple},UDim={new=tuple},
        NumberSequence={new=tuple},ColorSequence={new=tuple},ColorSequenceKeypoint={new=tuple},
        typeof=function(x) return getmetatable(x)==vectors and "Vector3" or type(x) end
    },{__index=_G})
    function rt:execute(script)
        local scope=setmetatable({script=script},{__index=env})
        return assert(load(script.Source,"@"..script.Name,"t",scope))()
    end
    function env.require(m)
        assert(m and m:IsA("ModuleScript"),"Expected a packaged ModuleScript")
        if not loaded[m] then
            loaded[m]=rt:execute(m)
            if failNavigation and m.Name=="Navigator" then
                loaded[m].start=function() error("Injected navigation startup error") end
            end
        end
        return loaded[m]
    end
    function rt:input(code,state)
        local a=assert(self.actions[enum.KeyCode[code]],"Unbound key "..code)
        return a.fn(a.name,enum.UserInputState[state])
    end
    rt.game,rt.world,rt.services=game,workspace.AtlasWorld,env
    return rt
end
return createRuntime
