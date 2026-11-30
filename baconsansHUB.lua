
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")

local player = Players.LocalPlayer
local mobile = UIS.TouchEnabled and not UIS.KeyboardEnabled

local gui = Instance.new("ScreenGui")
gui.Name = "BloxFruitsHub"
gui.ResetOnSpawn = false

local parent = game:GetService("CoreGui")
pcall(function()
    gui.Parent = parent
end)

if not gui.Parent then
    gui.Parent = player:WaitForChild("PlayerGui")
end

local frame = Instance.new("Frame")
frame.Size = mobile and UDim2.fromOffset(310, 390)
    or UDim2.fromOffset(480, 430)
frame.Position = UDim2.new(0.5, -155, 0.5, -195)
frame.BackgroundColor3 = Color3.fromRGB(18, 15, 27)
frame.Parent = gui

Instance.new("UICorner", frame).CornerRadius =
    UDim.new(0, 12)

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(145, 65, 255)
stroke.Thickness = 2
stroke.Parent = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 55)
title.BackgroundTransparency = 1
title.Text = "BLOX FRUITS HUB"
title.TextColor3 = Color3.fromRGB(190, 120, 255)
title.TextSize = 22
title.Font = Enum.Font.GothamBold
title.Parent = frame

local tabs = {"Main", "Farm", "ESP", "Settings"}

local function createButton(name, y)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(0.85, 0, 0, 42)
    button.Position = UDim2.new(0.075, 0, 0, y)
    button.BackgroundColor3 = Color3.fromRGB(43, 29, 62)
    button.Text = name
    button.TextColor3 = Color3.new(1, 1, 1)
    button.TextSize = 16
    button.Font = Enum.Font.GothamMedium
    button.Parent = frame

    Instance.new("UICorner", button).CornerRadius =
        UDim.new(0, 8)

    return button
end

for i, tab in ipairs(tabs) do
    createButton(tab, 65 + (i - 1) * 52)
end

print("Blox Fruits Hub loaded!")
print("Device:", mobile and "Mobile" or "PC")