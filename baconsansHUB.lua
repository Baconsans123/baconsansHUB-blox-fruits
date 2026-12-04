-- ==================== КАМЕРА И FAST ATTACK (БЕЗ ПЕРЕХВАТА СЛОТОВ) ====================
local function stopCameraShake()
	if not Config.NoCameraShake then return end
	local utilFolder = ReplicatedStorage:FindFirstChild("Util")
	local shakerModule = utilFolder and utilFolder:FindFirstChild("CameraShaker")
	if shakerModule then
		pcall(function()
			local shaker = require(shakerModule)
			if shaker and typeof(shaker.Stop) == "function" then
				shaker:Stop()
			end
		end)
	end
end

local function findNetRemotes()
	local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
		or ReplicatedStorage:FindFirstChild("Net")
	local regAttack = remotesFolder and remotesFolder:FindFirstChild("RE/RegisterAttack", true)
		or ReplicatedStorage:FindFirstChild("RE/RegisterAttack", true)
	local regHit = remotesFolder and remotesFolder:FindFirstChild("RE/RegisterHit", true)
		or ReplicatedStorage:FindFirstChild("RE/RegisterHit", true)
	return regAttack, regHit
end

local function getEquippedTool(char)
	if not char then return nil end
	return char:FindFirstChildOfClass("Tool")
end

local function ensureBuso(char)
	if not Config.AutoBuso or not char then return end
	if not char:FindFirstChild("HasBuso") then
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")
		if commF then
			pcall(function()
				commF:InvokeServer("Buso")
			end)
		end
	end
end

local function collectHitParts(hrp, maxRange)
	local targets = {}
	local containers = {
		Workspace:FindFirstChild("Enemies"),
		Workspace:FindFirstChild("Characters"),
	}

	for _, container in ipairs(containers) do
		if container then
			for _, model in ipairs(container:GetChildren()) do
				if model:IsA("Model") and model ~= LocalPlayer.Character then
					local mHrp = model:FindFirstChild("HumanoidRootPart")
					local mHum = model:FindFirstChildOfClass("Humanoid")
					local hitPart = model:FindFirstChild("UpperTorso")
						or model:FindFirstChild("Torso")
						or mHrp

					if mHrp and hitPart and mHum and mHum.Health > 0 then
						if (mHrp.Position - hrp.Position).Magnitude <= maxRange then
							table.insert(targets, { model, hitPart })
						end
					end
				end
			end
		end
	end

	return targets
end

local function executeFastAttackCycle()
	local char, hrp, hum = getCharacterParts()
	if not char or not hrp or not hum or hum.Health <= 0 then return end

	ensureBuso(char)

	if not Config.FastAttack then return end
	local tool = getEquippedTool(char)
	if not tool then return end

	local targets = collectHitParts(hrp, Config.AttackRange)
	if #targets == 0 then return end

	local regAttack, regHit = findNetRemotes()
	if regAttack and regHit and regAttack:IsA("RemoteEvent") and regHit:IsA("RemoteEvent") then
		pcall(function()
			regAttack:FireServer(Config.AttackDelay)
			regHit:FireServer(targets[1][2], targets)
		end)
	end

	pcall(function()
		tool:Activate()
	end)
end

do
	task.spawn(function()
		while true do
			local delaySec = math.clamp(tonumber(Config.AttackDelay) or 0.08, Config.MinAttackDelay, Config.MaxAttackDelay)
			task.wait(delaySec)
			if Config.FastAttack or Config.AutoBuso then
				pcall(executeFastAttackCycle)
			end
		end
	end)

	RunService.Heartbeat:Connect(function()
		if Config.FastAttack or Config.NoCameraShake then
			stopCameraShake()
		end
		if typeof(t55) == "table" and typeof(t55.Execute) == "function" then
			pcall(t55.Execute)
		end
	end)
end
