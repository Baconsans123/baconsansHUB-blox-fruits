local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Settings = {
	AutoFly = false,
	AutoPickup = true,
	ESP = true,
	Speed = 240,
	ArriveDistance = 3.0,
	ScanRate = 0.7
}

local currentTarget = nil -- { Instance = obj, Part = part }
local espCache = {}
local lastPickupAttempt = 0

-- Чёрный список слов, чтобы не цеплять квестовые/декоративные предметы
local BLOCKED_WORDS = {
	"pineapple", "banana", "apple", "coconut", "orange", "lemon", "berry",
	"seed", "leaf", "tree", "bush", "grass", "island", "ocean", "water",
	"terrain", "baseplate", "spawn", "npc", "quest", "chest", "door", "wall"
}

local function hasBlockedWord(lowerName)
	for _, word in ipairs(BLOCKED_WORDS) do
		if string.find(lowerName, word, 1, true) then
			return true
		end
	end
	return false
end

-- Строгая проверка: только настоящие Blox Fruits объекты
local function resolveBloxFruitPart(obj)
	if not obj or not obj.Parent or not obj:IsDescendantOf(workspace) then
		return nil
	end

	if player.Character and obj:IsDescendantOf(player.Character) then
		return nil
	end

	local lowerName = string.lower(obj.Name)

	-- В Blox Fruits фрукты в мире/инвентаре обычно содержат слово "fruit"
	if not string.find(lowerName, "fruit", 1, true) then
		return nil
	end

	if hasBlockedWord(lowerName) then
		return nil
	end

	-- Отсекаем случайные части карты/сборок без Fruit в названии родителя/самого объекта
	if obj:IsA("Tool") then
		local handle = obj:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			return handle
		end
	elseif obj:IsA("Model") then
		local handle = obj:FindFirstChild("Handle", true)
		if handle and handle:IsA("BasePart") then
			return handle
		end
		local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt and prompt.Parent and prompt.Parent:IsA("BasePart") then
			return prompt.Parent
		end
		if obj.PrimaryPart then
			return obj.PrimaryPart
		end
		return obj:FindFirstChildWhichIsA("BasePart", true)
	elseif obj:IsA("BasePart") then
		local maxSize = math.max(obj.Size.X, obj.Size.Y, obj.Size.Z)
		if maxSize <= 10 then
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
		highlight.Name = "BloxFruitHighlight"
		highlight.Adornee = fruitObj:IsA("Model") and fruitObj or part
		highlight.FillColor = Color3.fromRGB(255, 185, 35)
		highlight.OutlineColor = Color3.fromRGB(255, 80, 20)
		highlight.FillTransparency = 0.4
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = playerGui

		local billboard = Instance.new("BillboardGui")
		billboard.Name = "BloxFruitTag"
		billboard.Adornee = part
		billboard.Size = UDim2.new(0, 190, 0, 32)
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

		Instance.new("UICorner", textLabel).CornerRadius = UDim.new(0, 6)

		item = {
			Highlight = highlight,
			Billboard = billboard,
			TextLabel = textLabel
		}
		espCache[fruitObj] = item
	end

	item.TextLabel.Text = string.format("%s [%dm]", fruitObj.Name, math.floor(distance))
end

local function findClosestBloxFruit(originPos)
	local foundKeys = {}
	local bestEntry = nil
	local bestDistance = math.huge

	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("Tool") or obj:IsA("Model") or obj:IsA("BasePart") then
			local part = resolveBloxFruitPart(obj)
			if part then
				foundKeys[obj] = true
				local dist = (part.Position - originPos).Magnitude
				if dist < bestDistance then
					bestDistance = dist
					bestEntry = {
						Instance = obj,
						Part = part,
						Name = obj.Name,
						Distance = dist
					}
				end
			end
		end
	end

	for cachedObj in pairs(espCache) do
		if not foundKeys[cachedObj] or not cachedObj.Parent then
			removeESP(cachedObj)
		end
	end

	for obj in pairs(foundKeys) do
		local part = resolveBloxFruitPart(obj)
		if part then
			updateESP(obj, part, (part.Position - originPos).Magnitude)
		end
	end

	return bestEntry
end

local function setNoClip(character, enabled)
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = not enabled
		end
	end
end

-- Попытка подобрать фрукт (ProximityPrompt / ClickDetector / касание)
local function tryPickupFruit(fruitInstance, fruitPart, rootPart)
	if not Settings.AutoPickup or not fruitInstance or not fruitInstance.Parent then
		return
	end

	local now = os.clock()
	if now - lastPickupAttempt < 0.25 then
		return
	end
	lastPickupAttempt = now

	-- 1. Если у фрукта есть ProximityPrompt — активируем его
	local prompt = fruitInstance:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt and prompt.Enabled then
		pcall(function()
			prompt:InputHoldBegin()
			task.delay(0.05, function()
				pcall(function()
					prompt:InputHoldEnd()
				end)
			end)
		end)
	end

	-- 2. Если есть ClickDetector — триггерим его
	local clickDetector = fruitInstance:FindFirstChildWhichIsA("ClickDetector", true)
	if clickDetector and typeof(fireclickdetector) == "function" then
		pcall(function()
			fireclickdetector(clickDetector)
		end)
	end

	-- 3. Если есть TouchTransmitter — делаем контакт через rootPart
	if fruitPart and rootPart and typeof(firetouchinterest) == "function" then
		pcall(function()
			firetouchinterest(rootPart, fruitPart, 0)
			task.wait()
			firetouchinterest(rootPart, fruitPart, 1)
		end)
	end
end

local function buildMenu()
	local existing = playerGui:FindFirstChild("BloxFruitMenuUI")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BloxFruitMenuUI"
	gui.DisplayOrder = 999
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.Size = UDim2.new(0, 265, 0, 255)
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
	title.Text = "Blox Fruit Hunter"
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
	flyToggle.Size = UDim2.new(1, 0, 0, 34)
	flyToggle.Position = UDim2.new(0, 0, 0, 0)
	flyToggle.Font = Enum.Font.GothamBold
	flyToggle.TextSize = 13
	flyToggle.Parent = content
	Instance.new("UICorner", flyToggle).CornerRadius = UDim.new(0, 7)

	local pickupToggle = Instance.new("TextButton")
	pickupToggle.Size = UDim2.new(1, 0, 0, 34)
	pickupToggle.Position = UDim2.new(0, 0, 0, 40)
	pickupToggle.Font = Enum.Font.GothamBold
	pickupToggle.TextSize = 13
	pickupToggle.Parent = content
	Instance.new("UICorner", pickupToggle).CornerRadius = UDim.new(0, 7)

	local espToggle = Instance.new("TextButton")
	espToggle.Size = UDim2.new(1, 0, 0, 34)
	espToggle.Position = UDim2.new(0, 0, 0, 80)
	espToggle.Font = Enum.Font.GothamBold
	espToggle.TextSize = 13
	espToggle.Parent = content
	Instance.new("UICorner", espToggle).CornerRadius = UDim.new(0, 7)

	local speedText = Instance.new("TextLabel")
	speedText.Size = UDim2.new(1, 0, 0, 20)
	speedText.Position = UDim2.new(0, 0, 0, 120)
	speedText.BackgroundTransparency = 1
	speedText.TextColor3 = Color3.fromRGB(215, 220, 235)
	speedText.Font = Enum.Font.GothamMedium
	speedText.TextSize = 12
	speedText.TextXAlignment = Enum.TextXAlignment.Left
	speedText.Parent = content

	local decSpeed = Instance.new("TextButton")
	decSpeed.Size = UDim2.new(0.48, 0, 0, 28)
	decSpeed.Position = UDim2.new(0, 0, 0, 144)
	decSpeed.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
	decSpeed.Text = "-50 Скорость"
	decSpeed.TextColor3 = Color3.fromRGB(255, 255, 255)
	decSpeed.Font = Enum.Font.GothamBold
	decSpeed.TextSize = 12
	decSpeed.Parent = content
	Instance.new("UICorner", decSpeed).CornerRadius = UDim.new(0, 7)

	local incSpeed = Instance.new("TextButton")
	incSpeed.Size = UDim2.new(0.48, 0, 0, 28)
	incSpeed.Position = UDim2.new(0.52, 0, 0, 144)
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
	statusText.Text = "Blox Fruit: не найден"
	statusText.Parent = content

	local function renderButtons()
		flyToggle.Text = Settings.AutoFly and "Полёт к фрукту: ВКЛ" or "Полёт к фрукту: ВЫКЛ"
		flyToggle.BackgroundColor3 = Settings.AutoFly and Color3.fromRGB(38, 145, 82) or Color3.fromRGB(55, 58, 72)

		pickupToggle.Text = Settings.AutoPickup and "Автоподбор: ВКЛ" or "Автоподбор: ВЫКЛ"
		pickupToggle.BackgroundColor3 = Settings.AutoPickup and Color3.fromRGB(175, 115, 30) or Color3.fromRGB(55, 58, 72)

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
			currentTarget = nil
			if player.Character then
				setNoClip(player.Character, false)
			end
		end
		renderButtons()
	end)

	pickupToggle.MouseButton1Click:Connect(function()
		Settings.AutoPickup = not Settings.AutoPickup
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
		frame.Size = collapsed and UDim2.new(0, 265, 0, 36) or UDim2.new(0, 265, 0, 255)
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

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not rootPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	if not currentTarget or not currentTarget.Part or not currentTarget.Part.Parent or not currentTarget.Part:IsDescendantOf(workspace) then
		currentTarget = nil
		if Settings.AutoFly then
			setNoClip(character, false)
		end
		return
	end

	local targetPosition = currentTarget.Part.Position
	local delta = targetPosition - rootPart.Position
	local distance = delta.Magnitude

	-- Если уже рядом с фруктом — пытаемся подобрать его
	if distance <= Settings.ArriveDistance + 2.5 then
		tryPickupFruit(currentTarget.Instance, currentTarget.Part, rootPart)
	end

	if not Settings.AutoFly then
		return
	end

	if distance <= Settings.ArriveDistance then
		setNoClip(character, false)
		-- Лёгкое смещение на месте, чтобы гарантированно задеть TouchTransmitter
		rootPart.CFrame = CFrame.new(targetPosition)
		return
	end

	setNoClip(character, true)
	local step = math.min(Settings.Speed * dt, distance)
	local nextPos = rootPart.Position + delta.Unit * step

	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.CFrame = CFrame.lookAt(nextPos, targetPosition)
end)

task.spawn(function()
	while true do
		task.wait(Settings.ScanRate)

		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")

		if rootPart then
			local best = findClosestBloxFruit(rootPart.Position)
			currentTarget = best

			if best then
				statusLabel.Text = string.format("Fruit: %s (%dm)", best.Name, math.floor(best.Distance))
			else
				statusLabel.Text = "Blox Fruit: не найден"
			end
		else
			currentTarget = nil
			statusLabel.Text = "Blox Fruit: ждём персонажа"
		end
	end
end)
