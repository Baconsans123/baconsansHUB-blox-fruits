local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- Настройки полёта
local TWEEN_SPEED = 260 -- скорость полёта (studs/sec), для Solara безопаснее 220-280
local SelectedFruitName = nil
local AutoFlyEnabled = false
local CurrentTween = nil
local NoclipConn = nil

-- Проверка наличия фрукта и получение его главной части (Handle / PrimaryPart / BasePart)
local function getFruitTargetPart(fruitInstance)
	if not fruitInstance or not fruitInstance.Parent then
		return nil
	end
	if fruitInstance:IsA("Tool") then
		local handle = fruitInstance:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			return handle
		end
	end
	if fruitInstance:IsA("Model") then
		if fruitInstance.PrimaryPart then
			return fruitInstance.PrimaryPart
		end
		for _, desc in ipairs(fruitInstance:GetDescendants()) do
			if desc:IsA("BasePart") then
				return desc
			end
		end
	elseif fruitInstance:IsA("BasePart") then
		return fruitInstance
	end
	return nil
end

-- Очистка названия фрукта
local function normalizeFruitName(rawName)
	if typeof(rawName) ~= "string" then
		return ""
	end
	return rawName:gsub("^%s+", ""):gsub("%s+$", "")
end

-- Сбор списка реально присутствующих фруктов (на карте + опционально в ReplicatedStorage)
local function scanPresentFruits(includeStorage)
	local found = {} -- [name] = { part = BasePart, instance = Instance, source = "Map"|"Storage" }

	-- 1. Фрукты, заспавненные на карте (в Workspace)
	for _, obj in ipairs(workspace:GetDescendants()) do
		local isFruit = false
		if obj:IsA("Tool") and (obj.Name:find("Fruit") or obj:FindFirstChild("Fruit") or obj:FindFirstChild("EatRemote")) then
			isFruit = true
		elseif obj:IsA("Model") and obj.Name:find("Fruit") and obj:FindFirstChildWhichIsA("BasePart", true) then
			isFruit = true
		end

		if isFruit then
			local part = getFruitTargetPart(obj)
			local cleanName = normalizeFruitName(obj.Name)
			if part and cleanName ~= "" and not found[cleanName] then
				found[cleanName] = {
					part = part,
					instance = obj,
					source = "Map"
				}
			end
		end
	end

	-- 2. Дополнительно: если на карте сейчас пусто, можно подтянуть названия из ReplicatedStorage
	if includeStorage then
		local containers = {
			ReplicatedStorage:FindFirstChild("Fruits"),
			ReplicatedStorage:FindFirstChild("Remotes"),
		}
		for _, container in ipairs(containers) do
			if container then
				for _, item in ipairs(container:GetDescendants()) do
					if (item:IsA("Tool") or item:IsA("Model") or item:IsA("Folder")) and item.Name:find("Fruit") then
						local cleanName = normalizeFruitName(item.Name)
						if cleanName ~= "" and not found[cleanName] then
							found[cleanName] = {
								part = getFruitTargetPart(item),
								instance = item,
								source = "Storage"
							}
						end
					end
				end
			end
		end
	end

	local names = {}
	for name in pairs(found) do
		table.insert(names, name)
	end
	table.sort(names)

	return found, names
end

-- Включение / выключение noclip во время полёта
local function setNoclip(state)
	if NoclipConn then
		NoclipConn:Disconnect()
		NoclipConn = nil
	end
	if state then
		NoclipConn = RunService.Stepped:Connect(function()
			local char = LocalPlayer.Character
			if not char then return end
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then
					part.CanCollide = false
				end
			end
		end)
	end
end

-- Остановка текущего полёта
local function stopFlight()
	AutoFlyEnabled = false
	if CurrentTween then
		CurrentTween:Cancel()
		CurrentTween = nil
	end
	setNoclip(false)
end

-- Плавный полёт к цели
local function flyToPosition(targetPos, onComplete)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return
	end

	if CurrentTween then
		CurrentTween:Cancel()
		CurrentTween = nil
	end

	setNoclip(true)

	local distance = (targetPos - hrp.Position).Magnitude
	local duration = math.max(distance / math.max(TWEEN_SPEED, 50), 0.15)

	local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear)
	local goal = { CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0)) }

	CurrentTween = TweenService:Create(hrp, tweenInfo, goal)
	CurrentTween.Completed:Connect(function(playbackState)
		CurrentTween = nil
		if playbackState == Enum.PlaybackState.Completed then
			if onComplete then
				onComplete()
			end
		end
	end)
	CurrentTween:Play()
end

-- ==================== GUI МЕНЮ ВЫБОРА ====================
local function createFruitMenu()
	local oldGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") and LocalPlayer.PlayerGui:FindFirstChild("FruitFlyMenu")
	if oldGui then
		oldGui:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FruitFlyMenu"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"
	mainFrame.Size = UDim2.new(0, 290, 0, 340)
	mainFrame.Position = UDim2.new(0, 24, 0.5, -170)
	mainFrame.BackgroundColor3 = Color3.fromRGB(22, 24, 29)
	mainFrame.BorderSizePixel = 0
	mainFrame.Active = true
	mainFrame.Draggable = true
	mainFrame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = mainFrame

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -16, 0, 32)
	titleLabel.Position = UDim2.new(0, 8, 0, 6)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "Выбор фрукта и полёт"
	titleLabel.TextColor3 = Color3.fromRGB(255, 224, 102)
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextSize = 15
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Parent = mainFrame

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -16, 0, 20)
	statusLabel.Position = UDim2.new(0, 8, 0, 36)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Text = "Выбрано: ничего"
	statusLabel.TextColor3 = Color3.fromRGB(185, 192, 205)
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextSize = 12
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Parent = mainFrame

	local refreshBtn = Instance.new("TextButton")
	refreshBtn.Size = UDim2.new(0.48, -10, 0, 30)
	refreshBtn.Position = UDim2.new(0, 8, 0, 62)
	refreshBtn.BackgroundColor3 = Color3.fromRGB(45, 52, 66)
	refreshBtn.Text = "Обновить список"
	refreshBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	refreshBtn.Font = Enum.Font.GothamSemibold
	refreshBtn.TextSize = 12
	refreshBtn.Parent = mainFrame
	Instance.new("UICorner", refreshBtn).CornerRadius = UDim.new(0, 6)

	local flyBtn = Instance.new("TextButton")
	flyBtn.Size = UDim2.new(0.48, -10, 0, 30)
	flyBtn.Position = UDim2.new(0.52, 2, 0, 62)
	flyBtn.BackgroundColor3 = Color3.fromRGB(46, 139, 87)
	flyBtn.Text = "Лететь к фрукту"
	flyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	flyBtn.Font = Enum.Font.GothamSemibold
	flyBtn.TextSize = 12
	flyBtn.Parent = mainFrame
	Instance.new("UICorner", flyBtn).CornerRadius = UDim.new(0, 6)

	local stopBtn = Instance.new("TextButton")
	stopBtn.Size = UDim2.new(1, -16, 0, 26)
	stopBtn.Position = UDim2.new(0, 8, 0, 98)
	stopBtn.BackgroundColor3 = Color3.fromRGB(155, 52, 52)
	stopBtn.Text = "Стоп полёт"
	stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	stopBtn.Font = Enum.Font.GothamSemibold
	stopBtn.TextSize = 12
	stopBtn.Parent = mainFrame
	Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)

	local listFrame = Instance.new("ScrollingFrame")
	listFrame.Size = UDim2.new(1, -16, 1, -138)
	listFrame.Position = UDim2.new(0, 8, 0, 130)
	listFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
	listFrame.BorderSizePixel = 0
	listFrame.ScrollBarThickness = 5
	listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	listFrame.Parent = mainFrame
	Instance.new("UICorner", listFrame).CornerRadius = UDim.new(0, 6)

	local uiList = Instance.new("UIListLayout")
	uiList.Padding = UDim.new(0, 4)
	uiList.SortOrder = Enum.SortOrder.LayoutOrder
	uiList.Parent = listFrame

	local currentMap = {}
	local selectedButton = nil

	local function rebuildList()
		for _, child in ipairs(listFrame:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		selectedButton = nil

		-- Сначала смотрим только заспавненные на карте; если их 0, подтягиваем из хранилища
		local found, names = scanPresentFruits(false)
		if #names == 0 then
			found, names = scanPresentFruits(true)
		end
		currentMap = found

		if #names == 0 then
			statusLabel.Text = "Фрукты не найдены (проверь карту)"
			listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
			return
		end

		for i, fruitName in ipairs(names) do
			local info = currentMap[fruitName]
			local itemBtn = Instance.new("TextButton")
			itemBtn.Size = UDim2.new(1, -8, 0, 28)
			itemBtn.BackgroundColor3 = Color3.fromRGB(32, 36, 44)
			itemBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
			itemBtn.Font = Enum.Font.Gotham
			itemBtn.TextSize = 12
			itemBtn.LayoutOrder = i
			itemBtn.Text = string.format("%s [%s]", fruitName, info.source)
			itemBtn.Parent = listFrame
			Instance.new("UICorner", itemBtn).CornerRadius = UDim.new(0, 5)

			if SelectedFruitName == fruitName then
				itemBtn.BackgroundColor3 = Color3.fromRGB(70, 115, 200)
				selectedButton = itemBtn
			end

			itemBtn.MouseButton1Click:Connect(function()
				SelectedFruitName = fruitName
				if selectedButton and selectedButton.Parent then
					selectedButton.BackgroundColor3 = Color3.fromRGB(32, 36, 44)
				end
				itemBtn.BackgroundColor3 = Color3.fromRGB(70, 115, 200)
				selectedButton = itemBtn
				statusLabel.Text = "Выбрано: " .. fruitName
			end)
		end

		listFrame.CanvasSize = UDim2.new(0, 0, 0, uiList.AbsoluteContentSize.Y + 8)
		if not SelectedFruitName then
			statusLabel.Text = "Найдено: " .. #names .. " (выбери фрукт)"
		end
	end

	refreshBtn.MouseButton1Click:Connect(function()
		rebuildList()
	end)

	stopBtn.MouseButton1Click:Connect(function()
		stopFlight()
		statusLabel.Text = "Полёт остановлен"
	end)

	flyBtn.MouseButton1Click:Connect(function()
		if not SelectedFruitName then
			statusLabel.Text = "Сначала выбери фрукт в списке!"
			return
		end

		local entry = currentMap[SelectedFruitName]
		if not entry or not entry.part or not entry.part.Parent then
			-- Попробуем пересканировать карту на случай обновления объекта
			rebuildList()
			entry = currentMap[SelectedFruitName]
		end

		if not entry or not entry.part or not entry.part.Parent then
			statusLabel.Text = "Фрукт пропал или недоступен для полёта"
			return
		end

		AutoFlyEnabled = true
		statusLabel.Text = "Лечу к: " .. SelectedFruitName

		local function stepFly()
			if not AutoFlyEnabled then
				setNoclip(false)
				return
			end
			if not entry.part or not entry.part.Parent then
				stopFlight()
				statusLabel.Text = "Фрукт подобран или исчез"
				rebuildList()
				return
			end

			local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			if hrp and (entry.part.Position - hrp.Position).Magnitude <= 8 then
				stopFlight()
				statusLabel.Text = "Прилетел к: " .. SelectedFruitName
				return
			end

			flyToPosition(entry.part.Position, stepFly)
		end

		stepFly()
	end)

	rebuildList()
end

createFruitMenu()
