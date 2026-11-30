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
local QUEST_AREA_RADIUS = 1100
local ENEMY_SAFE_HEIGHT = 14
local ENEMY_ATTACK_RADIUS = 21.5
local NPC_CACHE_TTL = 0.45
local QUEST_CACHE_TTL = 0.75
local QUEST_RETRY_INTERVAL = 4.0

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
			if decoded[k] ~= nil and type(decoded[k]) == type(state[k]) then
				state[k] = decoded[k]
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
local lastQuestTakenAt = -999
local lastAttack = 0
local lastQuestInteract = 0
local noclipActiveLastTick = false

local cachedNpcList = {}
local cachedNpcAt = 0
local cachedNpcFilterKey = ""
local cachedNpcIslandKey = ""

local cachedQuestPos = nil
local cachedQuestPrompt = nil
local cachedQuestAt = 0
local cachedQuestKey = ""

local cachedPromptEntries = {}
local cachedPromptsAt = 0

local chestList = {}
local chestCooldowns = {}
local activeChestInst = nil
local activeChestClaimedAt = 0
local routeIslandIdx = nil
local routeIslandStartedAt = 0

local function invalidateCaches()
	cachedNpcAt = 0
	cachedQuestAt = 0
	cachedPromptsAt = 0
end

local function resetCombatAndQuestTargets()
	targetNpcModel = nil
	targetNpcAssignedAt = 0
	activeQuestGoalPos = nil
	activeQuestPrompt = nil
	lastQuestTakenAt = -999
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
	if not chestInst or not chestInst.Parent or not root then return end

	pcall(function()
		for _, d in ipairs(chestInst:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Enabled then
				if type(fireproximityprompt) == "function" then
					pcall(fireproximityprompt, d)
				else
					pcall(function()
						d:InputHoldBegin()
						task.delay(0.03, function()
							pcall(function()
								d:InputHoldEnd()
							end)
						end)
					end)
				end
			elseif d:IsA("BasePart") and type(firetouchinterest) == "function" then
				pcall(firetouchinterest, root, d, 0)
				task.delay(0.02, function()
					pcall(firetouchinterest, root, d, 1)
				end)
			end
		end
	end)

	local anchor = getAnchor(chestInst)
	if anchor and anchor:IsA("BasePart") and type(firetouchinterest) == "function" then
		pcall(firetouchinterest, root, anchor, 0)
		task.delay(0.02, function()
			pcall(firetouchinterest, root, anchor, 1)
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

	-- На текущем острове сундуки кончились — переходим по маршруту на следующий остров
	return nil, nil, advanceChestRoute(islands, now, routeIslandIdx)
end

local function isFruit(inst)
	if not inst or not inst.Parent or inst == Workspace.Terrain or inst:IsA("Terrain") then return false end
	if not inst:IsDescendantOf(Workspace) then return false end
	if isInAnyPlayerInventoryOrChar(inst) then return false end
	if not (inst:IsA("Model") or inst:IsA("Tool") or inst:IsA("BasePart")) then return false end
	if inst:FindFirstChildOfClass("Humanoid") then return false end
	if inst:IsA("BasePart") and (inst.Size.X > 25 or inst.Size.Y > 25 or inst.Size.Z > 25) then return false end

	if inst.Parent and inst.Parent.Name == "Fruits" then
		return getAnchor(inst) ~= nil
	end
	if (inst:IsA("Model") or inst:IsA("Tool")) and inst:FindFirstChild("Handle", true) then
		local n = string.lower(inst.Name)
		if string.find(n, "fruit") then
			return getAnchor(inst) ~= nil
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
			if string.find(dName, "fruit") or string.find(dName, "name") or string.find(dName, "item") or string.find(dName, "type") then
				return d.Value
			end
		elseif not isGenericName(d.Name) and not d:IsA("Weld") and not d:IsA("WeldConstraint") and not d:IsA("Motor6D") and not d:IsA("Attachment") and not d:IsA("TouchTransmitter") then
			if string.find(string.lower(d.Name), "fruit") then
				return d.Name
			end
		end
	end

	if inst.Parent and inst.Parent ~= Workspace and not isGenericName(inst.Parent.Name) and string.find(string.lower(inst.Parent.Name), "fruit") then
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

local function hasActiveQuestState(now)
	if (now - lastQuestTakenAt) < QUEST_RETRY_INTERVAL then
		return true
	end
	local ok, active = pcall(function()
		for _, g in ipairs(playerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g.Name ~= HUB_NAME .. "_Gui" and g.Enabled then
				local n = string.lower(g.Name)
				if string.find(n, "quest", 1, true) then
					for _, obj in ipairs(g:GetDescendants()) do
						if (obj:IsA("Frame") or obj:IsA("TextLabel")) and obj.Visible then
							local fName = string.lower(obj.Name)
							if string.find(fName, "quest", 1, true) or string.find(fName, "tracker", 1, true) or string.find(fName, "active", 1, true) or string.find(fName, "progress", 1, true) then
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

local function refreshPromptCache(now)
	if (now - cachedPromptsAt) < QUEST_CACHE_TTL then
		return cachedPromptEntries
	end
	local list = {}
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("ProximityPrompt") and obj.Enabled then
			local parent = obj.Parent
			local part = parent and (parent:IsA("BasePart") and parent or getAnchor(parent))
			if part then
				local pName = string.lower(parent and parent.Name or "")
				local mName = string.lower(parent and parent.Parent and parent.Parent.Name or "")
				table.insert(list, {
					prompt = obj,
					pos = part.Position,
					pName = pName,
					mName = mName,
				})
			end
		end
	end
	cachedPromptEntries = list
	cachedPromptsAt = now
	return cachedPromptEntries
end

local function refreshQuestTargetCache(questIsland, now)
	if not questIsland then return nil, nil end
	local anchorPos = questIsland.questPos or questIsland.pos
	local key = tostring(questIsland.name) .. "|" .. tostring(anchorPos)
	if cachedQuestKey == key and (now - cachedQuestAt) < QUEST_CACHE_TTL then
		return cachedQuestPos, cachedQuestPrompt
	end

	local bestPos = nil
	local bestPrompt = nil
	local bestDist = math.huge

	for _, entry in ipairs(refreshPromptCache(now)) do
		local fromQuest = (entry.pos - anchorPos).Magnitude
		if fromQuest <= QUEST_AREA_RADIUS then
			if string.find(entry.pName, "quest", 1, true)
				or string.find(entry.mName, "quest", 1, true)
				or string.find(entry.pName, "npc", 1, true)
				or string.find(entry.mName, "npc", 1, true)
				or fromQuest < 140
			then
				if fromQuest < bestDist then
					bestDist = fromQuest
					bestPos = entry.pos + Vector3.new(0, 3.5, 0)
					bestPrompt = entry.prompt
				end
			end
		end
	end

	if not bestPos then
		for _, obj in ipairs(Workspace:GetChildren()) do
			if obj:IsA("Model") and not Players:GetPlayerFromCharacter(obj) and not isHostileNpc(obj) then
				local n = string.lower(obj.Name)
				if string.find(n, "quest", 1, true) or string.find(n, "giver", 1, true) then
					local hrp = getAnchor(obj)
					if hrp then
						local fromQuest = (hrp.Position - anchorPos).Magnitude
						if fromQuest <= QUEST_AREA_RADIUS and fromQuest < bestDist then
							bestDist = fromQuest
							bestPos = hrp.Position + Vector3.new(0, 3.5, 0)
							bestPrompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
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
	return cachedQuestPos, cachedQuestPrompt
end

local function fireSinglePrompt(prompt)
	if not prompt or not prompt.Parent or not prompt:IsA("ProximityPrompt") or not prompt.Enabled then
		return
	end
	if type(fireproximityprompt) == "function" then
		pcall(fireproximityprompt, prompt)
	else
		pcall(function()
			prompt:InputHoldBegin()
			task.delay(0.04, function()
				pcall(function()
					prompt:InputHoldEnd()
				end)
			end)
		end)
	end
end

local function triggerQuestInteract(root, prompt, now)
	if not root then return end
	fireSinglePrompt(prompt)

	local prompts = refreshPromptCache(now)
	for i = #prompts, 1, -1 do
		local item = prompts[i]
		local pr = item.prompt
		if not pr or not pr.Parent or not pr.Enabled then
			table.remove(prompts, i)
		elseif (item.pos - root.Position).Magnitude <= 16 then
			fireSinglePrompt(pr)
		end
	end

	lastQuestTakenAt = now
end

local function getNPCs(nearIsland, now)
	local filterKey = string.lower(string.gsub(state.npcFilter or "", "^%s*(.-)%s*$", "%1"))
	local islKey = nearIsland and (tostring(nearIsland.name) .. "|" .. tostring(nearIsland.pos)) or "ALL"
	if cachedNpcFilterKey == filterKey and cachedNpcIslandKey == islKey and (now - cachedNpcAt) < NPC_CACHE_TTL then
		return cachedNpcList
	end

	local npcs = {}
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("Humanoid") and obj.Health > 0 then
			local model = obj.Parent
			if model and model:IsA("Model") and not Players:GetPlayerFromCharacter(model) and isHostileNpc(model) and matchesNpcFilter(model) then
				local npcRoot = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
				if npcRoot then
					if not nearIsland or (npcRoot.Position - nearIsland.pos).Magnitude <= QUEST_AREA_RADIUS then
						table.insert(npcs, model)
					end
				end
			end
		end
	end

	cachedNpcFilterKey = filterKey
	cachedNpcIslandKey = islKey
	cachedNpcAt = now
	cachedNpcList = npcs
	return npcs
end

local function getNearestNPC(nearIsland, now)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return nil, nil end

	local nearest = nil
	local nearestHrp = nil
	local shortest = math.huge

	for _, npc in ipairs(getNPCs(nearIsland, now)) do
		local okNpc, _, npcRoot = isValidAliveNpc(npc, nearIsland)
		if okNpc and npcRoot then
			local distance = (root.Position - npcRoot.Position).Magnitude
			if distance < shortest then
				shortest = distance
				nearest = npc
				nearestHrp = npcRoot
			end
		end
	end

	return nearest, nearestHrp
end

local function pickToolForMode(char, backpack)
	local mode = state.weaponMode or "Auto"
	local tools = {}
	if backpack then
		for _, t in ipairs(backpack:GetChildren()) do
			if t:IsA("Tool") then table.insert(tools, t) end
		end
	end
	if char then
		for _, t in ipairs(char:GetChildren()) do
			if t:IsA("Tool") then table.insert(tools, t) end
		end
	end

	if mode == "Auto" then
		local equipped = char and char:FindFirstChildOfClass("Tool")
		return equipped or tools[1]
	end

	local lowerMode = string.lower(mode)
	for _, t in ipairs(tools) do
		local n = string.lower(t.Name)
		local tip = string.lower(tostring(t.ToolTip or ""))
		if mode == "Melee" and (string.find(n, "combat", 1, true) or string.find(n, "melee", 1, true) or string.find(n, "style", 1, true) or string.find(n, "fist", 1, true) or string.find(n, "step", 1, true) or string.find(n, "karate", 1, true)) then
			return t
		elseif mode == "Sword" and (string.find(n, "sword", 1, true) or string.find(n, "katana", 1, true) or string.find(n, "blade", 1, true) or string.find(n, "cutlass", 1, true) or string.find(tip, "sword", 1, true)) then
			return t
		elseif mode == "Fruit" and (string.find(n, "fruit", 1, true) or string.find(tip, "fruit", 1, true)) then
			return t
		elseif mode == "Gun" and (string.find(n, "gun", 1, true) or string.find(n, "pistol", 1, true) or string.find(n, "rifle", 1, true) or string.find(n, "bow", 1, true) or string.find(tip, "gun", 1, true)) then
			return t
		elseif string.find(n, lowerMode, 1, true) then
			return t
		end
	end

	return tools[1]
end

local vimService = nil
pcall(function()
	vimService = game:GetService("VirtualInputManager")
end)

local function attackNPC(npc, nearIsland)
	if not state.autoAttack or not isValidAliveNpc(npc, nearIsland) then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum and hum.Health > 0) then return end

	local backpack = player:FindFirstChild("Backpack")
	local chosenTool = pickToolForMode(char, backpack)
	if chosenTool and chosenTool.Parent ~= char then
		pcall(function()
			hum:EquipTool(chosenTool)
		end)
	end

	local activeTool = char:FindFirstChildOfClass("Tool") or chosenTool
	if activeTool then
		pcall(function()
			activeTool:Activate()
		end)
	end

	if not mobile and vimService and type(vimService.SendMouseButtonEvent) == "function" then
		pcall(function()
			vimService:SendMouseButtonEvent(0, 0, 0, true, game, 0)
			task.delay(0.01, function()
				pcall(function()
					vimService:SendMouseButtonEvent(0, 0, 0, false, game, 0)
				end)
			end)
		end)
	end
end

local espCache = {}
local partEspRegistry = {}
local fruitList = {}

local function clearEsp(inst)
	local entry = espCache[inst]
	if entry then
		if entry.part and partEspRegistry[entry.part] == inst then
			partEspRegistry[entry.part] = nil
		end
		if entry.hl then pcall(function() entry.hl:Destroy() end) end
		if entry.bb then pcall(function() entry.bb:Destroy() end) end
		espCache[inst] = nil
	end
end

local function clearAllEsp()
	for inst, _ in pairs(espCache) do
		clearEsp(inst)
	end
	table.clear(espCache)
	table.clear(partEspRegistry)
end

local function syncEspForObject(inst, rootPos)
	if not running or not inst or not inst.Parent or not inst:IsDescendantOf(Workspace) then
		clearEsp(inst)
		return false
	end

	if not isFruit(inst) or not state.espFruits then
		clearEsp(inst)
		return false
	end

	local color = Color3.fromRGB(255, 220, 70)
	local displayName = resolveFruitName(inst)

	local part = getAnchor(inst)
	if not part then
		clearEsp(inst)
		return false
	end

	local existingOwner = partEspRegistry[part]
	if existingOwner and existingOwner ~= inst then
		clearEsp(inst)
		return false
	end
	partEspRegistry[part] = inst

	local limitDist = state.espMaxDistance
	local distText = ""
	if rootPos then
		local d = math.floor((part.Position - rootPos).Magnitude)
		if d > limitDist then
			if espCache[inst] then
				espCache[inst].bb.Enabled = false
				espCache[inst].hl.Enabled = false
			end
			return true
		end
		distText = " [" .. tostring(d) .. "m]"
	end

	local entry = espCache[inst]
	if not entry then
		local hl = Instance.new("Highlight")
		hl.Name = HUB_NAME .. "_ESP_HL"
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.OutlineColor = Color3.new(1, 1, 1)
		hl.OutlineTransparency = 0.15
		hl.FillTransparency = 0.55
		hl.Adornee = inst
		hl.Parent = gui

		local bb = Instance.new("BillboardGui")
		bb.Name = HUB_NAME .. "_ESP_BB"
		bb.AlwaysOnTop = true
		bb.Size = UDim2.fromOffset(170, 20)
		bb.StudsOffset = Vector3.new(0, 2.2, 0)
		bb.MaxDistance = limitDist
		bb.Adornee = part
		bb.Parent = gui

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Lbl"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 12
		lbl.TextStrokeTransparency = 0.2
		lbl.Parent = bb

		entry = { hl = hl, bb = bb, lbl = lbl, part = part, name = displayName, color = color }
		espCache[inst] = entry
	else
		entry.part = part
		entry.bb.Adornee = part
		entry.name = displayName
		entry.color = color
	end

	entry.hl.Enabled = not state.fpsBoost
	entry.hl.FillColor = color
	entry.bb.MaxDistance = limitDist
	entry.bb.Enabled = true
	entry.lbl.Text = displayName .. distText
	entry.lbl.TextColor3 = color
	return true
end

local function refreshEspFast()
	if not running then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local rootPos = root and root.Position or nil
	local limitDist = state.espMaxDistance

	for inst, entry in pairs(espCache) do
		if not inst or not inst.Parent or not inst:IsDescendantOf(Workspace) or not state.espFruits then
			clearEsp(inst)
		else
			local part = entry.part
			if not part or not part.Parent then
				part = getAnchor(inst)
				entry.part = part
				if part then entry.bb.Adornee = part end
			end
			if not part then
				clearEsp(inst)
			elseif rootPos then
				local d = math.floor((part.Position - rootPos).Magnitude)
				if d > limitDist then
					entry.bb.Enabled = false
					entry.hl.Enabled = false
				else
					entry.bb.Enabled = true
					entry.bb.MaxDistance = limitDist
					entry.hl.Enabled = not state.fpsBoost
					entry.lbl.Text = entry.name .. " [" .. tostring(d) .. "m]"
				end
			end
		end
	end
end

local function registerCandidate(obj)
	if not running or not obj or not obj.Parent then return end
	if isFruit(obj) then
		table.insert(fruitList, obj)
		if state.espFruits then
			local rootPos = player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character.HumanoidRootPart.Position or nil
			syncEspForObject(obj, rootPos)
		end
	elseif isChest(obj) then
		table.insert(chestList, obj)
	end
end

local function scanWorldChunked()
	if not running or isScanningWorld then return end
	isScanningWorld = true

	task.spawn(function()
		local ok, err = pcall(function()
			local newFruits = {}
			local newChests = {}
			local desc = Workspace:GetDescendants()
			local batchSize = mobile and 250 or 500

			for i = 1, #desc do
				if not running then break end
				local obj = desc[i]
				if obj and obj.Parent then
					if isFruit(obj) then
						table.insert(newFruits, obj)
					elseif isChest(obj) then
						table.insert(newChests, obj)
					end
				end

				if i % batchSize == 0 then
					task.wait()
				end
			end

			if running then
				fruitList = newFruits
				chestList = newChests
				if state.espFruits then
					local rootPos = player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character.HumanoidRootPart.Position or nil
					for _, o in ipairs(fruitList) do
						syncEspForObject(o, rootPos)
					end
				end
				refreshEspFast()
			end
		end)

		if not ok then
			warn("baconsansHUB scan warning: " .. tostring(err))
		end
		isScanningWorld = false
	end)
end

local function findFruitTarget()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end

	local best = nil
	local bestDist = math.huge

	for i = #fruitList, 1, -1 do
		local obj = fruitList[i]
		if not isFruit(obj) then
			clearEsp(obj)
			table.remove(fruitList, i)
		else
			local p = getAnchor(obj)
			if p then
				local d = (p.Position - root.Position).Magnitude
				if d < bestDist then
					bestDist = d
					best = p
				end
			end
		end
	end
	return best
end

local flyGoalPos = nil
local flyLookAt = nil

local function applyFpsBoost(enable)
	pcall(function()
		Lighting.GlobalShadows = not enable
		if type(settings) == "function" then
			local s = settings()
			if s and s.Rendering then
				s.Rendering.QualityLevel = enable and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic
			end
		end
	end)
	refreshEspFast()
end

local activeGui = gui

local function destroyHub()
	if isDestroying then return end
	saveState()
	isDestroying = true
	running = false

	state.fruitTp = false
	state.chestFarm = false
	state.npcFarm = false
	state.autoQuest = false
	state.flyToIsland = false
	flyGoalPos = nil
	flyLookAt = nil
	resetCombatAndQuestTargets()
	resetChestRoute()

	for _, conn in ipairs(connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(connections)

	clearAllEsp()
	table.clear(fruitList)
	table.clear(chestList)
	table.clear(chestCooldowns)

	local targetGui = activeGui
	activeGui = nil
	if targetGui then
		pcall(function()
			targetGui:Destroy()
		end)
	end
end

table.insert(connections, gui.Destroying:Connect(function()
	if not isDestroying then
		destroyHub()
	end
end))

local function computeLayoutMetrics()
	mobile = isMobileDevice()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local w = mobile and math.clamp(vp.X - 36, 320, 440) or 465
	local h = mobile and math.clamp(vp.Y - 44, 195, 250) or 260
	local cols = 3
	local pad = 6
	local innerW = w - 16
	local cW = math.floor((innerW - pad * (cols - 1)) / cols)
	local cH = mobile and 36 or 32
	local tW = math.floor((innerW - 5 * 3) / 4)
	return w, h, cW, cH, tW
end

local menuWidth, menuHeight, cellWidth, cellHeight, tabWidth = computeLayoutMetrics()

local mainFrame = Instance.new("Frame")
mainFrame.Name = HUB_NAME .. "_Frame"
mainFrame.Size = state.minimized and UDim2.fromOffset(mobile and 230 or 215, mobile and 36 or 32) or UDim2.fromOffset(menuWidth, menuHeight)
mainFrame.Position = UDim2.new(0.5, -math.floor(menuWidth / 2), 0.5, -math.floor(menuHeight / 2))
mainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
mainFrame.BorderSizePixel = 0
mainFrame.Parent = gui
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 8)

local topBarHeight = mobile and 36 or 32

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, topBarHeight)
topBar.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 8)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -88, 1, 0)
titleLbl.Position = UDim2.fromOffset(10, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "≡ " .. HUB_NAME .. " (SEA " .. tostring(getActiveSeaNumber()) .. ")"
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.TextColor3 = Color3.new(1, 1, 1)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = mobile and 12 or 13
titleLbl.Parent = topBar

local btnDim = mobile and 28 or 24

local minBtn = Instance.new("TextButton")
minBtn.Name = "MinimizeBtn"
minBtn.Size = UDim2.fromOffset(btnDim + 4, btnDim)
minBtn.Position = UDim2.new(1, -(btnDim * 2 + 12), 0.5, -math.floor(btnDim / 2))
minBtn.BackgroundColor3 = Color3.fromRGB(65, 72, 92)
minBtn.TextColor3 = Color3.new(1, 1, 1)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.Text = state.minimized and "+" or "-"
minBtn.BorderSizePixel = 0
minBtn.Parent = topBar
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "CloseBtn"
closeBtn.Size = UDim2.fromOffset(btnDim + 4, btnDim)
closeBtn.Position = UDim2.new(1, -(btnDim + 6), 0.5, -math.floor(btnDim / 2))
closeBtn.BackgroundColor3 = Color3.fromRGB(150, 48, 48)
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 12
closeBtn.Text = "X"
closeBtn.BorderSizePixel = 0
closeBtn.Parent = topBar
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 5)

local dragging = false
local dragInputObj = nil
local dragStartPos = Vector2.zero
local frameStartPos = UDim2.new()

table.insert(connections, topBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragInputObj = input
		dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
		frameStartPos = mainFrame.Position
	end
end))

table.insert(connections, topBar.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		if dragging and not dragInputObj then
			dragInputObj = input
		end
	end
end))

table.insert(connections, UserInputService.InputChanged:Connect(function(input)
	if not dragging then return end
	if input ~= dragInputObj and input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local cur = Vector2.new(input.Position.X, input.Position.Y)
	local delta = cur - dragStartPos
	if delta.Magnitude > 900 then return end
	mainFrame.Rotation = 0
	mainFrame.Position = UDim2.new(
		frameStartPos.X.Scale,
		frameStartPos.X.Offset + delta.X,
		frameStartPos.Y.Scale,
		frameStartPos.Y.Offset + delta.Y
	)
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if input == dragInputObj or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
		dragInputObj = nil
		mainFrame.Rotation = 0
	end
end))

local bodyFrame = Instance.new("Frame")
bodyFrame.Name = "Body"
bodyFrame.Size = UDim2.new(1, 0, 1, -topBarHeight)
bodyFrame.Position = UDim2.fromOffset(0, topBarHeight)
bodyFrame.BackgroundTransparency = 1
bodyFrame.Visible = not state.minimized
bodyFrame.Parent = mainFrame

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -16, 0, mobile and 30 or 28)
tabBar.Position = UDim2.fromOffset(8, 6)
tabBar.BackgroundTransparency = 1
tabBar.Parent = bodyFrame

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 5)
tabLayout.Parent = tabBar

local pages = {}
local pageGrids = {}
local tabButtons = {}

local function createPage(name)
	local p = Instance.new("ScrollingFrame")
	p.Name = name .. "Page"
	p.Size = UDim2.new(1, -16, 1, -(topBarHeight + 12))
	p.Position = UDim2.fromOffset(8, topBarHeight + 6)
	p.BackgroundTransparency = 1
	p.ScrollBarThickness = mobile and 7 or 4
	p.CanvasSize = UDim2.new(0, 0, 0, 0)
	p.AutomaticCanvasSize = Enum.AutomaticSize.Y
	p.Visible = (name == state.activeTab)
	p.Parent = bodyFrame

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(cellWidth, cellHeight)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = p

	pages[name] = p
	pageGrids[name] = grid
	return p
end

local function switchTab(tabName)
	state.activeTab = tabName
	for name, page in pairs(pages) do
		page.Visible = (name == tabName)
	end
	for name, btn in pairs(tabButtons) do
		btn.BackgroundColor3 = (name == tabName) and Color3.fromRGB(55, 110, 175) or Color3.fromRGB(38, 42, 54)
	end
	saveState()
end

for _, tabName in ipairs({ "Farm", "Fruits", "Teleport", "Settings" }) do
	local tBtn = Instance.new("TextButton")
	tBtn.Size = UDim2.fromOffset(tabWidth, mobile and 30 or 28)
	tBtn.BackgroundColor3 = (tabName == state.activeTab) and Color3.fromRGB(55, 110, 175) or Color3.fromRGB(38, 42, 54)
	tBtn.TextColor3 = Color3.new(1, 1, 1)
	tBtn.Font = Enum.Font.GothamBold
	tBtn.TextSize = mobile and 11 or 12
	tBtn.Text = tabName
	tBtn.BorderSizePixel = 0
	tBtn.Parent = tabBar
	Instance.new("UICorner", tBtn).CornerRadius = UDim.new(0, 6)
	tabButtons[tabName] = tBtn
	createPage(tabName)

	table.insert(connections, tBtn.MouseButton1Click:Connect(function()
		switchTab(tabName)
	end))
end

local function addBtn(parent, text, bg, order, cb)
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = bg
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.Text = text
	b.BorderSizePixel = 0
	b.LayoutOrder = order
	b.Parent = parent
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	table.insert(connections, b.MouseButton1Click:Connect(function()
		cb(b)
	end))
	return b
end

local function addSlider(parent, labelText, minVal, maxVal, currentVal, order, onChange)
	local wrap = Instance.new("Frame")
	wrap.BackgroundColor3 = Color3.fromRGB(34, 38, 50)
	wrap.BorderSizePixel = 0
	wrap.LayoutOrder = order
	wrap.Parent = parent
	Instance.new("UICorner", wrap).CornerRadius = UDim.new(0, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -8, 0, 14)
	lbl.Position = UDim2.fromOffset(4, 2)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText .. ": " .. tostring(currentVal)
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 10
	lbl.Parent = wrap

	local track = Instance.new("TextButton")
	track.Size = UDim2.new(1, -12, 0, mobile and 12 or 8)
	track.Position = UDim2.fromOffset(6, mobile and 18 or 19)
	track.BackgroundColor3 = Color3.fromRGB(65, 72, 95)
	track.Text = ""
	track.BorderSizePixel = 0
	track.Parent = wrap
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local ratio = math.clamp((currentVal - minVal) / math.max(maxVal - minVal, 1), 0, 1)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(ratio, 1)
	fill.BackgroundColor3 = Color3.fromRGB(65, 145, 225)
	fill.BorderSizePixel = 0
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	local isDraggingSlider = false
	local lastAppliedVal = currentVal
	local function applyX(xPos)
		local rel = math.clamp((xPos - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		local val = math.floor(minVal + rel * (maxVal - minVal) + 0.5)
		fill.Size = UDim2.fromScale(rel, 1)
		if val ~= lastAppliedVal then
			lastAppliedVal = val
			lbl.Text = labelText .. ": " .. tostring(val)
			onChange(val)
		end
	end

	table.insert(connections, track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDraggingSlider = true
			applyX(input.Position.X)
		end
	end))

	table.insert(connections, UserInputService.InputChanged:Connect(function(input)
		if isDraggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			applyX(input.Position.X)
		end
	end))

	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if isDraggingSlider and (input == dragInputObj or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			isDraggingSlider = false
			saveState()
		end
	end))
end

local farmPage = pages["Farm"]
local fruitsPage = pages["Fruits"]
local flyIslandBtn = nil
local chestFarmBtn = nil
local npcFarmBtn = nil
local autoQuestBtn = nil
local questIslandBtn = nil
local fruitTpBtn = nil

local function getQuestIslandLabel()
	local isl = getSelectedQuestIsland()
	return "Q-Island: " .. tostring(isl and isl.name or "Island 1")
end

local function syncModeButtons()
	if npcFarmBtn then
		npcFarmBtn.Text = state.npcFarm and "AUTO FARM: ON" or "AUTO FARM: OFF"
		npcFarmBtn.BackgroundColor3 = state.npcFarm and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	end
	if autoQuestBtn then
		autoQuestBtn.Text = state.autoQuest and "Auto Quest: ON" or "Auto Quest: OFF"
		autoQuestBtn.BackgroundColor3 = state.autoQuest and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	end
	if questIslandBtn then
		questIslandBtn.Text = getQuestIslandLabel()
	end
	if chestFarmBtn then
		chestFarmBtn.Text = state.chestFarm and "Chest Farm: ON" or "Chest Farm: OFF"
		chestFarmBtn.BackgroundColor3 = state.chestFarm and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	end
	if fruitTpBtn then
		fruitTpBtn.Text = state.fruitTp and "FruitTP: ON" or "FruitTP: OFF"
		fruitTpBtn.BackgroundColor3 = state.fruitTp and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	end
	if flyIslandBtn then
		flyIslandBtn.Text = state.flyToIsland and "Fly To Island: ON" or "Fly To Island: OFF"
		flyIslandBtn.BackgroundColor3 = state.flyToIsland and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	end
end

npcFarmBtn = addBtn(farmPage, state.npcFarm and "AUTO FARM: ON" or "AUTO FARM: OFF", state.npcFarm and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 1, function()
	state.npcFarm = not state.npcFarm
	resetCombatAndQuestTargets()
	if state.npcFarm then
		state.chestFarm = false
		state.fruitTp = false
		state.flyToIsland = false
		resetChestRoute()
	elseif not (state.chestFarm or state.fruitTp or state.flyToIsland) then
		flyGoalPos = nil
		flyLookAt = nil
	end
	syncModeButtons()
	saveState()
end)

autoQuestBtn = addBtn(farmPage, state.autoQuest and "Auto Quest: ON" or "Auto Quest: OFF", state.autoQuest and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 2, function()
	state.autoQuest = not state.autoQuest
	resetCombatAndQuestTargets()
	lastQuestInteract = 0
	if state.autoQuest and not state.npcFarm then
		state.npcFarm = true
		state.chestFarm = false
		state.fruitTp = false
		state.flyToIsland = false
		resetChestRoute()
	end
	syncModeButtons()
	saveState()
end)

questIslandBtn = addBtn(farmPage, getQuestIslandLabel(), Color3.fromRGB(52, 74, 112), 3, function()
	local islands = getCurrentIslands()
	if #islands > 0 then
		state.questIslandIdx = ((state.questIslandIdx or 1) % #islands) + 1
		state.islandIdx = state.questIslandIdx
		resetCombatAndQuestTargets()
		lastQuestInteract = 0
		syncModeButtons()
		saveState()
	end
end)

chestFarmBtn = addBtn(farmPage, state.chestFarm and "Chest Farm: ON" or "Chest Farm: OFF", state.chestFarm and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 4, function()
	state.chestFarm = not state.chestFarm
	resetCombatAndQuestTargets()
	resetChestRoute()
	if state.chestFarm then
		state.npcFarm = false
		state.fruitTp = false
		state.flyToIsland = false
		routeIslandStartedAt = os.clock()
		if #chestList == 0 then
			scanWorldChunked()
		end
	elseif not (state.npcFarm or state.fruitTp or state.flyToIsland) then
		flyGoalPos = nil
		flyLookAt = nil
	end
	syncModeButtons()
	saveState()
end)

addBtn(farmPage, state.autoAttack and "Auto Attack: ON" or "Auto Attack: OFF", state.autoAttack and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 5, function(b)
	state.autoAttack = not state.autoAttack
	b.Text = state.autoAttack and "Auto Attack: ON" or "Auto Attack: OFF"
	b.BackgroundColor3 = state.autoAttack and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	saveState()
end)

addBtn(farmPage, "Weapon: " .. tostring(state.weaponMode), Color3.fromRGB(48, 65, 95), 6, function(b)
	local idx = 1
	for i, m in ipairs(WEAPON_MODES) do
		if m == state.weaponMode then
			idx = i
			break
		end
	end
	local nextIdx = (idx % #WEAPON_MODES) + 1
	state.weaponMode = WEAPON_MODES[nextIdx]
	b.Text = "Weapon: " .. state.weaponMode
	saveState()
end)

local filterBox = Instance.new("TextBox")
filterBox.Name = "NpcFilterBox"
filterBox.BackgroundColor3 = Color3.fromRGB(34, 38, 50)
filterBox.TextColor3 = Color3.new(1, 1, 1)
filterBox.PlaceholderText = "Enemy Name (all)"
filterBox.PlaceholderColor3 = Color3.fromRGB(145, 152, 172)
filterBox.Font = Enum.Font.GothamBold
filterBox.TextSize = 11
filterBox.Text = state.npcFilter or ""
filterBox.ClearTextOnFocus = false
filterBox.BorderSizePixel = 0
filterBox.LayoutOrder = 7
filterBox.Parent = farmPage
Instance.new("UICorner", filterBox).CornerRadius = UDim.new(0, 6)

table.insert(connections, filterBox.FocusLost:Connect(function()
	state.npcFilter = filterBox.Text or ""
	resetCombatAndQuestTargets()
	saveState()
end))

addBtn(fruitsPage, state.espFruits and "ESP Fruits: ON" or "ESP Fruits: OFF", state.espFruits and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 1, function(b)
	state.espFruits = not state.espFruits
	b.Text = state.espFruits and "ESP Fruits: ON" or "ESP Fruits: OFF"
	b.BackgroundColor3 = state.espFruits and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	if state.espFruits then
		local rootPos = player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character.HumanoidRootPart.Position or nil
		for _, o in ipairs(fruitList) do syncEspForObject(o, rootPos) end
	end
	refreshEspFast()
	saveState()
end)

fruitTpBtn = addBtn(fruitsPage, state.fruitTp and "FruitTP: ON" or "FruitTP: OFF", state.fruitTp and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 2, function()
	state.fruitTp = not state.fruitTp
	if state.fruitTp then
		state.chestFarm = false
		state.npcFarm = false
		state.flyToIsland = false
		resetCombatAndQuestTargets()
		resetChestRoute()
	elseif not (state.chestFarm or state.npcFarm or state.flyToIsland) then
		flyGoalPos = nil
		flyLookAt = nil
	end
	syncModeButtons()
	saveState()
end)

local tpPage = pages["Teleport"]
local seaButtons = {}
local islandListFrame = nil
local islandItemButtons = {}

local function refreshSeaAndIslandUI(autoDetect)
	if autoDetect then
		state.detectedSea = detectSea()
	end
	local curSea = getActiveSeaNumber()
	local islands = getCurrentIslands()
	if state.islandIdx > #islands then
		state.islandIdx = 1
	end
	if state.questIslandIdx > #islands then
		state.questIslandIdx = 1
	end

	titleLbl.Text = "≡ " .. HUB_NAME .. " (SEA " .. tostring(curSea) .. ")"
	syncModeButtons()

	for sNum, btn in pairs(seaButtons) do
		local active = (sNum == curSea)
		btn.Text = (active and "• Sea " or "Sea ") .. tostring(sNum)
		btn.BackgroundColor3 = active and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(48, 54, 72)
	end

	if islandListFrame then
		for _, child in ipairs(islandListFrame:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		table.clear(islandItemButtons)

		for idx, isl in ipairs(islands) do
			local selected = (idx == state.islandIdx)
			local itemBtn = Instance.new("TextButton")
			itemBtn.Name = "Island_" .. tostring(idx)
			itemBtn.Size = UDim2.new(1, 0, 0, mobile and 28 or 24)
			itemBtn.BackgroundColor3 = selected and Color3.fromRGB(55, 110, 175) or Color3.fromRGB(36, 40, 52)
			itemBtn.TextColor3 = Color3.new(1, 1, 1)
			itemBtn.Font = Enum.Font.GothamBold
			itemBtn.TextSize = 11
			itemBtn.TextXAlignment = Enum.TextXAlignment.Left
			itemBtn.Text = (selected and "▶ " or "  ") .. tostring(idx) .. ". " .. isl.name
			itemBtn.BorderSizePixel = 0
			itemBtn.Parent = islandListFrame
			Instance.new("UICorner", itemBtn).CornerRadius = UDim.new(0, 5)
			islandItemButtons[idx] = itemBtn

			table.insert(connections, itemBtn.MouseButton1Click:Connect(function()
				state.islandIdx = idx
				state.questIslandIdx = idx
				routeIslandIdx = idx
				routeIslandStartedAt = os.clock()
				resetCombatAndQuestTargets()
				for i2, b2 in ipairs(islandItemButtons) do
					local sel2 = (i2 == state.islandIdx)
					b2.BackgroundColor3 = sel2 and Color3.fromRGB(55, 110, 175) or Color3.fromRGB(36, 40, 52)
					b2.Text = (sel2 and "▶ " or "  ") .. tostring(i2) .. ". " .. islands[i2].name
				end
				syncModeButtons()
				saveState()
			end))
		end
	end
end

for sNum = 1, 3 do
	seaButtons[sNum] = addBtn(tpPage, "Sea " .. tostring(sNum), Color3.fromRGB(48, 54, 72), sNum, function()
		state.detectedSea = sNum
		state.islandIdx = 1
		state.questIslandIdx = 1
		routeIslandIdx = 1
		routeIslandStartedAt = os.clock()
		resetCombatAndQuestTargets()
		refreshSeaAndIslandUI(false)
		saveState()
	end)
end

flyIslandBtn = addBtn(tpPage, state.flyToIsland and "Fly To Island: ON" or "Fly To Island: OFF", state.flyToIsland and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 4, function()
	state.flyToIsland = not state.flyToIsland
	if state.flyToIsland then
		state.chestFarm = false
		state.npcFarm = false
		state.fruitTp = false
		resetCombatAndQuestTargets()
		resetChestRoute()
	elseif not (state.chestFarm or state.npcFarm or state.fruitTp) then
		flyGoalPos = nil
		flyLookAt = nil
	end
	syncModeButtons()
	saveState()
end)

islandListFrame = Instance.new("ScrollingFrame")
islandListFrame.Name = "IslandList"
islandListFrame.Size = UDim2.new(1, 0, 0, mobile and 86 or 104)
islandListFrame.BackgroundColor3 = Color3.fromRGB(26, 29, 38)
islandListFrame.BorderSizePixel = 0
islandListFrame.ScrollBarThickness = mobile and 7 or 4
islandListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
islandListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
islandListFrame.LayoutOrder = 5
islandListFrame.Parent = tpPage
Instance.new("UICorner", islandListFrame).CornerRadius = UDim.new(0, 6)

local islandListLayout = Instance.new("UIListLayout")
islandListLayout.FillDirection = Enum.FillDirection.Vertical
islandListLayout.Padding = UDim.new(0, 3)
islandListLayout.Parent = islandListFrame

local islandPad = Instance.new("UIPadding")
islandPad.PaddingTop = UDim.new(0, 4)
islandPad.PaddingBottom = UDim.new(0, 4)
islandPad.PaddingLeft = UDim.new(0, 4)
islandPad.PaddingRight = UDim.new(0, 4)
islandPad.Parent = islandListFrame

local setPage = pages["Settings"]

addSlider(setPage, "Fly Speed", 80, 600, state.flySpeed, 1, function(val)
	state.flySpeed = val
end)

addSlider(setPage, "ESP Dist", 2000, 50000, state.espMaxDistance, 2, function(val)
	state.espMaxDistance = val
	refreshEspFast()
end)

addBtn(setPage, state.fpsBoost and "FPS Boost: ON" or "FPS Boost: OFF", state.fpsBoost and Color3.fromRGB(45, 110, 145) or Color3.fromRGB(80, 80, 95), 3, function(b)
	state.fpsBoost = not state.fpsBoost
	b.Text = state.fpsBoost and "FPS Boost: ON" or "FPS Boost: OFF"
	b.BackgroundColor3 = state.fpsBoost and Color3.fromRGB(45, 110, 145) or Color3.fromRGB(80, 80, 95)
	applyFpsBoost(state.fpsBoost)
	saveState()
end)

addBtn(setPage, "Collapse Menu", Color3.fromRGB(75, 60, 110), 4, function()
	state.minimized = true
	bodyFrame.Visible = false
	mainFrame.Size = UDim2.fromOffset(mobile and 230 or 215, topBarHeight)
	minBtn.Text = "+"
	saveState()
end)

addBtn(setPage, "Close & Clean", Color3.fromRGB(150, 48, 48), 5, function()
	destroyHub()
end)

local function reapplyResponsiveLayout()
	if not running or isDestroying then return end
	menuWidth, menuHeight, cellWidth, cellHeight, tabWidth = computeLayoutMetrics()
	topBarHeight = mobile and 36 or 32
	topBar.Size = UDim2.new(1, 0, 0, topBarHeight)
	bodyFrame.Size = UDim2.new(1, 0, 1, -topBarHeight)
	bodyFrame.Position = UDim2.fromOffset(0, topBarHeight)

	for _, p in pairs(pages) do
		p.Size = UDim2.new(1, -16, 1, -(topBarHeight + 12))
		p.Position = UDim2.fromOffset(8, topBarHeight + 6)
		p.ScrollBarThickness = mobile and 7 or 4
	end
	for _, grid in pairs(pageGrids) do
		grid.CellSize = UDim2.fromOffset(cellWidth, cellHeight)
	end
	for _, tBtn in pairs(tabButtons) do
		tBtn.Size = UDim2.fromOffset(tabWidth, mobile and 30 or 28)
		tBtn.TextSize = mobile and 11 or 12
	end
	if islandListFrame then
		islandListFrame.Size = UDim2.new(1, 0, 0, mobile and 86 or 104)
		islandListFrame.ScrollBarThickness = mobile and 7 or 4
	end
	if state.minimized then
		mainFrame.Size = UDim2.fromOffset(mobile and 230 or 215, topBarHeight)
	else
		mainFrame.Size = UDim2.fromOffset(menuWidth, menuHeight)
	end
end

local viewportConn = nil
local function bindCameraViewport(camObj)
	if viewportConn then
		pcall(function()
			viewportConn:Disconnect()
		end)
		viewportConn = nil
	end
	if camObj then
		viewportConn = camObj:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.defer(reapplyResponsiveLayout)
		end)
		table.insert(connections, viewportConn)
	end
end

bindCameraViewport(Workspace.CurrentCamera)

table.insert(connections, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	bindCameraViewport(Workspace.CurrentCamera)
	task.defer(reapplyResponsiveLayout)
end))

table.insert(connections, minBtn.MouseButton1Click:Connect(function()
	state.minimized = not state.minimized
	bodyFrame.Visible = not state.minimized
	mainFrame.Size = state.minimized and UDim2.fromOffset(mobile and 230 or 215, topBarHeight) or UDim2.fromOffset(menuWidth, menuHeight)
	minBtn.Text = state.minimized and "+" or "-"
	saveState()
end))

table.insert(connections, closeBtn.MouseButton1Click:Connect(function()
	destroyHub()
end))

table.insert(connections, player.CharacterAdded:Connect(function()
	if running then
		resetCombatAndQuestTargets()
		lastQuestInteract = 0
		lastAttack = 0
		flyGoalPos = nil
		flyLookAt = nil
		task.defer(function()
			if not running then return end
			refreshSeaAndIslandUI(true)
			refreshEspFast()
		end)
	end
end))

refreshSeaAndIslandUI(true)
applyFpsBoost(state.fpsBoost)
scanWorldChunked()

table.insert(connections, Workspace.DescendantAdded:Connect(function(obj)
	if not running then return end
	if isFruit(obj) or isChest(obj) then
		task.defer(function()
			if running and obj and obj.Parent then
				registerCandidate(obj)
			end
		end)
	elseif obj:IsA("ProximityPrompt") or obj:IsA("Humanoid") then
		invalidateCaches()
	end
end))

table.insert(connections, Workspace.DescendantRemoving:Connect(function(obj)
	if not running then return end
	if targetNpcModel == obj then
		targetNpcModel = nil
	end
	if activeChestInst == obj then
		activeChestInst = nil
		activeChestClaimedAt = 0
	end
	if espCache[obj] then
		clearEsp(obj)
	end
	if obj:IsA("ProximityPrompt") or obj:IsA("Humanoid") then
		invalidateCaches()
	end
end))

table.insert(connections, RunService.Stepped:Connect(function()
	if not running then return end
	local shouldNoClip = (state.chestFarm or state.npcFarm or state.fruitTp or state.flyToIsland or flyGoalPos ~= nil)
	local char = player.Character
	if not char then return end

	if shouldNoClip then
		noclipActiveLastTick = true
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") and p.CanCollide then
				p.CanCollide = false
			end
		end
	elseif noclipActiveLastTick then
		noclipActiveLastTick = false
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
				p.CanCollide = true
			end
		end
	end
end))

local lastTargetPick = 0
local lastEspTick = 0
local espInterval = mobile and 0.14 or 0.08
local targetPickInterval = mobile and 0.10 or 0.07

table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	if not running then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum and hum.Health > 0) then return end

	local now = os.clock()

	if state.espFruits and now - lastEspTick >= espInterval then
		lastEspTick = now
		refreshEspFast()
	end

	local activeNpcHrp = nil
	local activeChestPart = nil
	local questIsl = (state.npcFarm and state.autoQuest) and getSelectedQuestIsland() or nil

	if now - lastTargetPick >= targetPickInterval then
		lastTargetPick = now

		if state.flyToIsland then
			activeQuestGoalPos = nil
			activeQuestPrompt = nil
			local islands = getCurrentIslands()
			local isl = islands[state.islandIdx]
			flyGoalPos = isl and isl.pos or nil
			flyLookAt = isl and (isl.pos + Vector3.new(0, 0, -10)) or nil
		elseif state.fruitTp then
			activeQuestGoalPos = nil
			activeQuestPrompt = nil
			local fPart = findFruitTarget()
			flyGoalPos = fPart and (fPart.Position + Vector3.new(0, 2.5, 0)) or nil
			flyLookAt = fPart and fPart.Position or nil
		elseif state.chestFarm then
			activeQuestGoalPos = nil
			activeQuestPrompt = nil
			local cInst, cPart, nextIsl = findNextChestOrRouteIsland(now)
			if cInst and cPart then
				activeChestPart = cPart
				flyGoalPos = cPart.Position + CHEST_APPROACH_OFFSET
				flyLookAt = cPart.Position
			elseif nextIsl then
				flyGoalPos = nextIsl.pos + Vector3.new(0, 14, 0)
				flyLookAt = nextIsl.pos
			else
				flyGoalPos = nil
				flyLookAt = nil
			end
		elseif state.npcFarm then
			local needQuest = questIsl and (not hasActiveQuestState(now))

			if needQuest then
				targetNpcModel = nil
				activeQuestGoalPos, activeQuestPrompt = refreshQuestTargetCache(questIsl, now)
				if activeQuestGoalPos then
					flyGoalPos = activeQuestGoalPos
					flyLookAt = activeQuestGoalPos
				end
			else
				activeQuestGoalPos = nil
				activeQuestPrompt = nil

				local okCur, _, curHrp = isValidAliveNpc(targetNpcModel, questIsl)
				if not okCur or (now - targetNpcAssignedAt > 35) then
					local pickedNpc, nearestHrp = getNearestNPC(questIsl, now)
					targetNpcModel = pickedNpc
					targetNpcAssignedAt = now
					activeNpcHrp = nearestHrp
				else
					activeNpcHrp = curHrp
				end

				if activeNpcHrp then
					flyGoalPos = activeNpcHrp.Position + Vector3.new(0, ENEMY_SAFE_HEIGHT, 0)
					flyLookAt = activeNpcHrp.Position
				elseif questIsl then
					flyGoalPos = questIsl.pos + Vector3.new(0, ENEMY_SAFE_HEIGHT + 2, 0)
					flyLookAt = questIsl.pos
				else
					flyGoalPos = nil
					flyLookAt = nil
				end
			end
		else
			activeQuestGoalPos = nil
			activeQuestPrompt = nil
		end
	end

	if state.npcFarm and not activeQuestGoalPos and not activeNpcHrp and targetNpcModel then
		local okNpc, _, hrp = isValidAliveNpc(targetNpcModel, questIsl)
		if okNpc and hrp then
			activeNpcHrp = hrp
			flyGoalPos = hrp.Position + Vector3.new(0, ENEMY_SAFE_HEIGHT, 0)
			flyLookAt = hrp.Position
		end
	end

	if state.chestFarm and not activeChestPart and activeChestInst then
		if isChest(activeChestInst) and not isChestOnCooldown(activeChestInst, now) then
			activeChestPart = getAnchor(activeChestInst)
			if activeChestPart then
				flyGoalPos = activeChestPart.Position + CHEST_APPROACH_OFFSET
				flyLookAt = activeChestPart.Position
			end
		end
	end

	if flyGoalPos then
		local delta = flyGoalPos - root.Position
		root.AssemblyLinearVelocity = Vector3.zero
		if delta.Magnitude > 5 then
			local step = math.min(delta.Magnitude, state.flySpeed * dt)
			root.CFrame = CFrame.lookAt(root.Position + delta.Unit * step, flyLookAt or flyGoalPos)
		else
			root.CFrame = CFrame.lookAt(flyGoalPos, flyLookAt or flyGoalPos)
			if not (state.fruitTp or state.chestFarm or state.npcFarm or state.flyToIsland) then
				flyGoalPos = nil
				flyLookAt = nil
			end
		end

		if state.npcFarm and activeQuestGoalPos and (activeQuestGoalPos - root.Position).Magnitude <= 14 then
			if now - lastQuestInteract >= 1.2 then
				lastQuestInteract = now
				triggerQuestInteract(root, activeQuestPrompt, now)
			end
		end

		if state.chestFarm and activeChestInst and activeChestPart and (activeChestPart.Position - root.Position).Magnitude <= CHEST_COLLECT_RADIUS then
			triggerChestCollect(activeChestInst, root)
			markChestProcessed(activeChestInst, now, 18)
			flyGoalPos = nil
			flyLookAt = nil
		end

		if state.npcFarm and targetNpcModel and activeNpcHrp and (activeNpcHrp.Position - root.Position).Magnitude <= ENEMY_ATTACK_RADIUS then
			if now - lastAttack >= state.attackCooldown then
				lastAttack = now
				attackNPC(targetNpcModel, questIsl)
			end
		end
	end
end))
