local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local parentTarget = pcall(function()
	return CoreGui
end) and CoreGui or player:WaitForChild("PlayerGui")

local oldGui = parentTarget:FindFirstChild("BFCustomMenuGui")
if oldGui then
	oldGui:Destroy()
end

local Theme = {
	Bg = Color3.fromRGB(20, 24, 28),
	Top = Color3.fromRGB(28, 34, 40),
	Accent = Color3.fromRGB(56, 189, 129),
	Text = Color3.fromRGB(240, 244, 248),
	Off = Color3.fromRGB(36, 44, 52),
	On = Color3.fromRGB(34, 139, 94)
}

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BFCustomMenuGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = parentTarget

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 320, 0, 190)
Main.Position = UDim2.new(0.5, -160, 0.5, -95)
Main.BackgroundColor3 = Theme.Bg
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = ScreenGui

local Top = Instance.new("Frame")
Top.Size = UDim2.new(1, 0, 0, 34)
Top.BackgroundColor3 = Theme.Top
Top.BorderSizePixel = 0
Top.Parent = Main

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -40, 1, 0)
Title.Position = UDim2.new(0, 10, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "SEA PANEL // v1.0"
Title.TextColor3 = Theme.Accent
Title.TextSize = 14
Title.Font = Enum.Font.Arial
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Top

local HideBtn = Instance.new("TextButton")
HideBtn.Size = UDim2.new(0, 26, 0, 26)
HideBtn.Position = UDim2.new(1, -30, 0, 4)
HideBtn.BackgroundColor3 = Theme.Off
HideBtn.Text = "X"
HideBtn.TextColor3 = Theme.Text
HideBtn.TextSize = 14
HideBtn.Font = Enum.Font.Arial
HideBtn.Parent = Top

HideBtn.MouseButton1Click:Connect(function()
	Main.Visible = false
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if not gp and input.KeyCode == Enum.KeyCode.RightShift then
		Main.Visible = not Main.Visible
	end
end)
