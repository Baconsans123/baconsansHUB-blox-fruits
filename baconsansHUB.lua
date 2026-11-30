local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")

local HUB_NAME = "baconsansHUB"
local CONFIG_FILE = HUB_NAME .. "_config.json"

local player = Players.LocalPlayer or Players.PlayerAdded:Wait()
local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 15)
if not playerGui then
	warn(HUB_NAME .. ": PlayerGui not found")
	return
end

local oldGui = playerGui:FindFirstChild(HUB_NAME .. "_Gui")
if oldGui then
	pcall(function()
		oldGui:Destroy()
	end)
end

local gui = Instance.new("ScreenGui")
gui.Name = HUB_NAME .. "_Gui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local SEA_1_ISLANDS = {
	{ name = "Starter Island", pos = Vector3.new(0, 25, 0), questPos = Vector3.new(1050, 22, 1550) },
	{ name = "Jungle", pos = Vector3.new(-1250, 35, 180), questPos = Vector3.new(-1600, 38, 150) },
	{ name = "Pirate Village", pos = Vector3.new(1150, 35, 420), questPos = Vector3.new(1060, 17, 430) },
	{ name = "Desert", pos = Vector3.new(950, 35, -1450), questPos = Vector3.new(895, 7, -1440) },
	{ name = "Frozen Village", pos = Vector3.new(1100, 45, -3400), questPos = Vector3.new(1385, 88, -3200) },
	{ name = "Marine Fortress", pos = Vector3.new(-2400, 55, -1650), questPos = Vector3.new(-2705, 25, -1725) },
	{ name = "Sky Island", pos = Vector3.new(-4600, 720, -280), questPos = Vector3.new(-4840, 718, -2620) },
	{ name = "Prison", pos = Vector3.new(4850, 40, 720), questPos = Vector3.new(5310, 416, 735) },
	{ name = "Colosseum", pos = Vector3.new(-1450, 45, -2950), questPos = Vector3.new(-1420, 8, -2980) },
	{ name = "Magma Village", pos = Vector3.new(-5200, 50, 4200), questPos = Vector3.new(-5430, 80, 4305) },
	{ name = "Underwater City", pos = Vector3.new(6100, -180, 1500), questPos = Vector3.new(6115, 18, 1560) },
	{ name = "Fountain City", pos = Vector3.new(5200, 55, -4100), questPos = Vector3.new(5130, 38, -4120) },
}

local SEA_2_ISLANDS = {
	{ name = "Kingdom of Rose", pos = Vector3.new(-320, 75, 1200), questPos = Vector3.new(-340, 73, 305) },
	{ name = "Cafe", pos = Vector3.new(-380, 75, 295), questPos = Vector3.new(-380, 75, 295) },
	{ name = "Green Zone", pos = Vector3.new(-2450, 85, -3100), questPos = Vector3.new(-2430, 73, -3320) },
	{ name = "Graveyard", pos = Vector3.new(-5400, 20, -480), questPos = Vector3.new(-5495, 48, -685) },
	{ name = "Snow Mountain", pos = Vector3.new(1350, 420, -6100), questPos = Vector3.new(1380, 402, -6150) },
	{ name = "Hot and Cold", pos = Vector3.new(-5800, 30, -5200), questPos = Vector3.new(-5425, 16, -5350) },
	{ name = "Cursed Ship", pos = Vector3.new(920, 125, 3300), questPos = Vector3.new(930, 122, 3310) },
	{ name = "Ice Castle", pos = Vector3.new(5400, 85, -6200), questPos = Vector3.new(5520, 85, -6120) },
	{ name = "Forgotten Island", pos = Vector3.new(-3150, 240, -10500), questPos = Vector3.new(-3055, 240, -10205) },
	{ name = "Dark Arena", pos = Vector3.new(3780, 15, -3460), questPos = Vector3.new(3780, 15, -3460) },
}

local SEA_3_ISLANDS = {
	{ name = "Port Town", pos = Vector3.new(-290, 45, 5500), questPos = Vector3.new(-265, 45, 5510) },
	{ name = "Hydra Island", pos = Vector3.new(5220, 605, 345), questPos = Vector3.new(5310, 605, 330) },
	{ name = "Great Tree", pos = Vector3.new(2250, 26, -6450), questPos = Vector3.new(2265, 26, -6455) },
	{ name = "Floating Turtle", pos = Vector3.new(-13250, 332, -7750), questPos = Vector3.new(-13245, 332, -7745) },
	{ name = "Castle on the Sea", pos = Vector3.new(-5080, 315, -3160), questPos = Vector3.new(-5085, 315, -3155) },
	{ name = "Haunted Castle", pos = Vector3.new(-9515, 142, 5535), questPos = Vector3.new(-9510, 142, 5530) },
	{ name = "Sea of Treats", pos = Vector3.new(-2050, 65, -12300), questPos = Vector3.new(-2045, 65, -12295) },
	{ name = "Tiki Outpost", pos = Vector3.new(-16220, 10, 420), questPos = Vector3.new(-16215, 10, 425) },
}

local SEA_PLACE_IDS = {}

local function isMobileDevice()
	local okTouch, hasTouch = pcall(function() return UserInputService.TouchEnabled end)
	local okKb, hasKb = pcall(function() return UserInputService.KeyboardEnabled end)
	hasTouch = okTouch and hasTouch or false
	hasKb = okKb and hasKb or false
	if hasTouch and not hasKb then return true end
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return hasTouch and math.min(vp.X, vp.Y) <= 650
end

local mobile = isMobileDevice()

local function detectSea()
	if SEA_PLACE_IDS[game.PlaceId] then
		return SEA_PLACE_IDS[game.PlaceId]
	end
	local okAttr, attrSea = pcall(function() return Workspace:GetAttribute("Sea") end)
	if okAttr and type(attrSea) == "number" and (attrSea == 1 or attrSea == 2 or attrSea == 3) then
		return attrSea
	end
	if Workspace:FindFirstChild("ThirdSea") or Workspace:FindFirstChild("Sea3") or Workspace:FindFirstChild("TikiOutpost") then
		return 3
	end
	if Workspace:FindFirstChild("SecondSea") or Workspace:FindFirstChild("Sea2") then
		return 2
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local p = root.Position
		if p.X < -8500 or p.Z < -8800 then
			return 3
		elseif p.Y > 650 or p.Z < -3200 then
			return 2
		end
	end
	return 1
end

local CHEST_COLLECT_RADIUS = 14
local CHEST_APPROACH_OFFSET = Vector3.new(0, 3.2, 0)
local ISLAND_CHEST_RADIUS = 900
local ISLAND_HOP_TIMEOUT = 10
local QUEST_AREA_RADIUS = 1200
local ENEMY_SAFE_HEIGHT = 14
local ENEMY_ATTACK_RADIUS = 21.5
local NPC_CACHE_TTL = 0.45
local QUEST_CACHE_TTL = 0.75
local FRUIT_CACHE_TTL = 0.65
local FRUIT_MAX_PART_SIZE = 18
local FRUIT_MAX_MODEL_EXTENT = 24

local state = {
	espFruits = true,
	fruitTp = false,
	chestFarm = false,
	npcFarm = false,
	autoQuest = false,
	questIslandIdx = 1,
	autoAttack = true,
	attackCooldown = 0.06,
	npcFilter = "",
	weaponMode = "Auto",
	flyToIsland = false,
	flySpeed = 240,
	espMaxDistance = 50000,
	fpsBoost = false,
	minimized = false,
	activeTab = "Farm",
	detectedSea = 1,
	islandIdx = 1,
}

local PERSISTED_KEYS = {
	"espFruits", "fruitTp", "chestFarm", "npcFarm", "autoQuest", "questIslandIdx",
	"autoAttack", "attackCooldown", "npcFilter", "weaponMode",
	"flyToIsland", "flySpeed", "espMaxDistance", "fpsBoost",
	"minimized", "activeTab", "islandIdx"
}

local function safeIsFile(path)
	if type(isfile) == "function" then
		local ok, res = pcall(isfile, path)
		if ok then return res == true end
	end
	return false
end

local function safeReadFile(path)
	if type(readfile) == "function" then
		local ok, res = pcall(readfile, path)
		if ok and type(res) == "string" then return res end
	end
	return nil
end

local function safeWriteFile(path, content)
	if type(writefile) == "function" then
		pcall(writefile, path, content)
	end
end

local function normalizeStateValue(key, defaultVal, rawVal)
	if rawVal == nil then return nil end
	local targetType = type(defaultVal)
	if targetType == "number" then
		local num = tonumber(rawVal)
		if num then
			if key == "questIslandIdx" or key == "islandIdx" then
				return math.max(1, math.floor(num))
			end
			return num
		end
	elseif targetType == "boolean" and type(rawVal) == "boolean" then
		return rawVal
	elseif targetType == "string" and type(rawVal) == "string" then
		return rawVal
	end
	return nil
end

local function loadSavedState()
	local decoded = nil
	if safeIsFile(CONFIG_FILE) then
		local raw = safeReadFile(CONFIG_FILE)
		if type(raw) == "string" and raw ~= "" then
			local okJson, tbl = pcall(function() return HttpService:JSONDecode(raw) end)
			if okJson and type(tbl) == "table" then decoded = tbl end
		end
	end
	if not decoded then
		local okAttr, rawAttr = pcall(function() return player:GetAttribute(HUB_NAME .. "_SavedState") end)
		if okAttr and type(rawAttr) == "string" and rawAttr ~= "" then
			local okJson, tbl = pcall(function() return HttpService:JSONDecode(rawAttr) end)
			if okJson and type(tbl) == "table" then decoded = tbl end
		end
	end
	if type(decoded) == "table" then
		for _, k in ipairs(PERSISTED_KEYS) do
			local normalized = normalizeStateValue(k, state[k], decoded[k])
			if normalized ~= nil then state[k] = normalized end
		end
	end
end

local isDestroying = false
local function saveState()
	if isDestroying then return end
	local payload = {}
	for _, k in ipairs(PERSISTED_KEYS) do payload[k] = state[k] end
	local okEnc, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
	if not okEnc or type(encoded) ~= "string" then return end
	safeWriteFile(CONFIG_FILE, encoded)
	pcall(function() player:SetAttribute(HUB_NAME .. "_SavedState", encoded) end)
end

loadSavedState()
state.minimized = false
state.detectedSea = detectSea()

local connections = {}
local running = true
local isScanningWorld = false
local targetNpcModel = nil
local targetNpcAssignedAt = 0
local lastAttack = 0
local lastQuestInteract = 0
local lastChestCollectAt = 0
local noclipActiveLastTick = false

local cachedNpcList = {}
local cachedNpcAt = 0
local cachedNpcFilterKey = ""
local cachedNpcIslandKey = ""

local cachedQuestPos, cachedQuestPrompt, cachedQuestClick, cachedQuestAt, cachedQuestKey = nil, nil, nil, 0, ""
local cachedInteractEntries, cachedInteractsAt = {}, 0
local cachedFruitEntries, cachedFruitAt = {}, 0

local chestList, chestCooldowns = {}, {}
local activeChestInst, activeChestClaimedAt = nil, 0
local routeIslandIdx, routeIslandStartedAt = nil, 0
local fruitEspMap = {}

local function trackConnection(conn)
	if conn then table.insert(connections, conn) end
	return conn
end

local function invalidateCaches()
	cachedNpcAt, cachedQuestAt, cachedInteractsAt, cachedFruitAt = 0, 0, 0, 0
end

local function resetCombatAndQuestTargets()
	targetNpcModel, targetNpcAssignedAt = nil, 0
	invalidateCaches()
end

local function resetChestRoute()
	activeChestInst, activeChestClaimedAt, routeIslandIdx, routeIslandStartedAt = nil, 0, nil, 0
end

local function getActiveSeaNumber()
	return state.detectedSea or detectSea()
end

local function getCurrentIslands()
	local s = getActiveSeaNumber()
	if s == 3 then return SEA_3_ISLANDS end
	if s == 2 then return SEA_2_ISLANDS end
	return SEA_1_ISLANDS
end

local function getSelectedQuestIsland()
	local islands = getCurrentIslands()
	if #islands == 0 then return nil end
	state.questIslandIdx = math.clamp(state.questIslandIdx or 1, 1, #islands)
	return islands[state.questIslandIdx]
end

local function getSelectedFlyIsland()
	local islands = getCurrentIslands()
	if #islands == 0 then return nil end
	state.islandIdx = math.clamp(state.islandIdx or 1, 1, #islands)
	return islands[state.islandIdx]
end

local function findClosestIslandIndex(pos, islands)
	if not pos or not islands or #islands == 0 then return 1 end
	local bestIdx, bestDist = 1, math.huge
	for i, isl in ipairs(islands) do
		local d = (isl.pos - pos).Magnitude
		if d < bestDist then bestDist, bestIdx = d, i end
	end
	return bestIdx
end

local function getAnchor(inst)
	if not inst or not inst.Parent then return nil end
	if inst:IsA("BasePart") then return inst end
	if inst:IsA("Tool") then
		local h = inst:FindFirstChild("Handle", true)
		return (h and h:IsA("BasePart")) and h or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	if inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart", true) or inst:FindFirstChild("Handle", true) or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function isInAnyPlayerInventoryOrChar(inst)
	if not inst then return true end
	for _, plr in ipairs(Players:GetPlayers()) do
		local bp = plr:FindFirstChild("Backpack")
		if bp and (inst == bp or inst:IsDescendantOf(bp)) then return true end
		local char = plr.Character
		if char and (inst == char or inst:IsDescendantOf(char)) then return true end
	end
	local hasOwner = false
	pcall(function()
		if inst:GetAttribute("Owner") or inst:GetAttribute("Player") or inst:GetAttribute("UserId") then
			hasOwner = true
		end
	end)
	return hasOwner
end

local function isChest(inst)
	if not inst or not inst.Parent or not inst:IsDescendantOf(Workspace) then return false end
	if not (inst:IsA("Model") or inst:IsA("BasePart")) then return false end
	if inst:FindFirstChildOfClass("Humanoid") or isInAnyPlayerInventoryOrChar(inst) then return false end
	local n = string.lower(inst.Name)
	if string.find(n, "chest", 1, true) then
		return getAnchor(inst) ~= nil
	end
	return false
end

local function isChestOnCooldown(inst, now)
	local exp = chestCooldowns[inst]
	return exp ~= nil and exp > now
end

local function markChestProcessed(inst, now, duration)
	if inst then chestCooldowns[inst] = now + (duration or 18) end
	if activeChestInst == inst then
		activeChestInst, activeChestClaimedAt = nil, 0
	end
end

local function triggerChestCollect(chestInst, root)
	if not chestInst or not chestInst.Parent or not root or not root.Parent then return end
	pcall(function()
		for _, d in ipairs(chestInst:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Enabled then
				if type(fireproximityprompt) == "function" then
					pcall(fireproximityprompt, d)
				else
					d:InputHoldBegin()
					task.delay(0.03, function()
						if d and d.Parent then pcall(function() d:InputHoldEnd() end) end
					end)
				end
			elseif d:IsA("BasePart") and type(firetouchinterest) == "function" then
				pcall(firetouchinterest, root, d, 0)
				task.delay(0.02, function()
					if root and root.Parent and d and d.Parent then pcall(firetouchinterest, root, d, 1) end
				end)
			end
		end
	end)
end

local function advanceChestRoute(islands, now, fromIndex)
	if not islands or #islands == 0 then return nil end
	local nextIdx = ((fromIndex or routeIslandIdx or 1) % #islands) + 1
	routeIslandIdx, routeIslandStartedAt, state.islandIdx = nextIdx, now, nextIdx
	return islands[nextIdx]
end

local function findNextChestOrRouteIsland(now)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return nil, nil, nil end
	local islands = getCurrentIslands()
	if not routeIslandIdx or routeIslandIdx < 1 or routeIslandIdx > #islands then
		routeIslandIdx = findClosestIslandIndex(root.Position, islands)
		routeIslandStartedAt = now
	end
	if activeChestInst then
		if isChest(activeChestInst) and not isChestOnCooldown(activeChestInst, now) and (now - activeChestClaimedAt < 7) then
			local p = getAnchor(activeChestInst)
			if p then return activeChestInst, p, nil end
		end
		activeChestInst, activeChestClaimedAt = nil, 0
	end
	local curIsl = islands[routeIslandIdx]
	if curIsl and (now - routeIslandStartedAt) >= ISLAND_HOP_TIMEOUT then
		return nil, nil, advanceChestRoute(islands, now, routeIslandIdx)
	end
	local bestInst, bestPart, bestDist = nil, nil, math.huge
	for i = #chestList, 1, -1 do
		local obj = chestList[i]
		if not isChest(obj) then
			table.remove(chestList, i)
		elseif not isChestOnCooldown(obj, now) then
			local p = getAnchor(obj)
			if p and curIsl and ((p.Position - curIsl.pos).Magnitude <= ISLAND_CHEST_RADIUS) then
				local d = (p.Position - root.Position).Magnitude
				if d < bestDist then bestDist, bestInst, bestPart = d, obj, p end
			end
		end
	end
	if bestInst and bestPart then
		activeChestInst, activeChestClaimedAt = bestInst, now
		return bestInst, bestPart, nil
	end
	return nil, nil, advanceChestRoute(islands, now, routeIslandIdx)
end

local FRUIT_ATTR_KEYS = { "FruitName", "Fruit", "DevilFruit", "BloxFruit", "ItemName" }
local GENERIC_FRUIT_NAMES = {
	["fruit"] = true, ["fruits"] = true, ["blox fruit"] = true, ["devil fruit"] = true,
	["handle"] = true, ["model"] = true, ["part"] = true, ["meshpart"] = true,
	["island"] = true, ["ocean"] = true, ["water"] = true, ["map"] = true, ["spawn"] = true,
}

local function isGenericName(str)
	if type(str) ~= "string" then return true end
	local clean = string.lower(string.gsub(str, "^%s*(.-)%s*$", "%1"))
	return clean == "" or #clean < 2 or GENERIC_FRUIT_NAMES[clean] == true
end

local function hasFruitAttribute(inst)
	if not inst then return false end
	for _, attrKey in ipairs(FRUIT_ATTR_KEYS) do
		local okVal, val = pcall(function() return inst:GetAttribute(attrKey) end)
		if okVal and val ~= nil then
			if type(val) == "boolean" and val == true then return true end
			if type(val) == "string" and val ~= "" and not isGenericName(val) then return true end
		end
	end
	return false
end

local function isOversizedStructure(inst)
	if not inst then return true end
	if inst:IsA("BasePart") then
		local s = inst.Size
		return s.X > FRUIT_MAX_PART_SIZE or s.Y > FRUIT_MAX_PART_SIZE or s.Z > FRUIT_MAX_PART_SIZE
	elseif inst:IsA("Model") then
		local okBox, _, size = pcall(function() return inst:GetBoundingBox() end)
		if okBox and typeof(size) == "Vector3" then
			return size.X > FRUIT_MAX_MODEL_EXTENT or size.Y > FRUIT_MAX_MODEL_EXTENT or size.Z > FRUIT_MAX_MODEL_EXTENT
		end
	end
	return false
end

local function isFruit(inst)
	if not inst or not inst.Parent or inst == Workspace.Terrain or inst:IsA("Terrain") then return false end
	if not inst:IsDescendantOf(Workspace) or isInAnyPlayerInventoryOrChar(inst) then return false end
	if not (inst:IsA("Model") or inst:IsA("Tool") or inst:IsA("BasePart")) then return false end
	if inst:FindFirstChildOfClass("Humanoid") or isOversizedStructure(inst) then return false end

	local parent = inst.Parent
	local lowerParent = (parent and parent ~= Workspace) and string.lower(parent.Name) or ""
	if parent and parent ~= Workspace and (parent:IsA("Model") or parent:IsA("Tool")) then
		if string.find(lowerParent, "fruit", 1, true) or hasFruitAttribute(parent) then return false end
	end

	local n = string.lower(inst.Name)
	if string.find(n, "island", 1, true) or string.find(n, "tree", 1, true) or string.find(n, "map", 1, true) or string.find(n, "zone", 1, true) then
		return false
	end

	local inFruitsFolder = (lowerParent == "fruits")
	local hasNameMatch = string.find(n, "fruit", 1, true) ~= nil
	local hasAttr = hasFruitAttribute(inst)
	if not (inFruitsFolder or hasNameMatch or hasAttr) then return false end

	local anchor = getAnchor(inst)
	if not anchor or isOversizedStructure(anchor) then return false end
	return true
end

local function resolveFruitName(inst)
	if not inst or not inst.Parent then return "Fruit" end
	if not isGenericName(inst.Name) then return inst.Name end
	for _, attrKey in ipairs(FRUIT_ATTR_KEYS) do
		local okVal, val = pcall(function() return inst:GetAttribute(attrKey) end)
		if okVal and type(val) == "string" and not isGenericName(val) then return val end
	end
	for _, child in ipairs(inst:GetChildren()) do
		if child:IsA("StringValue") and not isGenericName(child.Value) then
			local cName = string.lower(child.Name)
			if string.find(cName, "fruit", 1, true) or string.find(cName, "name", 1, true) or string.find(cName, "item", 1, true) then
				return child.Value
			end
		end
	end
	return "Fruit"
end

local function getCachedFruits(now)
	local t = now or os.clock()
	if (t - cachedFruitAt) < FRUIT_CACHE_TTL then return cachedFruitEntries end
	local results = {}
	local fruitsFolder = Workspace:FindFirstChild("Fruits")
	if fruitsFolder then
		for _, child in ipairs(fruitsFolder:GetChildren()) do
			if isFruit(child) then
				local anchor = getAnchor(child)
				if anchor then table.insert(results, { inst = child, anchor = anchor }) end
			end
		end
	end
	if #results == 0 then
		for _, inst in ipairs(Workspace:GetDescendants()) do
			if (inst:IsA("Tool") or inst:IsA("Model")) and isFruit(inst) then
				local anchor = getAnchor(inst)
				if anchor then table.insert(results, { inst = inst, anchor = anchor }) end
			end
		end
	end
	cachedFruitEntries, cachedFruitAt = results, t
	return cachedFruitEntries
end

local function clearFruitEsp(inst)
	local entry = fruitEspMap[inst]
	if entry then
		if entry.billboard then pcall(function() entry.billboard:Destroy() end) end
		if entry.highlight then pcall(function() entry.highlight:Destroy() end) end
		fruitEspMap[inst] = nil
	end
end

local function syncFruitEsp(root, now)
	if not state.espFruits then
		for inst in pairs(fruitEspMap) do clearFruitEsp(inst) end
		return
	end
	local entries = getCachedFruits(now)
	local maxDist = state.espMaxDistance or 50000
	local visibleMap = {}
	for _, item in ipairs(entries) do
		if item.inst and item.inst.Parent and item.anchor and item.anchor.Parent then
			local dist = root and (item.anchor.Position - root.Position).Magnitude or 0
			if dist <= maxDist then visibleMap[item.inst] = { anchor = item.anchor, dist = dist } end
		end
	end
	for inst in pairs(fruitEspMap) do
		if not visibleMap[inst] or not inst.Parent then clearFruitEsp(inst) end
	end
	for inst, info in pairs(visibleMap) do
		local entry = fruitEspMap[inst]
		if not entry then
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.new(0, 165, 0, 34)
			bb.StudsOffset = Vector3.new(0, 2.2, 0)
			bb.AlwaysOnTop = true
			bb.Adornee = info.anchor
			bb.Parent = gui

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, 0, 1, 0)
			lbl.BackgroundTransparency = 0.35
			lbl.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
			lbl.TextColor3 = Color3.fromRGB(255, 215, 70)
			lbl.TextScaled = true
			lbl.Font = Enum.Font.GothamBold
			lbl.Parent = bb

			local hl = Instance.new("Highlight")
			hl.FillColor = Color3.fromRGB(255, 195, 45)
			hl.OutlineColor = Color3.fromRGB(255, 255, 255)
			hl.FillTransparency = 0.45
			hl.Adornee = inst:IsA("Model") and inst or info.anchor
			hl.Parent = gui

			entry = { billboard = bb, label = lbl, highlight = hl, lastText = "" }
			fruitEspMap[inst] = entry
		end
		local formatted = string.format("%s [%dm]", resolveFruitName(inst), math.floor(info.dist))
		if entry.label and entry.lastText ~= formatted then
			entry.lastText = formatted
			entry.label.Text = formatted
		end
	end
end

local function findNearestFruitAnchor(root, now)
	if not root then return nil end
	local bestAnchor, bestDist = nil, math.huge
	for _, item in ipairs(getCachedFruits(now)) do
		if item.inst and item.inst.Parent and item.anchor and item.anchor.Parent and isFruit(item.inst) then
			local d = (item.anchor.Position - root.Position).Magnitude
			if d < bestDist then bestDist, bestAnchor = d, item.anchor end
		end
	end
	return bestAnchor
end

local TALKATIVE_OR_FRIENDLY_KEYWORDS = {
	"shop", "quest", "vendor", "merchant", "dealer", "seller", "trader", "exchange",
	"citizen", "villager", "civilian", "townsperson", "resident", "person",
	"bank", "storage", "home", "spawn", "guide", "trainer", "sensei", "master", "teacher",
	"captain", "barista", "bartender", "bloxy", "king", "queen", "npc", "talk", "chat",
	"dialogue", "dialog", "story", "lore", "info", "helper", "worker", "giver"
}

local HOSTILE_KEYWORDS = {
	"bandit", "pirate", "marine", "boss", "raider", "enemy", "mob",
	"monster", "thug", "beast", "guard", "soldier", "brute", "fighter",
	"assassin", "samurai", "ninja", "knight", "cultist", "criminal",
	"outlaw", "mercenary", "fiend", "demon", "skeleton", "zombie", "ghost",
	"fishman", "prisoner", "magma", "cyborg"
}

local function hasTalkOrShopInteraction(model)
	if not model then return false end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Dialog") or d:IsA("DialogChoice") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
			return true
		end
	end
	return false
end

local function isHostileNpc(model)
	if not model or not model:IsA("Model") or hasTalkOrShopInteraction(model) then return false end
	local lowerName = string.lower(model.Name)
	for _, kw in ipairs(TALKATIVE_OR_FRIENDLY_KEYWORDS) do
		if string.find(lowerName, kw, 1, true) then return false end
	end
	for _, kw in ipairs(HOSTILE_KEYWORDS) do
		if string.find(lowerName, kw, 1, true) then return true end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.MaxHealth > 0
end

local function matchesNpcFilter(model)
	local filter = string.lower(string.gsub(state.npcFilter or "", "^%s*(.-)%s*$", "%1"))
	if filter == "" then return true end
	return string.find(string.lower(model.Name), filter, 1, true) ~= nil
end

local function isValidAliveNpc(model, nearIsland)
	if not model or not model.Parent or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return false end
	if Players:GetPlayerFromCharacter(model) or not isHostileNpc(model) or not matchesNpcFilter(model) then return false end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not (hum and hrp and hrp:IsA("BasePart")) or hum.Health <= 0 then return false end
	if nearIsland and (hrp.Position - nearIsland.pos).Magnitude > QUEST_AREA_RADIUS then return false end
	return true, hum, hrp
end

local function getNPCs(nearIsland, now)
	local currentTime = now or os.clock()
	local filterKey = string.lower(string.gsub(state.npcFilter or "", "^%s*(.-)%s*$", "%1"))
	local islKey = nearIsland and (tostring(nearIsland.name) .. "|" .. tostring(nearIsland.pos)) or "ALL"
	if cachedNpcFilterKey == filterKey and cachedNpcIslandKey == islKey and (currentTime - cachedNpcAt) < NPC_CACHE_TTL then
		return cachedNpcList
	end
	local npcs, seenModels = {}, {}
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("Humanoid") and obj.Health > 0 then
			local model = obj.Parent
			if model and model:IsA("Model") and not seenModels[model] then
				seenModels[model] = true
				if isValidAliveNpc(model, nearIsland) then table.insert(npcs, model) end
			end
		end
	end
	cachedNpcFilterKey, cachedNpcIslandKey, cachedNpcAt, cachedNpcList = filterKey, islKey, currentTime, npcs
	return npcs
end

local function getNearbyHostileNpcs(root, radius, now)
	if not root or not root.Parent then return {} end
	local nearby = {}
	local maxDist = radius or ENEMY_ATTACK_RADIUS
	for _, npc in ipairs(getNPCs(nil, now)) do
		local okNpc, hum, hrp = isValidAliveNpc(npc, nil)
		if okNpc and hum and hum.Health > 0 and hrp then
			local dist = (hrp.Position - root.Position).Magnitude
			if dist <= maxDist then
				table.insert(nearby, { model = npc, hum = hum, hrp = hrp, dist = dist })
			end
		end
	end
	table.sort(nearby, function(a, b) return a.dist < b.dist end)
	return nearby
end

local function equipPreferredWeapon(char)
	if not char or state.weaponMode == "Auto" then return end
	local backpack = player:FindFirstChild("Backpack")
	if not backpack then return end
	local mode = string.lower(state.weaponMode)
	for _, tool in ipairs(backpack:GetChildren()) do
		if tool:IsA("Tool") and string.find(string.lower(tool.Name), mode, 1, true) then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then pcall(function() hum:EquipTool(tool) end) end
			break
		end
	end
end

local function performAutoAttack(char, root, now)
	if not state.autoAttack or not char or not root or not root.Parent then return false end
	if (now - lastAttack) < (state.attackCooldown or 0.06) then return false end
	local nearby = getNearbyHostileNpcs(root, ENEMY_ATTACK_RADIUS, now)
	if #nearby == 0 then return false end
	lastAttack = now
	equipPreferredWeapon(char)
	local closestHrp = nearby[1].hrp
	if closestHrp and closestHrp.Parent then
		local lookTarget = Vector3.new(closestHrp.Position.X, root.Position.Y, closestHrp.Position.Z)
		if (lookTarget - root.Position).Magnitude > 0.1 then
			root.CFrame = CFrame.new(root.Position, lookTarget)
		end
	end
	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped then pcall(function() equipped:Activate() end) end
	return true
end

local function scanWorldObjects()
	if isScanningWorld then return end
	isScanningWorld = true
	local foundChests = {}
	for _, inst in ipairs(Workspace:GetDescendants()) do
		if isChest(inst) then table.insert(foundChests, inst) end
	end
	chestList = foundChests
	isScanningWorld = false
end

local function setCharacterNoclip(char, enabled)
	if not char or enabled == noclipActiveLastTick then return end
	noclipActiveLastTick = enabled
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then part.CanCollide = not enabled end
	end
end

local function moveTowards(root, targetPos, speed, dt)
	if not root or not root.Parent or not targetPos then return end
	local toTarget = targetPos - root.Position
	local dist = toTarget.Magnitude
	if dist <= 0.5 then
		root.AssemblyLinearVelocity = Vector3.zero
		return
	end
	local step = math.min(dist, math.max(10, speed or 240) * dt)
	local nextPos = root.Position + (toTarget.Unit * step)
	root.CFrame = CFrame.new(nextPos, nextPos + Vector3.new(toTarget.X, 0, toTarget.Z))
	root.AssemblyLinearVelocity = Vector3.zero
end

local function applyFpsBoost(enabled)
	if not enabled then return end
	pcall(function()
		Lighting.GlobalShadows = false
		Lighting.FogEnd = 1e9
	end)
	for _, v in ipairs(Workspace:GetDescendants()) do
		if v:IsA("BasePart") then
			pcall(function() v.Material = Enum.Material.SmoothPlastic; v.Reflectance = 0 end)
		elseif v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") then
			pcall(function() v.Enabled = false end)
		end
	end
end

local function buildUi()
	local frame = Instance.new("Frame")
	frame.Name = "MainFrame"
	frame.Size = mobile and UDim2.new(0, 290, 0, 250) or UDim2.new(0, 320, 0, 275)
	frame.Position = UDim2.new(0, 24, 0, 80)
	frame.BackgroundColor3 = Color3.fromRGB(22, 24, 32)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui

	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -70, 0, 32)
	title.Position = UDim2.new(0, 10, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = HUB_NAME .. " (Sea " .. tostring(getActiveSeaNumber()) .. ")"
	title.TextColor3 = Color3.fromRGB(240, 244, 255)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.Parent = frame

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.new(0, 28, 0, 24)
	minBtn.Position = UDim2.new(1, -64, 0, 4)
	minBtn.BackgroundColor3 = Color3.fromRGB(45, 49, 64)
	minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	minBtn.Text = "-"
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 14
	minBtn.Parent = frame

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 28, 0, 24)
	closeBtn.Position = UDim2.new(1, -32, 0, 4)
	closeBtn.BackgroundColor3 = Color3.fromRGB(130, 38, 48)
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Text = "X"
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 14
	closeBtn.Parent = frame

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -16, 1, -40)
	body.Position = UDim2.new(0, 8, 0, 36)
	body.BackgroundTransparency = 1
	body.ScrollBarThickness = 4
	body.CanvasSize = UDim2.new(0, 0, 0, 340)
	body.Visible = not state.minimized
	body.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = body

	local function makeToggle(labelText, key, order)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -6, 0, 30)
		btn.LayoutOrder = order
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 13
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = body

		local function refreshText()
			local active = state[key] == true
			btn.Text = string.format("%s: %s", labelText, active and "ON" or "OFF")
			btn.BackgroundColor3 = active and Color3.fromRGB(36, 125, 78) or Color3.fromRGB(42, 46, 60)
		end

		refreshText()
		trackConnection(btn.MouseButton1Click:Connect(function()
			state[key] = not state[key]
			if key == "fpsBoost" and state.fpsBoost then applyFpsBoost(true)
			elseif key == "chestFarm" and not state.chestFarm then resetChestRoute()
			elseif key == "npcFarm" or key == "autoQuest" then resetCombatAndQuestTargets() end
			refreshText()
			saveState()
		end))
	end

	makeToggle("NPC Farm", "npcFarm", 1)
	makeToggle("Auto Quest", "autoQuest", 2)
	makeToggle("Chest Farm", "chestFarm", 3)
	makeToggle("Auto Attack", "autoAttack", 4)
	makeToggle("Fruit ESP", "espFruits", 5)
	makeToggle("Fruit TP", "fruitTp", 6)
	makeToggle("Fly To Island", "flyToIsland", 7)
	makeToggle("FPS Boost", "fpsBoost", 8)

	trackConnection(minBtn.MouseButton1Click:Connect(function()
		state.minimized = not state.minimized
		body.Visible = not state.minimized
		frame.Size = state.minimized
			and (mobile and UDim2.new(0, 290, 0, 34) or UDim2.new(0, 320, 0, 34))
			or (mobile and UDim2.new(0, 290, 0, 250) or UDim2.new(0, 320, 0, 275))
		saveState()
	end))

	trackConnection(closeBtn.MouseButton1Click:Connect(function()
		isDestroying = true
		running = false
		for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
		table.clear(connections)
		for inst in pairs(fruitEspMap) do clearFruitEsp(inst) end
		pcall(function() gui:Destroy() end)
	end))
end

buildUi()
task.spawn(scanWorldObjects)

trackConnection(Workspace.DescendantAdded:Connect(function(inst)
	if not running then return end
	if isChest(inst) then table.insert(chestList, inst) end
end))

trackConnection(Workspace.DescendantRemoving:Connect(function(inst)
	if not running then return end
	chestCooldowns[inst] = nil
	if activeChestInst == inst then activeChestInst, activeChestClaimedAt = nil, 0 end
	if fruitEspMap[inst] then clearFruitEsp(inst) end
end))

local lastWorldScan, lastEspSync = 0, 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	if not running then return end
	local now = os.clock()

	if (now - lastWorldScan) >= 5 then
		lastWorldScan = now
		task.spawn(scanWorldObjects)
	end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")

	if (now - lastEspSync) >= 0.45 then
		lastEspSync = now
		syncFruitEsp(root, now)
	end

	if not root or not root.Parent then
		setCharacterNoclip(char, false)
		return
	end

	setCharacterNoclip(char, state.chestFarm or state.npcFarm or state.autoQuest or state.fruitTp or state.flyToIsland)

	if state.autoAttack then
		performAutoAttack(char, root, now)
	end

	if state.fruitTp then
		local fruitAnchor = findNearestFruitAnchor(root, now)
		if fruitAnchor then
			moveTowards(root, fruitAnchor.Position + Vector3.new(0, 3, 0), math.max(state.flySpeed or 240, 260), dt)
			return
		end
	end

	if state.chestFarm then
		local chestInst, chestPart, nextIsland = findNextChestOrRouteIsland(now)
		if chestInst and chestPart then
			moveTowards(root, chestPart.Position + CHEST_APPROACH_OFFSET, state.flySpeed or 240, dt)
			if (root.Position - chestPart.Position).Magnitude <= CHEST_COLLECT_RADIUS and (now - lastChestCollectAt) >= 0.12 then
				lastChestCollectAt = now
				triggerChestCollect(chestInst, root)
				markChestProcessed(chestInst, now, 18)
			end
			return
		elseif nextIsland then
			moveTowards(root, nextIsland.pos + Vector3.new(0, 15, 0), state.flySpeed or 240, dt)
			return
		end
	end

	if state.npcFarm then
		local qIsl = state.autoQuest and getSelectedQuestIsland() or nil
		local validNpc, hum, hrp = isValidAliveNpc(targetNpcModel, qIsl)
		if not validNpc then
			local bestModel, bestDist = nil, math.huge
			for _, m in ipairs(getNPCs(qIsl, now)) do
				local okNpc, _, mHrp = isValidAliveNpc(m, qIsl)
				if okNpc and mHrp then
					local d = (mHrp.Position - root.Position).Magnitude
					if d < bestDist then bestDist, bestModel = d, m end
				end
			end
			targetNpcModel, targetNpcAssignedAt = bestModel, now
			validNpc, hum, hrp = isValidAliveNpc(targetNpcModel, qIsl)
		end

		if validNpc and hrp and hum and hum.Health > 0 then
			moveTowards(root, hrp.Position + Vector3.new(0, ENEMY_SAFE_HEIGHT, 0), state.flySpeed or 240, dt)
			return
		end
	end

	if state.flyToIsland then
		local isl = getSelectedFlyIsland()
		if isl then
			moveTowards(root, isl.pos + Vector3.new(0, 15, 0), state.flySpeed or 240, dt)
		end
	end
end))
