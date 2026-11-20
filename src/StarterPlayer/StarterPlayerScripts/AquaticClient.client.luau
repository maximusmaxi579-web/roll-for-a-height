-- Lanky's "Aquatic" aura, drawn on every player's screen (so everyone sees everyone's aura).
-- ServerScriptService.AquaticAura gives the wearer an invisible "AquaticCore" at the chest (and a soft light) and
-- tags the aura model "AquaticAura". This script adds, round it:
--   Vortex    : a tall spinning water vortex beside the character - a narrow tip at the ground and a wide, rippling
--               mouth at the top, built from layered translucent blue ribbons (Beams) with bright cyan edges and a
--               dark blue core; droplets peel off the mouth as it spins. It follows at a steady offset.
--   Pool      : a luminous shallow pool on the ground under the feet (found with a raycast, so it stays on the
--               ground when you jump), two soft ripples spreading across it, fine blue streaks rising round the edge
--   Starburst : a small bright cyan starburst in front of the chest
--   Stream    : a thin stream of water orbiting the torso on a tilted path, leaving a short blue trail
-- Every few seconds a pulse ripples through the pool and lights the vortex from bottom to top.
-- Every piece is local, anchored and non-collidable (moved with one BulkMoveTo per frame), so it never affects the
-- outfit or movement. One RenderStepped loop runs everything; an aura's pieces are destroyed the moment its model
-- goes (unequip, new height, death, respawn, leaving). No textures to supply: only Roblox's built-in sparkle.
-- Settings: ReplicatedStorage.HeightRNG.AquaticConfig.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("AquaticConfig"))

local TAG = "AquaticAura"
local COL = CFG.Colors
local TAU = math.pi * 2
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local DENSITY = CFG.ParticleDensity * (MOBILE and CFG.MobileParticleScale or 1)

local fxRoot = Instance.new("Folder")
fxRoot.Name = "AquaticFX"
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
local function disc(parent, size, color, transp, z)
	local f = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size, size),
		BackgroundColor3 = color, BackgroundTransparency = transp, BorderSizePixel = 0, ZIndex = z or 1 }, parent)
	ui("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	return f
end
local function ringFrame(parent, size, color, thickness, transp, z)
	local f = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1, ZIndex = z or 2 }, parent)
	ui("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	local s = ui("UIStroke", { Color = color, Thickness = thickness, Transparency = transp }, f)
	return f, s
end
local function beam(a0, a1, props, parent)
	local b = ui("Beam", { Attachment0 = a0, Attachment1 = a1, LightInfluence = 0, FaceCamera = true, Segments = 2 }, parent)
	for k, v in pairs(props) do b[k] = v end
	return b
end

-- the ground under a point (ignoring characters and effects); falls back to the given height
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundAt(pos, H, ignore, fallbackY)
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, H * 0.4, 0), Vector3.new(0, -H * 2.5, 0), rayParams)
	return hit and hit.Position.Y or fallbackY
end

---------------------------------------------------------------- Vortex
local function buildVortex(st, parent, side)
	local V = CFG.Vortex
	local H = st.bodyH
	local strands = MOBILE and V.MobileStrands or V.Strands
	local segs = MOBILE and V.MobileSegments or V.Segments
	local base = anchorPart("VortexBase", Vector3.one * 0.2, parent)
	local vx = { base = base, side = side, segs = segs, strands = {}, column = {}, rim = {}, beams = {} }
	local function width(u) return H * V.RibbonWidth * (0.35 + 1.25 * u) end

	-- the dark blue core of the funnel (the gaps between the ribbons read dark against it)
	for i = 0, 3 do vx.column[i] = ui("Attachment", {}, base) end
	for i = 0, 2 do
		local r0 = V.TipRadius + (V.MouthRadius - V.TipRadius) * (i / 3) ^ 1.5
		local r1 = V.TipRadius + (V.MouthRadius - V.TipRadius) * ((i + 1) / 3) ^ 1.5
		beam(vx.column[i], vx.column[i + 1], { Color = ColorSequence.new(COL.Deep), Transparency = NumberSequence.new(0.6),
			Width0 = H * r0 * 1.5, Width1 = H * r1 * 1.5, LightEmission = 0.15, Brightness = 1 }, base)
	end

	-- the ribbons: a translucent blue body and a bright cyan edge along its top
	for s = 1, strands do
		local strand = { phase = (s - 1) / strands * TAU, atts = {}, eatts = {}, body = {}, edge = {} }
		for i = 0, segs do
			strand.atts[i] = ui("Attachment", {}, base)
			strand.eatts[i] = ui("Attachment", {}, base)
		end
		for i = 0, segs - 1 do
			local u0, u1 = i / segs, (i + 1) / segs
			local body = beam(strand.atts[i], strand.atts[i + 1], { Color = ColorSequence.new(COL.Water, COL.Water:Lerp(COL.Edge, 0.25)),
				Transparency = NumberSequence.new(V.RibbonTransparency), Width0 = width(u0), Width1 = width(u1),
				LightEmission = 0.6, Brightness = V.Brightness }, base)
			local edge = beam(strand.eatts[i], strand.eatts[i + 1], { Color = ColorSequence.new(COL.Edge), Transparency = NumberSequence.new(0.15),
				Width0 = width(u0) * 0.2, Width1 = width(u1) * 0.2, LightEmission = 1, Brightness = V.Brightness * 1.6 }, base)
			strand.body[i], strand.edge[i] = body, edge
			table.insert(vx.beams, { beam = body, u = (u0 + u1) / 2, base = V.Brightness })
			table.insert(vx.beams, { beam = edge, u = (u0 + u1) / 2, base = V.Brightness * 1.6 })
		end
		vx.strands[s] = strand
	end

	-- the rippling rim of the mouth, and droplets peeling off it
	local RIM = 16
	for k = 0, RIM - 1 do vx.rim[k] = ui("Attachment", {}, base) end
	for k = 0, RIM - 1 do
		local b = beam(vx.rim[k], vx.rim[(k + 1) % RIM], { Color = ColorSequence.new(COL.Edge, COL.Foam), Transparency = NumberSequence.new(0.2),
			Width0 = H * 0.018, Width1 = H * 0.018, LightEmission = 1, Brightness = V.Brightness * 1.4 }, base)
		table.insert(vx.beams, { beam = b, u = 1, base = V.Brightness * 1.4 })
	end
	vx.rimCount = RIM
	vx.droplets = {}
	for _, k in ipairs({ 0, 5, 10 }) do
		table.insert(vx.droplets, ui("ParticleEmitter", { Texture = SPARK, Color = ColorSequence.new(COL.Foam, COL.Edge), LightEmission = 1,
			LightInfluence = 0, Size = NumberSequence.new({ kp(0, H * 0.022), kp(1, 0) }), Transparency = NumberSequence.new({ kp(0, 0.1), kp(1, 1) }),
			Rate = V.DropletRate / 3 * DENSITY, Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(H * 0.15, H * 0.3),
			SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(0, -H * 1.2, 0), Drag = 0.5 }, vx.rim[k]))
	end
	return vx
end

local function updateVortex(st, vx, t, dt, floorCF, pulseP)
	local V, H = CFG.Vortex, st.bodyH
	-- follow at a steady offset beside the body, sitting on the ground there
	local want = (floorCF * CFrame.new(vx.side * V.Offset * H, 0, V.Back * H)).Position
	vx.vpos = vx.vpos and vx.vpos:Lerp(want, 1 - math.exp(-V.Follow * dt)) or want
	local gy = groundAt(vx.vpos, H, st.ignore, floorCF.Position.Y)
	local pos = Vector3.new(vx.vpos.X, gy, vx.vpos.Z)
	local Hv = H * V.Height
	local spin = t * V.SpinSpeed
	local function radius(u) return H * (V.TipRadius + (V.MouthRadius - V.TipRadius) * u ^ 1.5) end
	local function width(u) return H * V.RibbonWidth * (0.35 + 1.25 * u) end
	for i = 0, 3 do vx.column[i].Position = Vector3.new(0, Hv * i / 3, 0) end
	for _, strand in ipairs(vx.strands) do
		for i = 0, vx.segs do
			local u = i / vx.segs
			local ang = strand.phase + u * V.Twist * TAU + spin
			local r = radius(u) * (1 + V.MouthRipple * math.sin(ang * 3 - t * 4) * u ^ 3)
			local p = Vector3.new(math.cos(ang) * r, u * Hv, math.sin(ang) * r)
			strand.atts[i].Position = p
			strand.eatts[i].Position = p + Vector3.new(0, width(u) * 0.42, 0)
		end
	end
	local R = radius(1)
	for k = 0, vx.rimCount - 1 do
		local ang = k / vx.rimCount * TAU + spin
		local wob = math.sin(ang * 3 - t * 4)
		vx.rim[k].Position = Vector3.new(math.cos(ang) * R * (1 + V.MouthRipple * wob), Hv + wob * H * 0.02, math.sin(ang) * R * (1 + V.MouthRipple * wob))
	end
	-- the pulse lights the vortex from the bottom to the top
	if pulseP then
		for _, b in ipairs(vx.beams) do
			b.beam.Brightness = b.base * (1 + CFG.Pulse.Boost * bump(b.u - pulseP, 0.22))
		end
		vx.lit = true
	elseif vx.lit then
		for _, b in ipairs(vx.beams) do b.beam.Brightness = b.base end
		vx.lit = false
	end
	return CFrame.new(pos)
end

---------------------------------------------------------------- Pool
local function buildPool(st, parent)
	local P = CFG.Pool
	local H = st.bodyH
	local D = H * P.Diameter
	local pool = anchorPart("Pool", Vector3.new(D, 0.05, D), parent)
	local sg = ui("SurfaceGui", { Face = Enum.NormalId.Top, LightInfluence = 0, Brightness = P.Brightness, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(256, 256), MaxDistance = CFG.ViewDistance, ResetOnSpawn = false }, pool)
	disc(sg, 1, COL.Pool, 0.74, 1) -- the shallow glowing water
	disc(sg, 0.62, COL.Edge, 0.82, 2) -- brighter towards the middle
	ringFrame(sg, 0.97, COL.Edge, 2, 0.45, 3) -- its edge
	local ripples = {}
	for k = 1, 2 do
		local f, s = ringFrame(sg, 0.3, COL.Foam, 2, 1, 4)
		ripples[k] = { frame = f, stroke = s, offset = (k - 1) / 2 }
	end
	local pf, ps = ringFrame(sg, 0.2, COL.Foam, 4, 1, 5) -- the pulse's brighter ripple
	pf.Visible = false
	-- fine blue streaks rising round the edge
	local streaks = {}
	for k = 0, 5 do
		local a = k / 6 * TAU
		local at = ui("Attachment", { Position = Vector3.new(math.cos(a) * D * 0.46, 0, math.sin(a) * D * 0.46) }, pool)
		table.insert(streaks, ui("ParticleEmitter", { Texture = SPARK, Color = ColorSequence.new(COL.Edge, COL.Water), LightEmission = 1,
			LightInfluence = 0, Size = NumberSequence.new({ kp(0, H * 0.016), kp(1, 0) }), Squash = NumberSequence.new(-1.6),
			Transparency = NumberSequence.new({ kp(0, 0.15), kp(1, 1) }), Rate = P.StreakRate / 6 * DENSITY,
			Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(H * 0.25, H * 0.45), SpreadAngle = Vector2.new(8, 8),
			EmissionDirection = Enum.NormalId.Top, Drag = 1 }, at))
	end
	st.pool = { part = pool, sg = sg, ripples = ripples, pulse = pf, pulseStroke = ps, streaks = streaks }
end

local function updatePool(st, t, pulseE)
	local P, pool = CFG.Pool, st.pool
	for _, r in ipairs(pool.ripples) do
		local k = ((t / P.RippleTime) + r.offset) % 1
		r.frame.Size = UDim2.fromScale(0.25 + 0.7 * k, 0.25 + 0.7 * k)
		r.stroke.Transparency = 0.35 + 0.65 * k
	end
	local k = pulseE and pulseE / (CFG.Pulse.RiseTime * 1.2)
	if k and k < 1 then
		pool.pulse.Visible = true
		pool.pulse.Size = UDim2.fromScale(0.15 + 0.85 * k, 0.15 + 0.85 * k)
		pool.pulseStroke.Transparency = k
		pool.sg.Brightness = P.Brightness * (1 + 0.6 * (1 - k))
	elseif pool.pulse.Visible then
		pool.pulse.Visible = false
		pool.sg.Brightness = P.Brightness
	end
end

---------------------------------------------------------------- Starburst
local function buildStarburst(st, parent)
	local S = CFG.Starburst
	local size = st.bodyH * S.Size
	local anchor = anchorPart("StarburstAnchor", Vector3.one * 0.1, parent)
	local bb = ui("BillboardGui", { Name = "Starburst", Size = UDim2.new(size, 0, size, 0), LightInfluence = 0, Brightness = S.Brightness,
		AlwaysOnTop = false, MaxDistance = CFG.ViewDistance, ResetOnSpawn = false }, anchor)
	disc(bb, 0.55, COL.Edge, 0.72, 1) -- soft glow
	local rays = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1, ZIndex = 2 }, bb)
	local scale = ui("UIScale", {}, rays)
	local taper = NumberSequence.new({ kp(0, 1), kp(0.5, 0), kp(1, 1) })
	for _, r in ipairs({ { 0, 0.95, COL.Foam }, { 90, 0.95, COL.Foam }, { 45, 0.5, COL.Edge }, { 135, 0.5, COL.Edge } }) do
		local f = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(r[2], 0.035),
			Rotation = r[1], BackgroundColor3 = r[3], BorderSizePixel = 0, ZIndex = 2 }, rays)
		ui("UIGradient", { Transparency = taper }, f)
	end
	disc(bb, 0.12, COL.Foam, 0, 3) -- the hot core
	st.starburst = { anchor = anchor, bb = bb, rays = rays, scale = scale }
end

---------------------------------------------------------------- Stream
local function buildStream(st, parent)
	local H = st.bodyH
	local p = anchorPart("Stream", Vector3.one * H * 0.02, parent)
	local a0 = ui("Attachment", { Position = Vector3.new(0, H * 0.008, 0) }, p)
	local a1 = ui("Attachment", { Position = Vector3.new(0, -H * 0.008, 0) }, p)
	local tr = ui("Trail", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(COL.Foam, COL.Water),
		Transparency = NumberSequence.new({ kp(0, 0.1), kp(1, 1) }), WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0) }),
		Lifetime = CFG.Stream.TrailLife, LightEmission = 1, LightInfluence = 0, FaceCamera = true, MinLength = 0, Brightness = 2 }, p)
	st.stream = { part = p, trail = tr }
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
	local core = model:WaitForChild("AquaticCore", 5)
	local char = characterOf(model)
	if not core or not char or not model.Parent or auras[model] then return end
	local st = { model = model, core = core, char = char, bodyH = model:GetAttribute("AuraH") or 5, t = 0,
		nextPulse = 1 + math.random() * CFG.Pulse.Interval }
	st.folder = folder(char.Name, fxRoot)
	st.ignore = { char, fxRoot }
	st.vortices = {}
	if CFG.Vortex.Enabled then
		for i, side in ipairs(CFG.Vortex.Sides) do
			-- (the two tornadoes start a little out of step, so they don't spin as mirror copies)
			local vx = buildVortex(st, folder("Vortex" .. i, st.folder), side)
			vx.timeOffset = (i - 1) * 0.37
			table.insert(st.vortices, vx)
		end
	end
	if CFG.Pool.Enabled then buildPool(st, folder("Pool", st.folder)) end
	if CFG.Starburst.Enabled then buildStarburst(st, folder("Starburst", st.folder)) end
	if CFG.Stream.Enabled then buildStream(st, folder("Stream", st.folder)) end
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
	for _, d in ipairs(st.folder:GetDescendants()) do
		if d:IsA("Beam") or d:IsA("Trail") or d:IsA("ParticleEmitter") or d:IsA("LayerCollector") then d.Enabled = on end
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
		local near = (pos - camPos).Magnitude < math.max(CFG.ViewDistance, st.bodyH * 4)
		setShown(st, near)
		if not near then continue end
		st.t += dt
		local t, H = st.t, st.bodyH
		-- face the way the character faces, but stay upright
		local look = st.core.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
		local base = CFrame.lookAt(pos, pos + flat.Unit)
		local bodyFloor = base * CFrame.new(0, -H * CFG.ChestHeight, 0) -- the feet (moves with jumps)
		local gy = groundAt(bodyFloor.Position, H, st.ignore, bodyFloor.Position.Y)
		local ground = CFrame.new(bodyFloor.Position.X, gy, bodyFloor.Position.Z) * base.Rotation -- the ground under the feet

		-- the pulse
		local P = CFG.Pulse
		if t >= st.nextPulse then st.pulseStart = t; st.nextPulse = t + P.Interval end
		local e = st.pulseStart and (t - st.pulseStart)
		local pulseP = e and e < P.RiseTime * 1.4 and (e / P.RiseTime) or nil

		for _, vx in ipairs(st.vortices) do
			table.insert(parts, vx.base); table.insert(cfs, updateVortex(st, vx, t + vx.timeOffset, dt, ground, pulseP))
		end
		if st.pool then
			table.insert(parts, st.pool.part); table.insert(cfs, ground * CFrame.new(0, 0.05, 0))
			updatePool(st, t, e)
		end
		if st.starburst then
			local S, sb = CFG.Starburst, st.starburst
			table.insert(parts, sb.anchor); table.insert(cfs, bodyFloor * CFrame.new(0, H * S.Height, -H * S.Forward))
			local tw = math.sin(t * S.TwinkleSpeed * TAU)
			sb.scale.Scale = 0.9 + 0.12 * tw
			sb.rays.Rotation = 8 * math.sin(t * 0.7)
			sb.bb.Brightness = S.Brightness * (1 + 0.25 * tw)
		end
		if st.stream then
			local SC = CFG.Stream
			local a = t * SC.Speed
			local center = bodyFloor * CFrame.new(0, H * SC.Height, 0) * CFrame.Angles(math.rad(SC.Tilt), 0, math.rad(SC.Tilt * 0.4))
			table.insert(parts, st.stream.part); table.insert(cfs, center * CFrame.new(math.cos(a) * H * SC.Radius, 0, math.sin(a) * H * SC.Radius))
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(m) task.spawn(add, m) end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
for _, m in ipairs(CollectionService:GetTagged(TAG)) do task.spawn(add, m) end
