local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

-- Настройки
local CONFIG = {
	Enabled = true,          -- Вкл/выкл автопоиск и полёт
	FlySpeed = 280,          -- Скорость полёта (studs/sec)
	ScanInterval = 1.5,      -- Интервал проверки workspace (сек)
	NoClip = true,           -- Отключать коллизию во время полёта
	StopDistance = 3         -- Дистанция остановки у фрукта
}

local activeTween = nil
local isFlying = false

-- Включение/отключение NoClip
local function setNoClip(character, enabled)
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = not enabled
		end
	end
end

-- Поиск ближайшего фрукта в workspace
local function findNearestFruit(rootPart)
	local nearestFruit = nil
	local shortestDistance = math.huge

	for _, obj in ipairs(workspace:GetChildren()) do
		-- В Blox Fruits заспавненные фрукты часто имеют "Fruit" в названии или содержат Handle
		if string.find(string.lower(obj.Name), "fruit") then
			local targetPart = nil

			if obj:IsA("BasePart") then
				targetPart = obj
			elseif obj:IsA("Model") then
				targetPart = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
			elseif obj:IsA("Tool") then
				targetPart = obj:FindFirstChild("Handle") or obj:FindFirstChildWhichIsA("BasePart")
			end

			if targetPart then
				local dist = (targetPart.Position - rootPart.Position).Magnitude
				if dist < shortestDistance then
					shortestDistance = dist
					nearestFruit = {
						Instance = obj,
						Part = targetPart,
						Distance = dist
					}
				end
			end
		end
	end

	return nearestFruit
end

-- Плавный полёт к цели через TweenService
local function flyToPosition(rootPart, targetPos)
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	local distance = (targetPos - rootPart.Position).Magnitude
	if distance <= CONFIG.StopDistance then
		return
	end

	local duration = math.max(distance / CONFIG.FlySpeed, 0.05)
	local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear)
	local goal = { CFrame = CFrame.new(targetPos) }

	isFlying = true
	activeTween = TweenService:Create(rootPart, tweenInfo, goal)
	activeTween:Play()

	activeTween.Completed:Wait()
	isFlying = false
	activeTween = nil
end

-- Поддержка NoClip во время полёта
RunService.Stepped:Connect(function()
	if isFlying and CONFIG.NoClip and player.Character then
		setNoClip(player.Character, true)
	end
end)

-- Основной цикл
task.spawn(function()
	while true do
		task.wait(CONFIG.ScanInterval)

		if not CONFIG.Enabled then continue end

		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")

		if rootPart and humanoid and humanoid.Health > 0 then
			local fruitData = findNearestFruit(rootPart)
			if fruitData and fruitData.Part and fruitData.Part.Parent then
				-- Отключаем гравитацию на время полёта, чтобы не тянуло вниз
				local oldGravity = workspace.Gravity
				workspace.Gravity = 0

				local destination = fruitData.Part.Position + Vector3.new(0, 1.5, 0)
				flyToPosition(rootPart, destination)

				workspace.Gravity = oldGravity
				if CONFIG.NoClip then
					setNoClip(character, false)
				end
			end
		end
	end
end)
