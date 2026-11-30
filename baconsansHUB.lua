local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local VirtualInputManager = game:GetService("VirtualInputManager")

local HUB_NAME = "baconsansHUB"

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local oldGui = playerGui:FindFirstChild(HUB_NAME .. "_Gui")
if oldGui then
	oldGui:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = HUB_NAME .. "_Gui"
gui.ResetOnSpawn = false
gui.Parent = playerGui

-- Острова отдельно для Sea 1 и Sea 2 (подставь свои точные координаты Vector3)
local SEA_1_ISLANDS = {
	{ name = "Starter Island", pos = Vector3.new(0, 25, 0) },
	{ name = "Jungle", pos = Vector3.new(-1250, 35, 180) },
	{ name = "Pirate Village", pos = Vector3.new(1150, 35, 420) },
	{ name = "Desert", pos = Vector3.new(950, 35, -1450) },
	{ name = "Marine Fortress", pos = Vector3.new(-2400, 55, -1650) },
	{ name = "Sky Island", pos = Vector3.new(-4600, 720, -280) },
}

local SEA_2_ISLANDS = {
	{ name = "Kingdom of Rose", pos = Vector3.new(-320, 75, 1200) },
	{ name = "Green Zone", pos = Vector3.new(-2450, 85, -3100) },
	{ name = "Graveyard", pos = Vector3.new(-5400, 20, -480) },
	{ name = "Snow Mountain", pos = Vector3.new(1350, 420, -6100) },
	{ name = "Hot and Cold", pos = Vector3.new(-5800, 30, -5200) },
	{ name = "Cursed Ship", pos = Vector3.new(920, 125, 3300) },
}

-- Если у разных морей в твоём проекте разные PlaceId, можно вписать сюда
local SEA_2_PLACE_IDS: { [number]: boolean } = {
	-- [1234567890] = true,
}

local function detectSea(): number
	if SEA_2_PLACE_IDS[game.PlaceId] then
		return 2
	end
	if Workspace:GetAttribute("Sea") == 2 or Workspace:FindFirstChild("SecondSea") or Workspace:FindFirstChild("Sea2") then
		return 2
	end
	local placeName = string.lower(game.Name)
	if string.find(placeName, "sea 2") or string.find(placeName, "second sea") or string.find(placeName, "rose") then
		return 2
	end
	return 1
end

local state = {
	autoFarmNpc = false,
	chestFarm = false,
	fruitTp = false,
	autoAttack = true,
	auraRadius = true,
	targetMode = "Nearest", -- "Nearest" или "Level"
	selectedSlot = 1, -- 1 = Style, 2 = Fruit, 3 = Sword
	flySpeed = 180,
	espFruits = true,
	espChests = true,
	espPlayers = false,
	fpsBoost = true,
	minimized = false,
	activeTab = "Farm",
	seaMode = "Auto", -- "Auto", "Sea 1", "Sea 2"
	islandIdx = 1,
}

local function getActiveSeaNumber(): number
	if state.seaMode == "Sea 1" then
		return 1
	elseif state.seaMode == "Sea 2" then
		return 2
	end
	return detectSea()
end

local function getCurrentIslands()
	if getActiveSeaNumber() == 2 then
		return SEA_2_ISLANDS
	end
	return SEA_1_ISLANDS
end

local espCache = {}

local function getAnchor(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Tool") then
		local h = inst:FindFirstChild("Handle", true)
		return (h and h:IsA("BasePart")) and h or inst:FindFirstChildWhichIsA("BasePart", true)
	elseif inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChild("Handle", true) or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function isFruit(inst: Instance): boolean
	if inst == Workspace.Terrain or inst:IsA("Terrain") then return false end
	if not (inst:IsA("Model") or inst:IsA("Tool") or inst:IsA("BasePart")) then return false end
	if inst:FindFirstChildOfClass("Humanoid") then return false end
	if inst:IsA("BasePart") and (inst.Size.X > 25 or inst.Size.Y > 25 or inst.Size.Z > 25) then return false end
	if inst.Parent and inst.Parent.Name == "Fruits" then return true end
	if (inst:IsA("Model") or inst:IsA("Tool")) and inst:FindFirstChild("Handle", true) then
		local n = string.lower(inst.Name)
		if string.find(n, "fruit") then return true end
	end
	return false
end

local function isChest(inst: Instance): boolean
	if not (inst:IsA("Model") or inst:IsA("BasePart")) then return false end
	if inst:IsA("BasePart") and (inst.Size.X > 20 or inst.Size.Y > 20 or inst.Size.Z > 20) then return false end
	local n = string.lower(inst.Name)
	return string.find(n, "chest") ~= nil
end

local function clearEsp(inst: Instance)
	local entry = espCache[inst]
	if entry then
		if entry.hl then entry.hl:Destroy() end
		if entry.bb then entry.bb:Destroy() end
		espCache[inst] = nil
	end
end

local function setEsp(inst: Instance, enabled: boolean, color: Color3, tag: string)
	local part = getAnchor(inst)
	if not part then return end

	local entry = espCache[inst]
	if not entry then
		local hl = Instance.new("Highlight")
		hl.Name = HUB_NAME .. "_ESP_HL"
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.OutlineColor = Color3.new(1, 1, 1)
		hl.OutlineTransparency = 0.1
		hl.FillTransparency = 0.55
		hl.Parent = inst

		local bb = Instance.new("BillboardGui")
		bb.Name = HUB_NAME .. "_ESP_BB"
		bb.AlwaysOnTop = true
		bb.Size = UDim2.fromOffset(140, 26)
		bb.StudsOffset = Vector3.new(0, 3, 0)
		bb.MaxDistance = 15000
		bb.Parent = part

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Lbl"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 13
		lbl.TextStrokeTransparency = 0.2
		lbl.Parent = bb

		entry = { hl = hl, bb = bb, lbl = lbl }
		espCache[inst] = entry
	end

	entry.hl.Enabled = enabled and (not state.fpsBoost)
	entry.hl.FillColor = color
	entry.bb.Enabled = enabled
	if entry.lbl then
		entry.lbl.Text = tag .. " " .. inst.Name
		entry.lbl.TextColor3 = color
	end
end

local function refreshEsp()
	for inst, _ in pairs(espCache) do
		if not inst.Parent then
			espCache[inst] = nil
		elseif isFruit(inst) then
			setEsp(inst, state.espFruits, Color3.fromRGB(255, 220, 70), "[F]")
		elseif isChest(inst) then
			setEsp(inst, state.espChests, Color3.fromRGB(85, 255, 140), "[C]")
		elseif Players:GetPlayerFromCharacter(inst) then
			setEsp(inst, state.espPlayers, Color3.fromRGB(255, 75, 75), "[P]")
		else
			clearEsp(inst)
		end
	end

	for _, obj in ipairs(Workspace:GetChildren()) do
		if isFruit(obj) then
			setEsp(obj, state.espFruits, Color3.fromRGB(255, 220, 70), "[F]")
		elseif isChest(obj) then
			setEsp(obj, state.espChests, Color3.fromRGB(85, 255, 140), "[C]")
		end
	end

	local fruitsFolder = Workspace:FindFirstChild("Fruits")
	if fruitsFolder then
		for _, obj in ipairs(fruitsFolder:GetChildren()) do
			if isFruit(obj) then
				setEsp(obj, state.espFruits, Color3.fromRGB(255, 220, 70), "[F]")
			end
		end
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and plr.Character then
			setEsp(plr.Character, state.espPlayers, Color3.fromRGB(255, 75, 75), "[P]")
		end
	end
end

local function isSlotMatch(tool: Tool, slot: number): boolean
	local n = string.lower(tool.Name)
	if slot == 1 then
		return string.find(n, "combat") ~= nil or string.find(n, "style") ~= nil or string.find(n, "melee") ~= nil or string.find(n, "fight") ~= nil
	elseif slot == 2 then
		return string.find(n, "fruit") ~= nil or string.find(n, "blox") ~= nil or string.find(n, "devil") ~= nil
	elseif slot == 3 then
		return string.find(n, "sword") ~= nil or string.find(n, "katana") ~= nil or string.find(n, "blade") ~= nil or string.find(n, "cutlass") ~= nil
	end
	return false
end

local function getTargetTool(): Tool?
	local backpack = player:FindFirstChild("Backpack")
	local char = player.Character
	local list: { Tool } = {}

	if backpack then
		for _, t in ipairs(backpack:GetChildren()) do
			if t:IsA("Tool") then table.insert(list, t) end
		end
	end
	if char then
		for _, t in ipairs(char:GetChildren()) do
			if t:IsA("Tool") then table.insert(list, t) end
		end
	end

	for _, t in ipairs(list) do
		if isSlotMatch(t, state.selectedSlot) then
			return t
		end
	end

	return list[state.selectedSlot]
end

local function equipOnlySelectedTool()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum and hum.Health > 0) then return end

	local wanted = getTargetTool()
	if not wanted then return end

	local backpack = player:FindFirstChild("Backpack")
	if backpack then
		for _, t in ipairs(char:GetChildren()) do
			if t:IsA("Tool") and t ~= wanted then
				t.Parent = backpack
			end
		end
	end

	if wanted.Parent ~= char then
		pcall(function()
			hum:EquipTool(wanted)
		end)
		if wanted.Parent ~= char then
			wanted.Parent = char
		end
	end
end

local lastAttack = 0
local function runAuraAndAttack()
	if not state.autoAttack then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end

	equipOnlySelectedTool()

	local radius = state.auraRadius and 32 or 12

	if state.auraRadius then
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("Model") and obj ~= char and not Players:GetPlayerFromCharacter(obj) then
				local hum = obj:FindFirstChildOfClass("Humanoid")
				local mRoot = obj:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hum and hum.Health > 0 and mRoot then
					local dist = (mRoot.Position - root.Position).Magnitude
					if dist <= radius then
						mRoot.CanCollide = false
						mRoot.CFrame = root.CFrame * CFrame.new(0, -5, -4)
					end
				end
			end
		end
	end

	local now = os.clock()
	if now - lastAttack >= 0.14 then
		lastAttack = now
		local tool = char:FindFirstChildOfClass("Tool")
		if tool then
			pcall(function()
				tool:Activate()
			end)
		end
		pcall(function()
			VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
			VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
		end)
	end
end

local function getPlayerLevel(): number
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

local function getMobLevel(mob: Instance): number?
	local attr = mob:GetAttribute("Level")
	if typeof(attr) == "number" then return attr end
	local v = mob:FindFirstChild("Level") or mob:FindFirstChild("Lvl")
	if v and (v:IsA("IntValue") or v:IsA("NumberValue")) then
		return tonumber(v.Value)
	end
	return nil
end

local function findNpcTarget(): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return nil end

	local pLvl = getPlayerLevel()
	local bestPart: BasePart? = nil
	local bestScore = math.huge

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("Model") and obj ~= char and not Players:GetPlayerFromCharacter(obj) then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			local mRoot = obj:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hum.Health > 0 and mRoot then
				local dist = (mRoot.Position - root.Position).Magnitude
				local score = dist
				if state.targetMode == "Level" then
					local mLvl = getMobLevel(obj)
					if mLvl then
						score = math.abs(mLvl - pLvl) * 200 + dist * 0.05
					end
				end
				if score < bestScore then
					bestScore = score
					bestPart = mRoot
				end
			end
		end
	end
	return bestPart
end

local function findChestTarget(): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return nil end

	local best: BasePart? = nil
	local bestDist = math.huge
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if isChest(obj) then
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

local function findFruitTarget(): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return nil end

	local best: BasePart? = nil
	local bestDist = math.huge
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if isFruit(obj) then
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

local flyGoalPos: Vector3? = nil
local flyLookAt: Vector3? = nil

local function flyToward(goal: Vector3, lookTarget: Vector3?)
	flyGoalPos = goal
	flyLookAt = lookTarget or goal
end

local function applyFpsBoost(enable: boolean)
	pcall(function()
		Lighting.GlobalShadows = not enable
		settings().Rendering.QualityLevel = enable and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic
	end)
	refreshEsp()
end

-- ГОРИЗОНТАЛЬНОЕ МЕНЮ baconsansHUB
local mainFrame = Instance.new("Frame")
mainFrame.Name = HUB_NAME .. "_Frame"
mainFrame.Size = UDim2.fromOffset(440, 245)
mainFrame.Position = UDim2.new(0.5, -220, 0.5, -122)
mainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
mainFrame.BorderSizePixel = 0
mainFrame.Parent = gui
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 8)

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 30)
topBar.BackgroundColor3 = Color3.fromRGB(28, 31, 40)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 8)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -44, 1, 0)
titleLbl.Position = UDim2.fromOffset(10, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "≡ " .. HUB_NAME .. " (SEA " .. tostring(getActiveSeaNumber()) .. ")"
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.TextColor3 = Color3.new(1, 1, 1)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 13
titleLbl.Parent = topBar

local minBtn = Instance.new("TextButton")
minBtn.Name = "MinimizeBtn"
minBtn.Size = UDim2.fromOffset(26, 22)
minBtn.Position = UDim2.new(1, -32, 0, 4)
minBtn.BackgroundColor3 = Color3.fromRGB(65, 72, 92)
minBtn.TextColor3 = Color3.new(1, 1, 1)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 13
minBtn.Text = "-"
minBtn.BorderSizePixel = 0
minBtn.Parent = topBar
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)

local dragging = false
local dragStart = Vector2.zero
local startPos = UDim2.new()

topBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)

local bodyFrame = Instance.new("Frame")
bodyFrame.Name = "Body"
bodyFrame.Size = UDim2.new(1, 0, 1, -30)
bodyFrame.Position = UDim2.fromOffset(0, 30)
bodyFrame.BackgroundTransparency = 1
bodyFrame.Parent = mainFrame

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -16, 0, 28)
tabBar.Position = UDim2.fromOffset(8, 6)
tabBar.BackgroundTransparency = 1
tabBar.Parent = bodyFrame

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)
tabLayout.Parent = tabBar

local pages: { [string]: Frame } = {}
local tabButtons: { [string]: TextButton } = {}

local function createPage(name: string): Frame
	local p = Instance.new("ScrollingFrame")
	p.Name = name .. "Page"
	p.Size = UDim2.new(1, -16, 1, -42)
	p.Position = UDim2.fromOffset(8, 38)
	p.BackgroundTransparency = 1
	p.ScrollBarThickness = 4
	p.CanvasSize = UDim2.new(0, 0, 0, 0)
	p.AutomaticCanvasSize = Enum.AutomaticSize.Y
	p.Visible = (name == state.activeTab)
	p.Parent = bodyFrame

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(134, 30)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = p

	pages[name] = p :: any
	return p :: any
end

local function switchTab(tabName: string)
	state.activeTab = tabName
	for name, page in pairs(pages) do
		page.Visible = (name == tabName)
	end
	for name, btn in pairs(tabButtons) do
		btn.BackgroundColor3 = (name == tabName) and Color3.fromRGB(55, 110, 175) or Color3.fromRGB(38, 42, 54)
	end
end

for _, tabName in ipairs({ "Farm", "ESP", "Teleport", "Settings" }) do
	local tBtn = Instance.new("TextButton")
	tBtn.Size = UDim2.fromOffset(101, 28)
	tBtn.BackgroundColor3 = (tabName == state.activeTab) and Color3.fromRGB(55, 110, 175) or Color3.fromRGB(38, 42, 54)
	tBtn.TextColor3 = Color3.new(1, 1, 1)
	tBtn.Font = Enum.Font.GothamBold
	tBtn.TextSize = 12
	tBtn.Text = tabName
	tBtn.BorderSizePixel = 0
	tBtn.Parent = tabBar
	Instance.new("UICorner", tBtn).CornerRadius = UDim.new(0, 6)
	tabButtons[tabName] = tBtn
	createPage(tabName)

	tBtn.MouseButton1Click:Connect(function()
		switchTab(tabName)
	end)
end

local function addBtn(parent: Instance, text: string, bg: Color3, order: number, cb: (TextButton) -> ()): TextButton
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
	b.MouseButton1Click:Connect(function()
		cb(b)
	end)
	return b
end

-- === FARM ===
local farmPage = pages["Farm"]

addBtn(farmPage, "NPC Farm: OFF", Color3.fromRGB(130, 48, 48), 1, function(b)
	state.autoFarmNpc = not state.autoFarmNpc
	if state.autoFarmNpc then state.chestFarm = false end
	b.Text = state.autoFarmNpc and "NPC Farm: ON" or "NPC Farm: OFF"
	b.BackgroundColor3 = state.autoFarmNpc and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
end)

addBtn(farmPage, "Chest Farm: OFF", Color3.fromRGB(130, 48, 48), 2, function(b)
	state.chestFarm = not state.chestFarm
	if state.chestFarm then state.autoFarmNpc = false end
	b.Text = state.chestFarm and "Chest Farm: ON" or "Chest Farm: OFF"
	b.BackgroundColor3 = state.chestFarm and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
end)

addBtn(farmPage, "Target: " .. state.targetMode, Color3.fromRGB(55, 62, 82), 3, function(b)
	state.targetMode = (state.targetMode == "Nearest") and "Level" or "Nearest"
	b.Text = "Target: " .. state.targetMode
end)

local SLOT_NAMES = { "1: Style", "2: Fruit", "3: Sword" }
addBtn(farmPage, "Item: " .. SLOT_NAMES[state.selectedSlot], Color3.fromRGB(55, 62, 82), 4, function(b)
	state.selectedSlot = (state.selectedSlot % 3) + 1
	b.Text = "Item: " .. SLOT_NAMES[state.selectedSlot]
	equipOnlySelectedTool()
end)

addBtn(farmPage, "AutoAttack: ON", Color3.fromRGB(45, 135, 80), 5, function(b)
	state.autoAttack = not state.autoAttack
	b.Text = state.autoAttack and "AutoAttack: ON" or "AutoAttack: OFF"
	b.BackgroundColor3 = state.autoAttack and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
end)

addBtn(farmPage, "Aura Radius: ON", Color3.fromRGB(45, 110, 145), 6, function(b)
	state.auraRadius = not state.auraRadius
	b.Text = state.auraRadius and "Aura Radius: ON" or "Aura Radius: OFF"
	b.BackgroundColor3 = state.auraRadius and Color3.fromRGB(45, 110, 145) or Color3.fromRGB(90, 55, 55)
end)

-- === ESP ===
local espPage = pages["ESP"]

addBtn(espPage, "ESP Fruits: ON", Color3.fromRGB(45, 135, 80), 1, function(b)
	state.espFruits = not state.espFruits
	b.Text = state.espFruits and "ESP Fruits: ON" or "ESP Fruits: OFF"
	b.BackgroundColor3 = state.espFruits and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	refreshEsp()
end)

addBtn(espPage, "ESP Chests: ON", Color3.fromRGB(45, 135, 80), 2, function(b)
	state.espChests = not state.espChests
	b.Text = state.espChests and "ESP Chests: ON" or "ESP Chests: OFF"
	b.BackgroundColor3 = state.espChests and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	refreshEsp()
end)

addBtn(espPage, "ESP Players: OFF", Color3.fromRGB(130, 48, 48), 3, function(b)
	state.espPlayers = not state.espPlayers
	b.Text = state.espPlayers and "ESP Players: ON" or "ESP Players: OFF"
	b.BackgroundColor3 = state.espPlayers and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
	refreshEsp()
end)

-- === TELEPORT (SEA 1 / SEA 2) ===
local tpPage = pages["Teleport"]

local SEA_MODES = { "Auto", "Sea 1", "Sea 2" }
local seaModeIdx = 1

local islandBtn: TextButton
local function refreshSeaLabels()
	local islands = getCurrentIslands()
	if state.islandIdx > #islands then
		state.islandIdx = 1
	end
	titleLbl.Text = "≡ " .. HUB_NAME .. " (SEA " .. tostring(getActiveSeaNumber()) .. ")"
	if islandBtn then
		islandBtn.Text = "Island: " .. islands[state.islandIdx].name
	end
end

addBtn(tpPage, "FruitTP: OFF", Color3.fromRGB(130, 48, 48), 1, function(b)
	state.fruitTp = not state.fruitTp
	if not state.fruitTp then flyGoalPos = nil end
	b.Text = state.fruitTp and "FruitTP: ON" or "FruitTP: OFF"
	b.BackgroundColor3 = state.fruitTp and Color3.fromRGB(45, 135, 80) or Color3.fromRGB(130, 48, 48)
end)

addBtn(tpPage, "Sea: Auto", Color3.fromRGB(65, 72, 95), 2, function(b)
	seaModeIdx = (seaModeIdx % #SEA_MODES) + 1
	state.seaMode = SEA_MODES[seaModeIdx]
	b.Text = "Sea: " .. state.seaMode
	refreshSeaLabels()
end)

islandBtn = addBtn(tpPage, "Island: " .. getCurrentIslands()[state.islandIdx].name, Color3.fromRGB(55, 62, 82), 3, function(b)
	local islands = getCurrentIslands()
	state.islandIdx = (state.islandIdx % #islands) + 1
	b.Text = "Island: " .. islands[state.islandIdx].name
end)

addBtn(tpPage, "Fly To Island", Color3.fromRGB(45, 110, 145), 4, function()
	local islands = getCurrentIslands()
	local targetIsland = islands[state.islandIdx]
	if targetIsland then
		flyToward(targetIsland.pos, targetIsland.pos + Vector3.new(0, 0, -10))
	end
end)

-- === SETTINGS ===
local setPage = pages["Settings"]

local sliderWrap = Instance.new("Frame")
sliderWrap.BackgroundColor3 = Color3.fromRGB(34, 38, 50)
sliderWrap.BorderSizePixel = 0
sliderWrap.LayoutOrder = 1
sliderWrap.Parent = setPage
Instance.new("UICorner", sliderWrap).CornerRadius = UDim.new(0, 6)

local sliderLbl = Instance.new("TextLabel")
sliderLbl.Size = UDim2.new(1, -8, 0, 14)
sliderLbl.Position = UDim2.fromOffset(4, 2)
sliderLbl.BackgroundTransparency = 1
sliderLbl.Text = "Fly Speed: " .. tostring(state.flySpeed)
sliderLbl.TextColor3 = Color3.new(1, 1, 1)
sliderLbl.Font = Enum.Font.GothamBold
sliderLbl.TextSize = 10
sliderLbl.Parent = sliderWrap

local track = Instance.new("TextButton")
track.Size = UDim2.new(1, -12, 0, 8)
track.Position = UDim2.fromOffset(6, 18)
track.BackgroundColor3 = Color3.fromRGB(65, 72, 95)
track.Text = ""
track.BorderSizePixel = 0
track.Parent = sliderWrap
Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale((state.flySpeed - 50) / 400, 1)
fill.BackgroundColor3 = Color3.fromRGB(65, 145, 225)
fill.BorderSizePixel = 0
fill.Parent = track
Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

local sliding = false
local function updateSlider(xPos: number)
	local rel = math.clamp((xPos - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
	state.flySpeed = math.floor(50 + rel * 400)
	fill.Size = UDim2.fromScale(rel, 1)
	sliderLbl.Text = "Fly Speed: " .. tostring(state.flySpeed)
end

track.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		sliding = true
		updateSlider(input.Position.X)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		updateSlider(input.Position.X)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		sliding = false
	end
end)

addBtn(setPage, "FPS Boost: ON", Color3.fromRGB(45, 110, 145), 2, function(b)
	state.fpsBoost = not state.fpsBoost
	b.Text = state.fpsBoost and "FPS Boost: ON" or "FPS Boost: OFF"
	b.BackgroundColor3 = state.fpsBoost and Color3.fromRGB(45, 110, 145) or Color3.fromRGB(80, 80, 95)
	applyFpsBoost(state.fpsBoost)
end)

addBtn(setPage, "Collapse Menu", Color3.fromRGB(75, 60, 110), 3, function()
	state.minimized = true
	bodyFrame.Visible = false
	mainFrame.Size = UDim2.fromOffset(195, 30)
	minBtn.Text = "+"
end)

minBtn.MouseButton1Click:Connect(function()
	state.minimized = not state.minimized
	bodyFrame.Visible = not state.minimized
	mainFrame.Size = state.minimized and UDim2.fromOffset(195, 30) or UDim2.fromOffset(440, 245)
	minBtn.Text = state.minimized and "+" or "-"
end)

applyFpsBoost(state.fpsBoost)
refreshEsp()
refreshSeaLabels()

Workspace.DescendantAdded:Connect(function(obj)
	if isFruit(obj) or isChest(obj) then
		task.defer(refreshEsp)
	end
end)

Players.PlayerAdded:Connect(function(plr)
	plr.CharacterAdded:Connect(function()
		task.defer(refreshEsp)
	end)
end)

for _, plr in ipairs(Players:GetPlayers()) do
	if plr ~= player then
		plr.CharacterAdded:Connect(function()
			task.defer(refreshEsp)
		end)
	end
end

RunService.Stepped:Connect(function()
	if not (state.autoFarmNpc or state.chestFarm or state.fruitTp or flyGoalPos ~= nil) then
		return
	end
	local char = player.Character
	if not char then return end
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide = false
		end
	end
end)

RunService.Heartbeat:Connect(function(dt)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum and hum.Health > 0) then return end

	if state.fruitTp then
		local fPart = findFruitTarget()
		if fPart then
			flyToward(fPart.Position + Vector3.new(0, 2.5, 0), fPart.Position)
		end
	elseif state.chestFarm then
		local cPart = findChestTarget()
		if cPart then
			flyToward(cPart.Position + Vector3.new(0, 2.5, 0), cPart.Position)
		end
	elseif state.autoFarmNpc then
		local npcPart = findNpcTarget()
		if npcPart then
			flyToward(npcPart.Position + Vector3.new(0, 8, 0), npcPart.Position)
		end
	end

	if flyGoalPos then
		local delta = flyGoalPos - root.Position
		root.AssemblyLinearVelocity = Vector3.zero
		if delta.Magnitude > 3.5 then
			local step = math.min(delta.Magnitude, state.flySpeed * dt)
			root.CFrame = CFrame.lookAt(root.Position + delta.Unit * step, flyLookAt or flyGoalPos)
		else
			root.CFrame = CFrame.lookAt(flyGoalPos, flyLookAt or flyGoalPos)
			if state.autoFarmNpc then
				runAuraAndAttack()
			elseif not (state.fruitTp or state.chestFarm) then
				flyGoalPos = nil
			end
		end
	end

	if state.autoFarmNpc and state.autoAttack then
		runAuraAndAttack()
	end
end)
