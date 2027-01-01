local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Util = require(script.Parent.Util)
local SeededRandom = require(ReplicatedStorage.AtlasShared.SeededRandom)
local GardenPlan = require(ReplicatedStorage.AtlasShared.GardenPlan)
local GardenLayout = require(ReplicatedStorage.AtlasShared.GardenLayout)
local WorldSystems = {}
WorldSystems.__index = WorldSystems

function WorldSystems.new(context)
    local self = setmetatable({context = context, seed = 12345, doorVersion = 0, lowGravity = true,
        lastGarden = -math.huge, lastLighting = -math.huge, started = os.clock()}, WorldSystems)
    self:physics()
    self:puzzle()
    self:garden()
    return self
end

function WorldSystems:physics()
    local context = self.context
    local platform = context.get("LiftPlatform")
    for _, side in ipairs({-1,1}) do
        Util.trim(platform, platform, "LiftTread", Vector3.new(.36,.08,11.5), CFrame.new(side*5.24,.51,0), Color3.fromRGB(23,50,68))
        Util.trim(platform, platform, "RunningLight", Vector3.new(11.25,.28,.12), CFrame.new(0,0,side*5.98), Color3.fromRGB(255,240,174), Enum.Material.Neon)
    end
    platform.Anchored = false
    platform:SetNetworkOwner(nil)
    self.liftOrigin = platform.Position
    local attachment = Instance.new("Attachment")
    attachment.Parent = platform
    local alignment = Instance.new("AlignPosition")
    alignment.Mode = Enum.PositionAlignmentMode.OneAttachment
    alignment.Attachment0 = attachment
    alignment.ApplyAtCenterOfMass = true
    alignment.MaxForce = 2000000
    alignment.MaxVelocity = 6
    alignment.Responsiveness = 25
    alignment.Position = platform.Position
    alignment.Parent = platform
    self.lift = alignment
    local orientation = Instance.new("AlignOrientation")
    orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
    orientation.Attachment0 = attachment
    orientation.CFrame = platform.CFrame - platform.Position
    orientation.MaxTorque = 2000000
    orientation.Responsiveness = 50
    orientation.Parent = platform

    Util.prompt(context.get("LiftTop"), "Complete lift exhibit", "Upper terminal", function(player, target)
        if context.near(player, target) then context.mark(player, "Physics") end
    end)
    local crate = context.get("PhysicsCrate")
    self.crate, self.crateHome = crate, crate.CFrame
    for _, side in ipairs({-1,1}) do
        Util.trim(crate, crate, "Strap", Vector3.new(.55,5.09,5.09), CFrame.new(side*1.6,0,0), Color3.fromRGB(28,57,75), Enum.Material.Metal)
    end
    crate.Anchored = false
    crate:SetNetworkOwner(nil)
    Util.prompt(crate, "Apply an impulse", "Weighted crate", function(player, target)
        if not context.near(player, target) then return end
        local _, root = Util.character(player)
        local direction = Vector3.new(target.Position.X - root.Position.X, 0, target.Position.Z - root.Position.Z)
        if direction.Magnitude > 0.1 then target:ApplyImpulse((direction.Unit * 24 + Vector3.new(0, 5, 0)) * target.AssemblyMass) end
    end)
    Util.prompt(context.get("GravityConsole"), "Toggle gravity field", "Gravity chamber", function(player, target)
        if not context.near(player, target) then return end
        self.lowGravity = not self.lowGravity
        context.state:SetAttribute("LowGravity", self.lowGravity)
        context.get("LowGravityVolume").Transparency = self.lowGravity and .83 or .985
        local display = context.get("GravityConsole")
        display.Color = self.lowGravity and Color3.fromRGB(244,234,210) or Color3.fromRGB(88,105,117)
        context.notice(player, self.lowGravity and "Gravity field enabled inside the blue volume" or "Gravity field disabled")
    end)
    context.state:SetAttribute("LowGravity", true)

    local pivot = Util.part(context.world, "PendulumPivot", Vector3.new(1, 1, 1), context.point("Physics", Vector3.new(22, 23, 27)), Color3.fromRGB(105, 135, 165))
    local ball = Util.part(context.world, "PendulumBob", Vector3.new(4, 4, 4), context.point("Physics", Vector3.new(29, 11, 27)), Color3.fromRGB(119, 195, 255), false)
    ball.Shape = Enum.PartType.Ball
    ball.Material = Enum.Material.Metal
    Util.trim(ball,ball,"Band",Vector3.new(.62,4.1,4.1),CFrame.Angles(0,0,math.pi/2),Color3.fromRGB(255,192,91),Enum.Material.Neon,Enum.PartType.Cylinder)
    local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
    top.Parent, bottom.Parent = pivot, ball
    local rope = Instance.new("RopeConstraint")
    rope.Attachment0, rope.Attachment1 = top, bottom
    rope.Length, rope.Visible, rope.Thickness = 14, true, 0.1
    rope.Parent = pivot
    ball:SetNetworkOwner(nil)
    Util.prompt(ball, "Nudge pendulum", "Rope constraint", function(player, target)
        if context.near(player, target) then target:ApplyImpulse(context.vector("Physics", Vector3.new(0, 0, -28)) * target.AssemblyMass) end
    end)
end

function WorldSystems:puzzle()
    local context = self.context
    local door = context.get("VaultDoor")
    self.door, self.doorHome = door, door.CFrame
    for index = 1, 3 do
        Util.prompt(context.get("Switch" .. index), "Press switch " .. index, "Match the numerals over the door", function(player, target)
            if not context.near(player, target) then return end
            local result = context.accounts[player]:pressSwitch(index)
            context.sync(player)
            context.event:FireClient(player, "Switch", target.Position, result)
            if result == "Solved" then
                context.mark(player, "Puzzle")
                context.notice(player, "Sequence accepted. The vault opens for eight seconds.")
                self:openDoor()
            elseif result == "Wrong" then
                context.notice(player, "Try again. Read the numerals from left to right.")
            else
                context.notice(player, "Switch accepted: " .. context.accounts[player].puzzleIndex .. " / 3")
            end
        end)
    end
end

function WorldSystems:openDoor()
    self.doorVersion = self.doorVersion + 1
    local version = self.doorVersion
    if self.doorTween then self.doorTween:Cancel() end
    self.door.CanCollide = false
    self.door.Signage.Legend.Text = "OPEN"
    self.doorTween = TweenService:Create(self.door, TweenInfo.new(1, Enum.EasingStyle.Quad), {CFrame = self.doorHome + Vector3.new(0, 17, 0)})
    self.doorTween:Play()
    task.delay(8, function()
        if version ~= self.doorVersion then return end
        self.doorTween = TweenService:Create(self.door, TweenInfo.new(1, Enum.EasingStyle.Quad), {CFrame = self.doorHome})
        self.doorTween:Play()
        task.delay(1, function()
            if version == self.doorVersion then
                self.door.CanCollide = true
                self.door.Signage.Legend.Text = "LOCKED"
            end
        end)
    end)
end

function WorldSystems:generateGarden()
    local old = self.context.world:FindFirstChild("GardenGenerated")
    if old then old:Destroy() end
    local folder = Instance.new("Folder")
    folder.Name = "GardenGenerated"
    folder.Parent = self.context.world
    local random = SeededRandom.new(self.seed)
    local blossoms = {Color3.fromRGB(249,117,139),Color3.fromRGB(255,170,116),Color3.fromRGB(70,185,153),
        Color3.fromRGB(164,210,100),Color3.fromRGB(244,158,194)}
    -- The plan reserves the stream, terminal courts, paths and fixed-tree canopies.
    local function piece(name, size, x, y, z, color, sphere)
        local p = Util.part(folder, name, size, self.context.point("Worlds", Vector3.new(x,y,z)),color)
        p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
        if sphere then p.Shape = Enum.PartType.Ball end
        return p
    end
    for _,plant in ipairs(GardenPlan.generate(random,GardenLayout)) do
        local x,z,h=plant.x,plant.z,plant.height
        local tint=blossoms[plant.tint]
        if plant.flowers then
            for n = 0,4 do
                local angle = 6.283*n/5
                local tx, tz = x + math.sin(angle)*1.6, z + math.cos(angle)*1.6
                local size = random:integer(11,23)/10
                piece("Fern", Vector3.new(size,size,size),tx,1.44,tz,Color3.fromRGB(40,152,99),true)
                piece("Flower",Vector3.new(.72,.72,.72),tx,1.51+size*.49,tz,tint,true)
            end
        else
            local wood = piece("Trunk",Vector3.new(h,1.06,1.06),x,1.1+h/2,z,Color3.fromRGB(119,69,55))
            wood.Shape = Enum.PartType.Cylinder
            wood.CFrame = wood.CFrame * CFrame.Angles(0,0,math.pi/2)
            for n = 0,3 do
                local a = n*2.094
                local branch = n == 3 and 0 or h*.195
                local size = h*(n==3 and .67 or .48)
                piece("Bloom",Vector3.new(size,size,size),x+math.sin(a)*branch,h+1.1+(n==3 and h*.193 or 0),z+math.cos(a)*branch,
                    n==3 and tint:Lerp(Color3.new(1,.93,.71),.24) or tint,true)
            end
        end
    end
    self.context.state:SetAttribute("GardenSeed", self.seed)
end

function WorldSystems:garden()
    self:generateGarden()
    local context = self.context
    Util.prompt(context.get("GardenConsole"), "Regenerate from a new seed", "Procedural garden", function(player, target)
        if not context.near(player, target) or os.clock() - self.lastGarden < 3 then return end
        self.lastGarden = os.clock()
        self.seed = self.seed + 7919
        self:generateGarden()
        context.mark(player, "Worlds")
        context.notice(player, "Garden regenerated. Seed " .. self.seed)
    end)
    Util.prompt(context.get("DayNightConsole"), "Switch day / night", "Lighting controller", function(player, target)
        if not context.near(player, target) or os.clock() - self.lastLighting < 2 then return end
        self.lastLighting = os.clock()
        local night = not context.state:GetAttribute("Night")
        context.state:SetAttribute("Night", night)
        TweenService:Create(Lighting, TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
            ClockTime = night and 20.4 or 15 + 40/60,
            Brightness = night and 1.95 or 2.85,
            Ambient = night and Color3.fromRGB(54,66,108) or Color3.fromRGB(89,101,127),
            OutdoorAmbient = night and Color3.fromRGB(77,96,149) or Color3.fromRGB(131,147,170),
            ExposureCompensation = night and .11 or .06,
        }):Play()
        context.notice(player, night and "Night lighting" or "Day lighting")
    end)
end

function WorldSystems:step()
    local elapsed = os.clock() - self.started
    self.lift.Position = self.liftOrigin + Vector3.new(0, (math.sin(elapsed * math.pi / 6 - math.pi / 2) + 1) * 7, 0)
    if (self.crate.Position - self.context.centers.Physics).Magnitude > 85 or self.crate.Position.Y < -20 then
        self.crate.CFrame = self.crateHome
        self.crate.AssemblyLinearVelocity = Vector3.zero
        self.crate.AssemblyAngularVelocity = Vector3.zero
    end
    local volume = self.context.get("LowGravityVolume")
    for player in pairs(self.context.accounts) do
        local _, root = Util.character(player)
        if root then
            local offset = volume.CFrame:PointToObjectSpace(root.Position)
            local inside = self.lowGravity and math.abs(offset.X) < volume.Size.X / 2
                and math.abs(offset.Y) < volume.Size.Y / 2 and math.abs(offset.Z) < volume.Size.Z / 2
            local force = root:FindFirstChild("AtlasGravityForce")
            if inside then
                if not force then
                    local attachment = Instance.new("Attachment")
                    attachment.Name, attachment.Parent = "AtlasGravityAttachment", root
                    force = Instance.new("VectorForce")
                    force.Name, force.Attachment0 = "AtlasGravityForce", attachment
                    force.RelativeTo = Enum.ActuatorRelativeTo.World
                    force.ApplyAtCenterOfMass = true
                    force.Parent = root
                end
                force.Force = Vector3.new(0, workspace.Gravity * root.AssemblyMass * 0.7, 0)
            elseif force then
                force:Destroy()
                local attachment = root:FindFirstChild("AtlasGravityAttachment")
                if attachment then attachment:Destroy() end
            end
        end
    end
end

return WorldSystems
