local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local safeCloneRef = (typeof(cloneref) == "function") and cloneref or function(obj) return obj end

-- ==================== НАСТРОЙКИ ====================
local Config = {
	TweenSpeed = 280,
	MinSpeed = 50,
	MaxSpeed = 600,
	FruitScanInterval = 1.0,
	FactoryScanInterval = 1.0,
	StoreInterval = 2.5,
	DistanceUpdateInterval = 0.25,
	StockRefreshInterval = 60,
	AttackDelay = 0.05,
	MinAttackDelay = 0.02,
	MaxAttackDelay = 0.50,
	AttackRange = 55,
	MinAttackRange = 10,
	MaxAttackRange = 90,
	NoCameraShake = true,
	FruitESP = true,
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
}

local CONFIG_FILE = "FruitCombat_Config.json"
local SAVABLE_KEYS = {
	"TweenSpeed",
	"AttackDelay",
	"AttackRange",
	"NoCameraShake",
	"FruitESP",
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
	LastDistTime = 0,
	LastStockTime = 0,
	LastWeaponEquipTime = 0,
	LastBusoTime = 0,
	LastShakeStopTime = 0,
	PendingRescanAt = nil,
	FruitESPGuis = {},
	LocationESPGuis = {},
	DealerESPGuis = {},
	FactoryStatusText = "Фабрика: ожидание",
	StockText = "Загрузка стока...",
	FlightToken = 0,
	UIConns = {},
	HeartbeatConn = nil,
	ShakeConn = nil,
	IsStoringFruits = false,
	IsRefreshingStock = false,
	IsAttacking = false,
	-- Кэш сетевых объектов для нового FastAttack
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

-- ==================== ВРЕМЯ СЕРВЕРА И ХЕЛПЕРЫ ====================
local function getServerNow()
	local ok, t = safeCall(function()
		return Workspace:GetServerTimeNow()
	end)
	if ok and typeof(t) == "number" and t > 0 then
		return t
	end
	return os.clock()
end

local function getServerClockText()
	local nowSrv = getServerNow()
	if nowSrv > 1e9 then
		local secInDay = math.floor(nowSrv % 86400)
		local h = math.floor(secInDay / 3600)
		local m = math.floor((secInDay % 3600) / 60)
		local s = secInDay % 60
		return string.format("%02d:%02d:%02d UTC", h, m, s)
	end

	local total = math.max(0, math.floor(nowSrv))
	local hours = math.floor(total / 3600)
	local mins = math.floor((total % 3600) / 60)
	local secs = total % 60
	return string.format("%02d:%02d:%02d", hours, mins, secs)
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
	return math.floor((tonumber(studs) or 0) / 3)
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

local function setNoclip(enabled)
	if State.NoclipConn then
		safeCall(function() State.NoclipConn:Disconnect() end)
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

local function canonicalFruitName(rawName)
	if typeof(rawName) ~= "string" then return "" end
	local s = rawName:gsub("^%s+", ""):gsub("%s+$", "")
	s = s:gsub("%s*%[?%-?%s*[Ff][Rr][Uu][Ii][Tt]%s*%]?%s*$", "")
	s = s:gsub("^%s*[Ff][Rr][Uu][Ii][Tt]%s*[%-:]?%s*", "")
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	return s
end

local function getFruitDisplayName(obj)
	if typeof(obj) == "Instance" then
		local orig = obj:GetAttribute("OriginalName")
		if typeof(orig) == "string" and orig ~= "" then
			local cleaned = canonicalFruitName(orig)
			if cleaned ~= "" then return cleaned end
		end
		return canonicalFruitName(obj.Name)
	end
	return canonicalFruitName(obj)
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

local LOCATION_BLACKLIST = {
	"dressrosa", "ghostship", "ghost ship", "colosseum", "cafe", "kingdom",
	"green zone", "factory", "graveyard", "snow mountain", "hot and cold",
	"cursed ship", "ice castle", "forgotten island", "dark arena",
	"port town", "hydra", "great tree", "floating turtle", "turtle",
	"mansion", "castle", "haunted", "treats", "tiki", "starter",
	"jungle", "pirate", "desert", "frozen", "marine", "skylands",
	"prison", "magma", "underwater", "fountain", "swan", "sea",
}

local function isLocationOrMapName(name)
	local lower = string.lower(tostring(name or ""))
	if lower == "" then return true end
	if lower:find("dealer", 1, true)
		or lower:find("gacha", 1, true)
		or lower:find("shop", 1, true)
		or lower:find("npc", 1, true)
		or lower:find("quest", 1, true)
		or lower:find("remover", 1, true)
		or lower:find("blossom", 1, true)
		or lower:find("tree", 1, true)
		or lower:find("island", 1, true)
		or lower:find("map", 1, true)
		or lower:find("location", 1, true)
		or lower:find("raid", 1, true)
		or lower:find("core", 1, true)
	then
		return true
	end

	for _, locWord in ipairs(LOCATION_BLACKLIST) do
		if lower == locWord or lower:find(locWord, 1, true) then
			return true
		end
	end

	return false
end

local function isInsideMapOrPlayer(obj)
	local ancestor = obj.Parent
	while ancestor and ancestor ~= Workspace do
		if ancestor.Name == "Map"
			or ancestor.Name == "_WorldOrigin"
			or ancestor:IsA("Backpack")
			or (ancestor:IsA("Model") and Players:GetPlayerFromCharacter(ancestor))
		then
			return true
		end
		ancestor = ancestor.Parent
	end
	return false
end

local function isFruitInstance(obj)
	if not obj or not obj.Parent then return false end
	if isLocationOrMapName(obj.Name) then return false end
	if isInsideMapOrPlayer(obj) then return false end
	if obj:FindFirstChildOfClass("Humanoid") then return false end
	if obj:IsA("Model") and Players:GetPlayerFromCharacter(obj) then return false end

	if obj:IsA("Tool") then
		local lower = string.lower(obj.Name)
		local tipLower = string.lower(tostring(obj.ToolTip or ""))
		local hasMarker = lower:find("fruit", 1, true) ~= nil
			or tipLower:find("fruit", 1, true) ~= nil
			or obj:FindFirstChild("EatRemote", true) ~= nil
			or obj:FindFirstChild("Fruit", true) ~= nil
			or obj:GetAttribute("OriginalName") ~= nil
		return hasMarker and getTargetPart(obj) ~= nil
	end

	if obj:IsA("Model") then
		local lower = string.lower(obj.Name)
		local hasMarker = lower:find("fruit", 1, true) ~= nil
			or obj:GetAttribute("OriginalName") ~= nil
			or obj:FindFirstChild("EatRemote", true) ~= nil
		return hasMarker and getTargetPart(obj) ~= nil
	end

	if obj:IsA("BasePart") then
		local lower = string.lower(obj.Name)
		if lower:find("fruit", 1, true) or obj:GetAttribute("OriginalName") ~= nil then
			return true
		end
	end

	return false
end

local function flyToPosition(targetPos, offsetVec, forceRestart, onDone)
	local _, hrp, hum = getCharacterParts()
	if not hrp or not hum then return end

	local goalPos = targetPos + (offsetVec or Vector3.new(0, 2, 0))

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

	flyToPosition(island.pos, Vector3.new(0, 8, 0), true, function()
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
	local clean = canonicalFruitName(item.Name)
	if clean ~= "" then
		return clean .. " Fruit"
	end
	return item.Name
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

-- ==================== СТОК ФРУКТОВ (NORMAL & ADVANCE) ====================
local function formatCommaNumber(num)
	local s = tostring(num or 0)
	local k
	repeat
		s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until k == 0
	return s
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
	"Fox Lamp", "True Triple Katana",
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

-- ==================== СКАНИРОВАНИЕ ФРУКТОВ ====================
local function registerFruit(obj, nextMap, hrpPos)
	if not isFruitInstance(obj) then return end
	local part = getTargetPart(obj)
	local cleanName = getFruitDisplayName(obj)
	if not part or cleanName == "" or isLocationOrMapName(cleanName) then return end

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

local function collectFromContainer(container, nextMap, hrpPos, depth)
	if not container or depth > 2 then return end
	for _, child in ipairs(container:GetChildren()) do
		registerFruit(child, nextMap, hrpPos)
		if child:IsA("Folder") or child:IsA("Model") then
			local lower = string.lower(child.Name)
			if lower:find("fruit", 1, true)
				or lower:find("drop", 1, true)
				or lower:find("spawn", 1, true)
			then
				collectFromContainer(child, nextMap, hrpPos, depth + 1)
			end
		end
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

	collectFromContainer(Workspace, nextMap, hrpPos, 1)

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

local function scheduleRescan(delaySec)
	local targetTime = os.clock() + (delaySec or 0.15)
	if not State.PendingRescanAt or targetTime < State.PendingRescanAt then
		State.PendingRescanAt = targetTime
	end
end

Workspace.DescendantAdded:Connect(function(desc)
	if desc and not isInsideMapOrPlayer(desc) and (desc:IsA("Tool") or desc:IsA("Model") or desc:IsA("BasePart")) then
		local lower = string.lower(desc.Name)
		if lower:find("fruit", 1, true) or desc:GetAttribute("OriginalName") ~= nil or desc.Name == "Handle" then
			scheduleRescan(0.15)
		end
	end
end)

Workspace.ChildRemoved:Connect(function(child)
	if child then
		scheduleRescan(0.2)
	end
end)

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

-- ==================== ESP (FRUITS, LOCATIONS, ADVANCED DEALER) ====================
local function clearGuiMap(mapTbl, pGui, guiName)
	for key, gui in pairs(mapTbl) do
		safeCall(function() gui:Destroy() end)
		mapTbl[key] = nil
	end
	if pGui and guiName then
		for _, child in ipairs(pGui:GetChildren()) do
			if child:IsA("BillboardGui") and child.Name == guiName then
				safeCall(function() child:Destroy() end)
			end
		end
	end
end

local function createBillboard(adornee, text, color, sizeVec, pGui, guiName)
	if not adornee or not adornee.Parent or not pGui then return nil end
	local bg = Instance.new("BillboardGui")
	bg.Name = guiName
	bg.Adornee = adornee
	bg.Size = sizeVec or UDim2.new(0, 190, 0, 42)
	bg.StudsOffset = Vector3.new(0, 2.5, 0)
	bg.AlwaysOnTop = true
	bg.Enabled = true
	bg.LightInfluence = 0
	bg.MaxDistance = 25000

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
	lbl.TextStrokeTransparency = 0
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 14
	lbl.TextWrapped = true
	lbl.Parent = pill

	bg.Parent = pGui
	return bg
end

local function upsertBillboard(mapTbl, key, adornee, text, color, sizeVec, pGui, guiName)
	local existing = mapTbl[key]
	if not existing or not existing.Parent then
		mapTbl[key] = createBillboard(adornee, text, color, sizeVec, pGui, guiName)
	else
		existing.Enabled = true
		if existing.Adornee ~= adornee then
			existing.Adornee = adornee
		end
		local pill = existing:FindFirstChild("Pill")
		local lbl = pill and pill:FindFirstChild("Label")
		if lbl then
			lbl.TextColor3 = color
			if lbl.Text ~= text then
				lbl.Text = text
			end
		end
	end
end

local function syncFruitESP(pGui)
	if not pGui or not pGui.Parent then return end
	if not Config.FruitESP then
		clearGuiMap(State.FruitESPGuis, pGui, "FruitESP_Billboard")
		return
	end

	local char = LocalPlayer.Character
	local anchor = getAnchorPos(char)
	local validIds = {}

	for name, info in pairs(State.ActiveFruits) do
		local part = info.part
		if (not part or not part.Parent) and info.instance and info.instance.Parent then
			part = getTargetPart(info.instance)
			info.part = part
		end

		if part and part.Parent and not isInsideMapOrPlayer(part) then
			local key = info.id or name
			validIds[key] = true
			local meters = anchor and formatMeters((anchor - part.Position).Magnitude) or formatMeters(info.lastDist or 0)
			local isSelected = (State.SelectedFruit == name)
			local txt = string.format("[%s]\n%d M", name, meters)
			local accent = isSelected and Color3.fromRGB(80, 255, 175) or Color3.fromRGB(255, 225, 70)
			upsertBillboard(State.FruitESPGuis, key, part, txt, accent, UDim2.new(0, 195, 0, 42), pGui, "FruitESP_Billboard")
		end
	end

	for key, gui in pairs(State.FruitESPGuis) do
		if not validIds[key] then
			safeCall(function() gui:Destroy() end)
			State.FruitESPGuis[key] = nil
		end
	end
end

local function syncLocationESP(pGui)
	if not pGui or not pGui.Parent then return end
	if not Config.LocationESP then
		clearGuiMap(State.LocationESPGuis, pGui, "LocationESP_Billboard")
		return
	end

	local worldOrigin = Workspace:FindFirstChild("_WorldOrigin")
	local locFolder = worldOrigin and worldOrigin:FindFirstChild("Locations")
	if not locFolder then
		clearGuiMap(State.LocationESPGuis, pGui, "LocationESP_Billboard")
		return
	end

	local char = LocalPlayer.Character
	local anchor = getAnchorPos(char)
	local validIds = {}

	for _, loc in ipairs(locFolder:GetChildren()) do
		if loc:IsA("BasePart") and loc.Name ~= "Sea" then
			local key = tostring(loc:GetDebugId())
			validIds[key] = true
			local meters = anchor and formatMeters((anchor - loc.Position).Magnitude) or 0
			local txt = string.format("[%s]\n%d M", loc.Name, meters)
			upsertBillboard(State.LocationESPGuis, key, loc, txt, Color3.fromRGB(98, 252, 252), UDim2.new(0, 185, 0, 40), pGui, "LocationESP_Billboard")
		end
	end

	for key, gui in pairs(State.LocationESPGuis) do
		if not validIds[key] then
			safeCall(function() gui:Destroy() end)
			State.LocationESPGuis[key] = nil
		end
	end
end

local function syncDealerESP(pGui)
	if not pGui or not pGui.Parent then return end
	if not Config.DealerESP then
		clearGuiMap(State.DealerESPGuis, pGui, "DealerESP_Billboard")
		return
	end

	local npcsFolder = ReplicatedStorage:FindFirstChild("NPCs")
	if not npcsFolder then
		clearGuiMap(State.DealerESPGuis, pGui, "DealerESP_Billboard")
		return
	end

	local char = LocalPlayer.Character
	local anchor = getAnchorPos(char)
	local validIds = {}

	for _, child in ipairs(npcsFolder:GetChildren()) do
		if child.Name == "Advanced Fruit Dealer" then
			local hrp = child:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") and hrp.Parent then
				local key = tostring(child:GetDebugId())
				validIds[key] = true
				local meters = anchor and formatMeters((anchor - hrp.Position).Magnitude) or 0
				local txt = string.format("[%s]\n%d M", child.Name, meters)
				upsertBillboard(State.DealerESPGuis, key, hrp, txt, Color3.fromRGB(80, 245, 245), UDim2.new(0, 210, 0, 42), pGui, "DealerESP_Billboard")
			end
		end
	end

	for key, gui in pairs(State.DealerESPGuis) do
		if not validIds[key] then
			safeCall(function() gui:Destroy() end)
			State.DealerESPGuis[key] = nil
		end
	end
end

-- ==================== КАМЕРА, ФАБРИКА И НОВЫЙ FAST ATTACK ====================
local function stopCameraShake()
	if not Config.NoCameraShake then return end
	local now = os.clock()
	if (now - State.LastShakeStopTime) < 1.0 then return end
	State.LastShakeStopTime = now

	local utilFolder = ReplicatedStorage:FindFirstChild("Util")
	local shakerModule = utilFolder and utilFolder:FindFirstChild("CameraShaker")
	if shakerModule then
		safeCall(function()
			local shaker = require(shakerModule)
			if shaker and typeof(shaker.Stop) == "function" then
				shaker:Stop()
			end
		end)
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

		-- Ищем скрытый RemoteEvent (u1599 из декомпилятора), у которого имя не начинается на RE/ или RF/
		for _, child in ipairs(netFolder:GetChildren()) do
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

local function getClientAttackAttribute(char)
	local modulesFolder = ReplicatedStorage:FindFirstChild("Modules")
	local netFolder = modulesFolder and modulesFolder:FindFirstChild("Net")
	local sources = { char, LocalPlayer, netFolder }

	for _, src in ipairs(sources) do
		if src then
			local attrs = src:GetAttributes()
			for _, v in pairs(attrs) do
				if type(v) == "number" and v > 1000 then
					return v
				end
			end
		end
	end
	return nil
end

local function xorEncodeRemoteName(nameStr)
	-- Точная формула из клиентского кода: math.floor(Workspace:GetServerTimeNow() / 10 % 10) + 1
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
					local hitPart = model:FindFirstChild("Head")
						or model:FindFirstChild("UpperTorso")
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

		local targets = collectHitParts(hrp, Config.AttackRange)
		if #targets == 0 then return end

		local primaryPart = targets[1][1]:FindFirstChild("Head") or targets[1][2]
		if not primaryPart then return end

		local nc = resolveNetRemotes()
		if nc.regAttack and nc.regAttack:IsA("RemoteEvent") then
			safeCall(function()
				nc.regAttack:FireServer(Config.AttackDelay)
			end)
		end

		if nc.regHit and nc.regHit:IsA("RemoteEvent") then
			safeCall(function()
				nc.regHit:FireServer(primaryPart, targets, {})
			end)
		end

		-- Поддержка нового XOR + GetServerTimeNow пакета (u1599)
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

	local pGui = LocalPlayer:WaitForChild("PlayerGui")
	local old = pGui:FindFirstChild("FruitCombatTabbedMenu")
	if old then safeCall(function() old:Destroy() end) end
	clearGuiMap(State.FruitESPGuis, pGui, "FruitESP_Billboard")
	clearGuiMap(State.LocationESPGuis, pGui, "LocationESP_Billboard")
	clearGuiMap(State.DealerESPGuis, pGui, "DealerESP_Billboard")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FruitCombatTabbedMenu"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.Parent = pGui

	local panelW, panelH = 360, 455
	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, panelW, 0, panelH)
	main.Position = UDim2.new(0, 16, 0, 60)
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
		return string.format("Fruits & Combat | %s | %s", CurrentSeaKey, getServerClockText())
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
		local curPos = main.AbsolutePosition
		local minX, minY = 4, 4
		local maxX = math.max(minX, viewSize.X - curW - 4)
		local maxY = math.max(minY, viewSize.Y - curH - 4)
		local x = math.clamp(curPos.X, minX, maxX)
		local y = math.clamp(curPos.Y, minY, maxY)
		if math.abs(x - curPos.X) > 1 or math.abs(y - curPos.Y) > 1 then
			main.Position = UDim2.new(0, x, 0, y)
		end
	end

	local draggingWindow = false
	local dragStartMouse = Vector2.zero
	local dragStartPos = UDim2.zero
	local activeDragInput = nil
	local minimized = false

	headerBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingWindow = true
			activeDragInput = input
			dragStartMouse = Vector2.new(input.Position.X, input.Position.Y)
			dragStartPos = main.AbsolutePosition
		end
	end)

	table.insert(State.UIConns, UserInputService.InputChanged:Connect(function(input)
		if not draggingWindow then return end
		if input == activeDragInput or input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStartMouse
			main.Position = UDim2.new(0, dragStartPos.X + delta.X, 0, dragStartPos.Y + delta.Y)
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
				safeCall(function() child:Destroy() end)
			end
		end
		table.clear(fruitButtons)

		if #State.SortedFruitNames == 0 then
			statusLabel.Text = Config.AutoNearestFruit and "Фруктов нет — жду спавн..." or "Фруктов на карте нет"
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
				syncFruitESP(pGui)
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

	local function beginFlightToFruitEntry(name, entry, strictTarget)
		if not entry or not entry.part or not entry.part.Parent then return end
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

			local currentEntry = State.ActiveFruits[name] or entry
			if not currentEntry or not currentEntry.part or not currentEntry.part.Parent then
				if not strictTarget and Config.AutoNearestFruit then
					local nearName, nearEntry = getNearestFruitEntry()
					if nearName and nearEntry then
						beginFlightToFruitEntry(nearName, nearEntry, false)
						return
					end
				end
				finishFruitRun(Config.AutoFactory and "Фрукт взят — возвращаюсь на фабрику..." or "Фрукт исчез")
				return
			end

			local _, hrp = getCharacterParts()
			if not hrp then
				finishFruitRun(nil)
				return
			end

			local d = (currentEntry.part.Position - hrp.Position).Magnitude
			if d <= 8 then
				if Config.AutoCollectFruit then
					safeInteract(currentEntry.instance, currentEntry.part)
				end
				if Config.AutoStoreFruit then
					task.delay(0.3, storeOwnedFruitsNow)
				end
				finishFruitRun(Config.AutoFactory and "Фрукт взят — возвращаюсь на фабрику..." or "Прилетел к фрукту")
				return
			end

			flyToPosition(currentEntry.part.Position, Vector3.new(0, 1.5, 0), false, stepToFruit)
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

	local locEspBtn = Instance.new("TextButton")
	locEspBtn.Size = UDim2.new(0.49, -2, 0, 28)
	locEspBtn.Position = UDim2.new(0, 0, 0, 176)
	locEspBtn.Font = Enum.Font.GothamSemibold
	locEspBtn.TextSize = 11
	locEspBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	locEspBtn.Parent = combatPage
	Instance.new("UICorner", locEspBtn).CornerRadius = UDim.new(0, 6)

	local dealerEspBtn = Instance.new("TextButton")
	dealerEspBtn.Size = UDim2.new(0.49, -2, 0, 28)
	dealerEspBtn.Position = UDim2.new(0.51, 2, 0, 176)
	dealerEspBtn.Font = Enum.Font.GothamSemibold
	dealerEspBtn.TextSize = 11
	dealerEspBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	dealerEspBtn.Parent = combatPage
	Instance.new("UICorner", dealerEspBtn).CornerRadius = UDim.new(0, 6)

	local function refreshExtraEspBtns()
		locEspBtn.BackgroundColor3 = Config.LocationESP and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		locEspBtn.Text = "Location ESP: " .. (Config.LocationESP and "ON" or "OFF")

		dealerEspBtn.BackgroundColor3 = Config.DealerESP and Color3.fromRGB(58, 105, 190) or Color3.fromRGB(40, 44, 54)
		dealerEspBtn.Text = "Adv Dealer ESP: " .. (Config.DealerESP and "ON" or "OFF")
	end
	refreshExtraEspBtns()

	locEspBtn.MouseButton1Click:Connect(function()
		Config.LocationESP = not Config.LocationESP
		refreshExtraEspBtns()
		syncLocationESP(pGui)
		saveConfig()
	end)

	dealerEspBtn.MouseButton1Click:Connect(function()
		Config.DealerESP = not Config.DealerESP
		refreshExtraEspBtns()
		syncDealerESP(pGui)
		saveConfig()
	end)

	local combatNote = Instance.new("TextLabel")
	combatNote.Size = UDim2.new(1, 0, 0, 48)
	combatNote.Position = UDim2.new(0, 0, 0, 212)
	combatNote.BackgroundColor3 = Color3.fromRGB(26, 29, 36)
	combatNote.TextColor3 = Color3.fromRGB(165, 175, 190)
	combatNote.Font = Enum.Font.Gotham
	combatNote.TextSize = 11
	combatNote.TextWrapped = true
	combatNote.Text = "FastAttack обновлён под GetServerTimeNow + XOR seed-токен для Melee и Sword."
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
	factoryNote.Text = "На «Бой» берёт именно стиль боя, летит к фабрике, а при появлении фрукта летит за ним и возвращается."
	factoryNote.Parent = factoryPage
	Instance.new("UICorner", factoryNote).CornerRadius = UDim.new(0, 6)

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

	-- ==================== ВКЛАДКА STOCK ====================
	local refreshStockBtn = Instance.new("TextButton")
	refreshStockBtn.Size = UDim2.new(1, 0, 0, 30)
	refreshStockBtn.Position = UDim2.new(0, 0, 0, 0)
	refreshStockBtn.BackgroundColor3 = Color3.fromRGB(65, 110, 195)
	refreshStockBtn.Text = "Обновить сток фруктов"
	refreshStockBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	refreshStockBtn.Font = Enum.Font.GothamBold
	refreshStockBtn.TextSize = 12
	refreshStockBtn.Parent = stockPage
	Instance.new("UICorner", refreshStockBtn).CornerRadius = UDim.new(0, 6)

	local stockScroll = Instance.new("ScrollingFrame")
	stockScroll.Size = UDim2.new(1, 0, 1, -38)
	stockScroll.Position = UDim2.new(0, 0, 0, 38)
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
				scanFruitsNow()
				refreshFruitButtons()
			elseif now - State.LastScanTime >= Config.FruitScanInterval then
				scanFruitsNow()
				refreshFruitButtons()
			end

			if Config.AutoFactory and not State.FlyingToFruit and not State.FlyingToIsland then
				local targetName, targetEntry = nil, nil
				if State.SelectedFruit and State.ActiveFruits[State.SelectedFruit] then
					targetName = State.SelectedFruit
					targetEntry = State.ActiveFruits[State.SelectedFruit]
				elseif Config.AutoNearestFruit then
					targetName, targetEntry = getNearestFruitEntry()
				end
				if targetName and targetEntry then
					beginFlightToFruitEntry(targetName, targetEntry, State.SelectedFruit == targetName and not Config.AutoNearestFruit)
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
				syncLocationESP(pGui)
				syncDealerESP(pGui)
			end
		end)
	end)

	scanFruitsNow()
	refreshFruitButtons()
	syncFruitESP(pGui)
	syncLocationESP(pGui)
	syncDealerESP(pGui)

	task.spawn(function()
		local txt = refreshFruitStockNow()
		applyStockText(txt)
	end)

	if Config.AutoStoreFruit then
		task.spawn(storeOwnedFruitsNow)
	end
end

createTabbedUI()
