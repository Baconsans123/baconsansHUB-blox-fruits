local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== НАСТРОЙКИ ====================
local Config = {
	TweenSpeed = 260,
	MinSpeed = 50,
	MaxSpeed = 600,
	FruitScanInterval = 3.0,
	DistanceUpdateInterval = 0.25,
	AttackInterval = 0.07,
	AttackRange = 30,
	BringRadius = 65,
	NoCameraShake = true,
	FruitESP = true,
	AutoCollectFruit = true,
	FastAttack = true,
	BringMobs = true,
	AutoBuso = true,
}

-- ==================== СОСТОЯНИЕ И КЭШ ====================
local State = {
	SelectedFruit = nil,
	FlyingToFruit = false,
	CurrentTween = nil,
	LastTweenTarget = nil,
	NoclipConn = nil,
	CachedCollidableParts = {},
	ActiveFruits = {}, -- [canonicalName] = { instance = Instance, part = BasePart, lastDist = number }
	SortedFruitNames = {},
	LastScanTime = 0,
	PendingRescanAt = nil,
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

local function rebuildCollidableCache(char)
	table.clear(State.CachedCollidableParts)
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			table.insert(State.CachedCollidableParts, part)
		end
	end
end

LocalPlayer.CharacterAdded:Connect(function(char)
	rebuildCollidableCache(char)
	char.DescendantAdded:Connect(function(desc)
		if desc:IsA("BasePart") then
			table.insert(State.CachedCollidableParts, desc)
		end
	end)
end)

if LocalPlayer.Character then
	rebuildCollidableCache(LocalPlayer.Character)
end

-- Приводим "Blade Fruit", "Blade-Fruit", "Blade [Fruit]" и "Blade" к единому имени "Blade"
local function canonicalFruitName(rawName)
	if typeof(rawName) ~= "string" then return "" end
	local s = rawName:gsub("^%s+", ""):gsub("%s+$", "")
	s = s:gsub("%s*%[?%-?%s*[Ff][Rr][Uu][Ii][Tt]%s*%]?%s*$", "")
	s = s:gsub("^%s*[Ff][Rr][Uu][Ii][Tt]%s*[%-:]?%s*", "")
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	return s
end

local function getTargetPart(obj)
	if not obj or not obj.Parent then return nil end
	if obj:IsA("Tool") then
		local handle = obj:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then return handle end
	end
	if obj:IsA("Model") then
		if obj.PrimaryPart then return obj.PrimaryPart end
		for _, child in ipairs(obj:GetChildren()) do
			if child:IsA("BasePart") then return child end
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

local function isInsidePlayer(obj)
	local ancestor = obj.Parent
	while ancestor and ancestor ~= Workspace do
		if ancestor:IsA("Backpack") or (ancestor:IsA("Model") and Players:GetPlayerFromCharacter(ancestor)) then
			return true
		end
		ancestor = ancestor.Parent
	end
	return false
end

local function isFruitInstance(obj)
	if not obj or not obj.Parent then return false end
	if isExcludedName(obj.Name) then return false end
	if isInsidePlayer(obj) then return false end

	if obj:IsA("Tool") then
		local hasMarker = obj.Name:find("Fruit", 1, true) ~= nil
			or obj:FindFirstChild("EatRemote") ~= nil
			or obj:FindFirstChild("Fruit") ~= nil
		return hasMarker and getTargetPart(obj) ~= nil
	end

	if obj:IsA("Model") and obj.Name:find("Fruit", 1, true) then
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
			for i = #State.CachedCollidableParts, 1, -1 do
				local part = State.CachedCollidableParts[i]
				if part and part.Parent then
					if part.CanCollide then
						part.CanCollide = false
					end
				else
					table.remove(State.CachedCollidableParts, i)
				end
			end
		end)
	end
end

local function stopFlight()
	State.FlyingToFruit = false
	State.LastTweenTarget = nil
	if State.CurrentTween then
		pcall(function() State.CurrentTween:Cancel() end)
		State.CurrentTween = nil
	end
	setNoclip(false)
end

local function flyToPosition(targetPos, forceRestart, onDone)
	local _, hrp, hum = getCharacterParts()
	if not hrp or not hum or hum.Health <= 0 then return end

	if not forceRestart and State.CurrentTween and State.LastTweenTarget then
		if (targetPos - State.LastTweenTarget).Magnitude < 4 then
			return
		end
	end

	if State.CurrentTween then
		pcall(function() State.CurrentTween:Cancel() end)
		State.CurrentTween = nil
	end

	setNoclip(true)
	local goalPos = targetPos + Vector3.new(0, 3, 0)
	State.LastTweenTarget = targetPos

	local dist = (goalPos - hrp.Position).Magnitude
	local duration = math.max(dist / math.max(Config.TweenSpeed, 50), 0.12)

	local tween = TweenService:Create(
		hrp,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ CFrame = CFrame.new(goalPos) }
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
	local prompt = obj:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		pcall(function()
			if fireproximityprompt then
				fireproximityprompt(prompt)
			else
				prompt:InputHoldBegin()
				task.delay(0.15, function()
					pcall(function() prompt:InputHoldEnd() end)
				end)
			end
		end)
	end
	local click = obj:FindFirstChildOfClass("ClickDetector")
	if click then
		pcall(function()
			if fireclickdetector then
				fireclickdetector(click)
			end
		end)
	end
end

-- ==================== СКАНИРОВАНИЕ ФРУКТОВ БЕЗ ДУБЛЕЙ ====================
local function registerFruit(obj, nextMap, hrpPos)
	if not isFruitInstance(obj) then return end
	local part = getTargetPart(obj)
	local cleanName = canonicalFruitName(obj.Name)
	if not part or cleanName == "" then return end

	local dist = hrpPos and (part.Position - hrpPos).Magnitude or 0
	local existing = nextMap[cleanName]
	if not existing or dist < existing.lastDist then
		nextMap[cleanName] = {
			instance = obj,
			part = part,
			lastDist = dist,
		}
	end
end

local function collectFromContainer(container, nextMap, hrpPos)
	if not container then return end
	for _, child in ipairs(container:GetChildren()) do
		registerFruit(child, nextMap, hrpPos)
		if child:IsA("Folder") or child:IsA("Model") then
			local lower = string.lower(child.Name)
			if lower:find("fruit", 1, true) or lower:find("drop", 1, true) or lower:find("spawn", 1, true) then
				for _, sub in ipairs(child:GetChildren()) do
					registerFruit(sub, nextMap, hrpPos)
				end
			end
		end
	end
end

local function scanFruitsNow()
	local _, hrp = getCharacterParts()
	local hrpPos = hrp and hrp.Position or nil

	local nextMap = {}
	local nextNames = {}

	collectFromContainer(Workspace, nextMap, hrpPos)

	for name in pairs(nextMap) do
		table.insert(nextNames, name)
	end
	table.sort(nextNames)

	State.ActiveFruits = nextMap
	State.SortedFruitNames = nextNames
	State.LastScanTime = os.clock()
	State.PendingRescanAt = nil

	if State.SelectedFruit and not State.ActiveFruits[State.SelectedFruit] then
		State.SelectedFruit = nil
		if State.FlyingToFruit then
			stopFlight()
		end
	end

	return nextMap, nextNames
end

local function scheduleRescan(delaySec)
	local targetTime = os.clock() + (delaySec or 0.35)
	if not State.PendingRescanAt or targetTime < State.PendingRescanAt then
		State.PendingRescanAt = targetTime
	end
end

Workspace.ChildAdded:Connect(function(child)
	if child and child.Name and (child.Name:find("Fruit", 1, true) or child:IsA("Folder")) then
		scheduleRescan(0.25)
	end
end)

Workspace.ChildRemoved:Connect(function(child)
	if child and child.Name and child.Name:find("Fruit", 1, true) then
		scheduleRescan(0.25)
	end
end)

-- ==================== ESP ТОЛЬКО НА ФРУКТЫ ====================
local function clearFruitESP()
	for key, gui in pairs(State.FruitESPGuis) do
		pcall(function() gui:Destroy() end)
		State.FruitESPGuis[key] = nil
	end
end

local function createFruitBillboard(adornee, text, pGui)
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
	bg.Parent = pGui
	lbl.Parent = bg
	return bg
end

local function syncFruitESP(pGui)
	if not Config.FruitESP then
		clearFruitESP()
		return
	end

	for name, gui in pairs(State.FruitESPGuis) do
		local info = State.ActiveFruits[name]
		if not info or not info.part or not info.part.Parent then
			pcall(function() gui:Destroy() end)
			State.FruitESPGuis[name] = nil
		end
	end

	for name, info in pairs(State.ActiveFruits) do
		if info.part and info.part.Parent then
			local txt = string.format("%s [%.0fm]", name, info.lastDist)
			local existing = State.FruitESPGuis[name]
			if not existing or not existing.Parent then
				State.FruitESPGuis[name] = createFruitBillboard(info.part, txt, pGui)
			else
				if existing.Adornee ~= info.part then
					existing.Adornee = info.part
				end
				local lbl = existing:FindFirstChild("Label")
				if lbl and lbl.Text ~= txt then
					lbl.Text = txt
				end
			end
		end
	end
end

-- ==================== КАМЕРА, БЫСТРАЯ АТАКА И ПРИТЯГИВАНИЕ ====================
local function stopCameraShake()
	if not Config.NoCameraShake then return end
	local utilFolder = ReplicatedStorage:FindFirstChild("Util")
	local shakerModule = utilFolder and utilFolder:FindFirstChild("CameraShaker")
	if shakerModule then
		pcall(function()
			local shaker = require(shakerModule)
			if shaker and typeof(shaker.Stop) == "function" then
				shaker:Stop()
			end
		end)
	end
end

local function findNetRemotes()
	local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
		or ReplicatedStorage:FindFirstChild("Net")
	local regAttack = remotesFolder and remotesFolder:FindFirstChild("RE/RegisterAttack", true)
		or ReplicatedStorage:FindFirstChild("RE/RegisterAttack", true)
	local regHit = remotesFolder and remotesFolder:FindFirstChild("RE/RegisterHit", true)
		or ReplicatedStorage:FindFirstChild("RE/RegisterHit", true)
	return regAttack, regHit
end

local function ensureWeapon(char)
	if not char then return nil end
	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped then return equipped end

	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if item:IsA("Tool") and item.ToolTip ~= "Blox Fruit" then
				item.Parent = char
				return item
			end
		end
	end
	return nil
end

local function ensureBuso(char)
	if not Config.AutoBuso or not char then return end
	if not char:FindFirstChild("HasBuso") then
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")
		if commF then
			pcall(function()
				commF:InvokeServer("Buso")
			end)
		end
	end
end

local function collectHitParts(hrp, maxRange)
	local targets = {}
	local containers = {
		Workspace:FindFirstChild("Enemies"),
		Workspace:FindFirstChild("Characters"),
	}

	for _, container in ipairs(containers) do
		if container then
			for _, model in ipairs(container:GetChildren()) do
				if model:IsA("Model") and model ~= LocalPlayer.Character then
					local mHrp = model:FindFirstChild("HumanoidRootPart")
					local mHum = model:FindFirstChildOfClass("Humanoid")
					local hitPart = model:FindFirstChild("UpperTorso")
						or model:FindFirstChild("Torso")
						or mHrp

					if mHrp and hitPart and mHum and mHum.Health > 0 then
						if (mHrp.Position - hrp.Position).Magnitude <= maxRange then
							table.insert(targets, { model, hitPart })
						end
					end
				end
			end
		end
	end

	return targets
end

local function bringNearbyMobs(hrp)
	if not Config.BringMobs or not hrp then return end
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then return end

	local anchor = hrp.Position + hrp.CFrame.LookVector * 5
	for _, mob in ipairs(enemies:GetChildren()) do
		if mob:IsA("Model") then
			local mHrp = mob:FindFirstChild("HumanoidRootPart")
			local mHum = mob:FindFirstChildOfClass("Humanoid")
			if mHrp and mHum and mHum.Health > 0 then
				if (mHrp.Position - hrp.Position).Magnitude <= Config.BringRadius then
					pcall(function()
						mHrp.CFrame = CFrame.new(anchor)
						mHrp.CanCollide = false
					end)
				end
			end
		end
	end
end

local function executeFastAttackCycle()
	local char, hrp, hum = getCharacterParts()
	if not char or not hrp or not hum or hum.Health <= 0 then return end

	ensureBuso(char)
	bringNearbyMobs(hrp)

	if not Config.FastAttack then return end
	local tool = ensureWeapon(char)
	if not tool then return end

	local targets = collectHitParts(hrp, Config.AttackRange)
	if #targets == 0 then return end

	local rate = (typeof(t54) == "table" and tonumber(t54.Rate)) or 0
	local regAttack, regHit = findNetRemotes()
	if regAttack and regHit and regAttack:IsA("RemoteEvent") and regHit:IsA("RemoteEvent") then
		pcall(function()
			regAttack:FireServer(rate)
			regHit:FireServer(targets[1][2], targets)
		end)
	end

	pcall(function()
		tool:Activate()
	end)
end

-- Аналог v1627: фоновый цикл Fast Attack + Heartbeat hook для CameraShaker и t55.Execute
do
	local function startCombatLoops()
		task.spawn(function()
			while true do
				local waitTime = (typeof(t54) == "table" and tonumber(t54.Rate) and tonumber(t54.Rate) > 0)
					and tonumber(t54.Rate)
					or Config.AttackInterval
				task.wait(waitTime)
				if Config.FastAttack or Config.BringMobs or Config.AutoBuso then
					pcall(executeFastAttackCycle)
				end
			end
		end)

		RunService.Heartbeat:Connect(function()
			if Config.FastAttack or Config.NoCameraShake then
				stopCameraShake()
			end
			if typeof(t55) == "table" and typeof(t55.Execute) == "function" then
				pcall(t55.Execute)
			end
		end)
	end

	startCombatLoops()
end

-- ==================== ПОЛНЫЙ ИНТЕРФЕЙС ====================
local function createFullUI()
	local pGui = LocalPlayer:WaitForChild("PlayerGui")
	local old = pGui:FindFirstChild("FruitFullMenu")
	if old then old:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FruitFullMenu"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = pGui

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 316, 0, 434)
	main.Position = UDim2.new(0, 20, 0.5, -217)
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
	title.Text = "Fruits Full | Меню, Полёт и Бой"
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

	-- Ползунок скорости полёта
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
	local lastAppliedSpeed = Config.TweenSpeed

	local function updateSpeedFromX(inputX)
		local absPos = track.AbsolutePosition.X
		local absSize = math.max(track.AbsoluteSize.X, 1)
		local ratio = math.clamp((inputX - absPos) / absSize, 0, 1)
		local newSpeed = math.floor(Config.MinSpeed + ratio * (Config.MaxSpeed - Config.MinSpeed) + 0.5)
		if newSpeed == lastAppliedSpeed then return end
		lastAppliedSpeed = newSpeed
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

	-- Кнопки полёта
	local flyBtn = Instance.new("TextButton")
	flyBtn.Size = UDim2.new(0.49, -10, 0, 28)
	flyBtn.Position = UDim2.new(0, 8, 0, 120)
	flyBtn.BackgroundColor3 = Color3.fromRGB(46, 139, 87)
	flyBtn.Text = "Лететь к фрукту"
	flyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	flyBtn.Font = Enum.Font.GothamSemibold
	flyBtn.TextSize = 12
	flyBtn.Parent = main
	Instance.new("UICorner", flyBtn).CornerRadius = UDim.new(0, 6)

	local stopBtn = Instance.new("TextButton")
	stopBtn.Size = UDim2.new(0.49, -10, 0, 28)
	stopBtn.Position = UDim2.new(0.51, 2, 0, 120)
	stopBtn.BackgroundColor3 = Color3.fromRGB(155, 52, 52)
	stopBtn.Text = "Стоп полёт"
	stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	stopBtn.Font = Enum.Font.GothamSemibold
	stopBtn.TextSize = 12
	stopBtn.Parent = main
	Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)

	-- Переключатели ESP и боя
	local togglesGridFrame = Instance.new("Frame")
	togglesGridFrame.Size = UDim2.new(1, -16, 0, 58)
	togglesGridFrame.Position = UDim2.new(0, 8, 0, 154)
	togglesGridFrame.BackgroundTransparency = 1
	togglesGridFrame.Parent = main

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.49, -2, 0, 26)
	grid.CellPadding = UDim2.new(0.02, 0, 0, 6)
	grid.Parent = togglesGridFrame

	local function makeToggle(labelText, keyName)
		local btn = Instance.new("TextButton")
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 11
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = togglesGridFrame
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
			if keyName == "FruitESP" then
				syncFruitESP(pGui)
			end
		end)
	end

	makeToggle("Fruit ESP", "FruitESP")
	makeToggle("Fast Attack", "FastAttack")
	makeToggle("Bring Mobs", "BringMobs")
	makeToggle("Auto Buso", "AutoBuso")

	-- Список фруктов без дублей
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -16, 1, -226)
	scroll.Position = UDim2.new(0, 8, 0, 218)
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

			flyToPosition(entry.part.Position, false, stepToFruit)
		end

		stepToFruit()
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()

		if State.PendingRescanAt and now >= State.PendingRescanAt then
			scanFruitsNow()
			refreshFruitButtons()
		elseif now - State.LastScanTime >= Config.FruitScanInterval then
			scanFruitsNow()
			refreshFruitButtons()
		end

		if now - State.LastDistTime >= Config.DistanceUpdateInterval then
			State.LastDistTime = now
			local _, hrp = getCharacterParts()
			if hrp then
				for name, info in pairs(State.ActiveFruits) do
					if info.part and info.part.Parent then
						local dist = (info.part.Position - hrp.Position).Magnitude
						info.lastDist = dist
						local btn = fruitButtons[name]
						if btn and btn.Parent then
							btn.Text = string.format("%s (%.0fm)", name, dist)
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

			syncFruitESP(pGui)
		end
	end)

	scanFruitsNow()
	refreshFruitButtons()
end

createFullUI()
