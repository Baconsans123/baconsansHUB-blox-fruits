-- Полный скрипт: безопасный полёт (Raycast + BodyVelocity + Noclip), защита UI от nil и меню с вкладками



local Players = game:GetService("Players")

local TweenService = game:GetService("TweenService")

local RunService = game:GetService("RunService")

local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HttpService = game:GetService("HttpService")

local Workspace = game:GetService("Workspace")



local LocalPlayer = Players.LocalPlayer

local safeCloneRef = (typeof(cloneref) == "function") and cloneref or function(obj) return obj end



local SHOP_FRUITS = {

	"Rocket-Rocket",

	"Spin-Spin",

	"Blade-Blade",

	"Spring-Spring",

	"Bomb-Bomb",

	"Smoke-Smoke",

	"Spike-Spike",

	"Flame-Flame",

	"Ice-Ice",

	"Sand-Sand",

	"Dark-Dark",

	"Eagle-Eagle",

	"Diamond-Diamond",

	"Light-Light",

	"Rubber-Rubber",

	"Ghost-Ghost",

	"Magma-Magma",

	"Quake-Quake",

	"Buddha-Buddha",

	"Love-Love",

	"Creation-Creation",

	"Spider-Spider",

	"Sound-Sound",

	"Phoenix-Phoenix",

	"Portal-Portal",

	"Lightning-Lightning",

	"Pain-Pain",

	"Blizzard-Blizzard",

	"Gravity-Gravity",

	"Mammoth-Mammoth",

	"T-Rex-T-Rex",

	"Dough-Dough",

	"Shadow-Shadow",

	"Venom-Venom",

	"Control-Control",

	"Gas-Gas",

	"Spirit-Spirit",

	"Tiger-Tiger",

	"Yeti-Yeti",

	"Kitsune-Kitsune"

}



local Config = {

	TweenSpeed = 280,

	AttackDelay = 0.14,

	AttackRange = 65,

	NoCameraShake = true,

	FruitESP = true,

	GearESP = true,

	LocationESP = true,

	DealerESP = true,

	AutoCollectFruit = true,

	AutoNearestFruit = false,

	AutoStoreFruit = true,

	FastAttack = false,

	AutoBuso = false,

	AutoFactory = false,

	FactoryWeaponType = "Melee",

	SelectedFightingStyle = "Auto",

	SelectedShopFruit = SHOP_FRUITS[1]

}



local CONFIG_FILE = "FruitCombat_Config.json"

local SAVABLE_KEYS = {

	"TweenSpeed",

	"AttackDelay",

	"AttackRange",

	"NoCameraShake",

	"FruitESP",

	"GearESP",

	"LocationESP",

	"DealerESP",

	"AutoCollectFruit",

	"AutoNearestFruit",

	"AutoStoreFruit",

	"FastAttack",

	"AutoBuso",

	"AutoFactory",

	"FactoryWeaponType",

	"SelectedFightingStyle",

	"SelectedShopFruit"

}



local function safeCall(fn, ...)

	if type(fn) ~= "function" then return false, nil end

	return pcall(fn, ...)

end



local function saveConfig()

	if typeof(writefile) ~= "function" then return end

	local payload = {}

	for _, k in ipairs(SAVABLE_KEYS) do

		payload[k] = Config[k]

	end

	safeCall(writefile, CONFIG_FILE, HttpService:JSONEncode(payload))

end



local function loadConfig()

	if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then return end

	if not isfile(CONFIG_FILE) then return end

	local ok, raw = pcall(readfile, CONFIG_FILE)

	if not ok or type(raw) ~= "string" then return end

	local decOk, data = pcall(HttpService.JSONDecode, HttpService, raw)

	if not decOk or type(data) ~= "table" then return end

	for _, k in ipairs(SAVABLE_KEYS) do

		if data[k] ~= nil then

			Config[k] = data[k]

		end

	end

end



loadConfig()



local State = {

	CurrentTween = nil,

	LastTweenGoal = nil,

	NoclipConn = nil,

	FlightToken = 0,

	FlyingToFruit = false,

	FlyingToFactory = false,

	FlyingToIsland = false,

	CachedCollidableParts = {},

	FruitESPAnchors = {},

	ESPFolder = nil,

	HeaderLabel = nil,

	MainGui = nil,

	MainFrame = nil

}



local CurrentSeaKey = "Sea 1"

local CurrentSeaInfo = { name = "First Sea", islands = {} }



local function detectCurrentSea()

	local placeId = game.PlaceId

	if placeId == 2753915549 then

		return "Sea 1", { name = "First Sea", islands = {} }

	elseif placeId == 4442272183 then

		return "Sea 2", { name = "Second Sea", islands = {} }

	elseif placeId == 7449423635 then

		return "Sea 3", { name = "Third Sea", islands = {} }

	end

	return "Sea 1", { name = "Custom / Unknown Sea", islands = {} }

end



CurrentSeaKey, CurrentSeaInfo = detectCurrentSea()



local function getCharacterParts()

	local char = LocalPlayer.Character

	if not char then return nil, nil, nil end

	local hrp = char:FindFirstChild("HumanoidRootPart")

	local hum = char:FindFirstChildOfClass("Humanoid")

	return char, hrp, hum

end



local function rebuildCollidableCache(char)

	table.clear(State.CachedCollidableParts)

	local targetChar = char or LocalPlayer.Character

	if not targetChar then return end

	for _, part in ipairs(targetChar:GetDescendants()) do

		if part:IsA("BasePart") then

			table.insert(State.CachedCollidableParts, part)

		end

	end

end



LocalPlayer.CharacterAdded:Connect(function(char)

	task.wait(0.25)

	rebuildCollidableCache(char)

end)



if LocalPlayer.Character then

	rebuildCollidableCache(LocalPlayer.Character)

end



-- ==================== БЕЗОПАСНЫЙ ПОЛЁТ БЕЗ ЗАСТРЕВАНИЯ В СКАЛАХ ====================

local FlightBodyVel = nil

local FlightBodyGyro = nil



local function clearFlightForces()

	if FlightBodyVel then

		safeCall(function() FlightBodyVel:Destroy() end)

		FlightBodyVel = nil

	end

	if FlightBodyGyro then

		safeCall(function() FlightBodyGyro:Destroy() end)

		FlightBodyGyro = nil

	end

end



local function ensureFlightForces(hrp)

	if not hrp or not hrp.Parent then return end

	if not FlightBodyVel or not FlightBodyVel.Parent then

		local bv = Instance.new("BodyVelocity")

		bv.Name = "FlightHoverVelocity"

		bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)

		bv.Velocity = Vector3.zero

		bv.Parent = hrp

		FlightBodyVel = bv

	else

		FlightBodyVel.Parent = hrp

		FlightBodyVel.MaxForce = Vector3.new(1e5, 1e5, 1e5)

		FlightBodyVel.Velocity = Vector3.zero

	end

end



local function setNoclip(enabled)

	if State.NoclipConn then

		safeCall(function() State.NoclipConn:Disconnect() end)

		State.NoclipConn = nil

	end

	if enabled then

		local _, hrp = getCharacterParts()

		if hrp then

			ensureFlightForces(hrp)

		end

		State.NoclipConn = RunService.Stepped:Connect(function()

			local char, root, hum = getCharacterParts()

			if not char or not root or not hum then return end

			hum:ChangeState(Enum.HumanoidStateType.Physics)

			if FlightBodyVel and FlightBodyVel.Parent == root then

				FlightBodyVel.Velocity = Vector3.zero

			end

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

	else

		clearFlightForces()

		local _, _, hum = getCharacterParts()

		if hum and hum.Health > 0 then

			safeCall(function()

				hum:ChangeState(Enum.HumanoidStateType.GettingUp)

			end)

		end

	end

end



local function cancelActiveTweenOnly()

	if State.CurrentTween then

		safeCall(function() State.CurrentTween:Cancel() end)

		safeCall(function() State.CurrentTween:Destroy() end)

		State.CurrentTween = nil

	end

	State.LastTweenGoal = nil

end



local function stopFlight()

	State.FlightToken += 1

	State.FlyingToFruit = false

	State.FlyingToFactory = false

	State.FlyingToIsland = false

	cancelActiveTweenOnly()

	setNoclip(false)

end



local function getSafeAboveGroundPos(pos, minClearance)

	local clearance = minClearance or 6

	local rayOrigin = pos + Vector3.new(0, 60, 0)

	local rayDir = Vector3.new(0, -140, 0)



	local params = RaycastParams.new()

	params.FilterType = Enum.RaycastFilterType.Exclude

	local ignoreList = {}

	if LocalPlayer.Character then

		table.insert(ignoreList, LocalPlayer.Character)

	end

	for _, anchor in pairs(State.FruitESPAnchors) do

		if anchor and anchor.Parent then

			table.insert(ignoreList, anchor)

		end

	end

	params.FilterDescendantsInstances = ignoreList



	local hit = Workspace:Raycast(rayOrigin, rayDir, params)

	if hit and hit.Position then

		local safeY = math.max(pos.Y, hit.Position.Y + clearance)

		return Vector3.new(pos.X, safeY, pos.Z)

	end

	return pos

end



local function flyToPosition(targetPos, offsetVec, forceRestart, onDone)

	local _, hrp, hum = getCharacterParts()

	if not hrp or not hum then return end



	local rawGoal = targetPos + (offsetVec or Vector3.new(0, 4, 0))

	local goalPos = getSafeAboveGroundPos(rawGoal, 5)



	if not forceRestart and State.CurrentTween and State.LastTweenGoal then

		if (goalPos - State.LastTweenGoal).Magnitude < 3.0 then

			return

		end

	end



	cancelActiveTweenOnly()

	setNoclip(true)

	State.LastTweenGoal = goalPos



	local dist = (goalPos - hrp.Position).Magnitude

	local speed = math.max(tonumber(Config.TweenSpeed) or 280, 50)

	local duration = math.clamp(dist / speed, 0.08, 45)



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

		safeCall(function() tween:Destroy() end)

		if playbackState == Enum.PlaybackState.Completed and onDone then

			onDone()

		end

	end)

	tween:Play()

end



local function flyToIsland(island, onArrived)

	if not island or not island.pos then return false end

	local _, hrp, hum = getCharacterParts()

	if not hrp or not hum then return false end



	State.FlightToken += 1

	local token = State.FlightToken

	State.FlyingToFruit = false

	State.FlyingToFactory = false

	State.FlyingToIsland = true



	local safeIslandPos = getSafeAboveGroundPos(island.pos + Vector3.new(0, 14, 0), 10)

	flyToPosition(safeIslandPos, Vector3.zero, true, function()

		if State.FlightToken ~= token then return end

		State.FlyingToIsland = false

		setNoclip(false)

		if onArrived then

			onArrived()

		end

	end)

	return true

end



-- ==================== ЗАЩИТА ЗАГОЛОВКА UI И ИНТЕРФЕЙС ====================

local function getServerUptime()

	local dt = Workspace.DistributedGameTime

	local total = (typeof(dt) == "number" and dt == dt) and math.max(0, math.floor(dt)) or 0

	local h = math.floor(total / 3600)

	local m = math.floor((total % 3600) / 60)

	local s = total % 60

	return string.format("%02d:%02d:%02d", h, m, s)

end



local function buildHeaderText()

	if not CurrentSeaKey or not CurrentSeaInfo then

		CurrentSeaKey, CurrentSeaInfo = detectCurrentSea()

	end

	local seaStr = tostring(CurrentSeaKey or "Sea 1")

	local upStr = tostring(getServerUptime() or "00:00:00")

	return string.format("Fruits & Combat | %s | Сервер: %s", seaStr, upStr)

end



local function createTabbedUI()

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")

	local existing = playerGui:FindFirstChild("BaconSansHubUI")

	if existing then

		existing:Destroy()

	end



	local screenGui = Instance.new("ScreenGui")

	screenGui.Name = "BaconSansHubUI"

	screenGui.ResetOnSpawn = false

	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	screenGui.Parent = safeCloneRef(playerGui)

	State.MainGui = screenGui



	local mainFrame = Instance.new("Frame")

	mainFrame.Name = "MainFrame"

	mainFrame.Size = UDim2.fromOffset(480, 320)

	mainFrame.Position = UDim2.new(0.5, -240, 0.5, -160)

	mainFrame.BackgroundColor3 = Color3.fromRGB(22, 24, 29)

	mainFrame.BorderSizePixel = 0

	mainFrame.Active = true

	mainFrame.Draggable = true

	mainFrame.Parent = screenGui

	State.MainFrame = mainFrame



	local corner = Instance.new("UICorner")

	corner.CornerRadius = UDim.new(0, 10)

	corner.Parent = mainFrame



	local header = Instance.new("TextLabel")

	header.Name = "HeaderLabel"

	header.Size = UDim2.new(1, -44, 0, 34)

	header.Position = UDim2.fromOffset(12, 4)

	header.BackgroundTransparency = 1

	header.TextColor3 = Color3.fromRGB(235, 240, 248)

	header.TextXAlignment = Enum.TextXAlignment.Left

	header.Font = Enum.Font.GothamBold

	header.TextSize = 13

	header.Text = buildHeaderText()

	header.Parent = mainFrame

	State.HeaderLabel = header



	local closeBtn = Instance.new("TextButton")

	closeBtn.Name = "CloseButton"

	closeBtn.Size = UDim2.fromOffset(26, 26)

	closeBtn.Position = UDim2.new(1, -34, 0, 8)

	closeBtn.BackgroundColor3 = Color3.fromRGB(42, 46, 55)

	closeBtn.TextColor3 = Color3.fromRGB(240, 240, 240)

	closeBtn.Font = Enum.Font.GothamBold

	closeBtn.TextSize = 14

	closeBtn.Text = "X"

	closeBtn.Parent = mainFrame



	local closeCorner = Instance.new("UICorner")

	closeCorner.CornerRadius = UDim.new(0, 6)

	closeCorner.Parent = closeBtn



	closeBtn.MouseButton1Click:Connect(function()

		mainFrame.Visible = not mainFrame.Visible

	end)



	local tabBar = Instance.new("Frame")

	tabBar.Name = "TabBar"

	tabBar.Size = UDim2.new(1, -24, 0, 30)

	tabBar.Position = UDim2.fromOffset(12, 42)

	tabBar.BackgroundTransparency = 1

	tabBar.Parent = mainFrame



	local tabLayout = Instance.new("UIListLayout")

	tabLayout.FillDirection = Enum.FillDirection.Horizontal

	tabLayout.Padding = UDim.new(0, 8)

	tabLayout.Parent = tabBar



	local contentFrame = Instance.new("Frame")

	contentFrame.Name = "ContentFrame"

	contentFrame.Size = UDim2.new(1, -24, 1, -84)

	contentFrame.Position = UDim2.fromOffset(12, 78)

	contentFrame.BackgroundColor3 = Color3.fromRGB(29, 32, 39)

	contentFrame.BorderSizePixel = 0

	contentFrame.Parent = mainFrame



	local contentCorner = Instance.new("UICorner")

	contentCorner.CornerRadius = UDim.new(0, 8)

	contentCorner.Parent = contentFrame



	local pages = {}

	local function makePage(name)

		local page = Instance.new("ScrollingFrame")

		page.Name = name

		page.Size = UDim2.new(1, -16, 1, -16)

		page.Position = UDim2.fromOffset(8, 8)

		page.BackgroundTransparency = 1

		page.ScrollBarThickness = 4

		page.CanvasSize = UDim2.fromOffset(0, 0)

		page.AutomaticCanvasSize = Enum.AutomaticSize.Y

		page.Visible = false

		page.Parent = contentFrame



		local layout = Instance.new("UIListLayout")

		layout.Padding = UDim.new(0, 8)

		layout.Parent = page

		pages[name] = page

		return page

	end



	local flightPage = makePage("Flight")

	local espPage = makePage("ESP")

	local configPage = makePage("Config")

	flightPage.Visible = true



	local function addToggle(parent, labelText, configKey)

		local btn = Instance.new("TextButton")

		btn.Size = UDim2.new(1, -8, 0, 34)

		btn.BackgroundColor3 = Color3.fromRGB(38, 42, 51)

		btn.TextColor3 = Color3.fromRGB(235, 238, 244)

		btn.Font = Enum.Font.GothamMedium

		btn.TextSize = 13

		btn.Parent = parent



		local c = Instance.new("UICorner")

		c.CornerRadius = UDim.new(0, 6)

		c.Parent = btn



		local function refreshText()

			btn.Text = string.format("%s: %s", tostring(labelText), Config[configKey] and "ON" or "OFF")

		end

		refreshText()



		btn.MouseButton1Click:Connect(function()

			Config[configKey] = not Config[configKey]

			refreshText()

			saveConfig()

		end)

	end



	local stopBtn = Instance.new("TextButton")

	stopBtn.Size = UDim2.new(1, -8, 0, 34)

	stopBtn.BackgroundColor3 = Color3.fromRGB(145, 48, 54)

	stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

	stopBtn.Font = Enum.Font.GothamBold

	stopBtn.TextSize = 13

	stopBtn.Text = "Остановить полёт (Stop Flight)"

	stopBtn.Parent = flightPage



	local stopCorner = Instance.new("UICorner")

	stopCorner.CornerRadius = UDim.new(0, 6)

	stopCorner.Parent = stopBtn



	stopBtn.MouseButton1Click:Connect(function()

		stopFlight()

	end)



	addToggle(flightPage, "Авто-сбор фруктов", "AutoCollectFruit")

	addToggle(flightPage, "Авто-склад фруктов", "AutoStoreFruit")

	addToggle(flightPage, "Авто-фабрика", "AutoFactory")



	addToggle(espPage, "Fruit ESP", "FruitESP")

	addToggle(espPage, "Gear ESP", "GearESP")

	addToggle(espPage, "Location ESP", "LocationESP")

	addToggle(espPage, "Dealer ESP", "DealerESP")



	local saveBtn = Instance.new("TextButton")

	saveBtn.Size = UDim2.new(1, -8, 0, 34)

	saveBtn.BackgroundColor3 = Color3.fromRGB(48, 118, 76)

	saveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

	saveBtn.Font = Enum.Font.GothamBold

	saveBtn.TextSize = 13

	saveBtn.Text = "Сохранить конфиг"

	saveBtn.Parent = configPage



	local saveCorner = Instance.new("UICorner")

	saveCorner.CornerRadius = UDim.new(0, 6)

	saveCorner.Parent = saveBtn



	saveBtn.MouseButton1Click:Connect(function()

		saveConfig()

	end)



	local function createTabButton(title, pageName)

		local tabBtn = Instance.new("TextButton")

		tabBtn.Size = UDim2.fromOffset(100, 28)

		tabBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)

		tabBtn.TextColor3 = Color3.fromRGB(220, 225, 235)

		tabBtn.Font = Enum.Font.GothamBold

		tabBtn.TextSize = 12

		tabBtn.Text = title

		tabBtn.Parent = tabBar



		local tc = Instance.new("UICorner")

		tc.CornerRadius = UDim.new(0, 6)

		tc.Parent = tabBtn



		tabBtn.MouseButton1Click:Connect(function()

			for name, page in pairs(pages) do

				page.Visible = (name == pageName)

			end

		end)

	end



	createTabButton("Полёт", "Flight")

	createTabButton("ESP", "ESP")

	createTabButton("Конфиг", "Config")

end



createTabbedUI()



local lastHeaderUpdate = 0

RunService.Heartbeat:Connect(function()

	local now = os.clock()

	if now - lastHeaderUpdate >= 1 then

		lastHeaderUpdate = now

		if State.HeaderLabel and State.HeaderLabel.Parent then

			State.HeaderLabel.Text = buildHeaderText()

		end

	end

end)



UserInputService.InputBegan:Connect(function(input, gameProcessed)

	if gameProcessed then return end

	if input.KeyCode == Enum.KeyCode.RightShift then

		if State.MainFrame then

			State.MainFrame.Visible = not State.MainFrame.Visible

		end

	end

end)
