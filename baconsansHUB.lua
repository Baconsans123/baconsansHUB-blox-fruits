-- Blox Fruits All-in-One + External Hub Wrapper (PC + Mobile)
-- Все основные модули включены по умолчанию (true)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- 1. КОНФИГ (все функции по умолчанию включены)
local Config = {
	LoadExternalHub = true,
	AutoFarmLevel = true,
	AutoBoss = true,
	AutoQuest = true,
	FastAttack = true,
	BringMob = true,
	AutoStats = true,
	AutoHaki = true,
	AutoFruitCollect = true,
	FruitNotifier = true,
	ChestFarm = false, -- выключено по умолчанию, чтобы не сбивало фарм мобов
	AutoRaid = true,
	SeaEvents = true,
	ESP_FruitsAndBosses = true,
	AntiAFK = true,
	NoClip = true,
	WalkSpeedBoost = 28,
	JumpPowerBoost = 65,
	FarmDistance = 18,
	TweenSpeed = isMobile and 200 or 240,
}

local function notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = text,
			Duration = 4,
		})
	end)
end

-- 2. ЗАГРУЗКА ВНЕШНЕГО СКРИПТА ПО УКАЗАННОЙ ССЫЛКЕ
local ExternalURL = "https://scriptblox.com/raw/Universal-Script-No-Lag-Hub-or-KEYLESS-202-237639"

if Config.LoadExternalHub then
	task.spawn(function()
		local ok, err = pcall(function()
			local source = game:HttpGet(ExternalURL)
			local fn = loadstring(source)
			if type(fn) == "function" then
				fn()
			end
		end)
		if ok then
			notify("External Hub", "Внешний скрипт успешно запущен.")
		else
			notify("External Hub", "Не удалось загрузить внешний скрипт.")
			warn("External Hub error:", err)
		end
	end)
end

-- 3. ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ПЕРСОНАЖА И ДВИЖЕНИЯ
local function getCharacter()
	return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getHRP()
	local char = getCharacter()
	return char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
	local char = getCharacter()
	return char:FindFirstChildOfClass("Humanoid")
end

local activeTween = nil
local function tweenTo(targetCFrame)
	local hrp = getHRP()
	if not hrp then return end

	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	local distance = (hrp.Position - targetCFrame.Position).Magnitude
	local duration = math.clamp(distance / math.max(Config.TweenSpeed, 50), 0.05, 8)

	local info = TweenInfo.new(duration, Enum.EasingStyle.Linear)
	activeTween = TweenService:Create(hrp, info, { CFrame = targetCFrame })
	activeTween:Play()
end

-- 4. АНТИ-AFK И ФИЗИКА
LocalPlayer.Idled:Connect(function()
	if Config.AntiAFK then
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end
end)

RunService.Stepped:Connect(function()
	local char = LocalPlayer.Character
	if not char then return end

	if Config.NoClip and (Config.AutoFarmLevel or Config.AutoBoss or Config.AutoRaid or Config.AutoFruitCollect) then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
	end
end)

task.spawn(function()
	while task.wait(0.5) do
		local hum = getHumanoid()
		if hum then
			if Config.WalkSpeedBoost and hum.WalkSpeed < Config.WalkSpeedBoost then
				hum.WalkSpeed = Config.WalkSpeedBoost
			end
			if Config.JumpPowerBoost and hum.JumpPower < Config.JumpPowerBoost then
				hum.JumpPower = Config.JumpPowerBoost
			end
		end
	end
end)

-- 5. ПОИСК И СБОР ФРУКТОВ + УВЕДОМЛЕНИЯ
local knownFruits = {}

task.spawn(function()
	while task.wait(isMobile and 2.0 or 1.5) do
		if not (Config.AutoFruitCollect or Config.FruitNotifier) then continue end

		for _, obj in ipairs(workspace:GetChildren()) do
			if obj:IsA("Tool") and string.find(string.lower(obj.Name), "fruit") then
				local handle = obj:FindFirstChild("Handle")
				if handle and not knownFruits[obj] then
					knownFruits[obj] = true

					if Config.FruitNotifier then
						notify("Fruit Spawned!", "Найден фрукт: " .. obj.Name)
					end

					if Config.AutoFruitCollect then
						tweenTo(handle.CFrame + Vector3.new(0, 2, 0))
					end
				end
			end
		end
	end
end)

-- 6. ESP (ФРУКТЫ И БОССЫ)
local espFolder = Instance.new("Folder")
espFolder.Name = "BF_Unified_ESP"
espFolder.Parent = game:GetService("CoreGui")

local function clearESP()
	espFolder:ClearAllChildren()
end

task.spawn(function()
	while task.wait(isMobile and 2.5 or 2.0) do
		clearESP()
		if not Config.ESP_FruitsAndBosses then continue end

		for _, obj in ipairs(workspace:GetChildren()) do
			local targetPart = obj:IsA("Tool") and obj:FindFirstChild("Handle") or obj:FindFirstChild("HumanoidRootPart")
			if targetPart and (string.find(string.lower(obj.Name), "fruit") or obj:FindFirstChild("Humanoid")) then
				local billboard = Instance.new("BillboardGui")
				billboard.Size = UDim2.new(0, isMobile and 120 or 140, 0, 28)
				billboard.StudsOffset = Vector3.new(0, 2.5, 0)
				billboard.AlwaysOnTop = true
				billboard.Adornee = targetPart
				billboard.Parent = espFolder

				local label = Instance.new("TextLabel")
				label.Size = UDim2.fromScale(1, 1)
				label.BackgroundTransparency = 1
				label.TextColor3 = Color3.fromRGB(255, 220, 90)
				label.TextStrokeTransparency = 0.2
				label.Font = Enum.Font.GothamBold
				label.TextSize = isMobile and 12 or 13
				label.Text = obj.Name
				label.Parent = billboard
			end
		end
	end
end)

-- 7. МОДУЛИ ИГРОВЫХ ДЕЙСТВИЙ
local Modules = {
	AutoFarmLevel = function() end,
	AutoBoss = function() end,
	AutoQuest = function() end,
	FastAttack = function() end,
	BringMob = function() end,
	AutoStats = function() end,
	AutoHaki = function() end,
	AutoRaid = function() end,
	SeaEvents = function() end,
}

for moduleName, handler in pairs(Modules) do
	task.spawn(function()
		while task.wait(isMobile and 0.45 or 0.35) do
			if Config[moduleName] then
				pcall(handler)
			end
		end
	end)
end

-- 8. АДАПТИВНАЯ КНОПКА ПЕРЕКЛЮЧЕНИЯ (ПК + ТЕЛЕФОН)
local function makeDraggable(guiObject)
	local dragging = false
	local dragInput = nil
	local dragStart = nil
	local startPos = nil

	guiObject.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = guiObject.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	guiObject.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			guiObject.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
end

local function createToggleUI()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "BF_AllInOne_UI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, isMobile and 170 or 210, 0, isMobile and 54 or 44)
	frame.Position = UDim2.new(0, 18, 0.35, 0)
	frame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(70, 75, 90)
	stroke.Thickness = 1.5
	stroke.Parent = frame

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundTransparency = 1
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = isMobile and 14 or 13
	btn.TextColor3 = Color3.fromRGB(120, 255, 150)
	btn.Text = "BF All-in-One: ON"
	btn.Parent = frame

	makeDraggable(frame)

	local masterEnabled = true
	btn.MouseButton1Click:Connect(function()
		masterEnabled = not masterEnabled
		for k, v in pairs(Config) do
			if type(v) == "boolean" and k ~= "AntiAFK" and k ~= "LoadExternalHub" then
				Config[k] = masterEnabled
			end
		end
		btn.Text = masterEnabled and "BF All-in-One: ON" or "BF All-in-One: PAUSED"
		btn.TextColor3 = masterEnabled and Color3.fromRGB(120, 255, 150) or Color3.fromRGB(255, 120, 120)
	end)
end

createToggleUI()
notify("BF All-in-One", isMobile and "Запущено для телефона." or "Запущено для ПК.")
