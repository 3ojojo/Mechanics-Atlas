local TextService = game:GetService("TextService")
local Signage = {}

-- Rebuild imported text through the engine API. Text has an explicit measured size.
function Signage.configure(gui)
    local part = gui.Parent
    local original = gui:FindFirstChild("Legend")
    if not part or not part:IsA("BasePart") or not original then return end
    local text, color = original.Text, original.TextColor3
    original:Destroy()
    local width = math.max(64, math.floor(128 * part.Size.X / part.Size.Y + .5))
    gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
    gui.CanvasSize = Vector2.new(width, 128)
    gui.LightInfluence, gui.Brightness = 0, 1
    local label = Instance.new("TextLabel")
    label.Name = "Legend"
    label.Size, label.Position = UDim2.fromScale(.92, .84), UDim2.fromScale(.04, .08)
    label.BackgroundTransparency, label.BorderSizePixel = 1, 0
    label.Font = Enum.Font.GothamBold
    label.TextColor3 = color
    label.TextXAlignment, label.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
    label.TextScaled, label.TextWrapped, label.AutoLocalize = false, false, false
    label.TextTruncate = Enum.TextTruncate.None
    local function fit()
        local bounds = TextService:GetTextSize(label.Text, 100, label.Font, Vector2.new(100000, 100000))
        local scale = math.min(1, width * .89 / math.max(1, bounds.X), 102 / math.max(1, bounds.Y))
        label.TextSize = math.max(10, math.floor(100 * scale))
    end
    label:GetPropertyChangedSignal("Text"):Connect(fit)
    label.Text = text
    fit()
    label.Parent = gui
end

function Signage.configureWorld(world)
    for _, item in ipairs(world:GetDescendants()) do
        if item:IsA("SurfaceGui") and item.Name == "Signage" then Signage.configure(item) end
    end
end

return Signage
