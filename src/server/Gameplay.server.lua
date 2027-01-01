local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Shared = ReplicatedStorage:WaitForChild("AtlasShared")
local Catalog = require(Shared.Catalog)
local Zones = require(Shared.Zones)
local Account = require(script.Parent.Account)
local LeaseStore = require(script.Parent.LeaseStore)
local RateLimiter = require(script.Parent.RateLimiter)
local Util = require(script.Parent.Util)
local Rig = require(script.Parent.Rig)
local Combat = require(script.Parent.Combat)
local WorldSystems = require(script.Parent.WorldSystems)
local Config = require(script.Parent.Config)

local world = workspace:WaitForChild("AtlasWorld")
require(script.Parent.Signage).configureWorld(world)
local net = Instance.new("Folder")
net.Name, net.Parent = "AtlasNet", ReplicatedStorage
local action = Instance.new("RemoteEvent")
action.Name, action.Parent = "Action", net
local event = Instance.new("RemoteEvent")
event.Name, event.Parent = "Event", net
local accounts, records, checkpoints = {}, {}, {}
local limiter = RateLimiter.new(10, 7)
local promptLimiter = RateLimiter.new(4, 4)
local centers, frames, zonesById = {}, {}, {}
local rejected, closing = 0, false
local pendingFinalSaves = 0
local backend
if Config.PersistenceEnabled then
    local ok, result = pcall(function() return DataStoreService:GetDataStore(Config.DataStoreName) end)
    if ok then backend = result else warn("Atlas cloud setup failed; using session mode") end
end
net:SetAttribute("BuildRevision",3)
net:SetAttribute("CloudConfigured", backend ~= nil)
net:SetAttribute("ServerTicks", 0)
net:SetAttribute("RejectedRequests", 0)
net:SetAttribute("Night", false)
game:GetService("Lighting").ClockTime = 15 + 40 / 60

-- Keep the diagnostics count without allocating a copy of the whole island every second.
local sceneCount = #world:GetDescendants()
world.DescendantAdded:Connect(function() sceneCount = sceneCount + 1 end)
world.DescendantRemoving:Connect(function() sceneCount = sceneCount - 1 end)
local sceneCache = {}
local function get(name)
    if not sceneCache[name] then sceneCache[name] = assert(world:FindFirstChild(name, true), "Atlas scene is missing " .. name) end
    return sceneCache[name]
end
local function notice(player, text)
    if player.Parent == Players then event:FireClient(player, "Notice", text) end
end
local function sync(player)
    local account = accounts[player]
    if not account then return end
    player:SetAttribute("Credits", account.credits)
    player:SetAttribute("Stamina", math.floor(account.stamina))
    player:SetAttribute("StationCount", account:stationCount())
    player:SetAttribute("StationsJson", HttpService:JSONEncode(account.stations))
    player:SetAttribute("InventoryJson", HttpService:JSONEncode(account.items))
    player:SetAttribute("OwnedJson", HttpService:JSONEncode(account.owned))
    player:SetAttribute("Equipped", account.equipped)
    player:SetAttribute("QuestState", account:questState())
    player:SetAttribute("BestTrial", account.bestTrial)
    player:SetAttribute("PuzzleIndex", account.puzzleIndex)
    player:SetAttribute("TrialCheckpoint", account.trial and account.trial.checkpoint or 0)
    player:SetAttribute("TrialStarted", account.trial and account.trial.started or 0)
end
local function mark(player, id)
    local account = accounts[player]
    if account and account:markStation(id) then
        event:FireClient(player, "Stamp", id, account:stationCount())
        sync(player)
    end
end
local function near(player, part)
    return not closing and accounts[player] ~= nil and Util.near(player, part, 14)
        and promptLimiter:allow(player, os.clock())
end
for _, zone in ipairs(Zones) do
    centers[zone.id] = Vector3.new(zone.position[1], 0, zone.position[2])
    frames[zone.id] = CFrame.new(centers[zone.id]) * CFrame.Angles(0, zone.yaw, 0)
    zonesById[zone.id] = zone
    local panel = get(zone.id .. "Panel")
    Util.prompt(panel, "Inspect this exhibit", zone.name, function(player, target)
        if near(player, target) then event:FireClient(player, "Inspect", zone.id) end
    end)
end
local context = {world = world, accounts = accounts, centers = centers, frames = frames, get = get, notice = notice,
    sync = sync, mark = mark, near = near, event = event, state = net}
context.point = function(id, offset) return frames[id]:PointToWorldSpace(offset) end
context.vector = function(id, offset) return frames[id]:VectorToWorldSpace(offset) end
local combat = Combat.new(context)
local systems = WorldSystems.new(context)

local guide, _, guideRoot, guideHead = Rig.create(world, "AtlasGuide", Vector3.new(-6, 4.26, 16), Color3.fromRGB(123, 216, 235), true)
Util.sign(guideHead, "WAYFINDER", "Tour guide", Color3.fromRGB(123, 216, 235), 230)
Util.prompt(guideRoot, "Talk to Wayfinder", "Guide", function(player, target)
    if near(player, target) then event:FireClient(player, "Dialogue") end
end)
local navigator

local function applyTrail(player)
    local character, root = Util.character(player)
    if not character then return end
    for _, id in ipairs({"AtlasTrail", "AtlasTrailA", "AtlasTrailB"}) do
        local old = root:FindFirstChild(id)
        if old then old:Destroy() end
    end
    local account = accounts[player]
    local product = account and Catalog.Shop[account.equipped]
    if not product then return end
    local a, b = Instance.new("Attachment"), Instance.new("Attachment")
    a.Name, b.Name = "AtlasTrailA", "AtlasTrailB"
    a.Position, b.Position = Vector3.new(-0.6, 0, 0.6), Vector3.new(0.6, 0, 0.6)
    a.Parent, b.Parent = root, root
    local trail = Instance.new("Trail")
    trail.Name, trail.Attachment0, trail.Attachment1 = "AtlasTrail", a, b
    if product.milestone then
        local bands = {}
        for index,zone in ipairs(Zones) do
            bands[index] = ColorSequenceKeypoint.new((index-1)/(#Zones-1), Color3.fromRGB(table.unpack(zone.color)))
        end
        trail.Color = ColorSequence.new(bands)
    else
        trail.Color = ColorSequence.new(Color3.fromRGB(table.unpack(product.color)))
    end
    trail.WidthScale = NumberSequence.new(1,.1)
    trail.Transparency = NumberSequence.new(.08,1)
    trail.Lifetime, trail.LightEmission = 0.6, 0.6
    trail.MinLength = 0.05
    trail.Parent = root
end

for _, kind in ipairs({"Ore", "Circuit"}) do
    for index = 1, 4 do
        local node = get(kind .. "Node" .. index)
        local readyAt = -math.huge
        local prompt
        prompt = Util.prompt(node, "Collect " .. string.lower(kind), Catalog.Items[kind].name, function(player, target)
            if not near(player, target) or os.clock() < readyAt then return end
            local ok, message = accounts[player]:addItem(kind, 1)
            if not ok then notice(player, message) return end
            readyAt = os.clock() + 5
            prompt.Enabled, node.Transparency = false, 1
            event:FireClient(player, "Gather", node.Position, node.Color)
            sync(player)
            notice(player, "+1 " .. Catalog.Items[kind].name)
            task.delay(5, function()
                if node.Parent then prompt.Enabled, node.Transparency = true, 0 end
            end)
        end)
    end
end
Util.prompt(get("CraftBench"), "Open fabricator", "3 ore + 1 circuit = Pulse Charge", function(player, target)
    if near(player, target) then event:FireClient(player, "Workshop") end
end)
Util.prompt(get("ShopTerminal"), "Open trail shop", "Demo credits only", function(player, target)
    if near(player, target) then event:FireClient(player, "Workshop") end
end)

local trialStart = get("TrialStart")
local trialPads = {}
for index = 1, 5 do
    trialPads[index] = get("TrialGate" .. index)
end
local function raceSpawn(checkpoint)
    local from = (trialPads[checkpoint] or trialStart).Position
    local target = trialPads[checkpoint + 1] or trialPads[5]
    local start = from + Vector3.new(0, checkpoint == 0 and 3.6 or 1.1, 0)
    if checkpoint >= 5 then return frames.Traversal + (start - centers.Traversal) end
    return CFrame.lookAt(start, Vector3.new(target.Position.X, start.Y, target.Position.Z))
end
local function move(player, character, frame)
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    character:PivotTo(frame)
    root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
    event:FireClient(player, "Face", frame)
end
local function startTrial(player)
    accounts[player]:startTrial(workspace:GetServerTimeNow())
    local character = Util.character(player)
    if character then move(player, character, raceSpawn(0)) end
    sync(player)
    notice(player, "Course started. Reach gates 1 to 5 in order.")
end
Util.prompt(trialStart, "Start / restart trial", "Traversal course", function(player, target)
    if near(player, target) then startTrial(player) end
end)
local jumpPad = get("JumpPad")
local lastPad = {}
jumpPad.Touched:Connect(function(hit)
    local character = hit:FindFirstAncestorOfClass("Model")
    local player = character and Players:GetPlayerFromCharacter(character)
    if not player or not accounts[player] or not Util.near(player, jumpPad, 8) then return end
    local now = os.clock()
    if now - (lastPad[player] or -math.huge) < 1.2 then return end
    lastPad[player] = now
    local _, root = Util.character(player)
    if root then root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 72, root.AssemblyLinearVelocity.Z) end
end)

local function saveRecord(player, record, release)
    if release and (not record.store or not record.handle or not record.handle.writable) then
        return true, "No writable cloud lease to release"
    end
    if record.store and record.handle and record.handle.writable then
        if release then
            local deadline = os.clock() + 6
            while record.handle.busy and os.clock() < deadline do task.wait(0.1) end
        end
        local ok, status = record.store:save(record.handle, record.account:snapshot(), release)
        if player.Parent == Players then player:SetAttribute("SaveStatus", status) end
        return ok, status
    end
    checkpoints[player] = record.account:snapshot()
    local count = (player:GetAttribute("MemoryCheckpoints") or 0) + 1
    if player.Parent == Players then
        player:SetAttribute("MemoryCheckpoints", count)
        player:SetAttribute("SaveStatus", "Memory checkpoint " .. count .. " / this server only")
    end
    return true, "Memory checkpoint captured. This is not a cloud save."
end

Util.prompt(get("SystemsTerminal"), "Inspect systems / save", "Observatory terminal", function(player, target)
    if near(player, target) then event:FireClient(player, "Systems") end
end)
local systemsBoard = get("SystemsDisplay"):WaitForChild("Signage"):WaitForChild("Legend")
systemsBoard.TextWrapped = false
systemsBoard.Font = Enum.Font.GothamBold
Util.prompt(get("MapConsole"), "Open facility map", "Fast travel", function(player, target)
    if near(player, target) then event:FireClient(player, "Map") end
end)

local lastTravel, lastSave = {}, {}
action.OnServerEvent:Connect(function(player, command, payload)
    local account = accounts[player]
    if closing or not account or type(command) ~= "string" or #command > 20 or not limiter:allow(player, os.clock()) then
        rejected = rejected + 1
        return
    end
    local character, root, currentHumanoid = Util.character(player)
    if not root then return end
    if command == "Sprint" then
        if type(payload) == "boolean" then account.wantsSprint = payload end
    elseif command == "Dash" then
        if account:dash(os.clock()) then
            local direction = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
            if direction.Magnitude > 0.1 then
                local attachment = Instance.new("Attachment")
                attachment.Parent = root
                local velocity = Instance.new("LinearVelocity")
                velocity.Attachment0 = attachment
                velocity.RelativeTo = Enum.ActuatorRelativeTo.World
                velocity.MaxForce = 100000
                velocity.VectorVelocity = direction.Unit * 68 + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
                velocity.Parent = root
                Debris:AddItem(velocity, 0.17)
                Debris:AddItem(attachment, 0.18)
                event:FireClient(player, "Dash", root.CFrame, Catalog.DashCooldown)
            end
        end
    elseif command == "Fire" then
        if not combat:fire(player, payload) then rejected = rejected + 1 end
    elseif command == "Travel" then
        if type(payload) ~= "string" or (payload ~= "Hub" and not centers[payload]) then rejected = rejected + 1 return end
        if os.clock() - (lastTravel[player] or -math.huge) < 1.25 then notice(player, "Travel will be ready in a moment.") return end
        lastTravel[player] = os.clock()
        account.trial, account.wantsSprint = nil, false
        local destination = payload == "Hub" and CFrame.new(0, 5, 31) or frames[payload] * CFrame.new(0, 5, 32)
        move(player, character, destination)
        player:SetAttribute("Zone", payload)
    elseif command == "Craft" or command == "Buy" then
        local terminal = get(command == "Craft" and "CraftBench" or "ShopTerminal")
        if not Util.near(player, terminal, 17) or type(payload) ~= "string" or #payload > 30 then
            notice(player, "Use the fabricator or shop terminal in the workshop")
            return
        end
        local ok, message
        if command == "Craft" then ok, message = account:craft(payload) else ok, message = account:buy(payload) end
        notice(player, message)
        if ok and command == "Craft" then mark(player, "Workshop") end
        if ok and command == "Buy" then applyTrail(player) end
    elseif command == "Equip" then
        if type(payload) == "string" and #payload < 30 and account:equip(payload) then applyTrail(player) end
    elseif command == "UseCharge" then
        local _, message = account:useCharge()
        notice(player, message)
    elseif command == "AcceptQuest" or command == "ClaimQuest" then
        if not Util.near(player, guideRoot, 16) then notice(player, "Return to Wayfinder in the hub") return end
        local _, message
        if command == "AcceptQuest" then _, message = account:acceptQuest() else _, message = account:claimQuest() end
        notice(player, message)
    elseif command == "Save" then
        if not Util.near(player, get("SystemsTerminal"), 17) then notice(player, "Use the observatory terminal") return end
        if os.clock() - (lastSave[player] or -math.huge) < 10 then notice(player, "Wait ten seconds between checkpoints.") return end
        lastSave[player] = os.clock()
        mark(player, "Systems")
        local record = records[player]
        if record then
            task.spawn(function()
                local _, status = saveRecord(player, record, false)
                notice(player, status)
            end)
        end
    else
        rejected = rejected + 1
    end
    sync(player)
end)

local function setupCharacter(player, character)
    local root = character:WaitForChild("HumanoidRootPart", 10)
    local currentHumanoid = character:WaitForChild("Humanoid", 10)
    local account = accounts[player]
    if not root or not currentHumanoid or not account or player.Character ~= character then return end
    local checkpoint = account.trial and account.trial.checkpoint or 0
    move(player, character, account.trial and raceSpawn(checkpoint) or get("HubSpawn").CFrame + Vector3.new(0, 4, 0))
    currentHumanoid.WalkSpeed = Config.WalkSpeed
    applyTrail(player)
    currentHumanoid.Died:Connect(function() account.wantsSprint = false end)
end
local loading = {}
local function addPlayer(player)
    if loading[player] or accounts[player] then return end
    loading[player] = true
    player:SetAttribute("AtlasReady", false)
    local record = {}
    local saved, status
    if backend then
        record.store = LeaseStore.new(backend, HttpService:GenerateGUID(false), os.time, task.wait)
        record.handle, saved, status = record.store:acquire("User_" .. player.UserId)
    else
        status = "Session mode / cloud storage disabled"
    end
    record.account = Account.new(Catalog, Zones, saved)
    if player.Parent ~= Players then
        if record.store then record.store:save(record.handle, record.account:snapshot(), true) end
        loading[player] = nil
        return
    end
    records[player], accounts[player] = record, record.account
    player.RespawnLocation = get("HubSpawn")
    player:SetAttribute("SaveStatus", status)
    player:SetAttribute("MemoryCheckpoints", 0)
    sync(player)
    player:SetAttribute("AtlasReady", true)
    player.CharacterAdded:Connect(function(character) setupCharacter(player, character) end)
    if player.Character then task.spawn(setupCharacter, player, player.Character) end
    loading[player] = nil
end
Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(player)
    local record = records[player]
    accounts[player], records[player], checkpoints[player] = nil, nil, nil
    lastTravel[player], lastSave[player], lastPad[player] = nil, nil, nil
    limiter:forget(player)
    promptLimiter:forget(player)
    combat:forget(player)
    if navigator then navigator:forget(player) end
    if record and record.store then
        pendingFinalSaves = pendingFinalSaves + 1
        task.spawn(function()
            local ok = pcall(saveRecord, player, record, true)
            if not ok then warn("Atlas final save raised an error") end
            pendingFinalSaves = pendingFinalSaves - 1
        end)
    end
end)
for _, player in ipairs(Players:GetPlayers()) do task.spawn(addPlayer, player) end

local accumulator, diagnosticAt, serverTicks = 0, 0, 0
RunService.Heartbeat:Connect(function(dt)
    accumulator = accumulator + dt
    if accumulator < 0.1 then return end
    local elapsed = math.min(accumulator, 0.5)
    accumulator = 0
    systems:step()
    for player, account in pairs(accounts) do
        local character, root, currentHumanoid = Util.character(player)
        if root then
            local horizontalSpeed = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
            local sprinting = account:tick(elapsed, horizontalSpeed > 1)
            currentHumanoid.WalkSpeed = sprinting and Config.SprintSpeed or Config.WalkSpeed
            local closest, distance = "Hub", 60
            for id, center in pairs(centers) do
                local magnitude = (root.Position - center).Magnitude
                if magnitude < distance then closest, distance = id, magnitude end
            end
            player:SetAttribute("Zone", closest)
            if root.Position.Y < -16 then
                move(player, character, account.trial and raceSpawn(account.trial.checkpoint) or CFrame.new(0, 5, 31))
                if not account.trial then notice(player, "Back on the plaza.") end
            end
            if account.trial then
                if closest == "Traversal" and root.Position.Y < 5.7 then
                    move(player, character, raceSpawn(account.trial.checkpoint))
                end
                local nextIndex = account.trial.checkpoint + 1
                local target = trialPads[nextIndex]
                if target and (root.Position - target.Position).Magnitude < 7
                    and account:checkpoint(nextIndex, workspace:GetServerTimeNow()) then
                    event:FireClient(player, "Gate", nextIndex, target.Position)
                    sync(player)
                    if nextIndex == #trialPads then
                        local ok, time = account:finishTrial(workspace:GetServerTimeNow(), #trialPads)
                        if ok then
                            mark(player, "Traversal")
                            sync(player)
                            notice(player, string.format("Finish   %.2f s     /     Best   %.2f s", time, account.bestTrial))
                        end
                    end
                end
            end
            player:SetAttribute("Stamina", math.floor(account.stamina))
        end
    end
    if os.clock() - diagnosticAt >= 1 then
        diagnosticAt = os.clock()
        serverTicks = serverTicks + 1
        net:SetAttribute("ServerTicks", serverTicks)
        net:SetAttribute("RejectedRequests", rejected)
        net:SetAttribute("PlayerCount", #Players:GetPlayers())
        net:SetAttribute("SceneInstances", sceneCount)
        systemsBoard.Text = string.format("ATLAS    /    LIVE\n%02d   PLAYERS\n%d   INSTANCES\n%s", #Players:GetPlayers(), sceneCount, backend and "CLOUD CONFIGURED" or "SESSION ONLY")
    end
end)

task.spawn(function()
    task.wait(math.random(5, 12))
    while not closing do
        task.wait(Config.AutoSaveSeconds)
        for player, record in pairs(records) do
            if record.store and record.handle and record.handle.writable then task.spawn(saveRecord, player, record, false) end
        end
    end
end)
game:BindToClose(function()
    closing = true
    if navigator then navigator:destroy() end
    local pending = 0
    for player, record in pairs(records) do
        if record.store then
            pending = pending + 1
            task.spawn(function()
                local ok = pcall(saveRecord, player, record, true)
                if not ok then warn("Atlas shutdown save raised an error") end
                pending = pending - 1
            end)
        end
    end
    local deadline = os.clock() + 25
    while (pending > 0 or pendingFinalSaves > 0) and os.clock() < deadline do task.wait(0.1) end
end)

-- The yard can fail independently. Register player sessions, controls, the other
-- exhibits and cleanup before loading its module or creating the patrol.
local function startNavigation()
    local Navigator = require(script.Parent.Navigator)
    local robot, humanoid, root, head = Rig.create(world, "Pathfinder",
        context.point("AI", Vector3.new(-24, 4, 24)), Color3.fromRGB(183, 149, 255), false)
    local label = Util.sign(head, "PATHFINDER", "Navigation robot", Color3.fromRGB(206, 182, 255), 270)
    navigator = Navigator.new(robot, humanoid, root, frames.AI, label, context)
    navigator:start()
    Util.prompt(root, "Read navigation status", "Pathfinder", function(player, target)
        if near(player, target) then
            notice(player, "Use SEND ROBOT for a delivery. Toggle BARRIER to change its path.")
        end
    end)
end
local started, problem = xpcall(startNavigation, debug.traceback)
net:SetAttribute("NavigationReady", started)
if not started then
    warn("[Mechanics Atlas] Navigation Yard failed to start. " .. tostring(problem))
    if navigator then
        navigator:destroy()
        navigator = nil
    end
end
