local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- Переменные состояния
local DevilFruitESP = false
local AutoTweenFruit = false
local SelectedFruitName = nil
local FruitTweenSpeed = 280
local Number = math.random(1000, 9999)

local ActiveTween = nil
local NoclipConn = nil

-- Проверка, что объект в workspace — именно фрукт с Handle
local function isDevilFruitObj(v1)
	if not v1 or not v1.Parent then return false end
	if not (v1:IsA("Tool") or v1:IsA("Model")) then return false end

	local handle = v1:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return false end

	-- Исключаем игроков и NPC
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
	return raw:gsub("%s*[Ff][Rr][Uu][Ii][Tt]%s*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
end

-- Твоя функция ESP по Handle
local function DevEsp()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")

	for _, v1 in next, Workspace:GetChildren() do
		pcall(function()
			if isDevilFruitObj(v1) then
				local handle = v1.Handle
				local espName = "NameEsp" .. Number
				local dist = hrp and math.floor((handle.Position - hrp.Position).Magnitude) or 0
				local displayText = string.format("%s [ %dm ]", getCleanFruitName(v1), dist)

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
						label.TextColor3 = (SelectedFruitName == getCleanFruitName(v1))
							and Color3.fromRGB(80, 255, 170)
							or Color3.fromRGB(255, 215, 65)
					end
				end
			end
		end)
	end
end

-- Сбор списка фруктов на карте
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

-- Поиск целевого фрукта в Workspace
local function findTargetFruit()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local bestFruit, bestDist = nil, math.huge

	for _, v1 in next, Workspace:GetChildren() do
		if isDevilFruitObj(v1) then
			local clean = getCleanFruitName(v1)
			if not SelectedFruitName or SelectedFruitName == "Nearest (Ближайший)" or clean == SelectedFruitName then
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

-- Noclip и остановка полёта
local function setNoclip(state)
	if NoclipConn then
		NoclipConn:Disconnect()
		NoclipConn = nil
	end
	if state then
		NoclipConn = RunService.Stepped:Connect(function()
			local char = LocalPlayer.Character
			if not char then return end
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then
					part.CanCollide = false
				end
			end
		end)
	end
end

local function stopFruitTween()
	if ActiveTween then
		pcall(function() ActiveTween:Cancel() end)
		ActiveTween = nil
	end
	setNoclip(false)
end

-- Цикл плавного полёта к фрукту
local function runFruitFlightLoop()
	while AutoTweenFruit do
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")

		if hrp and hum and hum.Health > 0 then
			local target = findTargetFruit()
			if target and target:FindFirstChild("Handle") then
				local handle = target.Handle
				local goalPos = handle.Position + Vector3.new(0, 1.5, 0)
				local dist = (goalPos - hrp.Position).Magnitude

				if dist <= 8 then
					stopFruitTween()
					if typeof(firetouchinterest) == "function" then
						pcall(function()
							firetouchinterest(hrp, handle, 0)
							task.wait(0.05)
							firetouchinterest(hrp, handle, 1)
						end)
					else
						hrp.CFrame = CFrame.new(goalPos)
					end
					task.wait(0.3)
				else
					setNoclip(true)
					local duration = math.max(dist / math.max(FruitTweenSpeed, 50), 0.1)
					if ActiveTween then
						pcall(function() ActiveTween:Cancel() end)
					end
					ActiveTween = TweenService:Create(
						hrp,
						TweenInfo.new(duration, Enum.EasingStyle.Linear),
						{ CFrame = CFrame.new(goalPos) }
					)
					ActiveTween:Play()
					task.wait(0.25)
				end
			else
				stopFruitTween()
				task.wait(0.6)
			end
		else
			stopFruitTween()
			task.wait(0.5)
		end
	end
	stopFruitTween()
end

-- ==================== ЭЛЕМЕНТЫ МЕНЮ (ТВОЙ ШАБЛОН) ====================

-- 1. ESP на фрукты
GRP_Esp_Esp:AddToggle("Esp_Fruit", {
	Text = "Esp Fruit",
	Default = false,
	Callback = function(p286)
		DevilFruitESP = p286

		if p286 then
			task.spawn(function()
				while DevilFruitESP do
					DevEsp()
					task.wait(0.25)
				end
			end)
		else
			local next_ = next
			local children, v1264 = workspace:GetChildren()

			for _, v1 in next_, children, v1264 do
				pcall(function()
					if v1:FindFirstChild("Handle") then
						if v1.Handle:FindFirstChild("NameEsp" .. Number) then
							v1.Handle:FindFirstChild("NameEsp" .. Number):Destroy()
						end
					end
				end)
			end
		end
	end
})

-- 2. Выбор фрукта из списка
local initialOptions = { "Nearest (Ближайший)" }
for _, name in ipairs(getFruitNamesList()) do
	table.insert(initialOptions, name)
end

local FruitDropdown = GRP_Esp_Esp:AddDropdown("Select_Fruit", {
	Values = initialOptions,
	Default = 1,
	Multi = false,
	Text = "Select Fruit",
	Callback = function(val)
		SelectedFruitName = val
	end
})

-- 3. Кнопка обновления списка фруктов
GRP_Esp_Esp:AddButton({
	Text = "Refresh Fruits",
	Func = function()
		local opts = { "Nearest (Ближайший)" }
		for _, name in ipairs(getFruitNamesList()) do
			table.insert(opts, name)
		end
		if FruitDropdown and FruitDropdown.SetValues then
			FruitDropdown:SetValues(opts)
		end
	end
})

-- 4. Ползунок скорости полёта
GRP_Esp_Esp:AddSlider("Fruit_Fly_Speed", {
	Text = "Fly Speed",
	Default = 280,
	Min = 50,
	Max = 500,
	Rounding = 0,
	Callback = function(val)
		FruitTweenSpeed = val
	end
})

-- 5. Тоггл полёта к фрукту
GRP_Esp_Esp:AddToggle("Tween_Fruit", {
	Text = "Fly To Fruit",
	Default = false,
	Callback = function(state)
		AutoTweenFruit = state
		if state then
			task.spawn(runFruitFlightLoop)
		else
			stopFruitTween()
		end
	end
})
