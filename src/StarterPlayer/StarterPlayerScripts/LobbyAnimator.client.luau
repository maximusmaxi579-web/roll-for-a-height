-- Client-side ambient animation for Sky Islands: flowing waterfall, drifting clouds, birds.
local RunService = game:GetService("RunService")
local lobby = workspace:WaitForChild("Lobby", 30)
local t0 = os.clock()

-- sky clouds drift
local clouds = {}
local sky = lobby:WaitForChild("SkyClouds", 30)
if sky then
	for _, c in ipairs(sky:GetChildren()) do table.insert(clouds, { m = c, base = c:GetPivot() }) end
end

-- waterfall: scroll the water texture downward (the island streams in, so look it up again until found)
local fallTex = {}
local function findFalls()
	local island = lobby:FindFirstChild("FloatingIsland")
	local falls = island and island:FindFirstChild("Waterfall")
	if not falls then return end
	table.clear(fallTex)
	for _, d in ipairs(falls:GetDescendants()) do
		if d:IsA("Texture") and d.Name == "FallTex" then table.insert(fallTex, { tex = d, speed = 26 + (d.StudsPerTileU < 6 and 8 or 0) }) end
	end
end
task.spawn(function()
	while true do
		findFalls()
		task.wait(#fallTex > 0 and 15 or 2)
	end
end)

-- blocky birds circling above the island
local birds = {}
local CENTER = Vector3.new(45, 0, -20)
local birdFolder = Instance.new("Folder"); birdFolder.Name = "Birds"; birdFolder.Parent = workspace.CurrentCamera
local function mk(size, color, parent)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CastShadow = false
	p.Size = size; p.Color = color; p.Material = Enum.Material.SmoothPlastic; p.Parent = parent; return p
end
for i = 1, 7 do
	local m = Instance.new("Model"); m.Name = "Bird"
	local body = mk(Vector3.new(1.2, 1, 2.4), Color3.fromRGB(245, 245, 250), m)
	local head = mk(Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(245, 245, 250), m)
	local beak = mk(Vector3.new(0.4, 0.3, 0.6), Color3.fromRGB(255, 170, 40), m)
	local wl = mk(Vector3.new(2.6, 0.2, 1.2), Color3.fromRGB(220, 225, 235), m)
	local wr = mk(Vector3.new(2.6, 0.2, 1.2), Color3.fromRGB(220, 225, 235), m)
	m.Parent = birdFolder
	table.insert(birds, { body = body, head = head, beak = beak, wl = wl, wr = wr,
		radius = 60 + math.random() * 70, height = 175 + math.random() * 40,
		speed = (0.08 + math.random() * 0.06) * (math.random() < 0.5 and 1 or -1), phase = math.random() * math.pi * 2 })
end

RunService.RenderStepped:Connect(function()
	local t = os.clock() - t0
	for _, c in ipairs(clouds) do
		local x = ((c.base.X + t * 3 + 600) % 1200) - 600
		c.m:PivotTo(c.base - c.base.Position + Vector3.new(x, c.base.Y, c.base.Z))
	end
	for _, f in ipairs(fallTex) do
		if f.tex.Parent then f.tex.OffsetStudsV = -(t * f.speed) % f.tex.StudsPerTileV end
	end
	for _, b in ipairs(birds) do
		local a = t * b.speed + b.phase
		local pos = CENTER + Vector3.new(math.cos(a) * b.radius, b.height + math.sin(t * 0.7 + b.phase) * 6, math.sin(a) * b.radius)
		local a2 = a + 0.01 * math.sign(b.speed)
		local nxt = CENTER + Vector3.new(math.cos(a2) * b.radius, pos.Y - CENTER.Y, math.sin(a2) * b.radius)
		local cf = CFrame.lookAt(pos, nxt)
		local flap = math.sin(t * 10 + b.phase) * 0.6
		b.body.CFrame = cf
		b.head.CFrame = cf * CFrame.new(0, 0.5, -1.4)
		b.beak.CFrame = cf * CFrame.new(0, 0.4, -2.1)
		b.wl.CFrame = cf * CFrame.new(-0.6, 0.2, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(-1.3, 0, 0)
		b.wr.CFrame = cf * CFrame.new(0.6, 0.2, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(1.3, 0, 0)
	end
end)
