-- Blox Fruits Base Script (Luau)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer

-- Конфигурация
local Config = {
	AutoFarm = false,
	AutoSkill = false,
	FarmDistance = 12, -- Дистанция над/возле цели
	AttackDelay = 0.15,
	Skills = { "Z", "X", "C" }
}

-- Анти-AFK
LocalPlayer.Idled:Connect(function()
	VirtualUser:CaptureController()
	VirtualUser:ClickButton2(Vector2.new())
end)

-- Получение актуального персонажа и HumanoidRootPart
local function getCharacter()
	local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	local humanoid = char:WaitForChild("Humanoid", 10)
	return char, hrp, humanoid
end

-- Поиск ближайшего живого врага
local function getClosestEnemy(hrp)
	local enemiesFolder = workspace:FindFirstChild("Enemies")
	if not enemiesFolder then return nil end

	local closest = nil
	local shortestDist = math.huge

	for _, enemy in ipairs(enemiesFolder:GetChildren()) do
		local eHRP = enemy:FindFirstChild("HumanoidRootPart")
		local eHum = enemy:FindFirstChildOfClass("Humanoid")

		if eHRP and eHum and eHum.Health > 0 then
			local dist = (hrp.Position - eHRP.Position).Magnitude
			if dist < shortestDist then
				shortestDist = dist
				closest = enemy
			end
		end
	end

	return closest
end

-- Экипировка оружия/фрукта в слот 1 (или текущего выбранного)
local function equipTool(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end

	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped then return equipped end

	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if backpack then
		local firstTool = backpack:FindFirstChildOfClass("Tool")
		if firstTool then
			hum:EquipTool(firstTool)
			return firstTool
		end
	end
end

-- Активация базового удара и скиллов
local function performAttack(char)
	local tool = equipTool(char)
	if tool and tool:FindFirstChild("LeftClickRemote") then
		-- Пример кастомного удалённого события инструмента (если есть)
		pcall(function()
			tool.LeftClickRemote:FireServer()
		end)
	else
		VirtualUser:CaptureController()
		VirtualUser:ClickButton1(Vector2.new())
	end

	if Config.AutoSkill then
		for _, key in ipairs(Config.Skills) do
			pcall(function()
				VirtualUser:SendKeyEvent(true, Enum.KeyCode[key], false, game)
				task.wait(0.03)
				VirtualUser:SendKeyEvent(false, Enum.KeyCode[key], false, game)
			end)
		end
	end
end

-- Создание простого интерфейса
local function createUI()
	local existing = LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("BF_StarterHub")
	if existing then existing:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BF_StarterHub"
	gui.ResetOnSpawn = false
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(240, 150)
	frame.Position = UDim2.fromScale(0.05, 0.35)
	frame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -20, 0, 32)
	title.Position = UDim2.fromOffset(10, 6)
	title.BackgroundTransparency = 1
	title.Text = "Blox Fruits Starter"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 15
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = frame

	local function makeToggle(text, posY, callback)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -20, 0, 36)
		btn.Position = UDim2.fromOffset(10, posY)
		btn.BackgroundColor3 = Color3.fromRGB(40, 44, 54)
		btn.Text = text .. ": OFF"
		btn.TextColor3 = Color3.fromRGB(220, 225, 235)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 13
		btn.Parent = frame

		local btnCorner = Instance.new("UICorner")
		btnCorner.CornerRadius = UDim.new(0, 6)
		btnCorner.Parent = btn

		local state = false
		btn.MouseButton1Click:Connect(function()
			state = not state
			btn.Text = text .. (state and ": ON" or ": OFF")
			btn.BackgroundColor3 = state and Color3.fromRGB(46, 134, 88) or Color3.fromRGB(40, 44, 54)
			callback(state)
		end)
	end

	makeToggle("Auto Farm", 46, function(v)
		Config.AutoFarm = v
	end)

	makeToggle("Auto Skill (Z/X/C)", 90, function(v)
		Config.AutoSkill = v
	end)
end

createUI()

-- Основной цикл фарма
task.spawn(function()
	while task.wait(Config.AttackDelay) do
		if not Config.AutoFarm then continue end

		local ok, err = pcall(function()
			local char, hrp, hum = getCharacter()
			if not hrp or not hum or hum.Health <= 0 then return end

			local enemy = getClosestEnemy(hrp)
			if not enemy then return end

			local eHRP = enemy:FindFirstChild("HumanoidRootPart")
			local eHum = enemy:FindFirstChildOfClass("Humanoid")

			while Config.AutoFarm and enemy.Parent and eHRP and eHum and eHum.Health > 0 do
				if hum.Health <= 0 then break end

				-- Позиционирование чуть выше/сзади врага
				local targetCFrame = eHRP.CFrame * CFrame.new(0, Config.FarmDistance, 0) * CFrame.Angles(math.rad(-25), 0, 0)
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
				hrp.CFrame = targetCFrame

				performAttack(char)
				task.wait(Config.AttackDelay)
			end
		end)

		if not ok then
			warn("[BF Script Error]:", tostring(err))
			task.wait(0.5)
		end
	end
end)
