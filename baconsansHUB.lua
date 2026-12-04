local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== НАСТРОЙКИ ====================
local Config = {
	TweenSpeed = 260,
	MinSpeed = 50,
	MaxSpeed = 500,
	FruitScanInterval = 1.5,
	DistanceUpdateInterval = 0.15,
	FruitESP = true,
	AutoCollectFruit = true,
}

-- ==================== СОСТОЯНИЕ И КЭШ ====================
local State = {
	SelectedFruit = nil,
	FlyingToFruit = false,
	CurrentTween = nil,
	NoclipConn = nil,
	ActiveFruits = {},
	SortedFruitNames = {},
	LastScanTime = 0,
	LastDistTime = 0,
	FruitESPGuis = {},
}

-- ==================== БАЗОВЫЕ ХЕЛПЕРЫ ====================
local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char then return nil, nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, hrp, hum
end

local function normalizeName(name)
	if typeof(name) ~= "string" then return "" end
	return name:gsub("^%s+", ""):gsub("%s+$", "")
end

local function getTargetPart(obj)
	if not obj or not obj.Parent then return nil end
	if obj:IsA("Tool") then
		local handle = obj:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then return handle end
	end
	if obj:IsA("Model") then
		if obj.PrimaryPart then return obj.PrimaryPart end
		for _, d in ipairs(obj:GetDescendants()) do
			if d:IsA("BasePart") then return d end
		end
	elseif obj:IsA("BasePart") then
		return obj
	end
	return nil
end

local function isExcludedName(name)
	local lower = string.lower(name)
	return lower:find("dealer", 1, true)
		or lower:find("gacha", 1, true)
		or lower:find("shop", 1, true)
		or lower:find("npc", 1, true)
		or lower:find("quest", 1, true)
		or lower:find("remover", 1, true)
end

local function isFruitInstance(obj)
	if not obj or not obj.Parent then return false end
	if isExcludedName(obj.Name) then return false end

	local ancestor = obj.Parent
	while ancestor do
		if ancestor:IsA("Backpack") or (ancestor:IsA("Model") and Players:GetPlayerFromCharacter(ancestor)) then
			return false
		end
		ancestor = ancestor.Parent
	end

	if obj:IsA("Tool") then
		local hasFruitMarker = obj.Name:find("Fruit")
			or obj:FindFirstChild("EatRemote") ~= nil
			or obj:FindFirstChild("Fruit") ~= nil
		return hasFruitMarker and getTargetPart(obj) ~= nil
	end

	if obj:IsA("Model") and obj.Name:find("Fruit") then
		return getTargetPart(obj) ~= nil
	end

	return false
end

local function setNoclip(enabled)
	if State.NoclipConn then
		State.NoclipConn:Disconnect()
		State.NoclipConn = nil
	end
	if enabled then
		State.NoclipConn = RunService.Stepped:Connect(function()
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

local function stopFlight()
	State.FlyingToFruit = false
	if State.CurrentTween then
		pcall(function() State.CurrentTween:Cancel() end)
		State.CurrentTween = nil
	end
	setNoclip(false)
end

local function flyToPosition(targetPos, onDone)
	local _, hrp, hum = getCharacterParts()
	if not hrp or not hum or hum.Health <= 0 then return end

	if State.CurrentTween then
		pcall(function() State.CurrentTween:Cancel() end)
		State.CurrentTween = nil
	end

	setNoclip(true)
	local dist = (targetPos - hrp.Position).Magnitude
	local duration = math.max(dist / math.max(Config.TweenSpeed, 50), 0.12)

	local tween = TweenService:Create(
		hrp,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0)) }
	)
	State.CurrentTween = tween
	tween.Completed:Connect(function(playbackState)
		if State.CurrentTween == tween then
			State.CurrentTween = nil
		end
		if playbackState == Enum.PlaybackState.Completed and onDone then
			onDone()
		end
	end)
	tween:Play()
end

local function safeInteract(obj)
	if not obj then return end
	local prompt = obj:FindFirstChildOfClass("ProximityPrompt") or obj:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		pcall(function()
			if fireproximityprompt then
				fireproximityprompt(prompt)
			else
				prompt:InputHoldBegin()
				task.wait(0.15)
				prompt:InputHoldEnd()
			end
		end)
	end
	local click = obj:FindFirstChildOfClass("ClickDetector") or obj:FindFirstChildWhichIsA("ClickDetector", true)
	if click then
		pcall(function()
			if fireclickdetector then
				fireclickdetector(click)
			end
		end)
	end
end

-- ==================== ОПТИМИЗИРОВАННОЕ СКАНИРОВАНИЕ ФРУКТОВ ====================
local function scanFruitsNow()
	local _, hrp = getCharacterParts()
	local hrpPos = hrp and hrp.Position or nil

	local nextMap = {}
	local nextNames = {}

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if isFruitInstance(obj) then
			local part = getTargetPart(obj)
			local name = normalizeName(obj.Name)
			if part and name ~= "" then
				local dist = hrpPos and (part.Position - hrpPos).Magnitude or 0
				if not nextMap[name] or dist < nextMap[name].lastDist then
					nextMap[name] = {
						instance = obj,
						part = part,
						lastDist = dist,
					}
				end
			end
		end
	end

	for name in pairs(nextMap) do
		table.insert(nextNames, name)
	end
	table.sort(nextNames)

	State.ActiveFruits = nextMap
	State.SortedFruitNames = nextNames
	State.LastScanTime = os.clock()

	if State.SelectedFruit and not State.ActiveFruits[State.SelectedFruit] then
		State.SelectedFruit = nil
		if State.FlyingToFruit then
			stopFlight()
		end
	end

	return nextMap, nextNames
end

Workspace.DescendantAdded:Connect(function(desc)
	if isFruitInstance(desc) then
		task.delay(0.1, function()
			if desc and desc.Parent then
				scanFruitsNow()
			end
		end)
	end
end)

Workspace.DescendantRemoving:Connect(function(desc)
	if desc and desc.Name and desc.Name:find("Fruit") then
		task.delay(0.1, scanFruitsNow)
	end
end)

-- ==================== ESP ТОЛЬКО НА ФРУКТЫ ====================
local function clearFruitESP()
	for key, gui in pairs(State.FruitESPGuis) do
		pcall(function() gui:Destroy() end)
		State.FruitESPGuis[key] = nil
	end
end

local function createFruitBillboard(adornee, text)
	if not adornee then return nil end
	local bg = Instance.new("BillboardGui")
	bg.Adornee = adornee
	bg.Size = UDim2.new(0, 170, 0, 32)
	bg.StudsOffset = Vector3.new(0, 2.5, 0)
	bg.AlwaysOnTop = true

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Color3.fromRGB(255, 220, 90)
	lbl.TextStrokeTransparency = 0.25
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	bg.Parent = LocalPlayer:WaitForChild("PlayerGui")
	lbl.Parent = bg
	return bg
end

local function syncFruitESP()
	if not Config.FruitESP then
		clearFruitESP()
		return
	end

	local validKeys = {}
	for name, info in pairs(State.ActiveFruits) do
		if info.part and info.part.Parent then
			validKeys[name] = true
			local txt = string.format("%s [%.0fm]", name, info.lastDist)
			local existing = State.FruitESPGuis[name]
			if not existing or not existing.Parent then
				existing = createFruitBillboard(info.part, txt)
				State.FruitESPGuis[name] = existing
			else
				existing.Adornee = info.part
				local lbl = existing:FindFirstChild("Label")
				if lbl then lbl.Text = txt end
			end
		end
	end

	for name, gui in pairs(State.FruitESPGuis) do
		if not validKeys[name] then
			pcall(function() gui:Destroy() end)
			State.FruitESPGuis[name] = nil
		end
	end
end

-- ==================== МЕНЮ ФРУКТОВ + ПОЛЗУНОК СКОРОСТИ ====================
local function createFruitOnlyUI()
	local pGui = LocalPlayer:WaitForChild("PlayerGui")
	local old = pGui:FindFirstChild("FruitOnlyMenu")
	if old then old:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FruitOnlyMenu"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = pGui

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 304, 0, 392)
	main.Position = UDim2.new(0, 20, 0.5, -196)
	main.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
	main.BorderSizePixel = 0
	main.Active = true
	main.Draggable = true
	main.Parent = screenGui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -16, 0, 26)
	title.Position = UDim2.new(0, 8, 0, 6)
	title.BackgroundTransparency = 1
	title.Text = "Fruits Only | Авто-скан и полёт"
	title.TextColor3 = Color3.fromRGB(255, 220, 90)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = main

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -16, 0, 18)
	statusLabel.Position = UDim2.new(0, 8, 0, 32)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Text = "Фруктов на карте: 0"
	statusLabel.TextColor3 = Color3.fromRGB(180, 190, 205)
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextSize = 12
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Parent = main

	local distLabel = Instance.new("TextLabel")
	distLabel.Size = UDim2.new(1, -16, 0, 18)
	distLabel.Position = UDim2.new(0, 8, 0, 50)
	distLabel.BackgroundTransparency = 1
	distLabel.Text = "Дистанция: —"
	distLabel.TextColor3 = Color3.fromRGB(120, 220, 170)
	distLabel.Font = Enum.Font.GothamSemibold
	distLabel.TextSize = 12
	distLabel.TextXAlignment = Enum.TextXAlignment.Left
	distLabel.Parent = main

	-- Блок ползунка скорости полёта
	local sliderBox = Instance.new("Frame")
	sliderBox.Size = UDim2.new(1, -16, 0, 42)
	sliderBox.Position = UDim2.new(0, 8, 0, 72)
	sliderBox.BackgroundColor3 = Color3.fromRGB(28, 31, 38)
	sliderBox.BorderSizePixel = 0
	sliderBox.Parent = main
	Instance.new("UICorner", sliderBox).CornerRadius = UDim.new(0, 6)

	local speedLabel = Instance.new("TextLabel")
	speedLabel.Size = UDim2.new(1, -12, 0, 18)
	speedLabel.Position = UDim2.new(0, 6, 0, 2)
	speedLabel.BackgroundTransparency = 1
	speedLabel.Text = "Скорость полёта: " .. Config.TweenSpeed
	speedLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
	speedLabel.Font = Enum.Font.GothamSemibold
	speedLabel.TextSize = 11
	speedLabel.TextXAlignment = Enum.TextXAlignment.Left
	speedLabel.Parent = sliderBox

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -16, 0, 8)
	track.Position = UDim2.new(0, 8, 0, 25)
	track.BackgroundColor3 = Color3.fromRGB(48, 54, 66)
	track.BorderSizePixel = 0
	track.Parent = sliderBox
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local initRatio = math.clamp((Config.TweenSpeed - Config.MinSpeed) / (Config.MaxSpeed - Config.MinSpeed), 0, 1)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(initRatio, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(70, 145, 235)
	fill.BorderSizePixel = 0
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("TextButton")
	knob.Size = UDim2.new(0, 16, 0, 16)
	knob.Position = UDim2.new(initRatio, -8, 0.5, -8)
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.Text = ""
	knob.AutoButtonColor = false
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local draggingSlider = false

	local function updateSpeedFromX(inputX)
		local absPos = track.AbsolutePosition.X
		local absSize = math.max(track.AbsoluteSize.X, 1)
		local ratio = math.clamp((inputX - absPos) / absSize, 0, 1)
		local newSpeed = math.floor(Config.MinSpeed + ratio * (Config.MaxSpeed - Config.MinSpeed) + 0.5)
		Config.TweenSpeed = newSpeed
		local snappedRatio = (newSpeed - Config.MinSpeed) / (Config.MaxSpeed - Config.MinSpeed)
		fill.Size = UDim2.new(snappedRatio, 0, 1, 0)
		knob.Position = UDim2.new(snappedRatio, -8, 0.5, -8)
		speedLabel.Text = "Скорость полёта: " .. newSpeed
	end

	local function beginDrag(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingSlider = true
			updateSpeedFromX(input.Position.X)
		end
	end

	knob.InputBegan:Connect(beginDrag)
	track.InputBegan:Connect(beginDrag)

	UserInputService.InputChanged:Connect(function(input)
		if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateSpeedFromX(input.Position.X)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingSlider = false
		end
	end)

	local espBtn = Instance.new("TextButton")
	espBtn.Size = UDim2.new(1, -16, 0, 26)
	espBtn.Position = UDim2.new(0, 8, 0, 120)
	espBtn.Font = Enum.Font.GothamSemibold
	espBtn.TextSize = 12
	espBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	espBtn.Parent = main
	Instance.new("UICorner", espBtn).CornerRadius = UDim.new(0, 6)

	local function refreshEspBtn()
		espBtn.BackgroundColor3 = Config.FruitESP and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		espBtn.Text = "Fruit ESP: " .. (Config.FruitESP and "ON" or "OFF")
	end
	refreshEspBtn()

	espBtn.MouseButton1Click:Connect(function()
		Config.FruitESP = not Config.FruitESP
		refreshEspBtn()
		syncFruitESP()
	end)

	local flyBtn = Instance.new("TextButton")
	flyBtn.Size = UDim2.new(0.49, -10, 0, 28)
	flyBtn.Position = UDim2.new(0, 8, 0, 152)
	flyBtn.BackgroundColor3 = Color3.fromRGB(46, 139, 87)
	flyBtn.Text = "Лететь к фрукту"
	flyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	flyBtn.Font = Enum.Font.GothamSemibold
	flyBtn.TextSize = 12
	flyBtn.Parent = main
	Instance.new("UICorner", flyBtn).CornerRadius = UDim.new(0, 6)

	local stopBtn = Instance.new("TextButton")
	stopBtn.Size = UDim2.new(0.49, -10, 0, 28)
	stopBtn.Position = UDim2.new(0.51, 2, 0, 152)
	stopBtn.BackgroundColor3 = Color3.fromRGB(155, 52, 52)
	stopBtn.Text = "Стоп полёт"
	stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	stopBtn.Font = Enum.Font.GothamSemibold
	stopBtn.TextSize = 12
	stopBtn.Parent = main
	Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -16, 1, -194)
	scroll.Position = UDim2.new(0, 8, 0, 186)
	scroll.BackgroundColor3 = Color3.fromRGB(15, 17, 21)
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.Parent = main
	Instance.new("UICorner", scroll).CornerRadius = UDim.new(0, 6)

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 4)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	local lastRenderedSig = ""
	local fruitButtons = {}

	local function refreshFruitButtons()
		local sig = table.concat(State.SortedFruitNames, "|") .. "::" .. tostring(State.SelectedFruit)
		if sig == lastRenderedSig then return end
		lastRenderedSig = sig

		for _, child in ipairs(scroll:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		table.clear(fruitButtons)

		if #State.SortedFruitNames == 0 then
			statusLabel.Text = "Фруктов на карте нет (авто-проверка)"
			scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
			return
		end

		statusLabel.Text = string.format("Фруктов: %d | Выбор: %s", #State.SortedFruitNames, State.SelectedFruit or "нет")

		for i, name in ipairs(State.SortedFruitNames) do
			local info = State.ActiveFruits[name]
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -8, 0, 28)
			btn.LayoutOrder = i
			btn.Font = Enum.Font.Gotham
			btn.TextSize = 11
			btn.TextColor3 = Color3.fromRGB(240, 240, 240)
			btn.BackgroundColor3 = (State.SelectedFruit == name) and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(30, 34, 42)
			btn.Text = string.format("%s (%.0fm)", name, info and info.lastDist or 0)
			btn.Parent = scroll
			Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
			fruitButtons[name] = btn

			btn.MouseButton1Click:Connect(function()
				State.SelectedFruit = name
				lastRenderedSig = ""
				refreshFruitButtons()
			end)
		end

		scroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 8)
	end

	stopBtn.MouseButton1Click:Connect(function()
		stopFlight()
		distLabel.Text = "Дистанция: полёт остановлен"
	end)

	flyBtn.MouseButton1Click:Connect(function()
		if not State.SelectedFruit or not State.ActiveFruits[State.SelectedFruit] then
			distLabel.Text = "Сначала выбери фрукт из списка"
			return
		end

		State.FlyingToFruit = true

		local function stepToFruit()
			if not State.FlyingToFruit then
				setNoclip(false)
				return
			end
			local entry = State.ActiveFruits[State.SelectedFruit]
			if not entry or not entry.part or not entry.part.Parent then
				stopFlight()
				distLabel.Text = "Фрукт исчез"
				return
			end

			local _, hrp = getCharacterParts()
			if not hrp then return end

			local d = (entry.part.Position - hrp.Position).Magnitude
			if d <= 7 then
				if Config.AutoCollectFruit then
					safeInteract(entry.instance)
				end
				stopFlight()
				distLabel.Text = "Прилетел к фрукту"
				return
			end

			flyToPosition(entry.part.Position, stepToFruit)
		end

		stepToFruit()
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()

		if now - State.LastScanTime >= Config.FruitScanInterval then
			scanFruitsNow()
			refreshFruitButtons()
		end

		if now - State.LastDistTime >= Config.DistanceUpdateInterval then
			State.LastDistTime = now
			local _, hrp = getCharacterParts()
			if hrp then
				for name, info in pairs(State.ActiveFruits) do
					if info.part and info.part.Parent then
						info.lastDist = (info.part.Position - hrp.Position).Magnitude
						local btn = fruitButtons[name]
						if btn and btn.Parent then
							btn.Text = string.format("%s (%.0fm)", name, info.lastDist)
						end
					end
				end

				if State.SelectedFruit and State.ActiveFruits[State.SelectedFruit] then
					local curDist = State.ActiveFruits[State.SelectedFruit].lastDist
					distLabel.Text = string.format("Дистанция до %s: %.1f", State.SelectedFruit, curDist)
				else
					distLabel.Text = "Дистанция: —"
				end
			end

			syncFruitESP()
		end
	end)

	scanFruitsNow()
	refreshFruitButtons()
end

createFruitOnlyUI()
