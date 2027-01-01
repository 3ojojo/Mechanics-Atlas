local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("AtlasShared")
local Zones = require(shared:WaitForChild("Zones"))
local Catalog = require(shared:WaitForChild("Catalog"))
local net = ReplicatedStorage:WaitForChild("AtlasNet")
local action, event = net:WaitForChild("Action"), net:WaitForChild("Event")
local zonesById = {}
for _, zone in ipairs(Zones) do zonesById[zone.id] = zone end

local colors = {
    background=Color3.fromRGB(12,32,44),panel=Color3.fromRGB(24,51,66),
    ink=Color3.fromRGB(255,249,231),muted=Color3.fromRGB(180,207,214),
    cyan=Color3.fromRGB(100,239,212),gold=Color3.fromRGB(255,196,101),
    edge=Color3.fromRGB(73,110,121),slot=Color3.fromRGB(36,69,82)
}
local GuiService=game:GetService("GuiService")
local gui = Instance.new("ScreenGui")
gui.Name,gui.ResetOnSpawn,gui.DisplayOrder="MechanicsAtlasHUD",false,20
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
gui.Parent=player:WaitForChild("PlayerGui")
local px,unit=UDim2.fromOffset,UDim2.fromScale
local function round(o,r)
    local a=Instance.new("UICorner")
    a.CornerRadius,a.Parent=UDim.new(0,r),o
end
local function outline(o,c,t)
    local a=Instance.new("UIStroke")
    a.ApplyStrokeMode,a.Color,a.Transparency=Enum.ApplyStrokeMode.Border,c,t or 0
    a.Thickness,a.Parent=1.15,o
    return a
end
local function tween(o,sec,props)
    local a=TweenService:Create(o,TweenInfo.new(sec,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),props)
    a:Play()
    return a
end
local function frame(parent,size,pos,c,r)
    local o=Instance.new("Frame")
    o.Size,o.Position,o.BackgroundColor3,o.BorderSizePixel=size,pos,c or colors.panel,0
    if r~=0 then round(o,r or 12) end
    o.Parent=parent
    return o
end
local function label(parent,value,size,pos,fontSize,c,weight,center)
    local o=Instance.new("TextLabel")
    o.Size,o.Position,o.Text=size,pos,value
    o.Font,o.TextSize=weight or Enum.Font.GothamMedium,fontSize or 15
    o.TextColor3,o.BackgroundTransparency=c or colors.ink,1
    o.TextXAlignment=center and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
    o.TextYAlignment,o.TextTruncate=Enum.TextYAlignment.Center,Enum.TextTruncate.AtEnd
    o.Parent=parent
    return o
end
local function button(parent,value,size,pos,cb,col)
    local o=Instance.new("TextButton")
    local fill=col or colors.slot
    o.Size,o.Position,o.Text=size,pos,value
    o.BackgroundColor3,o.TextColor3=fill,colors.ink
    o.TextSize,o.Font,o.BorderSizePixel=14,Enum.Font.GothamBold,0
    o.AutoButtonColor=false
    o.Parent=parent
    round(o,9)
    local edge=outline(o,colors.edge,.55)
    local function over(active)
        tween(o,.13,{BackgroundColor3=active and fill:Lerp(colors.cyan,.2) or fill})
        tween(edge,.13,{Transparency=active and 0 or .55,Color=active and colors.cyan or colors.edge})
    end
    o.MouseEnter:Connect(function() over(true) end)
    o.MouseLeave:Connect(function() over(false) end)
    o.SelectionGained:Connect(function() over(true) end)
    o.SelectionLost:Connect(function() over(false) end)
    o.Activated:Connect(cb)
    return o
end
local function panel(parent,size,pos)
    local a=frame(parent,size,pos,colors.background,14)
    a.BackgroundTransparency=.055
    outline(a,colors.edge,.21)
    return a
end
local function wrap(o)
    o.TextWrapped,o.TextTruncate=true,Enum.TextTruncate.None
    return o
end
local function constrain(o,w,h)
    local c=Instance.new("UISizeConstraint")
    c.MaxSize,c.Parent=Vector2.new(w,h),o
end
local function attr(id,default)
    local x=player:GetAttribute(id)
    if x==nil then return default end
    return x
end
local function data(id)
    local ok,result=pcall(function() return HttpService:JSONDecode(attr(id,"{}")) end)
    return ok and type(result)=="table" and result or {}
end
local bold=Enum.Font.GothamBold
local function tint(zone) return zone and Color3.fromRGB(table.unpack(zone.color)) or colors.cyan end
local openPanel
local hud=panel(gui,px(324,110),px(14,12))
local crest=frame(hud,px(23,23),px(17,18),colors.gold,4)
crest.Rotation=45
local center=frame(crest,px(13,13),px(5,5),colors.background,3)
frame(center,px(5,5),px(4,4),colors.gold,1)
local areaName=label(hud,"Meridian Plaza",px(248,24),px(52,9),18,colors.ink,bold)
local atlasName=label(hud,"MECHANICS  ATLAS",px(218,15),px(52,32),10,colors.cyan,bold)
local hint=wrap(label(hud,"",UDim2.new(1,-32,0,34),px(16,50),13,colors.muted))
local staminaTrack=frame(hud,UDim2.new(1,-116,0,6),px(16,91),colors.slot,4)
local staminaBar=frame(staminaTrack,unit(1,1),unit(0,0),colors.cyan,4)
local dashTag=label(hud,"Q   DASH",px(85,19),UDim2.new(1,-96,0,84),11,colors.cyan,bold,true)
local wallet=panel(gui,px(172,62),UDim2.new(1,-14,0,12))
wallet.AnchorPoint=Vector2.new(1,0)
local coin=frame(wallet,px(13,13),px(14,16),colors.gold,3)
coin.Rotation=45
local money=label(wallet,"0",px(66,24),px(35,10),16,colors.gold,bold)
local count=label(wallet,"0 / 8",px(52,24),px(109,10),13,colors.ink,bold,true)
local slots={}
for i=1,8 do
    slots[i]=frame(wallet,px(14,6),px(12+(i-1)*19,42),colors.slot,3)
end
local dock=panel(gui,px(304,53),UDim2.new(0,14,1,-14))
dock.AnchorPoint=Vector2.new(0,1)
local shortcut={}
for i,info in ipairs({{"Map","M","Map"},{"Gear","I","Inventory"},{"Journal","J","Journal"}}) do
    local item=button(dock,"",px(92,39),px(7+99*(i-1),7),function() openPanel(info[3]) end,i==1 and Color3.fromRGB(22,94,94) or colors.panel)
    shortcut[i]={btn=item,short=info[1],long=info[2].."   "..info[1]}
end
local screen=frame(gui,unit(1,1),unit(0,0),colors.background,0)
screen.BackgroundTransparency,screen.Visible,screen.Active,screen.ZIndex=.42,false,true,3
local window=panel(screen,UDim2.new(1,-22,1,-24),unit(.5,.5))
window.BackgroundTransparency=0
window.AnchorPoint,window.Visible=Vector2.new(.5,.5),false
constrain(window,614,570)
local windowScale=Instance.new("UIScale")
windowScale.Parent=window
local title=label(window,"",UDim2.new(1,-88,0,30),px(19,12),21,colors.ink,bold)
local subtitle=wrap(label(window,"",UDim2.new(1,-36,0,35),px(19,46),13,colors.muted))
local function close()
    window.Visible,screen.Visible=false,false
    if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(window) then GuiService.SelectedObject=nil end
end
local dismiss=button(window,"×",px(38,34),UDim2.new(1,-50,0,10),close)
dismiss.TextSize=23
local scroll=Instance.new("ScrollingFrame")
scroll.Size,scroll.Position=UDim2.new(1,-29,1,-100),px(17,88)
scroll.BackgroundTransparency,scroll.BorderSizePixel=1,0
scroll.ScrollBarThickness,scroll.ScrollBarImageColor3=3,colors.edge
scroll.CanvasSize,scroll.AutomaticCanvasSize=px(0,0),Enum.AutomaticSize.Y
scroll.Parent=window
local list=Instance.new("UIListLayout")
list.Padding,list.SortOrder,list.Parent=UDim.new(0,10),Enum.SortOrder.LayoutOrder,scroll
local pad=Instance.new("UIPadding")
pad.PaddingBottom,pad.PaddingRight,pad.Parent=UDim.new(0,12),UDim.new(0,8),scroll
local order,activePanel,activePayload=0,"Map",nil
local diagnosticLabel
local function row(item)
    order=order+1
    item.LayoutOrder=order
    return item
end
local function text(value,size,c)
    local item=row(wrap(label(scroll,value,UDim2.new(1,-4,0,0),unit(0,0),size or 15,c,(size or 15)>16 and bold or nil)))
    item.AutomaticSize,item.TextYAlignment=Enum.AutomaticSize.Y,Enum.TextYAlignment.Top
    return item
end
local function control(value,cb,c)
    return row(wrap(button(scroll,value,UDim2.new(1,-4,0,45),px(0,0),cb,c)))
end
local function travel(id)
    close()
    action:FireServer("Travel",id)
end
-- Opt-in flyover. Only the local camera changes. Movement always cancels.
local startTour,stopTour
local touring=false
do
    local tour=Instance.new("ScreenGui")
    tour.Name,tour.Enabled,tour.ResetOnSpawn,tour.DisplayOrder="AtlasFlyover",false,false,22
    tour.Parent=player:WaitForChild("PlayerGui")
    local caption=panel(tour,UDim2.new(1,-32,0,62),UDim2.new(.5,0,1,-24))
    constrain(caption,442,62)
    caption.AnchorPoint=Vector2.new(.5,1)
    local credit=label(caption,"",UDim2.new(1,-106,0,16),px(15,9),11,colors.gold,bold)
    local heading=label(caption,"",UDim2.new(1,-102,0,25),px(15,25),17,colors.ink,bold)
    local leave=button(caption,"Exit",px(70,40),UDim2.new(1,-81,0,10),function() stopTour() end)
    local progress=frame(caption,px(0,3),UDim2.new(0,9,1,-3),colors.cyan,2)
    local veil=frame(tour,unit(1,1),unit(0,0),colors.background,0)
    veil.ZIndex=4
    local live,oldCamera
    stopTour=function()
        if not touring then return end
        touring=false
        if live then live:Disconnect() live=nil end
        if GuiService.SelectedObject==leave then GuiService.SelectedObject=nil end
        if oldCamera and workspace.CurrentCamera==oldCamera.camera then
            local camera=oldCamera.camera
            camera.CFrame,camera.Focus=oldCamera.view,oldCamera.focus
            camera.FieldOfView,camera.CameraType=oldCamera.fov,oldCamera.mode
        end
        oldCamera=nil
        tour.Enabled,gui.Enabled=false,true
    end
    startTour=function()
        if touring then stopTour() return end
        local cam=workspace.CurrentCamera
        if not cam or cam.CameraType==Enum.CameraType.Scriptable or UserInputService.VREnabled then return end
        close()
        -- Each shot has a start and end offset in the island's own space, a focus and vertical FOV.
        local V=Vector3.new
        local shots={
            {V(42,37,54),V(53,37,43),V(0,12,0),41},
            {V(20,30,32),V(10,27,31),V(-3,7,-8),59},
            {V(-19,17,31),V(-10,13,32),V(0,10,-9),56},
            {V(-19,34,32),V(-7,31,33),V(0,14,-8),67},
            {V(11,22,34),V(18,19,32),V(0,13,-10),61},
            {V(19,33,32),V(8,32,31),V(0,17,-10),69},
            {V(17,17,31),V(8,16,31),V(0,16,-8),66},
            {V(11,13,31),V(0,9,29),V(0,8,-11),54},
            {V(-17,34,31),V(-8,33,32),V(-2,20,-12),69},
            {V(104,345,312),V(133,355,289),V(0,-14,14),52},
        }
        for i,zone in ipairs(Zones) do
            local frame=CFrame.new(zone.position[1],0,zone.position[2])*CFrame.Angles(0,zone.yaw,0)
            for j=1,3 do shots[i+1][j]=frame:PointToWorldSpace(shots[i+1][j]) end
        end
        oldCamera={camera=cam,mode=cam.CameraType,view=cam.CFrame,focus=cam.Focus,fov=cam.FieldOfView}
        local character=player.Character
        local elapsed=0
        local duration=4
        touring=true
        cam.CameraType=Enum.CameraType.Scriptable
        gui.Enabled,tour.Enabled=false,true
        if tostring(UserInputService:GetLastInputType()):find("Gamepad") then GuiService.SelectedObject=leave end
        live=RunService.RenderStepped:Connect(function(dt)
            elapsed=elapsed+dt
            local index=1+math.floor(elapsed/duration)
            local shot=shots[index]
            local humanoid=character and character:FindFirstChildOfClass("Humanoid")
            if not shot or workspace.CurrentCamera~=cam or character~=player.Character or not humanoid
                or humanoid.Health<=0 or humanoid.MoveDirection.Magnitude>.05 then stopTour() return end
            local f=(elapsed%duration)/duration
            local aspect=cam.ViewportSize.X/math.max(1,cam.ViewportSize.Y)
            cam.FieldOfView=math.clamp(shot[4]+math.max(0,1.67-aspect)*24,35,96)
            cam.Focus=CFrame.new(shot[3])
            cam.CFrame=CFrame.lookAt(shot[1]:Lerp(shot[2],f),shot[3])
            veil.BackgroundTransparency=math.min(1,math.min(f,1-f)*21)
            local zone=Zones[index-1]
            credit.Text=zone and string.format("ISLAND    %02d   /   08",index-1) or "MECHANICS  ATLAS"
            heading.Text=zone and zone.name or (index==1 and "Meridian Plaza" or "Tideglass Coast")
            progress.Size=UDim2.new(elapsed/(duration*#shots),-8*elapsed/(duration*#shots),0,3)
            progress.BackgroundColor3=tint(zone)
        end)
    end
end

local function routeGrid()
    local done=data("StationsJson")
    local small=gui.AbsoluteSize.X<525
    local h=math.clamp(window.AbsoluteSize.Y-151,212,324)
    local map=row(frame(scroll,UDim2.new(1,-1,0,h),unit(0,0),colors.background,0))
    local first
    for j,index in ipairs({1,2,3,8,0,4,7,6,5}) do
        local zone=Zones[index]
        local id=zone and zone.id or "Hub"
        local col=zone and tint(zone) or colors.gold
        local here=attr("Zone","Hub")==id
        local name=zone and (small and zone.short or zone.name) or (small and "HOME" or "Meridian Plaza")
        local doneTag=done[id] and "DONE" or (here and "HERE" or "")
        local z=zone and string.format("%02d",index) or "HUB"
        local cell=button(map,"",UDim2.new(1/3,-6,1/3,-7),
            UDim2.new(((j-1)%3)/3,3,math.floor((j-1)/3)/3,3),function() travel(id) end,
            colors.panel:Lerp(col,here and .26 or .056))
        if not first or here then first=cell end
        local r=frame(cell,UDim2.new(1,-22,0,3),px(11,0),col,2)
        r.BackgroundTransparency=done[id] and 0 or .22
        label(cell,z..(doneTag~="" and "   "..doneTag or ""),UDim2.new(1,-4,0,18),UDim2.new(0,2,.3,-9),small and 10 or 12,col,bold,true)
        local item=wrap(label(cell,name,UDim2.new(1,-10,.49,0),UDim2.new(0,5,.42,0),small and 12 or 15,colors.ink,bold,true))
        item.TextScaled=true
        local limit=Instance.new("UITextSizeConstraint")
        limit.MinTextSize,limit.MaxTextSize,limit.Parent=9,small and 13 or 16,item
    end
    control("Watch the island flyover   •   40 seconds",startTour,Color3.fromRGB(22,94,94))
    local current=zonesById[attr("Zone","Hub")]
    if current then
        control("How "..current.name.." works",function() openPanel("Inspect",current.id) end)
    else
        control("View tour progress",function() openPanel("Journal") end)
    end
    return first
end
local function responsive()
    local w,h=gui.AbsoluteSize.X,gui.AbsoluteSize.Y
    local compact=w<562
    local touch=UserInputService.TouchEnabled
    local scale=math.min(1,math.max(.64,(w-22)/514),math.max(.76,h/380))
    for _,obj in ipairs({hud,wallet,dock}) do
        local scaleUI=obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
        scaleUI.Scale=(obj==dock and w>=330) and 1 or scale
        scaleUI.Parent=obj
    end
    hud.Position=px(8,8)
    wallet.Position=UDim2.new(1,-8,0,8)
    if w<391 then
        wallet:FindFirstChildOfClass("UIScale").Scale=math.clamp((w-26-324*scale)/172,.44,.73)
    end
    if touch or compact then
        dock.AnchorPoint,dock.Position=Vector2.zero,px(8,14+111*scale)
    else
        dock.AnchorPoint,dock.Position=Vector2.new(0,1),UDim2.new(0,14,1,-14)
    end
    for _,b in ipairs(shortcut) do b.btn.Text=(touch or compact) and b.short or b.long end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(responsive)
responsive()
local details = {
    Traversal = "Stamina and dash cooldowns live on the server. Gates are checked in sequence from the server's view of player position. A fall restores the last checkpoint. Normal character movement still uses Roblox network ownership.",
    Combat = "The client sends an aim position. The server checks the equipped tool, range, fire rate and finite coordinates, then raycasts. A head hit deals 50 damage and a body hit deals 25. All four health lights update from the resulting health. Player characters cannot be damaged by this blaster.",
    AI = "Use SEND ROBOT to order a trip from START to GOAL. The barrier closes the central gap between two walls, forcing a detour. The green line shows actual PathfindingService waypoints. Changing the barrier invalidates the current path and triggers replanning. The board reports path length and replan counts. A completed delivery earns your island stamp.",
    Workshop = "Gather 3 ore and 1 circuit. Crafting checks every ingredient and output capacity before subtracting anything. Shop prices and ownership checks stay on the server. The credits have no real-money value.",
    Physics = "AlignPosition and AlignOrientation drive the lift. The pendulum uses a rope constraint. The blue chamber applies a mass-scaled upward VectorForce to reduce effective gravity.",
    Puzzle = "Each player has a separate sequence cursor. A solved sequence opens the shared door through a tween. A generation counter prevents an old close timer from interrupting a newer opening.",
    Worlds = "The server uses a seeded generator to plant trees and flowers in the garden. Reusing the seed reproduces its layout. Regeneration replaces the previous generated folder, and the lighting console changes ClockTime for the whole server.",
    Systems = "The profile is versioned and sanitized. Cloud storage is disabled by default. When enabled, UpdateAsync acquires a profile lease, serializes writes, renews the lease and saves on leave or shutdown. Failed loads cannot overwrite existing profiles.",
}

local function journal()
    local state=attr("QuestState","Available")
    local n=math.min(5,attr("StationCount",0))
    text("Wayfinder’s tour",18,colors.ink)
    text("Visit any five islands and finish one activity on each. Return to Wayfinder for 60 credits.",15,colors.muted)
    text(string.format("%d / 5     %s",n,string.upper(state)),15,colors.gold)
    if state=="Available" or state=="Ready" then
        local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if root and (root.Position-Vector3.new(-6,4,16)).Magnitude<15.5 then
            local ready=state=="Ready"
            control(ready and "Claim 60 credits" or "Start the tour",function()
                action:FireServer(ready and "ClaimQuest" or "AcceptQuest")
                close()
            end,Color3.fromRGB(23,104,97))
        else
            control("Return to the plaza and talk to Wayfinder",function() travel("Hub") end)
        end
    end
    local done=data("StationsJson")
    for i,z in ipairs(Zones) do
        local card=row(frame(scroll,UDim2.new(1,-4,0,76),unit(0,0),colors.panel,9))
        local accent=done[z.id] and colors.cyan or tint(z)
        label(card,done[z.id] and "✓" or string.format("%02d",i),px(38,28),px(4,6),16,accent,bold,true)
        label(card,z.name,UDim2.new(1,-48,0,24),px(43,8),15,accent,bold)
        wrap(label(card,z.objective,UDim2.new(1,-54,0,40),px(43,31),13,colors.muted))
    end
end
openPanel=function(kind,payload)
    if touring then stopTour() end
    gui.Enabled=true
    activePanel,activePayload,diagnosticLabel=kind,payload,nil
    local opening=not window.Visible
    for _,o in ipairs(scroll:GetChildren()) do if o:IsA("GuiObject") then o:Destroy() end end
    order=0
    screen.Visible,window.Visible=true,true
    title.Text,title.TextColor3,subtitle.Text=kind,colors.ink,""
    local selection
    if kind=="Map" then
        title.Text="Island map"
        subtitle.Text="Choose a destination to travel. The gold tile brings you home."
        selection=routeGrid()
    elseif kind=="Inspect" and zonesById[payload] then
        local z=zonesById[payload]
        title.Text,title.TextColor3=z.name,tint(z)
        subtitle.Text="Behind the scenes    /    "..z.code
        text(z.summary,17)
        text(z.objective,16,colors.gold)
        text(details[z.id],15,colors.muted)
        if z.id=="Traversal" then
            local best=attr("BestTrial",0)
            text(best>0 and string.format("Personal best   %.2f s",best) or "Finish a run to set a personal best.",15,colors.gold)
        end
        control("Open island map",function() openPanel("Map") end)
    elseif kind=="Inventory" or kind=="Workshop" then
        title.Text,subtitle.Text="Gear","Use the workshop’s CRAFT and TRAILS terminals to make charges and buy trails."
        local items,owned=data("InventoryJson"),data("OwnedJson")
        local shelf=row(frame(scroll,UDim2.new(1,-3,0,81),unit(0,0),colors.background,0))
        for i,id in ipairs({"Ore","Circuit","PulseCharge"}) do
            local bin=frame(shelf,UDim2.new(1/3,-6,0,78),UDim2.new((i-1)/3,3,0,1),colors.panel,9)
            label(bin,tostring(items[id] or 0),UDim2.new(1,0,0,35),px(0,8),23,({colors.gold,colors.cyan,colors.ink})[i],bold,true)
            wrap(label(bin,({"Alloy ore","Circuit","Charge"})[i],UDim2.new(1,-6,0,25),px(3,43),12,colors.muted,bold,true))
        end
        if attr("Zone","Hub")=="Workshop" then
            control("Craft a charge   •   3 ore + 1 circuit",function() action:FireServer("Craft","PulseCharge") end,Color3.fromRGB(23,104,97))
        else
            control("Travel to Fabrication Works",function() travel("Workshop") end)
        end
        control("Use a charge   •   +60 stamina",function() action:FireServer("UseCharge") end)
        text("Trails       "..attr("Credits",0).." credits",17,colors.gold)
        if owned.MeridianTrail then
            local worn=attr("Equipped","None")=="MeridianTrail"
            control(worn and "Remove Meridian trail" or "Equip Meridian trail   •   Tour prize",function()
                action:FireServer("Equip",worn and "None" or "MeridianTrail")
            end,Color3.fromRGB(23,104,97))
        else
            text("Earn eight stamps to unlock the Meridian trail.",13,colors.muted)
        end
        for _,id in ipairs({"CyanTrail","GoldTrail"}) do
            local product=Catalog.Shop[id]
            local equipped=attr("Equipped","None")==id
            local offer=owned[id] and ((equipped and "Remove " or "Equip ")..product.name)
                or (product.name.."    •    "..product.price.." credits")
            local btn=control(offer,function()
                if not owned[id] and attr("Zone","Hub")~="Workshop" then travel("Workshop")
                else action:FireServer(owned[id] and "Equip" or "Buy",equipped and "None" or id) end
            end)
            btn.TextColor3=Color3.fromRGB(table.unpack(product.color))
        end
    elseif kind=="Journal" or kind=="Dialogue" then
        title.Text=kind=="Journal" and "Journal" or "Wayfinder"
        subtitle.Text="Each new island stamp is worth 10 credits."
        if kind=="Dialogue" then
            text("See those eight diamonds above the sign? Each one lights up when you finish an island. Try the race first, or take the west bridge to the observatory.",15,colors.ink)
        end
        control("Open island map",function() openPanel("Map") end)
        journal()
    elseif kind=="Systems" then
        title.Text,subtitle.Text="Observatory","Live readings from your client and server"
        diagnosticLabel=text("Reading instruments…",16,colors.ink)
        control("Save checkpoint",function() action:FireServer("Save") end,Color3.fromRGB(23,104,97))
        text("Session checkpoints last until you leave. Cloud saves require a separate published development experience and explicit configuration.",14,colors.muted)
        text(details.Systems,14,colors.muted)
    end
    scroll.CanvasPosition=Vector2.zero
    if opening then windowScale.Scale=.958 tween(windowScale,.18,{Scale=1}) end
    if tostring(UserInputService:GetLastInputType()):find("Gamepad") then
        GuiService.SelectedObject=selection or scroll:FindFirstChildWhichIsA("TextButton",true) or dismiss
    end
end

local toast=panel(gui,UDim2.new(1,-30,0,55),UDim2.new(.5,0,0,12))
toast.AnchorPoint,toast.Visible,toast.ZIndex=Vector2.new(.5,0),false,6
constrain(toast,440,55)
local toastText=wrap(label(toast,"",UDim2.new(1,-26,1,-8),px(13,4),14,colors.ink,bold,true))
local tick=0
local function notify(value,tintColor)
    tick=tick+1
    local rev=tick
    toastText.Text,toastText.TextColor3=value,tintColor or colors.ink
    local y=gui.AbsoluteSize.X>1140 and 14 or (window.Visible and 12 or math.floor(gui.AbsoluteSize.Y*.63))
    toast.Visible,toast.Position=true,UDim2.new(.5,0,0,y-11)
    tween(toast,.16,{Position=UDim2.new(.5,0,0,y)})
    task.delay(2.65,function()
        if rev==tick then toast.Visible=false end
    end)
end
local stamp=panel(gui,UDim2.new(1,-32,0,74),UDim2.new(.5,0,.76,0))
stamp.Visible,stamp.ZIndex,stamp.AnchorPoint=false,5,Vector2.new(.5,.5)
constrain(stamp,366,74)
local badge=frame(stamp,px(32,32),px(22,21),colors.gold,6)
badge.Rotation=45
local icon=label(badge,"✓",unit(1,1),unit(0,0),20,colors.background,bold,true)
icon.Rotation=-45
local rewardTitle=label(stamp,"",UDim2.new(1,-85,0,28),px(73,10),17,colors.ink,bold)
local rewardText=label(stamp,"",UDim2.new(1,-81,0,21),px(73,40),12,colors.gold,bold)
local stampRevision=0
local function reward(id,n)
    local z=zonesById[id]
    if not z then return end
    stampRevision=stampRevision+1
    local rev=stampRevision
    rewardTitle.Text= n==8 and "Atlas complete!" or z.name
    badge.BackgroundColor3=tint(z)
    rewardText.Text=n==8 and "Meridian trail unlocked in Gear" or string.format("%d / 8   STAMPS     +10 CREDITS",n)
    stamp.Visible,stamp.Position=true,unit(.5,.8)
    tween(stamp,.23,{Position=unit(.5,.76)})
    task.delay(3,function() if rev==stampRevision then stamp.Visible=false end end)
end
local dashTime=0
local aimGui=Instance.new("ScreenGui")
aimGui.Name,aimGui.IgnoreGuiInset,aimGui.ResetOnSpawn="AtlasAim",true,false
aimGui.Parent=player:WaitForChild("PlayerGui")
gui:GetPropertyChangedSignal("Enabled"):Connect(function() aimGui.Enabled=gui.Enabled end)
local reticle=label(aimGui,"+",px(24,24),unit(.5,.5),24,colors.cyan,bold,true)
reticle.AnchorPoint,reticle.Visible=Vector2.new(.5,.5),false

local function showShot(origin, endpoint)
    if typeof(origin) ~= "Vector3" or typeof(endpoint) ~= "Vector3" then return end
    local distance = (endpoint - origin).Magnitude
    if distance < 0.01 or distance > 158 then return end
    local beam = Instance.new("Part")
    beam.Name, beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch = "AtlasShot", true, false, false, false
    beam.Material, beam.Color = Enum.Material.Neon, colors.cyan
    beam.Size = Vector3.new(0.09, 0.09, distance)
    beam.CFrame = CFrame.lookAt((origin + endpoint) / 2, endpoint)
    beam.Parent = workspace
    TweenService:Create(beam, TweenInfo.new(0.15), {Transparency = 1}):Play()
    Debris:AddItem(beam, 0.17)
end
event.OnClientEvent:Connect(function(kind, a, b, headshot, dealt)
    if kind == "Face" and touring then stopTour() end
    if kind == "Notice" and type(a) == "string" then notify(a)
    elseif kind == "Stamp" then reward(a,b)
    elseif kind == "Dash" then dashTime=os.clock()+b
    elseif kind == "Hit" then notify(headshot and ("HEADSHOT   −"..tostring(dealt or 50)) or ("HIT   −"..tostring(dealt or 25)), headshot and colors.gold or colors.cyan)
    elseif kind == "Shot" then showShot(a,b)
    elseif kind == "Inspect" then openPanel("Inspect", a)
    elseif kind == "Workshop" or kind == "Dialogue" or kind == "Systems" or kind == "Map" then openPanel(kind) end
end)

ContextActionService:BindAction("AtlasSprint", function(_, inputState)
    if inputState == Enum.UserInputState.Begin and not window.Visible and not touring then action:FireServer("Sprint", true)
    elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then action:FireServer("Sprint", false) end
    return Enum.ContextActionResult.Sink
end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3)
ContextActionService:SetTitle("AtlasSprint", "Sprint")
ContextActionService:SetPosition("AtlasSprint", UDim2.new(1, -184, 1, -91))
ContextActionService:BindAction("AtlasDash", function(_, inputState)
    if inputState == Enum.UserInputState.Begin and not window.Visible and not touring then action:FireServer("Dash") end
    return Enum.ContextActionResult.Sink
end, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)
ContextActionService:SetTitle("AtlasDash", "Dash")
ContextActionService:SetPosition("AtlasDash", UDim2.new(1, -123, 1, -142))
local function toggle(panelName)
    if window.Visible and activePanel==panelName then close() else openPanel(panelName) end
end
UserInputService.InputBegan:Connect(function(input, processed)
    if UserInputService:GetFocusedTextBox() then return end
    local key=input.KeyCode
    if not processed and key==Enum.KeyCode.V then startTour() return end
    if touring then
        if key==Enum.KeyCode.ButtonB or key==Enum.KeyCode.Escape or key==Enum.KeyCode.Space then stopTour() end
        return
    end
    if key==Enum.KeyCode.Escape or key==Enum.KeyCode.ButtonB then close() return end
    if processed then return end
    if key==Enum.KeyCode.H then
        close()
        gui.Enabled=not gui.Enabled
        aimGui.Enabled=gui.Enabled
        return
    end
    if key==Enum.KeyCode.M or key==Enum.KeyCode.DPadUp then toggle("Map")
    elseif key==Enum.KeyCode.I or key==Enum.KeyCode.DPadDown then toggle("Inventory")
    elseif key==Enum.KeyCode.J or key==Enum.KeyCode.DPadRight then toggle("Journal") end
end)
UserInputService.WindowFocusReleased:Connect(function() action:FireServer("Sprint", false) end)

local attachedTools = setmetatable({}, {__mode = "k"})
local function attachTool(tool)
    if not tool:IsA("Tool") or tool.Name ~= "AtlasBlaster" or attachedTools[tool] then return end
    attachedTools[tool] = true
    tool.Activated:Connect(function()
        if window.Visible or touring then return end
        local camera = workspace.CurrentCamera
        if not camera then return end
        local input = UserInputService:GetLastInputType()
        local ray
        if input == Enum.UserInputType.Touch or tostring(input):find("Gamepad") then
            ray = camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
        else
            local mouse = UserInputService:GetMouseLocation()
            ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
        end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = player.Character and {player.Character} or {}
        local hit = workspace:Raycast(ray.Origin, ray.Direction * 150, params)
        action:FireServer("Fire", hit and hit.Position or ray.Origin + ray.Direction * 150)
    end)
end
local function characterAdded(character)
    for _, child in ipairs(character:GetChildren()) do attachTool(child) end
    character.ChildAdded:Connect(attachTool)
end
player.CharacterAdded:Connect(characterAdded)
if player.Character then characterAdded(player.Character) end
local backpack = player:WaitForChild("Backpack")
backpack.ChildAdded:Connect(attachTool)
for _, child in ipairs(backpack:GetChildren()) do attachTool(child) end

local refreshQueued = false
local function queueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    task.defer(function()
        refreshQueued = false
        if window.Visible and activePanel ~= "Systems" then
            local previous = scroll.CanvasPosition
            openPanel(activePanel, activePayload)
            scroll.CanvasPosition = previous
        end
    end)
end
for _, attribute in ipairs({"InventoryJson", "OwnedJson", "Credits", "QuestState", "StationsJson", "Equipped"}) do
    player:GetAttributeChangedSignal(attribute):Connect(queueRefresh)
end

local fps, frames, timeSum = 60, 0, 0
local atlasWorld = workspace:WaitForChild("AtlasWorld")
local robotCache = {}
local function cacheRobot(child)
    if child:IsA("Model") and child:GetAttribute("AtlasRobot") then
        local root, torso = child:FindFirstChild("HumanoidRootPart"), child:FindFirstChild("Torso")
        if root and torso then
            robotCache[child] = {root = root, leftArm = torso:FindFirstChild("Left Shoulder"), rightArm = torso:FindFirstChild("Right Shoulder"), leftLeg = torso:FindFirstChild("Left Hip"), rightLeg = torso:FindFirstChild("Right Hip")}
        end
    end
end
for _, child in ipairs(atlasWorld:GetChildren()) do cacheRobot(child) end
atlasWorld.ChildAdded:Connect(function(child)
    task.defer(cacheRobot,child)
    if child:IsA("Model") then task.delay(1,cacheRobot,child) end
end)
RunService.RenderStepped:Connect(function(dt)
    frames, timeSum = frames + 1, timeSum + dt
    if timeSum >= 0.5 then fps, frames, timeSum = frames / timeSum, 0, 0 end
    local clock = os.clock()
    if not workspace.CurrentCamera then return end
    for model, rig in pairs(robotCache) do
        if not model.Parent then robotCache[model] = nil
        else
            local moving = rig.root.AssemblyLinearVelocity.Magnitude > 1
            local angle = moving and math.sin(clock * 7) * 0.5 or math.sin(clock * 1.7) * .036
            if rig.leftArm then rig.leftArm.Transform = CFrame.Angles(angle, 0, 0) end
            if rig.rightArm then
                local wave=model.Name=="AtlasGuide" and (workspace.CurrentCamera.CFrame.Position-rig.root.Position).Magnitude<45 and clock%7<2.7
                rig.rightArm.Transform = wave and CFrame.Angles(.12,0,2.17+.28*math.sin(clock*7)) or CFrame.Angles(-angle,0,0)
            end
            if rig.leftLeg then rig.leftLeg.Transform = CFrame.Angles(-angle, 0, 0) end
            if rig.rightLeg then rig.rightLeg.Transform = CFrame.Angles(angle, 0, 0) end
        end
    end
end)

local previousStamina,previousJson,visited=nil,nil,{}
local waitingSince=os.clock()
local revision="MECHANICS  ATLAS  /  R"..tostring(net:GetAttribute("BuildRevision") or 3)
local hints={
    Traversal="Start on the left. Sprint and jump through all five gates.",
    Combat="Body hit 25 damage. Headshot 50 damage.",
    AI="Use SEND ROBOT, then toggle BARRIER to change its route.",
    Workshop="Collect 3 gold ore and 1 cyan circuit, then use CRAFT.",
    Physics="Ride the yellow lift to the upper terminal.",
    Puzzle="Match the switches to the numerals above the door.",
    Worlds="Use GROW to plant a new garden.",
    Systems="Use the SAVE console to record a checkpoint."
}
task.spawn(function()
    while gui.Parent do
        local raw=attr("StationsJson","")
        if previousJson~=raw then
            previousJson,visited=raw,data("StationsJson")
            for i,z in ipairs(Zones) do
                local target=visited[z.id] and tint(z) or colors.slot
                tween(slots[i],.24,{BackgroundColor3=target})
            end
        end
        money.Text=tostring(attr("Credits",0))
        count.Text=string.format("%d / 8",attr("StationCount",0))
        local stamina=attr("Stamina",100)
        if stamina~=previousStamina then
            tween(staminaBar,.12,{Size=unit(stamina/100,1),BackgroundColor3=stamina<25 and colors.gold or colors.cyan})
            previousStamina=stamina
        end
        local cooldown=math.max(0,dashTime-os.clock())
        local lastInput=UserInputService:GetLastInputType()
        local padInput=tostring(lastInput):find("Gamepad")
        dashTag.Text=cooldown>0 and string.format("%.1f s",cooldown) or (padInput and "Y   DASH" or (UserInputService.TouchEnabled and "DASH" or "Q   DASH"))
        dashTag.TextColor3=(cooldown>0 or stamina<25) and colors.gold or colors.cyan
        reticle.Visible=not window.Visible and player.Character~=nil and player.Character:FindFirstChild("AtlasBlaster")~=nil and (lastInput==Enum.UserInputType.Touch or padInput~=nil)
        local z=zonesById[attr("Zone","Hub")]
        areaName.Text=z and z.name or "Meridian Plaza"
        atlasName.TextColor3,crest.BackgroundColor3=tint(z),tint(z)
        atlasName.Text=z and string.format("ISLAND  %02d     %s",z.order,visited[z.id] and "COMPLETE" or "MECHANICS  ATLAS") or revision.."  /  READY"
        local quest=attr("QuestState","Available")
        hint.Text=z and hints[z.id] or (quest=="Ready" and "Your reward is ready. Talk to Wayfinder." or
            (quest=="Available" and "Talk to Wayfinder or choose an island on the map." or "Follow a bridge or use the map to travel."))
        if z and visited[z.id] then hint.Text="Stamp collected. Visit INFO to see how it works." end
        local started=attr("TrialStarted",0)
        if not attr("AtlasReady",false) then
            atlasName.Text,atlasName.TextColor3=revision.."  /  STARTING",colors.gold
            hint.Text=os.clock()-waitingSince<10 and "Connecting to the server…" or "Player setup is delayed. Check Output in Studio."
        elseif z and z.id=="AI" and net:GetAttribute("NavigationReady")==false then
            hint.Text="Pathfinder is offline. Other islands are available."
        elseif started>0 then
            hint.Text=string.format("Gate %d / 5    •    %.1f s    •    %s",attr("TrialCheckpoint",0),math.max(0,workspace:GetServerTimeNow()-started),
                UserInputService.TouchEnabled and "Hold Sprint" or (padInput and "Hold L3 to sprint" or "Shift to sprint"))
        elseif z and z.id=="Workshop" and not visited[z.id] then
            local items=data("InventoryJson")
            hint.Text=string.format("Ore %d/3    •    Circuit %d/1    •    Use CRAFT",math.min(3,items.Ore or 0),math.min(1,items.Circuit or 0))
        elseif z and z.id=="Combat" and player.Character and player.Character:FindFirstChild("AtlasBlaster") then
            hint.Text="Body 25 damage   •   Head 50   •   Four health lights"
        end
        if diagnosticLabel and diagnosticLabel.Parent then
            diagnosticLabel.Text=string.format("Client     %.0f FPS\nServer     %d s     /     %d players\nWorld     %d instances\nRejected requests     %d\nGarden seed     %s\nCheckpoints     %d\n%s",
                fps,net:GetAttribute("ServerTicks") or 0,net:GetAttribute("PlayerCount") or 0,net:GetAttribute("SceneInstances") or 0,
                net:GetAttribute("RejectedRequests") or 0,tostring(net:GetAttribute("GardenSeed") or "-"),attr("MemoryCheckpoints",0),attr("SaveStatus","Loading"))
        end
        task.wait(.1)
    end
end)
