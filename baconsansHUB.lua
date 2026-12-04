local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Settings = {
	AutoFly = false,
	ESP = true,
	Speed = 240,
	ArriveDistance = 3.5,
	ScanRate = 0.7
}

local currentTargetPart = nil
local espCache = {}

-- Строгая проверка: является ли объект фруктом, а не частью карты или персонажа
local function resolveFruitPart(obj)
	if not obj or not obj.Parent or not obj:IsDescendantOf(workspace) then
		return nil
	end

	if player.Character and obj:IsDescendantOf(player.Character) then
		return nil
	end

	-- Игнорируем базовую карту и большие/якорные элементы окружения
	local lowerName = string.lower(obj.Name)
	local mentionsFruit = string.find(lowerName, "fruit") ~= nil

	if obj:IsA("Tool") then
		local handle = obj:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			return handle
		end
	elseif obj:IsA("Model") then
		-- Фрукт в мире чаще всего называется *Fruit и имеет Handle или ProximityPrompt
		if mentionsFruit then
			local handle = obj:FindFirstChild("Handle", true)
			if handle and handle:IsA("BasePart") then
				return handle
			end
			if obj.PrimaryPart then
				return obj.PrimaryPart
			end
			local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt and prompt.Parent and prompt.Parent:IsA("BasePart") then
				return prompt.Parent
			end
		end
	elseif obj:IsA("BasePart") then
		-- Отсекаем крупные детали карты (стены, пол, трон, острова)
		local maxSize = math.max(obj.Size.X, obj.Size.Y, obj.Size.Z)
		if mentionsFruit and maxSize <= 12 then
			return obj
		end
	end

	return nil
end

local function removeESP(key)
	local data = espCache[key]
	if data then
		if data.Highlight then data.Highlight:Destroy() end
		if data.Billboard then data.Billboard:Destroy() end
		espCache[key] = nil
	end
end

local function clearESP()
	for key in pairs(espCache) do
		removeESP(key)
	end
end

local function updateESP(fruitObj, part, distance)
	if not Settings.ESP then
		removeESP(fruitObj)
		return
	end

	local item = espCache[fruitObj]
	if not item then
		local highlight = Instance.new("Highlight")
		highlight.Name = "TargetFruitHighlight"
		highlight.Adornee = fruitObj:IsA("Model") and fruitObj or part
		highlight.FillColor = Color3.fromRGB(255, 185, 35)
		highlight.OutlineColor = Color3.fromRGB(255, 80, 20)
		highlight.FillTransparency = 0.4
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = playerGui

		local billboard = Instance.new("BillboardGui")
		billboard.Name = "TargetFruitTag"
		billboard.Adornee = part
		billboard.Size = UDim2.new(0, 180, 0, 32)
		billboard.StudsOffset = Vector3.new(0, 2.8, 0)
		billboard.AlwaysOnTop = true
		billboard.Parent = playerGui

		local textLabel = Instance.new("TextLabel")
		textLabel.Size = UDim2.new(1, 0, 1, 0)
		textLabel.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
		textLabel.BackgroundTransparency = 0.2
		textLabel.TextColor3 = Color3.fromRGB(255, 235, 130)
		textLabel.Font = Enum.Font.GothamBold
		textLabel.TextSize = 13
		textLabel.Parent = billboard

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = textLabel

		item = {
			Highlight = highlight,
			Billboard = billboard,
			TextLabel = textLabel
		}
		espCache[fruitObj] = item
	end

	item.TextLabel.Text = string.format("%s [%dm]", fruitObj.Name, math.floor(distance))
end

local function findClosestFruit(originPos)
	local foundKeys = {}
	local bestPart = nil
	local bestName = nil
	local bestDistance = math.huge

	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("Tool") or obj:IsA("Model") or obj:IsA("BasePart") then
			local part = resolveFruitPart(obj)
			if part then
				foundKeys[obj] = true
				local dist = (part.Position - originPos).Magnitude
				if dist < bestDistance then
					bestDistance = dist
					bestPart = part
					bestName = obj.Name
				end
			end
		end
	end

	for cachedObj in pairs(espCache) do
		if not foundKeys[cachedObj] or not cachedObj.Parent then
			removeESP(cachedObj)
		end
	end

	for cachedObj, data in pairs(espCache) do
		local part = resolveFruitPart(cachedObj)
		if part then
			local dist = (part.Position - originPos).Magnitude
			updateESP(cachedObj, part, dist)
		else
			removeESP(cachedObj)
		end
	end

	-- Гарантируем создание ESP для всех найденных в текущем проходе объектов
	for obj in pairs(foundKeys) do
		local part = resolveFruitPart(obj)
		if part then
			updateESP(obj, part, (part.Position - originPos).Magnitude)
		end
	end

	return bestPart, bestName, bestDistance
end

local function setNoClip(character, enabled)
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = not enabled
		end
	end
end

-- Создание видимого меню поверх экрана
local function buildMenu()
	local existing = playerGui:FindFirstChild("FruitMenuUI")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "FruitMenuUI"
	gui.DisplayOrder = 999
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.Size = UDim2.new(0, 260, 0, 220)
	frame.Position = UDim2.new(0, 24, 0, 140)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui

	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 36)
	header.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
	header.BorderSizePixel = 0
	header.Parent = frame

	Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -44, 1, 0)
	title.Position = UDim2.new(0, 12, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "Fruit Menu"
	title.TextColor3 = Color3.fromRGB(245, 247, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.new(0, 28, 0, 24)
	minBtn.Position = UDim2.new(1, -34, 0, 6)
	minBtn.BackgroundColor3 = Color3.fromRGB(52, 57, 72)
	minBtn.Text = "-"
	minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 16
	minBtn.Parent = header

	Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, -20, 1, -46)
	content.Position = UDim2.new(0, 10, 0, 42)
	content.BackgroundTransparency = 1
	content.Parent = frame

	local flyToggle = Instance.new("TextButton")
	flyToggle.Size = UDim2.new(1, 0, 0, 36)
	flyToggle.Position = UDim2.new(0, 0, 0, 0)
	flyToggle.Font = Enum.Font.GothamBold
	flyToggle.TextSize = 13
	flyToggle.Parent = content

	Instance.new("UICorner", flyToggle).CornerRadius = UDim.new(0, 7)

	local espToggle = Instance.new("TextButton")
	espToggle.Size = UDim2.new(1, 0, 0, 36)
	espToggle.Position = UDim2.new(0, 0, 0, 44)
	espToggle.Font = Enum.Font.GothamBold
	espToggle.TextSize = 13
	espToggle.Parent = content

	Instance.new("UICorner", espToggle).CornerRadius = UDim.new(0, 7)

	local speedText = Instance.new("TextLabel")
	speedText.Size = UDim2.new(1, 0, 0, 20)
	speedText.Position = UDim2.new(0, 0, 0, 88)
	speedText.BackgroundTransparency = 1
	speedText.TextColor3 = Color3.fromRGB(215, 220, 235)
	speedText.Font = Enum.Font.GothamMedium
	speedText.TextSize = 12
	speedText.TextXAlignment = Enum.TextXAlignment.Left
	speedText.Parent = content

	local decSpeed = Instance.new("TextButton")
	decSpeed.Size = UDim2.new(0.48, 0, 0, 30)
	decSpeed.Position = UDim2.new(0, 0, 0, 112)
	decSpeed.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
	decSpeed.Text = "-50 Скорость"
	decSpeed.TextColor3 = Color3.fromRGB(255, 255, 255)
	decSpeed.Font = Enum.Font.GothamBold
	decSpeed.TextSize = 12
	decSpeed.Parent = content

	Instance.new("UICorner", decSpeed).CornerRadius = UDim.new(0, 7)

	local incSpeed = Instance.new("TextButton")
	incSpeed.Size = UDim2.new(0.48, 0, 0, 30)
	incSpeed.Position = UDim2.new(0.52, 0, 0, 112)
	incSpeed.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
	incSpeed.Text = "+50 Скорость"
	incSpeed.TextColor3 = Color3.fromRGB(255, 255, 255)
	incSpeed.Font = Enum.Font.GothamBold
	incSpeed.TextSize = 12
	incSpeed.Parent = content

	Instance.new("UICorner", incSpeed).CornerRadius = UDim.new(0, 7)

	local statusText = Instance.new("TextLabel")
	statusText.Size = UDim2.new(1, 0, 0, 20)
	statusText.Position = UDim2.new(0, 0, 1, -18)
	statusText.BackgroundTransparency = 1
	statusText.TextColor3 = Color3.fromRGB(160, 170, 195)
	statusText.Font = Enum.Font.Gotham
	statusText.TextSize = 11
	statusText.TextXAlignment = Enum.TextXAlignment.Left
	statusText.Text = "Фрукт: не найден"
	statusText.Parent = content

	local function renderButtons()
		flyToggle.Text = Settings.AutoFly and "Полёт к фрукту: ВКЛ" or "Полёт к фрукту: ВЫКЛ"
		flyToggle.BackgroundColor3 = Settings.AutoFly and Color3.fromRGB(38, 145, 82) or Color3.fromRGB(55, 58, 72)

		espToggle.Text = Settings.ESP and "ESP фруктов: ВКЛ" or "ESP фруктов: ВЫКЛ"
		espToggle.BackgroundColor3 = Settings.ESP and Color3.fromRGB(52, 102, 195) or Color3.fromRGB(55, 58, 72)

		speedText.Text = string.format("Скорость: %d studs/s", Settings.Speed)

		if not Settings.ESP then
			clearESP()
		end
	end

	flyToggle.MouseButton1Click:Connect(function()
		Settings.AutoFly = not Settings.AutoFly
		if not Settings.AutoFly then
			currentTargetPart = nil
			if player.Character then
				setNoClip(player.Character, false)
			end
		end
		renderButtons()
	end)

	espToggle.MouseButton1Click:Connect(function()
		Settings.ESP = not Settings.ESP
		renderButtons()
	end)

	decSpeed.MouseButton1Click:Connect(function()
		Settings.Speed = math.max(50, Settings.Speed - 50)
		renderButtons()
	end)

	incSpeed.MouseButton1Click:Connect(function()
		Settings.Speed = math.min(900, Settings.Speed + 50)
		renderButtons()
	end)

	local collapsed = false
	minBtn.MouseButton1Click:Connect(function()
		collapsed = not collapsed
		content.Visible = not collapsed
		frame.Size = collapsed and UDim2.new(0, 260, 0, 36) or UDim2.new(0, 260, 0, 220)
		minBtn.Text = collapsed and "+" or "-"
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.RightShift then
			gui.Enabled = not gui.Enabled
		end
	end)

	renderButtons()
	return statusText
end

local statusLabel = buildMenu()

-- Полёт срабатывает только когда включён AutoFly и есть валидный фрукт
RunService.Heartbeat:Connect(function(dt)
	if not Settings.AutoFly then
		return
	end

	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not rootPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	if not currentTargetPart or not currentTargetPart.Parent or not currentTargetPart:IsDescendantOf(workspace) then
		currentTargetPart = nil
		setNoClip(character, false)
		return
	end

	local targetPosition = currentTargetPart.Position + Vector3.new(0, 1.5, 0)
	local delta = targetPosition - rootPart.Position
	local distance = delta.Magnitude

	if distance <= Settings.ArriveDistance then
		setNoClip(character, false)
		return
	end

	setNoClip(character, true)
	local step = math.min(Settings.Speed * dt, distance)
	local nextPos = rootPart.Position + delta.Unit * step

	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.CFrame = CFrame.lookAt(nextPos, targetPosition)
end)

-- Поиск фруктов и обновление статуса/ESP
task.spawn(function()
	while true do
		task.wait(Settings.ScanRate)

		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")

		if rootPart then
			local fruitPart, fruitName, dist = findClosestFruit(rootPart.Position)
			currentTargetPart = fruitPart

			if fruitPart and fruitName then
				statusLabel.Text = string.format("Фрукт: %s (%dm)", fruitName, math.floor(dist))
			else
				statusLabel.Text = "Фрукт: не найден"
			end
		else
			currentTargetPart = nil
			statusLabel.Text = "Фрукт: ждём персонажа"
		end
	end
end)
