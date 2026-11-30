local function getNearbyHostileNpcs(root, radius, now)
	if not root or not root.Parent then return {} end
	local allNpcs = getNPCs(nil, now)
	local nearby = {}
	local maxDist = radius or ENEMY_ATTACK_RADIUS

	for _, npc in ipairs(allNpcs) do
		local okNpc, hum, hrp = isValidAliveNpc(npc, nil)
		if okNpc and hum and hum.Health > 0 and hrp then
			local dist = (hrp.Position - root.Position).Magnitude
			if dist <= maxDist then
				table.insert(nearby, {
					model = npc,
					hum = hum,
					hrp = hrp,
					dist = dist
				})
			end
		end
	end

	table.sort(nearby, function(a, b)
		return a.dist < b.dist
	end)

	return nearby
end

local function performAutoAttack(char, root, now)
	if not state.autoAttack or not char or not root or not root.Parent then return false end
	if (now - lastAttack) < (state.attackCooldown or 0.06) then return false end

	local nearby = getNearbyHostileNpcs(root, ENEMY_ATTACK_RADIUS, now)
	if #nearby == 0 then
		return false
	end

	lastAttack = now
	equipPreferredWeapon(char)

	-- Поворачиваем персонажа к ближайшему врагу в радиусе, чтобы удар не уходил в пустоту
	local closestHrp = nearby[1].hrp
	if closestHrp and closestHrp.Parent then
		local lookTarget = Vector3.new(closestHrp.Position.X, root.Position.Y, closestHrp.Position.Z)
		if (lookTarget - root.Position).Magnitude > 0.1 then
			root.CFrame = CFrame.new(root.Position, lookTarget)
		end
	end

	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped then
		pcall(function()
			equipped:Activate()
		end)
	end

	return true
end
