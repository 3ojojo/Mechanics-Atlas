local Util = {}

function Util.part(parent, name, size, position, color, anchored)
    local item = Instance.new("Part")
    item.Name = name
    item.Size = size
    item.CFrame = CFrame.new(position)
    item.Anchored = anchored ~= false
    item.Color = color
    item.Material = Enum.Material.SmoothPlastic
    item.TopSurface = Enum.SurfaceType.Smooth
    item.BottomSurface = Enum.SurfaceType.Smooth
    item.Parent = parent
    return item
end

function Util.sign(parent, title, body, color, width)
    local gui = Instance.new("BillboardGui")
    gui.Name = "AtlasSign"
    gui.Size = UDim2.fromOffset(math.min(width or 240, 280), 64)
    gui.StudsOffsetWorldSpace = Vector3.new(0, 2.75, 0)
    gui.MaxDistance = 48
    gui.AlwaysOnTop = false
    gui.Parent = parent
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundColor3 = Color3.fromRGB(12, 21, 36)
    label.BackgroundTransparency = 0.08
    label.BorderSizePixel = 0
    label.TextColor3 = color or Color3.fromRGB(231, 239, 251)
    label.TextSize = 17
    label.Font = Enum.Font.GothamMedium
    label.TextWrapped = true
    label.Text = title .. "\n" .. body
    label.Parent = gui
    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0, 10)
    padding.PaddingRight = UDim.new(0, 10)
    padding.Parent = label
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = label
    local border = Instance.new("UIStroke")
    border.ApplyStrokeMode, border.Color, border.Transparency = Enum.ApplyStrokeMode.Border, color, 0.42
    border.Parent = label
    return label
end

-- Attached trim is cosmetic. Only the owning assembly contributes mass or collisions.
function Util.trim(parent, main, name, size, frame, color, material, shape)
    local item = Util.part(parent, name, size, main.Position, color, false)
    item.CFrame = main.CFrame * frame
    item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
    item.Massless, item.CastShadow = true, false
    item.Material = material or Enum.Material.SmoothPlastic
    item.Shape = shape or Enum.PartType.Block
    local weld = Instance.new("WeldConstraint")
    weld.Part0, weld.Part1, weld.Parent = main, item, main
    return item
end

function Util.prompt(parent, action, object, callback)
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = action
    prompt.ObjectText = object
    prompt.MaxActivationDistance = 11
    prompt.HoldDuration = 0
    prompt.RequiresLineOfSight = false
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
    prompt.Parent = parent
    prompt.Triggered:Connect(function(player)
        if prompt.Enabled then callback(player, parent, prompt) end
    end)
    return prompt
end

function Util.character(player)
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not root or not humanoid or humanoid.Health <= 0 then return nil end
    return character, root, humanoid
end

function Util.near(player, part, distance)
    local _, root = Util.character(player)
    if not root or not part or not part.Parent then return false end
    local magnitude = (root.Position - part.Position).Magnitude
    return magnitude == magnitude and magnitude <= distance
end

function Util.finiteVector(value)
    if typeof(value) ~= "Vector3" then return false end
    for _, component in ipairs({value.X, value.Y, value.Z}) do
        if component ~= component or math.abs(component) == math.huge or math.abs(component) > 100000 then return false end
    end
    return true
end

return Util
