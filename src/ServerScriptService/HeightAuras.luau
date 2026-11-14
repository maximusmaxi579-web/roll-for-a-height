--[[ Height auras + height accessories.
  Every height except Average gets a particle aura and one or more themed accessories.
  Called from HeightRNGServer (applyGear) after the character is scaled.
  Accessories skip a slot (Head / Right / Left) when the player is wearing crafted gear there.
  Moving bits (dribbling basketball, orbiting clouds, blinking light) are animated on each client
  by StarterPlayerScripts.AuraAnimator, using the tags AuraBounce / AuraOrbit / AuraBlink. ]]
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Auras = {}

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local PI = math.pi
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARKS = "rbxasset://textures/particles/fire_sparks_main.dds"
local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local METAL, NEON, WOOD = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Wood

---------------------------------------------------------------- helpers
local function newPart(m, size, cf, color, mat, shape)
	local p = Instance.new("Part")
	if shape then p.Shape = shape end
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
	p.CastShadow = false
	p.Parent = m
	return p
end

-- a part welded (rigidly, where it is now) to `base`
local function gp(m, base, size, cf, color, mat, shape)
	local p = newPart(m, size, cf, color, mat, shape)
	local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = p; w.Parent = p
	return p
end

local function cylY(len, dia) return V(len, dia, dia) end -- use with an A(0,0,PI/2) rotation so the axis points up
local UP = A(0, 0, PI / 2)
local FWD = A(0, PI / 2, 0) -- cylinder axis along Z (facing forward)

local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

-- particle emitter around the body. o: color (Color3 or ColorSequence), tex, size, rate, life, speed, rise, alpha, light, shape
local function emitter(parent, s, o)
	local e = Instance.new("ParticleEmitter")
	e.Texture = o.tex or SPARK
	e.Color = typeof(o.color) == "ColorSequence" and o.color or ColorSequence.new(o.color)
	e.LightEmission = o.light or 1
	local size = (o.size or 0.5) * s
	e.Size = NumberSequence.new({ kp(0, 0), kp(0.25, size), kp(1, size * (o.endSize or 0.2)) })
	local a = o.alpha or 0.2
	e.Transparency = NumberSequence.new({ kp(0, 1), kp(0.2, a), kp(0.8, a + (1 - a) * 0.4), kp(1, 1) })
	e.Rate = o.rate or 8
	local life = o.life or 1.4
	e.Lifetime = NumberRange.new(life, life * 1.5)
	e.Speed = NumberRange.new((o.speed or 0.6) * s, (o.speed or 0.6) * s * 1.6)
	e.Acceleration = V(0, (o.rise or 1.5) * s, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-(o.spin or 60), o.spin or 60)
	e.Drag = o.drag or 0
	e.Shape = o.shape or Enum.ParticleEmitterShape.Cylinder
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.EmissionDirection = Enum.NormalId.Top
	e.LightInfluence = 0
	e.Parent = parent
	return e
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)) })
local function grad(a, b) return ColorSequence.new(a, b) end
local rgb = Color3.fromRGB

---------------------------------------------------------------- auras (one table per height)
-- each entry: list of emitter settings; light = PointLight color/brightness; ring = extra emitter at the feet
local AURAS = {
	Tall = { { color = rgb(190, 235, 160), rate = 5, size = 0.35 } },
	Lanky = { { color = rgb(150, 205, 255), rate = 7, size = 0.4, spin = 200 } },
	Big = { { color = rgb(110, 235, 110), rate = 9, size = 0.45 }, { tex = SMOKE, color = rgb(90, 200, 90), rate = 3, size = 1.2, alpha = 0.75, light = 0.3, rise = 0.5 } },
	Huge = { { color = rgb(80, 220, 210), rate = 10, size = 0.6, alpha = 0.35, rise = 2.5, spin = 20 }, { color = rgb(200, 255, 250), rate = 6, size = 0.25 } },
	Towering = { { color = rgb(255, 225, 90), rate = 14, size = 0.5 }, light = { rgb(255, 225, 90), 1.2 } },
	Giant = { { tex = FIRE, color = grad(rgb(255, 180, 60), rgb(255, 80, 20)), rate = 14, size = 0.7, rise = 3, alpha = 0.3 },
		{ tex = SPARKS, color = rgb(255, 170, 60), rate = 8, size = 0.25, rise = 4 }, light = { rgb(255, 150, 50), 1.5 } },
	Mega = { { color = grad(rgb(255, 120, 180), rgb(255, 210, 230)), rate = 16, size = 0.55 }, { color = rgb(255, 255, 255), rate = 6, size = 0.25 }, light = { rgb(255, 120, 180), 1.3 } },
	Titan = { { tex = FIRE, color = grad(rgb(255, 90, 70), rgb(160, 0, 0)), rate = 18, size = 0.8, rise = 3, alpha = 0.25 },
		{ tex = SMOKE, color = rgb(60, 20, 20), rate = 4, size = 1.5, alpha = 0.6, light = 0, rise = 1 }, light = { rgb(255, 70, 70), 1.6 }, ring = rgb(255, 80, 60) },
	Behemoth = { { tex = SMOKE, color = grad(rgb(180, 110, 255), rgb(70, 20, 120)), rate = 10, size = 1.4, alpha = 0.5, light = 0.6, rise = 1 },
		{ tex = SPARKS, color = rgb(210, 160, 255), rate = 12, size = 0.3, rise = 3 }, light = { rgb(180, 110, 255), 1.8 }, ring = rgb(180, 110, 255) },
	Colossal = { { color = grad(rgb(255, 230, 120), rgb(255, 170, 40)), rate = 22, size = 0.55 }, { tex = SPARKS, color = rgb(255, 215, 80), rate = 10, size = 0.3, rise = 5 },
		light = { rgb(255, 215, 80), 2 }, ring = rgb(255, 200, 70) },
	Goliath = { { tex = SMOKE, color = grad(rgb(215, 160, 100), rgb(140, 90, 50)), rate = 8, size = 1.3, alpha = 0.6, light = 0.2, rise = 0.6 },
		{ color = rgb(230, 150, 80), rate = 14, size = 0.4 }, light = { rgb(205, 125, 60), 1.6 }, ring = rgb(220, 140, 70) },
	Hercules = { { color = grad(rgb(255, 245, 180), rgb(255, 190, 50)), rate = 26, size = 0.6 }, { tex = SPARKS, color = rgb(255, 255, 220), rate = 20, size = 0.35, rise = 6, spin = 300 },
		light = { rgb(255, 200, 80), 2.5 }, ring = rgb(255, 220, 120) },
	Skyscraper = { { color = RAINBOW, rate = 30, size = 0.6 }, { tex = SPARKS, color = RAINBOW, rate = 14, size = 0.3, rise = 6 },
		light = { rgb(140, 220, 255), 2.5 }, ring = RAINBOW },
}

---------------------------------------------------------------- accessories
-- P = { root, head, torso, rh, lh, hum, floorY (feet height in root space), top (top of head CFrame), face (front of head CFrame) }
local ITEMS = {}

-- TALL: backwards baseball cap
ITEMS.Tall = { { slot = "Head", build = function(m, P, s)
	local G = rgb(70, 160, 80)
	gp(m, P.head, cylY(0.45 * s, 1.25 * s), P.top * C(0, 0.12 * s, 0) * UP, G, nil, CYL)
	gp(m, P.head, V(0.95, 0.08, 0.7) * s, P.top * C(0, -0.05 * s, 0.8 * s), G)
	gp(m, P.head, V(0.16, 0.16, 0.16) * s, P.top * C(0, 0.38 * s, 0), rgb(240, 240, 240), nil, BALL)
end } }

-- LANKY: headphones
ITEMS.Lanky = { { slot = "Head", build = function(m, P, s)
	local hx, hy = P.head.Size.X, P.head.Size.Y
	local DARK, BLUE = rgb(35, 38, 48), rgb(110, 190, 255)
	gp(m, P.head, V(hx + 0.36 * s, 0.12 * s, 0.22 * s), P.head.CFrame * C(0, hy / 2 + 0.1 * s, 0), DARK)
	for _, side in ipairs({ -1, 1 }) do
		local x = side * (hx / 2 + 0.12 * s)
		gp(m, P.head, V(0.12 * s, hy / 2 + 0.05 * s, 0.2 * s), P.head.CFrame * C(x, hy / 4 + 0.05 * s, 0), DARK)
		gp(m, P.head, V(0.28 * s, 0.7 * s, 0.7 * s), P.head.CFrame * C(x, 0, 0), DARK, nil, CYL)
		gp(m, P.head, V(0.05 * s, 0.5 * s, 0.5 * s), P.head.CFrame * C(x + side * 0.15 * s, 0, 0), BLUE, NEON, CYL)
	end
end } }

-- BIG: cool sunglasses
ITEMS.Big = { { slot = "Head", build = function(m, P, s)
	local hx = P.head.Size.X
	local BLACK = rgb(15, 15, 20)
	for _, side in ipairs({ -1, 1 }) do
		local l = gp(m, P.head, V(0.42, 0.26, 0.06) * s, P.face * C(side * 0.24 * s, 0.12 * s, -0.04 * s), BLACK, Enum.Material.Glass)
		l.Reflectance = 0.4
		gp(m, P.head, V(0.05 * s, 0.05 * s, P.head.Size.Z * 0.75), P.head.CFrame * C(side * (hx / 2 + 0.01 * s), 0.17 * s, -P.head.Size.Z * 0.12), BLACK)
	end
	gp(m, P.head, V(0.9, 0.06, 0.07) * s, P.face * C(0, 0.24 * s, -0.05 * s), BLACK)
end } }

-- HUGE: gold chain with a gem medallion
ITEMS.Huge = { { slot = "Chest", build = function(m, P, s)
	local GOLD = rgb(250, 200, 60)
	local t = P.torso
	local front = t.CFrame * C(0, 0, -t.Size.Z / 2 - 0.03 * s)
	for _, side in ipairs({ -1, 1 }) do
		for i = 0, 6 do
			local f = i / 6
			gp(m, t, V(0.15, 0.15, 0.15) * s, front * C(side * (0.5 - 0.5 * f) * s, (0.65 - 0.65 * f) * s, 0), GOLD, METAL, BALL)
		end
	end
	gp(m, t, V(0.08 * s, 0.5 * s, 0.5 * s), front * C(0, -0.22 * s, -0.02 * s) * FWD, GOLD, METAL, CYL)
	gp(m, t, V(0.06 * s, 0.25 * s, 0.25 * s), front * C(0, -0.22 * s, -0.07 * s) * FWD, rgb(80, 220, 210), NEON, CYL)
end } }

-- TOWERING: top hat
ITEMS.Towering = { { slot = "Head", build = function(m, P, s)
	local BLACK = rgb(25, 25, 30)
	gp(m, P.head, cylY(1.1 * s, 1.0 * s), P.top * C(0, 0.55 * s, 0) * UP, BLACK, nil, CYL)
	gp(m, P.head, cylY(0.08 * s, 1.6 * s), P.top * C(0, 0.03 * s, 0) * UP, BLACK, nil, CYL)
	gp(m, P.head, cylY(0.22 * s, 1.04 * s), P.top * C(0, 0.2 * s, 0) * UP, rgb(255, 225, 90), nil, CYL)
end } }

-- GIANT (taller than a basketball hoop): sweatband + a basketball dribbling from the right hand
ITEMS.Giant = {
	{ slot = "Head", build = function(m, P, s)
		local d = math.max(P.head.Size.X, P.head.Size.Z) * 1.06
		gp(m, P.head, cylY(0.22 * s, d), P.head.CFrame * C(0, P.head.Size.Y * 0.22, 0) * UP, rgb(220, 40, 40), Enum.Material.Fabric, CYL)
	end },
	{ slot = "Right", build = function(m, P, s)
		local root = P.root
		local hand = root.CFrame:PointToObjectSpace(P.rh.Position)
		local d = 0.9 * s
		local x, z = hand.X + 0.2 * s, hand.Z - 0.6 * s
		local floor = P.floorY + d / 2
		local top = hand.Y - P.rh.Size.Y / 2 - d / 2
		local ball = newPart(m, V(d, d, d), root.CFrame * C(x, top, z), rgb(225, 105, 30), Enum.Material.Fabric, BALL)
		ball.Name = "Basketball"
		for _, rot in ipairs({ CFrame.identity, FWD, UP }) do
			gp(m, ball, V(0.03 * d, 1.04 * d, 1.04 * d), ball.CFrame * rot, rgb(20, 20, 20), nil, CYL)
		end
		local w = Instance.new("Weld"); w.Name = "BounceWeld"; w.Part0 = root; w.Part1 = ball; w.C0 = C(x, top, z); w.Parent = ball
		ball:SetAttribute("X", x); ball:SetAttribute("Z", z)
		ball:SetAttribute("Floor", floor); ball:SetAttribute("Top", top)
		ball:SetAttribute("Period", 0.55 * math.sqrt(s))
		CollectionService:AddTag(ball, "AuraBounce")
	end },
}

-- MEGA (taller than a giraffe): a little giraffe riding on your shoulder
ITEMS.Mega = { { slot = "Shoulder", build = function(m, P, s)
	local t = P.torso
	local g = 1.3 * s
	local base = t.CFrame * C(-(t.Size.X / 2 - 0.15 * s), t.Size.Y / 2, 0) * A(0, 0.5, 0) -- out on the shoulder, turned slightly outward
	local YEL, BROWN = rgb(235, 185, 75), rgb(130, 75, 35)
	local body = gp(m, t, V(0.35, 0.35, 0.7) * g, base * C(0, 0.55 * g, 0), YEL)
	for _, lx in ipairs({ -0.12, 0.12 }) do
		for _, lz in ipairs({ -0.25, 0.25 }) do
			gp(m, t, V(0.1, 0.45, 0.1) * g, base * C(lx * g, 0.2 * g, lz * g), YEL)
		end
	end
	gp(m, t, V(0.14, 0.85, 0.14) * g, base * C(0, 1.0 * g, -0.42 * g) * A(-0.3, 0, 0), YEL)
	gp(m, t, V(0.16, 0.17, 0.34) * g, base * C(0, 1.45 * g, -0.62 * g), YEL)
	for _, ox in ipairs({ -0.05, 0.05 }) do
		gp(m, t, V(0.04, 0.13, 0.04) * g, base * C(ox * g, 1.58 * g, -0.52 * g), BROWN)
	end
	gp(m, t, V(0.04, 0.3, 0.04) * g, base * C(0, 0.6 * g, 0.38 * g) * A(0.5, 0, 0), BROWN)
	for i, sp in ipairs({ { 0.1, -0.2 }, { -0.05, 0.05 }, { 0.08, 0.22 } }) do
		for _, side in ipairs({ -1, 1 }) do
			gp(m, t, V(0.02, 0.11, 0.13) * g, body.CFrame * C(side * 0.18 * g, sp[1] * g, sp[2] * g), BROWN)
		end
	end
end } }

-- TITAN (as tall as a double-decker bus): bus driver cap
ITEMS.Titan = { { slot = "Head", build = function(m, P, s)
	local NAVY, GOLD = rgb(30, 40, 80), rgb(250, 200, 60)
	gp(m, P.head, cylY(0.4 * s, 1.2 * s), P.top * C(0, 0.12 * s, 0) * UP, NAVY, nil, CYL)
	gp(m, P.head, cylY(0.14 * s, 1.45 * s), P.top * C(0, 0.38 * s, 0) * UP, NAVY, nil, CYL)
	gp(m, P.head, V(0.95, 0.07, 0.45) * s, P.top * C(0, -0.02 * s, -0.75 * s) * A(-0.15, 0, 0), rgb(15, 15, 20))
	gp(m, P.head, V(0.32, 0.2, 0.05) * s, P.top * C(0, 0.2 * s, -0.62 * s), GOLD, METAL)
end } }

-- BEHEMOTH (taller than a house): builder's hard hat with a headlamp
ITEMS.Behemoth = { { slot = "Head", build = function(m, P, s)
	local YEL = rgb(255, 200, 30)
	gp(m, P.head, V(1.35, 1.35, 1.35) * s, P.top * C(0, -0.12 * s, 0), YEL, nil, BALL)
	gp(m, P.head, cylY(0.08 * s, 1.65 * s), P.top * C(0, -0.1 * s, 0) * UP, YEL, nil, CYL)
	gp(m, P.head, V(0.18, 0.12, 1.25) * s, P.top * C(0, 0.55 * s, 0), rgb(240, 185, 20))
	local lamp = gp(m, P.head, V(0.3, 0.3, 0.12) * s, P.top * C(0, 0.2 * s, -0.66 * s), rgb(255, 255, 230), NEON)
	local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Range = 24 * s ^ 0.5; sl.Brightness = 3; sl.Angle = 50
	sl.Color = rgb(255, 250, 220); sl.Parent = lamp
end } }

-- COLOSSAL (taller than a T-Rex): a giant dinosaur bone club
ITEMS.Colossal = { { slot = "Right", build = function(m, P, s)
	local hand = P.rh
	local at = hand.CFrame * C(0, -hand.Size.Y / 2, 0)
	local BONE = rgb(235, 225, 200)
	gp(m, hand, V(0.32, 0.32, 2.4) * s, at * C(0, -0.1 * s, -0.9 * s), BONE)
	for _, z in ipairs({ 0.3, -2.1 }) do
		for _, x in ipairs({ -0.17, 0.17 }) do
			gp(m, hand, V(0.5, 0.5, 0.5) * s, at * C(x * s, -0.1 * s, z * s), BONE, nil, BALL)
		end
	end
end } }

-- GOLIATH: bronze warrior helmet + round shield
ITEMS.Goliath = {
	{ slot = "Head", build = function(m, P, s)
		local BRONZE = rgb(205, 125, 60)
		gp(m, P.head, V(1.32, 1.32, 1.32) * s, P.top * C(0, -0.2 * s, 0.03 * s), BRONZE, METAL, BALL)
		gp(m, P.head, V(0.12, 0.45, 0.06) * s, P.face * C(0, 0.05 * s, -0.04 * s), BRONZE, METAL)
		gp(m, P.head, V(0.14, 0.45, 1.4) * s, P.top * C(0, 0.5 * s, 0.05 * s), rgb(170, 30, 30), Enum.Material.Fabric)
	end },
	{ slot = "Left", build = function(m, P, s)
		local arm = P.lh
		local BRONZE = rgb(205, 125, 60)
		local side = arm.CFrame * C(-(arm.Size.X / 2 + 0.12 * s), 0.6 * s, 0)
		gp(m, arm, V(0.15, 2.2, 2.2) * s, side, BRONZE, METAL, CYL)
		gp(m, arm, V(0.17, 1.6, 1.6) * s, side * C(-0.02 * s, 0, 0), rgb(150, 85, 40), METAL, CYL)
		gp(m, arm, V(0.5, 0.5, 0.5) * s, side * C(-0.1 * s, 0, 0), BRONZE, METAL, BALL)
	end },
}

-- HERCULES: golden laurel wreath + wooden club
ITEMS.Hercules = {
	{ slot = "Head", build = function(m, P, s)
		local r = math.max(P.head.Size.X, P.head.Size.Z) / 2 + 0.03 * s
		local ring = P.top * C(0, -0.18 * s, 0)
		for k = 0, 11 do
			local a = (k / 12) * PI * 2
			if k ~= 0 then -- leave a gap at the front, like a real wreath
				gp(m, P.head, V(0.3, 0.1, 0.16) * s, ring * A(0, a, 0) * C(0, 0, -r) * A(0, 0, (k % 2 == 0) and 0.5 or -0.5), rgb(250, 205, 70), METAL)
			end
		end
	end },
	{ slot = "Right", build = function(m, P, s)
		local hand = P.rh
		local at = hand.CFrame * C(0, -hand.Size.Y / 2, 0)
		local BROWN = rgb(120, 78, 42)
		gp(m, hand, V(0.9, 0.3, 0.3) * s, at * C(0, -0.1 * s, -0.25 * s) * FWD, BROWN, WOOD, CYL)
		gp(m, hand, V(1.0, 0.45, 0.45) * s, at * C(0, -0.1 * s, -1.1 * s) * FWD, BROWN, WOOD, CYL)
		gp(m, hand, V(0.9, 0.62, 0.62) * s, at * C(0, -0.1 * s, -1.95 * s) * FWD, BROWN, WOOD, CYL)
		gp(m, hand, V(0.7, 0.7, 0.7) * s, at * C(0, -0.1 * s, -2.4 * s), BROWN, WOOD, BALL)
	end },
}

-- SKYSCRAPER: rooftop antenna with a blinking red light + clouds orbiting your head
ITEMS.Skyscraper = {
	{ slot = "Head", build = function(m, P, s)
		local GREY = rgb(170, 175, 185)
		gp(m, P.head, V(0.6, 0.25, 0.6) * s, P.top * C(0, 0.1 * s, 0), rgb(90, 95, 105), METAL)
		gp(m, P.head, V(0.1, 1.6, 0.1) * s, P.top * C(0, 1.0 * s, 0), GREY, METAL)
		gp(m, P.head, V(0.6, 0.06, 0.06) * s, P.top * C(0, 0.7 * s, 0), GREY, METAL)
		gp(m, P.head, V(0.4, 0.06, 0.06) * s, P.top * C(0, 1.15 * s, 0), GREY, METAL)
		local tip = gp(m, P.head, V(0.28, 0.28, 0.28) * s, P.top * C(0, 1.85 * s, 0), rgb(255, 40, 40), NEON, BALL)
		local l = Instance.new("PointLight"); l.Color = rgb(255, 40, 40); l.Range = 6 * s ^ 0.5; l.Brightness = 2; l.Parent = tip
		CollectionService:AddTag(tip, "AuraBlink")
	end },
	{ slot = "Orbit", build = function(m, P, s)
		local root = P.root
		local y = root.CFrame:PointToObjectSpace(P.head.Position).Y - 0.3 * s
		for i = 1, 3 do
			local phase = (i - 1) / 3 * PI * 2
			local r = 2.6 * s
			local c0 = A(0, phase, 0) * C(r, y + (i - 2) * 0.3 * s, 0)
			local cloud = newPart(m, V(0.9, 0.9, 0.9) * s, root.CFrame * c0, rgb(250, 250, 255), nil, BALL)
			cloud.Transparency = 0.05
			for _, pf in ipairs({ { 0.5, -0.1, 0.65 }, { -0.5, -0.12, 0.7 }, { 0, 0.15, 0.75 } }) do
				local puff = gp(m, cloud, V(pf[3], pf[3], pf[3]) * s, cloud.CFrame * C(0, pf[2] * s, pf[1] * s), rgb(245, 248, 255), nil, BALL)
				puff.Transparency = 0.05
			end
			local w = Instance.new("Weld"); w.Name = "OrbitWeld"; w.Part0 = root; w.Part1 = cloud; w.C0 = c0; w.Parent = cloud
			cloud:SetAttribute("Radius", r); cloud:SetAttribute("Y", y + (i - 2) * 0.3 * s)
			cloud:SetAttribute("Phase", phase); cloud:SetAttribute("Speed", 0.6)
			CollectionService:AddTag(cloud, "AuraOrbit")
		end
	end },
}

---------------------------------------------------------------- apply
function Auras.Clear(char)
	for _, old in ipairs(char:GetChildren()) do
		if old.Name == "HeightAura" then old:Destroy() end
	end
end

local build

-- char: the scaled character, h: height entry from Heights.List, worn: { slot = gearName } (crafted gear)
-- Right after ScaleTo the limbs haven't moved to their new spots yet, so we build a couple of frames later.
local tokens = setmetatable({}, { __mode = "k" })
function Auras.Apply(char, h, worn)
	Auras.Clear(char)
	tokens[char] = nil
	if not h or h.Name == "Average" then return end
	local token = {}
	tokens[char] = token
	task.spawn(function()
		RunService.Heartbeat:Wait(); RunService.Heartbeat:Wait()
		if tokens[char] ~= token or not char.Parent then return end -- a newer Apply happened meanwhile
		Auras.Clear(char)
		build(char, h, worn)
	end)
end

function build(char, h, worn)
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local head = char:FindFirstChild("Head")
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not root or not hum or not head or not torso then return end
	local s = 1
	pcall(function() s = char:GetScale() end)
	worn = worn or {}

	local m = Instance.new("Model"); m.Name = "HeightAura"
	m.Parent = char

	-- aura: an invisible cylinder around the body that particles drift off of
	local floorY = -(root.Size.Y / 2 + hum.HipHeight)
	local bodyH = (root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2) - floorY
	local field = newPart(m, V(bodyH, 2.6 * s, 2.6 * s), root.CFrame * C(0, floorY + bodyH / 2, 0) * UP, Color3.new(1, 1, 1), nil, CYL)
	field.Name = "AuraField"; field.Transparency = 1
	local fw = Instance.new("WeldConstraint"); fw.Part0 = root; fw.Part1 = field; fw.Parent = field
	-- the field part is rotated so its +X axis points up; particles emit along +X (NormalId.Right)
	local cfg = AURAS[h.Name]
	if cfg then
		for _, o in ipairs(cfg) do
			local e = emitter(field, s, o)
			e.EmissionDirection = Enum.NormalId.Right -- +X of the field = world up
		end
		if cfg.light then
			local l = Instance.new("PointLight"); l.Color = cfg.light[1]; l.Brightness = cfg.light[2]; l.Range = math.min(10 * s ^ 0.6, 60)
			l.Shadows = false; l.Parent = field
		end
		if cfg.ring then
			-- glowing swirl at the feet for the rarest heights
			local feet = newPart(m, V(0.2 * s, 4 * s, 4 * s), root.CFrame * C(0, floorY + 0.1 * s, 0) * UP, Color3.new(1, 1, 1), nil, CYL)
			feet.Name = "AuraFeet"; feet.Transparency = 1
			local w = Instance.new("WeldConstraint"); w.Part0 = root; w.Part1 = feet; w.Parent = feet
			local e = emitter(feet, s, { color = cfg.ring, rate = 25, size = 0.45, life = 0.9, speed = 0.3, rise = 0.6, spin = 120 })
			e.EmissionDirection = Enum.NormalId.Right
			e.ShapePartial = 1
		end
	end

	-- accessories
	local P = {
		root = root, hum = hum, head = head, torso = torso, floorY = floorY,
		rh = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"),
		lh = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm"),
		top = head.CFrame * C(0, head.Size.Y / 2, 0),
		face = head.CFrame * C(0, 0, -head.Size.Z / 2),
	}
	-- the shield goes on the forearm, not the hand
	P.lh = char:FindFirstChild("LeftLowerArm") or P.lh
	for _, item in ipairs(ITEMS[h.Name] or {}) do
		local needs = (item.slot == "Right" and P.rh) or (item.slot == "Left" and P.lh) or true
		if needs and not worn[item.slot] then
			local ok, err = pcall(item.build, m, P, s)
			if not ok then warn("[HeightAuras] " .. h.Name .. " " .. item.slot .. ": " .. tostring(err)) end
		end
	end
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.CollisionGroup = root.CollisionGroup end
	end
end

return Auras
