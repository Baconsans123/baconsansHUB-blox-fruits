local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualInputManager = game:GetService("VirtualInputManager")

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

local mobile = isMobileDevice()

local function detectSea()
	if SEA_PLACE_IDS[game.PlaceId] then
		return SEA_PLACE_IDS[game.PlaceId]
	end

	local attrSea = Workspace:GetAttribute("Sea")
	if type(attrSea) == "number" and (attrSea == 1 or attrSea == 2 or attrSea == 3) then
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

local state = {
	espFruits = true,
	fruitTp = false,
	autoStoreFruits = true,
	npcFarm = false,
	autoAttack = true,
	attackCooldown = 0.25,
	npcFilter = "",
	weaponMode = "Auto",
	flyToIsland = false,
	flySpeed = 240,
	espMaxDistance = 50000,
	fpsBoost = false,
	minimized = false,
	activeTab = "Fruits",
	detectedSea = 1,
	islandIdx = 1,
}

local PERSISTED_KEYS = {
	"espFruits", "fruitTp", "autoStoreFruits", "npcFarm",
	"autoAttack", "attackCooldown", "npcFilter", "weaponMode",
	"flyToIsland", "flySpeed", "espMaxDistance", "fpsBoost",
	"minimized", "activeTab", "islandIdx"
}

local function loadSavedState()
	local decoded = nil

	if type(isfile) == "function" and type(readfile) == "function" then
		local okFile, exists = pcall(isfile, CONFIG_FILE)
		if okFile and exists then
			local okRead, raw = pcall(readfile, CONFIG_FILE)
			if okRead and type(raw
