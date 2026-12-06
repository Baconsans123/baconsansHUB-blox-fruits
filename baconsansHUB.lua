local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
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
	"T-Rex-T-Rex",
	"Mammoth-Mammoth",
	"Dough-Dough",
	"Shadow-Shadow",
	"Venom-Venom",
	"Gas-Gas",
	"Control-Control",
	"Spirit-Spirit",
	"Leopard-Leopard",
	"Yeti-Yeti",
	"Kitsune-Kitsune",
	"Dragon-Dragon",
}

-- ==================== НАСТРОЙКИ ====================
local Config = {
	TweenSpeed = 280,
	MinSpeed = 50,
	MaxSpeed = 600,
	FruitScanInterval = 2.0,
	FactoryScanInterval = 1.5,
	StoreInterval = 2.5,
	DistanceUpdateInterval = 0.75,
	StockRefreshInterval = 60,
	AttackDelay = 0.12,
	MinAttackDelay = 0.08,
	MaxAttackDelay = 0.50,
	AttackRange = 55,
	MinAttackRange = 10,
	MaxAttackRange = 90,
	NoCameraShake = true,
	FruitESP = true,
	GearESP = false,
	LocationESP = false,
	DealerESP = false,
	AutoCollectFruit = true,
	AutoNearestFruit = true,
	AutoStoreFruit = true,
	FastAttack = true,
	AutoBuso = true,
	AutoFactory = false,
	FactoryWeaponType = "Melee",
	SelectedFightingStyle = "Auto",
	SelectedShopFruit = SHOP_FRUITS[1],
	AutoJoinPirates = true,
	AutoRejoinEnabled = true,
	RejoinAfterMinutes = 120,
	PreferredSeaAfterRejoin = "Sea2",
	PrivateServerAccessCode = "",
	AvoidPublicFallback = true,
	StayInSamePlaceOnly = true,
	RetryDelaySeconds = 25,
	ScriptLoaderUrl = "https://raw.githubusercontent.com/Baconsans123/baconsansHUB-blox-fruits/main/baconsansHUB.lua",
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
	"SelectedShopFruit",
	"AutoJoinPirates",
	"AutoRejoinEnabled",
	"RejoinAfterMinutes",
	"PreferredSeaAfterRejoin",
	"PrivateServerAccessCode",
	"AvoidPublicFallback",
	"StayInSamePlaceOnly",
	"RetryDelaySeconds",
	"ScriptLoaderUrl",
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
	safeCall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(payload))
	end)
end

local function loadConfig()
	if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then return end
	local okExists, exists = safeCall(isfile, CONFIG_FILE)
	if not okExists or not exists then return end

	local okRead, raw = safeCall(readfile, CONFIG_FILE)
	if not okRead or type(raw) ~= "string" then return end

	local okDecode, data = safeCall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not okDecode or type(data) ~= "table" then return end

	for _, k in ipairs(SAVABLE_KEYS) do
		if data[k] ~= nil then
			Config[k] = data[k]
		end
	end

	Config.TweenSpeed = math.clamp(tonumber(Config.TweenSpeed) or 280, Config.MinSpeed, Config.MaxSpeed)
	Config.AttackDelay = math.clamp(tonumber(Config.AttackDelay) or 0.05, Config.MinAttackDelay, Config.MaxAttackDelay)
	Config.AttackRange = math.clamp(tonumber(Config.AttackRange) or 55, Config.MinAttackRange, Config.MaxAttackRange)
	if Config.FactoryWeaponType ~= "Melee" and Config.FactoryWeaponType ~= "Fruit" and Config.FactoryWeaponType ~= "Sword" then
		Config.FactoryWeaponType = "Melee"
	end
	if type(Config.SelectedFightingStyle) ~= "string" or Config.SelectedFightingStyle == "" then
		Config.SelectedFightingStyle = "Auto"
	end
	if type(Config.SelectedShopFruit) ~= "string" or Config.SelectedShopFruit == "" then
		Config.SelectedShopFruit = SHOP_FRUITS[1]
	end
end

loadConfig()
getgenv().SelectFruit = Config.SelectedShopFruit

-- ==================== АВТОВЫБОР КОМАНДЫ (PIRATES) ====================
local function autoSelectPiratesTeam()
	if not Config.AutoJoinPirates then return end

	local function isPiratesTeam()
		local team = LocalPlayer.Team
		return team ~= nil and team.Name == "Pirates"
	end

	if isPiratesTeam() then return end

	local commF = nil
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		commF = remotes:FindFirstChild("CommF_")
	end

	for _ = 1, 25 do
		if not Config.AutoJoinPirates or isPiratesTeam() then
			break
		end

		if not commF then
			remotes = ReplicatedStorage:FindFirstChild("Remotes")
			commF = remotes and remotes:FindFirstChild("CommF_")
		end

		if commF then
			safeCall(function()
				commF:InvokeServer("SetTeam", "Pirates")
			end)
		end

		if isPiratesTeam() then break end

		-- На случай если экран выбора команды активен через UI кнопку
		local pGui = LocalPlayer:FindFirstChild("PlayerGui")
		if pGui then
			for _, desc in ipairs(pGui:GetDescendants()) do
				if (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc.Visible then
					local nLower = string.lower(desc.Name)
					local tLower = desc:IsA("TextButton") and string.lower(tostring(desc.Text)) or ""
					if nLower:find("pirate", 1, true) or tLower:find("pirate", 1, true) then
						safeCall(function()
							if typeof(firesignal) == "function" then
								firesignal(desc.MouseButton1Click)
								firesignal(desc.Activated)
							end
						end)
					end
				end
			end
		end

		task.wait(0.6)
	end
end

task.spawn(function()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	autoSelectPiratesTeam()
	task.wait(1.5)
	if type(travelToPreferredSeaIfNeeded) == "function" then
		travelToPreferredSeaIfNeeded()
	end
end)


-- ==================== СОСТОЯНИЕ И КЭШ ====================
local State = {
	SelectedFruit = nil,
	SelectedIsland = nil,
	FlyingToFruit = false,
	FlyingToFactory = false,
	FlyingToIsland = false,
	CurrentTween = nil,
	LastTweenGoal = nil,
	NoclipConn = nil,
	CachedCollidableParts = {},
	ActiveFruits = {},
	SortedFruitNames = {},
	FactoryTarget = nil,
	LastScanTime = 0,
	LastFactoryScanTime = 0,
	LastStoreTime = 0,
	LastDistTime = 0,
	LastStockTime = 0,
	LastWeaponEquipTime = 0,
	LastBusoTime = 0,
	LastShakeStopTime = 0,
	PendingRescanAt = nil,
	FruitESPGuis = {},
	FruitESPAnchors = {},
	FruitESPFallbackPos = {},
	FruitHighlights = {},
	GearESPGuis = {},
	GearHighlights = {},
	LocationESPGuis = {},
	DealerESPGuis = {},
	DealerHighlights = {},
	FactoryStatusText = "Фабрика: ожидание",
	StockText = "Загрузка стока...",
	ShopStatusText = "Выбран: " .. tostring(Config.SelectedShopFruit),
	FlightToken = 0,
	UIConns = {},
	HeartbeatConn = nil,
	FruitESPRenderConn = nil,
	ShakeConn = nil,
	IsStoringFruits = false,
	IsRefreshingStock = false,
	IsBuyingFruit = false,
	IsAttacking = false,
	SessionStartTime = os.clock(),
	IsRejoining = false,
	NetCache = {
		regAttack = nil,
		regHit = nil,
		hiddenRemote = nil,
		seedRemote = nil,
		lastResolveTime = 0,
		cachedSeed = nil,
		lastSeedTime = 0,
	},
}

local FACTORY_FALLBACK_POS = Vector3.new(425, 210, -430)

local function disconnectList(list)
	for i = #list, 1, -1 do
		local conn = list[i]
		safeCall(function()
			if conn then conn:Disconnect() end
		end)
		list[i] = nil
	end
end

local function clearUIConns()
	disconnectList(State.UIConns)
end

-- ==================== АПТАЙМ СЕРВЕРА И ХЕЛПЕРЫ ====================
local function getServerNow()
	local ok, t = safeCall(function()
		return Workspace:GetServerTimeNow()
	end)
	if ok and typeof(t) == "number" and t > 0 then
		return t
	end
	return os.clock()
end

local function getServerUptime()
	local total = math.max(0, math.floor(Workspace.DistributedGameTime))
	local h = math.floor(total / 3600)
	local m = math.floor((total % 3600) / 60)
	local s = total % 60
	return string.format("%02d:%02d:%02d", h, m, s)
end

local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char or not char.Parent then return nil, nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
		return nil, nil, nil
	end
	return char, hrp, hum
end

local function getAnchorPos(char)
	if not char or not char.Parent then return nil end
	local head = char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

local function formatMeters(studs)
	local d = tonumber(studs) or 0
	if d >= 1000 then
		return string.format("%.1f", d)
	end
	return tostring(math.floor(d + 0.5))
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
			if hum:GetState() ~= Enum.HumanoidStateType.Physics then
				hum:ChangeState(Enum.HumanoidStateType.Physics)
			end
			if FlightBodyVel and FlightBodyVel.Parent == root and FlightBodyVel.Velocity ~= Vector3.zero then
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

LocalPlayer.CharacterAdded:Connect(function(char)
	stopFlight()
	rebuildCollidableCache(char)
	char.DescendantAdded:Connect(function(desc)
		if desc:IsA("BasePart") and #State.CachedCollidableParts < 120 then
			table.insert(State.CachedCollidableParts, desc)
		end
	end)
end)

if LocalPlayer.Character then
	rebuildCollidableCache(LocalPlayer.Character)
end

local function getTargetPart(obj)
	if not obj or not obj.Parent then return nil end
	if obj:IsA("BasePart") then
		return obj
	end
	local directHandle = obj:FindFirstChild("Handle")
	if directHandle and directHandle:IsA("BasePart") then
		return directHandle
	end
	local deepHandle = obj:FindFirstChild("Handle", true)
	if deepHandle and deepHandle:IsA("BasePart") then
		return deepHandle
	end
	if obj:IsA("Model") and obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") then
		return obj.PrimaryPart
	end
	for _, child in ipairs(obj:GetChildren()) do
		if child:IsA("BasePart") then
			return child
		end
	end
	return nil
end

-- ==================== ПОИСК ФРУКТОВ В СТИЛЕ DEVESP ====================
local function hasFruitInteractiveOrToolSignals(obj)
	if not obj then return false end
	if obj:IsA("Tool") then return true end
	if obj:FindFirstChild("Handle", true) ~= nil then return true end
	if obj:FindFirstChild("EatRemote", true) ~= nil then return true end
	if obj:FindFirstChildOfClass("ClickDetector", true) ~= nil then return true end
	if obj:FindFirstChildOfClass("ProximityPrompt", true) ~= nil then return true end
	if obj:FindFirstChildOfClass("TouchTransmitter", true) ~= nil then return true end
	return false
end

local function isDevFruit(obj)
	if not obj or not obj.Parent then return false end
	if obj == LocalPlayer.Character or obj:FindFirstChildOfClass("Humanoid") then return false end
	if obj:IsA("BasePart") and string.find(obj.Name, "FruitESP_Anchor_", 1, true) then
		return false
	end
	if not (obj:IsA("Model") or obj:IsA("Tool") or obj:IsA("Folder") or obj:IsA("BasePart")) then
		return false
	end
	local rawName = tostring(obj.Name)
	local nameLower = string.lower(rawName)
	if not nameLower:find("fruit", 1, true) then return false end

	-- Отсекаем пустые служебные/нулевые объекты без Handle и без частей

	-- Исключаем декоративные/служебные контейнеры без физической части или Handle/интерактива
	if obj:IsA("Folder") and not hasFruitInteractiveOrToolSignals(obj) and not obj:FindFirstChildOfClass("BasePart", true) then
		return false
	end
	return true
end

local function getDevFruitPart(obj)
	if not obj or not obj.Parent then return nil end
	local handle = obj:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		return handle
	end
	return getTargetPart(obj)
end

local function scanDevFruitsNow()
	local _, hrp = getCharacterParts()
	local hrpPos = hrp and hrp.Position or nil

	local nextMap = {}
	local nextKeys = {}

	local debugIdCache = State.FruitDebugIdCache or {}
	State.FruitDebugIdCache = debugIdCache

	for _, obj in ipairs(Workspace:GetChildren()) do
		if isDevFruit(obj) then
			local key = debugIdCache[obj]
			if not key then
				key = tostring(obj:GetDebugId())
				debugIdCache[obj] = key
			end
			local prev = State.ActiveFruits[key]
			local part = getDevFruitPart(obj) or (prev and prev.part and prev.part.Parent and prev.part) or nil
			local pos = (part and part.Parent and part.Position) or State.FruitESPFallbackPos[key]
			if pos and pos.Magnitude > 5 then
				State.FruitESPFallbackPos[key] = pos
				local dist = hrpPos and (pos - hrpPos).Magnitude or (prev and prev.lastDist) or 0

				nextMap[key] = {
					key = key,
					name = obj.Name,
					instance = obj,
					part = part,
					lastDist = dist,
				}
				table.insert(nextKeys, key)
			end
		end
	end

	table.sort(nextKeys, function(a, b)
		return (nextMap[a] and nextMap[a].lastDist or 0) < (nextMap[b] and nextMap[b].lastDist or 0)
	end)

	State.ActiveFruits = nextMap
	State.SortedFruitNames = nextKeys
	State.LastScanTime = os.clock()
	State.PendingRescanAt = nil

	for oldKey in pairs(State.FruitESPFallbackPos) do
		if not nextMap[oldKey] then
			State.FruitESPFallbackPos[oldKey] = nil
		end
	end
	for cachedObj, cachedKey in pairs(debugIdCache) do
		if typeof(cachedObj) ~= "Instance" or not cachedObj.Parent or not nextMap[cachedKey] then
			debugIdCache[cachedObj] = nil
		end
	end

	if State.SelectedFruit and not State.ActiveFruits[State.SelectedFruit] then
		State.SelectedFruit = nil
		if State.FlyingToFruit and not Config.AutoNearestFruit then
			stopFlight()
		end
	end

	return nextMap, nextKeys
end

local function getNearestFruitEntry()
	local bestKey, bestInfo = nil, nil
	for key, info in pairs(State.ActiveFruits) do
		if info.instance and info.instance.Parent and isDevFruit(info.instance) then
			if not bestInfo or info.lastDist < bestInfo.lastDist then
				bestKey = key
				bestInfo = info
			end
		end
	end
	return bestKey, bestInfo
end

local function scheduleRescan(delaySec)
	local targetTime = os.clock() + (delaySec or 0.15)
	if not State.PendingRescanAt or targetTime < State.PendingRescanAt then
		State.PendingRescanAt = targetTime
	end
end

Workspace.ChildAdded:Connect(function(child)
	if child and isDevFruit(child) then
		scheduleRescan(0.05)
	end
end)

Workspace.ChildRemoved:Connect(function(child)
	if child and string.lower(tostring(child.Name)):find("fruit", 1, true) then
		scheduleRescan(0.1)
	end
end)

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

local function safeInteract(obj, part)
	if not obj then return end
	local prompt = obj:FindFirstChildOfClass("ProximityPrompt") or (part and part:FindFirstChildOfClass("ProximityPrompt"))
	if prompt then
		safeCall(function()
			if typeof(fireproximityprompt) == "function" then
				fireproximityprompt(prompt)
			else
				prompt:InputHoldBegin()
				task.delay(0.15, function()
					safeCall(function() prompt:InputHoldEnd() end)
				end)
			end
		end)
	end
	local click = obj:FindFirstChildOfClass("ClickDetector") or (part and part:FindFirstChildOfClass("ClickDetector"))
	if click then
		safeCall(function()
			if typeof(fireclickdetector) == "function" then
				fireclickdetector(click)
			end
		end)
	end
	local _, hrp = getCharacterParts()
	if hrp and part and part:IsA("BasePart") and typeof(firetouchinterest) == "function" then
		safeCall(function()
			firetouchinterest(hrp, part, 0)
			task.wait(0.05)
			firetouchinterest(hrp, part, 1)
		end)
	end
end

-- ==================== АВТОРАСПОЗНАВАНИЕ МОРЯ И ОСТРОВА ====================
local SEA_DATA = {
	Sea1 = {
		label = "Sea 1 (First Sea)",
		islands = {
			{ name = "Starter Island", pos = Vector3.new(1050, 16, 1545) },
			{ name = "Jungle", pos = Vector3.new(-1250, 12, 350) },
			{ name = "Pirate Village", pos = Vector3.new(-1140, 5, 3830) },
			{ name = "Desert", pos = Vector3.new(1095, 7, 4190) },
			{ name = "Frozen Village", pos = Vector3.new(1345, 87, -1325) },
			{ name = "Marine Fortress", pos = Vector3.new(-4505, 21, 4260) },
			{ name = "Skylands", pos = Vector3.new(-4895, 717, -2620) },
			{ name = "Prison", pos = Vector3.new(4855, 6, 735) },
			{ name = "Colosseum", pos = Vector3.new(-1428, 7, -3014) },
			{ name = "Magma Village", pos = Vector3.new(-5230, 9, 8505) },
			{ name = "Underwater City", pos = Vector3.new(61164, 12, 1567) },
			{ name = "Fountain City", pos = Vector3.new(5125, 4, 4050) },
		},
	},
	Sea2 = {
		label = "Sea 2 (Second Sea)",
		islands = {
			{ name = "Kingdom of Rose", pos = Vector3.new(-385, 73, 298) },
			{ name = "Cafe", pos = Vector3.new(-382, 73, 290) },
			{ name = "Green Zone", pos = Vector3.new(-2448, 73, -3210) },
			{ name = "Factory Core", pos = Vector3.new(425, 210, -430) },
			{ name = "Graveyard", pos = Vector3.new(-5415, 49, -720) },
			{ name = "Snow Mountain", pos = Vector3.new(750, 402, -5270) },
			{ name = "Hot and Cold", pos = Vector3.new(-5920, 16, -5025) },
			{ name = "Cursed Ship", pos = Vector3.new(923, 125, 32850) },
			{ name = "Ice Castle", pos = Vector3.new(5410, 29, -6200) },
			{ name = "Forgotten Island", pos = Vector3.new(-3032, 317, -10075) },
			{ name = "Dark Arena", pos = Vector3.new(3780, 14, -3498) },
		},
	},
	Sea3 = {
		label = "Sea 3 (Third Sea)",
		islands = {
			{ name = "Port Town", pos = Vector3.new(-290, 44, 5580) },
			{ name = "Hydra Island", pos = Vector3.new(5225, 604, 345) },
			{ name = "Great Tree", pos = Vector3.new(2280, 26, -6425) },
			{ name = "Floating Turtle", pos = Vector3.new(-13275, 332, -7625) },
			{ name = "Mansion", pos = Vector3.new(-12550, 337, -7425) },
			{ name = "Castle on the Sea", pos = Vector3.new(-5545, 314, -2965) },
			{ name = "Haunted Castle", pos = Vector3.new(-9515, 142, 5535) },
			{ name = "Sea of Treats", pos = Vector3.new(-2050, 38, -12370) },
			{ name = "Tiki Outpost", pos = Vector3.new(-16220, 10, 430) },
		},
	},
}

local function detectCurrentSea()
	local placeId = game.PlaceId
	if placeId == 2753915549 then
		return "Sea1", SEA_DATA.Sea1
	elseif placeId == 4442272183 then
		return "Sea2", SEA_DATA.Sea2
	elseif placeId == 7449423635 then
		return "Sea3", SEA_DATA.Sea3
	end

	local mapFolder = Workspace:FindFirstChild("Map")
	if mapFolder then
		if mapFolder:FindFirstChild("Turtle") or mapFolder:FindFirstChild("Castle") or mapFolder:FindFirstChild("Hydra") then
			return "Sea3", SEA_DATA.Sea3
		end
		if mapFolder:FindFirstChild("Dressrosa") or mapFolder:FindFirstChild("Factory") or mapFolder:FindFirstChild("Swan") then
			return "Sea2", SEA_DATA.Sea2
		end
	end

	local _, hrp = getCharacterParts()
	if hrp then
		local pos = hrp.Position
		if math.abs(pos.X) > 14000 or math.abs(pos.Z) > 14000 then
			return "Sea3", SEA_DATA.Sea3
		elseif pos.Z > 15000 then
			return "Sea2", SEA_DATA.Sea2
		end
	end

	return "Sea1", SEA_DATA.Sea1
end

local CurrentSeaKey, CurrentSeaInfo = detectCurrentSea()

local function getIslandList()
	local _, info = detectCurrentSea()
	local merged = {}
	local seen = {}

	local worldOrigin = Workspace:FindFirstChild("_WorldOrigin")
	local locFolder = worldOrigin and worldOrigin:FindFirstChild("Locations")
	if locFolder then
		for _, loc in ipairs(locFolder:GetChildren()) do
			if loc:IsA("BasePart") and loc.Name ~= "Sea" and loc.Name ~= "" and not seen[loc.Name] then
				seen[loc.Name] = true
				table.insert(merged, { name = loc.Name, pos = loc.Position })
			end
		end
	end

	for _, isl in ipairs(info.islands) do
		if not seen[isl.name] then
			seen[isl.name] = true
			table.insert(merged, isl)
		end
	end

	return merged
end

local function findIslandByName(name)
	for _, isl in ipairs(getIslandList()) do
		if isl.name == name then
			return isl
		end
	end
	return nil
end

local function flyToIsland(island, onArrived)
	if not island then return false end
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

-- ==================== АВТО-СКЛАД ФРУКТОВ (AUTO STORE) ====================
local function getCommF()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	return remotes and remotes:FindFirstChild("CommF_")
end

local function isPlayerFruitTool(item)
	if not item or not item:IsA("Tool") then return false end
	if item:FindFirstChild("EatRemote", true) ~= nil then
		return true
	end
	local tip = string.lower(tostring(item.ToolTip or ""))
	if tip:find("fruit", 1, true) then
		return true
	end
	if item:GetAttribute("OriginalName") ~= nil and string.lower(item.Name):find("fruit", 1, true) then
		return true
	end
	return false
end

local function getFruitStoreKey(item)
	local orig = item:GetAttribute("OriginalName")
	if typeof(orig) == "string" and orig ~= "" then
		return orig
	end
	local clean = tostring(item.Name):gsub("^%s+", ""):gsub("%s+$", "")
	if clean ~= "" and not string.lower(clean):find("fruit", 1, true) then
		return clean .. " Fruit"
	end
	return clean
end

local function storeOwnedFruitsNow()
	if not Config.AutoStoreFruit or State.IsStoringFruits then return end
	State.IsStoringFruits = true
	safeCall(function()
		local commF = getCommF()
		local backpack = LocalPlayer:FindFirstChild("Backpack")
		if not commF or not backpack then return end

		for _, item in ipairs(backpack:GetChildren()) do
			if not Config.AutoStoreFruit then break end
			if isPlayerFruitTool(item) and item.Parent == backpack then
				local storeKey = getFruitStoreKey(item)
				safeCall(function()
					commF:InvokeServer("StoreFruit", storeKey, item)
				end)
				task.wait(0.18)
			end
		end
	end)
	State.IsStoringFruits = false
end

-- ==================== СТОК И ПОКУПКА ФРУКТОВ (NORMAL & ADVANCE) ====================
local function formatCommaNumber(num)
	local s = tostring(num or 0)
	local k
	repeat
		s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until k == 0
	return s
end

local function extractShopFruitKey(shopValue)
	local s = tostring(shopValue or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local dashIdx = s:find("-", 1, true)
	if dashIdx and dashIdx > 1 then
		return s:sub(1, dashIdx - 1)
	end
	return s
end

local function setSelectedShopFruit(value)
	if type(value) ~= "string" or value == "" then return end
	Config.SelectedShopFruit = value
	getgenv().SelectFruit = value
	State.ShopStatusText = "Выбран: " .. value
	saveConfig()
end

local function fetchStockSection(headerTitle, isAdvanced)
	local out = headerTitle .. "\n"
	local commF = getCommF()
	if not commF then
		return out .. "- CommF_ not found.\n"
	end

	local ok, result = safeCall(function()
		if isAdvanced then
			return commF:InvokeServer("GetFruits", true)
		else
			return commF:InvokeServer("GetFruits")
		end
	end)

	if ok and type(result) == "table" then
		local found = false
		for _, item in pairs(result) do
			if type(item) == "table" and item.OnSale then
				found = true
				out ..= string.format("%s - $%s\n", tostring(item.Name), formatCommaNumber(item.Price))
			end
		end
		if not found then
			out ..= "- No fruit.\n"
		end
	else
		out ..= "- Error while retrieving data.\n"
	end

	return out
end

local function refreshFruitStockNow()
	if State.IsRefreshingStock then return State.StockText end
	State.IsRefreshingStock = true
	safeCall(function()
		local advText = fetchStockSection("Advance Fruit Stock", true)
		local normText = fetchStockSection("Normal Fruit Stock", false)
		State.StockText = advText .. "\n" .. normText
		State.LastStockTime = os.clock()
	end)
	State.IsRefreshingStock = false
	return State.StockText
end

local function buySelectedShopFruitNow()
	if State.IsBuyingFruit then
		return false, "Покупка уже выполняется..."
	end
	State.IsBuyingFruit = true

	local selected = tostring(getgenv().SelectFruit or Config.SelectedShopFruit or "")
	if selected == "" then
		selected = SHOP_FRUITS[1]
		setSelectedShopFruit(selected)
	end

	local fruitKey = extractShopFruitKey(selected)
	local commF = getCommF()
	if not commF then
		State.IsBuyingFruit = false
		local msg = "Ошибка: CommF_ не найден"
		State.ShopStatusText = msg
		return false, msg
	end

	local ok = safeCall(function()
		return commF:InvokeServer("BuyFruit", fruitKey)
	end)

	State.IsBuyingFruit = false
	if ok then
		local msg = string.format("Запрос покупки %s отправлен", fruitKey)
		State.ShopStatusText = msg
		if Config.AutoStoreFruit then
			task.delay(0.4, storeOwnedFruitsNow)
		end
		return true, msg
	else
		local msg = string.format("Не удалось купить %s", fruitKey)
		State.ShopStatusText = msg
		return false, msg
	end
end

-- ==================== ВЫБОР СТИЛЯ БОЯ И ОРУЖИЯ ====================
local FIGHTING_STYLES = {
	"Combat",
	"Black Leg",
	"Electro",
	"Fishman Karate",
	"Dragon Claw",
	"Dragon Breath",
	"Superhuman",
	"Death Step",
	"Sharkman Karate",
	"Electric Claw",
	"Godhuman",
	"Sanguine Art",
}

local SWORD_NAMES = {
	"Katana", "Cutlass", "Dual Katana", "Iron Mace", "Shark Saw", "Triple Katana",
	"Twin Hooks", "Pipe", "Bisento", "Dual-Headed Blade", "Dragon Trident",
	"Jitte", "Longsword", "Rengoku", "Saber", "Saddi", "Shisui", "Tushita",
	"Wando", "Yama", "Buddy Sword", "Canvander", "Midnight Blade", "Pole",
	"Spikey Trident", "Cursed Dual Katana", "Hallow Scythe", "Shark Anchor",
	"Fox Lamp", "True Triple Katana", "Dark Dagger", "Gravity Cane", "Koko",
	"Acidum Rifle", "Kabucha", "Bizarre Rifle", "Bazooka", "Cannon", "Flintlock",
	"Musket", "Refined Flintlock", "Refined Musket", "Slingshot", "Serpent Bow",
	"Venom Bow", "Skull Guitar", "Cursed Captain's Cutlass",
}

local function isFightingStyleTool(tool)
	if not tool or not tool:IsA("Tool") then
		return false
	end

	local attrType = tostring(tool:GetAttribute("WeaponType") or "")
	if attrType == "Melee" then
		return true
	end

	local nameLower = string.lower(tool.Name)
	local tipLower = string.lower(tostring(tool.ToolTip or ""))

	if nameLower:find("fruit", 1, true)
		or tipLower:find("fruit", 1, true)
		or tipLower:find("sword", 1, true)
		or tool:FindFirstChild("EatRemote", true) ~= nil
	then
		return false
	end

	if tipLower == "melee" or tipLower:find("fighting", 1, true) then
		return true
	end

	for _, styleName in ipairs(FIGHTING_STYLES) do
		if string.lower(styleName) == nameLower then
			return true
		end
	end

	return false
end

local function findFightingStyleTool(char, preferredName)
	local backpack = LocalPlayer:FindFirstChild("Backpack")
	local searchContainers = { char, backpack }

	if preferredName and preferredName ~= "" and preferredName ~= "Auto" then
		for _, container in ipairs(searchContainers) do
			if container then
				for _, item in ipairs(container:GetChildren()) do
					if item:IsA("Tool") and item.Name == preferredName and isFightingStyleTool(item) then
						return item
					end
				end
			end
		end
	end

	for _, container in ipairs(searchContainers) do
		if container then
			for _, item in ipairs(container:GetChildren()) do
				if item:IsA("Tool") and isFightingStyleTool(item) then
					return item
				end
			end
		end
	end

	return nil
end

local function equipFightingStyle(char, preferredName, force)
	if not char then return nil end

	local current = char:FindFirstChildOfClass("Tool")
	if current and isFightingStyleTool(current) then
		if not preferredName or preferredName == "" or preferredName == "Auto" or current.Name == preferredName then
			return current
		end
	end

	local now = os.clock()
	if not force and (now - State.LastWeaponEquipTime) < 0.35 then
		return current
	end

	local styleTool = findFightingStyleTool(char, preferredName)
	if not styleTool then
		return current
	end

	State.LastWeaponEquipTime = now
	local hum = char:FindFirstChildOfClass("Humanoid")
	if styleTool.Parent ~= char and hum and hum.Health > 0 then
		safeCall(function()
			hum:EquipTool(styleTool)
		end)
		if styleTool.Parent ~= char then
			safeCall(function()
				styleTool.Parent = char
			end)
		end
	end

	return char:FindFirstChildOfClass("Tool") or styleTool
end

local function classifyTool(tool)
	if not tool or not tool:IsA("Tool") then return "Other" end
	local attrType = tostring(tool:GetAttribute("WeaponType") or "")
	if attrType == "Melee" or attrType == "Sword" or attrType == "Blox Fruit" or attrType == "Fruit" then
		if attrType == "Blox Fruit" then return "Fruit" end
		return attrType
	end

	if isFightingStyleTool(tool) then
		return "Melee"
	end

	local nameLower = string.lower(tool.Name)
	local tip = tostring(tool.ToolTip or "")
	local tipLower = string.lower(tip)

	if tipLower:find("fruit", 1, true)
		or tipLower:find("blossom", 1, true)
		or tool:FindFirstChild("EatRemote", true) ~= nil
		or nameLower:find("fruit", 1, true)
	then
		return "Fruit"
	end

	if tipLower:find("sword", 1, true)
		or nameLower:find("sword", 1, true)
		or nameLower:find("katana", 1, true)
		or nameLower:find("blade", 1, true)
		or nameLower:find("trident", 1, true)
		or nameLower:find("scythe", 1, true)
		or nameLower:find("anchor", 1, true)
		or nameLower:find("cutlass", 1, true)
		or nameLower:find("bisento", 1, true)
		or nameLower:find("jitte", 1, true)
		or nameLower:find("longsword", 1, true)
		or nameLower:find("rengoku", 1, true)
		or nameLower:find("saber", 1, true)
		or nameLower:find("saddi", 1, true)
		or nameLower:find("shisui", 1, true)
		or nameLower:find("tushita", 1, true)
		or nameLower:find("wando", 1, true)
		or nameLower:find("yama", 1, true)
		or nameLower:find("canvander", 1, true)
		or nameLower:find("pole", 1, true)
		or nameLower:find("fox lamp", 1, true)
	then
		return "Sword"
	end

	for _, sName in ipairs(SWORD_NAMES) do
		if string.lower(sName) == nameLower then
			return "Sword"
		end
	end

	return "Other"
end

local function equipWeaponByType(char, weaponType, force)
	if not char or not weaponType then return nil end

	if weaponType == "Melee" then
		return equipFightingStyle(char, Config.SelectedFightingStyle, force)
	end

	local current = char:FindFirstChildOfClass("Tool")
	if current and classifyTool(current) == weaponType then
		return current
	end

	local now = os.clock()
	if not force and (now - State.LastWeaponEquipTime) < 0.35 then
		return current
	end

	local hum = char:FindFirstChildOfClass("Humanoid")
	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if not backpack or not hum or hum.Health <= 0 then return current end

	for _, item in ipairs(backpack:GetChildren()) do
		if item:IsA("Tool") and classifyTool(item) == weaponType then
			State.LastWeaponEquipTime = now
			safeCall(function()
				hum:EquipTool(item)
			end)
			if item.Parent ~= char then
				safeCall(function()
					item.Parent = char
				end)
			end
			return char:FindFirstChildOfClass("Tool") or item
		end
	end

	return current
end

-- ==================== ПОИСК И АВТОФАРМ ФАБРИКИ ====================
local function findCorePartInRoot(root)
	if not root then return nil end
	for _, child in ipairs(root:GetChildren()) do
		if child:IsA("BasePart") then
			local dLower = string.lower(child.Name)
			if dLower == "core" or dLower == "factorycore" or dLower:find("core", 1, true) then
				return child
			end
		elseif child:IsA("Model") or child:IsA("Folder") then
			for _, sub in ipairs(child:GetChildren()) do
				if sub:IsA("BasePart") then
					local sLower = string.lower(sub.Name)
					if sLower == "core" or sLower == "factorycore" or sLower:find("core", 1, true) then
						return sub
					end
				end
			end
		end
	end
	return getTargetPart(root)
end

local function findFactoryTarget()
	local _, hrp = getCharacterParts()
	local hrpPos = hrp and hrp.Position or nil
	local bestObj, bestPart, bestDist = nil, nil, math.huge

	local candidates = {}
	local mapFolder = Workspace:FindFirstChild("Map")
	if mapFolder then
		for _, child in ipairs(mapFolder:GetChildren()) do
			local lower = string.lower(child.Name)
			if lower:find("factory", 1, true) or lower:find("core", 1, true) then
				table.insert(candidates, child)
			end
		end
	end

	for _, child in ipairs(Workspace:GetChildren()) do
		local lower = string.lower(child.Name)
		if lower == "factory" or lower:find("factory", 1, true) or lower:find("core", 1, true) then
			table.insert(candidates, child)
		end
	end

	for _, root in ipairs(candidates) do
		local corePart = findCorePartInRoot(root)
		if corePart and corePart:IsA("BasePart") and corePart.Parent then
			local d = hrpPos and (corePart.Position - hrpPos).Magnitude or 0
			if d < bestDist then
				bestDist = d
				bestObj = root
				bestPart = corePart
			end
		end
	end

	if bestObj and bestPart then
		return {
			instance = bestObj,
			part = bestPart,
			dist = bestDist,
			isFallback = false,
		}
	end

	if CurrentSeaKey == "Sea2" or (hrpPos and (hrpPos - FACTORY_FALLBACK_POS).Magnitude < 4500) then
		local d = hrpPos and (FACTORY_FALLBACK_POS - hrpPos).Magnitude or 0
		return {
			instance = nil,
			part = nil,
			pos = FACTORY_FALLBACK_POS,
			dist = d,
			isFallback = true,
		}
	end

	return nil
end

local function getFactoryGoalPos(target)
	if not target then return nil end
	if target.part and target.part.Parent then
		return target.part.Position
	end
	if target.pos then
		return target.pos
	end
	return nil
end

-- ==================== ОРГАНИЗОВАННЫЙ ESP МОДУЛЬ ====================
local ESPModule = {}

local function getHighlightTarget(obj, fallbackPart)
	if obj and obj.Parent then
		if obj:IsA("Model") or obj:IsA("BasePart") then
			return obj
		end
		local modelAnc = obj:FindFirstAncestorOfClass("Model")
		if modelAnc and modelAnc ~= LocalPlayer.Character and modelAnc.Parent then
			return modelAnc
		end
		for _, child in ipairs(obj:GetChildren()) do
			if child:IsA("Model") or child:IsA("BasePart") then
				return child
			end
		end
	end
	if fallbackPart and fallbackPart.Parent then
		return fallbackPart
	end
	return nil
end

function ESPModule.clearHighlights(hlMap)
	if not hlMap then return end
	for key, hl in pairs(hlMap) do
		safeCall(function() hl:Destroy() end)
		hlMap[key] = nil
	end
end

function ESPModule.upsertHighlight(hlMap, key, targetObj, fillColor, outlineColor, hlName)
	if not targetObj or not targetObj.Parent then
		local existing = hlMap[key]
		if existing then
			safeCall(function() existing:Destroy() end)
			hlMap[key] = nil
		end
		return
	end

	local hl = hlMap[key]
	if not hl or not hl.Parent then
		hl = Instance.new("Highlight")
		hl.Name = hlName or "ESP_Shape_Highlight"
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.FillTransparency = 0.45
		hl.OutlineTransparency = 0.05
		hlMap[key] = hl
	end

	if hl.Adornee ~= targetObj then
		hl.Adornee = targetObj
	end
	if not hl.Enabled then
		hl.Enabled = true
	end
	if hl.FillColor ~= fillColor then
		hl.FillColor = fillColor
	end
	local outCol = outlineColor or fillColor
	if hl.OutlineColor ~= outCol then
		hl.OutlineColor = outCol
	end

	local desiredParent = targetObj:IsA("Model") and targetObj or (targetObj.Parent or Workspace)
	if hl.Parent ~= desiredParent then
		hl.Parent = desiredParent
	end
end

function ESPModule.clearMap(mapTbl)
	if not mapTbl then return end
	for key, gui in pairs(mapTbl) do
		safeCall(function() gui:Destroy() end)
		mapTbl[key] = nil
	end
end

function ESPModule.createBillboard(adornee, text, color, sizeVec, pGui, guiName)
	if not adornee or not adornee.Parent or not pGui then return nil end

	local bg = Instance.new("BillboardGui")
	bg.Name = guiName
	bg.Adornee = adornee
	bg.Size = sizeVec or UDim2.new(0, 195, 0, 42)
	bg.StudsOffset = Vector3.new(0, 2.2, 0)
	bg.AlwaysOnTop = true
	bg.Enabled = true
	bg.LightInfluence = 0
	bg.MaxDistance = math.huge

	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.Size = UDim2.new(1, 0, 1, 0)
	pill.BackgroundColor3 = Color3.fromRGB(12, 15, 22)
	pill.BackgroundTransparency = 0.35
	pill.BorderSizePixel = 0
	pill.Parent = bg
	Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, -6, 1, -4)
	lbl.Position = UDim2.new(0, 3, 0, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	lbl.TextStrokeTransparency = 0.25
	lbl.Font = Enum.Font.Code
	lbl.TextSize = 13
	lbl.TextWrapped = true
	lbl.Parent = pill

	bg.Parent = pGui
	return bg
end

function ESPModule.upsert(mapTbl, key, adornee, text, color, sizeVec, pGui, guiName)
	local existing = mapTbl[key]
	if not existing or not existing.Parent then
		mapTbl[key] = ESPModule.createBillboard(adornee, text, color, sizeVec, pGui, guiName)
	else
		if not existing.Enabled then existing.Enabled = true end
		if not existing.AlwaysOnTop then existing.AlwaysOnTop = true end
		if existing.Parent ~= pGui then existing.Parent = pGui end
		if existing.Adornee ~= adornee then
			existing.Adornee = adornee
		end
		local pill = existing:FindFirstChild("Pill")
		local lbl = pill and pill:FindFirstChild("Label")
		if lbl then
			if lbl.TextColor3 ~= color then
				lbl.TextColor3 = color
			end
			if lbl.Text ~= text then
				lbl.Text = text
			end
		end
	end
end

local function getOrCreateFruitAnchor(key, part, fallbackPos)
	local anchor = State.FruitESPAnchors[key]
	local pos = (part and part.Parent and part.Position) or fallbackPos
	if not pos then return nil end

	State.FruitESPFallbackPos[key] = pos

	if not anchor or not anchor.Parent then
		anchor = Instance.new("Part")
		anchor.Name = "FruitESP_Anchor_" .. tostring(key)
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.Anchored = true
		anchor.Parent = Workspace
		State.FruitESPAnchors[key] = anchor
	end

	anchor.CFrame = CFrame.new(pos)
	return anchor
end

local function clearFruitAnchor(key)
	local anchor = State.FruitESPAnchors[key]
	if anchor then
		safeCall(function() anchor:Destroy() end)
		State.FruitESPAnchors[key] = nil
	end
	State.FruitESPFallbackPos[key] = nil
end

local FRUIT_COLOR_SELECTED = Color3.fromRGB(80, 255, 175)
local FRUIT_COLOR_DEFAULT = Color3.fromRGB(255, 210, 75)
local FRUIT_HL_FILL_SEL = Color3.fromRGB(70, 255, 165)
local FRUIT_HL_OUT_SEL = Color3.fromRGB(160, 255, 215)
local FRUIT_HL_FILL_DEF = Color3.fromRGB(255, 185, 55)
local FRUIT_HL_OUT_DEF = Color3.fromRGB(255, 235, 130)
local FRUIT_BILLBOARD_SIZE = UDim2.new(0, 200, 0, 38)

function ESPModule.syncFruits(pGui)
	if not pGui or not pGui.Parent then return end
	if not Config.FruitESP then
		ESPModule.clearMap(State.FruitESPGuis)
		ESPModule.clearHighlights(State.FruitHighlights)
		for key in pairs(State.FruitESPAnchors) do
			clearFruitAnchor(key)
		end
		return
	end

	local _, hrp = getCharacterParts()
	local anchorPos = getAnchorPos(LocalPlayer.Character) or (hrp and hrp.Position)
	local validKeys = {}

	for key, info in pairs(State.ActiveFruits) do
		local obj = info.instance
		if obj and obj.Parent and isDevFruit(obj) then
			validKeys[key] = true
			local part = (info.part and info.part.Parent and info.part) or getDevFruitPart(obj)
			if part then
				info.part = part
			end
			local fruitPos = (part and part.Parent and part.Position) or State.FruitESPFallbackPos[key]
			local espAdornee = (part and part.Parent and part) or getOrCreateFruitAnchor(key, part, fruitPos)

			if espAdornee and fruitPos then
				local meters = anchorPos and formatMeters((anchorPos - fruitPos).Magnitude) or "0"
				local isSelected = (State.SelectedFruit == key)
				local txt = string.format("[%s]\n%s M", tostring(info.name or obj.Name), tostring(meters))
				local accent = isSelected and FRUIT_COLOR_SELECTED or FRUIT_COLOR_DEFAULT

				ESPModule.upsert(State.FruitESPGuis, key, espAdornee, txt, accent, FRUIT_BILLBOARD_SIZE, pGui, "FruitESP_Billboard")

				local hlTarget = getHighlightTarget(obj, part)
				if hlTarget then
					ESPModule.upsertHighlight(
						State.FruitHighlights,
						key,
						hlTarget,
						isSelected and FRUIT_HL_FILL_SEL or FRUIT_HL_FILL_DEF,
						isSelected and FRUIT_HL_OUT_SEL or FRUIT_HL_OUT_DEF,
						"FruitESP_ShapeHighlight"
					)
				end
			end
		end
	end

	for key, gui in pairs(State.FruitESPGuis) do
		if not validKeys[key] then
			safeCall(function() gui:Destroy() end)
			State.FruitESPGuis[key] = nil
			clearFruitAnchor(key)
		end
	end

	for key, hl in pairs(State.FruitHighlights) do
		if not validKeys[key] then
			safeCall(function() hl:Destroy() end)
			State.FruitHighlights[key] = nil
		end
	end
end

local GEAR_TEXT_COLOR = Color3.fromRGB(255, 180, 70)
local GEAR_HL_FILL = Color3.fromRGB(255, 175, 55)
local GEAR_HL_OUT = Color3.fromRGB(255, 225, 130)
local GEAR_BILLBOARD_SIZE = UDim2.new(0, 190, 0, 40)

function ESPModule.syncGears(pGui)
	if not pGui or not pGui.Parent then return end
	if not Config.GearESP then
		ESPModule.clearMap(State.GearESPGuis)
		ESPModule.clearHighlights(State.GearHighlights)
		return
	end

	local mapFolder = Workspace:FindFirstChild("Map")
	local mysticIsland = mapFolder and mapFolder:FindFirstChild("MysticIsland")
	if not mysticIsland then
		ESPModule.clearMap(State.GearESPGuis)
		ESPModule.clearHighlights(State.GearHighlights)
		return
	end

	local anchor = getAnchorPos(LocalPlayer.Character)
	local validIds = {}

	for _, desc in ipairs(mysticIsland:GetDescendants()) do
		if string.find(string.lower(desc.Name), "gear", 1, true) then
			local part = getTargetPart(desc)
			if part and part.Parent then
				local key = tostring(part:GetDebugId())
				validIds[key] = true
				local meters = anchor and formatMeters((anchor - part.Position).Magnitude) or "0"
				local txt = string.format("[%s]\n%s M", desc.Name, tostring(meters))
				ESPModule.upsert(State.GearESPGuis, key, part, txt, GEAR_TEXT_COLOR, GEAR_BILLBOARD_SIZE, pGui, "GearESP_Billboard")
				ESPModule.upsertHighlight(
					State.GearHighlights,
					key,
					getHighlightTarget(desc, part),
					GEAR_HL_FILL,
					GEAR_HL_OUT,
					"GearESP_ShapeHighlight"
				)
			end
		end
	end

	for key, gui in pairs(State.GearESPGuis) do
		if not validIds[key] then
			safeCall(function() gui:Destroy() end)
			State.GearESPGuis[key] = nil
		end
	end

	for key, hl in pairs(State.GearHighlights) do
		if not validIds[key] then
			safeCall(function() hl:Destroy() end)
			State.GearHighlights[key] = nil
		end
	end
end

local LOC_TEXT_COLOR = Color3.fromRGB(98, 252, 252)
local LOC_BILLBOARD_SIZE = UDim2.new(0, 185, 0, 40)

function ESPModule.syncLocations(pGui)
	if not pGui or not pGui.Parent then return end
	if not Config.LocationESP then
		ESPModule.clearMap(State.LocationESPGuis)
		return
	end

	local worldOrigin = Workspace:FindFirstChild("_WorldOrigin")
	local locFolder = worldOrigin and worldOrigin:FindFirstChild("Locations")
	if not locFolder then
		ESPModule.clearMap(State.LocationESPGuis)
		return
	end

	local anchor = getAnchorPos(LocalPlayer.Character)
	local validIds = {}

	for _, loc in ipairs(locFolder:GetChildren()) do
		if loc:IsA("BasePart") and loc.Name ~= "Sea" then
			local key = tostring(loc:GetDebugId())
			validIds[key] = true
			local meters = anchor and formatMeters((anchor - loc.Position).Magnitude) or "0"
			local txt = string.format("[%s]\n%s M", loc.Name, tostring(meters))
			ESPModule.upsert(State.LocationESPGuis, key, loc, txt, LOC_TEXT_COLOR, LOC_BILLBOARD_SIZE, pGui, "LocationESP_Billboard")
		end
	end

	for key, gui in pairs(State.LocationESPGuis) do
		if not validIds[key] then
			safeCall(function() gui:Destroy() end)
			State.LocationESPGuis[key] = nil
		end
	end
end

local DEALER_TEXT_COLOR = Color3.fromRGB(80, 245, 245)
local DEALER_HL_FILL = Color3.fromRGB(70, 235, 245)
local DEALER_HL_OUT = Color3.fromRGB(165, 250, 255)
local DEALER_BILLBOARD_SIZE = UDim2.new(0, 210, 0, 42)

function ESPModule.syncDealers(pGui)
	if not pGui or not pGui.Parent then return end
	if not Config.DealerESP then
		ESPModule.clearMap(State.DealerESPGuis)
		ESPModule.clearHighlights(State.DealerHighlights)
		return
	end

	local npcsFolder = ReplicatedStorage:FindFirstChild("NPCs")
	if not npcsFolder then
		ESPModule.clearMap(State.DealerESPGuis)
		ESPModule.clearHighlights(State.DealerHighlights)
		return
	end

	local anchor = getAnchorPos(LocalPlayer.Character)
	local validIds = {}

	for _, child in ipairs(npcsFolder:GetChildren()) do
		if child.Name == "Advanced Fruit Dealer" then
			local hrp = child:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") and hrp.Parent then
				local key = tostring(child:GetDebugId())
				validIds[key] = true
				local meters = anchor and formatMeters((anchor - hrp.Position).Magnitude) or "0"
				local txt = string.format("[%s]\n%s M", child.Name, tostring(meters))
				ESPModule.upsert(State.DealerESPGuis, key, hrp, txt, DEALER_TEXT_COLOR, DEALER_BILLBOARD_SIZE, pGui, "DealerESP_Billboard")
				ESPModule.upsertHighlight(
					State.DealerHighlights,
					key,
					getHighlightTarget(child, hrp),
					DEALER_HL_FILL,
					DEALER_HL_OUT,
					"DealerESP_ShapeHighlight"
				)
			end
		end
	end

	for key, gui in pairs(State.DealerESPGuis) do
		if not validIds[key] then
			safeCall(function() gui:Destroy() end)
			State.DealerESPGuis[key] = nil
		end
	end

	for key, hl in pairs(State.DealerHighlights) do
		if not validIds[key] then
			safeCall(function() hl:Destroy() end)
			State.DealerHighlights[key] = nil
		end
	end
end

function ESPModule.syncAll(pGui)
	ESPModule.syncFruits(pGui)
	ESPModule.syncGears(pGui)
	ESPModule.syncLocations(pGui)
	ESPModule.syncDealers(pGui)
end

-- ==================== КАМЕРА, ФАБРИКА И FAST ATTACK ====================
local CachedCameraShaker = nil
local CameraShakerResolved = false

local function stopCameraShake()
	if not Config.NoCameraShake then return end
	local now = os.clock()
	if (now - State.LastShakeStopTime) < 1.5 then return end
	State.LastShakeStopTime = now

	if not CameraShakerResolved then
		CameraShakerResolved = true
		local utilFolder = ReplicatedStorage:FindFirstChild("Util")
		local shakerModule = utilFolder and utilFolder:FindFirstChild("CameraShaker")
		if shakerModule then
			local ok, mod = safeCall(require, shakerModule)
			if ok and mod and typeof(mod.Stop) == "function" then
				CachedCameraShaker = mod
			end
		end
	end

	if CachedCameraShaker then
		safeCall(CachedCameraShaker.Stop, CachedCameraShaker)
	end
end

local function resolveNetRemotes()
	local nc = State.NetCache
	local now = os.clock()
	if nc.regAttack and nc.regAttack.Parent and nc.regHit and nc.regHit.Parent and (now - nc.lastResolveTime) < 5 then
		return nc
	end
	nc.lastResolveTime = now

	local modulesFolder = ReplicatedStorage:FindFirstChild("Modules")
	local netFolder = (modulesFolder and modulesFolder:FindFirstChild("Net"))
		or ReplicatedStorage:FindFirstChild("Net")
		or ReplicatedStorage:FindFirstChild("Remotes")

	if netFolder then
		nc.regAttack = netFolder:FindFirstChild("RE/RegisterAttack", true)
		nc.regHit = netFolder:FindFirstChild("RE/RegisterHit", true)
		nc.seedRemote = netFolder:FindFirstChild("seed", true)
		nc.hiddenRemote = nil

		for _, child in ipairs(netFolder:GetDescendants()) do
			if child:IsA("RemoteEvent") and child ~= nc.regAttack and child ~= nc.regHit then
				local n = child.Name
				if not n:find("RE/", 1, true) and not n:find("RF/", 1, true) then
					nc.hiddenRemote = child
					break
				end
			end
		end
	end

	if not nc.regAttack then
		nc.regAttack = ReplicatedStorage:FindFirstChild("RE/RegisterAttack", true)
	end
	if not nc.regHit then
		nc.regHit = ReplicatedStorage:FindFirstChild("RE/RegisterHit", true)
	end
	if not nc.seedRemote then
		nc.seedRemote = ReplicatedStorage:FindFirstChild("seed", true)
	end

	return nc
end

local function getNetSeed(nc)
	if not nc.seedRemote or not nc.seedRemote:IsA("RemoteFunction") then
		return nil
	end
	local now = os.clock()
	if nc.cachedSeed ~= nil and (now - nc.lastSeedTime) < 0.9 then
		return nc.cachedSeed
	end
	nc.lastSeedTime = now
	local ok, val = safeCall(function()
		return nc.seedRemote:InvokeServer()
	end)
	if ok and type(val) == "number" then
		nc.cachedSeed = val
	end
	return nc.cachedSeed
end

local CachedAttackAttr = nil
local CachedAttackAttrTime = 0

local function getClientAttackAttribute(char)
	local now = os.clock()
	if CachedAttackAttr ~= nil and (now - CachedAttackAttrTime) < 4.0 then
		return CachedAttackAttr
	end
	CachedAttackAttrTime = now

	local modulesFolder = ReplicatedStorage:FindFirstChild("Modules")
	local netFolder = modulesFolder and modulesFolder:FindFirstChild("Net")
	local sources = { char, LocalPlayer, netFolder }

	for _, s in ipairs(sources) do
		if s then
			local ok, attrs = pcall(function() return s:GetAttributes() end)
			if ok and type(attrs) == "table" then
				for _, v in pairs(attrs) do
					if type(v) == "number" and v > 1000 then
						CachedAttackAttr = v
						return v
					end
				end
			end
		end
	end
	return CachedAttackAttr
end

local function xorEncodeRemoteName(nameStr)
	local srvNow = getServerNow()
	local key = math.floor(srvNow / 10 % 10) + 1
	return (string.gsub(nameStr, ".", function(ch)
		return string.char(bit32.bxor(string.byte(ch), key))
	end))
end

local function ensureBuso(char)
	if not Config.AutoBuso or not char then return end
	if char:FindFirstChild("HasBuso") then return end
	local now = os.clock()
	if (now - State.LastBusoTime) < 2.5 then return end
	State.LastBusoTime = now

	local commF = getCommF()
	if commF then
		safeCall(function()
			commF:InvokeServer("Buso")
		end)
	end
end

local function collectHitParts(hrp, maxRange)
	local targets = {}
	local maxRangeSq = maxRange * maxRange
	local originPos = hrp.Position
	local myChar = LocalPlayer.Character
	local enemiesFolder = Workspace:FindFirstChild("Enemies")
	local charsFolder = Workspace:FindFirstChild("Characters")

	local function scanContainer(container)
		if not container then return end
		for _, model in ipairs(container:GetChildren()) do
			if model:IsA("Model") and model ~= myChar then
				local mHrp = model:FindFirstChild("HumanoidRootPart")
				local mHum = model:FindFirstChildOfClass("Humanoid")
				if mHrp and mHum and mHum.Health > 0 then
					local delta = mHrp.Position - originPos
					local distSq = delta.X * delta.X + delta.Y * delta.Y + delta.Z * delta.Z
					if distSq <= maxRangeSq then
						local hitPart = model:FindFirstChild("Head")
							or model:FindFirstChild("UpperTorso")
							or model:FindFirstChild("Torso")
							or mHrp
						table.insert(targets, { model, hitPart })
					end
				end
			end
		end
	end

	scanContainer(enemiesFolder)
	scanContainer(charsFolder)

	if Config.AutoFactory and State.FactoryTarget and State.FactoryTarget.instance and State.FactoryTarget.part and State.FactoryTarget.part.Parent then
		local delta = State.FactoryTarget.part.Position - originPos
		local distSq = delta.X * delta.X + delta.Y * delta.Y + delta.Z * delta.Z
		if distSq <= maxRangeSq then
			table.insert(targets, { State.FactoryTarget.instance, State.FactoryTarget.part })
		end
	end

	return targets
end

local function executeFastAttackCycle()
	if State.IsAttacking then return end
	State.IsAttacking = true

	safeCall(function()
		local char, hrp = getCharacterParts()
		if not char or not hrp then return end

		ensureBuso(char)

		if Config.AutoFactory then
			equipWeaponByType(char, Config.FactoryWeaponType, false)
		end

		if not Config.FastAttack then return end

		local tool = char:FindFirstChildOfClass("Tool")
		if not tool then return end

		local toolKind = classifyTool(tool)
		local attrType = tostring(tool:GetAttribute("WeaponType") or "")
		local isGun = (attrType == "Gun")
			or string.find(string.lower(tool.Name), "gun", 1, true)
			or string.find(string.lower(tool.Name), "rifle", 1, true)
			or string.find(string.lower(tool.Name), "bow", 1, true)
			or string.find(string.lower(tool.Name), "guitar", 1, true)
			or string.find(string.lower(tool.Name), "cannon", 1, true)

		local targets = collectHitParts(hrp, Config.AttackRange)
		local nc = resolveNetRemotes()

		if nc.regAttack and nc.regAttack:IsA("RemoteEvent") and not isGun then
			safeCall(function()
				nc.regAttack:FireServer(0)
			end)
		end

		if #targets > 0 and not isGun then
			local primaryModel = targets[1][1]
			local primaryPart = (primaryModel and primaryModel:FindFirstChild("Head")) or targets[1][2]
			if primaryPart then
				if nc.regHit and nc.regHit:IsA("RemoteEvent") and (toolKind == "Melee" or toolKind == "Sword" or toolKind == "Fruit" or toolKind == "Other") then
					safeCall(function()
						nc.regHit:FireServer(primaryPart, targets)
					end)
				end

				if nc.hiddenRemote and nc.hiddenRemote:IsA("RemoteEvent") then
					local seedVal = getNetSeed(nc)
					local attrVal = getClientAttackAttribute(char)
					if type(seedVal) == "number" and type(attrVal) == "number" then
						local encodedName = xorEncodeRemoteName("RE/RegisterHit")
						local tokenVal = bit32.bxor(attrVal + 909090, seedVal * 2)
						safeCall(function()
							safeCloneRef(nc.hiddenRemote):FireServer(encodedName, tokenVal, primaryPart, targets)
						end)
					end
				end
			end
		end

		safeCall(function()
			tool:Activate()
		end)
	end)

	State.IsAttacking = false
end

do
	task.spawn(function()
		while true do
			local delaySec = math.clamp(tonumber(Config.AttackDelay) or 0.05, Config.MinAttackDelay, Config.MaxAttackDelay)
			task.wait(delaySec)
			if Config.FastAttack or Config.AutoBuso or Config.AutoFactory then
				executeFastAttackCycle()
			end
		end
	end)

	if State.ShakeConn then
		safeCall(function() State.ShakeConn:Disconnect() end)
	end
	State.ShakeConn = RunService.Heartbeat:Connect(function()
		if Config.NoCameraShake then
			stopCameraShake()
		end
	end)
end


-- ==================== АВТО-ПЕРЕЗАХОД И АВТОЗАПУСК СКРИПТА (2 ЧАСА) ====================
local function getQueueOnTeleportFn()
	if typeof(queue_on_teleport) == "function" then
		return queue_on_teleport
	end
	if syn and typeof(syn.queue_on_teleport) == "function" then
		return syn.queue_on_teleport
	end
	if fluxus and typeof(fluxus.queue_on_teleport) == "function" then
		return fluxus.queue_on_teleport
	end
	return nil
end

local ROOT_BLOX_FRUITS_PLACE_ID = 2753915549

local function dismissErrorPromptIf773()
	safeCall(function()
		local pGui = LocalPlayer:FindFirstChild("PlayerGui")
		if not pGui then return end
		for _, gui in ipairs(pGui:GetChildren()) do
			if gui:IsA("ScreenGui") then
				for _, desc in ipairs(gui:GetDescendants()) do
					if desc:IsA("TextLabel") and tostring(desc.Text):find("773", 1, true) then
						local rootFrame = desc:FindFirstAncestorWhichIsA("Frame")
						while rootFrame and rootFrame.Parent and rootFrame.Parent ~= gui do
							local parentFrame = rootFrame.Parent:FindFirstAncestorWhichIsA("Frame")
							if parentFrame then
								rootFrame = parentFrame
							else
								break
							end
						end
						for _, btn in ipairs((rootFrame or gui):GetDescendants()) do
							if btn:IsA("TextButton") or btn:IsA("ImageButton") then
								if typeof(firesignal) == "function" then
									firesignal(btn.MouseButton1Click)
									firesignal(btn.Activated)
								end
								break
							end
						end
						if rootFrame and rootFrame.Parent and rootFrame.Parent ~= gui then
							rootFrame.Visible = false
						end
					end
				end
			end
		end
	end)
end

local function travelToPreferredSeaIfNeeded()
	local targetSea = tostring(Config.PreferredSeaAfterRejoin or "")
	if targetSea == "" or targetSea == "None" then return end
	local curSea = detectCurrentSea()
	if curSea == targetSea then return end

	task.spawn(function()
		for _ = 1, 15 do
			if detectCurrentSea() == targetSea then break end
			local commF = getCommF()
			if commF then
				if targetSea == "Sea2" and detectCurrentSea() == "Sea1" then
					safeCall(function()
						commF:InvokeServer("TravelDressrosa")
					end)
				elseif targetSea == "Sea3" and detectCurrentSea() == "Sea2" then
					safeCall(function()
						commF:InvokeServer("TravelZou")
					end)
				end
			end
			task.wait(3)
		end
	end)
end

local RejoinAttemptGuard = false

local function getKnownVipAccessCode()
	local cfgCode = tostring(Config.PrivateServerAccessCode or "")
	cfgCode = cfgCode:gsub("^%s+", ""):gsub("%s+$", "")
	if cfgCode ~= "" then
		return cfgCode
	end
	local attrCode = LocalPlayer:GetAttribute("PrivateServerAccessCode") or game:GetAttribute("PrivateServerAccessCode")
	if type(attrCode) == "string" and attrCode ~= "" then
		return attrCode
	end
	return nil
end

local function isInVipOrReservedServer()
	local psId = tostring(game.PrivateServerId or "")
	local psOwner = tonumber(game.PrivateServerOwnerId or 0) or 0
	return psId ~= "" or psOwner > 0 or getKnownVipAccessCode() ~= nil
end

local function triggerPrivateServerRejoin()
	if State.IsRejoining or RejoinAttemptGuard then return end
	State.IsRejoining = true
	RejoinAttemptGuard = true

	local curSea = detectCurrentSea()
	if Config.PreferredSeaAfterRejoin ~= "Sea1" and Config.PreferredSeaAfterRejoin ~= "Sea2" and Config.PreferredSeaAfterRejoin ~= "Sea3" then
		Config.PreferredSeaAfterRejoin = curSea
	end
	saveConfig()

	local queueFn = getQueueOnTeleportFn()
	if queueFn then
		local url = tostring(Config.ScriptLoaderUrl or "")
		if url == "" then
			url = "https://raw.githubusercontent.com/Baconsans123/baconsansHUB-blox-fruits/main/baconsansHUB.lua"
		end
		local loaderCode = string.format(
			'if getgenv().BaconsansHubAutoLoaded then return end; getgenv().BaconsansHubAutoLoaded = true; repeat task.wait(0.5) until game:IsLoaded() and game:GetService("Players").LocalPlayer; task.wait(2.5); loadstring(game:HttpGet(%q))()',
			url
		)
		safeCall(function()
			queueFn(loaderCode)
		end)
	end

	local targetPlaceId = game.PlaceId
	if not Config.StayInSamePlaceOnly and (not targetPlaceId or targetPlaceId == 0) then
		targetPlaceId = ROOT_BLOX_FRUITS_PLACE_ID
	end

	local vipCode = getKnownVipAccessCode()
	if vipCode and vipCode ~= "" then
		local okVip = safeCall(function()
			TeleportService:TeleportToPrivateServer(targetPlaceId, vipCode, { LocalPlayer })
		end)
		if not okVip then
			safeCall(function()
				TeleportService:Teleport(targetPlaceId, LocalPlayer)
			end)
		end
	else
		-- Чужая випка: у клиента нет ключа доступа к закрытому инстансу, поэтому пробуем обычный Teleport
		-- в текущий PlaceId (море), чтобы не улететь на другой PlaceId.
		local okSamePlace = safeCall(function()
			TeleportService:Teleport(targetPlaceId, LocalPlayer)
		end)
		if not okSamePlace and not Config.AvoidPublicFallback and not Config.StayInSamePlaceOnly then
			task.wait(1.5)
			safeCall(function()
				TeleportService:Teleport(ROOT_BLOX_FRUITS_PLACE_ID, LocalPlayer)
			end)
		end
	end

	local guardSec = math.max(10, tonumber(Config.RetryDelaySeconds) or 25)
	task.delay(guardSec, function()
		RejoinAttemptGuard = false
		State.IsRejoining = false
		if isInVipOrReservedServer() and not getKnownVipAccessCode() then
			warn("[Rejoin] Чужой/приватный сервер без кода доступа: Roblox сам выбирает доступный сервер или может заблокировать вход.")
		end
	end)
end

task.spawn(function()
	while true do
		local pGui = LocalPlayer:FindFirstChild("PlayerGui")
		if pGui then
			for _, child in ipairs(pGui:GetChildren()) do
				if child:IsA("ScreenGui") and child.Name ~= "FruitCombatTabbedMenu" then
					for _, desc in ipairs(child:GetDescendants()) do
						if desc:IsA("TextLabel") and string.find(tostring(desc.Text), "773", 1, true) then
							dismissErrorPromptIf773()
							break
						end
					end
				end
			end
		end
		task.wait(1.5)
	end
end)

-- ==================== ПОЛЗУНОК ХЕЛПЕР ====================
local function createSlider(parent, yPos, minVal, maxVal, initialVal, decimals, formatText, onChanged)
	local box = Instance.new("Frame")
	box.Size = UDim2.new(1, 0, 0, 42)
	box.Position = UDim2.new(0, 0, 0, yPos)
	box.BackgroundColor3 = Color3.fromRGB(28, 31, 38)
	box.BorderSizePixel = 0
	box.Parent = parent
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -12, 0, 18)
	label.Position = UDim2.new(0, 6, 0, 2)
	label.BackgroundTransparency = 1
	label.Text = formatText(initialVal)
	label.TextColor3 = Color3.fromRGB(235, 240, 250)
	label.Font = Enum.Font.GothamSemibold
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = box

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -16, 0, 8)
	track.Position = UDim2.new(0, 8, 0, 25)
	track.BackgroundColor3 = Color3.fromRGB(48, 54, 66)
	track.BorderSizePixel = 0
	track.Parent = box
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local scale = (decimals and decimals > 0) and (10 ^ decimals) or 1
	local function roundVal(v)
		return math.floor(v * scale + 0.5) / scale
	end

	local clampedInit = math.clamp(initialVal, minVal, maxVal)
	local initRatio = (clampedInit - minVal) / math.max(maxVal - minVal, 0.0001)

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

	local dragging = false
	local lastVal = clampedInit

	local function applyFromX(inputX)
		local absPos = track.AbsolutePosition.X
		local absSize = math.max(track.AbsoluteSize.X, 1)
		local ratio = math.clamp((inputX - absPos) / absSize, 0, 1)
		local raw = minVal + ratio * (maxVal - minVal)
		local val = math.clamp(roundVal(raw), minVal, maxVal)
		if val == lastVal then return end
		lastVal = val

		local snappedRatio = (val - minVal) / math.max(maxVal - minVal, 0.0001)
		fill.Size = UDim2.new(snappedRatio, 0, 1, 0)
		knob.Position = UDim2.new(snappedRatio, -8, 0.5, -8)
		label.Text = formatText(val)
		if onChanged then
			onChanged(val)
		end
	end

	local function onPress(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			applyFromX(input.Position.X)
		end
	end

	knob.InputBegan:Connect(onPress)
	track.InputBegan:Connect(onPress)

	table.insert(State.UIConns, UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			applyFromX(input.Position.X)
		end
	end))

	table.insert(State.UIConns, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if dragging then
				dragging = false
				saveConfig()
			end
		end
	end))
end

-- ==================== ПОЛНЫЙ ИНТЕРФЕЙС С ВКЛАДКАМИ ====================
local function createTabbedUI()
	clearUIConns()
	if State.HeartbeatConn then
		safeCall(function() State.HeartbeatConn:Disconnect() end)
		State.HeartbeatConn = nil
	end
	if State.FruitESPRenderConn then
		safeCall(function() State.FruitESPRenderConn:Disconnect() end)
		State.FruitESPRenderConn = nil
	end

	local pGui = LocalPlayer:WaitForChild("PlayerGui")
	local old = pGui:FindFirstChild("FruitCombatTabbedMenu")
	if old then safeCall(function() old:Destroy() end) end
	ESPModule.clearMap(State.FruitESPGuis)
	ESPModule.clearMap(State.GearESPGuis)
	ESPModule.clearMap(State.LocationESPGuis)
	ESPModule.clearMap(State.DealerESPGuis)
	ESPModule.clearHighlights(State.FruitHighlights)
	ESPModule.clearHighlights(State.GearHighlights)
	ESPModule.clearHighlights(State.DealerHighlights)

	local lastFruitRenderSync = 0
	State.FruitESPRenderConn = RunService.RenderStepped:Connect(function()
		if not Config.FruitESP or next(State.ActiveFruits) == nil then return end
		local t = os.clock()
		if (t - lastFruitRenderSync) < 0.05 then return end
		lastFruitRenderSync = t
		local guiRoot = LocalPlayer:FindFirstChild("PlayerGui")
		if guiRoot then
			ESPModule.syncFruits(guiRoot)
		end
	end)

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FruitCombatTabbedMenu"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.Parent = pGui

	local panelW, panelH = 360, 455
	local main = Instance.new("Frame")
	main.AnchorPoint = Vector2.new(0.5, 0.5)
	main.Size = UDim2.new(0, panelW, 0, panelH)
	main.Position = UDim2.new(0.5, 0, 0.5, 0)
	main.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
	main.BorderSizePixel = 0
	main.Active = true
	main.Parent = screenGui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local headerBar = Instance.new("Frame")
	headerBar.Size = UDim2.new(1, 0, 0, 34)
	headerBar.Position = UDim2.new(0, 0, 0, 0)
	headerBar.BackgroundTransparency = 1
	headerBar.Active = true
	headerBar.Parent = main

	local function buildHeaderText()
		local seaStr = tostring(CurrentSeaKey or "Sea")
		local upStr = tostring(getServerUptime() or "00:00:00")
		return string.format("Fruits & Combat | %s | Сервер: %s", seaStr, upStr)
	end

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -46, 1, 0)
	title.Position = UDim2.new(0, 8, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = buildHeaderText()
	title.TextColor3 = Color3.fromRGB(255, 220, 90)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 11
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = headerBar

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.new(0, 26, 0, 22)
	minBtn.Position = UDim2.new(1, -34, 0.5, -11)
	minBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 50)
	minBtn.Text = "-"
	minBtn.TextColor3 = Color3.fromRGB(240, 245, 255)
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 14
	minBtn.Parent = headerBar
	Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

	local function clampMainPositionIfNeeded()
		local cam = Workspace.CurrentCamera
		local viewSize = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local curW = main.AbsoluteSize.X > 0 and main.AbsoluteSize.X or panelW
		local curH = main.AbsoluteSize.Y > 0 and main.AbsoluteSize.Y or panelH
		local curTopLeft = main.AbsolutePosition
		local minX, minY = 4, 4
		local maxX = math.max(minX, viewSize.X - curW - 4)
		local maxY = math.max(minY, viewSize.Y - curH - 4)
		local clampedX = math.clamp(curTopLeft.X, minX, maxX)
		local clampedY = math.clamp(curTopLeft.Y, minY, maxY)
		if math.abs(clampedX - curTopLeft.X) > 1 or math.abs(clampedY - curTopLeft.Y) > 1 then
			local centerX = clampedX + curW * main.AnchorPoint.X
			local centerY = clampedY + curH * main.AnchorPoint.Y
			main.Position = UDim2.new(0, centerX, 0, centerY)
		end
	end

	local draggingWindow = false
	local dragStartMouse = Vector2.zero
	local dragStartCenter = Vector2.zero
	local activeDragInput = nil
	local minimized = false

	headerBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingWindow = true
			activeDragInput = input
			dragStartMouse = Vector2.new(input.Position.X, input.Position.Y)
			local curW = main.AbsoluteSize.X > 0 and main.AbsoluteSize.X or panelW
			local curH = main.AbsoluteSize.Y > 0 and main.AbsoluteSize.Y or panelH
			dragStartCenter = Vector2.new(
				main.AbsolutePosition.X + curW * main.AnchorPoint.X,
				main.AbsolutePosition.Y + curH * main.AnchorPoint.Y
			)
		end
	end)

	table.insert(State.UIConns, UserInputService.InputChanged:Connect(function(input)
		if not draggingWindow then return end
		if input == activeDragInput or input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStartMouse
			main.Position = UDim2.new(0, dragStartCenter.X + delta.X, 0, dragStartCenter.Y + delta.Y)
		end
	end))

	table.insert(State.UIConns, UserInputService.InputEnded:Connect(function(input)
		if draggingWindow and (input == activeDragInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			draggingWindow = false
			activeDragInput = nil
			clampMainPositionIfNeeded()
		end
	end))

	local tabsBar = Instance.new("Frame")
	tabsBar.Size = UDim2.new(1, -16, 0, 28)
	tabsBar.Position = UDim2.new(0, 8, 0, 36)
	tabsBar.BackgroundTransparency = 1
	tabsBar.Parent = main

	local pageContainer = Instance.new("Frame")
	pageContainer.Size = UDim2.new(1, -16, 1, -74)
	pageContainer.Position = UDim2.new(0, 8, 0, 70)
	pageContainer.BackgroundTransparency = 1
	pageContainer.Parent = main

	minBtn.MouseButton1Click:Connect(function()
		minimized = not minimized
		tabsBar.Visible = not minimized
		pageContainer.Visible = not minimized
		minBtn.Text = minimized and "+" or "-"
		main.Size = minimized and UDim2.new(0, panelW, 0, 34) or UDim2.new(0, panelW, 0, panelH)
		clampMainPositionIfNeeded()
	end)

	local tabDefs = {
		{ id = "Fruits", label = "Fruits" },
		{ id = "Combat", label = "Combat" },
		{ id = "Factory", label = "Factory" },
		{ id = "Islands", label = "Islands" },
		{ id = "Stock", label = "Stock" },
	}

	local tabButtons = {}
	local pages = {}

	local function selectTab(tabName)
		for id, page in pairs(pages) do
			page.Visible = (id == tabName)
		end
		for id, btn in pairs(tabButtons) do
			btn.BackgroundColor3 = (id == tabName) and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(34, 38, 48)
		end
	end

	local tabCount = #tabDefs
	local gap = 0.012
	local tabWidth = (1 - gap * (tabCount - 1)) / tabCount

	for idx, tDef in ipairs(tabDefs) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(tabWidth, 0, 1, 0)
		btn.Position = UDim2.new((idx - 1) * (tabWidth + gap), 0, 0, 0)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Text = tDef.label
		btn.Parent = tabsBar
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		tabButtons[tDef.id] = btn

		local page = Instance.new("Frame")
		page.Size = UDim2.new(1, 0, 1, 0)
		page.BackgroundTransparency = 1
		page.Visible = (idx == 1)
		page.Parent = pageContainer
		pages[tDef.id] = page

		btn.MouseButton1Click:Connect(function()
			selectTab(tDef.id)
		end)
	end

	local fruitsPage = pages.Fruits
	local combatPage = pages.Combat
	local factoryPage = pages.Factory
	local tpPage = pages.Islands
	local stockPage = pages.Stock

	-- ==================== ВКЛАДКА FRUITS ====================
	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, 0, 0, 18)
	statusLabel.Position = UDim2.new(0, 0, 0, 0)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Text = "Фруктов на карте: 0"
	statusLabel.TextColor3 = Color3.fromRGB(180, 190, 205)
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextSize = 12
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Parent = fruitsPage

	local distLabel = Instance.new("TextLabel")
	distLabel.Size = UDim2.new(1, 0, 0, 18)
	distLabel.Position = UDim2.new(0, 0, 0, 18)
	distLabel.BackgroundTransparency = 1
	distLabel.Text = "Дистанция: —"
	distLabel.TextColor3 = Color3.fromRGB(120, 220, 170)
	distLabel.Font = Enum.Font.GothamSemibold
	distLabel.TextSize = 12
	distLabel.TextXAlignment = Enum.TextXAlignment.Left
	distLabel.Parent = fruitsPage

	createSlider(fruitsPage, 40, Config.MinSpeed, Config.MaxSpeed, Config.TweenSpeed, 0, function(v)
		return "Скорость полёта: " .. v
	end, function(v)
		Config.TweenSpeed = v
	end)

	local flyBtn = Instance.new("TextButton")
	flyBtn.Size = UDim2.new(0.49, -2, 0, 28)
	flyBtn.Position = UDim2.new(0, 0, 0, 88)
	flyBtn.BackgroundColor3 = Color3.fromRGB(46, 139, 87)
	flyBtn.Text = "Лететь к фрукту"
	flyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	flyBtn.Font = Enum.Font.GothamSemibold
	flyBtn.TextSize = 12
	flyBtn.Parent = fruitsPage
	Instance.new("UICorner", flyBtn).CornerRadius = UDim.new(0, 6)

	local stopBtn = Instance.new("TextButton")
	stopBtn.Size = UDim2.new(0.49, -2, 0, 28)
	stopBtn.Position = UDim2.new(0.51, 2, 0, 88)
	stopBtn.BackgroundColor3 = Color3.fromRGB(155, 52, 52)
	stopBtn.Text = "Стоп полёт"
	stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	stopBtn.Font = Enum.Font.GothamSemibold
	stopBtn.TextSize = 12
	stopBtn.Parent = fruitsPage
	Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)

	local fruitEspBtn = Instance.new("TextButton")
	fruitEspBtn.Size = UDim2.new(0.49, -2, 0, 26)
	fruitEspBtn.Position = UDim2.new(0, 0, 0, 122)
	fruitEspBtn.Font = Enum.Font.GothamSemibold
	fruitEspBtn.TextSize = 11
	fruitEspBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	fruitEspBtn.Parent = fruitsPage
	Instance.new("UICorner", fruitEspBtn).CornerRadius = UDim.new(0, 6)

	local autoNearestBtn = Instance.new("TextButton")
	autoNearestBtn.Size = UDim2.new(0.49, -2, 0, 26)
	autoNearestBtn.Position = UDim2.new(0.51, 2, 0, 122)
	autoNearestBtn.Font = Enum.Font.GothamSemibold
	autoNearestBtn.TextSize = 11
	autoNearestBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	autoNearestBtn.Parent = fruitsPage
	Instance.new("UICorner", autoNearestBtn).CornerRadius = UDim.new(0, 6)

	local autoStoreBtn = Instance.new("TextButton")
	autoStoreBtn.Size = UDim2.new(1, 0, 0, 26)
	autoStoreBtn.Position = UDim2.new(0, 0, 0, 152)
	autoStoreBtn.Font = Enum.Font.GothamSemibold
	autoStoreBtn.TextSize = 11
	autoStoreBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	autoStoreBtn.Parent = fruitsPage
	Instance.new("UICorner", autoStoreBtn).CornerRadius = UDim.new(0, 6)

	local function refreshFruitEspBtn()
		fruitEspBtn.BackgroundColor3 = Config.FruitESP and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		fruitEspBtn.Text = "Fruit ESP: " .. (Config.FruitESP and "ON" or "OFF")
	end

	local function refreshAutoNearestBtn()
		autoNearestBtn.BackgroundColor3 = Config.AutoNearestFruit and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		autoNearestBtn.Text = "Ждать/Ближ: " .. (Config.AutoNearestFruit and "ON" or "OFF")
	end

	local function refreshAutoStoreBtn()
		autoStoreBtn.BackgroundColor3 = Config.AutoStoreFruit and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		autoStoreBtn.Text = "Auto Store Fruit: " .. (Config.AutoStoreFruit and "ON" or "OFF")
	end

	refreshFruitEspBtn()
	refreshAutoNearestBtn()
	refreshAutoStoreBtn()

	fruitEspBtn.MouseButton1Click:Connect(function()
		Config.FruitESP = not Config.FruitESP
		refreshFruitEspBtn()
		ESPModule.syncFruits(pGui)
		saveConfig()
	end)

	autoNearestBtn.MouseButton1Click:Connect(function()
		Config.AutoNearestFruit = not Config.AutoNearestFruit
		refreshAutoNearestBtn()
		saveConfig()
	end)

	autoStoreBtn.MouseButton1Click:Connect(function()
		Config.AutoStoreFruit = not Config.AutoStoreFruit
		refreshAutoStoreBtn()
		saveConfig()
		if Config.AutoStoreFruit then
			task.spawn(storeOwnedFruitsNow)
		end
	end)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, 0, 1, -186)
	scroll.Position = UDim2.new(0, 0, 0, 184)
	scroll.BackgroundColor3 = Color3.fromRGB(15, 17, 21)
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.Parent = fruitsPage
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
				safeCall(function() child:Destroy() end)
			end
		end
		table.clear(fruitButtons)

		if #State.SortedFruitNames == 0 then
			statusLabel.Text = Config.AutoNearestFruit and "Фруктов нет — жду спавн..." or "Фруктов на карте нет"
			scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
			return
		end

		local selInfo = State.SelectedFruit and State.ActiveFruits[State.SelectedFruit]
		statusLabel.Text = string.format("Фруктов: %d | Выбор: %s", #State.SortedFruitNames, (selInfo and selInfo.name) or (Config.AutoNearestFruit and "ближ." or "нет"))

		for i, key in ipairs(State.SortedFruitNames) do
			local info = State.ActiveFruits[key]
			local displayName = (info and info.name) or key
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -8, 0, 28)
			btn.LayoutOrder = i
			btn.Font = Enum.Font.Gotham
			btn.TextSize = 11
			btn.TextColor3 = Color3.fromRGB(240, 240, 240)
			btn.BackgroundColor3 = (State.SelectedFruit == key) and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(30, 34, 42)
			btn.Text = string.format("%s (%.0fm)", displayName, info and info.lastDist or 0)
			btn.Parent = scroll
			Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
			fruitButtons[key] = btn

			btn.MouseButton1Click:Connect(function()
				State.SelectedFruit = key
				if Config.AutoNearestFruit then
					Config.AutoNearestFruit = false
					refreshAutoNearestBtn()
					saveConfig()
				end
				lastRenderedSig = ""
				refreshFruitButtons()
				ESPModule.syncFruits(pGui)
			end)
		end

		scroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 8)
	end

	local function resumeFactoryIfEnabled()
		if not Config.AutoFactory then return end
		State.FactoryTarget = findFactoryTarget()
		local goalPos = getFactoryGoalPos(State.FactoryTarget)
		if not goalPos then return end
		State.FlightToken += 1
		local token = State.FlightToken
		State.FlyingToFruit = false
		State.FlyingToIsland = false
		State.FlyingToFactory = true
		State.LastFactoryScanTime = 0
		flyToPosition(goalPos, Vector3.new(0, 14, 0), true, function()
			if State.FlightToken == token then
				setNoclip(false)
			end
		end)
	end

	local function beginFlightToFruitEntry(key, entry, strictTarget)
		if not entry or not entry.instance or not entry.instance.Parent then return end
		State.FlightToken += 1
		local token = State.FlightToken
		State.FlyingToFactory = false
		State.FlyingToIsland = false
		State.FlyingToFruit = true

		local function finishFruitRun(statusText)
			State.FlyingToFruit = false
			if statusText then
				distLabel.Text = statusText
			end
			if Config.AutoFactory then
				resumeFactoryIfEnabled()
			elseif not (not strictTarget and Config.AutoNearestFruit) then
				cancelActiveTweenOnly()
				setNoclip(false)
			end
		end

		local function stepToFruit()
			if State.FlightToken ~= token or not State.FlyingToFruit then
				if State.FlightToken == token then
					setNoclip(false)
				end
				return
			end

			local currentEntry = State.ActiveFruits[key] or entry
			if not currentEntry or not currentEntry.instance or not currentEntry.instance.Parent or not isDevFruit(currentEntry.instance) then
				if not strictTarget and Config.AutoNearestFruit then
					local nearKey, nearEntry = getNearestFruitEntry()
					if nearKey and nearEntry then
						beginFlightToFruitEntry(nearKey, nearEntry, false)
						return
					end
				end
				finishFruitRun(Config.AutoFactory and "Фрукт взят — возвращаюсь на фабрику..." or "Фрукт исчез")
				return
			end

			local activePart = (currentEntry.part and currentEntry.part.Parent and currentEntry.part) or getDevFruitPart(currentEntry.instance)
			local fruitPos = (activePart and activePart.Position) or State.FruitESPFallbackPos[key]
			if not fruitPos then
				finishFruitRun("Фрукт исчез")
				return
			end

			local _, hrp = getCharacterParts()
			if not hrp then
				finishFruitRun(nil)
				return
			end

			local d = (fruitPos - hrp.Position).Magnitude
			if d <= 10 then
				cancelActiveTweenOnly()
				hrp.CFrame = CFrame.new(fruitPos + Vector3.new(0, 0.5, 0))
				if Config.AutoCollectFruit then
					safeInteract(currentEntry.instance, activePart)
					if typeof(firetouchinterest) == "function" then
						for _, p in ipairs(currentEntry.instance:GetDescendants()) do
							if p:IsA("BasePart") then
								safeCall(function()
									firetouchinterest(hrp, p, 0)
									firetouchinterest(hrp, p, 1)
								end)
							end
						end
					end
				end
				if Config.AutoStoreFruit then
					task.delay(0.35, storeOwnedFruitsNow)
				end
				task.wait(0.25)
				if not currentEntry.instance or not currentEntry.instance.Parent then
					finishFruitRun(Config.AutoFactory and "Фрукт взят — возвращаюсь на фабрику..." or "Фрукт подобран!")
				else
					stepToFruit()
				end
				return
			end

			flyToPosition(fruitPos, Vector3.new(0, 0.5, 0), false, stepToFruit)
		end

		stepToFruit()
	end

	stopBtn.MouseButton1Click:Connect(function()
		Config.AutoNearestFruit = false
		refreshAutoNearestBtn()
		saveConfig()
		stopFlight()
		distLabel.Text = "Дистанция: полёт остановлен"
	end)

	flyBtn.MouseButton1Click:Connect(function()
		scanDevFruitsNow()
		refreshFruitButtons()
		if State.SelectedFruit then
			local chosenEntry = State.ActiveFruits[State.SelectedFruit]
			if chosenEntry then
				beginFlightToFruitEntry(State.SelectedFruit, chosenEntry, not Config.AutoNearestFruit)
			else
				distLabel.Text = "Выбранный фрукт пропал с карты"
			end
			return
		end

		local nearKey, nearEntry = getNearestFruitEntry()
		if nearKey and nearEntry then
			beginFlightToFruitEntry(nearKey, nearEntry, false)
		else
			Config.AutoNearestFruit = true
			refreshAutoNearestBtn()
			saveConfig()
			distLabel.Text = "Фруктов нет — жду спавн ближайшего"
		end
	end)

	-- ==================== ВКЛАДКА COMBAT ====================
	local function makeCombatToggle(labelText, keyName, yPos)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 30)
		btn.Position = UDim2.new(0, 0, 0, yPos)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = combatPage
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		local function refresh()
			local active = Config[keyName]
			btn.BackgroundColor3 = active and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
			btn.Text = string.format("%s: %s", labelText, active and "ON" or "OFF")
		end
		refresh()

		btn.MouseButton1Click:Connect(function()
			Config[keyName] = not Config[keyName]
			refresh()
			saveConfig()
		end)
	end

	makeCombatToggle("Fast Attack", "FastAttack", 0)
	makeCombatToggle("Auto Buso", "AutoBuso", 36)

	createSlider(combatPage, 76, Config.MinAttackDelay, Config.MaxAttackDelay, Config.AttackDelay, 3, function(v)
		return string.format("Задержка атаки: %.3fs", v)
	end, function(v)
		Config.AttackDelay = v
	end)

	createSlider(combatPage, 126, Config.MinAttackRange, Config.MaxAttackRange, Config.AttackRange, 0, function(v)
		return string.format("Радиус атаки: %d", v)
	end, function(v)
		Config.AttackRange = v
	end)

	local locEspBtn = Instance.new("TextButton")
	locEspBtn.Size = UDim2.new(0.49, -2, 0, 28)
	locEspBtn.Position = UDim2.new(0, 0, 0, 174)
	locEspBtn.Font = Enum.Font.GothamSemibold
	locEspBtn.TextSize = 11
	locEspBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	locEspBtn.Parent = combatPage
	Instance.new("UICorner", locEspBtn).CornerRadius = UDim.new(0, 6)

	local dealerEspBtn = Instance.new("TextButton")
	dealerEspBtn.Size = UDim2.new(0.49, -2, 0, 28)
	dealerEspBtn.Position = UDim2.new(0.51, 2, 0, 174)
	dealerEspBtn.Font = Enum.Font.GothamSemibold
	dealerEspBtn.TextSize = 11
	dealerEspBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	dealerEspBtn.Parent = combatPage
	Instance.new("UICorner", dealerEspBtn).CornerRadius = UDim.new(0, 6)

	local gearEspBtn = Instance.new("TextButton")
	gearEspBtn.Size = UDim2.new(1, 0, 0, 26)
	gearEspBtn.Position = UDim2.new(0, 0, 0, 206)
	gearEspBtn.Font = Enum.Font.GothamSemibold
	gearEspBtn.TextSize = 11
	gearEspBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	gearEspBtn.Parent = combatPage
	Instance.new("UICorner", gearEspBtn).CornerRadius = UDim.new(0, 6)

	local function refreshExtraEspBtns()
		locEspBtn.BackgroundColor3 = Config.LocationESP and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		locEspBtn.Text = "Location ESP: " .. (Config.LocationESP and "ON" or "OFF")

		dealerEspBtn.BackgroundColor3 = Config.DealerESP and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		dealerEspBtn.Text = "Adv Dealer ESP: " .. (Config.DealerESP and "ON" or "OFF")

		gearEspBtn.BackgroundColor3 = Config.GearESP and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		gearEspBtn.Text = "Esp Gear: " .. (Config.GearESP and "ON" or "OFF")
	end
	refreshExtraEspBtns()

	locEspBtn.MouseButton1Click:Connect(function()
		Config.LocationESP = not Config.LocationESP
		refreshExtraEspBtns()
		ESPModule.syncLocations(pGui)
		saveConfig()
	end)

	dealerEspBtn.MouseButton1Click:Connect(function()
		Config.DealerESP = not Config.DealerESP
		refreshExtraEspBtns()
		ESPModule.syncDealers(pGui)
		saveConfig()
	end)

	gearEspBtn.MouseButton1Click:Connect(function()
		Config.GearESP = not Config.GearESP
		refreshExtraEspBtns()
		ESPModule.syncGears(pGui)
		saveConfig()
	end)

	local combatNote = Instance.new("TextLabel")
	combatNote.Size = UDim2.new(1, 0, 0, 42)
	combatNote.Position = UDim2.new(0, 0, 0, 238)
	combatNote.BackgroundColor3 = Color3.fromRGB(26, 29, 36)
	combatNote.TextColor3 = Color3.fromRGB(165, 175, 190)
	combatNote.Font = Enum.Font.Gotham
	combatNote.TextSize = 11
	combatNote.TextWrapped = true
	combatNote.Text = "Все ESP (Fruits, Gear, Locations, Dealers) собраны в ESPModule."
	combatNote.Parent = combatPage
	Instance.new("UICorner", combatNote).CornerRadius = UDim.new(0, 6)

	-- ==================== ВКЛАДКА FACTORY ====================
	local factoryStatusLabel = Instance.new("TextLabel")
	factoryStatusLabel.Size = UDim2.new(1, 0, 0, 22)
	factoryStatusLabel.Position = UDim2.new(0, 0, 0, 0)
	factoryStatusLabel.BackgroundTransparency = 1
	factoryStatusLabel.Text = State.FactoryStatusText
	factoryStatusLabel.TextColor3 = Color3.fromRGB(120, 220, 170)
	factoryStatusLabel.Font = Enum.Font.GothamSemibold
	factoryStatusLabel.TextSize = 12
	factoryStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
	factoryStatusLabel.Parent = factoryPage

	local autoFactoryBtn = Instance.new("TextButton")
	autoFactoryBtn.Size = UDim2.new(1, 0, 0, 32)
	autoFactoryBtn.Position = UDim2.new(0, 0, 0, 28)
	autoFactoryBtn.Font = Enum.Font.GothamBold
	autoFactoryBtn.TextSize = 12
	autoFactoryBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	autoFactoryBtn.Parent = factoryPage
	Instance.new("UICorner", autoFactoryBtn).CornerRadius = UDim.new(0, 6)

	local function refreshAutoFactoryBtn()
		autoFactoryBtn.BackgroundColor3 = Config.AutoFactory and Color3.fromRGB(46, 139, 87) or Color3.fromRGB(40, 44, 54)
		autoFactoryBtn.Text = "Автофарм фабрики: " .. (Config.AutoFactory and "ON" or "OFF")
	end
	refreshAutoFactoryBtn()

	autoFactoryBtn.MouseButton1Click:Connect(function()
		Config.AutoFactory = not Config.AutoFactory
		refreshAutoFactoryBtn()
		saveConfig()
		if Config.AutoFactory then
			local char = LocalPlayer.Character
			if char then
				equipWeaponByType(char, Config.FactoryWeaponType, true)
			end
			State.LastFactoryScanTime = 0
		elseif State.FlyingToFactory then
			stopFlight()
		end
	end)

	local weaponTitle = Instance.new("TextLabel")
	weaponTitle.Size = UDim2.new(1, 0, 0, 20)
	weaponTitle.Position = UDim2.new(0, 0, 0, 70)
	weaponTitle.BackgroundTransparency = 1
	weaponTitle.Text = "Оружие на фабрике:"
	weaponTitle.TextColor3 = Color3.fromRGB(235, 240, 250)
	weaponTitle.Font = Enum.Font.GothamSemibold
	weaponTitle.TextSize = 12
	weaponTitle.TextXAlignment = Enum.TextXAlignment.Left
	weaponTitle.Parent = factoryPage

	local weaponButtons = {}
	local weaponTypes = {
		{ id = "Melee", title = "Бой" },
		{ id = "Fruit", title = "Фрукт" },
		{ id = "Sword", title = "Меч" },
	}

	local function refreshWeaponButtons()
		for id, btn in pairs(weaponButtons) do
			btn.BackgroundColor3 = (Config.FactoryWeaponType == id) and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(34, 38, 48)
		end
	end

	for idx, wInfo in ipairs(weaponTypes) do
		local wBtn = Instance.new("TextButton")
		wBtn.Size = UDim2.new(0.31, 0, 0, 30)
		wBtn.Position = UDim2.new((idx - 1) * 0.345, 0, 0, 96)
		wBtn.Font = Enum.Font.GothamBold
		wBtn.TextSize = 12
		wBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		wBtn.Text = wInfo.title
		wBtn.Parent = factoryPage
		Instance.new("UICorner", wBtn).CornerRadius = UDim.new(0, 6)
		weaponButtons[wInfo.id] = wBtn

		wBtn.MouseButton1Click:Connect(function()
			Config.FactoryWeaponType = wInfo.id
			refreshWeaponButtons()
			saveConfig()
			local char = LocalPlayer.Character
			if char then
				equipWeaponByType(char, Config.FactoryWeaponType, true)
			end
		end)
	end
	refreshWeaponButtons()

	local factoryNote = Instance.new("TextLabel")
	factoryNote.Size = UDim2.new(1, 0, 0, 64)
	factoryNote.Position = UDim2.new(0, 0, 0, 140)
	factoryNote.BackgroundColor3 = Color3.fromRGB(26, 29, 36)
	factoryNote.TextColor3 = Color3.fromRGB(165, 175, 190)
	factoryNote.Font = Enum.Font.Gotham
	factoryNote.TextSize = 11
	factoryNote.TextWrapped = true
	factoryNote.Text = "На «Бой» берёт стиль боя, летит к фабрике, а при появлении фрукта летит за ним и возвращается."
	factoryNote.Parent = factoryPage
	Instance.new("UICorner", factoryNote).CornerRadius = UDim.new(0, 6)

	local autoRejoinBtn = Instance.new("TextButton")
	autoRejoinBtn.Size = UDim2.new(0.66, -2, 0, 28)
	autoRejoinBtn.Position = UDim2.new(0, 0, 0, 212)
	autoRejoinBtn.Font = Enum.Font.GothamSemibold
	autoRejoinBtn.TextSize = 11
	autoRejoinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	autoRejoinBtn.Parent = factoryPage
	Instance.new("UICorner", autoRejoinBtn).CornerRadius = UDim.new(0, 6)

	local rejoinNowBtn = Instance.new("TextButton")
	rejoinNowBtn.Size = UDim2.new(0.32, 0, 0, 28)
	rejoinNowBtn.Position = UDim2.new(0.68, 0, 0, 212)
	rejoinNowBtn.BackgroundColor3 = Color3.fromRGB(165, 95, 40)
	rejoinNowBtn.Font = Enum.Font.GothamBold
	rejoinNowBtn.TextSize = 11
	rejoinNowBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	rejoinNowBtn.Text = "Реджоин"
	rejoinNowBtn.Parent = factoryPage
	Instance.new("UICorner", rejoinNowBtn).CornerRadius = UDim.new(0, 6)

	local autoPiratesBtn = Instance.new("TextButton")
	autoPiratesBtn.Size = UDim2.new(1, 0, 0, 26)
	autoPiratesBtn.Position = UDim2.new(0, 0, 0, 244)
	autoPiratesBtn.Font = Enum.Font.GothamSemibold
	autoPiratesBtn.TextSize = 11
	autoPiratesBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	autoPiratesBtn.Parent = factoryPage
	Instance.new("UICorner", autoPiratesBtn).CornerRadius = UDim.new(0, 6)

	local function refreshAutoPiratesBtn()
		autoPiratesBtn.BackgroundColor3 = Config.AutoJoinPirates and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		autoPiratesBtn.Text = "Автовыбор Пиратов: " .. (Config.AutoJoinPirates and "ON" or "OFF")
	end
	refreshAutoPiratesBtn()

	autoPiratesBtn.MouseButton1Click:Connect(function()
		Config.AutoJoinPirates = not Config.AutoJoinPirates
		refreshAutoPiratesBtn()
		saveConfig()
		if Config.AutoJoinPirates then
			task.spawn(autoSelectPiratesTeam)
		end
	end)

	local rejoinTimerLabel = Instance.new("TextLabel")
	rejoinTimerLabel.Size = UDim2.new(1, 0, 0, 18)
	rejoinTimerLabel.Position = UDim2.new(0, 0, 0, 274)
	rejoinTimerLabel.BackgroundTransparency = 1
	rejoinTimerLabel.Text = "Перезаход: расчёт..."
	rejoinTimerLabel.TextColor3 = Color3.fromRGB(255, 210, 110)
	rejoinTimerLabel.Font = Enum.Font.GothamSemibold
	rejoinTimerLabel.TextSize = 11
	rejoinTimerLabel.TextXAlignment = Enum.TextXAlignment.Left
	rejoinTimerLabel.Parent = factoryPage

	local function refreshAutoRejoinBtn()
		autoRejoinBtn.BackgroundColor3 = Config.AutoRejoinEnabled and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		autoRejoinBtn.Text = string.format("Авто-реджоин (%dм): %s", tonumber(Config.RejoinAfterMinutes) or 120, Config.AutoRejoinEnabled and "ON" or "OFF")
	end
	refreshAutoRejoinBtn()

	autoRejoinBtn.MouseButton1Click:Connect(function()
		Config.AutoRejoinEnabled = not Config.AutoRejoinEnabled
		refreshAutoRejoinBtn()
		saveConfig()
	end)

	rejoinNowBtn.MouseButton1Click:Connect(function()
		rejoinTimerLabel.Text = "Перезахожу и ставлю скрипт в очередь..."
		task.spawn(triggerPrivateServerRejoin)
	end)

	-- ==================== ВКЛАДКА ISLANDS ====================
	local seaLabel = Instance.new("TextLabel")
	seaLabel.Size = UDim2.new(1, 0, 0, 20)
	seaLabel.Position = UDim2.new(0, 0, 0, 0)
	seaLabel.BackgroundTransparency = 1
	seaLabel.Text = "Море: " .. CurrentSeaInfo.label
	seaLabel.TextColor3 = Color3.fromRGB(255, 220, 90)
	seaLabel.Font = Enum.Font.GothamBold
	seaLabel.TextSize = 12
	seaLabel.TextXAlignment = Enum.TextXAlignment.Left
	seaLabel.Parent = tpPage

	local tpStatusLabel = Instance.new("TextLabel")
	tpStatusLabel.Size = UDim2.new(1, 0, 0, 18)
	tpStatusLabel.Position = UDim2.new(0, 0, 0, 20)
	tpStatusLabel.BackgroundTransparency = 1
	tpStatusLabel.Text = "Выбери остров для полёта"
	tpStatusLabel.TextColor3 = Color3.fromRGB(120, 220, 170)
	tpStatusLabel.Font = Enum.Font.GothamSemibold
	tpStatusLabel.TextSize = 11
	tpStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
	tpStatusLabel.Parent = tpPage

	local goIslandBtn = Instance.new("TextButton")
	goIslandBtn.Size = UDim2.new(0.49, -2, 0, 28)
	goIslandBtn.Position = UDim2.new(0, 0, 0, 44)
	goIslandBtn.BackgroundColor3 = Color3.fromRGB(46, 139, 87)
	goIslandBtn.Text = "Лететь к острову"
	goIslandBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	goIslandBtn.Font = Enum.Font.GothamSemibold
	goIslandBtn.TextSize = 12
	goIslandBtn.Parent = tpPage
	Instance.new("UICorner", goIslandBtn).CornerRadius = UDim.new(0, 6)

	local stopIslandBtn = Instance.new("TextButton")
	stopIslandBtn.Size = UDim2.new(0.49, -2, 0, 28)
	stopIslandBtn.Position = UDim2.new(0.51, 2, 0, 44)
	stopIslandBtn.BackgroundColor3 = Color3.fromRGB(155, 52, 52)
	stopIslandBtn.Text = "Стоп полёт"
	stopIslandBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	stopIslandBtn.Font = Enum.Font.GothamSemibold
	stopIslandBtn.TextSize = 12
	stopIslandBtn.Parent = tpPage
	Instance.new("UICorner", stopIslandBtn).CornerRadius = UDim.new(0, 6)

	local islandScroll = Instance.new("ScrollingFrame")
	islandScroll.Size = UDim2.new(1, 0, 1, -80)
	islandScroll.Position = UDim2.new(0, 0, 0, 78)
	islandScroll.BackgroundColor3 = Color3.fromRGB(15, 17, 21)
	islandScroll.BorderSizePixel = 0
	islandScroll.ScrollBarThickness = 5
	islandScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	islandScroll.Parent = tpPage
	Instance.new("UICorner", islandScroll).CornerRadius = UDim.new(0, 6)

	local islandLayout = Instance.new("UIListLayout")
	islandLayout.Padding = UDim.new(0, 4)
	islandLayout.SortOrder = Enum.SortOrder.LayoutOrder
	islandLayout.Parent = islandScroll

	local islandButtons = {}

	local function refreshIslandList()
		local seaKey, seaInfo = detectCurrentSea()
		CurrentSeaKey = seaKey
		CurrentSeaInfo = seaInfo
		seaLabel.Text = "Море: " .. seaInfo.label
		title.Text = buildHeaderText()

		for _, child in ipairs(islandScroll:GetChildren()) do
			if child:IsA("TextButton") then
				safeCall(function() child:Destroy() end)
			end
		end
		table.clear(islandButtons)

		local _, hrp = getCharacterParts()
		local hrpPos = hrp and hrp.Position or nil

		for i, isl in ipairs(getIslandList()) do
			local dText = ""
			if hrpPos then
				dText = string.format(" (%.0fm)", (isl.pos - hrpPos).Magnitude)
			end
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -8, 0, 28)
			btn.LayoutOrder = i
			btn.Font = Enum.Font.Gotham
			btn.TextSize = 11
			btn.TextColor3 = Color3.fromRGB(240, 240, 240)
			btn.BackgroundColor3 = (State.SelectedIsland == isl.name) and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(30, 34, 42)
			btn.Text = isl.name .. dText
			btn.Parent = islandScroll
			Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
			islandButtons[isl.name] = { button = btn, data = isl }

			btn.MouseButton1Click:Connect(function()
				State.SelectedIsland = isl.name
				tpStatusLabel.Text = "Выбран: " .. isl.name
				refreshIslandList()
			end)
		end

		islandScroll.CanvasSize = UDim2.new(0, 0, 0, islandLayout.AbsoluteContentSize.Y + 8)
	end

	goIslandBtn.MouseButton1Click:Connect(function()
		local isl = findIslandByName(State.SelectedIsland)
		if not isl then
			local list = getIslandList()
			isl = list[1]
			if isl then
				State.SelectedIsland = isl.name
			end
		end
		if isl then
			tpStatusLabel.Text = "Лечу к: " .. isl.name
			flyToIsland(isl, function()
				tpStatusLabel.Text = "Прилетел: " .. isl.name
			end)
		end
	end)

	stopIslandBtn.MouseButton1Click:Connect(function()
		stopFlight()
		tpStatusLabel.Text = "Полёт остановлен"
	end)

	refreshIslandList()

	-- ==================== ВКЛАДКА STOCK & SHOP ====================
	local prevFruitBtn = Instance.new("TextButton")
	prevFruitBtn.Size = UDim2.new(0.14, 0, 0, 28)
	prevFruitBtn.Position = UDim2.new(0, 0, 0, 0)
	prevFruitBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 50)
	prevFruitBtn.Text = "<"
	prevFruitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	prevFruitBtn.Font = Enum.Font.GothamBold
	prevFruitBtn.TextSize = 12
	prevFruitBtn.Parent = stockPage
	Instance.new("UICorner", prevFruitBtn).CornerRadius = UDim.new(0, 6)

	local shopPickerBtn = Instance.new("TextButton")
	shopPickerBtn.Size = UDim2.new(0.68, -6, 0, 28)
	shopPickerBtn.Position = UDim2.new(0.15, 3, 0, 0)
	shopPickerBtn.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
	shopPickerBtn.Text = "Fruit: " .. tostring(Config.SelectedShopFruit)
	shopPickerBtn.TextColor3 = Color3.fromRGB(255, 225, 110)
	shopPickerBtn.Font = Enum.Font.GothamSemibold
	shopPickerBtn.TextSize = 11
	shopPickerBtn.Parent = stockPage
	Instance.new("UICorner", shopPickerBtn).CornerRadius = UDim.new(0, 6)

	local nextFruitBtn = Instance.new("TextButton")
	nextFruitBtn.Size = UDim2.new(0.14, 0, 0, 28)
	nextFruitBtn.Position = UDim2.new(0.86, 0, 0, 0)
	nextFruitBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 50)
	nextFruitBtn.Text = ">"
	nextFruitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	nextFruitBtn.Font = Enum.Font.GothamBold
	nextFruitBtn.TextSize = 12
	nextFruitBtn.Parent = stockPage
	Instance.new("UICorner", nextFruitBtn).CornerRadius = UDim.new(0, 6)

	local shopListFrame = Instance.new("ScrollingFrame")
	shopListFrame.Size = UDim2.new(1, 0, 0, 128)
	shopListFrame.Position = UDim2.new(0, 0, 0, 32)
	shopListFrame.BackgroundColor3 = Color3.fromRGB(15, 17, 21)
	shopListFrame.BorderSizePixel = 0
	shopListFrame.ScrollBarThickness = 4
	shopListFrame.CanvasSize = UDim2.new(0, 0, 0, #SHOP_FRUITS * 28 + 8)
	shopListFrame.Visible = false
	shopListFrame.ZIndex = 6
	shopListFrame.Parent = stockPage
	Instance.new("UICorner", shopListFrame).CornerRadius = UDim.new(0, 6)

	local shopListLayout = Instance.new("UIListLayout")
	shopListLayout.Padding = UDim.new(0, 3)
	shopListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	shopListLayout.Parent = shopListFrame

	local shopStatusLabel = Instance.new("TextLabel")
	shopStatusLabel.Size = UDim2.new(1, 0, 0, 16)
	shopStatusLabel.Position = UDim2.new(0, 0, 0, 31)
	shopStatusLabel.BackgroundTransparency = 1
	shopStatusLabel.Text = State.ShopStatusText
	shopStatusLabel.TextColor3 = Color3.fromRGB(120, 220, 170)
	shopStatusLabel.Font = Enum.Font.GothamSemibold
	shopStatusLabel.TextSize = 11
	shopStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
	shopStatusLabel.Parent = stockPage

	local buyFruitBtn = Instance.new("TextButton")
	buyFruitBtn.Size = UDim2.new(0.49, -2, 0, 28)
	buyFruitBtn.Position = UDim2.new(0, 0, 0, 50)
	buyFruitBtn.BackgroundColor3 = Color3.fromRGB(46, 139, 87)
	buyFruitBtn.Text = "Купить фрукт"
	buyFruitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	buyFruitBtn.Font = Enum.Font.GothamBold
	buyFruitBtn.TextSize = 11
	buyFruitBtn.Parent = stockPage
	Instance.new("UICorner", buyFruitBtn).CornerRadius = UDim.new(0, 6)

	local refreshStockBtn = Instance.new("TextButton")
	refreshStockBtn.Size = UDim2.new(0.49, -2, 0, 28)
	refreshStockBtn.Position = UDim2.new(0.51, 2, 0, 50)
	refreshStockBtn.BackgroundColor3 = Color3.fromRGB(65, 110, 195)
	refreshStockBtn.Text = "Обновить сток"
	refreshStockBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	refreshStockBtn.Font = Enum.Font.GothamBold
	refreshStockBtn.TextSize = 11
	refreshStockBtn.Parent = stockPage
	Instance.new("UICorner", refreshStockBtn).CornerRadius = UDim.new(0, 6)

	local shopItemButtons = {}

	local function getShopFruitIndex(val)
		for idx, item in ipairs(SHOP_FRUITS) do
			if item == val then
				return idx
			end
		end
		return 1
	end

	local function syncShopSelectionUI()
		local cur = tostring(Config.SelectedShopFruit or SHOP_FRUITS[1])
		shopPickerBtn.Text = "Fruit: " .. cur
		shopStatusLabel.Text = State.ShopStatusText
		for fruitName, itemBtn in pairs(shopItemButtons) do
			if itemBtn and itemBtn.Parent then
				itemBtn.BackgroundColor3 = (fruitName == cur) and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(28, 32, 42)
			end
		end
	end

	for idx, fruitVal in ipairs(SHOP_FRUITS) do
		local itemBtn = Instance.new("TextButton")
		itemBtn.Size = UDim2.new(1, -8, 0, 24)
		itemBtn.LayoutOrder = idx
		itemBtn.Font = Enum.Font.Gotham
		itemBtn.TextSize = 11
		itemBtn.TextColor3 = Color3.fromRGB(240, 245, 255)
		itemBtn.BackgroundColor3 = (fruitVal == Config.SelectedShopFruit) and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(28, 32, 42)
		itemBtn.Text = fruitVal
		itemBtn.ZIndex = 7
		itemBtn.Parent = shopListFrame
		Instance.new("UICorner", itemBtn).CornerRadius = UDim.new(0, 5)
		shopItemButtons[fruitVal] = itemBtn

		itemBtn.MouseButton1Click:Connect(function()
			setSelectedShopFruit(fruitVal)
			shopListFrame.Visible = false
			syncShopSelectionUI()
		end)
	end
	shopListFrame.CanvasSize = UDim2.new(0, 0, 0, shopListLayout.AbsoluteContentSize.Y + 8)

	shopPickerBtn.MouseButton1Click:Connect(function()
		shopListFrame.Visible = not shopListFrame.Visible
	end)

	prevFruitBtn.MouseButton1Click:Connect(function()
		local idx = getShopFruitIndex(Config.SelectedShopFruit)
		local prevIdx = (idx <= 1) and #SHOP_FRUITS or (idx - 1)
		setSelectedShopFruit(SHOP_FRUITS[prevIdx])
		syncShopSelectionUI()
	end)

	nextFruitBtn.MouseButton1Click:Connect(function()
		local idx = getShopFruitIndex(Config.SelectedShopFruit)
		local nextIdx = (idx >= #SHOP_FRUITS) and 1 or (idx + 1)
		setSelectedShopFruit(SHOP_FRUITS[nextIdx])
		syncShopSelectionUI()
	end)

	syncShopSelectionUI()

	local stockScroll = Instance.new("ScrollingFrame")
	stockScroll.Size = UDim2.new(1, 0, 1, -84)
	stockScroll.Position = UDim2.new(0, 0, 0, 84)
	stockScroll.BackgroundColor3 = Color3.fromRGB(15, 17, 21)
	stockScroll.BorderSizePixel = 0
	stockScroll.ScrollBarThickness = 5
	stockScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	stockScroll.Parent = stockPage
	Instance.new("UICorner", stockScroll).CornerRadius = UDim.new(0, 6)

	local stockLabel = Instance.new("TextLabel")
	stockLabel.Size = UDim2.new(1, -12, 0, 200)
	stockLabel.Position = UDim2.new(0, 6, 0, 6)
	stockLabel.BackgroundTransparency = 1
	stockLabel.Text = State.StockText
	stockLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
	stockLabel.Font = Enum.Font.Code
	stockLabel.TextSize = 12
	stockLabel.TextWrapped = true
	stockLabel.TextXAlignment = Enum.TextXAlignment.Left
	stockLabel.TextYAlignment = Enum.TextYAlignment.Top
	stockLabel.Parent = stockScroll

	local function applyStockText(txt)
		stockLabel.Text = txt
		local lineCount = select(2, txt:gsub("\n", "\n")) + 1
		local neededH = math.max(lineCount * 18 + 16, 140)
		stockLabel.Size = UDim2.new(1, -12, 0, neededH)
		stockScroll.CanvasSize = UDim2.new(0, 0, 0, neededH + 16)
	end

	buyFruitBtn.MouseButton1Click:Connect(function()
		shopStatusLabel.Text = "Покупаю " .. tostring(Config.SelectedShopFruit) .. "..."
		task.spawn(function()
			local _, msg = buySelectedShopFruitNow()
			shopStatusLabel.Text = msg
		end)
	end)

	refreshStockBtn.MouseButton1Click:Connect(function()
		stockLabel.Text = "Обновление..."
		task.spawn(function()
			local txt = refreshFruitStockNow()
			applyStockText(txt)
		end)
	end)

	-- ==================== ОБЩИЙ ЦИКЛ ====================
	State.HeartbeatConn = RunService.Heartbeat:Connect(function()
		safeCall(function()
			if not screenGui.Parent then return end
			local now = os.clock()

			if State.PendingRescanAt and now >= State.PendingRescanAt then
				scanDevFruitsNow()
				refreshFruitButtons()
			elseif now - State.LastScanTime >= Config.FruitScanInterval then
				scanDevFruitsNow()
				refreshFruitButtons()
			end

			if Config.AutoFactory and not State.FlyingToFruit and not State.FlyingToIsland then
				local targetKey, targetEntry = nil, nil
				if State.SelectedFruit and State.ActiveFruits[State.SelectedFruit] then
					targetKey = State.SelectedFruit
					targetEntry = State.ActiveFruits[State.SelectedFruit]
				elseif Config.AutoNearestFruit then
					targetKey, targetEntry = getNearestFruitEntry()
				end
				if targetKey and targetEntry then
					beginFlightToFruitEntry(targetKey, targetEntry, State.SelectedFruit == targetKey and not Config.AutoNearestFruit)
				end
			end

			if Config.AutoStoreFruit and not State.IsStoringFruits and (now - State.LastStoreTime >= Config.StoreInterval) then
				State.LastStoreTime = now
				task.spawn(storeOwnedFruitsNow)
			end

			if not State.IsRefreshingStock and (now - State.LastStockTime >= Config.StockRefreshInterval) then
				State.LastStockTime = now
				task.spawn(function()
					local txt = refreshFruitStockNow()
					applyStockText(txt)
				end)
			end

			if Config.AutoFactory and (now - State.LastFactoryScanTime >= Config.FactoryScanInterval) then
				State.LastFactoryScanTime = now
				State.FactoryTarget = findFactoryTarget()
				local char, hrp = getCharacterParts()
				if char then
					equipWeaponByType(char, Config.FactoryWeaponType, false)
				end

				local goalPos = getFactoryGoalPos(State.FactoryTarget)
				if goalPos and hrp then
					local distToGoal = (goalPos - hrp.Position).Magnitude
					State.FactoryStatusText = State.FactoryTarget.part
						and string.format("Фабрика найдена (%.0fm)", distToGoal)
						or string.format("Полёт к фабрике (%.0fm)", distToGoal)

					if not State.FlyingToFruit and not State.FlyingToIsland then
						State.FlyingToFactory = true
						if distToGoal > 18 then
							flyToPosition(goalPos, Vector3.new(0, 14, 0), false, nil)
						end
					end
				else
					State.FactoryStatusText = "Фабрика: не найдена (ожидание)"
					if State.FlyingToFactory then
						stopFlight()
					end
				end
				factoryStatusLabel.Text = State.FactoryStatusText
			elseif not Config.AutoFactory then
				State.FactoryStatusText = "Фабрика: выключена"
				factoryStatusLabel.Text = State.FactoryStatusText
			end

			if now - State.LastDistTime >= Config.DistanceUpdateInterval then
				State.LastDistTime = now
				title.Text = buildHeaderText()

				local _, hrp = getCharacterParts()
				if hrp then
					for key, info in pairs(State.ActiveFruits) do
						local activePart = (info.part and info.part.Parent and info.part) or getDevFruitPart(info.instance)
						local fruitPos = (activePart and activePart.Position) or State.FruitESPFallbackPos[key]
						if fruitPos then
							local dist = (fruitPos - hrp.Position).Magnitude
							local prevDist = info.lastDist or 0
							info.lastDist = dist
							if math.abs(dist - prevDist) >= 2 then
								local btn = fruitButtons[key]
								if btn and btn.Parent then
									btn.Text = string.format("%s (%.0fm)", info.name or key, dist)
								end
							end
						end
					end

					if State.SelectedFruit and State.ActiveFruits[State.SelectedFruit] then
						local sel = State.ActiveFruits[State.SelectedFruit]
						distLabel.Text = string.format("Дистанция до %s: %.1f", sel.name or State.SelectedFruit, sel.lastDist)
					else
						local nearKey, nearEntry = getNearestFruitEntry()
						if nearKey and nearEntry then
							distLabel.Text = string.format("Ближайший %s: %.1f", nearEntry.name or nearKey, nearEntry.lastDist)
						else
							distLabel.Text = Config.AutoNearestFruit and "Дистанция: жду спавн..." or "Дистанция: —"
						end
					end

					if Config.AutoNearestFruit and not State.SelectedFruit and not State.FlyingToFactory and not State.FlyingToIsland then
						local nearKey, nearEntry = getNearestFruitEntry()
						if nearKey and nearEntry and not State.FlyingToFruit then
							beginFlightToFruitEntry(nearKey, nearEntry, false)
						end
					end

					if tpPage.Visible then
						for _, item in pairs(islandButtons) do
							if item.button and item.button.Parent and item.data then
								local d = (item.data.pos - hrp.Position).Magnitude
								item.button.Text = string.format("%s (%.0fm)", item.data.name, d)
							end
						end
					end
				end

				local limitSec = math.max(10, (tonumber(Config.RejoinAfterMinutes) or 120) * 60)
				local elapsed = now - State.SessionStartTime
				local left = math.max(0, math.floor(limitSec - elapsed))
				if Config.AutoRejoinEnabled then
					local lh = math.floor(left / 3600)
					local lm = math.floor((left % 3600) / 60)
					local ls = left % 60
					rejoinTimerLabel.Text = string.format("Перезаход через: %02d:%02d:%02d (queue_on_teleport)", lh, lm, ls)
					if elapsed >= limitSec and not State.IsRejoining then
						rejoinTimerLabel.Text = "2 часа прошли — перезахожу..."
						task.spawn(triggerPrivateServerRejoin)
					end
				else
					rejoinTimerLabel.Text = "Авто-перезаход выключен"
				end

				if Config.FruitESP then
					ESPModule.syncFruits(pGui)
				end
				if (Config.GearESP or Config.LocationESP or Config.DealerESP) and (now - (State.LastHeavyEspTime or 0) >= 2.0) then
					State.LastHeavyEspTime = now
					if Config.GearESP then ESPModule.syncGears(pGui) end
					if Config.LocationESP then ESPModule.syncLocations(pGui) end
					if Config.DealerESP then ESPModule.syncDealers(pGui) end
				end
			end
		end)
	end)

	scanDevFruitsNow()
	refreshFruitButtons()
	ESPModule.syncAll(pGui)

	task.spawn(function()
		local txt = refreshFruitStockNow()
		applyStockText(txt)
	end)

	if Config.AutoStoreFruit then
		task.spawn(storeOwnedFruitsNow)
	end
end

createTabbedUI()

-- ==================== ДОПОЛНИТЕЛЬНЫЕ ХЕЛПЕРЫ И ГОРЯЧИЕ КЛАВИШИ ====================
getgenv().FruitCombat = getgenv().FruitCombat or {}
getgenv().FruitCombat.StopFlight = stopFlight
getgenv().FruitCombat.ScanFruits = scanDevFruitsNow
getgenv().FruitCombat.RefreshStock = refreshFruitStockNow
getgenv().FruitCombat.BuyFruit = buySelectedShopFruitNow
getgenv().FruitCombat.StoreFruits = storeOwnedFruitsNow
getgenv().FruitCombat.RebuildUI = createTabbedUI
getgenv().FruitCombat.RejoinNow = triggerPrivateServerRejoin

TeleportService.TeleportInitFailed:Connect(function(player, teleportResult, errorMessage)
	if player == LocalPlayer then
		dismissErrorPromptIf773()
		if State.IsRejoining then
			warn("[Rejoin] TeleportInitFailed:", tostring(teleportResult), tostring(errorMessage))
			State.IsRejoining = false
			local waitSec = math.max(10, tonumber(Config.RetryDelaySeconds) or 25)
			task.wait(waitSec)
			RejoinAttemptGuard = false
			triggerPrivateServerRejoin()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.F8 then
		saveConfig()
		createTabbedUI()
	elseif input.KeyCode == Enum.KeyCode.F9 then
		stopFlight()
	end
end)

LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.5)
	local pGui = LocalPlayer:FindFirstChild("PlayerGui")
	if pGui then
		scanDevFruitsNow()
		ESPModule.syncAll(pGui)
	end
end)

saveConfig()
