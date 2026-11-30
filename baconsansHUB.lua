-- Blox Fruits Kill Aura + Dark Blue/Purple Gradient UI (Luau)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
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

local function applyGradient(parent, c1, c2, rotation)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, c1),
		ColorSequenceKeypoint.new(1, c2)
	})
	grad.Rotation = rotation or 135
	grad.Parent = parent
	return grad
end

local function createUI()
	local pg = LocalPlayer:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("BF_GradientHub")
	if old then old:Destroy() end

	local expandedSize = UDim2.fromOffset(276, 232)
	local collapsedSize = UDim2.fromOffset(276, 46)

	local gui = Instance.new("ScreenGui")
	gui.Name = "BF_GradientHub"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = pg

	-- Главное окно с тёмно-сине-тёмно-фиолетовым градиентом
	local frame = Instance.new("Frame")
	frame.Size = expandedSize
	frame.Position = UDim2.fromScale(0.05, 0.30)
	frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.ClipsDescendants = true
	frame.Parent = gui

	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
	applyGradient(frame, Color3.fromRGB(14, 22, 56), Color3.fromRGB(46, 15, 74), 135)

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.4
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.25
	stroke.Parent = frame
	applyGradient(stroke, Color3.fromRGB(66, 118, 255), Color3.fromRGB(158, 72, 255), 35)

	-- Шапка
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 46)
	header.BackgroundColor3 = Color3.fromRGB(10, 14, 36)
	header.BackgroundTransparency = 0.35
	header.BorderSizePixel = 0
	header.Parent = frame
	Instance.new("UICorner", header).CornerRadius = UDim.new(0, 12)

	local accentDot = Instance.new("Frame")
	accentDot.Size = UDim2.fromOffset(8, 8)
	accentDot.Position = UDim2.fromOffset(14, 19)
	accentDot.BackgroundColor3 = Color3.fromRGB(130, 96, 255)
	accentDot.BorderSizePixel = 0
	accentDot.Parent = header
	Instance.new("UICorner", accentDot).CornerRadius = UDim.new(1, 0)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -104, 1, 0)
	title.Position = UDim2.fromOffset(30, 0)
	title.BackgroundTransparency = 1
	title.Text = "AURA HUB  •  BLOX FRUITS"
	title.TextColor3 = Color3.fromRGB(238, 242, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = header

	-- Кнопка "-" (свернуть / развернуть)
	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.fromOffset(28, 28)
	minBtn.Position = UDim2.new(1, -68, 0, 9)
	minBtn.BackgroundColor3 = Color3.fromRGB(28, 36, 82)
	minBtn.Text = "-"
	minBtn.TextColor3 = Color3.fromRGB(225, 234, 255)
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 16
	minBtn.Parent = header
	Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 8)

	-- Кнопка "×" (закрыть и выключить)
	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(28, 28)
	closeBtn.Position = UDim2.new(1, -34, 0, 9)
	closeBtn.BackgroundColor3 = Color3.fromRGB(92, 24, 68)
	closeBtn.Text = "×"
	closeBtn.TextColor3 = Color3.fromRGB(255, 232, 245)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 16
	closeBtn.Parent = header
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 8)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -24, 1, -58)
	body.Position = UDim2.fromOffset(12, 52)
	body.BackgroundTransparency = 1
	body.Parent = frame

	local minimized = false
	minBtn.MouseButton1Click:Connect(function()
		minimized = not minimized
		minBtn.Text = minimized and "+" or "-"
		if not minimized then
			body.Visible = true
		end
		local tween = TweenService:Create(
			frame,
			TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = minimized and collapsedSize or expandedSize }
		)
		tween:Play()
		if minimized then
			tween.Completed:Once(function()
				if minimized then
					body.Visible = false
				end
			end)
		end
	end)

	closeBtn.MouseButton1Click:Connect(function()
		ScriptClosed = true
		Config.KillAura = false
		Config.AutoSkill = false
		Config.MoveToTarget = false
		local tween = TweenService:Create(
			frame,
			TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Size = UDim2.fromOffset(276, 0) }
		)
		tween:Play()
		tween.Completed:Once(function()
			gui:Destroy()
		end)
	end)

	local function makeToggle(labelText, yPos, initial, onToggle)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 36)
		btn.Position = UDim2.fromOffset(0, yPos)
		btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Parent = body
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 9)

		local btnGrad = applyGradient(
			btn,
			initial and Color3.fromRGB(54, 92, 235) or Color3.fromRGB(22, 30, 68),
			initial and Color3.fromRGB(132, 48, 224) or Color3.fromRGB(45, 20, 74),
			90
		)

		local btnStroke = Instance.new("UIStroke")
		btnStroke.Thickness = 1
		btnStroke.Color = initial and Color3.fromRGB(168, 130, 255) or Color3.fromRGB(72, 86, 152)
		btnStroke.Transparency = 0.35
		btnStroke.Parent = btn

		local textLbl = Instance.new("TextLabel")
		textLbl.Size = UDim2.new(1, -64, 1, 0)
		textLbl.Position = UDim2.fromOffset(12, 0)
		textLbl.BackgroundTransparency = 1
		textLbl.Text = labelText
		textLbl.TextColor3 = Color3.fromRGB(240, 244, 255)
		textLbl.Font = Enum.Font.GothamSemibold
		textLbl.TextSize = 13
		textLbl.TextXAlignment = Enum.TextXAlignment.Left
		textLbl.Parent = btn

		local statusLbl = Instance.new("TextLabel")
		statusLbl.Size = UDim2.fromOffset(48, 1, 0)
		statusLbl.Position = UDim2.new(1, -56, 0, 0)
		statusLbl.BackgroundTransparency = 1
		statusLbl.Text = initial and "ON" or "OFF"
		statusLbl.TextColor3 = initial and Color3.fromRGB(190, 225, 255) or Color3.fromRGB(150, 160, 198)
		statusLbl.Font = Enum.Font.GothamBold
		statusLbl.TextSize = 12
		statusLbl.TextXAlignment = Enum.TextXAlignment.Right
		statusLbl.Parent = btn

		local state = initial
		btn.MouseButton1Click:Connect(function()
			state = not state
			statusLbl.Text = state and "ON" or "OFF"
			statusLbl.TextColor3 = state and Color3.fromRGB(190, 225, 255) or Color3.fromRGB(150, 160, 198)
			btnGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, state and Color3.fromRGB(54, 92, 235) or Color3.fromRGB(22, 30, 68)),
				ColorSequenceKeypoint.new(1, state and Color3.fromRGB(132, 48, 224) or Color3.fromRGB(45, 20, 74))
			})
			btnStroke.Color = state and Color3.fromRGB(168, 130, 255) or Color3.fromRGB(72, 86, 152)
			onToggle(state)
		end)
	end

	makeToggle("Kill Aura", 0, Config.KillAura, function(v) Config.KillAura = v end)
	makeToggle("Auto Skill (Z/X/C/V)", 44, Config.AutoSkill, function(v) Config.AutoSkill = v end)
	makeToggle("TP to Target", 88, Config.MoveToTarget, function(v) Config.MoveToTarget = v end)

	-- Поле ввода радиуса киллауры
	local rangeBox = Instance.new("TextBox")
	rangeBox.Size = UDim2.new(1, 0, 0, 32)
	rangeBox.Position = UDim2.fromOffset(0, 134)
	rangeBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	rangeBox.Text = "Aura Range: " .. tostring(Config.AuraRange) .. " studs"
	rangeBox.TextColor3 = Color3.fromRGB(214, 224, 255)
	rangeBox.Font = Enum.Font.GothamMedium
	rangeBox.TextSize = 12
	rangeBox.Parent = body
	Instance.new("UICorner", rangeBox).CornerRadius = UDim.new(0, 8)
	applyGradient(rangeBox, Color3.fromRGB(16, 24, 62), Color3.fromRGB(42, 16, 72), 90)

	local boxStroke = Instance.new("UIStroke")
	boxStroke.Thickness = 1
	boxStroke.Color = Color3.fromRGB(86, 102, 185)
	boxStroke.Transparency = 0.45
	boxStroke.Parent = rangeBox

	rangeBox.FocusLost:Connect(function()
		local num = tonumber(rangeBox.Text:match("%d+"))
		if num and num > 0 then
			Config.AuraRange = math.clamp(num, 5, 250)
		end
		rangeBox.Text = "Aura Range: " .. tostring(Config.AuraRange) .. " studs"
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
