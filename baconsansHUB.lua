local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== НАСТРОЙКИ ====================
local Config = {
	TweenSpeed = 260,
	FruitScanInterval = 1.5, -- сек между полными проверками карты
	DistanceUpdateInterval = 0.15, -- сек между обновлением дистанции
	FruitESP = true,
	PlayerESP = true,
	AutoFarmNearest = false,
	AutoCollectFruit = true,
	AutoHaki = true,
	FastAttack = true,
}

-- ==================== СОСТОЯНИЕ И КЭШ ====================
local State = {
	SelectedFruit = nil,
	FlyingToFruit = false,
	CurrentTween = nil,
	NoclipConn = nil,
	ActiveFruits = {}, -- [name] = { instance = Instance, part = BasePart, lastDist = number }
	SortedFruitNames = {},
	LastScanTime = 0,
	LastDistTime = 0,
	FruitESPGuis = {},
	PlayerESPGuis = {},
}

local function safeRequire(inst)
	if not inst then return nil end
	local ok, res = pcall(require, inst)
	return ok and res or nil
end

local MagnetEvent26 = safeRequire(
	ReplicatedStorage:FindFirstChild("EventConfig") and ReplicatedStorage.EventConfig:FindFirstChild("MagnetEvent26")
)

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

local function isFruitInstance(obj)
	if not obj or not obj.Parent then return false end
	if obj:IsA("Tool") and (obj.Name:find("Fruit") or obj:FindFirstChild("Fruit") or obj:FindFirstChild("EatRemote")) then
		return true
	end
	if obj:IsA("Model") and obj.Name:find("Fruit") and obj:FindFirstChildWhichIsA("BasePart", true) then
		return true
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

	-- Если выбранный фрукт исчез с карты, сбрасываем выбор
	if State.SelectedFruit and not State.ActiveFruits[State.SelectedFruit] then
		State.SelectedFruit = nil
		if State.FlyingToFruit then
			stopFlight()
		end
	end

	return nextMap, nextNames
end

-- Точечный рескан при появлении/удалении объектов в Workspace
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

-- ==================== ESP (ФРУКТЫ И ИГРОКИ) ====================
local function clearESPTable(tbl)
	for key, gui in pairs(tbl) do
		pcall(function() gui:Destroy() end)
		tbl[key] = nil
	end
end

local function createBillboardESP(adornee, text, color)
	if not adornee then return nil end
	local bg = Instance.new("BillboardGui")
	bg.Adornee = adornee
	bg.Size = UDim2.new(0, 170, 0, 36)
	bg.StudsOffset = Vector3.new(0, 2.5, 0)
	bg.AlwaysOnTop = true

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0.25
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	bg.Parent = LocalPlayer:WaitForChild("PlayerGui")
	lbl.Parent = bg
	return bg
end

local function syncFruitESP()
	if not Config.FruitESP then
		clearESPTable(State.FruitESPGuis)
		return
	end

	local validKeys = {}
	for name, info in pairs(State.ActiveFruits) do
		if info.part and info.part.Parent then
			validKeys[name] = true
			local existing = State.FruitESPGuis[name]
			if not existing or not existing.Parent then
				existing = createBillboardESP(
					info.part,
					string.format("%s [%.0fm]", name, info.lastDist),
					Color3.fromRGB(255, 220, 90)
				)
				State.FruitESPGuis[name] = existing
			else
				existing.Adornee = info.part
				local lbl = existing:FindFirstChild("Label")
				if lbl then
					lbl.Text = string.format("%s [%.0fm]", name, info.lastDist)
				end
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

local function syncPlayerESP()
	if not Config.PlayerESP then
		clearESPTable(State.PlayerESPGuis)
		return
	end

	local _, myHrp = getCharacterParts()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 then
				local dist = myHrp and (hrp.Position - myHrp.Position).Magnitude or 0
				local txt = string.format("%s | %.0f HP | %.0fm", plr.DisplayName, hum.Health, dist)
				local gui = State.PlayerESPGuis[plr.UserId]
				if not gui or not gui.Parent then
					gui = createBillboardESP(hrp, txt, Color3.fromRGB(255, 110, 110))
					State.PlayerESPGuis[plr.UserId] = gui
				else
					gui.Adornee = hrp
					local lbl = gui:FindFirstChild("Label")
					if lbl then lbl.Text = txt end
				end
			elseif State.PlayerESPGuis[plr.UserId] then
				pcall(function() State.PlayerESPGuis[plr.UserId]:Destroy() end)
				State.PlayerESPGuis[plr.UserId] = nil
			end
		end
	end
end

-- ==================== АВТО-ФАРМ И АВТО-ХАКИ ====================
local function equipBestWeapon()
	local char = LocalPlayer.Character
	if not char then return nil end
	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped then return equipped end

	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, tool in ipairs(backpack:GetChildren()) do
			if tool:IsA("Tool") and tool.ToolTip ~= "Blox Fruit" then
				tool.Parent = char
				return tool
			end
		end
	end
	return nil
end

local function findNearestEnemy(maxRange)
	local _, hrp = getCharacterParts()
	if not hrp then return nil, math.huge end

	local enemiesFolder = Workspace:FindFirstChild("Enemies")
	if not enemiesFolder then return nil, math.huge end

	local bestModel, bestDist = nil, maxRange or 250
	for _, mob in ipairs(enemiesFolder:GetChildren()) do
		if mob:IsA("Model") then
			local mHrp = mob:FindFirstChild("HumanoidRootPart")
			local mHum = mob:FindFirstChildOfClass("Humanoid")
			if mHrp and mHum and mHum.Health > 0 then
				local d = (mHrp.Position - hrp.Position).Magnitude
				if d < bestDist then
					bestDist = d
					bestModel = mob
				end
			end
		end
	end
	return bestModel, bestDist
end

task.spawn(function()
	while true do
		task.wait(0.35)
		local char, hrp, hum = getCharacterParts()
		if char and hrp and hum and hum.Health > 0 then
			if Config.AutoHaki and not char:FindFirstChild("HasBuso") then
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local commF = remotes and remotes:FindFirstChild("CommF_")
				if commF then
					pcall(function() commF:InvokeServer("Buso") end)
				end
			end

			if Config.AutoFarmNearest and not State.FlyingToFruit then
				local mob, dist = findNearestEnemy(350)
				if mob then
					local mHrp = mob:FindFirstChild("HumanoidRootPart")
					local tool = equipBestWeapon()
					if mHrp then
						if dist > 10 then
							flyToPosition(mHrp.Position + Vector3.new(0, 8, 0))
						end
						if Config.FastAttack and tool and dist <= 18 then
							pcall(function() tool:Activate() end)
						end
					end
				end
			end
		end
	end
end)

-- ==================== ИНТЕРФЕЙС ====================
local function createMainUI()
	local pGui = LocalPlayer:WaitForChild("PlayerGui")
	local old = pGui:FindFirstChild("BananaSolaraHub")
	if old then old:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "BananaSolaraHub"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = pGui

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 320, 0, 420)
	main.Position = UDim2.new(0, 20, 0.5, -210)
	main.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
	main.BorderSizePixel = 0
	main.Active = true
	main.Draggable = true
	main.Parent = screenGui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -16, 0, 28)
	title.Position = UDim2.new(0, 8, 0, 6)
	title.BackgroundTransparency = 1
	title.Text = "Banana Hub (Solara) | Fruits & ESP"
	title.TextColor3 = Color3.fromRGB(255, 220, 90)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = main

	local fruitStatus = Instance.new("TextLabel")
	fruitStatus.Size = UDim2.new(1, -16, 0, 20)
	fruitStatus.Position = UDim2.new(0, 8, 0, 34)
	fruitStatus.BackgroundTransparency = 1
	fruitStatus.Text = "Авто-поиск фруктов..."
	fruitStatus.TextColor3 = Color3.fromRGB(180, 190, 205)
	fruitStatus.Font = Enum.Font.Gotham
	fruitStatus.TextSize = 12
	fruitStatus.TextXAlignment = Enum.TextXAlignment.Left
	fruitStatus.Parent = main

	local distLabel = Instance.new("TextLabel")
	distLabel.Size = UDim2.new(1, -16, 0, 20)
	distLabel.Position = UDim2.new(0, 8, 0, 54)
	distLabel.BackgroundTransparency = 1
	distLabel.Text = "Дистанция: —"
	distLabel.TextColor3 = Color3.fromRGB(120, 220, 170)
	distLabel.Font = Enum.Font.GothamSemibold
	distLabel.TextSize = 12
	distLabel.TextXAlignment = Enum.TextXAlignment.Left
	distLabel.Parent = main

	local flyBtn = Instance.new("TextButton")
	flyBtn.Size = UDim2.new(0.49, -10, 0, 28)
	flyBtn.Position = UDim2.new(0, 8, 0, 80)
	flyBtn.BackgroundColor3 = Color3.fromRGB(46, 139, 87)
	flyBtn.Text = "Лететь к фрукту"
	flyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	flyBtn.Font = Enum.Font.GothamSemibold
	flyBtn.TextSize = 12
	flyBtn.Parent = main
	Instance.new("UICorner", flyBtn).CornerRadius = UDim.new(0, 6)

	local stopBtn = Instance.new("TextButton")
	stopBtn.Size = UDim2.new(0.49, -10, 0, 28)
	stopBtn.Position = UDim2.new(0.51, 2, 0, 80)
	stopBtn.BackgroundColor3 = Color3.fromRGB(155, 52, 52)
	stopBtn.Text = "Стоп полёт"
	stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	stopBtn.Font = Enum.Font.GothamSemibold
	stopBtn.TextSize = 12
	stopBtn.Parent = main
	Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)

	-- Переключатели остальных функций
	local togglesFrame = Instance.new("Frame")
	togglesFrame.Size = UDim2.new(1, -16, 0, 74)
	togglesFrame.Position = UDim2.new(0, 8, 0, 114)
	togglesFrame.BackgroundTransparency = 1
	togglesFrame.Parent = main

	local toggleGrid = Instance.new("UIGridLayout")
	toggleGrid.CellSize = UDim2.new(0.49, -2, 0, 32)
	toggleGrid.CellPadding = UDim2.new(0.02, 0, 0, 6)
	toggleGrid.Parent = togglesFrame

	local function makeToggle(labelText, keyName)
		local btn = Instance.new("TextButton")
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 11
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = togglesFrame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		local function refreshVisual()
			local active = Config[keyName]
			btn.BackgroundColor3 = active and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
			btn.Text = string.format("%s: %s", labelText, active and "ON" or "OFF")
		end
		refreshVisual()

		btn.MouseButton1Click:Connect(function()
			Config[keyName] = not Config[keyName]
			refreshVisual()
			if keyName == "FruitESP" then syncFruitESP() end
			if keyName == "PlayerESP" then syncPlayerESP() end
		end)
	end

	makeToggle("Fruit ESP", "FruitESP")
	makeToggle("Player ESP", "PlayerESP")
	makeToggle("Auto Farm", "AutoFarmNearest")
	makeToggle("Auto Haki", "AutoHaki")

	-- Список доступных фруктов
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -16, 1, -200)
	scroll.Position = UDim2.new(0, 8, 0, 194)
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
			fruitStatus.Text = "Фруктов на карте нет (авто-проверка)"
			scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
			return
		end

		fruitStatus.Text = string.format("Фруктов: %d | Выбор: %s", #State.SortedFruitNames, State.SelectedFruit or "нет")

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

	-- Постоянный лёгкий цикл: авто-обновление наличия фруктов и замер дистанции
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
			syncPlayerESP()
		end
	end)

	scanFruitsNow()
	refreshFruitButtons()
end

createMainUI()
