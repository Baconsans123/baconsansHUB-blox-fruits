local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- Флаги из блока настроек
_G.AutoMagnetToken = _G.AutoMagnetToken or false
_G.Seriality = (_G.Seriality == nil) and true or _G.Seriality -- Fast Attack
_B = (_B == nil) and true or _B -- Bring Mobs
_G.AutoHopServer = _G.AutoHopServer or false

local function fastHitTarget(targetModel)
	if not _G.Seriality or not targetModel then return end
	local char = LocalPlayer.Character
	if not char then return end

	local tool = char:FindFirstChildOfClass("Tool")
	if not tool then
		local backpack = LocalPlayer:FindFirstChild("Backpack")
		if backpack then
			for _, item in ipairs(backpack:GetChildren()) do
				if item:IsA("Tool") then
					item.Parent = char
					tool = item
					break
				end
			end
		end
	end

	if tool then
		pcall(function()
			tool:Activate()
		end)
	end
end

local function bringNearbyMobs(centerPos, radius)
	if not _B or not centerPos then return end
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then return end

	for _, mob in ipairs(enemies:GetChildren()) do
		if mob:IsA("Model") then
			local mHrp = mob:FindFirstChild("HumanoidRootPart")
			local mHum = mob:FindFirstChildOfClass("Humanoid")
			if mHrp and mHum and mHum.Health > 0 then
				if (mHrp.Position - centerPos).Magnitude <= (radius or 65) then
					pcall(function()
						mHrp.CFrame = CFrame.new(centerPos + Vector3.new(0, 0, -4))
						mHrp.CanCollide = false
					end)
				end
			end
		end
	end
end

-- Цикл маршрута с безопасными проверками
task.spawn(function()
	local magnetEventSpawnRoute = {}
	local magnetEventSpawnIndex = _G.MagnetEventSpawnIndex or 1
	local needRoute = true

	while true do
		task.wait(0.08)

		if _G.AutoMagnetToken then
			if needRoute or #magnetEventSpawnRoute == 0 then
				if typeof(v665) == "function" then
					local ok, res = pcall(v665)
					magnetEventSpawnRoute = (ok and type(res) == "table") and res or {}
				end

				if #magnetEventSpawnRoute == 0 then
					needRoute = true
					task.wait(5)
					continue
				end

				magnetEventSpawnIndex = math.clamp(_G.MagnetEventSpawnIndex or 1, 1, #magnetEventSpawnRoute)
				needRoute = false
				_G.MagnetEventSpawnRoute = magnetEventSpawnRoute
			end

			local routePoint = magnetEventSpawnRoute[magnetEventSpawnIndex]
			if not routePoint then
				magnetEventSpawnIndex = 1
				routePoint = magnetEventSpawnRoute[magnetEventSpawnIndex]
			end

			local target = (typeof(v710) == "function") and select(2, pcall(v710, routePoint)) or nil

			if typeof(target) == "Instance" and target:IsA("Model") then
				if typeof(v631) == "function" then
					pcall(v631, "Farming - " .. tostring(target.Name))
				end

				while _G.AutoMagnetToken do
					task.wait(0.08)

					local tHrp = target:FindFirstChild("HumanoidRootPart")
					local tHum = target:FindFirstChildOfClass("Humanoid")
					if not target.Parent or not tHrp or not tHum or tHum.Health <= 0 then
						break
					end

					if typeof(_tp) == "function" then
						pcall(_tp, tHrp.CFrame * CFrame.new(0, 30, 0))
					end

					bringNearbyMobs(tHrp.Position, 65)
					fastHitTarget(target)

					if typeof(t9) == "table" and typeof(t9.Kill) == "function" then
						pcall(t9.Kill, target, _G.AutoMagnetToken)
					end
				end

				magnetEventSpawnIndex += 1
				if magnetEventSpawnIndex > #magnetEventSpawnRoute then
					magnetEventSpawnIndex = 1
				end
				_G.MagnetEventSpawnIndex = magnetEventSpawnIndex
			else
				magnetEventSpawnIndex += 1
				if magnetEventSpawnIndex > #magnetEventSpawnRoute then
					magnetEventSpawnIndex = 1
				end
				_G.MagnetEventSpawnIndex = magnetEventSpawnIndex
				task.wait(0.2)
			end
		else
			if typeof(v631) == "function" then
				pcall(v631, "Idle")
			end
			_G.MagnetEventSpawnIndex = magnetEventSpawnIndex
			task.wait(1)
		end
	end
end)

-- Настройки переключателей
if typeof(GRP_Settings_Settings_Configure) == "table" then
	GRP_Settings_Settings_Configure:AddToggle("Fast_Attack", {
		Text = "Fast Attack",
		Default = true,
		Callback = function(p133)
			_G.Seriality = p133
		end
	})

	GRP_Settings_Settings_Configure:AddToggle("Bring_Mobs", {
		Text = "Bring Mobs",
		Default = true,
		Callback = function(p134)
			_B = p134
		end
	})

	GRP_Settings_Settings_Configure:AddToggle("Auto_Hop_Server_with_time", {
		Text = "Auto Hop Server with time",
		Default = false,
		Callback = function(p135)
			_G.AutoHopServer = p135
			if not p135 then
				_G.HopTimer = nil
			end
		end
	})
end
