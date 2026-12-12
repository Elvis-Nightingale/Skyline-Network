local SN = loadstring(game:HttpGet("https://raw.githubusercontent.com/Elvis-Nightingale/Skyline-Network/refs/heads/main/uitest.luau"))()

local CS = game:GetService("CollectionService")
local lp = game:GetService("Players").LocalPlayer

local Net
local function net()
	if Net and Net.RE and Net.RE.Parent then return Net end
	for _, t in ipairs(getgc(true)) do
		if type(t) == "table" and rawget(t, "InvokeServer") and rawget(t, "FireServer") and typeof(rawget(t, "RE")) == "Instance" then
			Net = t
			return t
		end
	end
end

local function root()
	local c = lp.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 0 then return c:FindFirstChild("HumanoidRootPart"), h, c end
end

local function camp(name)
	local s = workspace:FindFirstChild("SpawnIsland")
	if not s then return end
	if name == "Grinder" then
		local g = s:FindFirstChild("Grinder")
		return g and g:FindFirstChild("Collection")
	end
	return s:FindFirstChild("Dropper")
end

-- only one action may move the character at a time
local busy = false
local function locked(fn)
	while busy do task.wait(0.1) end
	busy = true
	local ok, res = pcall(fn)
	busy = false
	if not ok then warn("[SN] " .. tostring(res)) end
	return ok and res
end

local function goTo(cf)
	local hrp = root()
	if hrp then hrp.CFrame = cf hrp.AssemblyLinearVelocity = Vector3.zero end
end

local skip = setmetatable({}, { __mode = "k" })

local function items(filter, from, minDist)
	local out = {}
	for _, m in ipairs(CS:GetTagged("Interactable")) do
		if m:IsA("Model") and m:IsDescendantOf(workspace) and m.PrimaryPart and m:GetAttribute("Item")
			and (skip[m] or 0) < os.clock() and filter(m) then
			local d = (m.PrimaryPart.Position - from).Magnitude
			if d > minDist then table.insert(out, { m = m, d = d }) end
		end
	end
	table.sort(out, function(a, b) return a.d < b.d end)
	return out
end

local function grab(m, dest)
	return locked(function()
		local hrp = root()
		local n = net()
		local p = m.PrimaryPart
		if not (hrp and n and p and m.Parent) then return false end
		local home = hrp.CFrame
		goTo(p.CFrame + Vector3.new(0, 5, 0))
		task.wait(0.7)
		local got = false
		local ok, err = pcall(function()
			got = n:InvokeServer("AttemptDrag", p)
			if not got then return end
			p.Anchored = false
			local t = os.clock()
			while isnetworkowner and not isnetworkowner(p) and os.clock() - t < 1.5 do task.wait(0.05) end
			goTo(dest + Vector3.new(0, 7, 5))
			for _ = 1, 6 do
				if p.Parent ~= m or m.Parent.Name == "Grinding" then break end
				m:PivotTo(dest)
				p.AssemblyLinearVelocity = Vector3.new(0, -2, 0)
				task.wait(0.1)
			end
			n:FireServer("GiveUpOwnership", p, Vector3.new(0, -5, 0))
			task.wait(0.3)
		end)
		goTo(home)
		if not ok then warn("[SN] grab: " .. tostring(err)) end
		skip[m] = os.clock() + (got and 8 or 30)
		task.wait(0.15)
		return got and (not m.Parent or m.Parent.Name == "Grinding" or (p.Position - dest.Position).Magnitude < 20) or false
	end)
end

local function jitter()
	return Vector3.new(math.random(-20, 20) / 10, 0, math.random(-20, 20) / 10)
end

local categories = {
	["Fuel"] = function(m) return m:GetAttribute("BonfireFuel") end,
	["Scrap / Resources"] = function(m) return m:GetAttribute("Resource") end,
	["Food"] = function(m) return m:GetAttribute("Food") end,
	["Ammo / Consumables"] = function(m) return m:GetAttribute("Consumable") end,
	["O2 Tanks"] = function(m) return m:GetAttribute("Item") == "O2 Tank" end,
}

local Window = SN:CreateWindow({ Title = "100 Days at Sea", Subtitle = "Skyline Network", ConfigFolder = "DaysAtSeaHub", Theme = {
	Background = Color3.fromRGB(12, 20, 38), Sidebar = Color3.fromRGB(16, 27, 50),
	Element = Color3.fromRGB(24, 40, 72), ElementHover = Color3.fromRGB(32, 53, 94), Well = Color3.fromRGB(9, 15, 29),
	Text = Color3.fromRGB(232, 240, 255), SubText = Color3.fromRGB(150, 176, 216),
	Accent = Color3.fromRGB(56, 139, 253), Switch = Color3.fromRGB(56, 139, 253),
} })

---------------- Bring ----------------
local Bring = Window:CreateTab({ Name = "Bring", Icon = "package" })
local amount, chosen = 10, nil
local stopBring = 0

local function bring(filter)
	local hrp = root()
	if not hrp then return end
	stopBring += 1
	local run = stopBring
	local dest = hrp.CFrame * CFrame.new(0, 2, -6)
	local count = 0
	for _, e in ipairs(items(filter, dest.Position, 10)) do
		if count >= amount or run ~= stopBring then break end
		if grab(e.m, dest + jitter()) then count += 1 end
	end
	SN:Notify({ Title = "Bring", Content = "Brought " .. count .. " item(s)", Duration = 3 })
end

Bring:CreateSlider({ Name = "Max items per bring", Min = 1, Max = 50, Default = 10, Step = 1, Callback = function(v) amount = v end })
for _, name in ipairs({ "Fuel", "Scrap / Resources", "Food", "Ammo / Consumables", "O2 Tanks" }) do
	Bring:CreateButton({ Name = "Bring " .. name, Callback = function() bring(categories[name]) end })
end

local function itemNames()
	local set, list = {}, {}
	for _, e in ipairs(items(function() return true end, Vector3.zero, -1)) do
		local n = e.m:GetAttribute("Item")
		if not set[n] then set[n] = true table.insert(list, n) end
	end
	table.sort(list)
	return list
end
local names = itemNames()
chosen = names[1]
local drop = Bring:CreateDropdown({ Name = "Specific item", Options = names, Default = chosen, Callback = function(v) chosen = v end })
Bring:CreateButton({ Name = "Bring chosen item", Callback = function()
	bring(function(m) return m:GetAttribute("Item") == chosen end)
end })
Bring:CreateButton({ Name = "Refresh item list", Callback = function() drop:Refresh(itemNames(), true) end })
Bring:CreateButton({ Name = "Stop bringing", Callback = function() stopBring += 1 end })

---------------- Farm ----------------
local Farm = Window:CreateTab({ Name = "Farm", Icon = "axe" })

local function feeder(label, target, offset, filter)
	Farm:CreateToggle({ Name = label, Flag = label, Callback = function(on, active)
		while active() do
			local part = camp(target)
			if part then
				local dest = CFrame.new(part.Position + Vector3.new(0, offset, 0))
				local list = items(filter, part.Position, 20)
				if list[1] then grab(list[1].m, dest) end
			end
			task.wait(0.6)
		end
	end })
end
feeder("Auto fuel bonfire", "Bonfire", 6, categories["Fuel"])
feeder("Auto grind scrap", "Grinder", 1, function(m)
	return m:GetAttribute("Resource") and not m:GetAttribute("BonfireFuel")
end)

local tried = setmetatable({}, { __mode = "k" })
Farm:CreateToggle({ Name = "Auto open chests", Flag = "Chests", Callback = function(on, active)
	while active() do
		local hrp = root()
		local folder = workspace:FindFirstChild("Chests")
		local best, bd
		if hrp and folder then
			for _, c in ipairs(folder:GetChildren()) do
				if not tried[c] and not c:GetAttribute("Opened" .. lp.Name) then
					local d = (c:GetPivot().Position - hrp.Position).Magnitude
					if not bd or d < bd then best, bd = c, d end
				end
			end
		end
		if best then
			tried[best] = true
			locked(function()
				local r = root()
				if not r then return end
				local home = r.CFrame
				r.CFrame = best:GetPivot() + Vector3.new(0, 5, 0)
				task.wait(0.6)
				pcall(getrenv()._G.OpenChest, best)
				task.wait(0.4)
				local now = root()
				if now then now.CFrame = home now.AssemblyLinearVelocity = Vector3.zero end
			end)
		end
		task.wait(1)
	end
end })

local range, stepUp = 18, true
local function melee(char)
	local held = char:FindFirstChildOfClass("Tool")
	if held and held.Name ~= "Harpoon" and held:GetAttribute("Damage") then return held end
	local t = lp.Backpack:FindFirstChild("Hatchet")
	if not t then
		for _, x in ipairs(lp.Backpack:GetChildren()) do
			if x.Name ~= "Harpoon" and x:GetAttribute("Damage") then t = x break end
		end
	end
	return t
end
local function nearestEnemy(from)
	local folder = workspace:FindFirstChild("CreatureContainer")
	local best, bd
	for _, c in ipairs(folder and folder:GetChildren() or {}) do
		local hp = c:FindFirstChild("Health")
		if c.Name ~= "Seagull" and hp and hp.Value > 0 then
			local cf, size = c:GetBoundingBox()
			local d = (cf.Position - from).Magnitude - math.max(size.X, size.Z) / 2
			if d <= range and (not bd or d < bd) then best, bd = c, d end
		end
	end
	return best
end
Farm:CreateToggle({ Name = "Kill aura (auto equips Hatchet)", Flag = "Aura", Callback = function(on, active)
	while active() do
		local hrp, hum, char = root()
		local enemy = hrp and not busy and nearestEnemy(hrp.Position)
		if enemy then
			local tool = melee(char)
			if tool then
				if tool.Parent ~= char then hum:EquipTool(tool) task.wait(0.5) end
				local pos = enemy:GetPivot().Position
				-- the Hatchet only reaches a few studs, so step up to the enemy first
				local off = Vector3.new(hrp.Position.X - pos.X, 0, hrp.Position.Z - pos.Z)
				off = off.Magnitude > 0.1 and off.Unit or Vector3.zAxis
				local at = stepUp and (pos + off * 4 + Vector3.new(0, 1, 0)) or hrp.Position
				local face = Vector3.new(pos.X, at.Y, pos.Z)
				if not busy and (face - at).Magnitude > 0.1 then
					goTo(CFrame.lookAt(at, face))
					task.wait(0.1)
					tool:Activate()
				end
			end
		end
		task.wait(0.5)
	end
end })
Farm:CreateToggle({ Name = "Aura steps up to enemy", Flag = "StepUp", Default = true, Callback = function(on) stepUp = on end })
Farm:CreateSlider({ Name = "Kill aura range", Min = 8, Max = 30, Default = 18, Step = 1, Suffix = " studs", Callback = function(v) range = v end })

local Surv = Window:CreateTab({ Name = "Survival", Icon = "heart" })
local eatAt, o2At, hpAt = 60, 50, 35

local function consume(filter, remote)
	local hrp = root()
	if not hrp then return false end
	local e = items(filter, hrp.Position, -1)[1]
	if not e then return false end
	local m = e.m
	if e.d > 10 and not grab(m, hrp.CFrame * CFrame.new(0, 1, -4)) then return false end
	local n = net()
	if n and m.Parent then
		n:FireServer(remote, m.Name)
		skip[m] = os.clock() + 8
		return true
	end
	return false
end

Surv:CreateToggle({ Name = "Auto eat", Flag = "Eat", Callback = function(on, active)
	while active() do
		if (lp:GetAttribute("Food") or 100) < eatAt then consume(categories["Food"], "Eat") end
		task.wait(2)
	end
end })
Surv:CreateSlider({ Name = "Eat when food below", Min = 10, Max = 95, Default = 60, Step = 5, Callback = function(v) eatAt = v end })

Surv:CreateToggle({ Name = "Auto oxygen tank", Flag = "O2", Callback = function(on, active)
	while active() do
		if (lp:GetAttribute("O2") or 100) < o2At then consume(categories["O2 Tanks"], "EquipO2") end
		task.wait(2)
	end
end })
Surv:CreateSlider({ Name = "Use tank when O2 below", Min = 10, Max = 90, Default = 50, Step = 5, Callback = function(v) o2At = v end })

local function toCamp()
	local hrp = root()
	local part = camp("Bonfire")
	if hrp and part then
		hrp.CFrame = CFrame.new(part.Position + Vector3.new(10, 6, 0))
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
end
Surv:CreateToggle({ Name = "Flee to camp on low health", Flag = "Flee", Callback = function(on, active)
	while active() do
		local _, hum = root()
		if hum and hum.Health < hpAt then locked(toCamp) task.wait(5) end
		task.wait(0.3)
	end
end })
Surv:CreateSlider({ Name = "Flee when health below", Min = 10, Max = 80, Default = 35, Step = 5, Callback = function(v) hpAt = v end })
Surv:CreateButton({ Name = "Teleport to camp", Callback = function() locked(toCamp) end })

---------------- Visuals ----------------
local Vis = Window:CreateTab({ Name = "ESP", Icon = "eye" })
local function esp(label, colour, get)
	local tags = {}
	Vis:CreateToggle({ Name = label, Flag = label, Callback = function(on, active)
		while active() do
			local seen = {}
			local hrp = root()
			for _, e in ipairs(get()) do
				local obj, text = e[1], e[2]
				local part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
				if part and hrp then
					seen[obj] = true
					local g = tags[obj]
					if not g or not g.Parent then
						g = Instance.new("BillboardGui")
						g.AlwaysOnTop = true
						g.ResetOnSpawn = false
						g.Size = UDim2.fromOffset(120, 18)
						g.MaxDistance = 600
						local t = Instance.new("TextLabel")
						t.Size = UDim2.fromScale(1, 1)
						t.BackgroundTransparency = 1
						t.TextColor3 = colour
						t.TextStrokeTransparency = 0.3
						t.TextSize = 13
						t.Font = Enum.Font.GothamBold
						t.Parent = g
						g.Parent = lp.PlayerGui
						tags[obj] = g
					end
					g.Adornee = part
					g.TextLabel.Text = text .. " [" .. math.floor((part.Position - hrp.Position).Magnitude) .. "]"
				end
			end
			for obj, g in pairs(tags) do
				if not seen[obj] then g:Destroy() tags[obj] = nil end
			end
			task.wait(1)
		end
		if not on then
			for _, g in pairs(tags) do g:Destroy() end
			table.clear(tags)
		end
	end })
end
esp("Chest ESP", Color3.fromRGB(255, 210, 70), function()
	local out = {}
	local f = workspace:FindFirstChild("Chests")
	for _, c in ipairs(f and f:GetChildren() or {}) do
		if not c:GetAttribute("Opened" .. lp.Name) then table.insert(out, { c, "Chest" }) end
	end
	return out
end)
esp("Creature ESP", Color3.fromRGB(255, 80, 80), function()
	local out = {}
	local f = workspace:FindFirstChild("CreatureContainer")
	for _, c in ipairs(f and f:GetChildren() or {}) do
		if c.Name ~= "Seagull" then table.insert(out, { c, c.Name }) end
	end
	return out
end)
esp("Food ESP", Color3.fromRGB(110, 230, 120), function()
	local out = {}
	for _, e in ipairs(items(categories["Food"], Vector3.zero, -1)) do table.insert(out, { e.m, e.m:GetAttribute("Item") }) end
	return out
end)

local Run = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Me = Window:CreateTab({ Name = "Player", Icon = "person-standing" })
local speed, jump, flySpeed, fov = 32, 20, 50, 90

local function hook(name, signal, step, undo)
	local conn
	Me:CreateToggle({ Name = name, Flag = name, Callback = function(on)
		if conn then conn:Disconnect() conn = nil end
		if on then conn = signal:Connect(step) elseif undo then undo() end
	end })
end
local function humanoid()
	local _, h = root()
	return h
end

-- the game resets WalkSpeed every frame, so it is set again just before physics
hook("Walk speed", Run.Stepped, function()
	local h = humanoid()
	if h then h.WalkSpeed = speed end
end, function()
	local h = humanoid()
	if h then h.WalkSpeed = 16 end
end)
Me:CreateSlider({ Name = "Speed", Min = 16, Max = 80, Default = 32, Step = 2, Callback = function(v) speed = v end })

hook("Jump height", Run.Stepped, function()
	local h = humanoid()
	if h then h.UseJumpPower = false h.JumpHeight = jump end
end, function()
	local h = humanoid()
	if h then h.JumpHeight = 7.2 end
end)
Me:CreateSlider({ Name = "Height", Min = 8, Max = 80, Default = 20, Step = 2, Suffix = " studs", Callback = function(v) jump = v end })

hook("Infinite jump", UIS.JumpRequest, function()
	local h = humanoid()
	if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

local solid = {}
hook("Noclip", Run.Stepped, function()
	local _, _, char = root()
	for _, p in ipairs(char and char:GetDescendants() or {}) do
		if p:IsA("BasePart") and p.CanCollide then solid[p] = true p.CanCollide = false end
	end
end, function()
	for p in pairs(solid) do p.CanCollide = true end
	table.clear(solid)
end)

hook("Fly (jump to rise)", Run.Heartbeat, function(dt)
	local hrp, h = root()
	if not hrp or busy then return end
	local cam = workspace.CurrentCamera
	local look, right = cam.CFrame.LookVector, cam.CFrame.RightVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local dir = Vector3.zero
	if flat.Magnitude > 0 then
		dir = look * h.MoveDirection:Dot(flat.Unit) + right * h.MoveDirection:Dot(right)
	end
	if h.Jump or UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
	hrp.AssemblyLinearVelocity = dir * flySpeed + Vector3.new(0, workspace.Gravity * dt, 0)
end)
Me:CreateSlider({ Name = "Fly speed", Min = 20, Max = 120, Default = 50, Step = 5, Callback = function(v) flySpeed = v end })

hook("Custom field of view", Run.RenderStepped, function()
	workspace.CurrentCamera.FieldOfView = fov
end, function()
	workspace.CurrentCamera.FieldOfView = 70
end)
Me:CreateSlider({ Name = "Field of view", Min = 60, Max = 120, Default = 90, Step = 5, Callback = function(v) fov = v end })

local old
hook("Fullbright", Run.RenderStepped, function()
	old = old or { Lighting.Brightness, Lighting.Ambient, Lighting.FogEnd, Lighting.ClockTime }
	Lighting.Brightness, Lighting.Ambient, Lighting.FogEnd, Lighting.ClockTime = 2, Color3.fromRGB(180, 180, 180), 1e6, 14
end, function()
	if old then Lighting.Brightness, Lighting.Ambient, Lighting.FogEnd, Lighting.ClockTime = table.unpack(old) old = nil end
end)
