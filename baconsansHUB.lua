-- Переделанное меню: изменён заголовок и цветовая схема
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Цветовая схема (слегка переделанная палитра)
local Theme = {
    Background = Color3.fromRGB(18, 24, 23),     -- Тёмный графит с зелёным оттенком
    Header     = Color3.fromRGB(26, 36, 34),     -- Шапка меню
    Accent     = Color3.fromRGB(46, 204, 150),   -- Мятно-изумрудный акцент
    Text       = Color3.fromRGB(235, 245, 242),  -- Светлый текст
    MutedText  = Color3.fromRGB(145, 165, 160),  -- Вторичный текст
    ButtonOff  = Color3.fromRGB(34, 45, 43),     -- Выключенная кнопка
    ButtonOn   = Color3.fromRGB(32, 140, 102)    -- Включённая кнопка
}

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "EmeraldPanelGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = playerGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 340, 0, 220)
MainFrame.Position = UDim2.new(0.5, -170, 0.5, -110)
MainFrame.BackgroundColor3 = Theme.Background
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 10)
MainCorner.Parent = MainFrame

local Stroke = Instance.new("UIStroke")
Stroke.Color = Theme.Accent
Stroke.Thickness = 1.2
Stroke.Transparency = 0.45
Stroke.Parent = MainFrame

-- Шапка с изменённым названием
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 38)
TopBar.BackgroundColor3 = Theme.Header
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 10)
TopCorner.Parent = TopBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -45, 1, 0)
TitleLabel.Position = UDim2.new(0, 14, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "MINT CORE // MENU v1.1"
TitleLabel.TextColor3 = Theme.Accent
TitleLabel.TextSize = 15
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TopBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -34, 0, 5)
CloseBtn.BackgroundColor3 = Theme.ButtonOff
CloseBtn.Text = "×"
CloseBtn.TextColor3 = Theme.Text
CloseBtn.TextSize = 18
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = TopBar

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = CloseBtn

-- Контейнер кнопок
local Container = Instance.new("Frame")
Container.Size = UDim2.new(1, -24, 1, -54)
Container.Position = UDim2.new(0, 12, 0, 46)
Container.BackgroundTransparency = 1
Container.Parent = MainFrame

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 8)
Layout.Parent = Container

local function createToggle(labelText, defaultState, onToggle)
    local state = defaultState or false

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 36)
    btn.BackgroundColor3 = state and Theme.ButtonOn or Theme.ButtonOff
    btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
    btn.TextColor3 = Theme.Text
    btn.TextSize = 14
    btn.Font = Enum.Font.GothamSemibold
    btn.Parent = Container

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 7)
    corner.Parent = btn

    btn.MouseButton1Click:Connect(function()
        state = not state
        btn.BackgroundColor3 = state and Theme.ButtonOn or Theme.ButtonOff
        btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
        if onToggle then
            onToggle(state)
        end
    end)

    return btn
end

-- Переделанные пункты меню
createToggle("Speed Mode", false, function(enabled)
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = enabled and 32 or 16
    end
end)

createToggle("Jump Boost", false, function(enabled)
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.UseJumpPower = true
        hum.JumpPower = enabled and 85 or 50
    end
end)

CloseBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = false
end)

-- Открыть/скрыть меню по клавише RightShift
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if not gameProcessed and input.KeyCode == Enum.KeyCode.RightShift then
        MainFrame.Visible = not MainFrame.Visible
    end
end)
