--[[
    BF TEST MENU  |  Luau  |  для твоего тестового плейса (клон Blox Fruits)
    Вкладки: Visual / Player / Teleport / World / Settings
    ESP: Фрукты, Острова, NPC, Игроки (у каждого свой переключатель, радиус, цвет, обводка)
    Формат подписи:  Название [1234m]
    Открыть/закрыть меню: RightShift (меняется в Settings)

    ВАЖНО: если в твоём плейсе объекты называются иначе — поправь CONFIG ниже.
]]

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting     = game:GetService("Lighting")
local CoreGui      = game:GetService("CoreGui")

local LP = Players.LocalPlayer

-- убрать старую копию при повторном запуске
local env = (getgenv and getgenv()) or _G
if env.__BF_TEST_MENU then
    pcall(function() env.__BF_TEST_MENU.Destroy() end)
end

----------------------------------------------------------------------
-- CONFIG (подгони под свой плейс)
----------------------------------------------------------------------
local CONFIG = {
    ToggleKey = Enum.KeyCode.RightShift,

    -- Фрукты: любой Tool/Model в workspace, имя которого содержит одно из слов
    FruitKeywords = { "fruit" },
    -- Исключения (чтобы не цеплять торговца, деревья и т.п.)
    FruitExclude  = { "dealer", "tree", "bush", "stand", "shop", "gacha" },

    -- Острова: пути от workspace. Дети этих папок (Model/BasePart) считаются островами
    IslandPaths = {
        { "Map" },
        { "_WorldOrigin", "Locations" },
        { "Islands" },
        { "Locations" },
    },
    -- Запасной вариант: объекты прямо в workspace, в имени которых есть это слово
    IslandNameKeywords = { "island" },
}

----------------------------------------------------------------------
-- THEME / SETTINGS
----------------------------------------------------------------------
local Theme = {
    Bg     = Color3.fromRGB(16, 16, 22),
    Panel  = Color3.fromRGB(24, 24, 34),
    Item   = Color3.fromRGB(33, 33, 47),
    Off    = Color3.fromRGB(60, 60, 78),
    Accent = Color3.fromRGB(125, 95, 255),
    Text   = Color3.fromRGB(235, 235, 245),
    Sub    = Color3.fromRGB(150, 150, 172),
}

local function newCat(color)
    return {
        Enabled = false, Outline = true, Name = true, Distance = true, Health = false,
        Unlimited = true, MaxDist = 5000, Color = color,
    }
end

local ESP = {
    TextSize = 14,
    FillTransparency = 0.85,
    Fruits  = newCat(Color3.fromRGB(255, 170, 0)),
    Islands = newCat(Color3.fromRGB(90, 255, 120)),
    NPCs    = newCat(Color3.fromRGB(255, 80, 80)),
    Players = newCat(Color3.fromRGB(70, 220, 255)),
}

local P = {
    Speed = false, SpeedVal = 60,
    Jump = false, JumpVal = 100,
    InfJump = false, Noclip = false,
    Fly = false, FlySpeed = 80,
    God = false,
}

local World = { Fullbright = false, NoFog = false, FOV = false, FOVVal = 90 }

----------------------------------------------------------------------
-- UTILS
----------------------------------------------------------------------
local alive = true
local Conns = {}

local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(Conns, c)
    return c
end

local function new(class, props, children)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do
        if k ~= "Parent" then inst[k] = v end
    end
    for _, c in ipairs(children or {}) do c.Parent = inst end
    if props and props.Parent then inst.Parent = props.Parent end
    return inst
end

local function corner(r)
    return new("UICorner", { CornerRadius = UDim.new(0, r or 8) })
end

local function stroke(color, th, tr)
    return new("UIStroke", {
        Color = color, Thickness = th or 1, Transparency = tr or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local function mount(inst)
    local ok = false
    if gethui then
        ok = pcall(function() inst.Parent = gethui() end)
    end
    if not ok or not inst.Parent then
        ok = pcall(function() inst.Parent = CoreGui end)
    end
    if not ok or not inst.Parent then
        inst.Parent = LP:WaitForChild("PlayerGui")
    end
end

local Gui = new("ScreenGui", {
    Name = "BFTestMenu", ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
})
mount(Gui)

local ESPFolder = Instance.new("Folder")
ESPFolder.Name = "BFTestESP"
mount(ESPFolder)

----------------------------------------------------------------------
-- ESP CORE
----------------------------------------------------------------------
local entries = {}
local MAX_HL = 31 -- лимит Highlight в Roblox

local function mainPart(target)
    if target:IsA("BasePart") then return target end
    if target:IsA("Tool") then
        return target:FindFirstChild("Handle") or target:FindFirstChildWhichIsA("BasePart", true)
    end
    if target:IsA("Model") then
        return target.PrimaryPart
            or target:FindFirstChild("HumanoidRootPart")
            or target:FindFirstChildWhichIsA("BasePart", true)
    end
    return nil
end

local function getPos(target)
    if target:IsA("Tool") then
        local p = mainPart(target)
        return p and p.Position
    end
    if target:IsA("PVInstance") then
        return target:GetPivot().Position
    end
    return nil
end

local function createEntry(target, cat, label)
    if entries[target] then return end
    local e = { target = target, cat = cat, label = label or target.Name }
    if cat == "Islands" then
        local h = Instance.new("Part")
        h.Name = "IslandAnchor"
        h.Anchored = true
        h.CanCollide = false
        h.CanQuery = false
        h.CanTouch = false
        h.Transparency = 1
        h.Size = Vector3.one
        h.Parent = workspace.CurrentCamera or workspace
        e.helper = h
    end
    entries[target] = e
end

local function removeEntry(target)
    local e = entries[target]
    if not e then return end
    entries[target] = nil
    if e.bb then e.bb:Destroy() end
    if e.hl then e.hl:Destroy() end
    if e.helper then e.helper:Destroy() end
end

local function ensureGui(e)
    if e.bb and e.bb.Parent and e.bb.Adornee then return true end
    if e.bb then e.bb:Destroy() e.bb = nil end
    local adornee = e.helper or mainPart(e.target)
    if not adornee then return false end
    local bb = new("BillboardGui", {
        Name = "ESP", Adornee = adornee, AlwaysOnTop = true,
        Size = UDim2.fromOffset(320, 40),
        StudsOffset = e.helper and Vector3.zero or Vector3.new(0, 3, 0),
        MaxDistance = math.huge, LightInfluence = 0, ResetOnSpawn = false,
    })
    e.lbl = new("TextLabel", {
        Name = "T", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold, TextSize = 14, Text = "",
        TextStrokeTransparency = 0.3, TextStrokeColor3 = Color3.new(0, 0, 0),
        Parent = bb,
    })
    bb.Parent = ESPFolder
    e.bb = bb
    return true
end

local function fmtDist(d)
    return string.format("%.0f", d) .. "m"
end

local function updateESP()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local origin = root and root.Position or cam.CFrame.Position

    local hlList = {}

    for target, e in pairs(entries) do
        if not target.Parent or not target:IsDescendantOf(workspace) then
            removeEntry(target)
        else
            local cfg = ESP[e.cat]
            local pos = getPos(target)
            local show = false
            local dist = 0

            if pos and cfg.Enabled then
                dist = (pos - origin).Magnitude
                show = cfg.Unlimited or dist <= cfg.MaxDist
            end

            if show and ensureGui(e) then
                if e.helper then e.helper.Position = pos end
                e.bb.Enabled = true

                local parts = {}
                if cfg.Name then table.insert(parts, e.label) end
                if cfg.Distance then
                    table.insert(parts, "[" .. fmtDist(dist) .. "]")
                end
                if cfg.Health then
                    local hum = target:FindFirstChildOfClass("Humanoid")
                    if hum then
                        table.insert(parts, string.format("HP %d/%d", hum.Health, hum.MaxHealth))
                    end
                end
                e.lbl.Text = table.concat(parts, " ")
                e.lbl.TextColor3 = cfg.Color
                e.lbl.TextSize = ESP.TextSize

                if cfg.Outline then
                    table.insert(hlList, { e = e, d = dist, cfg = cfg })
                elseif e.hl then
                    e.hl.Enabled = false
                end
            else
                if e.bb then e.bb.Enabled = false end
                if e.hl then e.hl.Enabled = false end
            end
        end
    end

    table.sort(hlList, function(a, b) return a.d < b.d end)
    for i, item in ipairs(hlList) do
        local e = item.e
        if i <= MAX_HL then
            if not e.hl or not e.hl.Parent then
                e.hl = new("Highlight", {
                    Name = "HL", Adornee = e.target,
                    DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
                    OutlineTransparency = 0, Parent = ESPFolder,
                })
            end
            e.hl.Adornee = e.target
            e.hl.FillColor = item.cfg.Color
            e.hl.OutlineColor = item.cfg.Color
            e.hl.FillTransparency = ESP.FillTransparency
            e.hl.Enabled = true
        elseif e.hl then
            e.hl.Enabled = false
        end
    end
end

-- Классификация объектов
local function isPlayerModel(m)
    return Players:GetPlayerFromCharacter(m) ~= nil
end

local function matchFruit(inst)
    if not (inst:IsA("Tool") or inst:IsA("Model")) then return false end
    local n = inst.Name:lower()
    local ok = false
    for _, k in ipairs(CONFIG.FruitKeywords) do
        if n:find(k, 1, true) then ok = true break end
    end
    if not ok then return false end
    for _, k in ipairs(CONFIG.FruitExclude) do
        if n:find(k, 1, true) then return false end
    end
    if inst:IsA("Model") and inst:FindFirstChildOfClass("Humanoid") then return false end
    if inst:FindFirstAncestorWhichIsA("Tool") then return false end
    local p = inst.Parent
    while p and p ~= workspace do
        if entries[p] then return false end
        p = p.Parent
    end
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl.Character and inst:IsDescendantOf(pl.Character) then return false end
    end
    return true
end

local function classify(inst)
    if not alive then return end
    if inst:IsA("Humanoid") then
        local m = inst.Parent
        if m and m:IsA("Model") and not isPlayerModel(m) and not entries[m] then
            createEntry(m, "NPCs", m.Name)
        end
    elseif matchFruit(inst) then
        createEntry(inst, "Fruits", inst.Name)
    end
end

local function resolvePath(path)
    local cur = workspace
    for _, name in ipairs(path) do
        cur = cur and cur:FindFirstChild(name)
        if not cur then return nil end
    end
    return cur
end

local function addIsland(obj)
    if obj:IsA("Model") or obj:IsA("BasePart") then
        if not isPlayerModel(obj) then createEntry(obj, "Islands", obj.Name) end
    end
end

local function scanIslands()
    for _, path in ipairs(CONFIG.IslandPaths) do
        local folder = resolvePath(path)
        if folder then
            for _, child in ipairs(folder:GetChildren()) do
                if child:IsA("Folder") then
                    for _, sub in ipairs(child:GetChildren()) do addIsland(sub) end
                else
                    addIsland(child)
                end
            end
        end
    end
    for _, child in ipairs(workspace:GetChildren()) do
        local n = child.Name:lower()
        for _, k in ipairs(CONFIG.IslandNameKeywords) do
            if n:find(k, 1, true) then addIsland(child) break end
        end
    end
end

local function initialScan()
    task.spawn(function()
        local n = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            if not alive then return end
            classify(d)
            n += 1
            if n % 1500 == 0 then task.wait() end
        end
        scanIslands()
    end)
end

local function fullRescan()
    for t in pairs(entries) do removeEntry(t) end
    initialScan()
end

connect(workspace.DescendantAdded, function(d)
    task.defer(classify, d)
end)

task.spawn(function()
    local t = 0
    while alive do
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP and pl.Character and not entries[pl.Character] then
                createEntry(pl.Character, "Players", pl.Name)
            end
        end
        if t % 3 == 0 then scanIslands() end
        t += 1
        task.wait(1)
    end
end)

initialScan()

local acc = 0
connect(RunService.Heartbeat, function(dt)
    acc += dt
    if acc >= 0.1 then
        acc = 0
        pcall(updateESP)
    end
end)

----------------------------------------------------------------------
-- PLAYER / WORLD FEATURES
----------------------------------------------------------------------
local function getChar()
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    return char, hum, root
end

local function teleportTo(pos, up)
    local _, _, root = getChar()
    if root then
        root.CFrame = CFrame.new(pos + Vector3.new(0, up or 5, 0))
        root.AssemblyLinearVelocity = Vector3.zero
    end
end

local flyBV, flyBG
local function setFly(state)
    P.Fly = state
    if not state then
        if flyBV then flyBV:Destroy() flyBV = nil end
        if flyBG then flyBG:Destroy() flyBG = nil end
        local _, hum = getChar()
        if hum then hum.PlatformStand = false end
    end
end

connect(UIS.JumpRequest, function()
    if P.InfJump then
        local _, hum = getChar()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

connect(RunService.Stepped, function()
    if P.Noclip then
        local char = LP.Character
        if char then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
            end
        end
    end
end)

local origLighting = {
    Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime,
    FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart,
    GlobalShadows = Lighting.GlobalShadows,
    Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
}

local function restoreLighting()
    for k, v in pairs(origLighting) do
        pcall(function() Lighting[k] = v end)
    end
end

connect(RunService.Heartbeat, function()
    local _, hum, root = getChar()
    local cam = workspace.CurrentCamera

    if hum then
        if P.Speed then hum.WalkSpeed = P.SpeedVal end
        if P.Jump then hum.UseJumpPower = true hum.JumpPower = P.JumpVal end
        if P.God then hum.MaxHealth = math.huge hum.Health = math.huge end
    end

    if P.Fly and hum and root and cam then
        if not flyBV or not flyBV.Parent then
            flyBV = new("BodyVelocity", { Name = "BFFlyV", MaxForce = Vector3.one * 9e9, Velocity = Vector3.zero, Parent = root })
        end
        if not flyBG or not flyBG.Parent then
            flyBG = new("BodyGyro", { Name = "BFFlyG", MaxTorque = Vector3.one * 9e9, P = 9e4, CFrame = cam.CFrame, Parent = root })
        end
        hum.PlatformStand = true
        local md = hum.MoveDirection
        local v = Vector3.zero
        if md.Magnitude > 0 then
            local o = cam.CFrame:VectorToObjectSpace(md)
            v = (cam.CFrame.LookVector * -o.Z + cam.CFrame.RightVector * o.X) * P.FlySpeed
        end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then v += Vector3.yAxis * P.FlySpeed end
        if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then v -= Vector3.yAxis * P.FlySpeed end
        flyBV.Velocity = v
        flyBG.CFrame = cam.CFrame
    end

    if World.Fullbright then
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
        Lighting.GlobalShadows = false
        Lighting.Ambient = Color3.fromRGB(178, 178, 178)
        Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
    end
    if World.NoFog then
        Lighting.FogStart = 1e9
        Lighting.FogEnd = 1e9
    end
    if World.FOV and cam then cam.FieldOfView = World.FOVVal end
end)

----------------------------------------------------------------------
-- UI COMPONENTS
----------------------------------------------------------------------
local orderCounter = setmetatable({}, { __mode = "k" })
local function nextOrder(p)
    orderCounter[p] = (orderCounter[p] or 0) + 1
    return orderCounter[p]
end

local function row(parent, height)
    return new("Frame", {
        Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = Theme.Item,
        BorderSizePixel = 0, LayoutOrder = nextOrder(parent), Parent = parent,
    }, { corner(8) })
end

local function rowLabel(parent, text, width)
    return new("TextLabel", {
        Size = UDim2.new(1, width or -70, 1, 0), Position = UDim2.fromOffset(12, 0),
        BackgroundTransparency = 1, Text = text, TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
        Parent = parent,
    })
end

local function section(parent, text)
    return new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1,
        Text = string.upper(text), TextColor3 = Theme.Accent,
        Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = nextOrder(parent), Parent = parent,
    }, { new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 6) }) })
end

local function toggle(parent, text, default, cb)
    local r = row(parent, 34)
    rowLabel(r, text, -70)
    local sw = new("Frame", {
        Size = UDim2.fromOffset(40, 20), Position = UDim2.new(1, -52, 0.5, -10),
        BackgroundColor3 = Theme.Off, BorderSizePixel = 0, Parent = r,
    }, { corner(10) })
    local knob = new("Frame", {
        Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = sw,
    }, { corner(8) })
    local btn = new("TextButton", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = r,
    })
    local state = default
    local function render(anim)
        local ti = TweenInfo.new(anim and 0.15 or 0)
        TweenService:Create(sw, ti, { BackgroundColor3 = state and Theme.Accent or Theme.Off }):Play()
        TweenService:Create(knob, ti, { Position = state and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2) }):Play()
    end
    render(false)
    btn.MouseButton1Click:Connect(function()
        state = not state
        render(true)
        cb(state)
    end)
    return {
        Set = function(v) state = v render(true) cb(v) end,
        Get = function() return state end,
    }
end

local function slider(parent, text, min, max, default, step, cb, suffix)
    local r = row(parent, 52)
    new("TextLabel", {
        Size = UDim2.new(1, -110, 0, 22), Position = UDim2.fromOffset(12, 5),
        BackgroundTransparency = 1, Text = text, TextColor3 = Theme.Text,
        Font = Enum.Font.Gotham, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Parent = r,
    })
    local valLbl = new("TextLabel", {
        Size = UDim2.fromOffset(100, 22), Position = UDim2.new(1, -112, 0, 5),
        BackgroundTransparency = 1, Text = "", TextColor3 = Theme.Sub,
        Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, Parent = r,
    })
    local bar = new("Frame", {
        Size = UDim2.new(1, -24, 0, 6), Position = UDim2.new(0, 12, 0, 36),
        BackgroundColor3 = Theme.Off, BorderSizePixel = 0, Parent = r,
    }, { corner(3) })
    local fill = new("Frame", {
        Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, Parent = bar,
    }, { corner(3) })
    local hit = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 0, -9),
        BackgroundTransparency = 1, Text = "", Parent = bar,
    })

    local function setValue(v, silent)
        v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
        fill.Size = UDim2.fromScale((v - min) / (max - min), 1)
        valLbl.Text = string.format("%g", v) .. (suffix or "")
        if not silent then cb(v) end
    end

    local dragging = false
    local function fromInput(x)
        local a = (x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1)
        setValue(min + (max - min) * math.clamp(a, 0, 1))
    end
    hit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            fromInput(i.Position.X)
        end
    end)
    connect(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            fromInput(i.Position.X)
        end
    end)
    connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    setValue(default, true)
end

local function button(parent, text, cb, height)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, height or 34), BackgroundColor3 = Theme.Item,
        Text = text, TextColor3 = Theme.Text, Font = Enum.Font.GothamMedium, TextSize = 14,
        AutoButtonColor = false, BorderSizePixel = 0,
        LayoutOrder = nextOrder(parent), Parent = parent,
    }, { corner(8) })
    b.MouseEnter:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = Theme.Off }):Play()
    end)
    b.MouseLeave:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = Theme.Item }):Play()
    end)
    b.MouseButton1Click:Connect(cb)
    return b
end

local Palette = {
    Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 170, 0), Color3.fromRGB(255, 235, 70),
    Color3.fromRGB(90, 255, 120), Color3.fromRGB(70, 220, 255), Color3.fromRGB(110, 130, 255),
    Color3.fromRGB(190, 100, 255), Color3.fromRGB(255, 255, 255),
}

local function colorRow(parent, text, default, cb)
    local r = row(parent, 40)
    rowLabel(r, text, -220)
    local swatches = {}
    for i, c in ipairs(Palette) do
        local sw = new("TextButton", {
            Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -204 + (i - 1) * 24, 0.5, -9),
            BackgroundColor3 = c, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Parent = r,
        }, { corner(9) })
        local st = stroke(Color3.new(1, 1, 1), 2, 0)
        st.Enabled = (c == default)
        st.Parent = sw
        swatches[i] = { sw = sw, st = st }
        sw.MouseButton1Click:Connect(function()
            for _, s in ipairs(swatches) do s.st.Enabled = false end
            st.Enabled = true
            cb(c)
        end)
    end
end

local Toast = new("TextLabel", {
    Size = UDim2.fromOffset(300, 34), Position = UDim2.new(0.5, -150, 1, -60),
    BackgroundColor3 = Theme.Panel, TextColor3 = Theme.Text, Font = Enum.Font.GothamMedium,
    TextSize = 14, Text = "", BackgroundTransparency = 1, TextTransparency = 1,
    BorderSizePixel = 0, Parent = Gui,
}, { corner(8), stroke(Theme.Accent, 1, 0.3) })
local toastId = 0
local function notify(text)
    toastId += 1
    local id = toastId
    Toast.Text = text
    TweenService:Create(Toast, TweenInfo.new(0.2), { BackgroundTransparency = 0.1, TextTransparency = 0 }):Play()
    task.delay(2.5, function()
        if id == toastId and alive then
            TweenService:Create(Toast, TweenInfo.new(0.3), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
        end
    end)
end

----------------------------------------------------------------------
-- WINDOW
----------------------------------------------------------------------
local Main = new("Frame", {
    Name = "Main", Size = UDim2.fromOffset(660, 450), Position = UDim2.new(0.5, -330, 0.5, -225),
    BackgroundColor3 = Theme.Bg, BorderSizePixel = 0, ClipsDescendants = true, Parent = Gui,
}, { corner(12), stroke(Theme.Accent, 1.5, 0.4) })

local Top = new("Frame", {
    Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = Main,
})
new("TextLabel", {
    Size = UDim2.new(1, -100, 1, 0), Position = UDim2.fromOffset(14, 0), BackgroundTransparency = 1,
    Text = "BLOX FRUITS  •  TEST MENU", TextColor3 = Theme.Text, Font = Enum.Font.GothamBold,
    TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Parent = Top,
})

local function topBtn(text, xOff, color, cb)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, xOff, 0.5, -14),
        BackgroundColor3 = color, Text = text, TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = true, BorderSizePixel = 0, Parent = Top,
    }, { corner(7) })
    b.MouseButton1Click:Connect(cb)
    return b
end

local Side = new("Frame", {
    Size = UDim2.new(0, 150, 1, -40), Position = UDim2.fromOffset(0, 40),
    BackgroundColor3 = Theme.Panel, BorderSizePixel = 0, Parent = Main,
}, {
    new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
    new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 8) }),
})

local Content = new("Frame", {
    Size = UDim2.new(1, -150, 1, -40), Position = UDim2.fromOffset(150, 40),
    BackgroundTransparency = 1, ClipsDescendants = true, Parent = Main,
})

local Pages, TabBtns = {}, {}
local function selectTab(name)
    for n, pg in pairs(Pages) do
        pg.Visible = (n == name)
        TabBtns[n].BackgroundColor3 = (n == name) and Theme.Accent or Theme.Item
    end
end

local tabCount = 0
local function addTab(name)
    tabCount += 1
    local btn = new("TextButton", {
        Size = UDim2.new(1, -16, 0, 36), BackgroundColor3 = Theme.Item, Text = name,
        TextColor3 = Theme.Text, Font = Enum.Font.GothamBold, TextSize = 14,
        AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = tabCount, Parent = Side,
    }, { corner(8) })
    local page = new("ScrollingFrame", {
        Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 4, ScrollBarImageColor3 = Theme.Accent,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
        Visible = false, Parent = Content,
    }, {
        new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
        new("UIPadding", {
            PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 14),
            PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 12),
        }),
    })
    Pages[name], TabBtns[name] = page, btn
    btn.MouseButton1Click:Connect(function() selectTab(name) end)
    return page
end

-- drag
do
    local dragging, dragStart, startPos
    Top.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, i.Position, Main.Position
        end
    end)
    connect(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

-- кнопка открытия (для мобилок / если свернул)
local OpenBtn = new("TextButton", {
    Size = UDim2.fromOffset(42, 42), Position = UDim2.new(0, 12, 0.5, -21),
    BackgroundColor3 = Theme.Accent, Text = "BF", TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold, TextSize = 15, BorderSizePixel = 0, Visible = false, Parent = Gui,
}, { corner(21) })

local function setMenuVisible(v)
    Main.Visible = v
    OpenBtn.Visible = not v
end
OpenBtn.MouseButton1Click:Connect(function() setMenuVisible(true) end)
topBtn("–", -70, Theme.Off, function() setMenuVisible(false) end)

----------------------------------------------------------------------
-- TAB: VISUAL
----------------------------------------------------------------------
local VisualPage = addTab("Visual")
local ESPToggles = {}

section(VisualPage, "Общее")
button(VisualPage, "Включить весь ESP", function()
    for _, t in pairs(ESPToggles) do t.Set(true) end
    notify("ESP: всё включено")
end)
button(VisualPage, "Выключить весь ESP", function()
    for _, t in pairs(ESPToggles) do t.Set(false) end
    notify("ESP: всё выключено")
end)
slider(VisualPage, "Размер текста", 10, 28, ESP.TextSize, 1, function(v) ESP.TextSize = v end)
slider(VisualPage, "Прозрачность заливки", 0, 1, ESP.FillTransparency, 0.05, function(v) ESP.FillTransparency = v end)

local function espSection(cat, title)
    local cfg = ESP[cat]
    section(VisualPage, title)
    ESPToggles[cat] = toggle(VisualPage, "Включить ESP", cfg.Enabled, function(v) cfg.Enabled = v end)
    toggle(VisualPage, "Обводка (Highlight)", cfg.Outline, function(v) cfg.Outline = v end)
    toggle(VisualPage, "Название", cfg.Name, function(v) cfg.Name = v end)
    toggle(VisualPage, "Дистанция (m)", cfg.Distance, function(v) cfg.Distance = v end)
    if cat == "NPCs" or cat == "Players" then
        toggle(VisualPage, "Здоровье", cfg.Health, function(v) cfg.Health = v end)
    end
    toggle(VisualPage, "Без лимита дистанции", cfg.Unlimited, function(v) cfg.Unlimited = v end)
    slider(VisualPage, "Макс. радиус", 50, 100000, cfg.MaxDist, 50, function(v) cfg.MaxDist = v end, "m")
    colorRow(VisualPage, "Цвет", cfg.Color, function(c) cfg.Color = c end)
end

espSection("Fruits", "ESP Фрукты")
espSection("Islands", "ESP Острова")
espSection("NPCs", "ESP NPC")
espSection("Players", "ESP Игроки")

----------------------------------------------------------------------
-- TAB: PLAYER
----------------------------------------------------------------------
local PlayerPage = addTab("Player")

section(PlayerPage, "Движение")
toggle(PlayerPage, "Скорость", P.Speed, function(v)
    P.Speed = v
    if not v then local _, h = getChar() if h then h.WalkSpeed = 16 end end
end)
slider(PlayerPage, "WalkSpeed", 16, 500, P.SpeedVal, 1, function(v) P.SpeedVal = v end)
toggle(PlayerPage, "Прыжок", P.Jump, function(v)
    P.Jump = v
    if not v then local _, h = getChar() if h then h.JumpPower = 50 end end
end)
slider(PlayerPage, "JumpPower", 50, 500, P.JumpVal, 5, function(v) P.JumpVal = v end)
toggle(PlayerPage, "Бесконечный прыжок", P.InfJump, function(v) P.InfJump = v end)
toggle(PlayerPage, "Noclip", P.Noclip, function(v) P.Noclip = v end)

section(PlayerPage, "Полёт")
toggle(PlayerPage, "Fly (Space вверх / Ctrl вниз)", P.Fly, function(v) setFly(v) end)
slider(PlayerPage, "Скорость полёта", 20, 500, P.FlySpeed, 5, function(v) P.FlySpeed = v end)

section(PlayerPage, "Прочее")
toggle(PlayerPage, "Бессмертие", P.God, function(v) P.God = v end)
button(PlayerPage, "Восстановить здоровье", function()
    local _, h = getChar()
    if h then h.Health = h.MaxHealth notify("Здоровье восстановлено") end
end)
button(PlayerPage, "Сброс персонажа", function()
    local _, h = getChar()
    if h then h.Health = 0 end
end)

----------------------------------------------------------------------
-- TAB: TELEPORT
----------------------------------------------------------------------
local TPPage = addTab("Teleport")

local function listBox(parent, height)
    return new("ScrollingFrame", {
        Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0,
        ScrollBarThickness = 4, ScrollBarImageColor3 = Theme.Accent,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
        LayoutOrder = nextOrder(parent), Parent = parent,
    }, {
        corner(8),
        new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
        new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 4) }),
    })
end

local function collect(cat)
    local _, _, root = getChar()
    local origin = root and root.Position or Vector3.zero
    local list = {}
    for target, e in pairs(entries) do
        if e.cat == cat then
            local pos = getPos(target)
            if pos then
                table.insert(list, { target = target, label = e.label, dist = (pos - origin).Magnitude })
            end
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    return list
end

local function fillList(box, cat, up)
    for _, c in ipairs(box:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    for _, it in ipairs(collect(cat)) do
        button(box, it.label .. "   [" .. fmtDist(it.dist) .. "]", function()
            local pos = getPos(it.target)
            if pos then teleportTo(pos, up) notify("ТП: " .. it.label) end
        end, 28)
    end
end

section(TPPage, "Острова")
local IslandBox = listBox(TPPage, 150)
section(TPPage, "Фрукты")
local FruitBox = listBox(TPPage, 110)
section(TPPage, "Игроки")
local PlayerBox = listBox(TPPage, 110)

local function refreshTP()
    fillList(IslandBox, "Islands", 80)
    fillList(FruitBox, "Fruits", 4)
    fillList(PlayerBox, "Players", 4)
end
button(TPPage, "Обновить списки", function() refreshTP() notify("Списки обновлены") end)
task.delay(2, function() if alive then refreshTP() end end)

----------------------------------------------------------------------
-- TAB: WORLD
----------------------------------------------------------------------
local WorldPage = addTab("World")
section(WorldPage, "Освещение")
toggle(WorldPage, "Fullbright", World.Fullbright, function(v)
    World.Fullbright = v
    if not v then restoreLighting() if World.NoFog then Lighting.FogStart = 1e9 Lighting.FogEnd = 1e9 end end
end)
toggle(WorldPage, "Убрать туман", World.NoFog, function(v)
    World.NoFog = v
    if not v then Lighting.FogEnd = origLighting.FogEnd Lighting.FogStart = origLighting.FogStart end
end)
section(WorldPage, "Камера")
toggle(WorldPage, "Свой FOV", World.FOV, function(v)
    World.FOV = v
    if not v and workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = 70 end
end)
slider(WorldPage, "FOV", 30, 120, World.FOVVal, 1, function(v) World.FOVVal = v end)

----------------------------------------------------------------------
-- TAB: SETTINGS
----------------------------------------------------------------------
local SetPage = addTab("Settings")
section(SetPage, "Меню")
local waitingKey = false
local keyBtn
keyBtn = button(SetPage, "Клавиша меню: " .. CONFIG.ToggleKey.Name .. "  (нажми для смены)", function()
    waitingKey = true
    keyBtn.Text = "Нажми любую клавишу..."
end)
button(SetPage, "Пересканировать мир (фрукты / NPC / острова)", function()
    fullRescan()
    notify("Пересканирование запущено")
end)
button(SetPage, "Удалить меню", function()
    if env.__BF_TEST_MENU then env.__BF_TEST_MENU.Destroy() end
end)

section(SetPage, "Заметки")
new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 90), BackgroundTransparency = 1, TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    Text = "• Highlight в Roblox ограничен 31 штукой — обводка рисуется у ближайших объектов.\n"
        .. "• Если имена объектов в плейсе другие — правь CONFIG в начале скрипта.\n"
        .. "• Дистанция считается в studs и подписывается как m.",
    TextColor3 = Theme.Sub, Font = Enum.Font.Gotham, TextSize = 13,
    LayoutOrder = nextOrder(SetPage), Parent = SetPage,
})

----------------------------------------------------------------------
-- INPUT / DESTROY
----------------------------------------------------------------------
connect(UIS.InputBegan, function(input, gpe)
    if waitingKey and input.UserInputType == Enum.UserInputType.Keyboard then
        CONFIG.ToggleKey = input.KeyCode
        waitingKey = false
        keyBtn.Text = "Клавиша меню: " .. input.KeyCode.Name .. "  (нажми для смены)"
        return
    end
    if gpe then return end
    if input.KeyCode == CONFIG.ToggleKey then
        setMenuVisible(not Main.Visible)
    end
end)

local function Destroy()
    alive = false
    for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
    for t in pairs(entries) do removeEntry(t) end
    setFly(false)
    restoreLighting()
    if workspace.CurrentCamera and World.FOV then workspace.CurrentCamera.FieldOfView = 70 end
    Gui:Destroy()
    ESPFolder:Destroy()
    env.__BF_TEST_MENU = nil
end
env.__BF_TEST_MENU = { Destroy = Destroy }

selectTab("Visual")
notify("Меню загружено • " .. CONFIG.ToggleKey.Name .. " — скрыть/показать")
