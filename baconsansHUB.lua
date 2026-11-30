local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")

local HUB_NAME = "baconsansHUB"
local CONFIG_FILE = HUB_NAME .. "_config.json"

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local oldGui = playerGui:FindFirstChild(HUB_NAME .. "_Gui")
if oldGui then
	pcall(function()
		oldGui:Destroy()
	end)
end

local gui = Instance.new("ScreenGui")
gui.Name = HUB_NAME .. "_Gui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local SEA_1_ISLANDS = {
	{ name = "Starter Island", pos = Vector3.new(0, 25, 0) },
	{ name = "Jungle", pos = Vector3.new(-1250, 35, 180) },
	{ name = "Pirate Village", pos = Vector3.new(1150, 35, 420) },
	{ name = "Desert", pos = Vector3.new(950, 35, -1450) },
	{ name = "Frozen Village", pos = Vector3.new(1100, 45, -3400) },
	{ name = "Marine Fortress", pos = Vector3.new(-2400, 55, -1650) },
	{ name = "Sky Island", pos = Vector3.new(-4600, 720, -280) },
	{ name = "Prison", pos = Vector3.new(4850, 40, 720) },
	{ name = "Colosseum", pos = Vector3.new(-1450, 45, -2950) },
	{ name = "Magma Village", pos = Vector3.new(-5200, 50, 4200) },
	{ name = "Underwater City", pos = Vector3.new(6100, -180, 1500) },
	{ name = "Fountain City", pos = Vector3.new(5200, 55, -4100) },
}

local SEA_2_ISLANDS = {
	{ name = "Kingdom of Rose", pos = Vector3.new(-320, 75, 1200) },
	{ name = "Cafe", pos = Vector3.new(-380, 75, 295) },
	{ name = "Green Zone", pos = Vector3.new(-2450, 85, -3100) },
	{ name = "Graveyard", pos = Vector3.new(-5400, 20, -480) },
	{ name = "Snow Mountain", pos = Vector3.new(1350, 420, -6100) },
	{ name = "Hot and Cold", pos = Vector3.new(-5800, 30, -5200) },
	{ name = "Cursed Ship", pos = Vector3.new(920, 125, 3300) },
	{ name = "Ice Castle", pos = Vector3.new(5400, 85, -6200) },
	{ name = "Forgotten Island", pos = Vector3.new(-3150, 240, -10500) },
	{ name = "Dark Arena", pos = Vector3.new(3780, 15, -3460) },
}

local SEA_3_ISLANDS = {
	{ name = "Port Town", pos = Vector3.new(-290, 45, 5500) },
	{ name = "Hydra Island", pos = Vector3.new(5220, 605, 345) },
	{ name = "Great Tree", pos = Vector3.new(2250, 26, -6450) },
	{ name = "Floating Turtle", pos = Vector3.new(-13250, 332, -7750) },
	{ name = "Castle on the Sea", pos = Vector3.new(-5080, 315, -3160) },
	{ name = "Haunted Castle", pos = Vector3.new(-9515, 142, 5535) },
	{ name = "Sea of Treats", pos = Vector3.new(-2050, 65, -12300) },
	{ name = "Tiki Outpost", pos = Vector3.new(-16220, 10, 420) },
}

local SEA_PLACE_IDS = {}

local function isMobileDevice()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function detectSea()
	if SEA_PLACE_IDS[game.PlaceId] then
		return SEA_PLACE_IDS[game.PlaceId]
	end

	local attrSea = Workspace:GetAttribute("Sea")
	if type(attrSea) == "number" and (attrSea == 1 or attrSea == 2 or attrSea == 3) then
		return attrSea
	end

	if Workspace:FindFirstChild("ThirdSea") or Workspace:FindFirstChild("Sea3") or Workspace:FindFirstChild("TikiOutpost") or Workspace:FindFirstChild("PortTown") then
		return 3
	end
	if Workspace:FindFirstChild("SecondSea") or Workspace:FindFirstChild("Sea2") or Workspace:FindFirstChild("Kingdom of Rose") then
		return 2
	end

	local placeName = string.lower(game.Name)
	if string.find(placeName, "sea 3") or string.find(placeName, "third sea") or string.find(placeName, "tiki") or string.find(placeName, "turtle") then
		return 3
	end
	if string.find(placeName, "sea 2") or string.find(placeName, "second sea") or string.find(placeName, "rose") then
		return 2
	end

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local p = root.Position
		if p.Z < -8800 or p.X < -8500 or p.Z > 4500 then
			return 3
		elseif p.Z < -2200 or (p.X < -1800 and p.Y > 70) then
			return 2
		end
	end

	return 1
end

local state = {
	autoFarmNpc = false,
	chestFarm = false,
	fruitTp = false,
	flyToIsland = false,
	killAura = false,
	auraRadius = 110,
	farmHeight = 11,
	targetMode = "Nearest",
	selectedSlot = 1,
	flySpeed = 240,
	espLoot = true,
	espTopMetal = true,
	espPlayers = false,
	espMaxDistance = 50000,
	fpsBoost = false,
	minimized = false,
	activeTab = "Farm",
	detectedSea = 1,
	islandIdx = 1,
}

local PERSISTED_KEYS = {
	"autoFarmNpc", "chestFarm", "fruitTp", "flyToIsland", "killAura",
	"auraRadius", "farmHeight", "targetMode", "selectedSlot", "flySpeed",
	"espLoot", "espTopMetal", "espPlayers", "espMaxDistance", "fpsBoost",
	"minimized", "activeTab", "islandIdx"
}

local function loadSavedState()
	local decoded = nil

	if type(isfile) == "function" and type(readfile) == "function" then
		local okFile, exists = pcall(isfile, CONFIG_FILE)
		if okFile and exists then
			local okRead, raw = pcall(readfile, CONFIG_FILE)
			if okRead and type(raw) == "string" and raw ~= "" then
				local okJson, tbl = pcall(function()
					return HttpService:JSONDecode(raw)
				end)
				if okJson and type(tbl) == "table" then
					decoded = tbl
				end
			end
		end
	end

	if not decoded then
		local rawAttr = player:GetAttribute(HUB_NAME .. "_SavedState")
		if type(rawAttr) == "string" and rawAttr ~= "" then
			local okJson, tbl = pcall(function()
				return HttpService:JSONDecode(rawAttr)
			end)
			if okJson and type(tbl) == "table" then
				decoded = tbl
			end
		end
	end

	if not decoded and type(shared) == "table" and type(shared[HUB_NAME .. "_SavedState"]) == "table" then
		decoded = shared[HUB_NAME .. "_SavedState"]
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

	if type(writefile) == "function" then
		pcall(writefile, CONFIG_FILE, encoded)
	end
	pcall(function()
		player:SetAttribute(HUB_NAME .. "_SavedState", encoded)
	end)
	if type(shared) == "table" then
		shared[HUB_NAME .. "_SavedState"] = payload
	end
end

loadSavedState()
state.detectedSea = detectSea()

local lockedTool = nil
local lastEquippedSlot = 0
local connections = {}
local running = true
local isScanningWorld = false
local claimedChests = {}
local currentChestTarget = nil
local currentChestArriveTime = 0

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

local function getMobRootAndPos(model)
	local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if root and root:IsA("BasePart") then
		return root, root.Position
	end
	return nil, nil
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
	if inst:GetAttribute("Owner") or inst:GetAttribute("Player") or inst:GetAttribute("UserId") then
		return true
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
		local val = inst:GetAttribute(attrKey)
		if type(val) == "string" and not isGenericName(val) then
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

local function isTopMetal(inst)
	if not inst or not inst.Parent or inst == Workspace.Terrain or inst:IsA("Terrain") then return false end
	if not inst:IsDescendantOf(Workspace) then return false end
	if isInAnyPlayerInventoryOrChar(inst) then return false end
	if not (inst:IsA("Model") or inst:IsA("Tool") or inst:IsA("BasePart") or inst:IsA("Folder")) then return false end
	if inst:FindFirstChildOfClass("Humanoid") then return false end

	local n = string.lower(inst.Name)
	local pName = inst.Parent and string.lower(inst.Parent.Name) or ""
	if string.find(n, "top metal", 1, true) or string.find(n, "topmetal", 1, true) or string.find(pName, "top metal", 1, true) then
		return getAnchor(inst) ~= nil
	end
	return false
end

local function isLootItem(inst)
	if not inst or not inst.Parent or inst == Workspace.Terrain or inst:IsA("Terrain") then return false end
	if not inst:IsDescendantOf(Workspace) then return false end
	if isInAnyPlayerInventoryOrChar(inst) then return false end
	if isTopMetal(inst) then return false end
	if not (inst:IsA("Model") or inst:IsA("Tool") or inst:IsA("BasePart")) then return false end
	if inst:FindFirstChildOfClass("Humanoid") then return false end
	if Players:GetPlayerFromCharacter(inst) or (inst.Parent and Players:GetPlayerFromCharacter(inst.Parent)) then return false end
	if inst:IsA("BasePart") and (inst.Size.X > 18 or inst.Size.Y > 18 or inst.Size.Z > 18) then return false end

	if isFruit(inst) then
		return true
	end

	local n = string.lower(inst.Name)
	local pName = inst.Parent and string.lower(inst.Parent.Name) or ""

	if string.find(pName, "loot", 1, true) or string.find(pName, "drop", 1, true) or string.find(pName, "item", 1, true) then
		return getAnchor(inst) ~= nil
	end

	if string.find(n, "loot", 1, true) or string.find(n, "drop", 1, true) or string.find(n, "scrap", 1, true)
		or string.find(n, "metal", 1, true) or string.find(n, "key", 1, true) or string.find(n, "orb", 1, true)
		or string.find(n, "core", 1, true) or string.find(n, "relic", 1, true) or string.find(n, "gem", 1, true) then
		return getAnchor(inst) ~= nil
	end

	if inst:IsA("Tool") and inst:FindFirstChild("Handle", true) then
		return true
	end

	return false
end

local function isChestSpawned(inst)
	if not inst or not inst.Parent or inst == Workspace.Terrain or inst:IsA("Terrain") then return false end
	if claimedChests[inst] then return false end
	if not (inst:IsA("Model") or inst:IsA("BasePart")) then return false end
	if inst:FindFirstChildOfClass("Humanoid") then return false end
	if Players:GetPlayerFromCharacter(inst) or (inst.Parent and Players:GetPlayerFromCharacter(inst.Parent)) then return false end
	if inst:IsA("BasePart") and (inst.Size.X > 14 or inst.Size.Y > 14 or inst.Size.Z > 14) then return false end

	local n = string.lower(inst.Name)
	local parentName = inst.Parent and string.lower(inst.Parent.Name) or ""

	if string.find(n, "crate") or string.find(n, "wood") or string.find(n, "plank") or string.find(n, "door") or string.find(n, "gate") or string.find(n, "island") or string.find(n, "npc") then
		return false
	end

	local isBloxChestName = (n == "chest") or (n == "chest1") or (n == "chest2") or (n == "chest3") or string.find(n, "chest", 1, true) ~= nil
	local inBloxChestFolder = (parentName == "chests") or (parentName == "chest") or string.find(parentName, "chest", 1, true) ~= nil

	if not (isBloxChestName or inBloxChestFolder) then
		return false
	end

	if inst:GetAttribute("Opened") == true or inst:GetAttribute("Collected") == true or inst:GetAttribute("Spawned") == false then
		return false
	end

	local anchor = getAnchor(inst)
	if not anchor then return false end
	if anchor.Transparency >= 0.95 then return false end

	local prompt = inst:FindFirstChildOfClass("ProximityPrompt", true)
	if prompt and not prompt.Enabled then
		return false
	end

	return true
end

local NON_HOSTILE_NPC_WORDS = {
	"npc", "quest", "shop", "vendor", "dealer", "seller", "merchant",
	"bloxy", "blox fruit gacha", "gacha", "awakener", "master", "trainer",
	"sensei", "captain", "citizen", "villager", "civilian", "torturer",
	"barista", "home point", "spawn", "teleporter", "boat", "ship", "gunsmith", "sword dealer"
}

local function isHostileMob(model, char)
	if not model or model == char or model == player.Character then return false end
	if model:IsDescendantOf(char) or char:IsDescendantOf(model) then return false end
	if Players:GetPlayerFromCharacter(model) ~= nil then return false end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if not (hum and hum.Health > 0 and hum.MaxHealth > 0) then return false end

	local mName = string.lower(model.Name)
	local pName = model.Parent and string.lower(model.Parent.Name) or ""
	if pName == "npcs" or string.find(pName, "npc") or string.find(pName, "quest") or string.find(pName, "shop") then
		return false
	end

	for _, kw in ipairs(NON_HOSTILE_NPC_WORDS) do
		if string.find(mName, kw, 1, true) then
			return false
		end
	end

	if model:GetAttribute("Friendly") == true or model:GetAttribute("NPC") == true or model:GetAttribute("QuestGiver") == true then
		return false
	end
	if model:FindFirstChildWhichIsA("Dialog", true) then
		return false
	end

	local root = getMobRootAndPos(model)
	return root ~= nil
end

local espCache = {}
local lootList = {}
local metalList = {}
local fruitList = {}
local chestList = {}
local enemyList = {}

local function clearEsp(inst)
	local entry = espCache[inst]
	if entry then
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
end

local function updateSingleEsp(inst, rootPos)
	if not running then
		clearEsp(inst)
		return
	end
	if not inst or not inst.Parent or not inst:IsDescendantOf(Workspace) then
		clearEsp(inst)
		return
	end

	local enabled = false
	local color = nil
	local tag = ""
	local displayName = inst.Name

	if isTopMetal(inst) then
		enabled = state.espTopMetal
		color = Color3.fromRGB(95, 205, 255)
		tag = "[M]"
	elseif Players:GetPlayerFromCharacter(inst) then
		enabled = state.espPlayers
		color = Color3.fromRGB(255, 75, 75)
		tag = "[P]"
	elseif isLootItem(inst) then
		enabled = state.espLoot
		color = isFruit(inst) and Color3.fromRGB(255, 220, 70) or Color3.fromRGB(85, 255, 140)
		tag = "[L]"
		if isFruit(inst) then
			displayName = resolveFruitName(inst)
		end
	end

	if not enabled or not color then
		clearEsp(inst)
		return
	end

	local part = getAnchor(inst)
	if not part then
		clearEsp(inst)
		return
	end

	local limitDist = state.espMaxDistance
	local distText = ""
	if rootPos then
		local d = math.floor((part.Position - rootPos).Magnitude)
		if d > limitDist then
			clearEsp(inst)
			return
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
		bb.Size = UDim2.fromOffset(190, 22)
		bb.StudsOffset = Vector3.new(0, 2.5, 0)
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

		entry = { hl = hl, bb = bb, lbl = lbl }
		espCache[inst] = entry
	end

	if entry.hl then
		entry.hl.Enabled = not state.fpsBoost
		entry.hl.FillColor = color
	end
	if entry.bb then
		entry.bb.MaxDistance = limitDist
		entry.bb.Enabled = true
	end
	if entry.lbl then
		entry.lbl.Text = tag .. " " .. displayName .. distText
		entry.lbl.TextColor3 = color
	end
end

local function refreshEspFast()
	if not running then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local rootPos = root and root.Position or nil

	for inst, _ in pairs(espCache) do
		updateSingleEsp(inst, rootPos)
	end

	if state.espLoot then
		for i = #lootList, 1, -1 do
			local obj = lootList[i]
			if obj and obj.Parent and isLootItem(obj) then
				updateSingleEsp(obj, rootPos)
			else
				clearEsp(obj)
				table.remove(lootList, i)
			end
		end
	end

	if state.espTopMetal then
		for i = #metalList, 1, -1 do
			local obj = metalList[i]
			if obj and obj.Parent and isTopMetal(obj) then
				updateSingleEsp(obj, rootPos)
			else
				clearEsp(obj)
				table.remove(metalList, i)
			end
		end
	end

	if state.espPlayers then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= player and plr.Character then
				updateSingleEsp(plr.Character, rootPos)
			end
		end
	end
end

local function registerCandidate(obj)
	if not running or not obj or not obj.Parent then return end
	if isTopMetal(obj) then
		table.insert(metalList, obj)
		if state.espTopMetal then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			updateSingleEsp(obj, root and root.Position or nil)
		end
		return
	end
	if isLootItem(obj) then
		table.insert(lootList, obj)
		if isFruit(obj) then
			table.insert(fruitList, obj)
		end
		if state.espLoot then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			updateSingleEsp(obj, root and root.Position or nil)
		end
		return
	end
	if isChestSpawned(obj) then
		table.insert(chestList, obj)
		return
	end
	local char = player.Character
	if obj:IsA("Model") and char and isHostileMob(obj, char) then
		table.insert(enemyList, obj)
	end
end

local function scanWorldChunked()
	if not running or isScanningWorld then return end
	isScanningWorld = true

	task.spawn(function()
		local ok, err = pcall(function()
			local newLoot = {}
			local newMetal = {}
			local newFruits = {}
			local newChests = {}
			local newEnemies = {}
			local char = player.Character

			local enemiesFolder = Workspace:FindFirstChild("Enemies")
			if enemiesFolder and char then
				for _, m in ipairs(enemiesFolder:GetChildren()) do
					if m:IsA("Model") and isHostileMob(m, char) then
						table.insert(newEnemies, m)
					end
				end
			end

			local desc = Workspace:GetDescendants()
			local batchSize = isMobileDevice() and 260 or 450

			for i = 1, #desc do
				if not running then break end
				local obj = desc[i]
				if obj and obj.Parent then
					if isTopMetal(obj) then
						table.insert(newMetal, obj)
					elseif isLootItem(obj) then
						table.insert(newLoot, obj)
						if isFruit(obj) then
							table.insert(newFruits, obj)
						end
					elseif isChestSpawned(obj) then
						table.insert(newChests, obj)
					elseif obj:IsA("Model") and char and isHostileMob(obj, char) then
						if not enemiesFolder or obj.Parent ~= enemiesFolder then
							table.insert(newEnemies, obj)
						end
					end
				end

				if i % batchSize == 0 then
					task.wait()
				end
			end

			if running then
				lootList = newLoot
				metalList = newMetal
				fruitList = newFruits
				chestList = newChests
				enemyList = newEnemies
				refreshEspFast()
			end
		end)

		if not ok then
			warn("baconsansHUB scan warning: " .. tostring(err))
		end
		isScanningWorld = false
	end)
end

local STYLE_KEYWORDS = {
	"combat", "style", "melee", "fight", "step", "electro", "kung fu",
	"dragon", "superhuman", "karate", "claw", "talon", "godhuman", "sanguine", "fist", "punch"
}

local FRUIT_KEYWORDS = { "fruit", "blox", "devil", "magma", "light", "buddha", "dough", "leopard", "venom", "ice", "flame", "quake" }
local SWORD_KEYWORDS = { "sword", "katana", "blade", "cutlass", "sabre", "saber", "trident", "bisento", "anchor", "yami", "ttk" }

local function hasKeyword(text, list)
	for _, kw in ipairs(list) do
		if string.find(text, kw, 1, true) then
			return true
		end
	end
	return false
end

local function isSlotMatch(tool, slot)
	local n = string.lower(tool.Name)
	if slot == 1 then
		if hasKeyword(n, STYLE_KEYWORDS) then
			return true
		end
		if not hasKeyword(n, FRUIT_KEYWORDS) and not hasKeyword(n, SWORD_KEYWORDS) then
			return true
		end
		return false
	elseif slot == 2 then
		return hasKeyword(n, FRUIT_KEYWORDS)
	elseif slot == 3 then
		return hasKeyword(n, SWORD_KEYWORDS)
	end
	return false
end

local function findSelectedTool()
	local char = player.Character
	local backpack = player:FindFirstChild("Backpack")

	if lockedTool and lockedTool.Parent and (lockedTool.Parent == char or lockedTool.Parent == backpack) then
		if isSlotMatch(lockedTool, state.selectedSlot) then
			return lockedTool
		end
	end

	local ordered = {}
	if char then
		for _, t in ipairs(char:GetChildren()) do
			if t:IsA("Tool") then table.insert(ordered, t) end
		end
	end
	if backpack then
		for _, t in ipairs(backpack:GetChildren()) do
			if t:IsA("Tool") then table.insert(ordered, t) end
		end
	end

	for _, t in ipairs(ordered) do
		local n = string.lower(t.Name)
		if state.selectedSlot == 1 and hasKeyword(n, STYLE_KEYWORDS) then
			lockedTool = t
			return t
		elseif state.selectedSlot == 2 and hasKeyword(n, FRUIT_KEYWORDS) then
			lockedTool = t
			return t
		elseif state.selectedSlot == 3 and hasKeyword(n, SWORD_KEYWORDS) then
			lockedTool = t
			return t
		end
	end

	if state.selectedSlot == 1 then
		for _, t in ipairs(ordered) do
			local n = string.lower(t.Name)
			if not hasKeyword(n, FRUIT_KEYWORDS) and not hasKeyword(n, SWORD_KEYWORDS) then
				lockedTool = t
				return t
			end
		end
	end

	local fallback = ordered[state.selectedSlot] or ordered[1]
	lockedTool = fallback
	return fallback
end

local function equipSelectedOnce(force)
	if not running then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum and hum.Health > 0) then return end

	local tool = findSelectedTool()
	if not tool then return end

	if not force and lastEquippedSlot == state.selectedSlot and tool.Parent == char then
		return
	end

	lastEquippedSlot = state.selectedSlot
	if tool.Parent ~= char then
		pcall(function()
			hum:EquipTool(tool)
		end)
	end
end

local function getPlayerLevel()
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local lvl = ls:FindFirstChild("Level") or ls:FindFirstChild("Lvl")
		if lvl and (lvl:IsA("IntValue") or lvl:IsA("NumberValue")) then
			return tonumber(lvl.Value) or 1
		end
	end
	local data = player:FindFirstChild("Data")
	if data then
		local lvl = data:FindFirstChild("Level")
		if lvl and (lvl:IsA("IntValue") or lvl:IsA("NumberValue")) then
			return tonumber(lvl.Value) or 1
		end
	end
	return 1
end

local function getMobLevel(mob)
	local attr = mob:GetAttribute("Level")
	if typeof(attr) == "number" then return attr end
	local v = mob:FindFirstChild("Level") or mob:FindFirstChild("Lvl")
	if v and (v:IsA("IntValue") or v:IsA("NumberValue")) then
		return tonumber(v.Value)
	end
	return nil
end

local function getMobileAutofarmGoal()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return nil, nil end

	local enemiesFolder = Workspace:FindFirstChild("Enemies")
	local pool = enemiesFolder and enemiesFolder:GetChildren() or enemyList
	local pLvl = getPlayerLevel()
	local bestPos = nil
	local bestScore = math.huge

	for i = 1, #pool do
		local obj = pool[i]
		if obj and obj:IsA("Model") and obj.Parent and isHostileMob(obj, char) then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			local _, pos = getMobRootAndPos(obj)
			if hum and hum.Health > 0 and pos then
				local dist = (pos - root.Position).Magnitude
				local score = dist
				if state.targetMode == "Level" then
					local mLvl = getMobLevel(obj)
					if mLvl then
						score = math.abs(mLvl - pLvl) * 200 + dist * 0.05
					end
				end
				if score < bestScore then
					bestScore = score
					bestPos = pos
				end
			end
		end
	end

	if not bestPos then
		return nil, nil
	end
	return bestPos + Vector3.new(0, state.farmHeight, 0), bestPos
end

local lastAutoSwing = 0
local function stepFarmCombat(hasNpcTarget)
	if not running then return end
	if not (state.autoFarmNpc or state.killAura) then return end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum and hum.Health > 0) then return end

	local hasMobInAura = false
	if state.killAura then
		local enemiesFolder = Workspace:FindFirstChild("Enemies")
		local pool = enemiesFolder and enemiesFolder:GetChildren() or enemyList
		for i = 1, #pool do
			local mob = pool[i]
			if mob and mob:IsA("Model") and mob.Parent and isHostileMob(mob, char) then
				local mHum = mob:FindFirstChildOfClass("Humanoid")
				local _, mPos = getMobRootAndPos(mob)
				if mHum and mHum.Health > 0 and mPos and (mPos - root.Position).Magnitude <= state.auraRadius then
					hasMobInAura = true
					break
				end
			end
		end
	end

	local shouldFight = (state.autoFarmNpc and hasNpcTarget) or (state.killAura and hasMobInAura)
	if not shouldFight then return end

	equipSelectedOnce(false)
	local now = os.clock()
	if now - lastAutoSwing >= 0.15 then
		lastAutoSwing = now
		local equipped = char:FindFirstChildOfClass("Tool")
		if equipped then
			pcall(function()
				equipped:Activate()
			end)
		end
	end
end

local function markChestDone(obj)
	if obj then
		claimedChests[obj] = os.clock()
		clearEsp(obj)
	end
	if currentChestTarget == obj then
		currentChestTarget = nil
		currentChestArriveTime = 0
	end
end

local function findChestTarget()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end

	local now = os.clock()
	for cObj, t0 in pairs(claimedChests) do
		if now - t0 > 20 then
			claimedChests[cObj] = nil
		end
	end

	if currentChestTarget then
		if not currentChestTarget.Parent or not isChestSpawned(currentChestTarget) then
			markChestDone(currentChestTarget)
		else
			local curAnchor = getAnchor(currentChestTarget)
			if curAnchor then
				local prompt = currentChestTarget:FindFirstChildOfClass("ProximityPrompt", true)
				if prompt and prompt.Enabled then
					pcall(function()
						fireproximityprompt(prompt)
					end)
				end
				local dist = (curAnchor.Position - root.Position).Magnitude
				if dist <= 6 then
					if currentChestArriveTime == 0 then
						currentChestArriveTime = now
					elseif now - currentChestArriveTime >= 0.35 then
						markChestDone(currentChestTarget)
					end
				end
				if currentChestTarget then
					return curAnchor
				end
			else
				markChestDone(currentChestTarget)
			end
		end
	end

	local best = nil
	local bestPart = nil
	local bestDist = math.huge

	for i = #chestList, 1, -1 do
		local obj = chestList[i]
		if not isChestSpawned(obj) then
			clearEsp(obj)
			table.remove(chestList, i)
		else
			local p = getAnchor(obj)
			if p then
				local d = (p.Position - root.Position).Magnitude
				if d < bestDist then
					bestDist = d
					best = obj
					bestPart = p
				end
			end
		end
	end

	if best then
		currentChestTarget = best
		currentChestArriveTime = 0
	end
	return bestPart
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
		if settings and settings().Rendering then
			settings().Rendering.QualityLevel = enable and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic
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

	state.autoFarmNpc = false
	state.chestFarm = false
	state.fruitTp = false
	state.flyToIsland = false
	state.killAura = false
	lockedTool = nil
	lastEquippedSlot = 0
	flyGoalPos = nil
	flyLookAt = nil
	currentChestTarget = nil
	currentChestArriveTime = 0

	for _, conn in ipairs(connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(connections)

	clearAllEsp()
	table.clear(lootList)
	table.clear(metalList)
	table.clear(fruitList)
	table.clear(chestList)
	table.clear(enemyList)
	table.clear(claimedChests)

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

local mobile = isMobileDevice()
local menuWidth = mobile and 390 or 455
local menuHeight = mobile and 230 or 255
local cellWidth = mobile and 118 or 139
local cellHeight = mobile and 34 or 32
local tabWidth = mobile and 89 or 105

local mainFrame = Instance.new("Frame")
mainFrame.Name = HUB_NAME .. "_Frame"
mainFrame.Size = state.minimized and UDim2.fromOffset(215, 32) or UDim2.fromOffset(menuWidth, menuHeight)
mainFrame.Position = UDim2.new(0.5, -math.floor(menuWidth / 2), 0.5, -math.floor(menuHeight / 2))
mainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
mainFrame.BorderSizePixel = 0
mainFrame.Parent = gui
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 8)

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 32)
topBar.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 8)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -80, 1, 0)
titleLbl.Position = UDim2.fromOffset(10, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "≡ " .. HUB_NAME .. " (SEA " .. tostring(getActiveSeaNumber()) .. ")"
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.TextColor3 = Color3.new(1, 1, 1)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = mobile and 12 or 13
titleLbl.Parent = topBar

local minBtn = Instance.new("TextButton")
minBtn.Name = "MinimizeBtn"
minBtn.Size = UDim2.fromOffset(28, 24)
minBtn.Position = UDim2.new(1, -64, 0, 4)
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
closeBtn.Size = UDim2.fromOffset(28, 24)
closeBtn.Position = UDim2.new(1, -32, 0, 4)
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
	if delta.Magnitude > 600 then return end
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
bodyFrame.Size = UDim2.new(1, 0, 1, -32)
bodyFrame.Position = UDim2.fromOffset(0, 32)
bodyFrame.BackgroundTransparency = 1
bodyFrame.Visible = not state.minimized
bodyFrame.Parent = mainFrame

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -16, 0, 28)
tabBar.Position = UDim2.fromOffset(8, 6)
tabBar.BackgroundTransparency = 1
tabBar.Parent = bodyFrame

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 5)
tabLayout.Parent = tabBar

local pages = {}
local tabButtons = {}

local function createPage(name)
	local p = Instance.new("ScrollingFrame")
	p.Name = name .. "Page"
	p.Size = UDim2.new(1, -16, 1, -42)
	p.Position = UDim2.fromOffset(8, 38)
	p.BackgroundTransparency = 1
	p.ScrollBarThickness = mobile and 6 or 4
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

for _, tabName in ipairs({ "Farm", "ESP", "Teleport", "Settings" }) do
	local tBtn = Instance.new("TextButton")
	tBtn.Size = UDim2.fromOffset(tabWidth, 28)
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
	b.TextSize = mobile and 10 or 11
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
	track.Size = UDim2.new(1, -12, 0, mobile and 10 or 8)
	track.Position = UDim2.fromOffset(6, mobile and 19 or 19)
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
	local function applyX(xPos)
		local rel = math.clamp((xPos - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		local val = math.floor(minVal + rel * (maxVal - minVal) + 0.5)
		fill.Size = UDim2.fromScale(rel, 1)
		lbl.Text = labelText .. ": " .. tostring(val)
		onChange(val)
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

local npcBtn = addBtn(farmPage, state.autoFarmNpc and "NPC Farm: ON" or "NPC Farm: OFF", state.autoFarmNpc and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 1, function(b)
	state.autoFarmNpc = not state.autoFarmNpc
	if state.autoFarmNpc then
		state.chestFarm = false
		state.flyToIsland = false
		currentChestTarget = nil
		scanWorldChunked()
	else
		flyGoalPos = nil
	end
	b.Text = state.autoFarmNpc and "NPC Farm: ON" or "NPC Farm: OFF"
	b.BackgroundColor3 = state.autoFarmNpc and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	saveState()
end)

local chestBtn = addBtn(farmPage, state.chestFarm and "Chest Farm: ON" or "Chest Farm: OFF", state.chestFarm and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 2, function(b)
	state.chestFarm = not state.chestFarm
	if state.chestFarm then
		state.autoFarmNpc = false
		state.flyToIsland = false
		currentChestTarget = nil
		currentChestArriveTime = 0
		scanWorldChunked()
	else
		currentChestTarget = nil
		if not state.fruitTp then
			flyGoalPos = nil
		end
	end
	b.Text = state.chestFarm and "Chest Farm: ON" or "Chest Farm: OFF"
	b.BackgroundColor3 = state.chestFarm and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	saveState()
end)

addBtn(farmPage, "Target: " .. state.targetMode, Color3.fromRGB(55, 62, 82), 3, function(b)
	state.targetMode = (state.targetMode == "Nearest") and "Level" or "Nearest"
	b.Text = "Target: " .. state.targetMode
	saveState()
end)

local SLOT_NAMES = { "1: Style", "2: Fruit", "3: Sword" }
addBtn(farmPage, "Item: " .. SLOT_NAMES[state.selectedSlot], Color3.fromRGB(55, 62, 82), 4, function(b)
	state.selectedSlot = (state.selectedSlot % 3) + 1
	lockedTool = nil
	lastEquippedSlot = 0
	b.Text = "Item: " .. SLOT_NAMES[state.selectedSlot]
	equipSelectedOnce(true)
	saveState()
end)

addBtn(farmPage, state.killAura and "KillAura: ON" or "KillAura: OFF", state.killAura and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 5, function(b)
	state.killAura = not state.killAura
	b.Text = state.killAura and "KillAura: ON" or "KillAura: OFF"
	b.BackgroundColor3 = state.killAura and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	if state.killAura then
		equipSelectedOnce(true)
		scanWorldChunked()
	end
	saveState()
end)

addSlider(farmPage, "Aura Radius", 20, 250, state.auraRadius, 6, function(val)
	state.auraRadius = val
end)

local espPage = pages["ESP"]

addBtn(espPage, state.espLoot and "ESP Loot: ON" or "ESP Loot: OFF", state.espLoot and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 1, function(b)
	state.espLoot = not state.espLoot
	b.Text = state.espLoot and "ESP Loot: ON" or "ESP Loot: OFF"
	b.BackgroundColor3 = state.espLoot and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	if state.espLoot then scanWorldChunked() end
	refreshEspFast()
	saveState()
end)

addBtn(espPage, state.espTopMetal and "ESP Top Metal: ON" or "ESP Top Metal: OFF", state.espTopMetal and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 2, function(b)
	state.espTopMetal = not state.espTopMetal
	b.Text = state.espTopMetal and "ESP Top Metal: ON" or "ESP Top Metal: OFF"
	b.BackgroundColor3 = state.espTopMetal and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	if state.espTopMetal then scanWorldChunked() end
	refreshEspFast()
	saveState()
end)

addBtn(espPage, state.espPlayers and "ESP Players: ON" or "ESP Players: OFF", state.espPlayers and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 3, function(b)
	state.espPlayers = not state.espPlayers
	b.Text = state.espPlayers and "ESP Players: ON" or "ESP Players: OFF"
	b.BackgroundColor3 = state.espPlayers and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	refreshEspFast()
	saveState()
end)

addSlider(espPage, "ESP Dist", 2000, 50000, state.espMaxDistance, 4, function(val)
	state.espMaxDistance = val
	refreshEspFast()
end)

local tpPage = pages["Teleport"]

local seaButtons = {}
local islandListFrame = nil
local islandItemButtons = {}
local flyIslandBtn = nil

local function refreshSeaAndIslandUI(autoDetect)
	if autoDetect then
		state.detectedSea = detectSea()
	end
	local curSea = getActiveSeaNumber()
	local islands = getCurrentIslands()
	if state.islandIdx > #islands then
		state.islandIdx = 1
	end

	titleLbl.Text = "≡ " .. HUB_NAME .. " (SEA " .. tostring(curSea) .. ")"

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
			itemBtn.Size = UDim2.new(1, 0, 0, mobile and 26 or 24)
			itemBtn.BackgroundColor3 = selected and Color3.fromRGB(55, 110, 175) or Color3.fromRGB(36, 40, 52)
			itemBtn.TextColor3 = Color3.new(1, 1, 1)
			itemBtn.Font = Enum.Font.GothamBold
			itemBtn.TextSize = mobile and 10 or 11
			itemBtn.TextXAlignment = Enum.TextXAlignment.Left
			itemBtn.Text = (selected and "▶ " or "  ") .. tostring(idx) .. ". " .. isl.name
			itemBtn.BorderSizePixel = 0
			itemBtn.Parent = islandListFrame
			Instance.new("UICorner", itemBtn).CornerRadius = UDim.new(0, 5)
			islandItemButtons[idx] = itemBtn

			table.insert(connections, itemBtn.MouseButton1Click:Connect(function()
				state.islandIdx = idx
				for i2, b2 in ipairs(islandItemButtons) do
					local sel2 = (i2 == state.islandIdx)
					b2.BackgroundColor3 = sel2 and Color3.fromRGB(55, 110, 175) or Color3.fromRGB(36, 40, 52)
					b2.Text = (sel2 and "▶ " or "  ") .. tostring(i2) .. ". " .. islands[i2].name
				end
				saveState()
			end))
		end
	end
end

addBtn(tpPage, state.fruitTp and "FruitTP: ON" or "FruitTP: OFF", state.fruitTp and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 1, function(b)
	state.fruitTp = not state.fruitTp
	if state.fruitTp then
		state.autoFarmNpc = false
		state.flyToIsland = false
		if npcBtn then
			npcBtn.Text = "NPC Farm: OFF"
			npcBtn.BackgroundColor3 = Color3.fromRGB(130, 48, 48)
		end
		if flyIslandBtn then
			flyIslandBtn.Text = "Fly To Island: OFF"
			flyIslandBtn.BackgroundColor3 = Color3.fromRGB(130, 48, 48)
		end
		scanWorldChunked()
	else
		if not state.chestFarm then
			flyGoalPos = nil
		end
	end
	b.Text = state.fruitTp and "FruitTP: ON" or "FruitTP: OFF"
	b.BackgroundColor3 = state.fruitTp and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	saveState()
end)

for sNum = 1, 3 do
	seaButtons[sNum] = addBtn(tpPage, "Sea " .. tostring(sNum), Color3.fromRGB(48, 54, 72), 1 + sNum, function()
		state.detectedSea = sNum
		state.islandIdx = 1
		refreshSeaAndIslandUI(false)
		saveState()
	end)
end

flyIslandBtn = addBtn(tpPage, state.flyToIsland and "Fly To Island: ON" or "Fly To Island: OFF", state.flyToIsland and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48), 5, function(b)
	state.flyToIsland = not state.flyToIsland
	if state.flyToIsland then
		state.autoFarmNpc = false
		state.chestFarm = false
		state.fruitTp = false
		currentChestTarget = nil
		if npcBtn then
			npcBtn.Text = "NPC Farm: OFF"
			npcBtn.BackgroundColor3 = Color3.fromRGB(130, 48, 48)
		end
		if chestBtn then
			chestBtn.Text = "Chest Farm: OFF"
			chestBtn.BackgroundColor3 = Color3.fromRGB(130, 48, 48)
		end
	else
		flyGoalPos = nil
	end
	b.Text = state.flyToIsland and "Fly To Island: ON" or "Fly To Island: OFF"
	b.BackgroundColor3 = state.flyToIsland and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	saveState()
end)

islandListFrame = Instance.new("ScrollingFrame")
islandListFrame.Name = "IslandList"
islandListFrame.Size = UDim2.new(1, 0, 0, mobile and 96 or 108)
islandListFrame.BackgroundColor3 = Color3.fromRGB(26, 29, 38)
islandListFrame.BorderSizePixel = 0
islandListFrame.ScrollBarThickness = mobile and 6 or 4
islandListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
islandListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
islandListFrame.LayoutOrder = 6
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

addSlider(setPage, "Farm Height", 6, 22, state.farmHeight, 2, function(val)
	state.farmHeight = val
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
	mainFrame.Size = UDim2.fromOffset(215, 32)
	minBtn.Text = "+"
	saveState()
end)

addBtn(setPage, "Close & Clean", Color3.fromRGB(150, 48, 48), 5, function()
	destroyHub()
end)

table.insert(connections, minBtn.MouseButton1Click:Connect(function()
	state.minimized = not state.minimized
	bodyFrame.Visible = not state.minimized
	mainFrame.Size = state.minimized and UDim2.fromOffset(215, 32) or UDim2.fromOffset(menuWidth, menuHeight)
	minBtn.Text = state.minimized and "+" or "-"
	saveState()
end))

table.insert(connections, closeBtn.MouseButton1Click:Connect(function()
	destroyHub()
end))

table.insert(connections, player.CharacterAdded:Connect(function()
	lockedTool = nil
	lastEquippedSlot = 0
	if running then
		task.defer(function()
			if not running then return end
			refreshSeaAndIslandUI(true)
			equipSelectedOnce(true)
			scanWorldChunked()
		end)
	end
end))

refreshSeaAndIslandUI(true)
applyFpsBoost(state.fpsBoost)
scanWorldChunked()

table.insert(connections, Workspace.DescendantAdded:Connect(function(obj)
	if not running then return end
	if isTopMetal(obj) or isLootItem(obj) or isChestSpawned(obj) then
		task.defer(function()
			if running and obj and obj.Parent then
				registerCandidate(obj)
			end
		end)
	end
end))

table.insert(connections, Workspace.DescendantRemoving:Connect(function(obj)
	if not running then return end
	if currentChestTarget == obj then
		markChestDone(obj)
	end
	if espCache[obj] then
		clearEsp(obj)
	end
end))

table.insert(connections, Players.PlayerAdded:Connect(function(plr)
	table.insert(connections, plr.CharacterAdded:Connect(function()
		if running and state.espPlayers then task.defer(refreshEspFast) end
	end))
end))

for _, plr in ipairs(Players:GetPlayers()) do
	if plr ~= player then
		table.insert(connections, plr.CharacterAdded:Connect(function()
			if running and state.espPlayers then task.defer(refreshEspFast) end
		end))
	end
end

local localGuiRef = activeGui
task.spawn(function()
	while running and localGuiRef and localGuiRef.Parent do
		task.wait(8.0)
		if not running or not localGuiRef or not localGuiRef.Parent then break end
		local autoSea = detectSea()
		if autoSea ~= state.detectedSea then
			state.detectedSea = autoSea
			state.islandIdx = 1
			refreshSeaAndIslandUI(false)
		end
		scanWorldChunked()
	end
end)

table.insert(connections, RunService.Stepped:Connect(function()
	if not running then return end
	if not (state.autoFarmNpc or state.chestFarm or state.fruitTp or state.flyToIsland or flyGoalPos ~= nil) then
		return
	end
	local char = player.Character
	if not char then return end
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide = false
		end
	end
end))

local lastTargetPick = 0
local lastEspTick = 0
table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	if not running then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum and hum.Health > 0) then return end

	local now = os.clock()

	-- Мгновенное обновление дистанции и активных ESP-меток без тяжёлого скана всего Workspace
	if (state.espLoot or state.espTopMetal or state.espPlayers) and now - lastEspTick >= 0.08 then
		lastEspTick = now
		refreshEspFast()
	end

	local hasNpcTarget = false
	if now - lastTargetPick >= 0.14 then
		lastTargetPick = now

		if state.flyToIsland then
			local islands = getCurrentIslands()
			local isl = islands[state.islandIdx]
			flyGoalPos = isl and isl.pos or nil
			flyLookAt = isl and (isl.pos + Vector3.new(0, 0, -10)) or nil
		elseif state.fruitTp and state.chestFarm then
			local fPart = findFruitTarget()
			if fPart then
				flyGoalPos = fPart.Position + Vector3.new(0, 2.5, 0)
				flyLookAt = fPart.Position
			else
				local cPart = findChestTarget()
				flyGoalPos = cPart and (cPart.Position + Vector3.new(0, 2.0, 0)) or nil
				flyLookAt = cPart and cPart.Position or nil
			end
		elseif state.fruitTp then
			local fPart = findFruitTarget()
			flyGoalPos = fPart and (fPart.Position + Vector3.new(0, 2.5, 0)) or nil
			flyLookAt = fPart and fPart.Position or nil
		elseif state.chestFarm then
			local cPart = findChestTarget()
			flyGoalPos = cPart and (cPart.Position + Vector3.new(0, 2.0, 0)) or nil
			flyLookAt = cPart and cPart.Position or nil
		elseif state.autoFarmNpc then
			local goalPos, lookPos = getMobileAutofarmGoal()
			hasNpcTarget = goalPos ~= nil
			flyGoalPos = goalPos
			flyLookAt = lookPos
		end
	elseif state.autoFarmNpc then
		hasNpcTarget = flyGoalPos ~= nil
	end

	if flyGoalPos then
		local delta = flyGoalPos - root.Position
		root.AssemblyLinearVelocity = Vector3.zero
		if delta.Magnitude > 3.5 then
			local step = math.min(delta.Magnitude, state.flySpeed * dt)
			root.CFrame = CFrame.lookAt(root.Position + delta.Unit * step, flyLookAt or flyGoalPos)
		else
			root.CFrame = CFrame.lookAt(flyGoalPos, flyLookAt or flyGoalPos)
			if not (state.autoFarmNpc or state.fruitTp or state.chestFarm or state.flyToIsland) then
				flyGoalPos = nil
			end
		end
	end

	stepFarmCombat(hasNpcTarget)
end))
