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
	FruitESP = false,
	AutoCollectFruit = true,
	AutoNearestFruit = false,
	AutoStoreFruit = true,
	FastAttack = true,
	AutoBuso = true,
	AutoFactory = false,
	FactoryWeaponType = "Melee",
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
	SelectedFruit = "Nearest (Ближайший)",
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
	FactoryStatusText = "Фабрика: ожидание",
}

local DevilFruitESP = false
local AutoTweenFruit = false
local FruitTweenSpeed = Config.TweenSpeed
local Number = math.random(1000, 9999)
local ActiveTween = nil
local NoclipConn = nil

-- ==================== БЕЗОПАСНЫЕ ОБЁРТКИ UI ====================
local function safeAddToggle(group, id, opts)
	if not group or type(group.AddToggle) ~= "function" then
		warn("[FruitUI] Group AddToggle unavailable for: " .. tostring(id))
		return nil
	end
	local ok, res = pcall(function()
		return group:AddToggle(id, opts)
	end)
	if not ok then
		warn("[FruitUI] AddToggle failed: " .. tostring(res))
		return nil
	end
	return res
end

local function safeAddDropdown(group, id, opts)
	if not group or type(group.AddDropdown) ~= "function" then
		warn("[FruitUI] Group AddDropdown unavailable for: " .. tostring(id))
		return nil
	end
	local ok, res = pcall(function()
		return group:AddDropdown(id, opts)
	end)
	if not ok then
		warn("[FruitUI] AddDropdown failed: " .. tostring(res))
		return nil
	end
	return res
end

local function safeAddButton(group, opts)
	if not group or type(group.AddButton) ~= "function" then
		warn("[FruitUI] Group AddButton unavailable")
		return nil
	end
	local ok, res = pcall(function()
		return group:AddButton(opts)
	end)
	if not ok then
		warn("[FruitUI] AddButton failed: " .. tostring(res))
		return nil
	end
	return res
end

local function safeAddSlider(group, id, opts)
	if not group or type(group.AddSlider) ~= "function" then
		warn("[FruitUI] Group AddSlider unavailable for: " .. tostring(id))
		return nil
	end
	local ok, res = pcall(function()
		return group:AddSlider(id, opts)
	end)
	if not ok then
		warn("[FruitUI] AddSlider failed: " .. tostring(res))
		return nil
	end
	return res
end

-- ==================== ВРЕМЯ СЕРВЕРА И БАЗОВЫЕ ХЕЛПЕРЫ ====================
local function getServerNow()
	local ok, t = pcall(function()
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

local function setNoclip(enabled)
	if State.NoclipConn then
		State.NoclipConn:Disconnect()
		State.NoclipConn = nil
	end
	if NoclipConn then
		NoclipConn:Disconnect()
		NoclipConn = nil
	end
	if enabled then
		local conn = RunService.Stepped:Connect(function()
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
		State.NoclipConn = conn
		NoclipConn = conn
	end
end

local function stopFlight()
	State.FlyingToFruit = false
	State.FlyingToFactory = false
	State.FlyingToIsland = false
	AutoTweenFruit = false
	State.LastTweenGoal = nil
	if State.CurrentTween then
		pcall(function() State.CurrentTween:Cancel() end)
		State.CurrentTween = nil
	end
	if ActiveTween then
		pcall(function() ActiveTween:Cancel() end)
		ActiveTween = nil
	end
	setNoclip(false)
end

LocalPlayer.CharacterAdded:Connect(function(char)
	stopFlight()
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

local function canonicalFruitName(rawName)
	if typeof(rawName) ~= "string" then return "" end
	local s = rawName:gsub("^%s+", ""):gsub("%s+$", "")
	s = s:gsub("%s*%[?%-?%s*[Ff][Rr][Uu][Ii][Tt]%s*%]?%s*$", "")
	s = s:gsub("^%s*[Ff][Rr][Uu][Ii][Tt]%s*[%-:]?%s*", "")
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	return s
end

local function isDevilFruitObj(v1)
	if not v1 or not v1.Parent then return false end
	if not (v1:IsA("Tool") or v1:IsA("Model")) then return false end

	local handle = v1:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return false end

	if v1:FindFirstChildOfClass("Humanoid") then return false end
	if Players:GetPlayerFromCharacter(v1) then return false end

	local nameLower = string.lower(v1.Name)
	if nameLower:find("fruit", 1, true)
		or v1:GetAttribute("OriginalName") ~= nil
		or v1:FindFirstChild("EatRemote", true) ~= nil then
		return true
	end

	return false
end

local function getCleanFruitName(v1)
	local orig = v1:GetAttribute("OriginalName")
	local raw = (typeof(orig) == "string" and orig ~= "") and orig or v1.Name
	return canonicalFruitName(raw)
end

local function getTargetPart(obj)
	if not obj or not obj.Parent then return nil end
	if obj:IsA("BasePart") then
		return obj
	end
	if obj:FindFirstChild("Handle") and obj.Handle:IsA("BasePart") then
		return obj.Handle
	end
	if obj:IsA("Model") and obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") then
		return obj.PrimaryPart
	end
	for _, child in ipairs(obj:GetDescendants()) do
		if child:IsA("BasePart") then
			return child
		end
	end
	return nil
end

-- ==================== ESP ФРУКТОВ ПО HANDLE ====================
local function DevEsp()
	local _, hrp = getCharacterParts()

	for _, v1 in next, Workspace:GetChildren() do
		pcall(function()
			if isDevilFruitObj(v1) then
				local handle = v1.Handle
				local espName = "NameEsp" .. Number
				local dist = hrp and math.floor((handle.Position - hrp.Position).Magnitude) or 0
				local clean = getCleanFruitName(v1)
				local displayText = string.format("%s [ %dm ]", clean, dist)

				local existing = handle:FindFirstChild(espName)
				if not existing then
					local bill = Instance.new("BillboardGui")
					bill.Name = espName
					bill.Adornee = handle
					bill.Size = UDim2.new(0, 200, 0, 50)
					bill.StudsOffset = Vector3.new(0, 2.5, 0)
					bill.AlwaysOnTop = true
					bill.MaxDistance = 15000

					local label = Instance.new("TextLabel")
					label.Name = "TextLabel"
					label.Size = UDim2.new(1, 0, 1, 0)
					label.BackgroundTransparency = 1
					label.Text = displayText
					label.TextColor3 = Color3.fromRGB(255, 215, 65)
					label.TextStrokeTransparency = 0
					label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
					label.Font = Enum.Font.GothamBold
					label.TextSize = 14
					label.Parent = bill

					bill.Parent = handle
				else
					local label = existing:FindFirstChild("TextLabel")
					if label then
						label.Text = displayText
						label.TextColor3 = (State.SelectedFruit == clean)
							and Color3.fromRGB(80, 255, 170)
							or Color3.fromRGB(255, 215, 65)
					end
				end
			end
		end)
	end
end

local function clearHandleFruitESP()
	for _, v1 in next, Workspace:GetChildren() do
		pcall(function()
			if v1:FindFirstChild("Handle") then
				local esp = v1.Handle:FindFirstChild("NameEsp" .. Number)
				if esp then
					esp:Destroy()
				end
			end
		end)
	end
end

local function getFruitNamesList()
	local list = {}
	local seen = {}
	for _, v1 in next, Workspace:GetChildren() do
		if isDevilFruitObj(v1) then
			local clean = getCleanFruitName(v1)
			if clean ~= "" and not seen[clean] then
				seen[clean] = true
				table.insert(list, clean)
			end
		end
	end
	table.sort(list)
	return list
end

local function findTargetFruit()
	local _, hrp = getCharacterParts()
	local bestFruit, bestDist = nil, math.huge

	for _, v1 in next, Workspace:GetChildren() do
		if isDevilFruitObj(v1) then
			local clean = getCleanFruitName(v1)
			if not State.SelectedFruit
				or State.SelectedFruit == "Nearest (Ближайший)"
				or clean == State.SelectedFruit then
				local d = hrp and (v1.Handle.Position - hrp.Position).Magnitude or 0
				if d < bestDist then
					bestDist = d
					bestFruit = v1
				end
			end
		end
	end

	return bestFruit
end

-- ==================== ПОЛЁТ И ВЗАИМОДЕЙСТВИЕ ====================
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
	local speed = math.max(tonumber(FruitTweenSpeed) or tonumber(Config.TweenSpeed) or 280, 50)
	local duration = math.max(dist / speed, 0.08)

	local tween = TweenService:Create(
		hrp,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ CFrame = CFrame.new(goalPos) }
	)
	State.CurrentTween = tween
	ActiveTween = tween
	tween.Completed:Connect(function(playbackState)
		if State.CurrentTween == tween then
			State.CurrentTween = nil
		end
		if ActiveTween == tween then
			ActiveTween = nil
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
	AutoTweenFruit = false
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

-- ==================== АВТО-СКЛАД ФРУКТОВ ====================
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

-- ==================== СКАНИРОВАНИЕ ФРУКТОВ ====================
local function scanFruitsNow()
	local _, hrp = getCharacterParts()
	local hrpPos = hrp and hrp.Position or nil

	local nextMap = {}
	local nextNames = {}

	for _, child in ipairs(Workspace:GetChildren()) do
		if isDevilFruitObj(child) then
			local cleanName = getCleanFruitName(child)
			local part = child:FindFirstChild("Handle") or getTargetPart(child)
			if cleanName ~= "" and part then
				local dist = hrpPos and (part.Position - hrpPos).Magnitude or 0
				local existing = nextMap[cleanName]
				if not existing or dist < existing.lastDist then
					nextMap[cleanName] = {
						instance = child,
						part = part,
						lastDist = dist,
						id = tostring(child:GetDebugId()),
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
	State.PendingRescanAt = nil

	if State.SelectedFruit
		and State.SelectedFruit ~= "Nearest (Ближайший)"
		and not State.ActiveFruits[State.SelectedFruit] then
		State.SelectedFruit = "Nearest (Ближайший)"
	end

	return nextMap, nextNames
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

-- ==================== ФАБРИКА И FAST ATTACK ====================
local function findFactoryTarget()
	local _, hrp = getCharacterParts()
	local hrpPos = hrp and hrp.Position or nil
	local bestObj, bestPart, bestDist = nil, nil, math.huge

	local candidates = {}
	local mapFolder = Workspace:FindFirstChild("Map")
	if mapFolder then
		for _, child in ipairs(mapFolder:GetChildren()) do
			if string.lower(child.Name):find("factory", 1, true) then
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

-- ==================== ЦИКЛ ПОЛЁТА К ФРУКТУ ====================
local function runFruitFlightLoop()
	State.FlyingToFactory = false
	State.FlyingToIsland = false
	State.FlyingToFruit = true

	while AutoTweenFruit do
		local _, hrp, hum = getCharacterParts()
		if hrp and hum and hum.Health > 0 then
			local target = findTargetFruit()
			if target and target:FindFirstChild("Handle") then
				local handle = target.Handle
				local goalPos = handle.Position + Vector3.new(0, 1.5, 0)
				local dist = (goalPos - hrp.Position).Magnitude

				if dist <= 8 then
					if State.CurrentTween then
						pcall(function() State.CurrentTween:Cancel() end)
						State.CurrentTween = nil
					end
					setNoclip(false)
					if Config.AutoCollectFruit then
						safeInteract(target, handle)
					end
					if Config.AutoStoreFruit then
						task.delay(0.3, storeOwnedFruitsNow)
					end
					task.wait(0.35)
				else
					flyToPosition(handle.Position, Vector3.new(0, 1.5, 0), true, nil)
					task.wait(0.25)
				end
			else
				if State.CurrentTween then
					pcall(function() State.CurrentTween:Cancel() end)
					State.CurrentTween = nil
				end
				setNoclip(false)
				task.wait(0.6)
			end
		else
			if State.CurrentTween then
				pcall(function() State.CurrentTween:Cancel() end)
				State.CurrentTween = nil
			end
			setNoclip(false)
			task.wait(0.5)
		end
	end

	State.FlyingToFruit = false
	stopFlight()
end

-- ==================== ПОДКЛЮЧЕНИЕ К GRP_Esp_Esp ИЛИ РЕЗЕРВНОМУ ОКНУ ====================
local TargetGroup = GRP_Esp_Esp
local ServerClockLabel = nil

if not TargetGroup then
	local pGui = LocalPlayer:WaitForChild("PlayerGui")
	local old = pGui:FindFirstChild("StandaloneFruitEspUI")
	if old then old:Destroy() end

	local sg = Instance.new("ScreenGui")
	sg.Name = "StandaloneFruitEspUI"
	sg.ResetOnSpawn = false
	sg.Parent = pGui

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 250, 0, 260)
	frame.Position = UDim2.new(0, 20, 0.5, -130)
	frame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = sg
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = frame

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = frame

	ServerClockLabel = Instance.new("TextLabel")
	ServerClockLabel.Size = UDim2.new(1, 0, 0, 20)
	ServerClockLabel.BackgroundTransparency = 1
	ServerClockLabel.Text = CurrentSeaKey .. " | Srv: " .. getServerClockText()
	ServerClockLabel.TextColor3 = Color3.fromRGB(255, 215, 65)
	ServerClockLabel.Font = Enum.Font.GothamBold
	ServerClockLabel.TextSize = 12
	ServerClockLabel.Parent = frame

	local FallbackGroup = {}

	function FallbackGroup:AddToggle(_, opts)
		local state = opts.Default or false
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 30)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = frame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		local function refresh()
			btn.BackgroundColor3 = state and Color3.fromRGB(46, 139, 87) or Color3.fromRGB(42, 46, 56)
			btn.Text = string.format("%s: %s", opts.Text, state and "ON" or "OFF")
		end
		refresh()

		btn.MouseButton1Click:Connect(function()
			state = not state
			refresh()
			if opts.Callback then
				task.spawn(opts.Callback, state)
			end
		end)
		if state and opts.Callback then
			task.spawn(opts.Callback, state)
		end
		return { Value = state }
	end

	function FallbackGroup:AddSlider(_, opts)
		local val = opts.Default or opts.Min or 100
		local minV = opts.Min or 50
		local maxV = opts.Max or 500
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 30)
		btn.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = frame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		local function refresh()
			btn.Text = string.format("%s: %d (+25)", opts.Text, val)
		end
		refresh()

		btn.MouseButton1Click:Connect(function()
			val = val + 25
			if val > maxV then val = minV end
			refresh()
			if opts.Callback then
				task.spawn(opts.Callback, val)
			end
		end)
		return { Value = val }
	end

	function FallbackGroup:AddButton(opts)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 30)
		btn.BackgroundColor3 = Color3.fromRGB(65, 110, 195)
		btn.Text = opts.Text or "Button"
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = frame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		btn.MouseButton1Click:Connect(function()
			if opts.Func then
				task.spawn(opts.Func)
			end
		end)
	end

	function FallbackGroup:AddDropdown(_, opts)
		local values = opts.Values or { "Nearest (Ближайший)" }
		local idx = (type(opts.Default) == "number") and opts.Default or 1
		local current = values[idx] or values[1]

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 30)
		btn.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 11
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Text = (opts.Text or "Fruit") .. ": " .. tostring(current)
		btn.Parent = frame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		btn.MouseButton1Click:Connect(function()
			if #values == 0 then return end
			idx = (idx % #values) + 1
			current = values[idx]
			btn.Text = (opts.Text or "Fruit") .. ": " .. tostring(current)
			if opts.Callback then
				task.spawn(opts.Callback, current)
			end
		end)

		local obj = {}
		function obj:SetValues(newVals)
			values = newVals or { "Nearest (Ближайший)" }
			idx = 1
			current = values[1]
			btn.Text = (opts.Text or "Fruit") .. ": " .. tostring(current)
			if opts.Callback and current then
				task.spawn(opts.Callback, current)
			end
		end
		return obj
	end

	TargetGroup = FallbackGroup
end

-- ==================== ЭЛЕМЕНТЫ МЕНЮ ====================
safeAddToggle(TargetGroup, "Esp_Fruit", {
	Text = "Esp Fruit",
	Default = Config.FruitESP,
	Callback = function(p286)
		DevilFruitESP = p286
		Config.FruitESP = p286
		saveConfig()

		if p286 then
			task.spawn(function()
				while DevilFruitESP do
					DevEsp()
					task.wait(0.25)
				end
			end)
		else
			clearHandleFruitESP()
		end
	end
})

local initialOptions = { "Nearest (Ближайший)" }
for _, name in ipairs(getFruitNamesList()) do
	table.insert(initialOptions, name)
end

local FruitDropdown = safeAddDropdown(TargetGroup, "Select_Fruit", {
	Values = initialOptions,
	Default = 1,
	Multi = false,
	Text = "Select Fruit",
	Callback = function(val)
		State.SelectedFruit = val
	end
})

safeAddButton(TargetGroup, {
	Text = "Refresh Fruits",
	Func = function()
		scanFruitsNow()
		local opts = { "Nearest (Ближайший)" }
		for _, name in ipairs(getFruitNamesList()) do
			table.insert(opts, name)
		end
		if FruitDropdown and FruitDropdown.SetValues then
			FruitDropdown:SetValues(opts)
		end
	end
})

safeAddSlider(TargetGroup, "Fruit_Fly_Speed", {
	Text = "Fly Speed",
	Default = FruitTweenSpeed,
	Min = Config.MinSpeed,
	Max = Config.MaxSpeed,
	Rounding = 0,
	Callback = function(val)
		FruitTweenSpeed = val
		Config.TweenSpeed = val
		saveConfig()
	end
})

safeAddToggle(TargetGroup, "Tween_Fruit", {
	Text = "Fly To Fruit",
	Default = false,
	Callback = function(state)
		AutoTweenFruit = state
		if state then
			task.spawn(runFruitFlightLoop)
		else
			stopFlight()
		end
	end
})

-- ==================== ОБЩИЙ ЦИКЛ ====================
RunService.Heartbeat:Connect(function()
	local now = os.clock()

	if State.PendingRescanAt and now >= State.PendingRescanAt then
		scanFruitsNow()
	elseif now - State.LastScanTime >= Config.FruitScanInterval then
		scanFruitsNow()
	end

	if Config.AutoStoreFruit and (now - State.LastStoreTime >= Config.StoreInterval) then
		State.LastStoreTime = now
		task.spawn(storeOwnedFruitsNow)
	end

	if Config.AutoFactory and (now - State.LastFactoryScanTime >= Config.FactoryScanInterval) then
		State.LastFactoryScanTime = now
		State.FactoryTarget = findFactoryTarget()
		local _, hrp = getCharacterParts()
		if State.FactoryTarget and State.FactoryTarget.part and State.FactoryTarget.part.Parent and hrp then
			if not State.FlyingToFruit and not State.FlyingToIsland then
				State.FlyingToFactory = true
				local dToCore = (State.FactoryTarget.part.Position - hrp.Position).Magnitude
				if dToCore > 18 then
					flyToPosition(State.FactoryTarget.part.Position, Vector3.new(0, 14, 0), true, nil)
				end
			end
		elseif State.FlyingToFactory then
			stopFlight()
		end
	end

	if now - State.LastDistTime >= Config.DistanceUpdateInterval then
		State.LastDistTime = now
		if ServerClockLabel and ServerClockLabel.Parent then
			ServerClockLabel.Text = CurrentSeaKey .. " | Srv: " .. getServerClockText()
		end
	end
end)

scanFruitsNow()
if Config.AutoStoreFruit then
	task.spawn(storeOwnedFruitsNow)
end
