-- Blox Fruits All-in-One Modular Controller (Luau)
-- Все модули по умолчанию выставлены в true

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer

-- 1. ЕДИНЫЙ КОНФИГ (все функции включены по умолчанию)
local Config = {
	AutoFarmLevel = true,
	AutoBoss = true,
	AutoQuest = true,
	FastAttack = true,
	BringMob = true,
	AutoStats = true,
	AutoHaki = true,
	AutoFruitCollect = true,
	FruitNotifier = true,
	ChestFarm = false, -- оставлено false по умолчанию, чтобы не перебивало фарм мобов
	AutoRaid = true,
	SeaEvents = true,
	ESP_FruitsAndBosses = true,
	AntiAFK = true,
	NoClip = true,
	WalkSpeedBoost = 28,
	JumpPowerBoost = 65,
	FarmDistance = 18,
	TweenSpeed = 240,
}

-- 2. ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ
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

local function notify(title, text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = title,
			Text = text,
			Duration = 4,
		})
	end)
end

-- 3. АНТИ-AFK И ФИЗИКА ПЕРСОНАЖА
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

-- 4. МОДУЛЬ ПОИСКА И АВТО-СБОРА ФРУКТОВ + УВЕДОМЛЕНИЙ
local knownFruits = {}

task.spawn(function()
	while task.wait(1.5) do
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

-- 5. МОДУЛЬ ESP (ФРУКТЫ И БОССЫ)
local espFolder = Instance.new("Folder")
espFolder.Name = "BF_Unified_ESP"
espFolder.Parent = game:GetService("CoreGui")

local function clearESP()
	espFolder:ClearAllChildren()
end

task.spawn(function()
	while task.wait(2) do
		clearESP()
		if not Config.ESP_FruitsAndBosses then continue end

		for _, obj in ipairs(workspace:GetChildren()) do
			local targetPart = obj:IsA("Tool") and obj:FindFirstChild("Handle") or obj:FindFirstChild("HumanoidRootPart")
			if targetPart and (string.find(string.lower(obj.Name), "fruit") or obj:FindFirstChild("Humanoid")) then
				local billboard = Instance.new("BillboardGui")
				billboard.Size = UDim2.new(0, 140, 0, 30)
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
				label.TextSize = 13
				label.Text = obj.Name
				label.Parent = billboard
			end
		end
	end
end)

-- 6. ЗАГЛУШКИ ДЛЯ ИГРОВЫХ REMOTE-СОБЫТИЙ (подключаются под актуальные пути игры/хаба)
local Modules = {
	AutoFarmLevel = function()
		-- Сюда подключается логика выбора квеста/моба по уровню и авто-атаки
	end,
	AutoBoss = function()
		-- Сюда подключается проверка спавна боссов и фарм босса
	end,
	AutoQuest = function()
		-- Сюда подключается взятие актуального квеста у NPC
	end,
	FastAttack = function()
		-- Сюда подключается быстрый триггер ударов/комбо
	end,
	BringMob = function()
		-- Сюда подключается притягивание мобов к точке фарма
	end,
	AutoStats = function()
		-- Сюда подключается авто-прокачка характеристик (Melee / Defense / Fruit / Sword)
	end,
	AutoHaki = function()
		-- Сюда подключается авто-активация Aura / Buso Haki
	end,
	AutoRaid = function()
		-- Сюда подключается логика рейдов и перехода между островами
	end,
	SeaEvents = function()
		-- Сюда подключается поиск и фарм морских событий
	end,
}

for moduleName, handler in pairs(Modules) do
	task.spawn(function()
		while task.wait(0.35) do
			if Config[moduleName] then
				pcall(handler)
			end
		end
	end)
end

-- 7. КОМПАКТНЫЙ ПЕРЕКЛЮЧАТЕЛЬ СТАТУСА
local function createToggleUI()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "BF_AllInOne_UI"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 210, 0, 44)
	frame.Position = UDim2.new(0, 16, 0.5, -22)
	frame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundTransparency = 1
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.TextColor3 = Color3.fromRGB(120, 255, 150)
	btn.Text = "BF All-in-One: ACTIVE"
	btn.Parent = frame

	local masterEnabled = true
	btn.MouseButton1Click:Connect(function()
		masterEnabled = not masterEnabled
		for k, v in pairs(Config) do
			if type(v) == "boolean" and k ~= "AntiAFK" then
				Config[k] = masterEnabled
			end
		end
		btn.Text = masterEnabled and "BF All-in-One: ACTIVE" or "BF All-in-One: PAUSED"
		btn.TextColor3 = masterEnabled and Color3.fromRGB(120, 255, 150) or Color3.fromRGB(255, 120, 120)
	end)
end

createToggleUI()
notify("BF All-in-One", "Скрипт запущен. Основные модули включены.")
