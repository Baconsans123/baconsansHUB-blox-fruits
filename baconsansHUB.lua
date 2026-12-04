local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ==================== НАСТРОЙКИ ====================
local Config = {
	TweenSpeed = 280,
	MinSpeed = 50,
	MaxSpeed = 600,
	FruitScanInterval = 1.5,
	FactoryScanInterval = 1.5,
	StoreInterval = 2.0,
	DistanceUpdateInterval = 0.2,
	AttackDelay = 0.02,
	MinAttackDelay = 0.005,
	MaxAttackDelay = 0.50,
	AttackRange = 35,
	MinAttackRange = 10,
	MaxAttackRange = 70,
	NoCameraShake = true,
	FruitESP = true,
	AutoCollectFruit = true,
	AutoNearestFruit = false,
	AutoStoreFruit = true,
	FastAttack = true,
	AutoBuso = true,
	AutoFactory = false,
	FactoryWeaponType = "Melee", -- "Melee" | "Fruit" | "Sword"
}

local CONFIG_FILE = "FruitCombat_Config.json"
local SAVABLE_KEYS = {
	"TweenSpeed",
	"AttackDelay",
	"AttackRange",
	"NoCameraShake",
	"FruitESP",
	"AutoCollectFruit",
	"AutoNearestFruit",
	"AutoStoreFruit",
	"FastAttack",
	"AutoBuso",
	"AutoFactory",
	"FactoryWeaponType",
}

local function saveConfig()
	if typeof(writefile) ~= "function" then return end
	local payload = {}
	for _, k in ipairs(SAVABLE_KEYS) do
		payload[k] = Config[k]
	end
	pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(payload))
	end)
end

local function loadConfig()
	if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then return end
	local okExists, exists = pcall(isfile, CONFIG_FILE)
	if not okExists or not exists then return end

	local okRead, raw = pcall(readfile, CONFIG_FILE)
	if not okRead or type(raw) ~= "string" then return end

	local okDecode, data = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not okDecode or type(data) ~= "table" then return end

	for _, k in ipairs(SAVABLE_KEYS) do
		if data[k] ~= nil then
			Config[k] = data[k]
		end
	end

	Config.TweenSpeed = math.clamp(tonumber(Config.TweenSpeed) or 280, Config.MinSpeed, Config.MaxSpeed)
	Config.AttackDelay = math.clamp(tonumber(Config.AttackDelay) or 0.02, Config.MinAttackDelay, Config.MaxAttackDelay)
	Config.AttackRange = math.clamp(tonumber(Config.AttackRange) or 35, Config.MinAttackRange, Config.MaxAttackRange)
	if Config.FactoryWeaponType ~= "Melee" and Config.FactoryWeaponType ~= "Fruit" and Config.FactoryWeaponType ~= "Sword" then
		Config.FactoryWeaponType = "Melee"
	end
end

loadConfig()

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
	PendingRescanAt = nil,
	LastDistTime = 0,
	FruitESPGuis = {},
	FactoryStatusText = "Фабрика: ожидание",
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

local function canonicalFruitName(objOrRaw)
	local rawName = objOrRaw
	if typeof(objOrRaw) == "Instance" then
		local orig = objOrRaw:GetAttribute("OriginalName")
		if typeof(orig) == "string" and orig ~= "" then
			rawName = orig
		else
			rawName = objOrRaw.Name
		end
	end
	if typeof(rawName) ~= "string" then return "" end
	local s = rawName:gsub("^%s+", ""):gsub("%s+$", "")
	s = s:gsub("%s*%[?%-?%s*[Ff][Rr][Uu][Ii][Tt]%s*%]?%s*$", "")
	s = s:gsub("^%s*[Ff][Rr][Uu][Ii][Tt]%s*[%-:]?%s*", "")
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	return s
end

local function getTargetPart(obj)
	if not obj or not obj.Parent then return nil end
	if obj:IsA("BasePart") then
		return obj
	end
	if obj:IsA("Tool") then
		local handle = obj:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then return handle end
		for _, child in ipairs(obj:GetDescendants()) do
			if child:IsA("BasePart") then return child end
		end
	end
	if obj:IsA("Model") then
		if obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") then
			return obj.PrimaryPart
		end
		local handle = obj:FindFirstChild("Handle", true)
		if handle and handle:IsA("BasePart") then
			return handle
		end
		for _, child in ipairs(obj:GetDescendants()) do
			if child:IsA("BasePart") then return child end
		end
	end
	return nil
end

local function isExcludedName(name)
	local lower = string.lower(tostring(name or ""))
	return lower:find("dealer", 1, true)
		or lower:find("gacha", 1, true)
		or lower:find("shop", 1, true)
		or lower:find("npc", 1, true)
		or lower:find("quest", 1, true)
		or lower:find("remover", 1, true)
		or lower:find("boat", 1, true)
		or lower:find("ship", 1, true)
end

local function isInsidePlayerOrIgnoredRoot(obj)
	local enemies = Workspace:FindFirstChild("Enemies")
	local characters = Workspace:FindFirstChild("Characters")
	local ancestor = obj.Parent
	while ancestor and ancestor ~= Workspace do
		if ancestor == enemies or ancestor == characters then
			return true
		end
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
	if isInsidePlayerOrIgnoredRoot(obj) then return false end

	if obj:IsA("Tool") then
		local lower = string.lower(obj.Name)
		local tipLower = string.lower(tostring(obj.ToolTip or ""))
		local hasMarker = lower:find("fruit", 1, true) ~= nil
			or tipLower:find("fruit", 1, true) ~= nil
			or obj:FindFirstChild("EatRemote", true) ~= nil
			or obj:FindFirstChild("Fruit", true) ~= nil
			or obj:GetAttribute("OriginalName") ~= nil
		if hasMarker and getTargetPart(obj) ~= nil then
			return true
		end
		-- Если это свободно лежащий Tool в мире (не оружие боя и не меч)
		if obj.Parent == Workspace and getTargetPart(obj) ~= nil then
			local n = lower
			local looksLikeWeapon = n:find("sword", 1, true)
				or n:find("katana", 1, true)
				or n:find("blade", 1, true)
				or n:find("gun", 1, true)
				or n:find("rifle", 1, true)
				or n:find("pistol", 1, true)
				or n:find("combat", 1, true)
				or n:find("step", 1, true)
				or n:find("claw", 1, true)
				or n:find("karate", 1, true)
			if not looksLikeWeapon then
				return true
			end
		end
	end

	if obj:IsA("Model") then
		local lower = string.lower(obj.Name)
		if lower:find("fruit", 1, true) or obj:GetAttribute("OriginalName") ~= nil then
			return getTargetPart(obj) ~= nil
		end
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
	State.FlyingToFactory = false
	State.FlyingToIsland = false
	State.LastTweenGoal = nil
	if State.CurrentTween then
		pcall(function() State.CurrentTween:Cancel() end)
		State.CurrentTween = nil
	end
	setNoclip(false)
end

local function flyToPosition(targetPos, offsetVec, forceRestart, onDone)
	local _, hrp, hum = getCharacterParts()
	if not hrp or not hum or hum.Health <= 0 then return end

	local goalPos = targetPos + (offsetVec or Vector3.new(0, 2, 0))

	if not forceRestart and State.CurrentTween and State.LastTweenGoal then
		if (goalPos - State.LastTweenGoal).Magnitude < 2.5 then
			return
		end
	end

	if State.CurrentTween then
		pcall(function() State.CurrentTween:Cancel() end)
		State.CurrentTween = nil
	end

	setNoclip(true)
	State.LastTweenGoal = goalPos

	local dist = (goalPos - hrp.Position).Magnitude
	local duration = math.max(dist / math.max(Config.TweenSpeed, 50), 0.08)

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

local function safeInteract(obj, part)
	if not obj then return end
	local prompt = obj:FindFirstChildOfClass("ProximityPrompt") or (part and part:FindFirstChildOfClass("ProximityPrompt"))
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
	local click = obj:FindFirstChildOfClass("ClickDetector") or (part and part:FindFirstChildOfClass("ClickDetector"))
	if click then
		pcall(function()
			if fireclickdetector then
				fireclickdetector(click)
			end
		end)
	end
	local _, hrp = getCharacterParts()
	if hrp and part and part:IsA("BasePart") and typeof(firetouchinterest) == "function" then
		pcall(function()
			firetouchinterest(hrp, part, 0)
			task.wait(0.05)
			firetouchinterest(hrp, part, 1)
		end)
	end
end

-- ==================== АВТОРАСПОЗНАВАНИЕ МОРЯ И ПОЛЁТ НА ОСТРОВА ====================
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
	return info.islands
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
	if not hrp or not hum or hum.Health <= 0 then return false end

	State.FlyingToFruit = false
	State.FlyingToFactory = false
	State.FlyingToIsland = true

	flyToPosition(island.pos, Vector3.new(0, 8, 0), true, function()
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
	local clean = canonicalFruitName(item)
	if clean ~= "" then
		return clean .. " Fruit"
	end
	return item.Name
end

local function storeOwnedFruitsNow()
	if not Config.AutoStoreFruit then return end
	local commF = getCommF()
	if not commF then return end

	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if not backpack then return end

	for _, item in ipairs(backpack:GetChildren()) do
		if isPlayerFruitTool(item) and item.Parent == backpack then
			local storeKey = getFruitStoreKey(item)
			pcall(function()
				commF:InvokeServer("StoreFruit", storeKey, item)
			end)
			task.wait(0.12)
		end
	end
end

-- ==================== ВЫБОР ОРУЖИЯ ДЛЯ ФАБРИКИ / БОЯ ====================
local SWORD_NAMES = {
	"Katana", "Cutlass", "Dual Katana", "Iron Mace", "Shark Saw", "Triple Katana",
	"Twin Hooks", "Pipe", "Bisento", "Dual-Headed Blade", "Dragon Trident",
	"Jitte", "Longsword", "Rengoku", "Saber", "Saddi", "Shisui", "Tushita",
	"Wando", "Yama", "Buddy Sword", "Canvander", "Midnight Blade", "Pole",
	"Spikey Trident", "Cursed Dual Katana", "Hallow Scythe", "Shark Anchor",
	"Fox Lamp", "True Triple Katana",
}

local function classifyTool(tool)
	if not tool or not tool:IsA("Tool") then return "Other" end
	local nameLower = string.lower(tool.Name)
	local tip = tostring(tool.ToolTip or "")
	local tipLower = string.lower(tip)

	if tipLower:find("fruit", 1, true) or tool:FindFirstChild("EatRemote") or nameLower:find("fruit", 1, true) then
		return "Fruit"
	end

	if tipLower:find("sword", 1, true) or nameLower:find("sword", 1, true) or nameLower:find("katana", 1, true) or nameLower:find("blade", 1, true) or nameLower:find("trident", 1, true) or nameLower:find("scythe", 1, true) or nameLower:find("anchor", 1, true) then
		return "Sword"
	end

	for _, sName in ipairs(SWORD_NAMES) do
		if string.lower(sName) == nameLower then
			return "Sword"
		end
	end

	if tipLower:find("melee", 1, true) or tipLower:find("fighting", 1, true) or nameLower:find("combat", 1, true) or nameLower:find("step", 1, true) or nameLower:find("claw", 1, true) or nameLower:find("karate", 1, true) or nameLower:find("dragon", 1, true) or nameLower:find("sanguine", 1, true) or nameLower:find("godhuman", 1, true) then
		return "Melee"
	end

	return "Melee"
end

local function equipWeaponByType(char, weaponType)
	if not char or not weaponType then return nil end
	local current = char:FindFirstChildOfClass("Tool")
	if current and classifyTool(current) == weaponType then
		return current
	end

	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if not backpack then return current end

	for _, item in ipairs(backpack:GetChildren()) do
		if item:IsA("Tool") and classifyTool(item) == weaponType then
			pcall(function()
				item.Parent = char
			end)
			return item
		end
	end

	return current
end

-- ==================== СКАНИРОВАНИЕ ФРУКТОВ БЕЗ ДУБЛЕЙ ====================
local function registerFruit(obj, nextMap, hrpPos)
	if not isFruitInstance(obj) then return end
	local part = getTargetPart(obj)
	local cleanName = canonicalFruitName(obj)
	if not part or cleanName == "" then return end

	local dist = hrpPos and (part.Position - hrpPos).Magnitude or 0
	local existing = nextMap[cleanName]
	if not existing or dist < existing.lastDist then
		nextMap[cleanName] = {
			instance = obj,
			part = part,
			lastDist = dist,
			id = tostring(obj:GetDebugId()),
		}
	end
end

local function getNearestFruitEntry()
	local bestName, bestInfo = nil, nil
	for name, info in pairs(State.ActiveFruits) do
		if info.part and info.part.Parent then
			if not bestInfo or info.lastDist < bestInfo.lastDist then
				bestName = name
				bestInfo = info
			end
		end
	end
	return bestName, bestInfo
end

local function scanFruitsNow()
	local _, hrp = getCharacterParts()
	local hrpPos = hrp and hrp.Position or nil

	local nextMap = {}
	local nextNames = {}

	local enemies = Workspace:FindFirstChild("Enemies")
	local characters = Workspace:FindFirstChild("Characters")

	for _, desc in ipairs(Workspace:GetDescendants()) do
		if (desc:IsA("Tool") or desc:IsA("Model")) then
			if not isInsidePlayerOrIgnoredRoot(desc) then
				-- пропускаем всё внутри Enemies и Characters
				local skip = false
				local p = desc
				while p and p ~= Workspace do
					if p == enemies or p == characters then
						skip = true
						break
					end
					p = p.Parent
				end
				if not skip then
					registerFruit(desc, nextMap, hrpPos)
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
	State.PendingRescanAt = nil

	if State.SelectedFruit and not State.ActiveFruits[State.SelectedFruit] then
		State.SelectedFruit = nil
		if State.FlyingToFruit and not Config.AutoNearestFruit then
			stopFlight()
		end
	end

	return nextMap, nextNames
end

local function debugDumpWorldFruits()
	print("=== [FruitScanner Debug] Поиск Tool/Model в Workspace ===")
	local enemies = Workspace:FindFirstChild("Enemies")
	local characters = Workspace:FindFirstChild("Characters")
	local found = 0

	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("Tool") or desc:IsA("Model") then
			local inIgnored = false
			local p = desc
			while p and p ~= Workspace do
				if p == enemies or p == characters or (p:IsA("Model") and Players:GetPlayerFromCharacter(p)) then
					inIgnored = true
					break
				end
				p = p.Parent
			end

			if not inIgnored then
				local nLower = string.lower(desc.Name)
				local hasFruitWord = nLower:find("fruit", 1, true) ~= nil
				local hasEat = desc:FindFirstChild("EatRemote", true) ~= nil
				local orig = desc:GetAttribute("OriginalName")
				if desc:IsA("Tool") or hasFruitWord or hasEat or orig ~= nil then
					found += 1
					local part = getTargetPart(desc)
					local posStr = part and string.format("%.0f, %.0f, %.0f", part.Position.X, part.Position.Y, part.Position.Z) or "no part"
					print(string.format("[%d] (%s) Name='%s' | Orig='%s' | EatRemote=%s | Pos=(%s) | Path=%s",
						found, desc.ClassName, desc.Name, tostring(orig), tostring(hasEat), posStr, desc:GetFullName()))
				end
			end
		end
	end
	if found == 0 then
		print("Ничего похожего на фрукты/инструменты вне игроков и NPC не найдено.")
	end
end

local function scheduleRescan(delaySec)
	local targetTime = os.clock() + (delaySec or 0.25)
	if not State.PendingRescanAt or targetTime < State.PendingRescanAt then
		State.PendingRescanAt = targetTime
	end
end

Workspace.ChildAdded:Connect(function(child)
	if child then
		scheduleRescan(0.2)
	end
end)

Workspace.ChildRemoved:Connect(function(child)
	if child then
		scheduleRescan(0.2)
	end
end)

-- ==================== ПОИСК И АВТОФАРМ ФАБРИКИ ====================
local function findFactoryTarget()
	local _, hrp = getCharacterParts()
	local hrpPos = hrp and hrp.Position or nil
	local bestObj, bestPart, bestDist = nil, nil, math.huge

	local candidates = {}
	local mapFolder = Workspace:FindFirstChild("Map")
	if mapFolder then
		for _, child in ipairs(mapFolder:GetChildren()) do
			local lower = string.lower(child.Name)
			if lower:find("factory", 1, true) then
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
		local corePart = nil
		for _, desc in ipairs(root:GetDescendants()) do
			if desc:IsA("BasePart") then
				local dLower = string.lower(desc.Name)
				if dLower == "core" or dLower == "factorycore" or dLower:find("core", 1, true) then
					corePart = desc
					break
				end
			end
		end

		if not corePart then
			corePart = getTargetPart(root)
		end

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
		}
	end
	return nil
end

-- ==================== ESP ТОЛЬКО НА ФРУКТЫ ====================
local function clearFruitESP()
	for key, gui in pairs(State.FruitESPGuis) do
		pcall(function() gui:Destroy() end)
		State.FruitESPGuis[key] = nil
	end
end

local function createFruitBillboard(adornee, text, pGui)
	if not adornee or not adornee.Parent then return nil end
	local bg = Instance.new("BillboardGui")
	bg.Name = "FruitESP_Billboard"
	bg.Adornee = adornee
	bg.Size = UDim2.new(0, 180, 0, 34)
	bg.StudsOffset = Vector3.new(0, 2.5, 0)
	bg.AlwaysOnTop = true
	bg.Enabled = true
	bg.MaxDistance = 10000

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Color3.fromRGB(255, 225, 80)
	lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	lbl.TextStrokeTransparency = 0.1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.Parent = bg

	bg.Parent = pGui
	return bg
end

local function syncFruitESP(pGui)
	if not pGui then return end
	if not Config.FruitESP then
		clearFruitESP()
		return
	end

	local validIds = {}
	for name, info in pairs(State.ActiveFruits) do
		if info.part and info.part.Parent then
			local key = info.id or name
			validIds[key] = true
			local txt = string.format("%s [%.0fm]", name, info.lastDist or 0)
			local existing = State.FruitESPGuis[key]
			if not existing or not existing.Parent then
				State.FruitESPGuis[key] = createFruitBillboard(info.part, txt, pGui)
			else
				existing.Enabled = true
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

	for key, gui in pairs(State.FruitESPGuis) do
		if not validIds[key] then
			pcall(function() gui:Destroy() end)
			State.FruitESPGuis[key] = nil
		end
	end
end

-- ==================== КАМЕРА, ФАБРИКА И FAST ATTACK (БЕЗ МАГНИТА) ====================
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

local function ensureBuso(char)
	if not Config.AutoBuso or not char then return end
	if not char:FindFirstChild("HasBuso") then
		local commF = getCommF()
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

	if Config.AutoFactory and State.FactoryTarget and State.FactoryTarget.part and State.FactoryTarget.part.Parent then
		if (State.FactoryTarget.part.Position - hrp.Position).Magnitude <= maxRange then
			table.insert(targets, { State.FactoryTarget.instance, State.FactoryTarget.part })
		end
	end

	return targets
end

local function executeFastAttackCycle()
	local char, hrp, hum = getCharacterParts()
	if not char or not hrp or not hum or hum.Health <= 0 then return end

	ensureBuso(char)

	if not Config.FastAttack then return end

	local tool = char:FindFirstChildOfClass("Tool")
	if Config.AutoFactory and State.FactoryTarget and State.FactoryTarget.part and State.FactoryTarget.part.Parent then
		if (State.FactoryTarget.part.Position - hrp.Position).Magnitude <= (Config.AttackRange + 25) then
			tool = equipWeaponByType(char, Config.FactoryWeaponType) or tool
		end
	end

	if not tool then return end

	local targets = collectHitParts(hrp, Config.AttackRange)
	if #targets == 0 then return end

	local regAttack, regHit = findNetRemotes()
	if regAttack and regHit and regAttack:IsA("RemoteEvent") and regHit:IsA("RemoteEvent") then
		pcall(function()
			regAttack:FireServer(Config.AttackDelay)
			regHit:FireServer(targets[1][2], targets)
		end)
	end

	pcall(function()
		tool:Activate()
	end)
end

do
	task.spawn(function()
		while true do
			local delaySec = math.clamp(tonumber(Config.AttackDelay) or 0.02, Config.MinAttackDelay, Config.MaxAttackDelay)
			if delaySec <= 0.016 then
				RunService.Heartbeat:Wait()
			else
				task.wait(delaySec)
			end
			if Config.FastAttack or Config.AutoBuso then
				pcall(executeFastAttackCycle)
			end
		end
	end)

	RunService.Heartbeat:Connect(function()
		if Config.FastAttack or Config.NoCameraShake then
			stopCameraShake()
		end
	end)
end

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

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			applyFromX(input.Position.X)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			saveConfig()
		end
	end)
end

-- ==================== ИНТЕРФЕЙС С ВКЛАДКАМИ ====================
local function createTabbedUI()
	local pGui = LocalPlayer:WaitForChild("PlayerGui")
	local old = pGui:FindFirstChild("FruitCombatTabbedMenu")
	if old then old:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FruitCombatTabbedMenu"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = pGui

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 352, 0, 474)
	main.Position = UDim2.new(0, 20, 0.5, -237)
	main.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
	main.BorderSizePixel = 0
	main.Active = true
	main.Draggable = true
	main.Parent = screenGui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -16, 0, 24)
	title.Position = UDim2.new(0, 8, 0, 6)
	title.BackgroundTransparency = 1
	title.Text = "Fruits, Combat, Factory & Fly | " .. CurrentSeaKey
	title.TextColor3 = Color3.fromRGB(255, 220, 90)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 12
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = main

	local tabsBar = Instance.new("Frame")
	tabsBar.Size = UDim2.new(1, -16, 0, 28)
	tabsBar.Position = UDim2.new(0, 8, 0, 34)
	tabsBar.BackgroundTransparency = 1
	tabsBar.Parent = main

	local fruitsTabBtn = Instance.new("TextButton")
	fruitsTabBtn.Size = UDim2.new(0.24, 0, 1, 0)
	fruitsTabBtn.Position = UDim2.new(0, 0, 0, 0)
	fruitsTabBtn.Font = Enum.Font.GothamBold
	fruitsTabBtn.TextSize = 11
	fruitsTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	fruitsTabBtn.Text = "Fruits"
	fruitsTabBtn.Parent = tabsBar
	Instance.new("UICorner", fruitsTabBtn).CornerRadius = UDim.new(0, 6)

	local combatTabBtn = Instance.new("TextButton")
	combatTabBtn.Size = UDim2.new(0.24, 0, 1, 0)
	combatTabBtn.Position = UDim2.new(0.253, 0, 0, 0)
	combatTabBtn.Font = Enum.Font.GothamBold
	combatTabBtn.TextSize = 11
	combatTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	combatTabBtn.Text = "Combat"
	combatTabBtn.Parent = tabsBar
	Instance.new("UICorner", combatTabBtn).CornerRadius = UDim.new(0, 6)

	local factoryTabBtn = Instance.new("TextButton")
	factoryTabBtn.Size = UDim2.new(0.24, 0, 1, 0)
	factoryTabBtn.Position = UDim2.new(0.506, 0, 0, 0)
	factoryTabBtn.Font = Enum.Font.GothamBold
	factoryTabBtn.TextSize = 11
	factoryTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	factoryTabBtn.Text = "Factory"
	factoryTabBtn.Parent = tabsBar
	Instance.new("UICorner", factoryTabBtn).CornerRadius = UDim.new(0, 6)

	local tpTabBtn = Instance.new("TextButton")
	tpTabBtn.Size = UDim2.new(0.24, 0, 1, 0)
	tpTabBtn.Position = UDim2.new(0.76, 0, 0, 0)
	tpTabBtn.Font = Enum.Font.GothamBold
	tpTabBtn.TextSize = 11
	tpTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	tpTabBtn.Text = "Islands"
	tpTabBtn.Parent = tabsBar
	Instance.new("UICorner", tpTabBtn).CornerRadius = UDim.new(0, 6)

	local fruitsPage = Instance.new("Frame")
	fruitsPage.Size = UDim2.new(1, -16, 1, -72)
	fruitsPage.Position = UDim2.new(0, 8, 0, 68)
	fruitsPage.BackgroundTransparency = 1
	fruitsPage.Visible = true
	fruitsPage.Parent = main

	local combatPage = Instance.new("Frame")
	combatPage.Size = UDim2.new(1, -16, 1, -72)
	combatPage.Position = UDim2.new(0, 8, 0, 68)
	combatPage.BackgroundTransparency = 1
	combatPage.Visible = false
	combatPage.Parent = main

	local factoryPage = Instance.new("Frame")
	factoryPage.Size = UDim2.new(1, -16, 1, -72)
	factoryPage.Position = UDim2.new(0, 8, 0, 68)
	factoryPage.BackgroundTransparency = 1
	factoryPage.Visible = false
	factoryPage.Parent = main

	local tpPage = Instance.new("Frame")
	tpPage.Size = UDim2.new(1, -16, 1, -72)
	tpPage.Position = UDim2.new(0, 8, 0, 68)
	tpPage.BackgroundTransparency = 1
	tpPage.Visible = false
	tpPage.Parent = main

	local function selectTab(tabName)
		fruitsPage.Visible = (tabName == "Fruits")
		combatPage.Visible = (tabName == "Combat")
		factoryPage.Visible = (tabName == "Factory")
		tpPage.Visible = (tabName == "Islands")

		fruitsTabBtn.BackgroundColor3 = (tabName == "Fruits") and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(34, 38, 48)
		combatTabBtn.BackgroundColor3 = (tabName == "Combat") and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(34, 38, 48)
		factoryTabBtn.BackgroundColor3 = (tabName == "Factory") and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(34, 38, 48)
		tpTabBtn.BackgroundColor3 = (tabName == "Islands") and Color3.fromRGB(70, 115, 200) or Color3.fromRGB(34, 38, 48)
	end
	selectTab("Fruits")

	fruitsTabBtn.MouseButton1Click:Connect(function() selectTab("Fruits") end)
	combatTabBtn.MouseButton1Click:Connect(function() selectTab("Combat") end)
	factoryTabBtn.MouseButton1Click:Connect(function() selectTab("Factory") end)
	tpTabBtn.MouseButton1Click:Connect(function() selectTab("Islands") end)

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
	autoStoreBtn.Size = UDim2.new(0.46, -2, 0, 26)
	autoStoreBtn.Position = UDim2.new(0, 0, 0, 152)
	autoStoreBtn.Font = Enum.Font.GothamSemibold
	autoStoreBtn.TextSize = 11
	autoStoreBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	autoStoreBtn.Parent = fruitsPage
	Instance.new("UICorner", autoStoreBtn).CornerRadius = UDim.new(0, 6)

	local rescanBtn = Instance.new("TextButton")
	rescanBtn.Size = UDim2.new(0.27, -2, 0, 26)
	rescanBtn.Position = UDim2.new(0.47, 0, 0, 152)
	rescanBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 66)
	rescanBtn.Text = "Скан"
	rescanBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	rescanBtn.Font = Enum.Font.GothamSemibold
	rescanBtn.TextSize = 11
	rescanBtn.Parent = fruitsPage
	Instance.new("UICorner", rescanBtn).CornerRadius = UDim.new(0, 6)

	local debugLogBtn = Instance.new("TextButton")
	debugLogBtn.Size = UDim2.new(0.25, 0, 0, 26)
	debugLogBtn.Position = UDim2.new(0.75, 0, 0, 152)
	debugLogBtn.BackgroundColor3 = Color3.fromRGB(68, 60, 110)
	debugLogBtn.Text = "Лог F9"
	debugLogBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	debugLogBtn.Font = Enum.Font.GothamSemibold
	debugLogBtn.TextSize = 11
	debugLogBtn.Parent = fruitsPage
	Instance.new("UICorner", debugLogBtn).CornerRadius = UDim.new(0, 6)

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
		autoStoreBtn.Text = "Store Fruit: " .. (Config.AutoStoreFruit and "ON" or "OFF")
	end

	refreshFruitEspBtn()
	refreshAutoNearestBtn()
	refreshAutoStoreBtn()

	fruitEspBtn.MouseButton1Click:Connect(function()
		Config.FruitESP = not Config.FruitESP
		refreshFruitEspBtn()
		syncFruitESP(pGui)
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
				child:Destroy()
			end
		end
		table.clear(fruitButtons)

		if #State.SortedFruitNames == 0 then
			statusLabel.Text = Config.AutoNearestFruit and "На сервере фруктов нет — жду..." or "На сервере фруктов нет"
			scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
			return
		end

		statusLabel.Text = string.format("Фруктов: %d | Выбор: %s", #State.SortedFruitNames, State.SelectedFruit or (Config.AutoNearestFruit and "ближ." or "нет"))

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
				if Config.AutoNearestFruit then
					Config.AutoNearestFruit = false
					refreshAutoNearestBtn()
					saveConfig()
				end
				lastRenderedSig = ""
				refreshFruitButtons()
			end)
		end

		scroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 8)
	end

	rescanBtn.MouseButton1Click:Connect(function()
		scanFruitsNow()
		lastRenderedSig = ""
		refreshFruitButtons()
		syncFruitESP(pGui)
		if #State.SortedFruitNames == 0 then
			distLabel.Text = "Свободных фруктов на сервере нет"
		else
			distLabel.Text = "Найдено фруктов: " .. #State.SortedFruitNames
		end
	end)

	debugLogBtn.MouseButton1Click:Connect(function()
		debugDumpWorldFruits()
		distLabel.Text = "Лог выведен в консоль (F9)"
	end)

	local function beginFlightToFruitEntry(name, entry, strictTarget)
		if not entry or not entry.part or not entry.part.Parent then return end
		State.FlyingToFactory = false
		State.FlyingToIsland = false
		State.FlyingToFruit = true

		local function stepToFruit()
			if not State.FlyingToFruit then
				setNoclip(false)
				return
			end
			local currentEntry = State.ActiveFruits[name] or entry
			if not currentEntry or not currentEntry.part or not currentEntry.part.Parent then
				if not strictTarget and Config.AutoNearestFruit then
					local nearName, nearEntry = getNearestFruitEntry()
					if nearName and nearEntry then
						beginFlightToFruitEntry(nearName, nearEntry, false)
						return
					end
				end
				stopFlight()
				distLabel.Text = (not strictTarget and Config.AutoNearestFruit) and "Фрукт взят — жду новый..." or "Фрукт исчез"
				return
			end

			local _, hrp = getCharacterParts()
			if not hrp then return end

			local d = (currentEntry.part.Position - hrp.Position).Magnitude
			if d <= 8 then
				if Config.AutoCollectFruit then
					safeInteract(currentEntry.instance, currentEntry.part)
				end
				if Config.AutoStoreFruit then
					task.delay(0.3, storeOwnedFruitsNow)
				end
				stopFlight()
				distLabel.Text = "Прилетел к фрукту"
				return
			end

			flyToPosition(currentEntry.part.Position, Vector3.new(0, 1.5, 0), true, stepToFruit)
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
		if State.SelectedFruit then
			local chosenEntry = State.ActiveFruits[State.SelectedFruit]
			if chosenEntry then
				beginFlightToFruitEntry(State.SelectedFruit, chosenEntry, not Config.AutoNearestFruit)
			else
				distLabel.Text = "Выбранный фрукт пропал с карты"
			end
			return
		end

		local nearName, nearEntry = getNearestFruitEntry()
		if nearName and nearEntry then
			beginFlightToFruitEntry(nearName, nearEntry, false)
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

	local combatNote = Instance.new("TextLabel")
	combatNote.Size = UDim2.new(1, 0, 0, 48)
	combatNote.Position = UDim2.new(0, 0, 0, 178)
	combatNote.BackgroundColor3 = Color3.fromRGB(26, 29, 36)
	combatNote.TextColor3 = Color3.fromRGB(165, 175, 190)
	combatNote.Font = Enum.Font.Gotham
	combatNote.TextSize = 11
	combatNote.TextWrapped = true
	combatNote.Text = "Задержка снижена до 0.005s. Магнит и переключение инвентаря отключены."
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
		if not Config.AutoFactory and State.FlyingToFactory then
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
	factoryNote.Text = "Ищет фабрику в Workspace/Map, подлетает к ядру и бьёт выбранным типом оружия."
	factoryNote.Parent = factoryPage
	Instance.new("UICorner", factoryNote).CornerRadius = UDim.new(0, 6)

	-- ==================== ВКЛАДКА ISLANDS (АВТОРАСПОЗНАВАНИЕ МОРЯ + ПОЛЁТ) ====================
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
		title.Text = "Fruits, Combat, Factory & Fly | " .. seaKey

		for _, child in ipairs(islandScroll:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		table.clear(islandButtons)

		local _, hrp = getCharacterParts()
		local hrpPos = hrp and hrp.Position or nil

		for i, isl in ipairs(seaInfo.islands) do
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

	-- ==================== ОБЩИЙ ЦИКЛ ====================
	RunService.Heartbeat:Connect(function()
		local now = os.clock()

		if State.PendingRescanAt and now >= State.PendingRescanAt then
			scanFruitsNow()
			refreshFruitButtons()
		elseif now - State.LastScanTime >= Config.FruitScanInterval then
			scanFruitsNow()
			refreshFruitButtons()
		end

		if Config.AutoStoreFruit and (now - State.LastStoreTime >= Config.StoreInterval) then
			State.LastStoreTime = now
			task.spawn(storeOwnedFruitsNow)
		end

		if Config.AutoFactory and (now - State.LastFactoryScanTime >= Config.FactoryScanInterval) then
			State.LastFactoryScanTime = now
			State.FactoryTarget = findFactoryTarget()
			local char, hrp = getCharacterParts()
			if State.FactoryTarget and State.FactoryTarget.part and State.FactoryTarget.part.Parent and hrp then
				State.FactoryStatusText = string.format("Фабрика найдена (%.0fm)", State.FactoryTarget.dist)
				if not State.FlyingToFruit and not State.FlyingToIsland then
					State.FlyingToFactory = true
					local dToCore = (State.FactoryTarget.part.Position - hrp.Position).Magnitude
					if dToCore > 18 then
						flyToPosition(State.FactoryTarget.part.Position, Vector3.new(0, 14, 0), true, nil)
					end
				end
				if char then
					equipWeaponByType(char, Config.FactoryWeaponType)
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
					local nearName, nearEntry = getNearestFruitEntry()
					if nearName and nearEntry then
						distLabel.Text = string.format("Ближайший %s: %.1f", nearName, nearEntry.lastDist)
					else
						distLabel.Text = Config.AutoNearestFruit and "Дистанция: жду спавн..." or "Дистанция: —"
					end
				end

				if Config.AutoNearestFruit and not State.SelectedFruit and not State.FlyingToFactory and not State.FlyingToIsland then
					local nearName, nearEntry = getNearestFruitEntry()
					if nearName and nearEntry and not State.FlyingToFruit then
						beginFlightToFruitEntry(nearName, nearEntry, false)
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

			syncFruitESP(pGui)
		end
	end)

	scanFruitsNow()
	refreshFruitButtons()
	syncFruitESP(pGui)
	if Config.AutoStoreFruit then
		task.spawn(storeOwnedFruitsNow)
	end
end

createTabbedUI()
