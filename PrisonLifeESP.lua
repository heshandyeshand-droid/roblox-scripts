--[[
    Prison Life — Hitbox + ESP
    Executor: Solara (works in most others too)

    Modern dark UI · draggable · minimize · K hides/shows the window

    Load with:
    loadstring(game:HttpGet("https://raw.githubusercontent.com/YOU/REPO/main/PrisonLifeESP.lua"))()
]]

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local LocalPlayer = Players.LocalPlayer

-- ── State ───────────────────────────────────────────────
local S = {
    hitbox = true, hitboxSize = 1.5, hitboxMode = "resize",
    boxes = true, health = true, teamColors = true,
    highlight = false,
    visible = true,
}
local shuttingDown = false

-- ── Palette (modern dark) ───────────────────────────────
local C = {
    bg = Color3.fromRGB(22, 24, 31),
    card = Color3.fromRGB(31, 34, 44),
    cardHover = Color3.fromRGB(38, 42, 54),
    accent = Color3.fromRGB(108, 140, 255),
    text = Color3.fromRGB(236, 238, 244),
    sub = Color3.fromRGB(139, 144, 159),
    stroke = Color3.fromRGB(45, 49, 62),
    on = Color3.fromRGB(108, 140, 255),
    off = Color3.fromRGB(107, 114, 134),
}

-- ── Typography & motion ────────────────────────────────
-- TextLabel.Font expects an Enum.Font (not a Font object), so stay on
-- the enum families. Enum.Font.Code is the classic monospace face.
local BODY = Enum.Font.Gotham
local BOLD = Enum.Font.GothamBold
local MONO = Enum.Font.Code

-- Respect the player's reduced-motion setting (ui-design: animation §6)
local function ti(seconds, style, dir)
    if GuiService.ReducedMotionEnabled then
        return TweenInfo.new(0, Enum.EasingStyle.Linear, dir or Enum.EasingDirection.Out)
    end
    return TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out)
end

-- Re-run guard: wipe a previous copy of this script's UI
local old = CoreGui:FindFirstChild("PL_ExploitUI")
if old then old:Destroy() end
for _, ch in ipairs(CoreGui:GetChildren()) do
    if ch:IsA("Highlight") and ch.Name == "PL_EspHighlight" then
        ch:Destroy()
    end
end

-- Connection registry so re-runs don't stack up orphaned listeners
if _G.PL_ExploitConns then
    for _, c in ipairs(_G.PL_ExploitConns) do
        pcall(function() c:Disconnect() end)
    end
end
_G.PL_ExploitConns = {}
local function track(c)
    table.insert(_G.PL_ExploitConns, c)
    return c
end

local gui = Instance.new("ScreenGui")
gui.Name = "PL_ExploitUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = CoreGui

-- Tiny builder: new(class, props, parent)
local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props) do inst[k] = v end
    inst.Parent = parent
    return inst
end

-- ── Window ──────────────────────────────────────────────
-- Fixed content height; on short screens (phone landscape) the
-- content scrolls and the window is clamped inside the viewport.
local W, H = 300, 390
local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
local winH = math.min(H, math.max(220, vp.Y - 16))
local initX = math.max(8, (vp.X - W) / 2)
local initY = math.max(8, (vp.Y - winH) / 2)

local main = new("Frame", {
    Name = "Main",
    Size = UDim2.fromOffset(W, winH),
    Position = UDim2.fromOffset(initX, initY),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 5,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, main)
new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.25 }, main)

local titleBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, 48),
    BackgroundColor3 = C.card,
    BorderSizePixel = 0,
    ZIndex = 6,
}, main)

local dot = new("Frame", {
    Size = UDim2.fromOffset(10, 10),
    Position = UDim2.fromOffset(14, 19),
    BackgroundColor3 = C.accent,
    BorderSizePixel = 0,
    ZIndex = 7,
}, titleBar)
new("UICorner", { CornerRadius = UDim.new(0, 3) }, dot)

new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(32, 0),
    Size = UDim2.new(1, -160, 1, 0),
    Text = "Prison Life",
    TextColor3 = C.text,
    Font = BOLD,
    TextSize = 16,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 7,
}, titleBar)

local minBtn = new("TextButton", {
    Size = UDim2.fromOffset(44, 44),
    Position = UDim2.new(1, -96, 0, 2),
    BackgroundTransparency = 1,
    Text = "–",
    TextColor3 = C.sub,
    Font = BOLD,
    TextSize = 20,
    AutoButtonColor = false,
    ZIndex = 7,
}, titleBar)

local closeBtn = new("TextButton", {
    Size = UDim2.fromOffset(44, 44),
    Position = UDim2.new(1, -48, 0, 2),
    BackgroundTransparency = 1,
    Text = "×",
    TextColor3 = C.sub,
    Font = BOLD,
    TextSize = 20,
    AutoButtonColor = false,
    ZIndex = 7,
}, titleBar)

-- ScrollingFrame + AutomaticCanvasSize so short screens (phone
-- landscape) scroll the controls instead of clipping them.
local content = new("ScrollingFrame", {
    Position = UDim2.fromOffset(0, 48),
    Size = UDim2.new(1, 0, 1, -48),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    -- X stays full-width; Y auto-sizes to the stacked cards.
    CanvasSize = UDim2.new(1, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.sub,
    ScrollBarImageTransparency = 0.4,
    ZIndex = 6,
}, main)
new("UIListLayout", {
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, content)
new("UIPadding", {
    PaddingTop = UDim.new(0, 4),
    PaddingBottom = UDim.new(0, 10),
    PaddingLeft = UDim.new(0, 14),
    PaddingRight = UDim.new(0, 14),
}, content)

-- ── Components ──────────────────────────────────────────
local function header(text, order)
    return new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = C.sub,
        Font = BOLD,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = order,
        ZIndex = 7,
    }, content)
end

local function toggle(text, order, default, onChange)
    local row = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 44),
        BackgroundColor3 = C.card,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = order,
        ZIndex = 7,
    }, content)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, row)

    new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -70, 1, 0),
        Text = text,
        TextColor3 = C.text,
        Font = BODY,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 8,
    }, row)

    local pill = new("Frame", {
        Size = UDim2.fromOffset(40, 22),
        Position = UDim2.new(1, -52, 0.5, -11),
        BackgroundColor3 = default and C.on or C.off,
        BorderSizePixel = 0,
        ZIndex = 8,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)

    local knob = new("Frame", {
        Size = UDim2.fromOffset(18, 18),
        Position = default and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        ZIndex = 9,
    }, pill)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)

    local state = default
    local function render(animated)
        local pillColor = state and C.on or C.off
        local knobPos = state and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2)
        if animated then
            TweenService:Create(pill, ti(0.18), { BackgroundColor3 = pillColor }):Play()
            TweenService:Create(knob, ti(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = knobPos }):Play()
        else
            pill.BackgroundColor3 = pillColor
            knob.Position = knobPos
        end
    end

    row.Activated:Connect(function()
        state = not state
        render(true)
        if onChange then onChange(state) end
    end)
    row.MouseEnter:Connect(function()
        TweenService:Create(row, ti(0.12), { BackgroundColor3 = C.cardHover }):Play()
    end)
    row.MouseLeave:Connect(function()
        TweenService:Create(row, ti(0.12), { BackgroundColor3 = C.card }):Play()
    end)

    render(false)
    return row
end

local function slider(text, order, min, max, default, suffix, onChange)
    local wrap = new("Frame", {
        Size = UDim2.new(1, 0, 0, 56),
        BackgroundColor3 = C.card,
        BorderSizePixel = 0,
        LayoutOrder = order,
        ZIndex = 7,
    }, content)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, wrap)

    new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(12, 6),
        Size = UDim2.new(1, -80, 0, 20),
        Text = text,
        TextColor3 = C.text,
        Font = BODY,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 8,
    }, wrap)

    local valueLabel = new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -70, 0, 6),
        Size = UDim2.fromOffset(58, 20),
        Text = string.format("%.1f", default) .. (suffix or ""),
        TextColor3 = C.accent,
        Font = MONO,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Right,
        ZIndex = 8,
    }, wrap)

    local trackBar = new("Frame", {
        Position = UDim2.fromOffset(12, 36),
        Size = UDim2.new(1, -24, 0, 6),
        BackgroundColor3 = C.off,
        BorderSizePixel = 0,
        ZIndex = 8,
    }, wrap)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, trackBar)

    local t0 = (default - min) / (max - min)
    local fill = new("Frame", {
        Size = UDim2.fromScale(t0, 1),
        BackgroundColor3 = C.accent,
        BorderSizePixel = 0,
        ZIndex = 9,
    }, trackBar)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)

    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(t0, 0.5),
        Size = UDim2.fromOffset(16, 16),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        ZIndex = 10,
    }, trackBar)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)

    local value = default
    local dragging = false

    local function setFromX(x)
        if shuttingDown then return end
        local t = math.clamp((x - trackBar.AbsolutePosition.X) / trackBar.AbsoluteSize.X, 0, 1)
        value = math.floor((min + t * (max - min)) * 10 + 0.5) / 10
        local ft = (value - min) / (max - min)
        fill.Size = UDim2.fromScale(ft, 1)
        knob.Position = UDim2.fromScale(ft, 0.5)
        valueLabel.Text = string.format("%.1f", value) .. (suffix or "")
        if onChange then onChange(value) end
    end

    wrap.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(input.Position.X)
        end
    end)
    track(UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            setFromX(i.Position.X)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    return wrap
end

-- Segmented control: one active choice out of 2-3 options.
local function segmented(text, order, options, defaultKey, onChange)
    local wrap = new("Frame", {
        Size = UDim2.new(1, 0, 0, 80),
        BackgroundColor3 = C.card,
        BorderSizePixel = 0,
        LayoutOrder = order,
        ZIndex = 7,
    }, content)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, wrap)

    new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -24, 0, 18),
        Text = text,
        TextColor3 = C.text,
        Font = BODY,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 8,
    }, wrap)

    local state = defaultKey
    local buttons = {}
    local function render()
        for key, entry in pairs(buttons) do
            local active = (key == state)
            entry.btn.BackgroundColor3 = active and C.accent or C.bg
            entry.btn.TextColor3 = active and C.bg or C.text
            entry.stroke.Color = active and C.accent or C.off
        end
    end

    local gap = 6
    local bw = math.floor((248 - gap * (#options - 1)) / #options)
    for i, opt in ipairs(options) do
        local btn = new("TextButton", {
            Position = UDim2.fromOffset(12 + (i - 1) * (bw + gap), 36),
            Size = UDim2.fromOffset(bw, 36),
            BackgroundColor3 = C.bg,
            BorderSizePixel = 0,
            Text = opt[2],
            TextColor3 = C.text,
            Font = BODY,
            TextSize = 14,
            AutoButtonColor = false,
            ZIndex = 8,
        }, wrap)
        new("UICorner", { CornerRadius = UDim.new(0, 7) }, btn)
        local stroke = new("UIStroke", { Color = C.off, Thickness = 1 }, btn)
        buttons[opt[1]] = { btn = btn, stroke = stroke }

        local key = opt[1]
        btn.Activated:Connect(function()
            if state == key or shuttingDown then return end
            state = key
            render()
            if onChange then onChange(state) end
        end)
    end
    render()
    return wrap
end

-- ── Hitbox ──────────────────────────────────────────────
-- Original sizes are stored in PL_OrigSize attributes so applying any
-- mode is idempotent and can be fully restored on disable/unload.
local HITBOX_PART = "PL_Hitbox"

local function clearHitboxBox(char)
    local box = char:FindFirstChild(HITBOX_PART)
    if box then box:Destroy() end
end

local function restoreHitbox(char)
    clearHitboxBox(char)
    for _, part in ipairs(char:GetChildren()) do
        if part:IsA("BasePart") and part.Name ~= HITBOX_PART then
            local orig = part:GetAttribute("PL_OrigSize")
            if orig then part.Size = orig end
        end
    end
end

-- Transparent welded box around the body (local-only, not replicated).
-- Works when the game maps a hit part to the character via its parent /
-- Humanoid; if a weapon checks specific part names, use Resize instead.
local function createHitboxBox(char, scale)
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local minX, minY, minZ, maxX, maxY, maxZ
    for _, part in ipairs(char:GetChildren()) do
        if part:IsA("BasePart") and part.Name ~= HITBOX_PART then
            local orig = part:GetAttribute("PL_OrigSize") or part.Size
            local p = part.Position
            local h = orig * 0.5
            minX = math.min(minX or (p.X - h.X), p.X - h.X)
            maxX = math.max(maxX or (p.X + h.X), p.X + h.X)
            minY = math.min(minY or (p.Y - h.Y), p.Y - h.Y)
            maxY = math.max(maxY or (p.Y + h.Y), p.Y + h.Y)
            minZ = math.min(minZ or (p.Z - h.Z), p.Z - h.Z)
            maxZ = math.max(maxZ or (p.Z + h.Z), p.Z + h.Z)
        end
    end
    if not minX then return end

    local center = Vector3.new((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2)
    local ext = Vector3.new(maxX - minX, maxY - minY, maxZ - minZ)
    local size = Vector3.new(
        math.max(ext.X, 2.2) + 0.2,
        math.max(ext.Y, 4.6) + 0.2,
        math.max(ext.Z, 1.2) + 0.2
    ) * scale

    local box = Instance.new("Part")
    box.Name = HITBOX_PART
    box.Size = size
    box.CFrame = CFrame.new(center) * root.CFrame.Rotation
    box.Anchored = false
    box.CanCollide = false
    box.CanQuery = true
    box.CanTouch = true
    box.Massless = true
    box.Transparency = 0.85
    box.Color = Color3.fromRGB(255, 105, 105)
    box.Material = Enum.Material.SmoothPlastic
    box.CastShadow = false
    box.TopSurface = Enum.SurfaceType.Smooth
    box.BottomSurface = Enum.SurfaceType.Smooth
    box.Parent = char

    local weld = Instance.new("WeldConstraint")
    weld.Part0 = root
    weld.Part1 = box
    weld.Parent = box
end

local function applyHitbox(char, mode, scale)
    if mode == "box" then
        restoreHitbox(char)
        createHitboxBox(char, scale)
        return
    end
    clearHitboxBox(char)
    for _, part in ipairs(char:GetChildren()) do
        if part:IsA("BasePart") and part.Name ~= HITBOX_PART then
            local orig = part:GetAttribute("PL_OrigSize")
            if not orig then
                orig = part.Size
                part:SetAttribute("PL_OrigSize", orig)
            end
            if mode == "root" then
                part.Size = (part.Name == "HumanoidRootPart") and (orig * scale) or orig
            else
                part.Size = orig * scale
            end
        end
    end
end

local function refreshHitboxes()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            if S.hitbox then
                applyHitbox(plr.Character, S.hitboxMode, S.hitboxSize)
            else
                restoreHitbox(plr.Character)
            end
        end
    end
end

local function hookPlayer(plr)
    if plr == LocalPlayer then return end
    track(plr.CharacterAdded:Connect(function(char)
        if S.hitbox then applyHitbox(char, S.hitboxMode, S.hitboxSize) end
    end))
    if plr.Character and S.hitbox then
        applyHitbox(plr.Character, S.hitboxMode, S.hitboxSize)
    end
end

for _, plr in ipairs(Players:GetPlayers()) do hookPlayer(plr) end
track(Players.PlayerAdded:Connect(hookPlayer))

-- Full unload: restores other players, removes ESP highlights, stops all
-- listeners and destroys the UI. Unlike × / K this cannot be reopened.
local function shutdown()
    if shuttingDown then return end
    shuttingDown = true
    if _G.PL_ExploitConns then
        for _, c in ipairs(_G.PL_ExploitConns) do
            pcall(function() c:Disconnect() end)
        end
    end
    _G.PL_ExploitConns = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            pcall(function() restoreHitbox(plr.Character) end)
        end
    end
    for _, ch in ipairs(CoreGui:GetChildren()) do
        if ch:IsA("Highlight") and ch.Name == "PL_EspHighlight" then
            ch:Destroy()
        end
    end
    _G.PL_TeleportSlots = nil
    gui:Destroy()
end

-- ── Sections ────────────────────────────────────────────
header("HITBOX", 1)
toggle("Enabled", 2, S.hitbox, function(v)
    S.hitbox = v
    refreshHitboxes()
end)
segmented("Mode", 3, {
    { "resize", "Resize" },
    { "root", "Root only" },
    { "box", "Box" },
}, S.hitboxMode, function(key)
    S.hitboxMode = key
    if S.hitbox then refreshHitboxes() end
end)
slider("Size", 4, 1, 3, S.hitboxSize, "x", function(v)
    S.hitboxSize = v
    if S.hitbox then refreshHitboxes() end
end)

header("ESP", 5)
toggle("Outline", 6, S.boxes, function(v) S.boxes = v end)
segmented("Outline style", 7, {
    { "box", "Box" },
    { "highlight", "Highlight" },
}, S.highlight and "highlight" or "box", function(key)
    S.highlight = (key == "highlight")
end)
toggle("Health bars", 8, S.health, function(v) S.health = v end)
toggle("Team colors", 9, S.teamColors, function(v) S.teamColors = v end)

new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 14),
    BackgroundTransparency = 1,
    Text = "Press K to hide / show this window",
    TextColor3 = C.sub,
    Font = BODY,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    LayoutOrder = 10,
    ZIndex = 7,
}, content)

-- ── Teleport slots ─────────────────────────────────────
local tpSlots = _G.PL_TeleportSlots or {}
for i = 1, 3 do
    local s = tpSlots[i]
    if not s then
        s = {}
        tpSlots[i] = s
    end
    s.name = s.name or ("Spot " .. i)
end
_G.PL_TeleportSlots = tpSlots

local function currentRootCFrame()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if root and hum and hum.Health > 0 then
        return root.CFrame
    end
    return nil
end

local function teleportTo(cf)
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then
        pcall(function() root.CFrame = cf end)
    end
end

header("TELEPORT", 11)

new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 14),
    BackgroundTransparency = 1,
    Text = "Snapshot where you stand, name it, and Go back later.",
    TextColor3 = C.sub,
    Font = BODY,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    LayoutOrder = 12,
    ZIndex = 7,
}, content)

local function tpSlotRow(index, order)
    local slot = tpSlots[index]
    local defaultName = "Spot " .. index

    local card = new("Frame", {
        Size = UDim2.new(1, 0, 0, 94),
        BackgroundColor3 = C.card,
        BorderSizePixel = 0,
        LayoutOrder = order,
        ZIndex = 7,
    }, content)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, card)

    local nameBox = new("TextBox", {
        Position = UDim2.fromOffset(10, 8),
        Size = UDim2.new(1, -64, 0, 36),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
        Text = slot.name or defaultName,
        PlaceholderText = defaultName,
        PlaceholderColor3 = C.sub,
        TextColor3 = C.text,
        Font = BODY,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        ZIndex = 8,
    }, card)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, nameBox)
    new("UIStroke", { Color = C.off, Thickness = 1 }, nameBox)

    local delBtn = new("TextButton", {
        Position = UDim2.new(1, -46, 0, 8),
        Size = UDim2.fromOffset(36, 36),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
        Text = "×",
        TextColor3 = C.text,
        Font = BOLD,
        TextSize = 18,
        AutoButtonColor = false,
        ZIndex = 8,
    }, card)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, delBtn)
    new("UIStroke", { Color = C.off, Thickness = 1 }, delBtn)

    local saveBtn = new("TextButton", {
        Position = UDim2.fromOffset(10, 50),
        Size = UDim2.fromOffset(122, 36),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
        Text = "Save here",
        TextColor3 = C.text,
        Font = BOLD,
        TextSize = 14,
        AutoButtonColor = false,
        ZIndex = 8,
    }, card)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, saveBtn)
    new("UIStroke", { Color = C.off, Thickness = 1 }, saveBtn)

    local goBtn = new("TextButton", {
        Position = UDim2.new(1, -132, 0, 50),
        Size = UDim2.fromOffset(122, 36),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
        Text = "Go",
        TextColor3 = C.sub,
        Font = BOLD,
        TextSize = 14,
        AutoButtonColor = false,
        ZIndex = 8,
    }, card)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, goBtn)
    local goStroke = new("UIStroke", { Color = C.off, Thickness = 1, Transparency = 0.4 }, goBtn)

    local function setName(raw)
        local n = string.gsub(raw or "", "^%s+", "")
        n = string.gsub(n, "%s+$", "")
        if n == "" then n = defaultName end
        if #n > 24 then n = string.sub(n, 1, 24) end
        slot.name = n
        return n
    end

    local function render()
        saveBtn.Text = slot.cf and "Overwrite" or "Save here"
        if slot.cf then
            goBtn.BackgroundColor3 = C.accent
            goBtn.TextColor3 = C.bg
            goStroke.Color = C.accent
            goStroke.Transparency = 0
        else
            goBtn.BackgroundColor3 = C.bg
            goBtn.TextColor3 = C.sub
            goStroke.Color = C.off
            goStroke.Transparency = 0.4
        end
    end

    nameBox.FocusLost:Connect(function()
        nameBox.Text = setName(nameBox.Text)
    end)

    saveBtn.Activated:Connect(function()
        local cf = currentRootCFrame()
        if cf then
            slot.cf = cf
            render()
        end
    end)

    goBtn.Activated:Connect(function()
        if slot.cf then teleportTo(slot.cf) end
    end)

    delBtn.Activated:Connect(function()
        slot.cf = nil
        slot.name = defaultName
        nameBox.Text = defaultName
        render()
    end)

    render()
end

for i = 1, 3 do
    tpSlotRow(i, 12 + i)
end

-- Full unload (not a hide): restores hitboxes, removes ESP/UI, stops listeners.
local unloadBtn = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundColor3 = Color3.fromRGB(64, 36, 42),
    BorderSizePixel = 0,
    Text = "Unload & close script",
    TextColor3 = Color3.fromRGB(255, 196, 196),
    Font = BOLD,
    TextSize = 14,
    AutoButtonColor = false,
    LayoutOrder = 30,
    ZIndex = 7,
}, content)
new("UICorner", { CornerRadius = UDim.new(0, 9) }, unloadBtn)
unloadBtn.Activated:Connect(shutdown)

-- ── Window controls ─────────────────────────────────────
local expanded = true
minBtn.Activated:Connect(function()
    expanded = not expanded
    TweenService:Create(main, ti(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Size = UDim2.fromOffset(W, expanded and winH or 48),
    }):Play()
end)

closeBtn.Activated:Connect(function()
    S.visible = false
    main.Visible = false
end)

-- Hover polish on title buttons
for _, b in ipairs({ minBtn, closeBtn }) do
    b.MouseEnter:Connect(function()
        TweenService:Create(b, ti(0.12), { TextColor3 = C.text }):Play()
    end)
    b.MouseLeave:Connect(function()
        TweenService:Create(b, ti(0.12), { TextColor3 = C.sub }):Play()
    end)
end

-- K hides / shows the window (ignored while typing in a TextBox)
track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.K then
        S.visible = not S.visible
        main.Visible = S.visible
    end
end))

-- Drag via the title bar (mouse + touch)
local dragging, dragStart, startPos
titleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
    end
end)
track(UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        local size = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or vp
        -- Keep the window reachable: never drag the title bar fully off-screen.
        local nx = math.clamp(startPos.X.Offset + delta.X, -(W - 88), math.max(0, size.X - 72))
        local ny = math.clamp(startPos.Y.Offset + delta.Y, 0, math.max(0, size.Y - 48))
        main.Position = UDim2.fromOffset(nx, ny)
    end
end))
track(UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end))

-- ── ESP ─────────────────────────────────────────────────
-- Pure ScreenGui overlays positioned with WorldToScreenPoint,
-- so no Drawing API dependency (works everywhere, incl. mobile).
local espFolder = new("Frame", {
    Name = "Esp",
    BackgroundTransparency = 1,
    Position = UDim2.fromScale(0, 0),
    Size = UDim2.fromScale(1, 1),
    ZIndex = 1,
}, gui)

local espCache = {}

-- Reads the player's actual team color (BrickColor.Color -> Color3),
-- so Prison Life's orange / blue / red teams just work.
local function getTeamColor3(plr)
    if not S.teamColors then return C.accent end
    local ok, c3 = pcall(function() return plr.TeamColor.Color end)
    if ok and typeof(c3) == "Color3" then return c3 end
    return C.accent
end

-- Short human-readable team tag. Colour alone is not an accessible
-- identifier, so the ESP also labels each box with the team.
local function teamTag(team)
    if not team then return "NEUTRAL" end
    local n = string.lower(team.Name)
    if string.find(n, "guard", 1, true) then return "GUARD" end
    if string.find(n, "criminal", 1, true) then return "CRIMINAL" end
    if string.find(n, "inmate", 1, true) or string.find(n, "prisoner", 1, true) then return "INMATE" end
    local name = string.upper(team.Name)
    return #name > 8 and string.sub(name, 1, 8) or name
end

local function healthColor(f)
    return Color3.fromRGB(math.floor(255 * (1 - f)), math.floor(210 * f + 30), 90)
end

local function ensureEsp(plr)
    local e = espCache[plr]
    if e then return e end

    local box = new("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(0, 0),
        Visible = false,
        ZIndex = 2,
    }, espFolder)
    local stroke = new("UIStroke", {
        Color = C.accent,
        Thickness = 1.5,
        Transparency = 0.05,
    }, box)

    local hpBg = new("Frame", {
        BackgroundColor3 = Color3.fromRGB(18, 20, 26),
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(4, 0),
        Visible = false,
        ClipsDescendants = true,
        ZIndex = 2,
    }, espFolder)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, hpBg)

    local hpFill = new("Frame", {
        BackgroundColor3 = Color3.fromRGB(120, 220, 120),
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.fromScale(1, 1),
        ZIndex = 3,
    }, hpBg)

    local tag = new("TextLabel", {
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(60, 13),
        Text = "",
        TextColor3 = C.text,
        Font = BOLD,
        TextSize = 11,
        TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
        TextStrokeTransparency = 0.5,
        TextXAlignment = Enum.TextXAlignment.Center,
        Visible = false,
        ZIndex = 2,
    }, espFolder)

    -- Highlight outline style (optional; box is used as fallback if the
    -- client can't create a Highlight). Parented to CoreGui and cleaned
    -- up by name so re-runs/shutdown never leave stale outlines behind.
    local okHl, hl = pcall(function()
        local h = Instance.new("Highlight")
        h.Name = "PL_EspHighlight"
        h.FillTransparency = 1
        h.OutlineColor = C.accent
        h.OutlineSize = 2
        h.OutlineTransparency = 0
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Enabled = false
        h.Parent = CoreGui
        return h
    end)
    if not okHl then hl = nil end

    e = { box = box, stroke = stroke, hpBg = hpBg, hpFill = hpFill, tag = tag, hl = hl }
    espCache[plr] = e
    return e
end

local function updateEsp()
    local cam = workspace.CurrentCamera
    if not cam then return end

    -- Both ESP layers off: free the overlays and skip all projection work.
    if not S.boxes and not S.health then
        if next(espCache) ~= nil then
            for plr, e in pairs(espCache) do
                e.box:Destroy()
                e.tag:Destroy()
                e.hpBg:Destroy()
                if e.hl then e.hl:Destroy() end
                espCache[plr] = nil
            end
        end
        return
    end

    local active = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            active[plr] = true
            local e = ensureEsp(plr)
            local char = plr.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local head = char and char:FindFirstChild("Head")
            local hum = char and char:FindFirstChildOfClass("Humanoid")

            if char and root and head and hum then
                local top = cam:WorldToScreenPoint(head.Position + Vector3.new(0, 0.7, 0))
                local bot = cam:WorldToScreenPoint(root.Position - Vector3.new(0, 3.1, 0))
                local mid = cam:WorldToScreenPoint(root.Position)

                if top.Z > 0 and bot.Z > 0 and mid.Z > 0 then
                    local yTop = math.min(top.Y, bot.Y)
                    local h = math.abs(bot.Y - top.Y)
                    local w = math.clamp(h * 0.5, 12, 140)
                    local x = mid.X

                    local useHl = S.highlight and e.hl ~= nil

                    e.box.Position = UDim2.fromOffset(x - w / 2, yTop)
                    e.box.Size = UDim2.fromOffset(w, h)
                    e.box.Visible = S.boxes and not useHl

                    if e.hl then
                        if e.hl.Adornee ~= char then e.hl.Adornee = char end
                        e.hl.Enabled = S.boxes and useHl
                    end

                    local f = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
                    e.hpBg.Position = UDim2.fromOffset(x - w / 2 - 8, yTop)
                    e.hpBg.Size = UDim2.fromOffset(4, h)
                    e.hpBg.Visible = S.health
                    e.hpFill.Size = UDim2.fromScale(1, f)
                    e.hpFill.BackgroundColor3 = healthColor(f)

                    -- Only touch colour/text properties when they change.
                    local col = getTeamColor3(plr)
                    local tagText = teamTag(plr.Team)
                    if e.color ~= col then
                        e.color = col
                        e.stroke.Color = col
                        if e.hl then e.hl.OutlineColor = col end
                    end
                    if e.tagText ~= tagText or e.tagColors ~= S.teamColors then
                        e.tagText = tagText
                        e.tagColors = S.teamColors
                        e.tag.Text = tagText
                        e.tag.TextColor3 = S.teamColors and col or C.text
                    end
                    e.tag.Position = UDim2.fromOffset(x, yTop - 14)
                    e.tag.Size = UDim2.fromOffset(math.max(64, w), 13)
                    e.tag.Visible = S.boxes
                else
                    e.box.Visible = false
                    e.tag.Visible = false
                    e.hpBg.Visible = false
                    if e.hl then e.hl.Enabled = false end
                end
            else
                e.box.Visible = false
                e.tag.Visible = false
                e.hpBg.Visible = false
                if e.hl then e.hl.Enabled = false end
            end
        end
    end

    -- Clean up ESP for players who left
    for plr, e in pairs(espCache) do
        if not active[plr] then
            e.box:Destroy()
            e.tag:Destroy()
            e.hpBg:Destroy()
            if e.hl then e.hl:Destroy() end
            espCache[plr] = nil
        end
    end
end

-- ~30 FPS is plenty for ESP and kinder to mobile batteries
local acc = 0
track(RunService.Heartbeat:Connect(function(dt)
    acc += dt
    if acc >= 0.033 then
        acc = 0
        updateEsp()
    end
end))

-- Kick things off
refreshHitboxes()
updateEsp()
