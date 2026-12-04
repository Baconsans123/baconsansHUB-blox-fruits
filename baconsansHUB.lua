local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- Если GRP_Esp_Esp ещё не создана (например, запуск отдельным loadstring), создаём резервную панель
local TargetGroup = GRP_Esp_Esp
if not TargetGroup then
	local pGui = LocalPlayer:WaitForChild("PlayerGui")
	local old = pGui:FindFirstChild("StandaloneFruitEspUI")
	if old then old:Destroy() end

	local sg = Instance.new("ScreenGui")
	sg.Name = "StandaloneFruitEspUI"
	sg.ResetOnSpawn = false
	sg.Parent = pGui

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 240, 0, 230)
	frame.Position = UDim2.new(0, 20, 0.5, -115)
	frame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = sg
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = frame

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = frame

	local FallbackGroup = {}

	function FallbackGroup:AddToggle(_, opts)
		local state = opts.Default or false
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 30)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = frame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		local function refresh()
			btn.BackgroundColor3 = state and Color3.fromRGB(46, 139, 87) or Color3.fromRGB(42, 46, 56)
			btn.Text = string.format("%s: %s", opts.Text, state and "ON" or "OFF")
		end
		refresh()

		btn.MouseButton1Click:Connect(function()
			state = not state
			refresh()
			if opts.Callback then
				task.spawn(opts.Callback, state)
			end
		end)
		if state and opts.Callback then
			task.spawn(opts.Callback, state)
		end
		return { Value = state }
	end

	function FallbackGroup:AddSlider(_, opts)
		local val = opts.Default or opts.Min or 100
		local minV = opts.Min or 50
		local maxV = opts.Max or 500
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 30)
		btn.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = frame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		local function refresh()
			btn.Text = string.format("%s: %d (+25)", opts.Text, val)
		end
		refresh()

		btn.MouseButton1Click:Connect(function()
			val = val + 25
			if val > maxV then val = minV end
			refresh()
			if opts.Callback then
				task.spawn(opts.Callback, val)
			end
		end)
		return { Value = val }
	end

	function FallbackGroup:AddButton(opts)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 30)
		btn.BackgroundColor3 = Color3.fromRGB(65, 110, 195)
		btn.Text = opts.Text or "Button"
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Parent = frame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		btn.MouseButton1Click:Connect(function()
			if opts.Func then
				task.spawn(opts.Func)
			end
		end)
	end

	function FallbackGroup:AddDropdown(_, opts)
		local values = opts.Values or { "Nearest" }
		local idx = (type(opts.Default) == "number") and opts.Default or 1
		local current = values[idx] or values[1]

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 30)
		btn.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 11
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Text = (opts.Text or "Fruit") .. ": " .. tostring(current)
		btn.Parent = frame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

		btn.MouseButton1Click:Connect(function()
			if #values == 0 then return end
			idx = (idx % #values) + 1
			current = values[idx]
			btn.Text = (opts.Text or "Fruit") .. ": " .. tostring(current)
			if opts.Callback then
				task.spawn(opts.Callback, current)
			end
		end)

		local obj = {}
		function obj:SetValues(newVals)
			values = newVals or { "Nearest" }
			idx = 1
			current = values[1]
			btn.Text = (opts.Text or "Fruit") .. ": " .. tostring(current)
			if opts.Callback and current then
				task.spawn(opts.Callback, current)
			end
		end
		return obj
	end

	TargetGroup = FallbackGroup
end

-- Переменные состояния
local DevilFruitESP = false
local AutoTweenFruit = false
local SelectedFruitName = "Nearest (Ближайший)"
local FruitTweenSpeed = 280
local Number = math.random(1000, 9999)

local ActiveTween = nil
local NoclipConn = nil

local function isDevilFruitObj(v1)
	if not v1 or not v1.Parent then return false end
	if not (v1:IsA("Tool") or v1:IsA("Model")) then return false end

	local handle = v1:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return false end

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

local function DevEsp()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")

	for _, v1 in next, Workspace:GetChildren() do
		pcall(function()
			if isDevilFruitObj(v1) then
				local handle = v1.Handle
				local espName = "NameEsp" .. Number
				local dist = hrp and math.floor((handle.Position - hrp.Position).Magnitude) or 0
				local clean = getCleanFruitName(v1)
				local displayText = string.format("%s [ %dm ]", clean, dist)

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
						label.TextColor3 = (SelectedFruitName == clean)
							and Color3.fromRGB(80, 255, 170)
							or Color3.fromRGB(255, 215, 65)
					end
				end
			end
		end)
	end
end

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

TargetGroup:AddToggle("Esp_Fruit", {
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

local initialOptions = { "Nearest (Ближайший)" }
for _, name in ipairs(getFruitNamesList()) do
	table.insert(initialOptions, name)
end

local FruitDropdown = TargetGroup:AddDropdown("Select_Fruit", {
	Values = initialOptions,
	Default = 1,
	Multi = false,
	Text = "Select Fruit",
	Callback = function(val)
		SelectedFruitName = val
	end
})

TargetGroup:AddButton({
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

TargetGroup:AddSlider("Fruit_Fly_Speed", {
	Text = "Fly Speed",
	Default = 280,
	Min = 50,
	Max = 500,
	Rounding = 0,
	Callback = function(val)
		FruitTweenSpeed = val
	end
})

TargetGroup:AddToggle("Tween_Fruit", {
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
