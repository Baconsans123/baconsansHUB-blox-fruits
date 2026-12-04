local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

for _, child in ipairs(playerGui:GetChildren()) do
	if string.find(child.Name, "Fruit", 1, true) then
		child:Destroy()
	end
end

-- При запуске включён только ESP, остальное выключено
local Settings = {
	AutoFly = false,
	AutoPickup = false,
	ESP = true,
	Tracers = false,
	Speed = 260,
	ArriveDistance = 3.0,
	ScanRate = 0.5
}

local currentTarget = nil
local espCache = {}
local lastPickupAttempt = 0
local forceScan = false

local KNOWN_FRUIT_NAMES = {
	"rocket", "spin", "chop", "blade", "spring", "bomb", "smoke", "spike",
	"flame", "falcon", "ice", "sand", "dark", "diamond", "light", "rubber",
	"barrier", "ghost", "magma", "quake", "buddha", "love", "spider", "sound",
	"phoenix", "portal", "rumble", "pain", "blizzard", "gravity", "mammoth",
	"t-rex", "trex", "dough", "shadow", "venom", "control", "gas", "yeti",
	"leopard", "kitsune", "dragon", "creation", "eagle"
}

local IGNORE_WORDS = {
	"apple", "pineapple", "banana", "coconut", "orange", "lemon", "berry",
	"spawner", "dealer", "gacha", "tree", "quest", "npc", "chest", "island",
	"water", "terrain", "baseplate", "wall", "floor", "throne"
}

local function matchesList(str, list)
	for _, word in ipairs(list) do
		if string.find(str, word, 1, true) then
			return true
		end
	end
	return false
end

local function extractPart(obj)
	if obj:IsA("BasePart") then
		return obj
	end
	local handle = obj:FindFirstChild("Handle", true)
	if handle and handle:IsA("BasePart") then
		return handle
	end
	local touch = obj:FindFirstChildWhichIsA("TouchTransmitter", true)
	if touch and touch.Parent and touch.Parent:IsA("BasePart") then
		return touch.Parent
	end
	local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt and prompt.Parent and prompt.Parent:IsA("BasePart") then
		return prompt.Parent
	end
	if obj:IsA("Model") and obj.PrimaryPart then
		return obj.PrimaryPart
	end
	return obj:FindFirstChildWhichIsA("BasePart", true)
end

local function isBloxFruit(obj)
	if not obj or not obj.Parent or not obj:IsDescendantOf(workspace) then
		return nil
	end
	if player.Character and obj:IsDescendantOf(player.Character) then
		return nil
	end
	if not (obj:IsA("Tool") or obj:IsA("Model")) then
		return nil
	end

	local rawName = obj.Name
	local trimmedLower = string.lower((rawName:gsub("^%s*(.-)%s*$", "%1")))

	if matchesList(trimmedLower, IGNORE_WORDS) then
		return nil
	end

	local isGenericSpawnedFruit = (trimmedLower == "fruit")
	local hasFruitSuffix = string.find(trimmedLower, "fruit", 1, true) ~= nil
	local isKnownFruit = matchesList(trimmedLower, KNOWN_FRUIT_NAMES)

	if not (isGenericSpawnedFruit or hasFruitSuffix or isKnownFruit) then
		return nil
	end

	local part = extractPart(obj)
	if not part then
		return nil
	end

	local size = part.Size
	if math.max(size.X, size.Y, size.Z) > 15 then
		return nil
	end

	if obj:IsA("Model") then
		local hasInteractive = obj:FindFirstChild("Handle", true) ~= nil
			or obj:FindFirstChildWhichIsA("TouchTransmitter", true) ~= nil
			or obj:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
		if not hasInteractive then
			return nil
		end
	end

	return part
end

local function removeESP(key)
	local data = espCache[key]
	if data then
		if data.Highlight then pcall(function() data.Highlight:Destroy() end) end
		if data.Billboard then pcall(function() data.Billboard:Destroy() end) end
		if data.Beam then pcall(function() data.Beam:Destroy() end) end
		if data.TargetAttachment then pcall(function() data.TargetAttachment:Destroy() end) end
		if data.RootAttachment then pcall(function() data.RootAttachment:Destroy() end) end
		espCache[key] = nil
	end
end

local function clearAllESP()
	for key in pairs(espCache) do
		removeESP(key)
	end
end

local function createESP(fruitObj, part)
	local highlight = Instance.new("Highlight")
	highlight.Name = "BF_FruitHighlight"
	highlight.Adornee = fruitObj
	highlight.FillColor = Color3.fromRGB(255, 200, 0)
	highlight.OutlineColor = Color3.fromRGB(255, 70, 0)
	highlight.FillTransparency = 0.2
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = playerGui

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BF_FruitBillboard"
	billboard.Adornee = part
	billboard.Size = UDim2.new(0, 220, 0, 44)
	billboard.StudsOffset = Vector3.new(0, 3.2, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = math.huge
	billboard.Parent = playerGui

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	bg.BackgroundTransparency = 0.15
	bg.BorderSizePixel = 0
	bg.Parent = billboard
	Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 190, 40)
	stroke.Thickness = 1.5
	stroke.Parent = bg

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -8, 1, 0)
	label.Position = UDim2.new(0, 4, 0, 0)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(255, 235, 110)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextStrokeTransparency = 0.4
	label.Parent = bg

	local targetAtt = Instance.new("Attachment")
	targetAtt.Name = "BF_TargetAtt"
	targetAtt.Parent = part

	local beam = Instance.new("Beam")
	beam.Name = "BF_FruitBeam"
	beam.Attachment1 = targetAtt
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 210, 40), Color3.fromRGB(255, 90, 20))
	beam.Width0 = 0.35
	beam.Width1 = 0.35
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Transparency = NumberSequence.new(0.15)
	beam.Parent = playerGui

	return {
		Highlight = highlight,
		Billboard = billboard,
		Label = label,
		TargetAttachment = targetAtt,
		Beam = beam,
		RootAttachment = nil
	}
end

local function updateESP(fruitObj, part, distance, rootPart)
	if not Settings.ESP then
		removeESP(fruitObj)
		return
	end

	local item = espCache[fruitObj]
	if not item or not item.Highlight or not item.Highlight.Parent or not item.Billboard or not item.Billboard.Parent then
		removeESP(fruitObj)
		item = createESP(fruitObj, part)
		espCache[fruitObj] = item
	end

	item.Highlight.Adornee = fruitObj
	item.Billboard.Adornee = part

	local displayName = fruitObj.Name:gsub("^%s*(.-)%s*$", "%1")
	if displayName == "" then
		displayName = "Blox Fruit"
	end
	item.Label.Text = string.format("%s\n[%d m]", displayName, math.floor(distance))

	if Settings.Tracers and rootPart then
		if not item.RootAttachment or item.RootAttachment.Parent ~= rootPart then
			if item.RootAttachment then
				pcall(function() item.RootAttachment:Destroy() end)
			end
			local rootAtt = Instance.new("Attachment")
			rootAtt.Name = "BF_RootAtt"
			rootAtt.Parent = rootPart
			item.RootAttachment = rootAtt
		end
		item.Beam.Attachment0 = item.RootAttachment
		item.Beam.Enabled = true
	else
		item.Beam.Enabled = false
	end
end

local function scanBloxFruits(rootPart)
	local originPos = rootPart.Position
	local found = {}
	local bestEntry = nil
	local bestDist = math.huge

	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("Tool") or obj:IsA("Model") then
			local part = isBloxFruit(obj)
			if part then
				found[obj] = part
				local dist = (part.Position - originPos).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestEntry = {
						Instance = obj,
						Part = part,
						Name = obj.Name:gsub("^%s*(.-)%s*$", "%1"),
						Distance = dist
					}
				end
			end
		end
	end

	for cachedObj in pairs(espCache) do
		if not found[cachedObj] or not cachedObj.Parent then
			removeESP(cachedObj)
		end
	end

	if Settings.ESP then
		for obj, part in pairs(found) do
			updateESP(obj, part, (part.Position - originPos).Magnitude, rootPart)
		end
	else
		clearAllESP()
	end

	return bestEntry
end

local function setNoClip(character, enabled)
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = not enabled
		end
	end
end

local function tryPickupFruit(fruitInstance, fruitPart, rootPart)
	if not Settings.AutoPickup or not fruitInstance or not fruitInstance.Parent then
		return
	end

	local now = os.clock()
	if now - lastPickupAttempt < 0.2 then
		return
	end
	lastPickupAttempt = now

	local prompt = fruitInstance:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt and prompt.Enabled then
		pcall(function()
			prompt:InputHoldBegin()
			task.delay(0.05, function()
				pcall(function() prompt:InputHoldEnd() end)
			end)
		end)
	end

	local clickDetector = fruitInstance:FindFirstChildWhichIsA("ClickDetector", true)
	if clickDetector and typeof(fireclickdetector) == "function" then
		pcall(function() fireclickdetector(clickDetector) end)
	end

	if fruitPart and rootPart and typeof(firetouchinterest) == "function" then
		pcall(function()
			firetouchinterest(rootPart, fruitPart, 0)
			task.wait()
			firetouchinterest(rootPart, fruitPart, 1)
		end)
	end
end

local function dumpNearbyObjects()
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not rootPart then return end

	print("=== БЛИЖАЙШИЕ ОБЪЕКТЫ (радиус 150 studs) ===")
	for _, obj in ipairs(workspace:GetDescendants()) do
		if (obj:IsA("Tool") or obj:IsA("Model")) and (not character or not obj:IsDescendantOf(character)) then
			local part = extractPart(obj)
			if part then
				local dist = (part.Position - rootPart.Position).Magnitude
				if dist <= 150 then
					print(string.format("[%s] Name='%s' | Path=%s | Dist=%.1f", obj.ClassName, obj.Name, obj:GetFullName(), dist))
				end
			end
		end
	end
	print("============================================")
end

local function buildMenu()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BloxFruitMenuUI"
	gui.DisplayOrder = 999
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.Size = UDim2.new(0, 265, 0, 325)
	frame.Position = UDim2.new(0, 24, 0, 120)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 36)
	header.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
	header.BorderSizePixel = 0
	header.Parent = frame
	Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -44, 1, 0)
	title.Position = UDim2.new(0, 12, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "Blox Fruit ESP & Fly"
	title.TextColor3 = Color3.fromRGB(245, 247, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.new(0, 28, 0, 24)
	minBtn.Position = UDim2.new(1, -34, 0, 6)
	minBtn.BackgroundColor3 = Color3.fromRGB(52, 57, 72)
	minBtn.Text = "-"
	minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 16
	minBtn.Parent = header
	Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, -20, 1, -46)
	content.Position = UDim2.new(0, 10, 0, 42)
	content.BackgroundTransparency = 1
	content.Parent = frame

	local flyToggle = Instance.new("TextButton")
	flyToggle.Size = UDim2.new(1, 0, 0, 32)
	flyToggle.Position = UDim2.new(0, 0, 0, 0)
	flyToggle.Font = Enum.Font.GothamBold
	flyToggle.TextSize = 13
	flyToggle.Parent = content
	Instance.new("UICorner", flyToggle).CornerRadius = UDim.new(0, 7)

	local pickupToggle = Instance.new("TextButton")
	pickupToggle.Size = UDim2.new(1, 0, 0, 32)
	pickupToggle.Position = UDim2.new(0, 0, 0, 38)
	pickupToggle.Font = Enum.Font.GothamBold
	pickupToggle.TextSize = 13
	pickupToggle.Parent = content
	Instance.new("UICorner", pickupToggle).CornerRadius = UDim.new(0, 7)

	local espToggle = Instance.new("TextButton")
	espToggle.Size = UDim2.new(1, 0, 0, 32)
	espToggle.Position = UDim2.new(0, 0, 0, 76)
	espToggle.Font = Enum.Font.GothamBold
	espToggle.TextSize = 13
	espToggle.Parent = content
	Instance.new("UICorner", espToggle).CornerRadius = UDim.new(0, 7)

	local tracerToggle = Instance.new("TextButton")
	tracerToggle.Size = UDim2.new(1, 0, 0, 32)
	tracerToggle.Position = UDim2.new(0, 0, 0, 114)
	tracerToggle.Font = Enum.Font.GothamBold
	tracerToggle.TextSize = 13
	tracerToggle.Parent = content
	Instance.new("UICorner", tracerToggle).CornerRadius = UDim.new(0, 7)

	local speedText = Instance.new("TextLabel")
	speedText.Size = UDim2.new(1, 0, 0, 18)
	speedText.Position = UDim2.new(0, 0, 0, 152)
	speedText.BackgroundTransparency = 1
	speedText.TextColor3 = Color3.fromRGB(215, 220, 235)
	speedText.Font = Enum.Font.GothamMedium
	speedText.TextSize = 12
	speedText.TextXAlignment = Enum.TextXAlignment.Left
	speedText.Parent = content

	local decSpeed = Instance.new("TextButton")
	decSpeed.Size = UDim2.new(0.48, 0, 0, 28)
	decSpeed.Position = UDim2.new(0, 0, 0, 174)
	decSpeed.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
	decSpeed.Text = "-50 Скорость"
	decSpeed.TextColor3 = Color3.fromRGB(255, 255, 255)
	decSpeed.Font = Enum.Font.GothamBold
	decSpeed.TextSize = 12
	decSpeed.Parent = content
	Instance.new("UICorner", decSpeed).CornerRadius = UDim.new(0, 7)

	local incSpeed = Instance.new("TextButton")
	incSpeed.Size = UDim2.new(0.48, 0, 0, 28)
	incSpeed.Position = UDim2.new(0.52, 0, 0, 174)
	incSpeed.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
	incSpeed.Text = "+50 Скорость"
	incSpeed.TextColor3 = Color3.fromRGB(255, 255, 255)
	incSpeed.Font = Enum.Font.GothamBold
	incSpeed.TextSize = 12
	incSpeed.Parent = content
	Instance.new("UICorner", incSpeed).CornerRadius = UDim.new(0, 7)

	local debugBtn = Instance.new("TextButton")
	debugBtn.Size = UDim2.new(1, 0, 0, 28)
	debugBtn.Position = UDim2.new(0, 0, 0, 208)
	debugBtn.BackgroundColor3 = Color3.fromRGB(60, 65, 82)
	debugBtn.Text = "Лог объектов рядом (F9)"
	debugBtn.TextColor3 = Color3.fromRGB(220, 225, 240)
	debugBtn.Font = Enum.Font.GothamBold
	debugBtn.TextSize = 11
	debugBtn.Parent = content
	Instance.new("UICorner", debugBtn).CornerRadius = UDim.new(0, 7)

	local statusText = Instance.new("TextLabel")
	statusText.Size = UDim2.new(1, 0, 0, 20)
	statusText.Position = UDim2.new(0, 0, 1, -18)
	statusText.BackgroundTransparency = 1
	statusText.TextColor3 = Color3.fromRGB(160, 170, 195)
	statusText.Font = Enum.Font.Gotham
	statusText.TextSize = 11
	statusText.TextXAlignment = Enum.TextXAlignment.Left
	statusText.Text = "Blox Fruit: не найден"
	statusText.Parent = content

	local function renderButtons()
		flyToggle.Text = Settings.AutoFly and "Полёт к фрукту: ВКЛ" or "Полёт к фрукту: ВЫКЛ"
		flyToggle.BackgroundColor3 = Settings.AutoFly and Color3.fromRGB(38, 145, 82) or Color3.fromRGB(55, 58, 72)

		pickupToggle.Text = Settings.AutoPickup and "Автоподбор: ВКЛ" or "Автоподбор: ВЫКЛ"
		pickupToggle.BackgroundColor3 = Settings.AutoPickup and Color3.fromRGB(175, 115, 30) or Color3.fromRGB(55, 58, 72)

		espToggle.Text = Settings.ESP and "ESP фруктов: ВКЛ" or "ESP фруктов: ВЫКЛ"
		espToggle.BackgroundColor3 = Settings.ESP and Color3.fromRGB(52, 102, 195) or Color3.fromRGB(55, 58, 72)

		tracerToggle.Text = Settings.Tracers and "Линия до фрукта: ВКЛ" or "Линия до фрукта: ВЫКЛ"
		tracerToggle.BackgroundColor3 = Settings.Tracers and Color3.fromRGB(130, 75, 185) or Color3.fromRGB(55, 58, 72)

		speedText.Text = string.format("Скорость: %d studs/s", Settings.Speed)

		if not Settings.ESP then
			clearAllESP()
		else
			forceScan = true
		end
	end

	flyToggle.MouseButton1Click:Connect(function()
		Settings.AutoFly = not Settings.AutoFly
		if not Settings.AutoFly and player.Character then
			setNoClip(player.Character, false)
		end
		renderButtons()
	end)

	pickupToggle.MouseButton1Click:Connect(function()
		Settings.AutoPickup = not Settings.AutoPickup
		renderButtons()
	end)

	espToggle.MouseButton1Click:Connect(function()
		Settings.ESP = not Settings.ESP
		renderButtons()
	end)

	tracerToggle.MouseButton1Click:Connect(function()
		Settings.Tracers = not Settings.Tracers
		forceScan = true
		renderButtons()
	end)

	decSpeed.MouseButton1Click:Connect(function()
		Settings.Speed = math.max(50, Settings.Speed - 50)
		renderButtons()
	end)

	incSpeed.MouseButton1Click:Connect(function()
		Settings.Speed = math.min(900, Settings.Speed + 50)
		renderButtons()
	end)

	debugBtn.MouseButton1Click:Connect(function()
		dumpNearbyObjects()
	end)

	local collapsed = false
	minBtn.MouseButton1Click:Connect(function()
		collapsed = not collapsed
		content.Visible = not collapsed
		frame.Size = collapsed and UDim2.new(0, 265, 0, 36) or UDim2.new(0, 265, 0, 325)
		minBtn.Text = collapsed and "+" or "-"
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.RightShift then
			gui.Enabled = not gui.Enabled
		end
	end)

	renderButtons()
	return statusText
end

local statusLabel = buildMenu()

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not rootPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	if currentTarget then
		local updatedPart = isBloxFruit(currentTarget.Instance)
		if updatedPart then
			currentTarget.Part = updatedPart
		else
			currentTarget = nil
			if Settings.AutoFly then
				setNoClip(character, false)
			end
			return
		end
	else
		return
	end

	local targetPosition = currentTarget.Part.Position
	local delta = targetPosition - rootPart.Position
	local distance = delta.Magnitude

	if distance <= Settings.ArriveDistance + 6 then
		tryPickupFruit(currentTarget.Instance, currentTarget.Part, rootPart)
	end

	if not Settings.AutoFly then
		return
	end

	if distance <= Settings.ArriveDistance then
		setNoClip(character, false)
		rootPart.CFrame = CFrame.new(targetPosition)
		tryPickupFruit(currentTarget.Instance, currentTarget.Part, rootPart)
		return
	end

	setNoClip(character, true)
	local step = math.min(Settings.Speed * dt, distance)
	local nextPos = rootPart.Position + delta.Unit * step

	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.CFrame = CFrame.lookAt(nextPos, targetPosition)
end)

task.spawn(function()
	while true do
		local elapsed = 0
		while elapsed < Settings.ScanRate do
			if forceScan then
				forceScan = false
				break
			end
			elapsed += RunService.Heartbeat:Wait()
		end

		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")

		if rootPart then
			local best = scanBloxFruits(rootPart)
			currentTarget = best

			if best then
				statusLabel.Text = string.format("Fruit: %s (%dm)", best.Name, math.floor(best.Distance))
			else
				statusLabel.Text = "Blox Fruit: не найден"
			end
		else
			currentTarget = nil
			statusLabel.Text = "Blox Fruit: ждём персонажа"
		end
	end
end)
