local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Настройки по умолчанию
local STATE = {
	AutoFly = false,
	ESP = true,
	FlySpeed = 260,
	StopDistance = 3.5,
	ScanInterval = 0.8
}

local activeTargetPart = nil
local espRegistry = {} -- [ModelOrBasePart] = { Highlight = ..., Billboard = ..., Label = ... }

-- Проверка, что объект именно фрукт, а не случайная деталь мира
local function getFruitPart(obj)
	if not obj or not obj.Parent or not obj:IsDescendantOf(workspace) then
		return nil
	end
	if obj:IsDescendantOf(player.Character) then
		return nil
	end

	local nameLower = string.lower(obj.Name)
	local isFruitName = string.find(nameLower, "fruit") ~= nil
	local hasFruitPromptOrHandle = false

	if obj:IsA("Tool") then
		hasFruitPromptOrHandle = obj:FindFirstChild("Handle") ~= nil
	elseif obj:IsA("Model") then
		hasFruitPromptOrHandle = obj:FindFirstChild("Handle", true) ~= nil
			or obj:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
	elseif obj:IsA("BasePart") then
		hasFruitPromptOrHandle = obj:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
	end

	if not (isFruitName and hasFruitPromptOrHandle) then
		return nil
	end

	if obj:IsA("BasePart") then
		return obj
	elseif obj:IsA("Model") then
		return obj.PrimaryPart or obj:FindFirstChild("Handle", true) or obj:FindFirstChildWhichIsA("BasePart", true)
	elseif obj:IsA("Tool") then
		return obj:FindFirstChild("Handle") or obj:FindFirstChildWhichIsA("BasePart", true)
	end

	return nil
end

local function clearESPFor(instance)
	local entry = espRegistry[instance]
	if entry then
		if entry.Highlight then entry.Highlight:Destroy() end
		if entry.Billboard then entry.Billboard:Destroy() end
		espRegistry[instance] = nil
	end
end

local function clearAllESP()
	for inst in pairs(espRegistry) do
		clearESPFor(inst)
	end
end

local function ensureESP(fruitInstance, part, dist)
	if not STATE.ESP then
		clearESPFor(fruitInstance)
		return
	end

	local entry = espRegistry[fruitInstance]
	if not entry then
		local highlight = Instance.new("Highlight")
		highlight.Name = "FruitESP_Highlight"
		highlight.Adornee = fruitInstance:IsA("Model") and fruitInstance or part
		highlight.FillColor = Color3.fromRGB(255, 190, 40)
		highlight.OutlineColor = Color3.fromRGB(255, 95, 25)
		highlight.FillTransparency = 0.45
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = playerGui

		local billboard = Instance.new("BillboardGui")
		billboard.Name = "FruitESP_Tag"
		billboard.Adornee = part
		billboard.Size = UDim2.new(0, 170, 0, 34)
		billboard.StudsOffset = Vector3.new(0, 3, 0)
		billboard.AlwaysOnTop = true
		billboard.Parent = playerGui

		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
		label.BackgroundTransparency = 0.25
		label.TextColor3 = Color3.fromRGB(255, 230, 120)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 13
		label.TextWrapped = true
		label.Parent = billboard

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = label

		entry = {
			Highlight = highlight,
			Billboard = billboard,
			Label = label
		}
		espRegistry[fruitInstance] = entry
	end

	entry.Label.Text = string.format("%s [%dm]", fruitInstance.Name, math.floor(dist))
end

local function scanFruits(fromPos)
	local activeSet = {}
	local nearestPart = nil
	local shortestDist = math.huge

	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("Model") or obj:IsA("Tool") or obj:IsA("BasePart") then
			local part = getFruitPart(obj)
			if part then
				activeSet[obj] = true
				local dist = (part.Position - fromPos).Magnitude
				ensureESP(obj, part, dist)

				if dist < shortestDist then
					shortestDist = dist
					nearestPart = part
				end
			end
		end
	end

	for trackedObj in pairs(espRegistry) do
		if not activeSet[trackedObj] or not trackedObj.Parent then
			clearESPFor(trackedObj)
		end
	end

	return nearestPart, shortestDist
end

local function setCharacterNoClip(character, enabled)
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.CanCollide = not enabled
		end
	end
end

-- Построение меню GUI
local function createMenu()
	local oldGui = playerGui:FindFirstChild("FruitHubGui")
	if oldGui then oldGui:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FruitHubGui"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainPanel"
	mainFrame.Size = UDim2.new(0, 250, 0, 215)
	mainFrame.Position = UDim2.new(0, 20, 0.35, 0)
	mainFrame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	mainFrame.BorderSizePixel = 0
	mainFrame.Active = true
	mainFrame.Draggable = true
	mainFrame.Parent = screenGui

	local mainCorner = Instance.new("UICorner")
	mainCorner.CornerRadius = UDim.new(0, 10)
	mainCorner.Parent = mainFrame

	local titleBar = Instance.new("Frame")
	titleBar.Size = UDim2.new(1, 0, 0, 34)
	titleBar.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
	titleBar.BorderSizePixel = 0
	titleBar.Parent = mainFrame

	local titleCorner = Instance.new("UICorner")
	titleCorner.CornerRadius = UDim.new(0, 10)
	titleCorner.Parent = titleBar

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -40, 1, 0)
	titleLabel.Position = UDim2.new(0, 12, 0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "Fruit Radar & Fly"
	titleLabel.TextColor3 = Color3.fromRGB(240, 244, 255)
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextSize = 14
	titleLabel.Parent = titleBar

	local toggleMinBtn = Instance.new("TextButton")
	toggleMinBtn.Size = UDim2.new(0, 26, 0, 24)
	toggleMinBtn.Position = UDim2.new(1, -32, 0, 5)
	toggleMinBtn.BackgroundColor3 = Color3.fromRGB(50, 55, 70)
	toggleMinBtn.Text = "-"
	toggleMinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toggleMinBtn.Font = Enum.Font.GothamBold
	toggleMinBtn.TextSize = 16
	toggleMinBtn.Parent = titleBar

	local minCorner = Instance.new("UICorner")
	minCorner.CornerRadius = UDim.new(0, 6)
	minCorner.Parent = toggleMinBtn

	local bodyFrame = Instance.new("Frame")
	bodyFrame.Size = UDim2.new(1, -20, 1, -44)
	bodyFrame.Position = UDim2.new(0, 10, 0, 40)
	bodyFrame.BackgroundTransparency = 1
	bodyFrame.Parent = mainFrame

	local flyBtn = Instance.new("TextButton")
	flyBtn.Size = UDim2.new(1, 0, 0, 34)
	flyBtn.Position = UDim2.new(0, 0, 0, 0)
	flyBtn.Font = Enum.Font.GothamBold
	flyBtn.TextSize = 13
	flyBtn.Parent = bodyFrame
	Instance.new("UICorner", flyBtn).CornerRadius = UDim.new(0, 7)

	local espBtn = Instance.new("TextButton")
	espBtn.Size = UDim2.new(1, 0, 0, 34)
	espBtn.Position = UDim2.new(0, 0, 0, 42)
	espBtn.Font = Enum.Font.GothamBold
	espBtn.TextSize = 13
	espBtn.Parent = bodyFrame
	Instance.new("UICorner", espBtn).CornerRadius = UDim.new(0, 7)

	local speedLabel = Instance.new("TextLabel")
	speedLabel.Size = UDim2.new(1, 0, 0, 20)
	speedLabel.Position = UDim2.new(0, 0, 0, 84)
	speedLabel.BackgroundTransparency = 1
	speedLabel.TextColor3 = Color3.fromRGB(210, 215, 230)
	speedLabel.Font = Enum.Font.GothamMedium
	speedLabel.TextSize = 12
	speedLabel.TextXAlignment = Enum.TextXAlignment.Left
	speedLabel.Parent = bodyFrame

	local minusBtn = Instance.new("TextButton")
	minusBtn.Size = UDim2.new(0.48, 0, 0, 30)
	minusBtn.Position = UDim2.new(0, 0, 0, 108)
	minusBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
	minusBtn.Text = "-50 Скорость"
	minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	minusBtn.Font = Enum.Font.GothamBold
	minusBtn.TextSize = 12
	minusBtn.Parent = bodyFrame
	Instance.new("UICorner", minusBtn).CornerRadius = UDim.new(0, 7)

	local plusBtn = Instance.new("TextButton")
	plusBtn.Size = UDim2.new(0.48, 0, 0, 30)
	plusBtn.Position = UDim2.new(0.52, 0, 0, 108)
	plusBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
	plusBtn.Text = "+50 Скорость"
	plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	plusBtn.Font = Enum.Font.GothamBold
	plusBtn.TextSize = 12
	plusBtn.Parent = bodyFrame
	Instance.new("UICorner", plusBtn).CornerRadius = UDim.new(0, 7)

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, 0, 0, 20)
	statusLabel.Position = UDim2.new(0, 0, 1, -18)
	statusLabel.BackgroundTransparency = 1
	statusLabel.TextColor3 = Color3.fromRGB(150, 160, 185)
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextSize = 11
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = "Цель: нет фруктов"
	statusLabel.Parent = bodyFrame

	local function refreshUI()
		flyBtn.Text = STATE.AutoFly and "Автополёт к фруктам: ВКЛ" or "Автополёт к фруктам: ВЫКЛ"
		flyBtn.BackgroundColor3 = STATE.AutoFly and Color3.fromRGB(40, 145, 85) or Color3.fromRGB(55, 58, 70)

		espBtn.Text = STATE.ESP and "ESP фруктов: ВКЛ" or "ESP фруктов: ВЫКЛ"
		espBtn.BackgroundColor3 = STATE.ESP and Color3.fromRGB(55, 105, 195) or Color3.fromRGB(55, 58, 70)

		speedLabel.Text = string.format("Скорость полёта: %d studs/s", STATE.FlySpeed)

		if not STATE.ESP then
			clearAllESP()
		end
	end

	flyBtn.MouseButton1Click:Connect(function()
		STATE.AutoFly = not STATE.AutoFly
		if not STATE.AutoFly and player.Character then
			setCharacterNoClip(player.Character, false)
		end
		refreshUI()
	end)

	espBtn.MouseButton1Click:Connect(function()
		STATE.ESP = not STATE.ESP
		refreshUI()
	end)

	minusBtn.MouseButton1Click:Connect(function()
		STATE.FlySpeed = math.max(50, STATE.FlySpeed - 50)
		refreshUI()
	end)

	plusBtn.MouseButton1Click:Connect(function()
		STATE.FlySpeed = math.min(900, STATE.FlySpeed + 50)
		refreshUI()
	end)

	local minimized = false
	toggleMinBtn.MouseButton1Click:Connect(function()
		minimized = not minimized
		bodyFrame.Visible = not minimized
		mainFrame.Size = minimized and UDim2.new(0, 250, 0, 34) or UDim2.new(0, 250, 0, 215)
		toggleMinBtn.Text = minimized and "+" or "-"
	end)

	-- Быстрое скрытие/показ меню клавишей RightShift
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.RightShift then
			screenGui.Enabled = not screenGui.Enabled
		end
	end)

	refreshUI()
	return statusLabel
end

local statusLabel = createMenu()

-- Постоянное обновление полёта к текущей цели
RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not STATE.AutoFly or not rootPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	if not activeTargetPart or not activeTargetPart.Parent or not activeTargetPart:IsDescendantOf(workspace) then
		activeTargetPart = nil
		setCharacterNoClip(character, false)
		return
	end

	local goalPos = activeTargetPart.Position + Vector3.new(0, 1.5, 0)
	local offset = goalPos - rootPart.Position
	local dist = offset.Magnitude

	if dist <= STATE.StopDistance then
		setCharacterNoClip(character, false)
		return
	end

	setCharacterNoClip(character, true)
	local moveStep = math.min(STATE.FlySpeed * dt, dist)
	local nextPos = rootPart.Position + offset.Unit * moveStep

	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.CFrame = CFrame.lookAt(nextPos, goalPos)
end)

-- Сканирование только фруктов и обновление ESP
task.spawn(function()
	while true do
		task.wait(STATE.ScanInterval)

		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if rootPart then
			local nearest, dist = scanFruits(rootPart.Position)
			activeTargetPart = nearest

			if nearest then
				statusLabel.Text = string.format("Цель: %s (%dm)", nearest.Parent.Name, math.floor(dist))
			else
				statusLabel.Text = "Цель: нет фруктов"
			end
		end
	end
end)
