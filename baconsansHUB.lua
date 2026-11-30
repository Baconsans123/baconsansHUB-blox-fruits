local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")

local HUB_NAME = "baconsansHUB"
local CONFIG_FILE = HUB_NAME .. "_config.json"

local player = Players.LocalPlayer
if not player then
	player = Players.PlayerAdded:Wait()
end

local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 15)
if not playerGui then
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
	local okTouch, hasTouch = pcall(function()
		return UserInputService.TouchEnabled
	end)
	local okKb, hasKb = pcall(function()
		return UserInputService.KeyboardEnabled
	end)
	hasTouch = okTouch and hasTouch or false
	hasKb = okKb and hasKb or false

	if hasTouch and not hasKb then
		return true
	end
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if hasTouch and math.min(vp.X, vp.Y) <= 650 then
		return true
	end
	return false
end

local mobile = isMobileDevice()

local function detectSea()
	if SEA_PLACE_IDS[game.PlaceId] then
		return SEA_PLACE_IDS[game.PlaceId]
	end

	local okAttr, attrSea = pcall(function()
		return Workspace:GetAttribute("Sea")
	end)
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

local WEAPON_MODES = { "Auto", "Melee", "Sword", "Fruit", "Gun" }

local CHEST_COLLECT_RADIUS = 14
local CHEST_APPROACH_OFFSET = Vector3.new(0, 3.2, 0)
local ISLAND_CHEST_RADIUS = 900
local ISLAND_HOP_TIMEOUT = 10
local QUEST_AREA_RADIUS = 1200
local ENEMY_SAFE_HEIGHT = 14
local ENEMY_ATTACK_RADIUS = 21.5
local NPC_CACHE_TTL = 0.45
local QUEST_CACHE_TTL = 0.75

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
		return nil
	elseif targetType == "boolean" then
		if type(rawVal) == "boolean" then return rawVal end
		return nil
	elseif targetType == "string" then
		if type(rawVal) == "string" then return rawVal end
		return nil
	end
	return nil
end

local function loadSavedState()
	local decoded = nil

	if safeIsFile(CONFIG_FILE) then
		local raw = safeReadFile(CONFIG_FILE)
		if type(raw) == "string" and raw ~= "" then
			local okJson, tbl = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if okJson and type(tbl) == "table" then
				decoded = tbl
			end
		end
	end

	if not decoded then
		local okAttr, rawAttr = pcall(function()
			return player:GetAttribute(HUB_NAME .. "_SavedState")
		end)
		if okAttr and type(rawAttr) == "string" and rawAttr ~= "" then
			local okJson, tbl = pcall(function()
				return HttpService:JSONDecode(rawAttr)
			end)
			if okJson and type(tbl) == "table" then
				decoded = tbl
			end
		end
	end

	local okShared, sharedTbl = pcall(function()
		return type(shared) == "table" and shared[HUB_NAME .. "_SavedState"] or nil
	end)
	if not decoded and okShared and type(sharedTbl) == "table" then
		decoded = sharedTbl
	end

	if type(decoded) == "table" then
		for _, k in ipairs(PERSISTED_KEYS) do
			local normalized = normalizeStateValue(k, state[k], decoded[k])
			if normalized ~= nil then
				state[k] = normalized
			end
		end
	end
end

local isDestroying = false
local function saveState()
	if isDestroying then return end
	local payload = {}
	for _, k in ipairs(PERSISTED_KEYS) do
		payload[k] = state[k]
	end

	local okEnc, encoded = pcall(function()
		return HttpService:JSONEncode(payload)
	end)
	if not okEnc or type(encoded) ~= "string" then return end

	safeWriteFile(CONFIG_FILE, encoded)
	pcall(function()
		player:SetAttribute(HUB_NAME .. "_SavedState", encoded)
	end)
	pcall(function()
		if type(shared) == "table" then
			shared[HUB_NAME .. "_SavedState"] = payload
		end
	end)
end

loadSavedState()
state.detectedSea = detectSea()

local connections = {}
local running = true
local isScanningWorld = false
local targetNpcModel = nil
local targetNpcAssignedAt = 0
local activeQuestGoalPos = nil
local activeQuestPrompt = nil
local activeQuestClick = nil
local lastAttack = 0
local lastQuestInteract = 0
local lastChestCollectAt = 0
local noclipActiveLastTick = false

local cachedNpcList = {}
local cachedNpcAt = 0
local cachedNpcFilterKey = ""
local cachedNpcIslandKey = ""

local cachedQuestPos = nil
local cachedQuestPrompt = nil
local cachedQuestClick = nil
local cachedQuestAt = 0
local cachedQuestKey = ""

local cachedInteractEntries = {}
local cachedInteractsAt = 0

local chestList = {}
local chestCooldowns = {}
local activeChestInst = nil
local activeChestClaimedAt = 0
local routeIslandIdx = nil
local routeIslandStartedAt = 0

local fruitEspMap = {}

local function trackConnection(conn)
	if conn then
		table.insert(connections, conn)
	end
	return conn
end

local function invalidateCaches()
	cachedNpcAt = 0
	cachedQuestAt = 0
	cachedInteractsAt = 0
end

local function resetCombatAndQuestTargets()
	targetNpcModel = nil
	targetNpcAssignedAt = 0
	activeQuestGoalPos = nil
	activeQuestPrompt = nil
	activeQuestClick = nil
	invalidateCaches()
end

local function resetChestRoute()
	activeChestInst = nil
	activeChestClaimedAt = 0
	routeIslandIdx = nil
	routeIslandStartedAt = 0
end

local function getActiveSeaNumber()
	return state.detectedSea or detectSea()
end

local function getCurrentIslands()
	local s = getActiveSeaNumber()
	if s == 3 then
		return SEA_3_ISLANDS
	elseif s == 2 then
		return SEA_2_ISLANDS
	end
	return SEA_1_ISLANDS
end

local function getSelectedQuestIsland()
	local islands = getCurrentIslands()
	if #islands == 0 then return nil end
	local idx = math.clamp(state.questIslandIdx or 1, 1, #islands)
	state.questIslandIdx = idx
	return islands[idx]
end

local function getSelectedFlyIsland()
	local islands = getCurrentIslands()
	if #islands == 0 then return nil end
	local idx = math.clamp(state.islandIdx or 1, 1, #islands)
	state.islandIdx = idx
	return islands[idx]
end

local function findClosestIslandIndex(pos, islands)
	if not pos or not islands or #islands == 0 then return 1 end
	local bestIdx = 1
	local bestDist = math.huge
	for i, isl in ipairs(islands) do
		local d = (isl.pos - pos).Magnitude
		if d < bestDist then
			bestDist = d
			bestIdx = i
		end
	end
	return bestIdx
end

local function getAnchor(inst)
	if not inst or not inst.Parent then return nil end
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Tool") then
		local h = inst:FindFirstChild("Handle", true)
		return (h and h:IsA("BasePart")) and h or inst:FindFirstChildWhichIsA("BasePart", true)
	elseif inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart", true) or inst:FindFirstChild("Handle", true) or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function isInAnyPlayerInventoryOrChar(inst)
	if not inst then return true end
	for _, plr in ipairs(Players:GetPlayers()) do
		local bp = plr:FindFirstChild("Backpack")
		if bp and (inst == bp or inst:IsDescendantOf(bp)) then
			return true
		end
		local char = plr.Character
		if char and (inst == char or inst:IsDescendantOf(char)) then
			return true
		end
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
	if inst:FindFirstChildOfClass("Humanoid") then return false end
	if isInAnyPlayerInventoryOrChar(inst) then return false end

	local n = string.lower(inst.Name)
	if n == "chest1" or n == "chest2" or n == "chest3" or string.find(n, "chest", 1, true) then
		return getAnchor(inst) ~= nil
	end
	return false
end

local function isChestOnCooldown(inst, now)
	local exp = chestCooldowns[inst]
	return exp ~= nil and exp > now
end

local function markChestProcessed(inst, now, duration)
	if inst then
		chestCooldowns[inst] = now + (duration or 18)
	end
	if activeChestInst == inst then
		activeChestInst = nil
		activeChestClaimedAt = 0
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
					pcall(function()
						d:InputHoldBegin()
						task.delay(0.03, function()
							if d and d.Parent then
								pcall(function()
									d:InputHoldEnd()
								end)
							end
						end)
					end)
				end
			elseif d:IsA("BasePart") and type(firetouchinterest) == "function" then
				pcall(firetouchinterest, root, d, 0)
				task.delay(0.02, function()
					if root and root.Parent and d and d.Parent then
						pcall(firetouchinterest, root, d, 1)
					end
				end)
			end
		end
	end)

	local anchor = getAnchor(chestInst)
	if anchor and anchor:IsA("BasePart") and type(firetouchinterest) == "function" then
		pcall(firetouchinterest, root, anchor, 0)
		task.delay(0.02, function()
			if root and root.Parent and anchor and anchor.Parent then
				pcall(firetouchinterest, root, anchor, 1)
			end
		end)
	end
end

local function advanceChestRoute(islands, now, fromIndex)
	if not islands or #islands == 0 then return nil end
	local baseIdx = fromIndex or routeIslandIdx or 1
	local nextIdx = (baseIdx % #islands) + 1
	routeIslandIdx = nextIdx
	routeIslandStartedAt = now
	state.islandIdx = nextIdx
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
		local valid = isChest(activeChestInst) and not isChestOnCooldown(activeChestInst, now) and (now - activeChestClaimedAt < 7)
		if valid then
			local p = getAnchor(activeChestInst)
			if p then
				return activeChestInst, p, nil
			end
		end
		activeChestInst = nil
		activeChestClaimedAt = 0
	end

	local curIsl = islands[routeIslandIdx]
	if curIsl and (now - routeIslandStartedAt) >= ISLAND_HOP_TIMEOUT then
		return nil, nil, advanceChestRoute(islands, now, routeIslandIdx)
	end

	local bestIslandChestInst = nil
	local bestIslandChestPart = nil
	local bestIslandDist = math.huge

	for i = #chestList, 1, -1 do
		local obj = chestList[i]
		if not isChest(obj) then
			table.remove(chestList, i)
		elseif not isChestOnCooldown(obj, now) then
			local p = getAnchor(obj)
			if p then
				local inCurIsland = curIsl and ((p.Position - curIsl.pos).Magnitude <= ISLAND_CHEST_RADIUS)
				if inCurIsland then
					local d = (p.Position - root.Position).Magnitude
					if d < bestIslandDist then
						bestIslandDist = d
						bestIslandChestInst = obj
						bestIslandChestPart = p
					end
				end
			end
		end
	end

	if bestIslandChestInst and bestIslandChestPart then
		activeChestInst = bestIslandChestInst
		activeChestClaimedAt = now
		return bestIslandChestInst, bestIslandChestPart, nil
	end

	return nil, nil, advanceChestRoute(islands, now, routeIslandIdx)
end

local function hasFruitAttribute(inst)
	for _, attrKey in ipairs({ "FruitName", "Fruit", "DevilFruit", "BloxFruit", "ItemName", "Type" }) do
		local okVal, val = pcall(function()
			return inst:GetAttribute(attrKey)
		end)
		if okVal and val ~= nil then
			if type(val) == "boolean" and val == true then
				return true
			elseif type(val) == "string" and val ~= "" then
				return true
			end
		end
	end
	return false
end

local function isFruit(inst)
	if not inst or not inst.Parent or inst == Workspace.Terrain or inst:IsA("Terrain") then return false end
	if not inst:IsDescendantOf(Workspace) then return false end
	if isInAnyPlayerInventoryOrChar(inst) then return false end
	if not (inst:IsA("Model") or inst:IsA("Tool") or inst:IsA("BasePart")) then return false end
	if inst:FindFirstChildOfClass("Humanoid") then return false end
	if inst:IsA("BasePart") and (inst.Size.X > 25 or inst.Size.Y > 25 or inst.Size.Z > 25) then return false end

	local parent = inst.Parent
	local lowerParent = (parent and parent ~= Workspace) and string.lower(parent.Name) or ""
	if parent and parent ~= Workspace and (parent:IsA("Model") or parent:IsA("Tool")) then
		if string.find(lowerParent, "fruit", 1, true) or hasFruitAttribute(parent) then
			return false
		end
	end

	if lowerParent ~= "" and (lowerParent == "fruits" or string.find(lowerParent, "fruit", 1, true)) then
		return getAnchor(inst) ~= nil
	end

	local n = string.lower(inst.Name)
	if string.find(n, "fruit", 1, true) or hasFruitAttribute(inst) then
		return getAnchor(inst) ~= nil
	end

	if inst:IsA("Model") or inst:IsA("Tool") then
		for _, child in ipairs(inst:GetChildren()) do
			if string.find(string.lower(child.Name), "fruit", 1, true) then
				return getAnchor(inst) ~= nil
			end
		end
	end

	return false
end

local GENERIC_FRUIT_NAMES = {
	["fruit"] = true,
	["blox fruit"] = true,
	["devil fruit"] = true,
	["handle"] = true,
	["model"] = true,
	["part"] = true,
	["meshpart"] = true,
}

local function isGenericName(str)
	if type(str) ~= "string" then return true end
	local clean = string.lower(string.gsub(str, "^%s*(.-)%s*$", "%1"))
	if clean == "" or #clean < 2 then return true end
	return GENERIC_FRUIT_NAMES[clean] == true
end

local function resolveFruitName(inst)
	if not inst or not inst.Parent then return "Fruit" end

	if not isGenericName(inst.Name) then
		return inst.Name
	end

	for _, attrKey in ipairs({ "FruitName", "ItemName", "DisplayName", "Name", "Type" }) do
		local okVal, val = pcall(function()
			return inst:GetAttribute(attrKey)
		end)
		if okVal and type(val) == "string" and not isGenericName(val) then
			return val
		end
	end

	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("StringValue") and not isGenericName(d.Value) then
			local dName = string.lower(d.Name)
			if string.find(dName, "fruit", 1, true) or string.find(dName, "name", 1, true) or string.find(dName, "item", 1, true) or string.find(dName, "type", 1, true) then
				return d.Value
			end
		elseif not isGenericName(d.Name) and not d:IsA("Weld") and not d:IsA("WeldConstraint") and not d:IsA("Motor6D") and not d:IsA("Attachment") and not d:IsA("TouchTransmitter") then
			if string.find(string.lower(d.Name), "fruit", 1, true) then
				return d.Name
			end
		end
	end

	if inst.Parent and inst.Parent ~= Workspace and not isGenericName(inst.Parent.Name) and string.find(string.lower(inst.Parent.Name), "fruit", 1, true) then
		return inst.Parent.Name
	end

	return inst.Name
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
		if d:IsA("BillboardGui") then
			local bbName = string.lower(d.Name)
			if string.find(bbName, "quest", 1, true) or string.find(bbName, "shop", 1, true) or string.find(bbName, "npc", 1, true) or string.find(bbName, "talk", 1, true) then
				return true
			end
			for _, lbl in ipairs(d:GetDescendants()) do
				if lbl:IsA("TextLabel") or lbl:IsA("TextButton") then
					local t = string.lower(tostring(lbl.Text or ""))
					if string.find(t, "quest", 1, true) or string.find(t, "shop", 1, true) or string.find(t, "talk to", 1, true) or string.find(t, "npc", 1, true) then
						return true
					end
				end
			end
		end
	end
	return false
end

local function isHostileNpc(model)
	if not model or not model:IsA("Model") then return false end

	if hasTalkOrShopInteraction(model) then
		return false
	end

	local okAttrHostile, attrHostile = pcall(function()
		return model:GetAttribute("Hostile") or model:GetAttribute("IsEnemy") or model:GetAttribute("Enemy") or model:GetAttribute("Aggro")
	end)
	if okAttrHostile and attrHostile == true then
		return true
	end

	local okAttrFriendly, attrFriendly = pcall(function()
		return model:GetAttribute("Friendly") or model:GetAttribute("IsFriendly") or model:GetAttribute("QuestGiver") or model:GetAttribute("Shop") or model:GetAttribute("NPC")
	end)
	if okAttrFriendly and attrFriendly == true then
		return false
	end

	local lowerName = string.lower(model.Name)
	for _, kw in ipairs(TALKATIVE_OR_FRIENDLY_KEYWORDS) do
		if string.find(lowerName, kw, 1, true) then
			return false
		end
	end

	for _, kw in ipairs(HOSTILE_KEYWORDS) do
		if string.find(lowerName, kw, 1, true) then
			return true
		end
	end

	local parent = model.Parent
	if parent then
		local pName = string.lower(parent.Name)
		if string.find(pName, "enem", 1, true) or string.find(pName, "hostile", 1, true) or string.find(pName, "mob", 1, true) or string.find(pName, "bandit", 1, true) or string.find(pName, "monster", 1, true) then
			return true
		end
		if string.find(pName, "friendly", 1, true) or string.find(pName, "npc", 1, true) or string.find(pName, "quest", 1, true) or string.find(pName, "shop", 1, true) or string.find(pName, "villager", 1, true) then
			return false
		end
	end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.MaxHealth > 0 then
		return true
	end

	return false
end

local function matchesNpcFilter(model)
	local filter = string.lower(string.gsub(state.npcFilter or "", "^%s*(.-)%s*$", "%1"))
	if filter == "" then
		return true
	end
	return string.find(string.lower(model.Name), filter, 1, true) ~= nil
end

local function isValidAliveNpc(model, nearIsland)
	if not model or not model.Parent or not model:IsA("Model") then return false end
	if not model:IsDescendantOf(Workspace) then return false end
	if Players:GetPlayerFromCharacter(model) then return false end
	if not isHostileNpc(model) then return false end
	if not matchesNpcFilter(model) then return false end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not (hum and hrp and hrp:IsA("BasePart")) then return false end
	if hum.Health <= 0 then return false end
	if nearIsland and (hrp.Position - nearIsland.pos).Magnitude > QUEST_AREA_RADIUS then
		return false
	end
	return true, hum, hrp
end

local function isGuiTreeVisible(inst)
	local cur = inst
	while cur and cur ~= playerGui do
		if cur:IsA("GuiObject") and not cur.Visible then
			return false
		elseif cur:IsA("ScreenGui") and not cur.Enabled then
			return false
		end
		cur = cur.Parent
	end
	return true
end

local function hasActiveQuestState()
	local ok, active = pcall(function()
		for _, g in ipairs(playerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g.Name ~= HUB_NAME .. "_Gui" and g.Enabled then
				local gName = string.lower(g.Name)
				local isQuestGui = string.find(gName, "quest", 1, true) ~= nil
				for _, obj in ipairs(g:GetDescendants()) do
					if obj:IsA("TextLabel") and isGuiTreeVisible(obj) then
						local txt = string.lower(tostring(obj.Text or ""))
						if txt ~= "" then
							if string.match(txt, "%d+%s*/%s*%d+") and (isQuestGui or string.find(txt, "defeat", 1, true) or string.find(txt, "kill", 1, true) or string.find(txt, "quest", 1, true) or string.find(txt, "уб", 1, true)) then
								return true
							end
							if isQuestGui and (string.find(txt, "defeat", 1, true) or string.find(txt, "kill", 1, true) or string.find(txt, "progress", 1, true)) then
								return true
							end
						end
					end
				end
			end
		end
		return false
	end)
	return ok and active or false
end

local QUEST_ACCEPT_WORDS = {
	"accept", "confirm", "start", "take", "yes", "ok", "okay", "begin", "agree", "принять", "взять", "начать", "да"
}

local function tryAcceptQuestDialogButtons()
	pcall(function()
		for _, g in ipairs(playerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g.Name ~= HUB_NAME .. "_Gui" and g.Enabled then
				for _, obj in ipairs(g:GetDescendants()) do
					if (obj:IsA("TextButton") or obj:IsA("ImageButton")) and isGuiTreeVisible(obj) then
						local btnName = string.lower(obj.Name)
						local btnText = obj:IsA("TextButton") and string.lower(tostring(obj.Text or "")) or ""
						local matched = false
						for _, kw in ipairs(QUEST_ACCEPT_WORDS) do
							if string.find(btnName, kw, 1, true) or string.find(btnText, kw, 1, true) then
								matched = true
								break
							end
						end
						if matched then
							if type(firesignal) == "function" then
								pcall(firesignal, obj.MouseButton1Click)
								pcall(firesignal, obj.Activated)
							end
							pcall(function()
								obj:Activate()
							end)
						end
					end
				end
			end
		end
	end)
end

local function isQuestKeywordMatch(str)
	if not str or str == "" then return false end
	return string.find(str, "quest", 1, true) ~= nil
		or string.find(str, "giver", 1, true) ~= nil
		or string.find(str, "mission", 1, true) ~= nil
		or string.find(str, "task", 1, true) ~= nil
		or string.find(str, "npc", 1, true) ~= nil
		or string.find(str, "квест", 1, true) ~= nil
end

local function refreshInteractCache(now)
	if (now - cachedInteractsAt) < QUEST_CACHE_TTL then
		return cachedInteractEntries
	end
	local list = {}
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("ProximityPrompt") and obj.Enabled then
			local parent = obj.Parent
			local part = parent and (parent:IsA("BasePart") and parent or getAnchor(parent))
			if part then
				local pName = string.lower(parent and parent.Name or "")
				local mName = string.lower(parent and parent.Parent and parent.Parent.Name or "")
				local aText = string.lower(tostring(obj.ActionText or "") .. " " .. tostring(obj.ObjectText or ""))
				table.insert(list, {
					prompt = obj,
					click = nil,
					pos = part.Position,
					isQuest = isQuestKeywordMatch(pName) or isQuestKeywordMatch(mName) or isQuestKeywordMatch(aText),
				})
			end
		elseif obj:IsA("ClickDetector") then
			local parent = obj.Parent
			local part = parent and (parent:IsA("BasePart") and parent or getAnchor(parent))
			if part then
				local pName = string.lower(parent and parent.Name or "")
				local mName = string.lower(parent and parent.Parent and parent.Parent.Name or "")
				table.insert(list, {
					prompt = nil,
					click = obj,
					pos = part.Position,
					isQuest = isQuestKeywordMatch(pName) or isQuestKeywordMatch(mName),
				})
			end
		end
	end
	cachedInteractEntries = list
	cachedInteractsAt = now
	return cachedInteractEntries
end

local function refreshQuestTargetCache(questIsland, now)
	if not questIsland then return nil, nil, nil end
	local anchorPos = questIsland.questPos or questIsland.pos
	local key = tostring(questIsland.name) .. "|" .. tostring(anchorPos)
	if cachedQuestKey == key and (now - cachedQuestAt) < QUEST_CACHE_TTL then
		return cachedQuestPos, cachedQuestPrompt, cachedQuestClick
	end

	local bestPos = nil
	local bestPrompt = nil
	local bestClick = nil
	local bestScoreDist = math.huge

	for _, entry in ipairs(refreshInteractCache(now)) do
		local fromQuest = (entry.pos - anchorPos).Magnitude
		if fromQuest <= QUEST_AREA_RADIUS then
			if entry.isQuest or fromQuest < 180 then
				local weightedDist = entry.isQuest and (fromQuest * 0.5) or fromQuest
				if weightedDist < bestScoreDist then
					bestScoreDist = weightedDist
					bestPos = entry.pos + Vector3.new(0, 3.5, 0)
					bestPrompt = entry.prompt
					bestClick = entry.click
				end
			end
		end
	end

	if not bestPos then
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("Model") and not Players:GetPlayerFromCharacter(obj) and not isHostileNpc(obj) then
				if isQuestKeywordMatch(string.lower(obj.Name)) then
					local hrp = getAnchor(obj)
					if hrp then
						local fromQuest = (hrp.Position - anchorPos).Magnitude
						if fromQuest <= QUEST_AREA_RADIUS and fromQuest < bestScoreDist then
							bestScoreDist = fromQuest
							bestPos = hrp.Position + Vector3.new(0, 3.5, 0)
							bestPrompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
							bestClick = obj:FindFirstChildWhichIsA("ClickDetector", true)
						end
					end
				end
			end
		end
	end

	cachedQuestKey = key
	cachedQuestAt = now
	cachedQuestPos = bestPos or (anchorPos + Vector3.new(0, 3.5, 0))
	cachedQuestPrompt = bestPrompt
	cachedQuestClick = bestClick
	return cachedQuestPos, cachedQuestPrompt, cachedQuestClick
end

local function fireInteractEntry(prompt, click)
	if prompt and prompt.Parent and prompt:IsA("ProximityPrompt") and prompt.Enabled then
		if type(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, prompt)
		else
			pcall(function()
				prompt:InputHoldBegin()
				task.delay(0.04, function()
					if prompt and prompt.Parent then
						pcall(function()
							prompt:InputHoldEnd()
						end)
					end
				end)
			end)
		end
	end
	if click and click.Parent and click:IsA("ClickDetector") then
		if type(fireclickdetector) == "function" then
			pcall(fireclickdetector, click)
		end
	end
end

local function triggerQuestInteract(root, prompt, click, now)
	if not root or not root.Parent then return end
	fireInteractEntry(prompt, click)

	local entries = refreshInteractCache(now)
	for i = #entries, 1, -1 do
		local item = entries[i]
		local validPrompt = item.prompt and item.prompt.Parent and item.prompt.Enabled
		local validClick = item.click and item.click.Parent
		if not validPrompt and not validClick then
			table.remove(entries, i)
		elseif (item.pos - root.Position).Magnitude <= 18 then
			fireInteractEntry(item.prompt, item.click)
		end
	end

	task.delay(0.15, tryAcceptQuestDialogButtons)
	task.delay(0.45, tryAcceptQuestDialogButtons)
end

local function getNPCs(nearIsland, now)
	local currentTime = now or os.clock()
	local filterKey = string.lower(string.gsub(state.npcFilter or "", "^%s*(.-)%s*$", "%1"))
	local islKey = nearIsland and (tostring(nearIsland.name) .. "|" .. tostring(nearIsland.pos)) or "ALL"

	if cachedNpcFilterKey == filterKey and cachedNpcIslandKey == islKey and (currentTime - cachedNpcAt) < NPC_CACHE_TTL then
		return cachedNpcList
	end

	local npcs = {}
	local seenModels = {}

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("Humanoid") and obj.Health > 0 then
			local model = obj.Parent
			if model and model:IsA("Model") and not seenModels[model] then
				seenModels[model] = true
				if isValidAliveNpc(model, nearIsland) then
					table.insert(npcs, model)
				end
			end
		end
	end

	cachedNpcFilterKey = filterKey
	cachedNpcIslandKey = islKey
	cachedNpcAt = currentTime
	cachedNpcList = npcs
	return npcs
end

local function scanWorldObjects()
	if isScanningWorld then return end
	isScanningWorld = true

	local foundChests = {}
	for _, inst in ipairs(Workspace:GetDescendants()) do
		if isChest(inst) then
			table.insert(foundChests, inst)
		end
	end
	chestList = foundChests

	isScanningWorld = false
end

local function clearFruitEsp(inst)
	local entry = fruitEspMap[inst]
	if entry then
		if entry.billboard then
			pcall(function() entry.billboard:Destroy() end)
		end
		if entry.highlight then
			pcall(function() entry.highlight:Destroy() end)
		end
		fruitEspMap[inst] = nil
	end
end

local function syncFruitEsp(root)
	if not state.espFruits then
		for inst in pairs(fruitEspMap) do
			clearFruitEsp(inst)
		end
		return
	end

	local activeFruits = {}
	for _, inst in ipairs(Workspace:GetDescendants()) do
		if isFruit(inst) then
			local anchor = getAnchor(inst)
			if anchor then
				local dist = root and (anchor.Position - root.Position).Magnitude or 0
				if dist <= (state.espMaxDistance or 50000) then
					activeFruits[inst] = { anchor = anchor, dist = dist }
				end
			end
		end
	end

	for inst in pairs(fruitEspMap) do
		if not activeFruits[inst] or not inst.Parent then
			clearFruitEsp(inst)
		end
	end

	for inst, info in pairs(activeFruits) do
		local entry = fruitEspMap[inst]
		if not entry then
			local bb = Instance.new("BillboardGui")
			bb.Name = HUB_NAME .. "_FruitESP"
			bb.Size = UDim2.new(0, 160, 0, 36)
			bb.StudsOffset = Vector3.new(0, 2.5, 0)
			bb.AlwaysOnTop = true
			bb.Adornee = info.anchor
			bb.Parent = gui

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, 0, 1, 0)
			lbl.BackgroundTransparency = 0.35
			lbl.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
			lbl.TextColor3 = Color3.fromRGB(255, 215, 70)
			lbl.TextScaled = true
			lbl.Font = Enum.Font.GothamBold
			lbl.Parent = bb

			local hl = Instance.new("Highlight")
			hl.Name = HUB_NAME .. "_FruitHighlight"
			hl.FillColor = Color3.fromRGB(255, 195, 45)
			hl.OutlineColor = Color3.fromRGB(255, 255, 255)
			hl.FillTransparency = 0.45
			hl.OutlineTransparency = 0.1
			hl.Adornee = inst:IsA("Model") and inst or info.anchor
			hl.Parent = gui

			entry = { billboard = bb, label = lbl, highlight = hl }
			fruitEspMap[inst] = entry
		end

		if entry.label then
			local fName = resolveFruitName(inst)
			entry.label.Text = string.format("%s [%dm]", fName, math.floor(info.dist))
		end
	end
end

local function findNearestFruitAnchor(root)
	if not root then return nil end
	local bestAnchor = nil
	local bestDist = math.huge
	for _, inst in ipairs(Workspace:GetDescendants()) do
		if isFruit(inst) then
			local anchor = getAnchor(inst)
			if anchor then
				local d = (anchor.Position - root.Position).Magnitude
				if d < bestDist then
					bestDist = d
					bestAnchor = anchor
				end
			end
		end
	end
	return bestAnchor
end

local function setCharacterNoclip(char, enabled)
	if not char then return end
	if enabled == noclipActiveLastTick then return end
	noclipActiveLastTick = enabled
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = not enabled
		end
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

local function equipPreferredWeapon(char)
	if not char or state.weaponMode == "Auto" then return end
	local backpack = player:FindFirstChild("Backpack")
	if not backpack then return end

	local targetTool = nil
	for _, tool in ipairs(backpack:GetChildren()) do
		if tool:IsA("Tool") then
			local tName = string.lower(tool.Name)
			local mode = string.lower(state.weaponMode)
			if string.find(tName, mode, 1, true) then
				targetTool = tool
				break
			end
		end
	end

	if targetTool then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			pcall(function()
				hum:EquipTool(targetTool)
			end)
		end
	end
end

local function performAutoAttack(char, now)
	if not state.autoAttack then return end
	if (now - lastAttack) < (state.attackCooldown or 0.06) then return end
	lastAttack = now

	equipPreferredWeapon(char)
	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped then
		pcall(function()
			equipped:Activate()
		end)
	end
end

local function applyFpsBoost(enabled)
	if enabled then
		pcall(function()
			Lighting.GlobalShadows = false
			Lighting.FogEnd = 1e9
		end)
		for _, v in ipairs(Workspace:GetDescendants()) do
			if v:IsA("BasePart") then
				pcall(function()
					v.Material = Enum.Material.SmoothPlastic
					v.Reflectance = 0
				end)
			elseif v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") then
				pcall(function()
					v.Enabled = false
				end)
			end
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

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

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
			if key == "fpsBoost" and state.fpsBoost then
				applyFpsBoost(true)
			elseif key == "chestFarm" and not state.chestFarm then
				resetChestRoute()
			elseif key == "npcFarm" or key == "autoQuest" then
				resetCombatAndQuestTargets()
			end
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
		for _, conn in ipairs(connections) do
			pcall(function() conn:Disconnect() end)
		end
		table.clear(connections)
		for inst in pairs(fruitEspMap) do
			clearFruitEsp(inst)
		end
		pcall(function() gui:Destroy() end)
	end))
end

buildUi()
task.spawn(scanWorldObjects)

trackConnection(Workspace.DescendantAdded:Connect(function(inst)
	if not running then return end
	if isChest(inst) then
		table.insert(chestList, inst)
	end
end))

trackConnection(Workspace.DescendantRemoving:Connect(function(inst)
	if not running then return end
	if chestCooldowns[inst] then
		chestCooldowns[inst] = nil
	end
	if activeChestInst == inst then
		activeChestInst = nil
		activeChestClaimedAt = 0
	end
	if fruitEspMap[inst] then
		clearFruitEsp(inst)
	end
end))

local lastWorldScan = 0
local lastEspSync = 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	if not running then return end
	local now = os.clock()

	if (now - lastWorldScan) >= 5 then
		lastWorldScan = now
		task.spawn(scanWorldObjects)
	end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")

	if (now - lastEspSync) >= 0.35 then
		lastEspSync = now
		syncFruitEsp(root)
	end

	if not root or not root.Parent then
		setCharacterNoclip(char, false)
		return
	end

	local needsNoclip = state.chestFarm or state.npcFarm or state.autoQuest or state.fruitTp or state.flyToIsland
	setCharacterNoclip(char, needsNoclip)

	if state.fruitTp then
		local fruitAnchor = findNearestFruitAnchor(root)
		if fruitAnchor then
			moveTowards(root, fruitAnchor.Position + Vector3.new(0, 3, 0), math.max(state.flySpeed or 240, 260), dt)
			return
		end
	end

	if state.chestFarm then
		local chestInst, chestPart, nextIsland = findNextChestOrRouteIsland(now)
		if chestInst and chestPart then
			local goal = chestPart.Position + CHEST_APPROACH_OFFSET
			moveTowards(root, goal, state.flySpeed or 240, dt)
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

	if state.autoQuest and not hasActiveQuestState() then
		local qIsl = getSelectedQuestIsland()
		if qIsl then
			local qPos, qPrompt, qClick = refreshQuestTargetCache(qIsl, now)
			activeQuestGoalPos = qPos
			activeQuestPrompt = qPrompt
			activeQuestClick = qClick
			if qPos then
				moveTowards(root, qPos, state.flySpeed or 240, dt)
				if (root.Position - qPos).Magnitude <= 12 and (now - lastQuestInteract) >= 0.8 then
					lastQuestInteract = now
					triggerQuestInteract(root, qPrompt, qClick, now)
				end
				return
			end
		end
	end

	if state.npcFarm then
		local qIsl = state.autoQuest and getSelectedQuestIsland() or nil
		local validNpc, hum, hrp = isValidAliveNpc(targetNpcModel, qIsl)
		if not validNpc then
			local npcs = getNPCs(qIsl, now)
			local bestModel, bestHum, bestHrp = nil, nil, nil
			local bestDist = math.huge
			for _, m in ipairs(npcs) do
				local okNpc, mHum, mHrp = isValidAliveNpc(m, qIsl)
				if okNpc and mHrp then
					local d = (mHrp.Position - root.Position).Magnitude
					if d < bestDist then
						bestDist = d
						bestModel, bestHum, bestHrp = m, mHum, mHrp
					end
				end
			end
			targetNpcModel = bestModel
			targetNpcAssignedAt = now
			validNpc, hum, hrp = isValidAliveNpc(targetNpcModel, qIsl)
		end

		if validNpc and hrp and hum and hum.Health > 0 then
			local attackPos = hrp.Position + Vector3.new(0, ENEMY_SAFE_HEIGHT, 0)
			moveTowards(root, attackPos, state.flySpeed or 240, dt)
			if (root.Position - hrp.Position).Magnitude <= ENEMY_ATTACK_RADIUS then
				performAutoAttack(char, now)
			end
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
