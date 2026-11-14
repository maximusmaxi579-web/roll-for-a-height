-- Client-side ambient animation for the sky lobby
local RunService = game:GetService("RunService")
local lobby = workspace:WaitForChild("Lobby", 30)
local t0 = os.clock()

local items = {}
local function addBob(obj, amp, speed)
	local base = obj:IsA("Model") and obj:GetPivot() or obj.CFrame
	table.insert(items, {obj = obj, base = base, amp = amp, speed = speed, phase = math.random() * math.pi * 2})
end

-- floating rocks and islets bob
for _, r in ipairs(lobby:WaitForChild("FloatingRocks", 30):GetChildren()) do
	addBob(r, 1 + math.random() * 1.5, 0.4 + math.random() * 0.4)
end

-- fountain crystal + orbiters
local fountain = lobby:WaitForChild("Plaza", 30):WaitForChild("Fountain", 30)
local crystal = fountain:WaitForChild("Crystal", 30)
local crystalBase = crystal.Position
local orbiters = {}
for _, o in ipairs(fountain:GetChildren()) do if o.Name == "Orbiter" then table.insert(orbiters, o) end end


-- sky clouds drift
local clouds = {}
for _, c in ipairs(lobby:WaitForChild("SkyClouds", 30):GetChildren()) do
	table.insert(clouds, {m = c, base = c:GetPivot()})
end

-- waterfall streak shimmer
local streaks = {}
for _, s in ipairs(lobby:WaitForChild("Waterfall", 30):GetChildren()) do
	if s.Name == "FallStreak" or s.Name == "Stream" then table.insert(streaks, {p = s, base = s.CFrame, phase = math.random() * 6}) end
end

-- blocky birds
local birds = {}
local birdFolder = Instance.new("Folder"); birdFolder.Name = "Birds"; birdFolder.Parent = lobby
local function mk(size, color, parent)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CastShadow = false
	p.Size = size; p.Color = color; p.Material = Enum.Material.SmoothPlastic; p.Parent = parent; return p
end
for i = 1, 7 do
	local m = Instance.new("Model"); m.Name = "Bird"
	local body = mk(Vector3.new(1.2, 1, 2.4), Color3.fromRGB(245,245,250), m)
	local head = mk(Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(245,245,250), m)
	local beak = mk(Vector3.new(0.4, 0.3, 0.6), Color3.fromRGB(255,170,40), m)
	local wl = mk(Vector3.new(2.6, 0.2, 1.2), Color3.fromRGB(220,225,235), m)
	local wr = mk(Vector3.new(2.6, 0.2, 1.2), Color3.fromRGB(220,225,235), m)
	m.Parent = birdFolder
	table.insert(birds, {body = body, head = head, beak = beak, wl = wl, wr = wr,
		radius = 70 + math.random() * 90, height = 130 + math.random() * 40,
		speed = (0.08 + math.random() * 0.06) * (math.random() < 0.5 and 1 or -1), phase = math.random() * math.pi * 2})
end

RunService.RenderStepped:Connect(function()
	local t = os.clock() - t0
	for _, it in ipairs(items) do
		local off = CFrame.new(0, math.sin(t * it.speed + it.phase) * it.amp, 0) * CFrame.Angles(0, math.sin(t * it.speed * 0.5 + it.phase) * 0.05, 0)
		local cf = it.base * off
		if it.obj:IsA("Model") then it.obj:PivotTo(cf) else it.obj.CFrame = cf end
	end
	crystal.CFrame = CFrame.new(crystalBase + Vector3.new(0, math.sin(t * 1.5) * 0.8, 0)) * CFrame.Angles(math.rad(45), t * 1.2, math.rad(35))
	for i, o in ipairs(orbiters) do
		local a = t * 1.6 + (i / #orbiters) * math.pi * 2
		o.CFrame = CFrame.new(crystalBase + Vector3.new(math.cos(a) * 3.4, math.sin(t * 2 + i) * 0.8, math.sin(a) * 3.4)) * CFrame.Angles(t, t, 0)
	end
	for _, c in ipairs(clouds) do
		local x = ((c.base.X + t * 3 + 600) % 1200) - 600
		c.m:PivotTo(c.base - c.base.Position + Vector3.new(x, c.base.Y, c.base.Z))
	end
	for _, s in ipairs(streaks) do
		s.p.CFrame = s.base * CFrame.new(math.sin(t * 6 + s.phase) * 0.35, 0, 0)
	end
	for _, b in ipairs(birds) do
		local a = t * b.speed + b.phase
		local pos = Vector3.new(math.cos(a) * b.radius, b.height + math.sin(t * 0.7 + b.phase) * 6, math.sin(a) * b.radius)
		local a2 = a + 0.01 * math.sign(b.speed)
		local nxt = Vector3.new(math.cos(a2) * b.radius, pos.Y, math.sin(a2) * b.radius)
		local cf = CFrame.lookAt(pos, nxt)
		local flap = math.sin(t * 10 + b.phase) * 0.6
		b.body.CFrame = cf
		b.head.CFrame = cf * CFrame.new(0, 0.5, -1.4)
		b.beak.CFrame = cf * CFrame.new(0, 0.4, -2.1)
		b.wl.CFrame = cf * CFrame.new(-0.6, 0.2, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(-1.3, 0, 0)
		b.wr.CFrame = cf * CFrame.new(0.6, 0.2, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(1.3, 0, 0)
	end
end)
