-- Cosmetic work lives on the client. None of the moving props is a collision surface.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Http = game:GetService("HttpService")
local Prompts = game:GetService("ProximityPromptService")
local player = Players.LocalPlayer
local world = workspace:WaitForChild("AtlasWorld")
local net = RS:WaitForChild("AtlasNet")
local event = net:WaitForChild("Event")
local zones = require(RS:WaitForChild("AtlasShared"):WaitForChild("Zones"))
local teal, honey = Color3.fromRGB(107,255,232), Color3.fromRGB(255,205,105)
local V, F, R = Vector3.new, CFrame.new, CFrame.Angles
local found = {}
local function get(name)
    local part = found[name]
    if part and part.Parent then return part end
    part = world:FindFirstChild(name,true)
    found[name] = part
    return part
end

local function effect(cf,size,color)
    local p = Instance.new("Part")
    p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = "AtlasFX",true,false,false,false,false
    p.Size, p.CFrame, p.Color, p.Material = size,cf,color,Enum.Material.Neon
    p.Parent = workspace
    return p
end
local function burst(at,color,amount,radius)
    for i = 1,amount do
        local a = 6.283*i/amount
        local direction = V(math.cos(a),.2+(i%4)*.36,math.sin(a))
        local cf = F(at) * R(a,.41,a)
        local spark = effect(cf, V(.16,.54,.16),i%3==0 and honey or color)
        Tween:Create(spark,TweenInfo.new(.44,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
            {CFrame=cf+direction*radius,Size=V(.06,.06,.06),Transparency=1}):Play()
        Debris:AddItem(spark,.52)
    end
end
local function aimAtLanding(frame)
    local camera = workspace.CurrentCamera
    if not camera or camera.CameraType == Enum.CameraType.Scriptable then return end
    local p = frame.Position
    local hub = p.X*p.X+p.Z*p.Z < 2000
    local eye = p - frame.LookVector*(hub and 10 or 8) + V(0,hub and 4.2 or 4.8,0)
    camera.CFrame = CFrame.lookAt(eye,hub and V(0,10.5,0) or p+frame.LookVector*6+V(0,1.5,0))
end
local function dash(cf)
    for i = 1,7 do
        local a = i*math.pi*2/7
        local start = cf*F(math.cos(a)*1.42,math.sin(a)*1.82,.5)
        local streak = effect(start,V(.085,.085,1.16),i%2==0 and teal or honey)
        Tween:Create(streak,TweenInfo.new(.23),{CFrame=start*F(0,0,-6),Size=V(.03,.03,10.5),Transparency=1}):Play()
        Debris:AddItem(streak,.28)
    end
end
event.OnClientEvent:Connect(function(kind,a,b,headshot)
    if kind=="Face" then aimAtLanding(a)
    elseif kind=="Gate" then burst(b,teal,12,4.1)
    elseif kind=="Gather" then burst(a,b,10,2.8)
    elseif kind=="Switch" then burst(a,b=="Wrong" and Color3.fromRGB(255,122,92) or teal,8,2.7)
    elseif kind=="Dash" then dash(a)
    elseif kind=="Hit" then burst(a,(b==0 or headshot) and honey or teal,b==0 and 17 or (headshot and 10 or 6),b==0 and 3.8 or 1.55)
    elseif kind=="Stamp" then
        local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if root then burst(root.Position-V(0,1,0),honey,17,4) end
    end
end)

local hover = Instance.new("Highlight")
hover.FillTransparency, hover.OutlineTransparency = .91, .1
hover.FillColor, hover.OutlineColor = honey, honey
hover.DepthMode, hover.Enabled = Enum.HighlightDepthMode.Occluded, false
hover.Parent = workspace
local currentPrompt
Prompts.PromptShown:Connect(function(prompt)
    local part = prompt.Parent
    if not part or not part:IsDescendantOf(world) or not part:IsA("BasePart") then return end
    currentPrompt = prompt
    hover.Adornee = part.Name=="HumanoidRootPart" and part.Parent or part
    hover.Enabled = true
end)
Prompts.PromptHidden:Connect(function(prompt)
    if currentPrompt==prompt then hover.Enabled = false currentPrompt = nil end
end)

local function progress()
    local ok,done = pcall(function() return Http:JSONDecode(player:GetAttribute("StationsJson") or "{}") end)
    if not ok or type(done)~="table" then return end
    for i,zone in ipairs(zones) do
        local gem = get("Progress"..i)
        if gem then
            gem.Color = done[zone.id] and Color3.fromRGB(table.unpack(zone.color)) or Color3.fromRGB(84,104,119)
            gem.Material = done[zone.id] and Enum.Material.Neon or Enum.Material.SmoothPlastic
        end
    end
    local step = player:GetAttribute("PuzzleIndex") or 0
    for i = 1,3 do
        local part = get("Switch"..i)
        if part then
            local hit = (i==2 and step>=1) or (i==1 and step>=2)
            part.Color = hit and honey or Color3.fromRGB(143,232,158)
        end
    end
    local n = player:GetAttribute("TrialCheckpoint") or 0
    for i=1,5 do
        local gate = get("TrialGate"..i)
        if gate then
            gate.Transparency = i<=n and .98 or ((i==n+1 and (player:GetAttribute("TrialStarted") or 0)>0) and .63 or .9)
        end
    end
end
for _,name in ipairs({"StationsJson","PuzzleIndex","TrialStarted","TrialCheckpoint"}) do
    player:GetAttributeChangedSignal(name):Connect(progress)
end

local moving, orbit, balloons = {}, {}, {}
local function register(child)
    if child:IsA("Model") and child.PrimaryPart then
        local model = {item=child,home=child:GetPivot()}
        local i = tonumber(child.Name:match("^Orbit(%d+)$"))
        if i then orbit[i]=model
        elseif child.Name=="RotorWind" then moving.rotor=model
        elseif child.Name:match("^FloatBalloon") then balloons[child.Name]=model end
    end
end
for _,child in ipairs(world:GetChildren()) do register(child) end
world.ChildAdded:Connect(function(child) task.defer(register,child) end)
local pickup, petals = {}, {}
local function cacheDetails()
    for _,kind in ipairs({"OreNode","CircuitNode","VaultCrystal"}) do
        local count = kind=="VaultCrystal" and 1 or 4
        for i=1,count do
            local item = get(count==1 and kind or kind..i)
            if item and not pickup[item] then pickup[item]={home=item.CFrame,phase=i*.8} end
        end
    end
    for _,child in ipairs(world:GetChildren()) do register(child) end
    progress()
end
cacheDetails()
task.delay(2,cacheDetails)
local garden = V(zones[7].position[1],0,zones[7].position[2])
local nearGarden=false
local function gardenAir(active)
    if active==nearGarden then return end
    nearGarden=active
    if not active then
        for _,part in ipairs(petals) do part:Destroy() end
        table.clear(petals)
    else
        for i=1,26 do
            local p=effect(F(garden),V(.36,.08,.22),i%2==0 and Color3.fromRGB(255,156,180) or Color3.fromRGB(255,229,167))
            p.Transparency=.21
            petals[i]=p
        end
    end
end
local elapsed=0
RunService.Heartbeat:Connect(function(dt)
    elapsed=elapsed+dt
    if elapsed < 1/30 then return end
    elapsed=0
    local camera = workspace.CurrentCamera
    if not camera then return end
    local cp = camera.CFrame.Position
    local t = os.clock()
    if cp.Magnitude < 175 then
        for i,m in pairs(orbit) do
            local speed = i==1 and .23 or (i==2 and -.31 or .17)
            m.item:PivotTo(F(m.home.Position)*R(0,t*speed,0)*m.home.Rotation*R(0,t*.37,0))
        end
    end
    local rotor=moving.rotor
    if rotor and (cp-rotor.home.Position).Magnitude<300 then rotor.item:PivotTo(rotor.home*R(0,0,-t*.61)) end
    for _,m in pairs(balloons) do
        local phase=t*.23+m.home.Position.X
        m.item:PivotTo(m.home*F(math.sin(phase*.5)*4,math.sin(phase)*2.7,0)*R(0,0,.03*math.sin(phase)))
    end
    for part,m in pairs(pickup) do
        if part.Parent and (cp-m.home.Position).Magnitude<110 then
            part.CFrame = F(m.home.Position+V(0,.39+.37*math.sin(t*1.77+m.phase),0))*R(0,t*.81,0)*m.home.Rotation
        end
    end
    gardenAir((cp-garden).Magnitude<84)
    for i,p in ipairs(petals) do
        local phase = t + i*2.31
        p.CFrame=F(garden+V(28*math.sin(i*17)+2*math.sin(phase),1.6+(i*7-t*1.41)%14,27*math.cos(i*5.7)+math.cos(phase)*3))*R(phase,phase*.45,phase*.72)
    end
end)
task.spawn(function()
    while not player:GetAttribute("AtlasReady") do task.wait(.1) end
    local char=player.Character or player.CharacterAdded:Wait()
    local root=char:WaitForChild("HumanoidRootPart",8)
    if root and (root.Position-V(0,5,31)).Magnitude<4 then aimAtLanding(F(0,5,31)) end
    progress()
end)
