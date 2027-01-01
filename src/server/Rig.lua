local Util = require(script.Parent.Util)
local Rig = {}

function Rig.create(parent, name, position, color, stationary)
    local model = Instance.new("Model")
    model.Name = name
    local function body(id, size, offset, tint)
        local item = Util.part(model, id, size, position + offset, tint or color, false)
        item.CanCollide = id == "Torso"
        item.Massless = id ~= "HumanoidRootPart"
        return item
    end
    local root = body("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero)
    root.Transparency = 1
    root.Anchored = stationary == true
    local torso = body("Torso", Vector3.new(2, 2, 1), Vector3.zero)
    local head = body("Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0), Color3.fromRGB(220, 235, 250))
    local leftArm = body("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0))
    local rightArm = body("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0))
    local leftLeg = body("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), Color3.fromRGB(44, 58, 80))
    local rightLeg = body("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), Color3.fromRGB(44, 58, 80))
    local function joint(id, a, b, c0, c1)
        local motor = Instance.new("Motor6D")
        motor.Name, motor.Part0, motor.Part1 = id, a, b
        motor.C0, motor.C1 = c0 or CFrame.new(), c1 or CFrame.new()
        motor.Parent = a
    end
    joint("RootJoint", root, torso)
    joint("Neck", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -0.5, 0))
    joint("Left Shoulder", torso, leftArm, CFrame.new(-1, 0.5, 0), CFrame.new(0.5, 0.5, 0))
    joint("Right Shoulder", torso, rightArm, CFrame.new(1, 0.5, 0), CFrame.new(-0.5, 0.5, 0))
    joint("Left Hip", torso, leftLeg, CFrame.new(-0.5, -1, 0), CFrame.new(0, 1, 0))
    joint("Right Hip", torso, rightLeg, CFrame.new(0.5, -1, 0), CFrame.new(0, 1, 0))
    local shell, navy, brass = Color3.fromRGB(255,245,220), Color3.fromRGB(23,49,65), Color3.fromRGB(255,174,67)
    local v, f = Vector3.new, CFrame.new
    torso.Color, head.Color = shell, shell
    local function kit(owner, id, size, offset, tint, lit, shape)
        return Util.trim(model, owner, id, size, offset, tint, lit and Enum.Material.Neon or Enum.Material.SmoothPlastic, shape)
    end
    kit(head, "Faceplate", v(1.88,.84,.28), f(0,0,-.53), navy)
    kit(head, "Cap", v(2.24,.21,1.31), f(0,.54,-.06), navy)
    kit(head, "Antenna", v(.06,.64,.06), f(.7,.97,0), brass)
    kit(head, "Beacon", v(.27,.27,.27), f(.7,1.29,0), color, true, Enum.PartType.Ball)
    kit(torso, "Belt", v(2.04,.28,1.07), f(0,-.81,0), navy)
    kit(torso, "Insignia", v(.73,.73,.17), f(0,.23,-.54)*CFrame.Angles(0,0,math.pi/4), navy)
    kit(torso, "Heart", v(.43,.43,.2), f(0,.23,-.58)*CFrame.Angles(0,0,math.pi/4), color, true)
    kit(torso, "Backpack", v(1.62,1.66,.68), f(0,.1,.76), navy)
    for _, side in ipairs({-1,1}) do
        kit(head, "Optic", v(.21,.39,.1), f(side*.44,.05,-.7), color, true)
        kit(head, "Audio", v(.29,.69,.69), f(side*1.08,.01,0), brass, false, Enum.PartType.Cylinder)
        local arm, leg = side == -1 and leftArm or rightArm, side == -1 and leftLeg or rightLeg
        kit(arm, "Cuff", v(1.06,.46,1.08), f(0,-.69,0), navy)
        kit(arm, "Pauldron", v(1.11,.36,1.13), f(0,.79,0), shell)
        kit(leg, "Boot", v(.96,.47,1.29), f(0,-.68,-.1), brass)
    end
    local humanoid = Instance.new("Humanoid")
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoid.WalkSpeed = 10
    humanoid.Parent = model
    model.PrimaryPart = root
    if stationary then model:PivotTo(CFrame.new(position) * CFrame.Angles(0, math.pi, 0)) end
    model:SetAttribute("AtlasRobot", true)
    model.Parent = parent
    if not stationary then root:SetNetworkOwner(nil) end
    return model, humanoid, root, head
end

return Rig
