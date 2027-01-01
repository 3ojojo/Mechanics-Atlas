local RateLimiter = require(script.Parent.RateLimiter)
local Util = require(script.Parent.Util)
local Combat = {}
Combat.__index = Combat

function Combat.new(context)
    local self = setmetatable({context = context, targets = {}, limiter = RateLimiter.new(1, 4)}, Combat)
    local navy, shell, red = Color3.fromRGB(22,41,55), Color3.fromRGB(255,246,210), Color3.fromRGB(255,96,104)
    for index, offset in ipairs({Vector3.new(-24, 4, -24), Vector3.new(0, 4, -30), Vector3.new(24, 4, -24)}) do
        local model = Instance.new("Model")
        model.Name = "TrainingTarget" .. index
        model.Parent = context.world
        local core = Util.part(model, "Core", Vector3.new(4, 5, 2), context.point("Combat", offset), Color3.fromRGB(255, 117, 128))
        core.CFrame = context.frames.Combat * CFrame.new(offset)
        local head = Util.part(model, "Head", Vector3.new(2.5, 2.5, 2.5), core.Position + Vector3.new(0, 3.8, 0), Color3.fromRGB(250, 226, 230))
        head.CFrame = core.CFrame * CFrame.new(0,3.78,0)
        local pieces, headParts = {core, head}, {[head]=true}
        local function armor(owner, name, size, cf, color, neon, shape)
            local item = Util.trim(model, owner, name, size, cf, color, neon and Enum.Material.Neon or Enum.Material.SmoothPlastic, shape)
            item.CanQuery = true
            if owner == head then headParts[item] = true end
            table.insert(pieces, item)
            return item
        end
        armor(head,"Mask",Vector3.new(2.8,1.5,.46),CFrame.new(0,.12,1.18),navy)
        armor(head,"Visor",Vector3.new(1.77,.31,.28),CFrame.new(0,.12,1.44),red,true)
        for _,side in ipairs({-1,1}) do
            armor(core,"Armor",Vector3.new(.85,3.66,2.21),CFrame.new(side*1.94,.4,0),navy)
        end
        for k,tint in ipairs({navy,shell,red}) do
            local d = 3.39-k*.75
            armor(core,"Target",Vector3.new(.16,d,d),CFrame.new(0,.49,1.02+.146*k)*CFrame.Angles(0,math.pi/2,0),tint,k==3,Enum.PartType.Cylinder)
        end
        local meter = {}
        for k=1,4 do
            meter[k] = armor(core,"Energy",Vector3.new(.67,.39,.16),CFrame.new((k-2.5)*.8,-1.57,1.05),shell,true)
        end
        model.PrimaryPart = core
        self.targets[model] = {health=100, core=core, head=head, headParts=headParts, parts=pieces, meter=meter, alive=true}
    end
    local armory = context.get("Armory")
    Util.prompt(armory, "Equip blaster", "Training range", function(player, part)
        if not context.near(player, part) then return end
        self:equip(player)
    end)
    return self
end

function Combat:equip(player)
    local character, _, humanoid = Util.character(player)
    if not character then return end
    local backpack = player:FindFirstChildOfClass("Backpack")
    if not backpack then return end
    local tool = character:FindFirstChild("AtlasBlaster") or backpack:FindFirstChild("AtlasBlaster")
    if not tool then
        tool = Instance.new("Tool")
        tool.Name = "AtlasBlaster"
        tool.ToolTip = "Training targets only. Aim and click / tap."
        tool.CanBeDropped = false
        tool.RequiresHandle = true
        local handle = Util.part(tool, "Handle", Vector3.new(0.6, 0.6, 2), Vector3.zero, Color3.fromRGB(40, 58, 78), false)
        handle.CanCollide, handle.CanQuery, handle.Massless = false, false, true
        local strip = Util.part(tool, "Muzzle", Vector3.new(0.45, 0.3, 0.2), Vector3.new(0, 0, -1), Color3.fromRGB(83, 224, 225), false)
        strip.Material = Enum.Material.Neon
        strip.CanCollide, strip.CanQuery, strip.Massless = false, false, true
        local weld = Instance.new("WeldConstraint")
        weld.Part0, weld.Part1, weld.Parent = handle, strip, handle
        local ivory = Color3.fromRGB(255,235,195)
        local blue = Color3.fromRGB(28,60,77)
        Util.trim(tool,handle,"Receiver",Vector3.new(.73,.46,1.83),CFrame.new(0,.38,-.15),ivory)
        Util.trim(tool,handle,"Barrel",Vector3.new(.64,.69,.7),CFrame.new(0,.19,-1.12),blue)
        Util.trim(tool,handle,"Sight",Vector3.new(.24,.17,.59),CFrame.new(0,.69,.13),blue)
        Util.trim(tool,handle,"Emitter",Vector3.new(.46,.46,.09),CFrame.new(0,.19,-1.49),strip.Color,Enum.Material.Neon)
        for _,side in ipairs({-1,1}) do
            Util.trim(tool,handle,"Stripe",Vector3.new(.06,.16,1.11),CFrame.new(side*.37,.36,-.06), Color3.fromRGB(245,128,69))
        end
        tool.Parent = backpack
    end
    humanoid:EquipTool(tool)
    self.context.notice(player, "Body 25 damage. Head 50 damage. Aim at a training robot and fire.")
end

function Combat:fire(player, targetPosition)
    if not Util.finiteVector(targetPosition) then return false end
    local character, root = Util.character(player)
    if not root or not character:FindFirstChild("AtlasBlaster") then return false end
    if not Util.finiteVector(root.Position) then return false end
    if (root.Position - self.context.centers.Combat).Magnitude > 62 then return false end
    if not self.limiter:allow(player, os.clock()) then return false end
    local head = character:FindFirstChild("Head")
    local origin = head and head.Position or root.Position + Vector3.new(0, 1.5, 0)
    if not Util.finiteVector(origin) then return false end
    local delta = targetPosition - origin
    if delta.Magnitude < 0.1 then return false end
    local direction = delta.Unit * 150
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {character}
    local hit = workspace:Raycast(origin, direction, params)
    local endpoint = hit and hit.Position or origin + direction
    local muzzle = character.AtlasBlaster:FindFirstChild("Emitter")
    local visual = muzzle and (muzzle.Position-origin).Magnitude < 7 and muzzle.Position or origin
    self.context.event:FireAllClients("Shot", visual, endpoint)
    if not hit then return true end
    local model = hit.Instance:FindFirstAncestorOfClass("Model")
    local target = model and self.targets[model]
    if not target or not target.alive then return true end
    -- The server's raycast chooses the damage region. The aim payload carries no damage.
    local headshot = target.headParts[hit.Instance] == true
    local damage = headshot and 50 or 25
    local dealt = math.min(target.health, damage)
    target.health = math.max(0, target.health - damage)
    for i, lamp in ipairs(target.meter) do
        lamp.Color = i <= target.health / 25 and Color3.fromRGB(255,246,210) or Color3.fromRGB(45,57,70)
    end
    self.context.event:FireClient(player, "Hit", endpoint, target.health, headshot, dealt)
    if target.health == 0 then
        target.alive = false
        for _, part in ipairs(target.parts) do part.Transparency = 1 part.CanQuery = false part.CanCollide = false end
        local account = self.context.accounts[player]
        if account then
            account.credits = math.min(1000000, account.credits + 5)
            self.context.mark(player, "Combat")
            self.context.sync(player)
            self.context.notice(player, "Target down. +5 demo credits")
        end
        task.delay(5, function()
            if not model.Parent then return end
            target.health, target.alive = 100, true
            for _, part in ipairs(target.parts) do part.Transparency = 0 end
            for _, part in ipairs({target.head,target.core}) do part.CanCollide, part.CanQuery = true, true end
            for _, lamp in ipairs(target.meter) do lamp.Color = Color3.fromRGB(255,246,210) end
        end)
    end
    return true
end

function Combat:forget(player) self.limiter:forget(player) end
return Combat
