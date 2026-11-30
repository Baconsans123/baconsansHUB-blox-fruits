-- Blox Fruits Kill Aura + Auto Attack + Auto Skills + Minimize/Close UI (Luau)
local Players = game:GetService("Players")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local Config = {
	KillAura = false,
	AutoSkill = false,
	AuraRange = 45,
	FarmDistance = 10,
	MoveToTarget = false,
	AttackDelay = 0.14,
	SkillCooldown = 0.45,
	Skills = { "Z", "X", "C", "V" }
}

local ScriptClosed = false

LocalPlayer.Idled:Connect(function()
	if ScriptClosed then return end
	VirtualUser:CaptureController()
	VirtualUser:ClickButton2(Vector2.new())
end)

local function getCharacter()
	local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	local hum = char:WaitForChild("Humanoid", 10)
	return char, hrp, hum
end

local function getClosestEnemyInRange(hrp, maxRange)
	local enemiesFolder = workspace:FindFirstChild("Enemies")
	if not enemiesFolder then return nil end

	local closest = nil
	local shortestDist = maxRange or math.huge

	for _, enemy in ipairs(enemiesFolder:GetChildren()) do
		local eHRP = enemy:FindFirstChild("HumanoidRootPart")
		local eHum = enemy:FindFirstChildOfClass("Humanoid")

		if eHRP and eHum and eHum.Health > 0 then
			local dist = (hrp.Position - eHRP.Position).Magnitude
			if dist <= shortestDist then
				shortestDist = dist
				closest = enemy
			end
		end
	end

	return closest
end

local function ensureEquippedTool(char, hum)
	if not char or not hum or hum.Health <= 0 then return nil end

	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped then
		return equipped
	end

	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if backpack then
		local tool = backpack:FindFirstChildOfClass("Tool")
		if tool then
			hum:EquipTool(tool)
			task.wait(0.05)
			return char:FindFirstChildOfClass("Tool")
		end
	end

	return nil
end

local function aimAt(targetPos)
	if not Camera or not targetPos then return end
	Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, targetPos)
end

local function pressSkillKey(keyName)
	local keyCode = Enum.KeyCode[keyName]
	if not keyCode then return end

	pcall(function()
		VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
		task.wait(0.04)
		VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
	end)
end

local function performBasicAttack(char, hum, targetPos)
	local tool = ensureEquippedTool(char, hum)
	if not tool then return end

	if targetPos then
		aimAt(targetPos)
	end

	pcall(function()
		tool:Activate()
	end)

	pcall(function()
		VirtualInputManager:SendMouseButtonEvent(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2, 0, true, game, 1)
		task.wait(0.02)
		VirtualInputManager:SendMouseButtonEvent(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2, 0, false, game, 1)
	end)
end

local function createUI()
	local pg = LocalPlayer:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("BF_KillAuraHub")
	if old then old:Destroy() end

	local expandedSize = UDim2.fromOffset(250, 200)
	local collapsedSize = UDim2.fromOffset(250, 42)

	local gui = Instance.new("ScreenGui")
	gui.Name = "BF_KillAuraHub"
	gui.ResetOnSpawn = false
	gui.Parent = pg

	local frame = Instance.new("Frame")
	frame.Size = expandedSize
	frame.Position = UDim2.fromScale(0.05, 0.32)
	frame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui

	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -76, 0, 30)
	title.Position = UDim2.fromOffset(10, 6)
	title.BackgroundTransparency = 1
	title.Text = "Blox Fruits Kill Aura"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = frame

	-- Контейнер для содержимого, чтобы удобно скрывать при нажатии "-"
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, 0, 1, -38)
	body.Position = UDim2.fromOffset(0, 38)
	body.BackgroundTransparency = 1
	body.Parent = frame

	-- Кнопка "-" (свернуть / развернуть)
	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.fromOffset(26, 26)
	minBtn.Position = UDim2.new(1, -64, 0, 8)
	minBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 62)
	minBtn.Text = "-"
	minBtn.TextColor3 = Color3.fromRGB(235, 240, 248)
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 16
	minBtn.Parent = frame
	Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

	-- Кнопка "×" (закрыть и выключить скрипт)
	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(26, 26)
	closeBtn.Position = UDim2.new(1, -34, 0, 8)
	closeBtn.BackgroundColor3 = Color3.fromRGB(165, 52, 58)
	closeBtn.Text = "×"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 16
	closeBtn.Parent = frame
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

	local minimized = false
	minBtn.MouseButton1Click:Connect(function()
		minimized = not minimized
		body.Visible = not minimized
		frame.Size = minimized and collapsedSize or expandedSize
		minBtn.Text = minimized and "+" or "-"
	end)

	closeBtn.MouseButton1Click:Connect(function()
		ScriptClosed = true
		Config.KillAura = false
		Config.AutoSkill = false
		Config.MoveToTarget = false
		gui:Destroy()
	end)

	local function makeToggle(labelText, yPos, initial, onToggle)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -20, 0, 34)
		btn.Position = UDim2.fromOffset(10, yPos)
		btn.BackgroundColor3 = initial and Color3.fromRGB(46, 134, 88) or Color3.fromRGB(40, 44, 54)
		btn.Text = labelText .. (initial and ": ON" or ": OFF")
		btn.TextColor3 = Color3.fromRGB(235, 240, 248)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 13
		btn.Parent = body
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		local state = initial
		btn.MouseButton1Click:Connect(function()
			state = not state
			btn.Text = labelText .. (state and ": ON" or ": OFF")
			btn.BackgroundColor3 = state and Color3.fromRGB(46, 134, 88) or Color3.fromRGB(40, 44, 54)
			onToggle(state)
		end)
	end

	makeToggle("Kill Aura", 4, Config.KillAura, function(v) Config.KillAura = v end)
	makeToggle("Auto Skill (Z/X/C/V)", 44, Config.AutoSkill, function(v) Config.AutoSkill = v end)
	makeToggle("TP to Target", 84, Config.MoveToTarget, function(v) Config.MoveToTarget = v end)

	local rangeBox = Instance.new("TextBox")
	rangeBox.Size = UDim2.new(1, -20, 0, 28)
	rangeBox.Position = UDim2.fromOffset(10, 124)
	rangeBox.BackgroundColor3 = Color3.fromRGB(32, 35, 44)
	rangeBox.Text = "Range: " .. tostring(Config.AuraRange)
	rangeBox.TextColor3 = Color3.fromRGB(200, 210, 225)
	rangeBox.Font = Enum.Font.Gotham
	rangeBox.TextSize = 12
	rangeBox.Parent = body
	Instance.new("UICorner", rangeBox).CornerRadius = UDim.new(0, 6)

	rangeBox.FocusLost:Connect(function()
		local num = tonumber(rangeBox.Text:match("%d+"))
		if num and num > 0 then
			Config.AuraRange = math.clamp(num, 5, 250)
		end
		rangeBox.Text = "Range: " .. tostring(Config.AuraRange)
	end)
end

createUI()

task.spawn(function()
	while task.wait(Config.AttackDelay) do
		if ScriptClosed then break end
		if not Config.KillAura then continue end

		local ok, err = pcall(function()
			local char, hrp, hum = getCharacter()
			if not hrp or not hum or hum.Health <= 0 then return end

			local enemy = getClosestEnemyInRange(hrp, Config.AuraRange)
			if not enemy then return end

			local eHRP = enemy:FindFirstChild("HumanoidRootPart")
			local eHum = enemy:FindFirstChildOfClass("Humanoid")
			if not eHRP or not eHum or eHum.Health <= 0 then return end

			if Config.MoveToTarget then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
				hrp.CFrame = eHRP.CFrame * CFrame.new(0, Config.FarmDistance, 0) * CFrame.Angles(math.rad(-25), 0, 0)
			end

			performBasicAttack(char, hum, eHRP.Position)
		end)

		if not ok then
			warn("[KillAura Attack Error]:", tostring(err))
		end
	end
end)

task.spawn(function()
	while task.wait(Config.SkillCooldown) do
		if ScriptClosed then break end
		if not Config.KillAura or not Config.AutoSkill then continue end

		local ok, err = pcall(function()
			local char, hrp, hum = getCharacter()
			if not hrp or not hum or hum.Health <= 0 then return end

			local enemy = getClosestEnemyInRange(hrp, Config.AuraRange)
			if not enemy then return end

			local eHRP = enemy:FindFirstChild("HumanoidRootPart")
			local eHum = enemy:FindFirstChildOfClass("Humanoid")
			if not eHRP or not eHum or eHum.Health <= 0 then return end

			ensureEquippedTool(char, hum)
			aimAt(eHRP.Position)

			for _, key in ipairs(Config.Skills) do
				if ScriptClosed or not Config.KillAura or not Config.AutoSkill then break end
				pressSkillKey(key)
				task.wait(0.08)
			end
		end)

		if not ok then
			warn("[KillAura Skill Error]:", tostring(err))
		end
	end
end)
