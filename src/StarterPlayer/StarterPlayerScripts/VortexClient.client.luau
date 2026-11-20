-- The VORTEX aura, drawn on every player's screen (so everyone sees everyone's aura): an ancient prison breaking
-- open. ServerScriptService.VortexAura decides who wears it (an invisible "VortexCore" at the chest, tag
-- "VortexAura"); everything below is built and animated here, locally, so no moving scenery is replicated.
--   Pillars   : four colossal ruined pillars round the player, staggered and leaning outward, every top clearing the
--               skyline. Dark slate with glowing cracks and a line of blue light up each one; mist at the capitals.
--   Chains    : heavy iron chains sagging between the pillars (low and high), and low ones down to the whirlpool
--   Lanterns  : iron lanterns with frosted glass and blue-white cores swaying on the chains, two of them low
--   Whirlpool : a dark blue whirlpool on the ground (raycast; hidden if there is no ground close below), navy edge,
--               cobalt currents, cyan streaks, an ice-white core; stone flecks and sparks drift into it
-- Arrival (about 2 s): the mist gathers into a spiral, the lanterns light one by one, the pillars rise out of a blue
-- glow, then the title fades in. Every few seconds a pulse tightens the spiral, runs along the low chains and climbs
-- the pillars one after another, fading into the mist at the tops.
-- Detail: near auras are drawn in full (at most Detail.MaxFull at once), mid-distance ones with simpler chains and
-- fewer particles, far ones as just the four towers and their pulses.
-- The Blender meshes and textures (VortexConfig.Assets) are used when present; otherwise Studio parts stand in.
-- Every piece is anchored, non-collidable, non-touchable and ignored by raycasts; one RenderStepped loop moves it
-- all with BulkMoveTo, and an aura's pieces are destroyed the moment its model goes (unequip, new height, death,
-- respawn, leaving). Settings: ReplicatedStorage.HeightRNG.VortexConfig.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("VortexConfig"))

local TAG = "VortexAura"
local COL = CFG.Colors
local TAU = math.pi * 2
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local PSCALE = CFG.ParticleBudget * (MOBILE and CFG.MobileParticleScale or 1)
local STYLES = { "A", "B", "C", "D" }

local fxRoot = Instance.new("Folder")
fxRoot.Name = "VortexFX"
fxRoot.Parent = workspace.CurrentCamera

---------------------------------------------------------------- helpers
local function ui(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function folder(name, parent) return ui("Folder", { Name = name }, parent) end
local function piece(class, name, size, props, parent)
	local p = Instance.new(class)
	p.Name = name; p.Size = size
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props or {}) do p[k] = v end
	p.Parent = parent
	return p
end
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end
local function bump(x, w) return math.max(0, 1 - math.abs(x) / w) end
local function smooth(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function disc(parent, size, color, transp, z)
	local f = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size, size),
		BackgroundColor3 = color, BackgroundTransparency = transp, BorderSizePixel = 0, ZIndex = z or 1 }, parent)
	ui("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	return f
end
local function line(parent, x1, y1, x2, y2, thick, color, transp, z)
	local dx, dy = x2 - x1, y2 - y1
	return ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((x1 + x2) / 2, (y1 + y2) / 2),
		Size = UDim2.fromScale(math.sqrt(dx * dx + dy * dy) * 1.08, thick), Rotation = math.deg(math.atan2(dy, dx)),
		BackgroundColor3 = color, BackgroundTransparency = transp, BorderSizePixel = 0, ZIndex = z or 2 }, parent)
end
-- a cubic bezier, matching how a Beam bends between its two attachments
local function bezier(p0, p1, p2, p3, u)
	local v = 1 - u
	return p0 * v * v * v + p1 * 3 * v * v * u + p2 * 3 * v * u * u + p3 * u * u * u
end
-- a narrow bright band at position x (0..1) along a beam; fully hidden outside 0..1
local HIDDEN = NumberSequence.new(1)
local function band(x, width, peak)
	if x <= 0.02 or x >= 0.98 then return HIDDEN end
	local a, b = math.max(0.01, x - width), math.min(0.99, x + width)
	return NumberSequence.new({ kp(0, 1), kp(a, 1), kp(x, peak), kp(b, 1), kp(1, 1) })
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
-- (starts `lift` above the feet - at the chest - so it still finds the floor if the feet sit inside it)
local function groundBelow(pos, reach, ignore, lift)
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, lift, 0), Vector3.new(0, -(reach + lift), 0), rayParams)
	return hit and hit.Position.Y or nil
end

---------------------------------------------------------------- Pillars
-- An attachment on the formation part, at a point given in formation space; Axis points down so chains sag.
local function anchorAt(st, pos)
	return ui("Attachment", { CFrame = CFrame.fromMatrix(pos, Vector3.new(0, -1, 0), Vector3.new(1, 0, 0)) }, st.formation)
end

local function buildPillar(st, k, parent, rise)
	local P = CFG.Pillars
	local H = st.bodyH
	local ang = math.rad(45 + 90 * (k - 1))
	local tilt = math.rad(P.Tilt)
	local len = rise / math.cos(tilt) -- along the leaning pillar, so its vertical rise is exactly `rise`
	local w = rise * P.Width
	local D = P.Distance * H + w * 0.8
	-- base frame in formation space: local X points outward from the player, Y up the (leaning) pillar
	local baseRel = CFrame.new(math.cos(ang) * D, 0, math.sin(ang) * D) * CFrame.Angles(0, -ang, 0) * CFrame.Angles(0, 0, -tilt)
	local pil = { baseRel = baseRel, rise = rise, len = len, w = w, ang = ang, parts = {}, style = STYLES[(k - 1) % 4 + 1] }
	local function add(part, rel) table.insert(pil.parts, { part = part, rel = baseRel * rel }); table.insert(st.moving, pil.parts[#pil.parts]) end
	local stoneProps = { Material = Enum.Material.Slate, Color = COL.Stone }
	local glowProps = { Material = Enum.Material.Neon, Color = COL.CrackGlow }

	local meshes = ReplicatedStorage:FindFirstChild(CFG.Assets.Meshes or "")
	local stoneT = meshes and meshes:FindFirstChild("Pillar_" .. pil.style .. "_Stone", true)
	local crackT = meshes and meshes:FindFirstChild("Pillar_" .. pil.style .. "_Cracks", true)
	if stoneT and stoneT:IsA("MeshPart") then
		-- the Blender pillar, stretched to this height (sideways so the shaft is about `w` thick)
		local fy, fx = len / stoneT.Size.Y, (w * 1.6) / stoneT.Size.X
		local stone = stoneT:Clone()
		stone.Name = "Stone"; stone.Size = Vector3.new(stoneT.Size.X * fx, len, stoneT.Size.Z * fx)
		stone.Anchored = true; stone.CanCollide = false; stone.CanQuery = false; stone.CanTouch = false; stone.CastShadow = false
		stone.Material = Enum.Material.Slate; stone.Color = COL.Stone
		stone.Parent = parent
		add(stone, CFrame.new(0, len / 2, 0))
		if crackT and crackT:IsA("MeshPart") then
			local rel = stoneT.CFrame:ToObjectSpace(crackT.CFrame)
			local crack = crackT:Clone()
			crack.Name = "Cracks"; crack.Size = Vector3.new(crackT.Size.X * fx, crackT.Size.Y * fy, crackT.Size.Z * fx)
			crack.Anchored = true; crack.CanCollide = false; crack.CanQuery = false; crack.CanTouch = false; crack.CastShadow = false
			crack.Material = Enum.Material.Neon; crack.Color = COL.CrackGlow
			crack.Parent = parent
			add(crack, CFrame.new(0, len / 2, 0) * CFrame.new(rel.Position * Vector3.new(fx, fy, fx)) * rel.Rotation)
		end
	else
		-- Studio-parts stand-in: plinth, fluted-looking shaft with drum breaks, capital or a broken top, glowing cracks
		local rng = Random.new(k * 17)
		local shaftH = len * 0.93
		add(piece("Part", "Plinth", Vector3.new(w * 1.55, len * 0.035, w * 1.55), stoneProps, parent), CFrame.new(0, len * 0.0175, 0))
		add(piece("Part", "Shaft", Vector3.new(shaftH, w, w), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = COL.Stone }, parent),
			CFrame.new(0, len * 0.035 + shaftH / 2, 0) * CFrame.Angles(0, 0, math.pi / 2))
		for i = 1, 7 do -- the breaks between the stone drums
			local y = len * 0.035 + i * shaftH / 8
			add(piece("Part", "Break", Vector3.new(len * 0.004, w * 1.02, w * 1.02), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = COL.StoneDark }, parent),
				CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2))
		end
		local top = len * 0.035 + shaftH
		if pil.style == "A" or pil.style == "C" then
			local lean = pil.style == "C" and CFrame.Angles(math.rad(8), 0, 0) or CFrame.identity
			add(piece("Part", "Echinus", Vector3.new(len * 0.02, w * 1.25, w * 1.25), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = COL.Stone }, parent),
				CFrame.new(0, top + len * 0.01, 0) * lean * CFrame.Angles(0, 0, math.pi / 2))
			local cap = piece("Part", "Abacus", Vector3.new(w * 1.5, len * 0.025, pil.style == "C" and w * 0.9 or w * 1.5), stoneProps, parent)
			add(cap, CFrame.new(0, top + len * 0.032, pil.style == "C" and w * 0.25 or 0) * lean)
		else
			for s = 1, 3 do -- jagged shards where the top snapped off
				local a = rng:NextNumber(0, TAU)
				add(piece("WedgePart", "Shard", Vector3.new(w * 0.28, len * rng:NextNumber(0.025, 0.06), w * 0.3), stoneProps, parent),
					CFrame.new(math.cos(a) * w * 0.3, top + len * 0.02, math.sin(a) * w * 0.3) * CFrame.Angles(0, a, 0))
			end
		end
		-- cracks lit from within
		add(piece("Part", "Crack", Vector3.new(w * 0.02, shaftH * 0.96, w * 0.02), glowProps, parent), CFrame.new(-w * 0.505, len * 0.035 + shaftH / 2, w * 0.1))
		for c = 1, 3 do
			local y = rng:NextNumber(0.15, 0.8) * len
			local a = rng:NextNumber(0, TAU)
			add(piece("Part", "Crack", Vector3.new(w * 0.015, len * rng:NextNumber(0.05, 0.12), w * 0.015), glowProps, parent),
				CFrame.new(math.cos(a) * w * 0.505, y, math.sin(a) * w * 0.505) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), 0, rng:NextNumber(-0.25, 0.25)))
		end
	end

	-- the line of blue light up the inner face, and the pulse that climbs it
	local inner = -w * 0.53
	local function onFace(y) return (baseRel * CFrame.new(inner, y, 0)).Position end
	local g0, g1 = anchorAt(st, onFace(len * 0.03)), anchorAt(st, onFace(len * 0.97))
	pil.glowBottom, pil.glowTop, pil.onFace = onFace(len * 0.03), onFace(len * 0.97), onFace
	pil.glowAtt1 = g1
	pil.glow = ui("Beam", { Attachment0 = g0, Attachment1 = g1, Color = ColorSequence.new(COL.CrackGlow), Width0 = rise * CFG.Pillars.GlowWidth,
		Width1 = rise * CFG.Pillars.GlowWidth, Transparency = NumberSequence.new(0.35), LightEmission = 1, LightInfluence = 0, Brightness = 2,
		FaceCamera = true, Segments = 1 }, parent)
	pil.p0, pil.p1 = anchorAt(st, onFace(0)), anchorAt(st, onFace(0))
	pil.pulse = ui("Beam", { Attachment0 = pil.p0, Attachment1 = pil.p1, Color = ColorSequence.new(COL.Pulse), Width0 = rise * CFG.Pillars.GlowWidth * 3,
		Width1 = rise * CFG.Pillars.GlowWidth * 3, Transparency = NumberSequence.new({ kp(0, 1), kp(0.5, 0.1), kp(1, 1) }), LightEmission = 1,
		LightInfluence = 0, Brightness = 3, FaceCamera = true, Segments = 1, Enabled = false }, parent)
	-- sparse mist round the capital breaks up the silhouette
	local mistAt = ui("Attachment", { Position = (baseRel * CFrame.new(0, len * 0.97, 0)).Position }, st.formation)
	pil.mist = ui("ParticleEmitter", { Texture = SMOKE, Color = ColorSequence.new(COL.Mist), LightEmission = 0.3, LightInfluence = 0,
		Size = NumberSequence.new({ kp(0, w * 0.7), kp(1, w * 1.6) }), Transparency = NumberSequence.new({ kp(0, 1), kp(0.3, 0.72), kp(1, 1) }),
		Rate = CFG.Pillars.MistRate * PSCALE, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(w * 0.03, w * 0.08),
		SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-10, 10), Rotation = NumberRange.new(0, 360) }, mistAt)
	return pil
end

---------------------------------------------------------------- Chains
local function chain(st, parent, pos0, pos1, sagFrac, low)
	local C = CFG.Chains
	local H = st.bodyH
	local a0, a1 = anchorAt(st, pos0), anchorAt(st, pos1)
	local len = (pos1 - pos0).Magnitude
	local sag = len * sagFrac
	local t = H * C.Thickness
	local ch = { a0 = a0, a1 = a1, pos0 = pos0, pos1 = pos1, sag = sag, phase = math.random() * TAU, beams = {}, low = low }
	local tex = CFG.Assets.ChainTexture
	local main = ui("Beam", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(tex and COL.Steel or COL.Iron), Width0 = tex and t * 1.6 or t,
		Width1 = tex and t * 1.6 or t, Transparency = NumberSequence.new(0), LightEmission = tex and 0.15 or 0, LightInfluence = 1, FaceCamera = true,
		Segments = math.clamp(math.floor(len / (H * 0.25)), 8, 40), CurveSize0 = sag, CurveSize1 = -sag }, parent)
	if tex then
		main.Texture = tex; main.TextureMode = Enum.TextureMode.Wrap; main.TextureLength = H * C.LinkLength * 4
	end
	table.insert(ch.beams, main)
	-- a cold steel edge along the links (the near, full-detail look)
	ch.edge = ui("Beam", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(COL.Steel), Width0 = t * 0.25, Width1 = t * 0.25,
		Transparency = NumberSequence.new(0.45), LightEmission = 0.2, LightInfluence = 1, FaceCamera = true, Segments = main.Segments,
		CurveSize0 = sag, CurveSize1 = -sag, Enabled = not tex }, parent)
	table.insert(ch.beams, ch.edge)
	if low then -- the light that runs along it in a pulse
		ch.pulse = ui("Beam", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(COL.Pulse), Width0 = t * 2.2, Width1 = t * 2.2,
			Transparency = HIDDEN, LightEmission = 1, LightInfluence = 0, Brightness = 2.5, FaceCamera = true, Segments = main.Segments,
			CurveSize0 = sag, CurveSize1 = -sag }, parent)
		table.insert(ch.beams, ch.pulse)
	end
	table.insert(st.chains, ch)
	return ch
end

-- a point along a chain (u = 0..1) with its current sag
local DOWN = Vector3.new(0, -1, 0)
local function chainPoint(ch, u, sag)
	return bezier(ch.pos0, ch.pos0 + DOWN * sag, ch.pos1 + DOWN * sag, ch.pos1, u)
end

---------------------------------------------------------------- Lanterns
local function buildLantern(st, parent, ch, u, index)
	local L = CFG.Lanterns
	local H = st.bodyH
	local s = H * L.Size
	local lan = { chain = ch, u = u, parts = {}, phase = math.random() * TAU, rate = 0.7 + math.random() * 0.5, index = index }
	local function add(part, rel) part.Parent = parent; table.insert(lan.parts, { part = part, rel = rel }) end
	local meshes = ReplicatedStorage:FindFirstChild(CFG.Assets.Meshes or "")
	local frameT = meshes and meshes:FindFirstChild("Lantern_Frame", true)
	local glassT = meshes and meshes:FindFirstChild("Lantern_Glass", true)
	if frameT and frameT:IsA("MeshPart") and glassT and glassT:IsA("MeshPart") then
		local f = s / frameT.Size.Y
		local rel = frameT.CFrame:ToObjectSpace(glassT.CFrame)
		local fr = frameT:Clone(); fr.Size = frameT.Size * f
		fr.Anchored = true; fr.CanCollide = false; fr.CanQuery = false; fr.CanTouch = false; fr.CastShadow = false
		fr.Material = Enum.Material.Metal; fr.Color = COL.Iron
		add(fr, CFrame.new(0, -s / 2, 0))
		local gl = glassT:Clone(); gl.Size = glassT.Size * f
		gl.Anchored = true; gl.CanCollide = false; gl.CanQuery = false; gl.CanTouch = false; gl.CastShadow = false
		gl.Material = Enum.Material.Glass; gl.Color = COL.Frost; gl.Transparency = 0.35
		add(gl, CFrame.new(0, -s / 2, 0) * CFrame.new(rel.Position * f) * rel.Rotation)
	else
		local iron = { Material = Enum.Material.Metal, Color = COL.Iron }
		add(piece("Part", "Roof", Vector3.new(s * 0.62, s * 0.08, s * 0.62), iron, parent), CFrame.new(0, -s * 0.12, 0))
		add(piece("Part", "Base", Vector3.new(s * 0.6, s * 0.06, s * 0.6), iron, parent), CFrame.new(0, -s * 0.95, 0))
		for _, c in ipairs({ { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
			add(piece("Part", "Post", Vector3.new(s * 0.05, s * 0.8, s * 0.05), iron, parent), CFrame.new(c[1] * s * 0.26, -s * 0.54, c[2] * s * 0.26))
		end
		add(piece("Part", "Glass", Vector3.new(s * 0.48, s * 0.74, s * 0.48), { Material = Enum.Material.Glass, Color = COL.Frost, Transparency = 0.4 }, parent),
			CFrame.new(0, -s * 0.54, 0))
	end
	local core = piece("Part", "Core", Vector3.one * s * 0.2, { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = COL.LanternCore, Transparency = 1 }, parent)
	add(core, CFrame.new(0, -s * 0.54, 0))
	lan.core = core
	lan.light = ui("PointLight", { Color = COL.LanternLight, Brightness = 0, Range = H * L.LightRange, Shadows = false }, core)
	-- the short chain it hangs from
	lan.hook = ui("Attachment", {}, st.formation)
	lan.top = ui("Attachment", { Position = Vector3.zero }, lan.parts[1].part)
	lan.topRel = lan.parts[1].rel:Inverse() -- (the top of the lantern, in the first part's space)
	lan.top.CFrame = lan.topRel
	ui("Beam", { Attachment0 = lan.hook, Attachment1 = lan.top, Color = ColorSequence.new(COL.Iron), Width0 = H * CFG.Chains.Thickness * 0.5,
		Width1 = H * CFG.Chains.Thickness * 0.5, LightInfluence = 1, FaceCamera = true, Segments = 1 }, parent)
	for _, p in ipairs(lan.parts) do table.insert(st.lanternParts, p.part) end
	table.insert(st.lanterns, lan)
	return lan
end

---------------------------------------------------------------- Whirlpool
local function buildWhirlpool(st, parent)
	local W = CFG.Whirlpool
	local H = st.bodyH
	local D = H * W.Diameter
	local pool = piece("Part", "Whirlpool", Vector3.new(D, 0.05, D), { Transparency = 1 }, parent)
	local sg = ui("SurfaceGui", { Face = Enum.NormalId.Top, LightInfluence = 0, Brightness = 0, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(512, 512), MaxDistance = CFG.Detail.Mid, ResetOnSpawn = false }, pool)
	local spiral = ui("Frame", { Name = "Spiral", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, sg)
	local scale = ui("UIScale", {}, spiral)
	local layers = {}
	local A = CFG.Assets
	local function image(tex, size, color, transp, z)
		return ui("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size, size),
			BackgroundTransparency = 1, Image = tex, ImageColor3 = color, ImageTransparency = transp, ZIndex = z }, spiral)
	end
	-- a spiral drawn from short strokes, for when the textures aren't uploaded (arms wind inward the same way)
	local function strokes(arms, turns, steps, thick, color, transp, z, inner)
		local holder = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1, ZIndex = z }, spiral)
		for a = 0, arms - 1 do
			local prev
			for i = 0, steps do
				local u = i / steps
				local r = inner + (0.47 - inner) * u
				local th = a / arms * TAU - turns * TAU * math.log(r / inner) / math.log(0.47 / inner)
				local p = { 0.5 + r * math.cos(th), 0.5 + r * math.sin(th) }
				if prev then line(holder, prev[1], prev[2], p[1], p[2], thick * (0.4 + u), color, transp + 0.4 * u * u, z) end
				prev = p
			end
		end
		return holder
	end
	if A.CurrentsTexture and A.StreaksTexture then
		layers.outer = image(A.CurrentsTexture, 1.0, COL.Navy, 0.15, 1)
		layers.currents = image(A.CurrentsTexture, 0.86, COL.Cobalt, 0.1, 2)
		layers.streaks = image(A.StreaksTexture, 0.8, COL.Cyan, 0, 3)
	else
		disc(spiral, 0.98, COL.Navy, 0.45, 1)
		disc(spiral, 0.7, COL.Navy, 0.35, 1)
		layers.outer = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, spiral)
		layers.currents = strokes(4, 0.7, 12, 0.05, COL.Cobalt, 0.25, 2, 0.05)
		layers.streaks = strokes(8, 0.85, 14, 0.008, COL.Cyan, 0.05, 3, 0.07)
	end
	disc(spiral, 0.16, COL.Cyan, 0.65, 4) -- the glow round the core
	layers.core = disc(spiral, 0.055, COL.Ice, 0.05, 5)
	-- low mist (stays below the waist)
	local mist = ui("ParticleEmitter", { Texture = SMOKE, Color = ColorSequence.new(COL.Mist, COL.Navy), LightEmission = 0.2, LightInfluence = 0,
		Size = NumberSequence.new({ kp(0, H * 0.22), kp(1, H * 0.4) }), Transparency = NumberSequence.new({ kp(0, 1), kp(0.3, 0.8), kp(1, 1) }),
		Rate = 3 * PSCALE, Lifetime = NumberRange.new(3, 4), Speed = NumberRange.new(0, H * 0.02), Acceleration = Vector3.new(0, H * 0.015, 0),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, EmissionDirection = Enum.NormalId.Top,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-15, 15) }, pool)
	-- stone flecks and blue sparks drifting into the centre, fading as they reach the core
	local drift = {}
	local life = 2.2
	for i = 0, 5 do
		local a = i / 6 * TAU
		local r = D * 0.46
		local pos = Vector3.new(math.cos(a) * r, H * 0.04, math.sin(a) * r)
		local at = ui("Attachment", { CFrame = CFrame.lookAt(pos, Vector3.new(0, H * 0.04, 0)) }, pool)
		local fade = NumberSequence.new({ kp(0, 1), kp(0.15, 0.2), kp(0.75, 0.35), kp(1, 1) })
		table.insert(drift, ui("ParticleEmitter", { Texture = SPARK, Color = ColorSequence.new(COL.Cyan), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ kp(0, H * 0.02), kp(1, 0) }), Transparency = fade, Rate = W.Flecks / 12 * PSCALE, Lifetime = NumberRange.new(life),
			Speed = NumberRange.new(r / life), SpreadAngle = Vector2.new(6, 6), EmissionDirection = Enum.NormalId.Front }, at))
		table.insert(drift, ui("ParticleEmitter", { Texture = SPARK, Color = ColorSequence.new(COL.StoneDark), LightEmission = 0, LightInfluence = 1,
			Size = NumberSequence.new({ kp(0, H * 0.025), kp(1, H * 0.01) }), Transparency = fade, Rate = W.Flecks / 12 * PSCALE,
			Lifetime = NumberRange.new(life), Speed = NumberRange.new(r / life), SpreadAngle = Vector2.new(6, 6),
			EmissionDirection = Enum.NormalId.Front }, at))
	end
	st.pool = { part = pool, sg = sg, scale = scale, layers = layers, mist = mist, drift = drift }
end

---------------------------------------------------------------- build / lifecycle
local auras = {}

local function characterOf(model)
	local c = model.Parent
	while c and c ~= workspace and not c:FindFirstChildOfClass("Humanoid") do c = c.Parent end
	return c ~= workspace and c or nil
end

local function build(st)
	local H = st.bodyH
	local P, C = CFG.Pillars, CFG.Chains
	st.moving, st.chains, st.lanterns, st.lanternParts, st.pillars = {}, {}, {}, {}, {}
	st.groups = {
		Pillars = folder("Pillars", st.folder), Chains = folder("Chains", st.folder),
		Lanterns = folder("Lanterns", st.folder), Whirlpool = folder("Whirlpool", st.folder),
	}
	st.formation = piece("Part", "Formation", Vector3.one * 0.5, { Transparency = 1 }, st.groups.Pillars)
	-- the shortest pillar is Rise body heights tall (and, with the skyline rule on, clears the skyline)
	local shortest = H * P.Rise
	if CFG.Skyline.Enabled then shortest = math.max(shortest, CFG.Skyline.Top - st.groundY + CFG.Skyline.Margin) end
	for k = 1, 4 do
		local rise = math.min(shortest * (P.Stagger[k] or 1), P.MaxRise)
		st.pillars[k] = buildPillar(st, k, st.groups.Pillars, rise)
	end
	st.shortestRise = shortest
	-- chains: low and high rings between neighbouring pillars, and low ones down to the whirlpool's edge
	for k = 1, 4 do
		local a, b = st.pillars[k], st.pillars[k % 4 + 1]
		local function on(p, y) return p.onFace(y / math.cos(math.rad(P.Tilt))) end
		local low = chain(st, st.groups.Chains, on(a, H * C.LowHeight), on(b, H * C.LowHeight), C.Sag, false)
		low.ring = true
		chain(st, st.groups.Chains, on(a, a.rise * C.HighHeight), on(b, b.rise * C.HighHeight), C.Sag * 0.8, false).high = true
	end
	if C.ToWhirlpool then
		for k = 1, 4 do
			local p = st.pillars[k]
			local rim = Vector3.new(math.cos(p.ang), 0, math.sin(p.ang)) * H * CFG.Whirlpool.Diameter * 0.52 + Vector3.new(0, H * 0.03, 0)
			chain(st, st.groups.Chains, p.onFace(H * 1.0), rim, C.Sag * 0.6, true).spoke = k
		end
	end
	-- lanterns: one under each low ring chain, and two low ones on the chains to the whirlpool
	local n = 0
	for _, ch in ipairs(st.chains) do
		if ch.ring then n += 1; buildLantern(st, st.groups.Lanterns, ch, 0.5, n) end
	end
	for _, ch in ipairs(st.chains) do
		if ch.spoke == 1 or ch.spoke == 3 then n += 1; buildLantern(st, st.groups.Lanterns, ch, 0.42, n).low = true end
	end
	buildWhirlpool(st, st.groups.Whirlpool)
	-- when a pulse reaches each lantern (low ones from the chains, the others as their pillar lights up)
	for _, lan in ipairs(st.lanterns) do
		if lan.low then lan.flareAt = CFG.Pulse.ChainTime * 0.6
		else lan.flareAt = CFG.Pulse.ChainTime + ((lan.index - 1) % 4) * CFG.Pulse.Stagger + CFG.Pulse.ClimbTime * 0.08 end
	end
	-- the title (the height tag above the head) fades in once the vortex has settled
	local tag = st.char:FindFirstChild("Head") and st.char.Head:FindFirstChild("HeightTag")
	if tag then
		st.titleBits = {}
		for _, d in ipairs(tag:GetDescendants()) do
			if d:IsA("TextLabel") then table.insert(st.titleBits, { obj = d, prop = "TextTransparency", base = d.TextTransparency })
			elseif d:IsA("UIStroke") then table.insert(st.titleBits, { obj = d, prop = "Transparency", base = d.Transparency }) end
		end
		for _, b in ipairs(st.titleBits) do b.obj[b.prop] = 1 end
	end
end

local function add(model)
	if auras[model] then return end
	local core = model:WaitForChild("VortexCore", 5)
	local char = characterOf(model)
	if not core or not char or not model.Parent or auras[model] then return end
	local H = model:GetAttribute("AuraH") or 5
	local st = { model = model, core = core, char = char, bodyH = H, coreHeight = model:GetAttribute("CoreHeight") or 0.6, t = 0,
		nextPulse = CFG.Arrival.Time + 1.5, level = -1 }
	st.ignore = { char, fxRoot }
	local feet = core.Position - Vector3.new(0, H * st.coreHeight, 0)
	st.groundY = groundBelow(feet, H * 3, st.ignore, H * st.coreHeight) or feet.Y
	st.fpos = Vector3.new(feet.X, st.groundY, feet.Z)
	st.folder = folder(char.Name, fxRoot)
	build(st)
	auras[model] = st
end

local function remove(model)
	local st = auras[model]
	if st then
		st.folder:Destroy()
		auras[model] = nil
	end
end

-- detail levels: 3 = full, 2 = mid (simpler chains, fewer particles), 1 = far (towers and pulses only), 0 = hidden
local function setLevel(st, level)
	if st.level == level then return end
	st.level = level
	st.folder.Parent = level > 0 and fxRoot or nil
	st.groups.Chains.Parent = level >= 2 and st.folder or nil
	st.groups.Lanterns.Parent = level >= 2 and st.folder or nil
	st.groups.Whirlpool.Parent = level >= 2 and st.folder or nil
	local full = level == 3
	for _, ch in ipairs(st.chains) do
		if ch.edge then ch.edge.Enabled = full and not CFG.Assets.ChainTexture end
		if ch.high then
			for _, b in ipairs(ch.beams) do b.Enabled = full and (b ~= ch.edge or not CFG.Assets.ChainTexture) end
		end
	end
	for _, lan in ipairs(st.lanterns) do lan.light.Enabled = full end
	st.pool.mist.Enabled = full
	for _, e in ipairs(st.pool.drift) do e.Enabled = full end
	for _, p in ipairs(st.pillars) do p.mist.Enabled = level >= 2 or not MOBILE end
end

---------------------------------------------------------------- the one animation loop
local parts, cfs, order = {}, {}, {}
RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	table.clear(parts); table.clear(cfs); table.clear(order)
	for model, st in pairs(auras) do
		if not model.Parent then
			remove(model)
		elseif not st.core.Parent then
			setLevel(st, 0) -- streamed out for now (far away): hide it, and pick it up again when it streams back in
			local again = model:FindFirstChild("VortexCore")
			if again then st.core = again end
		else
			table.insert(order, st)
		end
	end
	-- the nearest auras get full detail, up to MaxFull
	for _, st in ipairs(order) do st.dist = (st.fpos - camPos).Magnitude end
	table.sort(order, function(a, b) return a.dist < b.dist end)
	local fullUsed = 0
	for _, st in ipairs(order) do
		local Dt = CFG.Detail
		local level = (st.dist < Dt.Near and fullUsed < Dt.MaxFull and 3) or (st.dist < Dt.Mid and 2) or (st.dist < Dt.Far and 1) or 0
		if level == 3 then fullUsed += 1 end
		setLevel(st, level)
		if level == 0 then continue end

		st.t += dt
		local t, H = st.t, st.bodyH
		local P = CFG.Pulse

		-- follow the player smoothly; the ground under the feet (the whirlpool hides when there isn't any close)
		local feet = st.core.Position - Vector3.new(0, H * st.coreHeight, 0)
		local gy = groundBelow(feet, H * CFG.Whirlpool.MaxGroundGap, st.ignore, H * st.coreHeight)
		if gy then st.groundY = gy end
		local target = Vector3.new(feet.X, st.groundY, feet.Z)
		st.fpos = st.fpos:Lerp(target, 1 - math.exp(-CFG.Pillars.Follow * dt))
		local F = CFrame.new(st.fpos)
		table.insert(parts, st.formation); table.insert(cfs, F)
		for _, m in ipairs(st.moving) do table.insert(parts, m.part); table.insert(cfs, F * m.rel) end

		-- arrival: mist gathers (0-0.8 s), lanterns light one by one (0.4-1.3 s), pillars rise out of a blue glow (0.9-2 s)
		local arrive = math.clamp(t / CFG.Arrival.Time, 0, 1)
		local arriving = t < CFG.Arrival.Time + 0.7
		if arriving then
			local reveal = smooth((t - 0.9) / 1.1)
			for _, pil in ipairs(st.pillars) do
				for _, m in ipairs(pil.parts) do m.part.LocalTransparencyModifier = 1 - reveal end
				pil.glowAtt1.CFrame = CFrame.fromMatrix(pil.glowBottom:Lerp(pil.glowTop, smooth((t - 0.7) / 1.2)), DOWN, Vector3.new(1, 0, 0))
				pil.glow.Brightness = 2 + 3 * bump(t - 1.5, 0.6)
			end
			if st.titleBits and t > CFG.Arrival.Time then
				local k = smooth((t - CFG.Arrival.Time) / 0.6)
				for _, b in ipairs(st.titleBits) do b.obj[b.prop] = 1 + (b.base - 1) * k end
			end
		elseif not st.arrived then
			st.arrived = true
			for _, pil in ipairs(st.pillars) do
				for _, m in ipairs(pil.parts) do m.part.LocalTransparencyModifier = 0 end
				pil.glowAtt1.CFrame = CFrame.fromMatrix(pil.glowTop, DOWN, Vector3.new(1, 0, 0))
				pil.glow.Brightness = 2
			end
			if st.titleBits then for _, b in ipairs(st.titleBits) do b.obj[b.prop] = b.base end end
		end

		-- the pulse
		if t >= st.nextPulse then st.pulseStart = t; st.nextPulse = t + P.Interval end
		local e = st.pulseStart and (t - st.pulseStart) or math.huge

		-- pillars: the pulse climbs each in turn and fades into the mist at the top
		for k, pil in ipairs(st.pillars) do
			local q = (e - P.ChainTime - (k - 1) * P.Stagger) / P.ClimbTime
			if q > 0 and q < 1.1 then
				local y1 = math.min(1, q) * pil.len * 0.97
				local y0 = math.max(0, y1 - pil.len * 0.18)
				pil.p0.Position = pil.onFace(y0); pil.p1.Position = pil.onFace(y1)
				pil.pulse.Enabled = true
				pil.pulse.Brightness = 3 * (1 - smooth((q - 0.8) / 0.3)) -- fades out at the top
			elseif pil.pulse.Enabled then
				pil.pulse.Enabled = false
			end
		end

		if st.level >= 2 then
			-- chains sway gently; the pulse runs along the low ones from the whirlpool out to the pillars
			for _, ch in ipairs(st.chains) do
				local s = ch.sag * (1 + CFG.Chains.Sway * 6 * math.sin(t * 0.6 + ch.phase))
				ch.curSag = s
				for _, b in ipairs(ch.beams) do b.CurveSize0 = s; b.CurveSize1 = -s end
				if ch.pulse then
					local x = 1 - (e / P.ChainTime)
					ch.pulse.Transparency = (x > 0 and x < 1) and band(x, 0.12, 0.05) or HIDDEN
				end
			end
			-- lanterns: uneven sway; they light one by one on arrival and flare once when the pulse reaches them
			local L = CFG.Lanterns
			for i, lan in ipairs(st.lanterns) do
				local hook = chainPoint(lan.chain, lan.u, lan.chain.curSag or lan.chain.sag)
				lan.hook.Position = hook
				local sw = math.rad(L.Sway)
				local swing = CFrame.Angles(sw * math.sin(t * lan.rate + lan.phase), 0, sw * 0.7 * math.sin(t * lan.rate * 1.37 + lan.phase * 2))
				local base = F * CFrame.new(hook) * swing
				for _, p in ipairs(lan.parts) do table.insert(parts, p.part); table.insert(cfs, base * p.rel) end
				local lit = smooth((t - (0.4 + 0.15 * (i - 1))) / 0.3)
				local flare = bump(e - lan.flareAt, 0.45)
				lan.core.Transparency = 1 - lit * (0.9 + 0.1 * flare)
				lan.core.Color = COL.LanternCore:Lerp(Color3.new(1, 1, 1), flare)
				lan.light.Brightness = lit * L.Brightness * (1 + L.Flare * flare) * (0.92 + 0.08 * math.sin(t * 3.1 + lan.phase))
			end
			-- the whirlpool: turns steadily inward, tightens with each pulse, forms on arrival
			local pool = st.pool
			local W = CFG.Whirlpool
			pool.sg.Enabled = gy ~= nil
			table.insert(parts, pool.part); table.insert(cfs, CFrame.new(st.fpos + Vector3.new(0, 0.06, 0)))
			local spin = math.deg(t * W.Spin)
			pool.layers.outer.Rotation = -spin * 0.5 -- (anticlockwise seen from above = flowing inward)
			pool.layers.currents.Rotation = -spin
			pool.layers.streaks.Rotation = -spin * 1.6
			local tight = bump(e - 0.35, 0.4)
			pool.scale.Scale = (1.5 - 0.5 * smooth(arrive / 0.4)) * (1 - P.Tighten * tight)
			pool.sg.Brightness = W.Brightness * smooth(t / 0.8) * (1 + 0.5 * tight)
			pool.layers.core.BackgroundTransparency = 0.05 + 0.2 * (1 - tight)
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(m) task.spawn(add, m) end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
for _, m in ipairs(CollectionService:GetTagged(TAG)) do task.spawn(add, m) end
