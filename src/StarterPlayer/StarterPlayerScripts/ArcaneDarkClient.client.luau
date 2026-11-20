-- ARCANE : DARK aura, drawn on every player's screen (so everyone sees everyone's aura).
-- ServerScriptService.ArcaneDarkAura gives the wearer an invisible "ArcaneCore" at the chest and an "ArcaneGround"
-- disc at the feet (mist, sparks, light), and tags the aura model "ArcaneDarkAura". This script adds, round it:
--   Seal     : a big upright arcane seal behind the body - broken rings, thin violet lines, rune symbols; the outer
--              ring turns, the inner ring breathes. Always on the far side of the body from your camera.
--   Crystals : dark faceted crystals with glowing violet edges orbiting the player, plus one big shard to one side
--   Ground   : thin energy ribbons spiralling up from the feet, and the pulse ring
-- (Behemoth's name above the head uses this aura's lettering: see ArcaneDarkConfig.Title and HeightRNGServer's tag.)
-- Every few seconds a pulse runs from the ground ring, through the seal, out to the crystals.
-- Every piece is local, anchored and non-collidable (moved with one BulkMoveTo per frame), so it never affects
-- the outfit or movement. One RenderStepped loop runs everything; an aura's pieces are destroyed the moment its
-- model goes (unequip, new height, death, respawn, leaving).
-- Settings: ReplicatedStorage.HeightRNG.ArcaneDarkConfig.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("ArcaneDarkConfig"))

local TAG = "ArcaneDarkAura"
local COL = CFG.Colors
local TAU = math.pi * 2
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local PARTICLE_SCALE = MOBILE and CFG.MobileParticleScale or 1
local CRYSTAL_COUNT = MOBILE and CFG.Crystals.MobileCount or CFG.Crystals.Count

local fxRoot = Instance.new("Folder")
fxRoot.Name = "ArcaneDarkFX"
fxRoot.Parent = workspace.CurrentCamera

---------------------------------------------------------------- helpers
local function ui(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local function folder(name, parent) return ui("Folder", { Name = name }, parent) end

local function anchorPart(name, size, parent)
	return ui("Part", { Name = name, Size = size, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		CastShadow = false, Massless = true, Transparency = 1 }, parent)
end

local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end
local function bump(x, w) return math.max(0, 1 - math.abs(x) / w) end

-- a thin straight line centred at (x, y), in fractions of a square container
local function bar(parent, x, y, len, thick, rot, color, transp, z)
	return ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(len, thick),
		Rotation = rot, BackgroundColor3 = color, BackgroundTransparency = transp or 0, BorderSizePixel = 0, ZIndex = z or 2 }, parent)
end

local function line(parent, x1, y1, x2, y2, thick, color, transp, z)
	local dx, dy = x2 - x1, y2 - y1
	return bar(parent, (x1 + x2) / 2, (y1 + y2) / 2, math.sqrt(dx * dx + dy * dy), thick, math.deg(math.atan2(dy, dx)), color, transp, z)
end

-- a broken ring made of short arcs; keep(i) == false leaves a gap
local function ring(parent, r, thick, segments, keep, color, transp, z)
	local len = TAU * r / segments * 1.05
	for i = 0, segments - 1 do
		if keep(i) then
			local a = (i + 0.5) / segments * TAU
			bar(parent, 0.5 + r * math.cos(a), 0.5 + r * math.sin(a), len, thick, math.deg(a) + 90, color, transp, z)
		end
	end
end

local function disc(parent, size, color, transp, z)
	local f = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size, size),
		BackgroundColor3 = color, BackgroundTransparency = transp, BorderSizePixel = 0, ZIndex = z or 1 }, parent)
	ui("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	return f
end

---------------------------------------------------------------- runes (original symbols built from strokes)
-- every rune has a stem; 1-3 extra strokes and sometimes a dot are picked from this list: { x, y, length, rotation }
local STROKES = {
	{ 0.64, 0.24, 0.42, 135 }, { 0.36, 0.24, 0.42, 45 }, { 0.5, 0.5, 0.56, 0 }, { 0.66, 0.74, 0.36, 45 },
	{ 0.34, 0.74, 0.36, 135 }, { 0.5, 0.1, 0.46, 0 }, { 0.5, 0.9, 0.46, 0 }, { 0.7, 0.46, 0.34, 70 },
	{ 0.3, 0.56, 0.34, 110 },
}
local function rune(parent, rng, x, y, size, rot, color)
	local cell = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(size, size),
		Rotation = rot, BackgroundTransparency = 1, ZIndex = 3 }, parent)
	bar(cell, 0.5, 0.5, 0.92, 0.1, 90, color, 0, 3)
	local used = {}
	for _ = 1, rng:NextInteger(1, 3) do
		local k = rng:NextInteger(1, #STROKES)
		if not used[k] then
			used[k] = true
			local s = STROKES[k]
			bar(cell, s[1], s[2], s[3], 0.1, s[4], color, 0, 3)
		end
	end
	if rng:NextNumber() < 0.35 then
		local dot = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(rng:NextNumber() < 0.5 and 0.22 or 0.78, 0.5),
			Size = UDim2.fromScale(0.18, 0.18), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 3 }, cell)
		ui("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	end
end

---------------------------------------------------------------- Seal
local function buildSeal(st, parent)
	local S = CFG.Seal
	local D = st.bodyH * S.Diameter
	local anchor = anchorPart("SealAnchor", Vector3.one * 0.1, parent)
	local bb = ui("BillboardGui", { Name = "Seal", Size = UDim2.new(D, 0, D, 0), LightInfluence = 0, Brightness = S.Brightness,
		AlwaysOnTop = false, MaxDistance = CFG.ViewDistance, ResetOnSpawn = false }, anchor)
	local function layer(name, z)
		return ui("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z }, bb)
	end
	-- dark centre, so the body reads clearly against the bright rim
	disc(bb, 0.68, COL.Void, S.CenterDarkness, 1)

	-- outer ring: two broken rings + tick marks (turns slowly)
	local outer = layer("OuterRing", 2)
	ring(outer, 0.48, 0.009, 72, function(i) return i % 18 > 1 and i % 13 ~= 6 end, COL.Edge, 0, 2)
	ring(outer, 0.455, 0.004, 60, function(i) return i % 10 ~= 0 end, COL.Violet, 0.15, 2)
	for i = 0, 23 do
		local a = i / 24 * TAU
		local len = (i % 3 == 0) and 0.03 or 0.014
		line(outer, 0.5 + 0.452 * math.cos(a), 0.5 + 0.452 * math.sin(a), 0.5 + (0.452 - len) * math.cos(a), 0.5 + (0.452 - len) * math.sin(a), 0.004, COL.Violet, 0.1, 2)
	end

	-- rune band (turns the other way)
	local runes = layer("RuneBand", 2)
	ring(runes, 0.392, 0.004, 48, function(i) return i % 8 ~= 3 end, COL.Violet, 0.1, 2)
	local rng = Random.new(S.RuneSeed)
	for i = 0, S.RuneCount - 1 do
		local a = (i + 0.5) / S.RuneCount * TAU
		rune(runes, rng, 0.5 + 0.422 * math.cos(a), 0.5 + 0.422 * math.sin(a), 0.044, math.deg(a) + 90, COL.Rune)
	end

	-- inner ring: broken rings + a six-point star of thin lines (breathes)
	local inner = layer("InnerRing", 3)
	local innerScale = ui("UIScale", {}, inner)
	ring(inner, 0.3, 0.008, 40, function(i) return i % 10 ~= 0 and i % 10 ~= 5 end, COL.Edge, 0, 3)
	ring(inner, 0.265, 0.003, 36, function(i) return i % 6 ~= 2 end, COL.Violet, 0.2, 3)
	for k = 0, 1 do
		local pts = {}
		for j = 0, 2 do
			local a = -math.pi / 2 + k * math.pi / 3 + j * TAU / 3
			pts[j + 1] = { 0.5 + 0.3 * math.cos(a), 0.5 + 0.3 * math.sin(a) }
		end
		for j = 1, 3 do
			local p, q = pts[j], pts[j % 3 + 1]
			line(inner, p[1], p[2], q[1], q[2], 0.003, COL.Violet, 0.45, 3)
		end
	end
	ring(inner, 0.06, 0.004, 16, function(i) return i % 4 ~= 0 end, COL.Edge, 0.15, 3)

	st.seal = { anchor = anchor, bb = bb, outer = outer, runes = runes, innerScale = innerScale }
end

---------------------------------------------------------------- Crystals
local function crystal(parent, size, rng, big)
	local C = CFG.Crystals
	local main = anchorPart(big and "BigShard" or "Crystal", Vector3.new(0.4, 1, 0.4) * size, parent)
	local sub = anchorPart("Facet", Vector3.new(0.28, 0.58, 0.28) * size, parent)
	for _, p in ipairs({ main, sub }) do
		p.Transparency = 0.05; p.Color = COL.Face; p.Material = Enum.Material.Glass; p.Reflectance = 0.15
	end
	local c = {
		main = main, sub = sub, boxes = {}, edge = size * C.EdgeThickness, big = big,
		subOffset = CFrame.new(0.13 * size, -0.16 * size, 0.05 * size) * CFrame.Angles(0.5, 0.8, 0.35),
		rot0 = CFrame.Angles(rng:NextNumber(0, TAU), rng:NextNumber(0, TAU), rng:NextNumber(0, TAU)),
		axis = Vector3.new(rng:NextNumber(-1, 1), 1, rng:NextNumber(-1, 1)).Unit,
		tumble = rng:NextNumber(0.4, 0.9) * (rng:NextNumber() < 0.5 and -1 or 1),
		phase = rng:NextNumber(0, TAU),
	}
	-- glowing violet edges on every facet
	for _, p in ipairs({ main, sub }) do
		table.insert(c.boxes, ui("SelectionBox", { Adornee = p, Color3 = COL.Edge, LineThickness = c.edge, SurfaceTransparency = 1, Transparency = 0 }, p))
	end
	-- an occasional lavender glint off the tip
	local at = ui("Attachment", { Position = Vector3.new(0, size * 0.45, 0) }, main)
	c.glint = ui("ParticleEmitter", { Texture = SPARK, Color = ColorSequence.new(COL.Glint), LightEmission = 1, LightInfluence = 0,
		Size = NumberSequence.new({ kp(0, 0), kp(0.4, size * 0.35), kp(1, 0) }), Transparency = NumberSequence.new(0),
		Rate = CFG.Crystals.GlintRate * CFG.ParticleDensity * PARTICLE_SCALE, Lifetime = NumberRange.new(0.25, 0.4),
		Speed = NumberRange.new(0), LockedToPart = true, Rotation = NumberRange.new(0, 360) }, at)
	return c
end

local function buildCrystals(st, parent)
	local C = CFG.Crystals
	local H = st.bodyH
	local rng = Random.new(7)
	st.crystals = {}
	for i = 1, CRYSTAL_COUNT do
		local c = crystal(parent, H * 0.14 * C.Size * rng:NextNumber(0.8, 1.15), rng, false)
		c.phase = (i - 1) / CRYSTAL_COUNT * TAU
		c.r = H * C.OrbitRadius * rng:NextNumber(0.9, 1.15)
		c.tilt = rng:NextNumber(0.06, 0.14) * (i % 2 == 0 and 1 or -1)
		-- spread the orbits between MinHeight and MaxHeight, leaving room for the tilt and bob so they stay below the face
		local swing = (c.r * math.abs(c.tilt)) / H + 0.015
		c.h = H * (C.MinHeight + swing + (C.MaxHeight - C.MinHeight - 2 * swing) * ((i - 1) / math.max(1, CRYSTAL_COUNT - 1)))
		c.speed = C.OrbitSpeed * rng:NextNumber(0.85, 1.15)
		table.insert(st.crystals, c)
	end
	if C.BigShard then
		local c = crystal(parent, H * 0.3 * C.Size, rng, true)
		c.tumble = 0.25
		table.insert(st.crystals, c)
	end
end

---------------------------------------------------------------- Ground (pulse ring + ribbons)
local function buildGround(st, parent)
	local G, P = CFG.Ground, CFG.Pulse
	local H = st.bodyH
	local Dp = H * P.RingDiameter
	local anchor = anchorPart("GroundAnchor", Vector3.new(Dp, 0.05, Dp), parent)
	local sg = ui("SurfaceGui", { Face = Enum.NormalId.Top, LightInfluence = 0, Brightness = 2, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(256, 256), MaxDistance = CFG.ViewDistance, ResetOnSpawn = false }, anchor)
	local glow = disc(sg, 0.2, COL.Violet, 1, 1)
	local pr = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.15, 0.15),
		BackgroundTransparency = 1, Visible = false, ZIndex = 2 }, sg)
	ui("UICorner", { CornerRadius = UDim.new(1, 0) }, pr)
	local stroke = ui("UIStroke", { Color = COL.Glint, Thickness = 5 }, pr)

	local ribbons = {}
	for k = 1, G.RibbonCount do
		local p = anchorPart("Ribbon", Vector3.one * H * 0.02, parent)
		local a0 = ui("Attachment", { Position = Vector3.new(0, H * 0.007, 0) }, p)
		local a1 = ui("Attachment", { Position = Vector3.new(0, -H * 0.007, 0) }, p)
		local tr = ui("Trail", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(COL.Glint, COL.Violet),
			Transparency = NumberSequence.new({ kp(0, 0.2), kp(1, 1) }), WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0.1) }),
			Lifetime = 0.6, LightEmission = 1, LightInfluence = 0, FaceCamera = true, Brightness = 2 }, p)
		ribbons[k] = { part = p, trail = tr, phase = (k - 1) / G.RibbonCount, angle0 = (k - 1) / G.RibbonCount * TAU, last = 0 }
	end
	st.ground = { anchor = anchor, sg = sg, glow = glow, ring = pr, stroke = stroke, ribbons = ribbons }
end

---------------------------------------------------------------- lifecycle
local auras = {} -- aura model -> state

local function characterOf(model)
	local c = model.Parent
	while c and c ~= workspace and not c:FindFirstChildOfClass("Humanoid") do c = c.Parent end
	return c ~= workspace and c or nil
end

local function add(model)
	if auras[model] then return end
	local core = model:WaitForChild("ArcaneCore", 5)
	local char = characterOf(model)
	if not core or not char or not model.Parent or auras[model] then return end
	local st = { model = model, core = core, bodyH = model:GetAttribute("ArcaneH") or 5,
		t = 0, nextPulse = 1 + math.random() * CFG.Pulse.Interval, crystals = {} }
	st.folder = folder(char.Name, fxRoot)
	if CFG.Seal.Enabled then buildSeal(st, folder("Seal", st.folder)) end
	if CFG.Crystals.Enabled then buildCrystals(st, folder("Crystals", st.folder)) end
	if CFG.Ground.Enabled then buildGround(st, folder("Ground", st.folder)) end
	-- fewer server particles (mist, sparks) on phones and tablets
	if PARTICLE_SCALE ~= 1 then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("ParticleEmitter") then d.Rate *= PARTICLE_SCALE end
		end
	end
	auras[model] = st
end

local function remove(model)
	local st = auras[model]
	if st then
		st.folder:Destroy()
		auras[model] = nil
	end
end

local function setShown(st, on)
	if st.shown == on then return end
	st.shown = on
	if st.seal then st.seal.bb.Enabled = on end
	if st.ground then
		st.ground.sg.Enabled = on
		for _, r in ipairs(st.ground.ribbons) do r.trail.Enabled = on end
	end
	for _, c in ipairs(st.crystals) do
		c.main.Transparency = on and 0.05 or 1
		c.sub.Transparency = on and 0.05 or 1
		for _, b in ipairs(c.boxes) do b.Visible = on end
		c.glint.Enabled = on
	end
end

---------------------------------------------------------------- the one animation loop
local parts, cfs = {}, {}
RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	table.clear(parts); table.clear(cfs)
	for model, st in pairs(auras) do
		if not model.Parent or not st.core.Parent then
			remove(model)
			continue
		end
		local pos = st.core.Position
		local near = (pos - camPos).Magnitude < CFG.ViewDistance
		setShown(st, near)
		if not near then continue end
		st.t += dt
		local t, H = st.t, st.bodyH
		-- face the way the character faces, but stay upright (no wobble from the walk animation)
		local look = st.core.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
		flat = flat.Unit
		local base = CFrame.lookAt(pos, pos + flat)
		local floor = base * CFrame.new(0, -H * CFG.ChestHeight, 0)

		-- the pulse: ground ring first, then the seal, then the crystals
		local P = CFG.Pulse
		if t >= st.nextPulse then
			st.pulseStart = t
			st.nextPulse = t + P.Interval
			st.flashed = false
		end
		local e = st.pulseStart and (t - st.pulseStart) or math.huge
		local sealFlash = bump(e - P.Duration * 0.35, P.Duration * 0.3)
		local crystalFlash = bump(e - P.Duration * 0.7, P.Duration * 0.25)

		if st.seal then
			local S, seal = CFG.Seal, st.seal
			local center = (floor * CFrame.new(0, H * S.Center, 0)).Position
			local away = center - camPos
			away = Vector3.new(away.X, 0, away.Z)
			away = away.Magnitude > 0.01 and away.Unit or -flat
			table.insert(parts, seal.anchor); table.insert(cfs, CFrame.new(center + away * H * S.Behind))
			seal.outer.Rotation = (t * S.OuterSpeed) % 360
			seal.runes.Rotation = (t * S.RuneSpeed) % 360
			local breathe = math.sin(t * TAU * S.InnerPulseRate)
			seal.innerScale.Scale = 1 + S.InnerPulseAmount * breathe + 0.05 * sealFlash
			seal.bb.Brightness = S.Brightness * (1 + 0.12 * breathe + S.PulseBoost * sealFlash)
		end

		if st.ground then
			local G, gr = CFG.Ground, st.ground
			table.insert(parts, gr.anchor); table.insert(cfs, floor * CFrame.new(0, 0.06, 0))
			local k = e / (P.Duration * 0.5)
			if k < 1 then
				gr.ring.Visible = true
				gr.ring.Size = UDim2.fromScale(0.15 + 0.85 * k, 0.15 + 0.85 * k)
				gr.stroke.Transparency = 0.1 + 0.9 * k
				gr.glow.Size = UDim2.fromScale(0.2 + 0.5 * k, 0.2 + 0.5 * k)
				gr.glow.BackgroundTransparency = 0.7 + 0.3 * k
			elseif gr.ring.Visible then
				gr.ring.Visible = false
				gr.glow.BackgroundTransparency = 1
			end
			-- ribbons spiral up from the feet, narrowing as they climb, then start again at the bottom
			for _, r in ipairs(gr.ribbons) do
				local cyc = (t * G.RibbonSpeed + r.phase) % 1
				if cyc < r.last then r.trail:Clear() end
				r.last = cyc
				local a = r.angle0 + cyc * TAU * 1.25
				local rr = H * G.RibbonRadius * (1 - 0.35 * cyc)
				table.insert(parts, r.part); table.insert(cfs, floor * CFrame.new(math.cos(a) * rr, H * 0.02 + cyc * H * G.RibbonRise, math.sin(a) * rr))
			end
		end

		if #st.crystals > 0 then
			local C = CFG.Crystals
			if not st.flashed and e >= P.Duration * 0.6 then
				st.flashed = true
				for _, c in ipairs(st.crystals) do c.glint:Emit(2) end
			end
			local edgeColor = COL.Edge:Lerp(COL.Glint, crystalFlash)
			for _, c in ipairs(st.crystals) do
				local cf
				if c.big then
					cf = floor * CFrame.new(C.BigShardSide * H * C.BigShardDistance, H * C.BigShardHeight + math.sin(t * 0.9 + c.phase) * H * 0.03, H * 0.05)
						* CFrame.Angles(0.35, t * c.tumble, 0.2)
				else
					local a = c.phase + t * c.speed
					local y = c.h + math.sin(a) * c.r * c.tilt + math.sin(t * 1.7 + c.phase) * H * 0.015
					cf = floor * CFrame.new(math.cos(a) * c.r, y, math.sin(a) * c.r) * CFrame.fromAxisAngle(c.axis, t * c.tumble) * c.rot0
				end
				table.insert(parts, c.main); table.insert(cfs, cf)
				table.insert(parts, c.sub); table.insert(cfs, cf * c.subOffset)
				for _, b in ipairs(c.boxes) do
					b.Color3 = edgeColor
					b.LineThickness = c.edge * (1 + 1.2 * crystalFlash)
				end
			end
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(m) task.spawn(add, m) end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
for _, m in ipairs(CollectionService:GetTagged(TAG)) do task.spawn(add, m) end
