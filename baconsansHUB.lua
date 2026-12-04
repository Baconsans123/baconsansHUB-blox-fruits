local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local CONFIG = {
	Enabled = true,
	FlySpeed = 280,
	ScanInterval = 1.0,
	StopDistance = 3.5,
	Debug = true
}

local isFlying = false
local targetPart = nil

local function log(...)
	if CONFIG.Debug then
		print("[FruitFinder]", ...)
	end
end

local function getTargetPart(obj)
	if obj:IsA("BasePart") then
		return obj
	elseif obj:IsA("Model") then
		return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
	elseif obj:IsA("Tool") then
		return obj:FindFirstChild("Handle") or obj:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function findNearestFruit(fromPos)
	local bestPart = nil
	local bestName = nil
	local bestDist = math.huge

	-- Ищем не только в верхнем уровне workspace, но и глубже
	for _, obj in ipairs(workspace:GetDescendants()) do
		local lowerName = string.lower(obj.Name)
		if string.find(lowerName, "fruit") and (obj:IsA("Model") or obj:IsA("Tool") or obj:IsA("BasePart")) then
			local part = getTargetPart(obj)
			if part and part:IsDescendantOf(workspace) then
				local dist = (part.Position - fromPos).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestPart = part
					bestName = obj:GetFullName()
				end
			end
		end
	end

	return bestPart, bestName, bestDist
end

local function setCharacterNoClip(character, state)
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.CanCollide = not state
		end
	end
end

RunService.Heartbeat:Connect(function(dt)
	if not CONFIG.Enabled then
		isFlying = false
		return
	end

	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not rootPart or not humanoid or humanoid.Health <= 0 then
		isFlying = false
		return
	end

	if not targetPart or not targetPart.Parent or not targetPart:IsDescendantOf(workspace) then
		isFlying = false
		targetPart = nil
		return
	end

	local goalPos = targetPart.Position + Vector3.new(0, 1.5, 0)
	local toGoal = goalPos - rootPart.Position
	local distance = toGoal.Magnitude

	if distance <= CONFIG.StopDistance then
		isFlying = false
		setCharacterNoClip(character, false)
		return
	end

	isFlying = true
	setCharacterNoClip(character, true)

	local step = math.min(CONFIG.FlySpeed * dt, distance)
	local direction = toGoal.Unit
	local nextPos = rootPart.Position + direction * step

	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.CFrame = CFrame.lookAt(nextPos, goalPos)
end)

task.spawn(function()
	while true do
		task.wait(CONFIG.ScanInterval)
		if not CONFIG.Enabled then continue end

		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if rootPart then
			local foundPart, fullName, dist = findNearestFruit(rootPart.Position)
			if foundPart and foundPart ~= targetPart then
				targetPart = foundPart
				log("Найден фрукт:", fullName, "дистанция:", math.floor(dist))
			elseif not foundPart then
				targetPart = nil
			end
		end
	end
end)
