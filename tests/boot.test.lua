-- Runs the packaged server, modules and both clients with tests/runtime.lua.
-- The original R2 place fails before the first assertion at Gameplay:109.
local rows=assert(...,"Use scripts/check_lua.py to load the place")
local runtime=dofile("tests/runtime.lua")

local function exercise(failure)
    local rt=runtime(rows,failure)
    local game,world=rt.game,rt.world
    local V=rt.services.Vector3.new
    local function part(name) return assert(world:FindFirstChild(name,true),name) end

    -- One avatar exists at boot. A second player joins after initialization.
    local player=rt:add("Visitor")
    rt:execute(game.ServerScriptService.AtlasServer.Gameplay)
    local net=game.ReplicatedStorage.AtlasNet
    assert(net:GetAttribute("NavigationReady")==not failure,rt.warnings[1] or "Missing navigation state")
    assert(net:GetAttribute("BuildRevision")==3)
    if failure then
        assert(#rt.warnings==1 and rt.warnings[1]:find("Injected navigation startup error"))
        assert(not world.Pathfinder and not part("AITestConsole").ProximityPrompt)
    else
        assert(#rt.warnings==0 and world.Pathfinder and world.NavigationRoute)
    end
    local late=rt:add("Late join")
    for _,p in ipairs({player,late}) do
        assert(p:GetAttribute("AtlasReady") and p:GetAttribute("Credits")==20)
        assert(p.RespawnLocation==part("HubSpawn"))
        assert((p.Character.PrimaryPart.Position-V(0,5.03,31)).Magnitude<.01)
    end
    local scripts=game.StarterPlayer.StarterPlayerScripts
    rt:execute(scripts.Main)
    rt:execute(scripts.Coast)
    local hud=assert(player.PlayerGui.MechanicsAtlasHUD)
    local function itemWithText(text)
        for _,o in ipairs(hud:GetDescendants()) do
            if o.Text==text then return o end
        end
    end
    local root,humanoid=player.Character.PrimaryPart,player.Character.Humanoid
    local function tick(dt)
        rt:advance(dt)
        game.RunService.Heartbeat:fire(dt)
    end
    local function near(target)
        root.Position=target.Position+V(0,1,4)
        player.Character.Head.Position=root.Position+V(0,1.5,0)
    end
    local used={}
    local function interact(target)
        if type(target)=="string" then target=part(target) end
        local prompt=assert(target:FindFirstChildOfClass("ProximityPrompt"),"Missing prompt on "..target.Name)
        assert(prompt.Enabled and prompt.KeyboardKeyCode=="KeyCode.E" and prompt.HoldDuration==0)
        near(target)
        assert((root.Position-target.Position).Magnitude<prompt.MaxActivationDistance)
        prompt.Triggered:fire(player)
        used[prompt]=true
    end
    local function occurred(kind,first)
        for i=first or 1,#rt.outputs do
            if rt.outputs[i].player==player and rt.outputs[i][1]==kind then return rt.outputs[i] end
        end
    end
    local function key(name)
        game.UserInputService.InputBegan:fire({KeyCode="KeyCode."..name},false)
    end
    local function close() key("ButtonB") end
    assert(itemWithText("MECHANICS  ATLAS  /  R3  /  READY"))
    assert(player:GetAttribute("Stamina")==100 and humanoid.WalkSpeed==16)
    -- Use the client bindings to drive the real server event, then step the game.
    root.AssemblyLinearVelocity=V(0,0,-16)
    rt:input("LeftShift","Begin")
    tick(.25)
    assert(humanoid.WalkSpeed==25 and player:GetAttribute("Stamina")==95)
    rt:input("LeftShift","End")
    tick(.25)
    assert(humanoid.WalkSpeed==16 and player:GetAttribute("Stamina")==99)
    rt:input("RightShift","Begin")
    tick(.25)
    assert(humanoid.WalkSpeed==25)
    game.UserInputService.WindowFocusReleased:fire()
    tick(.5)
    assert(humanoid.WalkSpeed==16 and player:GetAttribute("Stamina")==100)
    rt:input("Q","Begin")
    local dash=assert(root:FindFirstChildOfClass("LinearVelocity"),"Missing dash constraint")
    assert(dash.Attachment0.Parent==root and math.abs(dash.VectorVelocity.Magnitude-68)<.01)
    assert(occurred("Dash")[3]==1.5 and player:GetAttribute("Stamina")==75)
    local before=#rt.outputs
    rt:input("Q","Begin")
    assert(#rt.outputs==before and player:GetAttribute("Stamina")==75,"Duplicate dash on cooldown")
    tick(.25)
    assert(not dash.Parent and not root:FindFirstChildOfClass("Attachment"),"Dash did not expire")
    rt:input("ButtonL3","Begin")
    tick(.25)
    assert(humanoid.WalkSpeed==25)
    rt:input("ButtonL3","Cancel")
    tick(.25)
    assert(humanoid.WalkSpeed==16)
    root.AssemblyLinearVelocity=V()
    tick(1)
    rt:input("ButtonY","Begin")
    assert(root:FindFirstChildOfClass("LinearVelocity"),"Controller dash after cooldown")
    tick(.25)

    -- A distant prompt must fail. A nearby E must round-trip to actual client UI.
    local guide=world.AtlasGuide.HumanoidRootPart
    guide.ProximityPrompt.Triggered:fire(player)
    assert(not occurred("Dialogue"))
    interact(guide)
    assert(occurred("Dialogue") and itemWithText("Wayfinder"))
    before=#rt.sent
    rt:input("Q","Begin")
    rt:input("LeftShift","Begin")
    assert(#rt.sent==before,"Modal must suppress movement shortcuts")
    assert(itemWithText("Start the tour")).Activated:fire()
    assert(player:GetAttribute("QuestState")=="Active")
    assert(late:GetAttribute("QuestState")=="Available")
    interact("MapConsole")
    assert(itemWithText("Island map"))
    assert(itemWithText("Combat Range")).Parent.Activated:fire()
    assert(player:GetAttribute("Zone")=="Combat" and (root.Position-V(0,5,-153)).Magnitude<.01)
    tick(.3)
    interact("Armory")
    local tool=assert(player.Character.AtlasBlaster,"No tool on character")
    assert(tool:IsA("Tool") and tool.Handle and tool.Emitter and not player.Backpack.AtlasBlaster)
    interact("Armory")
    assert(tool==player.Character.AtlasBlaster and not late.Character.AtlasBlaster)
    local target=world.TrainingTarget2
    rt.hit={Instance=target.Visor,Position=target.Visor.Position}
    tool.Activated:fire()
    assert(occurred("Hit")[3]==50 and itemWithText("HEADSHOT   −50"))
    tick(.3)
    tool.Activated:fire()
    assert(player:GetAttribute("StationCount")==1 and player:GetAttribute("Credits")==35)
    assert(late:GetAttribute("StationCount")==0 and target.Head.Transparency==1)

    -- Every INFO panel and all the remaining registered prompts are exercised.
    local zones=rt.services.require(game.ReplicatedStorage.AtlasShared.Zones)
    for _,zone in ipairs(zones) do
        tick(.32)
        before=#rt.outputs
        interact(zone.id.."Panel")
        assert(occurred("Inspect",before+1)[2]==zone.id)
        assert(itemWithText(zone.name))
        close()
    end
    if not failure then
        tick(.4)
        interact(world.Pathfinder.HumanoidRootPart)
        assert(occurred("Notice",#rt.outputs)[2]:find("SEND ROBOT"))
        interact("AIGateConsole")
        tick(.8)
        assert(net:GetAttribute("AIGateOpen") and not part("NavigationGate").CanCollide)
        local count=#rt.paths
        interact("AITestConsole")
        tick(1)
        local here=V(131,0,-131)
        local forward=V(math.sqrt(.5),0,-math.sqrt(.5))
        assert(#rt.paths>count,"Delivery did not request a path")
        local delivery=rt.paths[#rt.paths]
        assert((delivery.from-(here-forward*21+V(0,4,0))).Magnitude<.01,"Wrong dispatch origin")
        assert((delivery.to-(here+forward*23+V(0,4,0))).Magnitude<.01,"Wrong delivery goal")
        assert(player:GetAttribute("StationCount")==2)
    end
    for _,kind in ipairs({"Ore","Circuit"}) do
        for i=1,4 do
            tick(.35)
            interact(kind.."Node"..i)
            assert(player:GetAttribute("InventoryJson")[kind]==i)
        end
    end
    tick(.35)
    interact("CraftBench")
    net.Action:FireServer("Craft","PulseCharge")
    assert(player:GetAttribute("InventoryJson").PulseCharge==1)
    close()
    tick(.35)
    interact("ShopTerminal")
    net.Action:FireServer("Buy","CyanTrail")
    assert(player:GetAttribute("Equipped")=="CyanTrail")
    close()
    tick(.4)
    interact("TrialStart")
    assert(player:GetAttribute("TrialStarted")>0)
    for i=1,5 do
        root.Position=part("TrialGate"..i).Position
        tick(.5)
    end
    assert(player:GetAttribute("BestTrial")==2.5)
    local pad=part("JumpPad")
    assert(pad.CanTouch)
    near(pad)
    pad.Touched:fire(root)
    assert(root.AssemblyLinearVelocity.Y==72)
    for _,name in ipairs({"GravityConsole","PhysicsCrate","PendulumBob","LiftTop",
            "Switch2","Switch1","Switch3","GardenConsole","DayNightConsole","SystemsTerminal"}) do
        tick(.4)
        interact(name)
    end
    assert(not net:GetAttribute("LowGravity") and net:GetAttribute("Night"))
    assert(not part("VaultDoor").CanCollide and net:GetAttribute("GardenSeed")==20264)
    assert(itemWithText("Save checkpoint")).Activated:fire()
    assert(player:GetAttribute("MemoryCheckpoints")==1)
    close()
    assert(player:GetAttribute("StationCount")== (failure and 7 or 8))
    assert(player:GetAttribute("QuestState")=="Ready")
    assert(target.Head.Transparency==0)
    local total=0
    for _,o in ipairs(world:GetDescendants()) do
        if o:IsA("ProximityPrompt") then
            assert(used[o],"Unexercised prompt "..o.ActionText)
            total=total+1
        end
    end
    tick(.4)
    interact(guide)
    assert(itemWithText("Claim 60 credits")).Activated:fire()
    assert(player:GetAttribute("QuestState")=="Claimed")
    local previous=player:GetAttribute("StationCount")
    humanoid.Died:fire()
    local model=rt:character(player)
    root,humanoid=model.PrimaryPart,model.Humanoid
    assert(model.Humanoid.WalkSpeed==16 and player:GetAttribute("StationCount")==previous)
    assert(model.PrimaryPart.AtlasTrail and not model.AtlasBlaster)
    tick(.4)
    interact("Armory")
    assert(model.AtlasBlaster and model.AtlasBlaster~=tool)
    game.Players.PlayerRemoving:fire(late)
    game.Players.PlayerRemoving:fire(player)
    rt.shutdown()
    assert(not world.Pathfinder)
    print(("Packaged scripts (%s): sprint, dash, Wayfinder, blaster, all %d active prompts, %d stamps, late join, respawn and shutdown passed.")
        :format(failure and "injected robot failure" or "normal",total,previous))
end
exercise(false)
exercise(true)
