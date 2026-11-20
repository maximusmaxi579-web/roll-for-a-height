-- Hercules' Divine Guardian aura, drawn on every player's screen (so everyone sees everyone's aura).
-- ServerScriptService.HeightAuras gives a Hercules player an invisible "GuardianCore" at the chest (welded, so
-- it follows walking/running/jumping) with the sparkles, wisps and a warm light, and tags their HeightAura model
-- "GuardianAura". This script adds, around that core:
--   * the shield: a luminous layered white-gold shield floating in front of the chest, gently pulsing
--   * the halo: a big circle of golden runes behind the body (two rings turning opposite ways) + soft light rays
--   * a rune circle on the ground, turning slowly
--   * three curved wisps of light orbiting the body (Trails)
--   * golden light shafts rising from the rune circle (Beams)
-- Every piece is non-collidable, anchored and moved locally (one BulkMoveTo per aura), so it never affects
-- movement. When the aura model is removed (new height, death, leaving) everything is destroyed.
-- Settings: ReplicatedStorage.HeightRNG.GuardianAuraConfig.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("GuardianAuraConfig"))

local TEX, COL = CFG.Textures, CFG.Colors
local TAU = math.pi * 2

local folder = Instance.new("Folder")
folder.Name = "GuardianAuraFX"
folder.Parent = workspace.CurrentCamera

-- If the shield texture can't load (e.g. still in moderation), draw a simple shield out of UI frames instead.
local shieldOk = true
task.spawn(function()
	local probe = Instance.new("ImageLabel"); probe.Image = TEX.Shield
	pcall(function()
		ContentProvider:PreloadAsync({ probe }, function(_, status)
			shieldOk = status == Enum.AssetFetchStatus.Success
		end)
	end)
end)

local function part(name, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Massless = true; p.Transparency = 1; p.Size = size
	p.Parent = folder
	return p
end

local function surface(p, face, brightness)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.LightInfluence = 0
	g.Brightness = brightness * CFG.Brightness
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = Vector2.new(512, 512)
	g.ClipsDescendants = true
	g.ZOffset = 0
	g.Parent = p
	return g
end

local function image(parent, tex, size, transparency, color, z)
	local i = Instance.new("ImageLabel")
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position = UDim2.fromScale(0.5, 0.5)
	i.Size = UDim2.fromScale(size, size)
	i.BackgroundTransparency = 1
	i.Image = tex
	i.ImageTransparency = transparency or 0
	i.ImageColor3 = color or Color3.new(1, 1, 1)
	i.ZIndex = z or 1
	i.Parent = parent
	return i
end

-- fallback shield made of frames (top block + pointed bottom), three nested layers
local function frameShield(parent)
	local layers = { { 0.62, COL.Gold, 0.35 }, { 0.54, COL.Pale, 0.15 }, { 0.46, COL.White, 0 } }
	for i, L in ipairs(layers) do
		local s, c, t = L[1], L[2], L[3]
		local top = Instance.new("Frame")
		top.AnchorPoint = Vector2.new(0.5, 0); top.Position = UDim2.fromScale(0.5, 0.5 - s * 0.55)
		top.Size = UDim2.fromScale(s, s * 0.6); top.BackgroundColor3 = c; top.BackgroundTransparency = t; top.BorderSizePixel = 0
		top.ZIndex = 3 + i; top.Parent = parent
		local tip = Instance.new("Frame")
		tip.AnchorPoint = Vector2.new(0.5, 0.5); tip.Position = UDim2.fromScale(0.5, 0.5 + s * 0.05)
		tip.Size = UDim2.fromScale(s * 0.707, s * 0.707); tip.Rotation = 45
		tip.BackgroundColor3 = c; tip.BackgroundTransparency = t; tip.BorderSizePixel = 0; tip.ZIndex = 3 + i; tip.Parent = parent
	end
end

local auras = {} -- HeightAura model -> state

local function build(model, core)
	local bodyH = model:GetAttribute("GuardianH") or 5
	local H = bodyH * CFG.Size -- sizes of the effects
	local st = { model = model, core = core, H = H, bodyH = bodyH, t = math.random() * 10 }
	st.parts, st.cfs = {}, {}

	-- halo of runes behind the body (front and back faces, so it shows from both sides)
	local D = H * CFG.HaloDiameter
	st.halo = part("GuardianHalo", Vector3.new(D, D, 0.05))
	st.haloImgs = {}
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local g = surface(st.halo, face, 1.8)
		local rays = image(g, TEX.Rays, 0.95, 0.45, COL.Pale, 1)
		local outer = image(g, TEX.Runes, 1, 0, COL.Pale, 2)
		local inner = image(g, TEX.Runes, 0.6, 0.25, COL.Gold, 2)
		table.insert(st.haloImgs, { rays = rays, outer = outer, inner = inner })
	end

	-- the shield, in front of the chest (the focal point: brightest thing in the aura)
	local S = H * CFG.ShieldSize -- (CFG.Size is already applied through H)
	st.shield = part("GuardianShield", Vector3.new(S, S, 0.05))
	local sg = surface(st.shield, Enum.NormalId.Front, 2.6)
	st.shieldGui = sg
	st.shieldGlow = image(sg, TEX.Glow, 1, 0.35, COL.Pale, 1)
	if shieldOk then
		st.shieldImg = image(sg, TEX.Shield, 0.92, 0, Color3.new(1, 1, 1), 2)
	else
		frameShield(sg)
	end
	-- rune circle on the ground, with light shafts rising from it
	local F = H * CFG.FloorDiameter
	st.floor = part("GuardianFloor", Vector3.new(F, 0.05, F))
	local fg = surface(st.floor, Enum.NormalId.Top, 1.6)
	st.floorImg = image(fg, TEX.Runes, 0.92, 0.3, COL.Gold, 1)
	st.beams = {}
	for k = 0, 3 do
		local a = (0.15 + k * 0.233) * math.pi -- behind the body only (+Z), so the shafts never cover the character
		local r = F * 0.42
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r); a0.Parent = st.floor
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(math.cos(a) * r * 0.8, H * 0.85, math.sin(a) * r * 0.8); a1.Parent = st.floor
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.Color = ColorSequence.new(COL.Pale, COL.Gold)
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
		b.Width0, b.Width1 = H * 0.06, H * 0.01
		b.LightEmission = 1; b.LightInfluence = 0; b.FaceCamera = true; b.Segments = 4
		b.Brightness = 1.5 * CFG.Brightness
		b.Parent = st.floor
		st.beams[k + 1] = b
	end
	-- (no aura under anyone's feet: the rune circle and its light shafts are switched off)
	fg.Enabled = false
	for _, b in ipairs(st.beams) do b.Enabled = false end

	-- three curved wisps of light orbiting the body
	st.wisps = {}
	for k = 1, 3 do
		local w = part("GuardianWisp", Vector3.one * H * 0.02)
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, H * 0.006, 0); a0.Parent = w
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -H * 0.006, 0); a1.Parent = w
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(COL.White, COL.Gold)
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
		tr.Lifetime = 0.7; tr.LightEmission = 1; tr.LightInfluence = 0; tr.FaceCamera = true
		tr.Brightness = 2 * CFG.Brightness
		tr.Parent = w
		st.wisps[k] = { part = w, phase = (k - 1) / 3 * TAU, tilt = 0.35 + 0.25 * k, speed = 1.6 + 0.35 * k, r = H * (0.36 + 0.04 * k) }
	end
	return st
end

local function destroy(st)
	for _, p in ipairs({ st.halo, st.shield, st.floor }) do p:Destroy() end
	for _, w in ipairs(st.wisps) do w.part:Destroy() end
end

local function add(model)
	if auras[model] then return end
	local core = model:WaitForChild("GuardianCore", 5)
	if not core or not model.Parent or auras[model] then return end
	auras[model] = build(model, core)
end

local function remove(model)
	local st = auras[model]
	if st then destroy(st); auras[model] = nil end
end

local function setShown(st, on)
	if st.shown == on then return end
	st.shown = on
	for _, p in ipairs({ st.halo, st.shield }) do -- (not the floor: no aura under anyone's feet)
		for _, g in ipairs(p:GetChildren()) do
			if g:IsA("SurfaceGui") then g.Enabled = on elseif g:IsA("Beam") then g.Enabled = on end
		end
	end
	for _, w in ipairs(st.wisps) do w.part.Trail.Enabled = on end
end

local parts, cfs = {}, {}
RunService.RenderStepped:Connect(function(dt)
	local camPos = workspace.CurrentCamera.CFrame.Position
	local spd = CFG.AnimationSpeed
	table.clear(parts); table.clear(cfs)
	for model, st in pairs(auras) do
		local core = st.core
		if not model.Parent or not core.Parent then
			remove(model)
			continue
		end
		local pos = core.Position
		local near = (pos - camPos).Magnitude < CFG.MaxDrawDistance
		setShown(st, near)
		if not near then continue end
		st.t += dt * spd
		local t, H = st.t, st.H
		-- face the way the character faces, but stay upright (no wobble from the walk animation)
		local look = core.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
		local base = CFrame.lookAt(pos, pos + flat.Unit)
		local bob = math.sin(t * 1.6) * H * 0.008

		local B = st.bodyH -- placement follows the real body; sizes follow H (body height x Size)
		table.insert(parts, st.halo); table.insert(cfs, base * CFrame.new(0, B * CFG.HaloLift + bob, B * CFG.HaloBehind))
		table.insert(parts, st.shield); table.insert(cfs, base * CFrame.new(0, bob * 1.5, -B * CFG.ShieldForward))
		table.insert(parts, st.floor); table.insert(cfs, base * CFrame.new(0, -B * CFG.ChestHeight + 0.05, 0))

		-- turning runes and rays (continuous, never reset)
		for _, set in ipairs(st.haloImgs) do
			set.outer.Rotation = (t * 6) % 360
			set.inner.Rotation = (-t * 10) % 360
			set.rays.Rotation = (t * 2.5) % 360
			set.rays.ImageTransparency = 0.45 + 0.12 * math.sin(t * 0.9)
		end
		st.floorImg.Rotation = (t * 4) % 360

		-- the shield's gentle pulse
		local pulse = 0.5 + 0.5 * math.sin(t * 2.2)
		st.shieldGui.Brightness = (1.5 + 0.45 * pulse) * CFG.Brightness
		st.shieldGlow.ImageTransparency = 0.72 - 0.18 * pulse
		st.shieldGlow.Size = UDim2.fromScale(0.85 + 0.1 * pulse, 0.85 + 0.1 * pulse)
		if st.shieldImg then st.shieldImg.Size = UDim2.fromScale(0.9 + 0.025 * pulse, 0.9 + 0.025 * pulse) end

		-- wisps: tilted elliptical orbits round the body at different heights and speeds
		for _, w in ipairs(st.wisps) do
			local a = w.phase + t * w.speed
			local y = math.sin(a * 0.5 + w.phase) * H * 0.28
			local p = Vector3.new(math.cos(a) * w.r, y + math.sin(a) * w.r * math.sin(w.tilt) * 0.5, math.sin(a) * w.r * math.cos(w.tilt))
			table.insert(parts, w.part); table.insert(cfs, base * CFrame.new(p))
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)

CollectionService:GetInstanceAddedSignal("GuardianAura"):Connect(function(m) task.spawn(add, m) end)
CollectionService:GetInstanceRemovedSignal("GuardianAura"):Connect(remove)
for _, m in ipairs(CollectionService:GetTagged("GuardianAura")) do task.spawn(add, m) end
