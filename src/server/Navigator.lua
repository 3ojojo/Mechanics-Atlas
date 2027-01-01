local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local TweenService = game:GetService("TweenService")
local Util = require(script.Parent.Util)
local Navigator = {}
Navigator.__index = Navigator

function Navigator.new(model, humanoid, root, frame, label, context)
    local route = Instance.new("Folder")
    route.Name, route.Parent = "NavigationRoute", context.world
    local self = setmetatable({model=model,humanoid=humanoid,root=root,frame=frame,label=label,context=context,
        route=route,running=true,paths=0,steps=0,replans=0,navVersion=0,jobVersion=0,patrol=1,
        gateOpen=false,gateBusy=false,lastGate=-math.huge,lastRequest=-math.huge}, Navigator)
    self.gate, self.face = context.get("NavigationGate"), context.get("NavigationGateLabel")
    self.gateHome, self.faceHome = self.gate.CFrame, self.face.CFrame
    self.board = context.get("NavigationDisplay").Signage.Legend
    -- The home frame is also the delivery origin. Keep :start() callable.
    self.home = frame * CFrame.new(0,4,21)
    self.goal = frame:PointToWorldSpace(Vector3.new(0,4,-23))
    self.sendPrompt = Util.prompt(context.get("AITestConsole"), "Send a delivery", "Robot route test", function(player, part)
        if not context.near(player,part) then return end
        self:request(player)
    end)
    self.gatePrompt = Util.prompt(context.get("AIGateConsole"), "Open / close barrier", "Change the robot's route", function(player, part)
        if context.near(player,part) then self:toggleGate(player) end
    end)
    self:status("Ready")
    return self
end

function Navigator:status(state)
    self.state = state
    self.model:SetAttribute("AIState",state)
    self.model:SetAttribute("PathsComputed",self.paths)
    self.model:SetAttribute("WaypointsReached",self.steps)
    self.model:SetAttribute("Replans",self.replans)
    self.context.state:SetAttribute("AIState",state)
    self.context.state:SetAttribute("AIRouteMeters",self.meters or 0)
    self.context.state:SetAttribute("AIReplans",self.replans)
    self.context.state:SetAttribute("AIGateOpen",self.gateOpen)
    self.label.Text = "PATHFINDER\n"..string.upper(state)
    self.board.Text = string.format("%s\n%s   /   %.0f STUDS\nPATHS %d   REPLANS %d",
        string.upper(state),self.gateOpen and "OPEN" or "CLOSED",self.meters or 0,self.paths,self.replans)
end

function Navigator:draw(waypoints)
    self.route:ClearAllChildren()
    local color = Color3.fromRGB(115,255,192)
    local meters = 0
    for i,point in ipairs(waypoints) do
        local pos = Vector3.new(point.Position.X,1.38,point.Position.Z)
        if i>1 then
            local prev = waypoints[i-1].Position
            local from = Vector3.new(prev.X,1.38,prev.Z)
            local length = (pos-from).Magnitude
            meters = meters + (point.Position-prev).Magnitude
            if length>.04 then
                local line = Util.part(self.route,"Computed path",Vector3.new(.18,.07,length),(pos+from)/2,color)
                line.CFrame = CFrame.lookAt((pos+from)/2,pos)
                line.Material, line.CanCollide, line.CanTouch, line.CanQuery, line.CastShadow = Enum.Material.Neon,false,false,false,false
            end
        end
        local dot = Util.part(self.route,"Waypoint",Vector3.new(.64,.08,.64),pos,color)
        dot.Material, dot.CanCollide, dot.CanTouch, dot.CanQuery, dot.CastShadow = Enum.Material.Neon,false,false,false,false
    end
    self.meters = meters
    self:status(self.state or "Routing")
end

function Navigator:gateOccupied()
    local function withinGate(position)
        local p = self.gateHome:PointToObjectSpace(position)
        return math.abs(p.X)<10 and math.abs(p.Z)<4.5 and p.Y<9
    end
    if withinGate(self.root.Position) then return true end
    for _,other in ipairs(Players:GetPlayers()) do
        local _,root = Util.character(other)
        if root and withinGate(root.Position) then return true end
    end
    return false
end

function Navigator:toggleGate(player)
    if self.gateBusy or os.clock()-self.lastGate<1.25 then return end
    local opening = not self.gateOpen
    if not opening and self:gateOccupied() then
        self.context.notice(player,"Wait for the robot and players to clear the barrier.")
        return
    end
    self.gateBusy, self.lastGate = true,os.clock()
    self.gateOpen = opening
    self.gate.CanCollide = false
    self.navVersion = self.navVersion+1
    self.face.Signage.Legend.Text = opening and "ROUTE OPEN" or "CLOSING"
    self:status(self.state)
    local shift = Vector3.new(0, opening and 10 or 0, 0)
    local timing = TweenInfo.new(.7,Enum.EasingStyle.Quad,Enum.EasingDirection.InOut)
    TweenService:Create(self.gate,timing,{CFrame=self.gateHome+shift}):Play()
    TweenService:Create(self.face,timing,{CFrame=self.faceHome+shift}):Play()
    task.delay(.72,function()
        if not self.running then return end
        -- Check again because someone can enter the gap during the animation.
        if not opening and self:gateOccupied() then
            self.gateOpen = true
            self.gate.CFrame, self.face.CFrame = self.gateHome+Vector3.new(0,10,0), self.faceHome+Vector3.new(0,10,0)
            self.context.notice(player,"Barrier reopened to keep the crossing clear.")
        end
        self.gate.CanCollide = not self.gateOpen
        self.face.Signage.Legend.Text = self.gateOpen and "ROUTE OPEN" or "ROUTE CLOSED"
        self.gateBusy = false
        self.navVersion = self.navVersion+1
        self:status(self.state)
    end)
    self.context.notice(player,opening and "Direct route open. Green lines show the computed path." or "Barrier closed. Watch the robot plan around the walls.")
end

function Navigator:request(player)
    if self.owner then self.context.notice(player,"A delivery is running. You can toggle the barrier while it moves.") return end
    if os.clock()-self.lastRequest<2 then return end
    self.owner, self.lastRequest = player,os.clock()
    self.jobVersion = self.jobVersion+1
    self.context.notice(player,"Delivery requested. The robot returns to START, then plans a path to GOAL.")
end

local function flatDistance(a,b)
    local d=a-b
    return Vector3.new(d.X,0,d.Z).Magnitude
end

function Navigator:walk(destination,job)
    local path = PathfindingService:CreatePath({AgentRadius=2.1,AgentHeight=5,AgentCanJump=false,WaypointSpacing=4})
    self.paths = self.paths+1
    local version = self.navVersion
    local ok = pcall(function() path:ComputeAsync(self.root.Position,destination) end)
    if not self.running or self.jobVersion~=job then path:Destroy() return "Cancelled" end
    if not ok or path.Status~=Enum.PathStatus.Success then
        path:Destroy()
        self:status("Replanning")
        task.wait(.45)
        return "Retry"
    end
    local points=path:GetWaypoints()
    self:draw(points)
    local nextIndex,blocked=2,false
    local connection=path.Blocked:Connect(function(index)
        if index>=nextIndex then blocked=true end
    end)
    local result="Arrived"
    for index=2,#points do
        nextIndex=index
        if not self.running or self.jobVersion~=job then result="Cancelled" break end
        if blocked or self.navVersion~=version then result="Retry" break end
        local point=points[index].Position
        local distance=flatDistance(self.root.Position,point)
        self.humanoid:MoveTo(point)
        local deadline=os.clock()+math.max(1.5,distance/self.humanoid.WalkSpeed+1.1)
        while self.running and self.jobVersion==job and not blocked and self.navVersion==version
            and os.clock()<deadline and flatDistance(self.root.Position,point)>1.65 do
            task.wait(.08)
        end
        if self.jobVersion~=job or not self.running then result="Cancelled" break end
        if blocked or self.navVersion~=version or flatDistance(self.root.Position,point)>3 then result="Retry" break end
        self.steps=self.steps+1
        self.model:SetAttribute("WaypointsReached",self.steps)
    end
    connection:Disconnect()
    path:Destroy()
    if result=="Arrived" and flatDistance(self.root.Position,destination)>3 then result="Retry" end
    if result=="Retry" then self.replans=self.replans+1 end
    return result
end

function Navigator:travel(destination,job,state)
    local deadline=os.clock()+25
    repeat
        if not self.running or self.jobVersion~=job then return false end
        self:status(state)
        if flatDistance(self.root.Position,destination)<=3 then return true end
        local result=self:walk(destination,job)
        if result=="Arrived" then return true end
        if result=="Cancelled" then return false end
        task.wait(.12)
    until os.clock()>=deadline
    self:status("Route unavailable")
    return false
end

function Navigator:start()
    task.spawn(function()
        task.wait(1)
        while self.running and self.model.Parent do
            if self.root.Position.Y < -5 or flatDistance(self.root.Position,self.home.Position)>80 or self.humanoid.Health<=0 then
                self.humanoid.Health=self.humanoid.MaxHealth
                self.model:PivotTo(self.home)
                self.root.AssemblyLinearVelocity=Vector3.zero
                self.root.AssemblyAngularVelocity=Vector3.zero
            end
            local job=self.jobVersion
            local owner=self.owner
            if owner then
                local home=self:travel(self.home.Position,job,"Returning to start")
                local arrived=home and self:travel(self.goal,job,"Delivery")
                if self.jobVersion==job then
                    if arrived then
                        self:status("Delivery complete")
                        if self.context.accounts[owner] and owner.Parent==Players then
                            self.context.mark(owner,"AI")
                            self.context.notice(owner,"Robot reached GOAL using the displayed path. Toggle the barrier and compare another delivery.")
                        end
                    elseif self.context.accounts[owner] then
                        self.context.notice(owner,"The robot could not reach the goal. Clear its route and send another delivery.")
                    end
                    self.owner=nil
                    task.wait(1.2)
                end
            else
                local destination=self.patrol==1 and self.goal or self.home.Position
                local arrived=self:travel(destination,job,"Patrol")
                if arrived then self.patrol=self.patrol==1 and 2 or 1 end
                task.wait(.65)
            end
        end
    end)
end

function Navigator:forget(player)
    if self.owner==player then self.owner=nil self.jobVersion=self.jobVersion+1 end
end

function Navigator:destroy()
    self.running=false
    self.jobVersion=self.jobVersion+1
    self.sendPrompt:Destroy()
    self.gatePrompt:Destroy()
    if self.route.Parent then self.route:Destroy() end
    if self.model.Parent then self.model:Destroy() end
end

return Navigator
