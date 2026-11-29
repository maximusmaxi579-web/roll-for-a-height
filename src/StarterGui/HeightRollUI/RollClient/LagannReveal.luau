--[[ LagannReveal - Lagann's 25-second discovery cutscene, in FIRST PERSON (you are the pilot).

  Quiet and dark: deep underground, you follow strange pale-cyan spirals in the rock down to a tiny metal drill tip,
  lift your goggles, turn and find a huge face buried in the rock - Lagann - whose eye lights up green. You pull your
  jacket aside: the little drill pendant on your chest glows the same green. Hold, fade, back to the game.

  Everything is built in a separate presentation stage far from the map (a closed cave), so the real player and the
  map are never moved or changed. The real character is only held still while it plays.

  API
    local LagannReveal = require(path.to.LagannReveal)
    LagannReveal.Play(character)  -- plays it (yields until it's over); returns true if it played
    LagannReveal.Cancel()         -- ends it early; everything is put back
  (RollClient calls LagannReveal.play(h, helpers) when someone rolls Lagann.)

  The stage, inside workspace.LagannRevealStage while it plays:
    Cave         walls, floor, ceiling, crevices, teal highlights, rubble
    Spiral       the rock column and its pale-cyan corkscrew ribbons
    DrillTip     the small metal drill tip at the bottom of the spiral
    Lagann       the partly buried robot (ReplicatedStorage.HeightRNG.LagannRobot) and the Rubble that hides most of it
    Pilot        first-person arms, hands, goggles, jacket, chest and the drill pendant (moved with the camera)
    DiggingTool  the drill in your right hand (ReplicatedStorage.LagannDrill, or a cone of parts)
    Effects      dust, lights
  Camera markers and timings are in CONFIG (stage-local positions, in studs).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local M = {}

---------------------------------------------------------------- CONFIG (edit freely)
local CONFIG = {
	Duration = 25,
	-- when each shot starts (seconds)
	Shots = {
		Opening = 0,      -- abstract close-up of the spiral forms
		Follow = 6,       -- follow the spiral down to the tiny drill tip
		DrillDetail = 12.5, -- extreme close-up of the drill tip
		Notice = 14.5,    -- (first person) you lift your goggles
		Lagann = 17,      -- turn: the face in the rock, its eye lights up
		CoreDrill = 20,   -- look down, pull the jacket aside: the pendant glows
		Hold = 22.5,      -- look back up at Lagann, breathe, fade
	},
	FadeOut = 0.9,        -- the fade to black at the end
	Letterbox = false,    -- cinematic bars (kept thin so mobile still sees everything)
	Volume = 1,
	ReducedMotion = false, -- (also on for players with the ReducedMotion attribute) no head bob or sway

	Colors = {
		Rock = Color3.fromRGB(34, 43, 66),        -- dark navy rock
		RockLight = Color3.fromRGB(54, 68, 98),
		Teal = Color3.fromRGB(70, 140, 150),      -- cold teal highlights
		Ribbon = Color3.fromRGB(120, 200, 212),   -- the pale cyan spirals
		Goggle = Color3.fromRGB(200, 228, 255),   -- the goggles' cool white-blue light
		Eye = Color3.fromRGB(110, 255, 140),      -- Lagann's eye (green in this scene)
		Pendant = Color3.fromRGB(90, 255, 140),   -- the core drill's emerald glow
		Jacket = Color3.fromRGB(32, 32, 42),
		Shirt = Color3.fromRGB(46, 40, 40),
		Skin = nil,                               -- nil = your avatar's skin colour
	},

	-- stage-local positions (studs). The stage is closed, so nothing outside shows.
	Markers = {
		Eye = Vector3.new(-0.8, 4.2, -3.4),        -- your eyes for the first-person shots
		SpiralBase = Vector3.new(3.2, 0, -8.5),    -- foot of the spiral column
		SpiralTop = 7.6,                           -- how high the spirals start
		Lagann = Vector3.new(-8.2, -1.75, -9.6),   -- Lagann's ground point (mostly under the floor)
		LaganScale = 1.25,
	},
	FOV = { Opening = 34, Follow = 46, DrillDetail = 26, POV = 70 },

	Sounds = { -- free Roblox Creator Store audio
		Ambience = 273398061,       -- "Cave Ambience"
		Creak = 107480513009908,    -- small rocks rumbling (played quietly, pitched down)
		Cloth = 9113837381,         -- "Cloth Rub Soft Rustle"
		Hum = 9125446564,           -- deep resonant machine hum (very quiet)
		Tone = 73125498027568,      -- a chime, pitched down for the pendant's resonant tone
		Drip1 = 9126190343,         -- "Water Drips Into Filled Bowl Cave" (Pro Sound Effects)
		Drip2 = 9126190246,         -- another take of the cave drips
		RockSlide = 9118691272,     -- "Rocks Movement 5": shale sliding into dirt (dust falling off Lagann's face)
		Gravel = 9118690424,        -- "Rocks Movement 4", quiet: your feet shifting on the gravel
		Servo = 9118340555,         -- "Robot Servo 16", pitched down: something mechanical waking up
		Click = 9112939365,         -- a switch click: the goggles snapping up onto your forehead
		Heartbeat = 6202853067,     -- "Heartbeat (loop)": the tension as you notice the face
		Shimmer = 9116418035,       -- "Magic Tone Falling Shimmer": the drill tip's glint and the pendant's glow
	},
	-- the sound timeline: { time, sound, volume, pitch, stop after (seconds, optional) }
	Cues = {
		{ 1.5, "Drip1", 0.4, 1 },
		{ 4.6, "Drip2", 0.35, 0.9 },
		{ 8.2, "Drip1", 0.35, 1.1 },
		{ 11.9, "Shimmer", 0.22, 1.5 },
		{ 15.55, "Click", 0.5, 1, 0.3 },
		{ 16.1, "Drip2", 0.25, 0.8 },
		{ 17.3, "Gravel", 0.3, 1.05 },
		{ 18.2, "Servo", 0.4, 0.6 },
		{ 18.35, "RockSlide", 0.5, 0.9 },
		{ 21.2, "Shimmer", 0.4, 0.8 },
		{ 22.75, "Gravel", 0.35, 0.9 },
		{ 23.7, "Drip1", 0.3, 0.95 },
	},
	Heartbeat = { From = 15.2, Peak = 19, To = 22, Volume = 0.45 }, -- the heartbeat fades in as you notice, out as you look down

	-- optional, off by default: subtitles and voice lines (fill these in yourself)
	Subtitles = {
		Enabled = false,
		Lines = { -- { time, text, duration }
			{ 15.4, "...?", 1.4 },
			{ 18.4, "A face...?", 1.6 },
			{ 21.2, "It's the same...", 1.6 },
		},
	},
	Voice = { Enabled = false, Cues = { --[[ { time, soundId } ]] } },
}
M.CONFIG = CONFIG

---------------------------------------------------------------- helpers
local V3, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local function lerp(a, b, t) return a + (b - a) * t end
local function clamp01(x) return math.clamp(x, 0, 1) end
local function smooth(x) x = clamp01(x); return x * x * (3 - 2 * x) end
local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props or {}) do i[k] = v end
	if parent then i.Parent = parent end
	return i
end
local rng = Random.new(25)

local playing, cancelRequested = false, false

function M.Cancel() cancelRequested = true end
M.cancel = M.Cancel
function M.IsPlaying() return playing end

---------------------------------------------------------------- the stage
local function part(parent, size, cf, color, mat, shape, name)
	local p = new("Part", { Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.Slate, Anchored = true, CanCollide = false,
		CanQuery = false, CanTouch = false, CastShadow = true, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth, Name = name or "Part" })
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end

-- an irregular rock: a few overlapping, randomly turned blocks
local function rock(parent, o, centre, size, color)
	local m = new("Model", { Name = "Rock" }, parent)
	for i = 1, 3 do
		local s = size * V3(rng:NextNumber(0.65, 1), rng:NextNumber(0.65, 1), rng:NextNumber(0.65, 1))
		local off = size * V3(rng:NextNumber(-0.18, 0.18), rng:NextNumber(-0.15, 0.15), rng:NextNumber(-0.18, 0.18))
		part(m, s, o * CF(centre + off) * A(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)),
			i == 1 and color or CONFIG.Colors.RockLight, Enum.Material.Slate)
	end
	return m
end

local function buildCave(folder, o)
	local C = CONFIG.Colors
	local cave = new("Model", { Name = "Cave" }, folder)
	-- the closed shell (nothing outside can be seen)
	part(cave, V3(44, 2, 40), o * CF(-1, -1, -6), C.Rock, Enum.Material.Slate, nil, "Floor")
	part(cave, V3(44, 2, 40), o * CF(-1, 12, -6), C.Rock, Enum.Material.Slate, nil, "Ceiling")
	part(cave, V3(2, 14, 40), o * CF(-22, 5.5, -6), C.Rock, Enum.Material.Slate, nil, "WallW")
	part(cave, V3(2, 14, 40), o * CF(20, 5.5, -6), C.Rock, Enum.Material.Slate, nil, "WallE")
	part(cave, V3(44, 14, 2), o * CF(-1, 5.5, -25), C.Rock, Enum.Material.Slate, nil, "WallN")
	part(cave, V3(44, 14, 2), o * CF(-1, 5.5, 13), C.Rock, Enum.Material.Slate, nil, "WallS")
	-- an uneven, narrow cavern inside it: rock masses along the walls and ceiling, deep crevices between
	for i = 1, 26 do
		local side = i % 2 == 0 and -1 or 1
		local x = side * rng:NextNumber(9, 15) + (side < 0 and -2 or 0)
		local z = rng:NextNumber(-20, 8)
		rock(cave, o, V3(x, rng:NextNumber(0, 9), z), V3(rng:NextNumber(4, 8), rng:NextNumber(4, 9), rng:NextNumber(4, 8)), C.Rock)
	end
	for i = 1, 14 do -- ceiling lumps
		rock(cave, o, V3(rng:NextNumber(-14, 12), rng:NextNumber(9.5, 11), rng:NextNumber(-20, 6)), V3(rng:NextNumber(4, 7), rng:NextNumber(2, 4), rng:NextNumber(4, 7)), C.Rock)
	end
	rock(cave, o, V3(-1, 5, -19), V3(14, 12, 5), C.Rock) -- the back wall mass
	-- cold teal highlights in the cracks
	-- (none in the line of sight from where you stand to Lagann's face)
	local sightA, sightB = CONFIG.Markers.Eye, CONFIG.Markers.Lagann + V3(1.5, 5.5, 2)
	local function nearSight(p)
		local ab = sightB - sightA
		local t = math.clamp((p - sightA):Dot(ab) / ab:Dot(ab), 0, 1)
		return (sightA + ab * t - p).Magnitude < 3.5
	end
	for i = 1, 18 do
		local size = V3(rng:NextNumber(0.08, 0.16), rng:NextNumber(1.5, 4), rng:NextNumber(0.08, 0.16))
		local pos = V3(rng:NextNumber(-13, 11), rng:NextNumber(1, 9), rng:NextNumber(-19, 4))
		local rot = A(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6))
		if not nearSight(pos) then
			local p = part(cave, size, o * CF(pos) * rot, C.Teal, Enum.Material.Neon, nil, "TealVein")
			p.Transparency = 0.35; p.CastShadow = false
		end
	end
	-- scattered rubble on the floor
	for i = 1, 60 do
		local s = rng:NextNumber(0.2, 0.9)
		part(cave, V3(s, s * rng:NextNumber(0.5, 1), s * rng:NextNumber(0.6, 1.2)),
			o * CF(rng:NextNumber(-12, 10), s * 0.3, rng:NextNumber(-16, 3)) * A(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)),
			i % 3 == 0 and C.RockLight or C.Rock, Enum.Material.Slate, nil, "Rubble")
	end
	-- a dim teal fill so the dark isn't flat
	local fill = part(cave, V3(1, 1, 1), o * CF(1, 8, -6), C.Rock); fill.Transparency = 1
	new("PointLight", { Color = C.Teal, Range = 40, Brightness = 1.4, Shadows = false }, fill)
	local fill2 = part(cave, V3(1, 1, 1), o * CF(-4, 6.5, -5), C.Rock); fill2.Transparency = 1 -- a soft cool light over Lagann's face
	new("PointLight", { Color = Color3.fromRGB(150, 180, 230), Range = 16, Brightness = 1, Shadows = false }, fill2)
	return cave
end

-- the rock column with pale cyan corkscrew ribbons, ending at a tiny drill tip
local function buildSpiral(folder, o)
	local C, Mk = CONFIG.Colors, CONFIG.Markers
	local sp = new("Model", { Name = "Spiral" }, folder)
	local base, top = Mk.SpiralBase, Mk.SpiralTop
	part(sp, V3(top + 4, 1.1, 1.1), o * CF(base + V3(0, (top + 4) / 2 - 0.5, 0)) * A(0, 0, math.pi / 2), C.Rock, Enum.Material.Slate, Enum.PartType.Cylinder, "Column")
	local TURNS, N = 3.2, 150
	local function helix(t, phase, r)
		local a = t * TURNS * math.pi * 2 + phase
		return o * CF(base + V3(math.cos(a) * r, top - t * (top - 0.9), math.sin(a) * r)).Position
	end
	local ribbons = {}
	for k, phase in ipairs({ 0, math.pi }) do
		for i = 0, N - 1 do
			local t0, t1 = i / N, (i + 1) / N
			local p0, p1 = helix(t0, phase, 0.62), helix(t1, phase, 0.62)
			local mid = (p0 + p1) / 2
			local out = (mid - o * CF(base + V3(0, mid.Y - o.Position.Y, 0)).Position)
			out = V3(out.X, 0, out.Z).Unit
			local seg = part(sp, V3(k == 1 and 0.34 or 0.18, 0.05, (p1 - p0).Magnitude + 0.04), CFrame.lookAt(mid, p1, out), C.Ribbon, Enum.Material.Neon, nil, "Ribbon")
			seg.CastShadow = false
			seg.Transparency = k == 1 and 0.05 or 0.25
			table.insert(ribbons, seg)
		end
	end
	-- two thin twisting veins on the wall nearby (they make the scale hard to judge at first)
	for v = 1, 2 do
		local c0 = base + V3(v == 1 and 2.6 or -2.2, 0, -1.6)
		for i = 0, 50 do
			local t0, t1 = i / 50, (i + 1) / 50
			local a0, a1 = t0 * 8 + v, t1 * 8 + v
			local p0 = o * CF(c0 + V3(math.cos(a0) * 0.35, 8 - t0 * 6.5, math.sin(a0) * 0.35)).Position
			local p1 = o * CF(c0 + V3(math.cos(a1) * 0.35, 8 - t1 * 6.5, math.sin(a1) * 0.35)).Position
			local seg = part(sp, V3(0.08, 0.03, (p1 - p0).Magnitude + 0.03), CFrame.lookAt((p0 + p1) / 2, p1), C.Ribbon, Enum.Material.Neon, nil, "Vein")
			seg.Transparency = 0.45; seg.CastShadow = false
		end
	end
	local glow = part(sp, V3(1, 1, 1), o * CF(base + V3(0, top * 0.6, 1.4)), C.Rock); glow.Transparency = 1
	new("PointLight", { Color = C.Ribbon, Range = 14, Brightness = 1.6, Shadows = false }, glow)
	return sp, helix
end

-- a drill made from parts (used when ReplicatedStorage.LagannDrill isn't there)
local function partDrill(parent, len, cf, steel, ridge)
	local m = new("Model", { Name = "Drill" }, parent)
	for i = 0, 5 do
		local w = len * 0.42 * (1 - i / 6)
		part(m, V3(len * 0.17, w, w), cf * CF(0, -len / 2 + (i + 0.5) * len / 6, 0) * A(0, 0, math.pi / 2), i % 2 == 0 and steel or ridge, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	return m
end

-- a copy of the Blender drill, `len` studs long, tip along +Y of `cf`, recoloured
local function drillCopy(parent, len, cf, steel, ridgeColor, ridgeMat)
	local src = ReplicatedStorage:FindFirstChild("LagannDrill")
	if not (src and src:IsA("Model")) then return partDrill(parent, len, cf, steel, ridgeColor) end
	local d = src:Clone()
	d:ScaleTo(d:GetScale() * (len / math.max(d:GetExtentsSize().Y, 0.01)))
	-- centre it on cf (the model's own pivot isn't its centre)
	local bb = d:GetBoundingBox()
	d:PivotTo(cf * (bb:Inverse() * d:GetPivot()))
	for _, p in ipairs(d:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
			if p.Name == "Bit" then p.Color = steel; p.Material = Enum.Material.Metal end
			if p.Name == "Glow" then p.Color = ridgeColor; p.Material = ridgeMat or Enum.Material.Metal end
		end
	end
	d.Parent = parent
	return d
end

-- Lagann, partly buried at an angle, with rocks hiding all but part of the brow, one eye slit and some of the face
local function buildLagann(folder, o, eyeAt)
	local Mk, C = CONFIG.Markers, CONFIG.Colors
	local holder = new("Model", { Name = "Lagann" }, folder)
	local ok, LagannRobot = pcall(function() return require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("LagannRobot", 5)) end)
	local k = Mk.LaganScale
	local ground = o * CF(Mk.Lagann)
	local toEye = (o * CF(eyeAt)).Position - ground.Position
	local base = CFrame.lookAt(ground.Position, ground.Position + V3(toEye.X, 0, toEye.Z)) * A(rad(-8), 0, rad(14)) -- facing you, tipped back and over
	local eyes = {}
	if ok and LagannRobot then
		local robot = LagannRobot.Build(k)
		local cockpit = robot:FindFirstChild("Cockpit"); if cockpit then cockpit:Destroy() end
		robot:PivotTo(base)
		for _, p in ipairs(robot:GetDescendants()) do
			if p:IsA("BasePart") and p.Name == "Eye" then
				p.Color = Color3.fromRGB(14, 30, 20); p.Material = Enum.Material.SmoothPlastic
				table.insert(eyes, p)
			end
		end
		robot.Parent = holder
		-- the exposed eye first (the other one is under the rubble)
		table.sort(eyes, function(a, b) return base:PointToObjectSpace(a.Position).X > base:PointToObjectSpace(b.Position).X end)
	else
		-- fallback silhouette: red brow, navy frame, ivory face, one eye slit
		part(holder, V3(4, 4, 3.2) * k, base * CF(V3(0, 3.3, 0) * k), C.Rock, Enum.Material.SmoothPlastic)
		part(holder, V3(4, 0.7, 0.4) * k, base * CF(V3(0, 4.4, -1.75) * k), Color3.fromRGB(198, 40, 46), Enum.Material.SmoothPlastic)
		part(holder, V3(2.6, 2, 0.35) * k, base * CF(V3(0, 3.2, -1.66) * k), Color3.fromRGB(206, 192, 178), Enum.Material.SmoothPlastic)
		table.insert(eyes, part(holder, V3(0.8, 0.17, 0.1) * k, base * CF(V3(0.62, 3.84, -1.86) * k) * A(0, 0, rad(14)), Color3.fromRGB(14, 30, 20), Enum.Material.SmoothPlastic, nil, "Eye"))
	end
	-- the rubble that buries it (robot-local design units, scaled)
	local rubble = new("Model", { Name = "Rubble" }, holder)
	local function bury(x, y, z, sx, sy, sz) rock(rubble, base, V3(x, y, z) * k, V3(sx, sy, sz) * k, CONFIG.Colors.Rock) end
	bury(0, 7.1, 0.5, 6.5, 2.6, 5.5)      -- over the top (clear of the brow and the eye)
	bury(-1.85, 3.3, -2.0, 2.6, 4.2, 2.4) -- over the other eye and that half of the face
	bury(0.5, 1.4, -2.2, 4.6, 1.8, 2.4)   -- the jaw and chin
	bury(2.85, 3.5, -1.3, 1.7, 4.6, 2.8)  -- the far cheek and frame
	bury(-3.4, 4.5, 0.5, 2.5, 5, 4)       -- the side
	bury(3.6, 5.6, 0, 2, 2.4, 3.4)
	-- the eye's light (off until the shot)
	local eyeLight
	if eyes[1] then
		local holderPart = part(holder, V3(0.2, 0.2, 0.2), eyes[1].CFrame * CF(0, 0, -0.6), C.Rock); holderPart.Transparency = 1
		eyeLight = new("PointLight", { Color = C.Eye, Range = 14, Brightness = 0, Shadows = true }, holderPart)
	end
	return holder, eyes, eyeLight, base
end

---------------------------------------------------------------- first-person pilot pieces (all in camera / body space)
local function buildPilot(folder, skin)
	local C = CONFIG.Colors
	local pilot = new("Model", { Name = "Pilot" }, folder)
	local P = {}
	local function piece(name, size, color, mat, shape)
		local p = part(pilot, size, CF(), color, mat or Enum.Material.SmoothPlastic, shape, name)
		p.CastShadow = false
		P[name] = p
		return p
	end
	-- arms: dark jacket sleeves, bare hands
	piece("RSleeve", V3(0.34, 0.34, 1.1), skin)
	piece("RHand", V3(0.28, 0.3, 0.3), skin)
	piece("LSleeve", V3(0.34, 0.34, 1.1), skin)
	piece("LHand", V3(0.26, 0.3, 0.26), skin)
	piece("LThumb", V3(0.08, 0.16, 0.08), skin)
	-- goggles: a strap frame round two lenses (seen from inside while worn)
	local gog = new("Model", { Name = "Goggles" }, pilot)
	P.goggleParts = {}
	local function gp(name, size, off, color, mat, transp)
		local p = part(gog, size, CF(), color, mat or Enum.Material.SmoothPlastic, nil, name)
		p.CastShadow = false; p.Transparency = transp or 0
		table.insert(P.goggleParts, { p = p, off = off })
		return p
	end
	for _, s in ipairs({ -1, 1 }) do
		gp("RimTop", V3(0.3, 0.035, 0.03), CF(s * 0.17, 0.125, 0), Color3.fromRGB(128, 86, 52), Enum.Material.Metal)
		gp("RimBottom", V3(0.3, 0.035, 0.03), CF(s * 0.17, -0.125, 0), Color3.fromRGB(128, 86, 52), Enum.Material.Metal)
		gp("RimOuter", V3(0.035, 0.28, 0.03), CF(s * 0.33, 0, 0), Color3.fromRGB(128, 86, 52), Enum.Material.Metal)
		gp("Lens", V3(0.29, 0.22, 0.01), CF(s * 0.17, 0, 0.005), Color3.fromRGB(252, 204, 138), Enum.Material.Glass, 0.86)
		gp("Strap", V3(0.04, 0.12, 0.3), CF(s * 0.36, 0, 0.15), Color3.fromRGB(96, 60, 38), Enum.Material.Leather)
	end
	gp("Bridge", V3(0.05, 0.05, 0.03), CF(0, 0.05, 0), Color3.fromRGB(128, 86, 52), Enum.Material.Metal)
	-- body: shirt, jacket flaps, the cord and the drill pendant (in body space: eye at the origin, facing -Z)
	piece("Chest", V3(1.55, 1.7, 0.75), C.Shirt, Enum.Material.Fabric)
	piece("FlapL", V3(0.62, 1.6, 0.08), C.Jacket, Enum.Material.Fabric)
	piece("FlapR", V3(0.86, 1.6, 0.08), C.Jacket, Enum.Material.Fabric)
	piece("Collar", V3(1.2, 0.18, 0.7), C.Jacket, Enum.Material.Fabric)
	P.cord = {}
	for i = 1, 14 do
		local b = part(pilot, V3(0.035, 0.035, 0.035), CF(), Color3.fromRGB(60, 48, 40), Enum.Material.Fabric, Enum.PartType.Ball, "Cord")
		b.CastShadow = false
		table.insert(P.cord, b)
	end
	P.pendant = drillCopy(pilot, 0.42, CF(), Color3.fromRGB(160, 168, 180), C.Pendant, Enum.Material.Neon)
	P.pendantParts, P.pendantRel = {}, {}
	local pc = P.pendant:GetBoundingBox()
	for _, p in ipairs(P.pendant:GetDescendants()) do
		if p:IsA("BasePart") then p.CastShadow = false; table.insert(P.pendantParts, p); P.pendantRel[p] = pc:ToObjectSpace(p.CFrame) end
	end
	local pl = part(pilot, V3(0.1, 0.1, 0.1), CF(), C.Rock, nil, nil, "PendantLight"); pl.Transparency = 1
	P.pendantLight = new("PointLight", { Color = C.Pendant, Range = 6, Brightness = 0, Shadows = false }, pl)
	P.PendantLight = pl
	-- the digging tool in the right hand
	local tool = new("Model", { Name = "DiggingTool" }, folder)
	P.tool = drillCopy(tool, 1.5, CF(), Color3.fromRGB(150, 155, 165), Color3.fromRGB(110, 120, 130), Enum.Material.Metal)
	P.toolParts, P.toolRel = {}, {}
	local tc = P.tool:GetBoundingBox()
	for _, p in ipairs(P.tool:GetDescendants()) do
		if p:IsA("BasePart") then p.CastShadow = false; table.insert(P.toolParts, p); P.toolRel[p] = tc:ToObjectSpace(p.CFrame) end
	end
	-- the goggles' light (on your forehead once they're lifted)
	local gl = part(pilot, V3(0.1, 0.1, 0.1), CF(), C.Rock, nil, nil, "GoggleLight"); gl.Transparency = 1
	P.goggleLight = new("SpotLight", { Color = C.Goggle, Range = 34, Angle = 60, Brightness = 1.2, Shadows = true, Face = Enum.NormalId.Front }, gl)
	P.GoggleLight = gl
	return P
end

---------------------------------------------------------------- play
function M.play(h, X, character)
	if playing then return true end
	X = X or {}
	local preview = X.PreviewTime ~= nil -- (Studio Edit mode: build the stage and show one frozen frame; see M.Preview)
	local player = Players.LocalPlayer
	local char = character or (player and player.Character)
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not preview and not (hrp and hum and camera) then return false end
	playing, cancelRequested = true, false
	local C, Mk, S = CONFIG.Colors, CONFIG.Markers, CONFIG.Shots
	local DUR = CONFIG.Duration
	local reducedMotion = CONFIG.ReducedMotion or (player ~= nil and player:GetAttribute("ReducedMotion") == true)
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local skin = C.Skin or Color3.fromRGB(214, 164, 120) -- (the LagannPilot's skin)

	---------------- saved state (all put back in cleanup)
	local pg = preview and Instance.new("Folder") or player:WaitForChild("PlayerGui")
	local hiddenGuis = {}
	for _, g in ipairs(pg:GetChildren()) do if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "LagannReveal" then g.Enabled = false; table.insert(hiddenGuis, g) end end
	local light = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
		ExposureCompensation = Lighting.ExposureCompensation, GlobalShadows = Lighting.GlobalShadows, FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart, FogColor = Lighting.FogColor,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale, EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale }
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoWas = atmo and { Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare }
	local effectsOff = {}
	for _, e in ipairs(Lighting:GetChildren()) do if e:IsA("PostEffect") and e.Enabled then e.Enabled = false; table.insert(effectsOff, e) end end
	local camWas = { CF = camera.CFrame, Focus = camera.Focus, Fov = camera.FieldOfView, Subject = camera.CameraSubject, Type = camera.CameraType }
	local anchoredWas = hrp and hrp.Anchored
	if hrp and not preview then hrp.Anchored = true end -- (your real character is held still where it stands - it's never moved)
	local controls
	if not preview then pcall(function() controls = require(player.PlayerScripts:WaitForChild("PlayerModule", 2)):GetControls(); controls:Disable() end) end
	local ducked = {}
	for _, s in ipairs(preview and {} or game:GetDescendants()) do
		local ok, isLoop = pcall(function() return s:IsA("Sound") and s.Playing and (s.Looped or s.Parent == SoundService) end)
		if ok and isLoop then ducked[s] = s.Volume; s.Volume = s.Volume * 0.05 end
	end
	local sounds = {}
	local function snd(key, vol, pitch, looped)
		local id = CONFIG.Sounds[key]
		if not id or preview then return nil end
		local s = new("Sound", { SoundId = "rbxassetid://" .. id, Volume = (vol or 0.5) * CONFIG.Volume, PlaybackSpeed = pitch or 1, Looped = looped or false }, SoundService)
		s:Play()
		table.insert(sounds, s)
		return s
	end

	---------------- the screen: black, optional letterbox and subtitles, skip
	local gui = new("ScreenGui", { Name = "LagannReveal", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 470, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 30 }, gui)
	if CONFIG.Letterbox then
		local bh = mobile and 0.05 or 0.09
		new("Frame", { Size = UDim2.fromScale(1, bh), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 10 }, gui)
		new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, bh), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 10 }, gui)
	end
	for _, rot in ipairs({ 0, 90 }) do -- a soft vignette
		local v = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 5 }, gui)
		new("UIGradient", { Rotation = rot, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.18, 1), NumberSequenceKeypoint.new(0.82, 1), NumberSequenceKeypoint.new(1, 0.55) }) }, v)
	end
	local subtitle = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.9), Size = UDim2.fromScale(0.7, 0.06), BackgroundTransparency = 1,
		Text = "", TextScaled = true, Font = Enum.Font.GothamMedium, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.4, ZIndex = 12 }, gui)
	local skip = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -14), Size = UDim2.fromOffset(112, 40), Text = "SKIP  \u{25B6}\u{25B6}",
		TextSize = 18, Font = Enum.Font.GothamBold, TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = Color3.fromRGB(16, 22, 28), BackgroundTransparency = 0.25, ZIndex = 25 }, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, skip)

	---------------- the stage (built under the black)
	local folder = new("Folder", { Name = "LagannRevealStage" }, workspace)
	local origin = (X.STAGE_ORIGIN or V3(4000, 200, 4000)) + V3(-900, 380, 700)
	local o = CF(origin)
	buildCave(folder, o)
	local _, helix = buildSpiral(folder, o)
	-- the tiny drill tip at the bottom of the spiral, half buried in the rubble
	local tipFolder = new("Model", { Name = "DrillTip" }, folder)
	local tipCF = o * CF(Mk.SpiralBase + V3(0.25, 0.42, 0.7)) * A(rad(-25), rad(30), rad(-20))
	drillCopy(tipFolder, 0.9, tipCF, Color3.fromRGB(70, 74, 86), Color3.fromRGB(150, 158, 172), Enum.Material.Metal)
	for i = 1, 5 do rock(tipFolder, tipCF, V3(rng:NextNumber(-0.4, 0.4), -0.45, rng:NextNumber(-0.4, 0.4)), V3(0.5, 0.35, 0.5), C.Rock) end
	local glintPart = part(tipFolder, V3(0.1, 0.1, 0.1), tipCF * CF(0, 0.25, -0.2), C.Rock); glintPart.Transparency = 1
	local glint = new("PointLight", { Color = Color3.fromRGB(220, 235, 255), Range = 2.5, Brightness = 0, Shadows = false }, glintPart)
	local lagann, eyes, eyeLight = buildLagann(folder, o, Mk.Eye)
	local P = buildPilot(folder, skin)
	-- the poseable pilot (ReplicatedStorage.LagannPilot): his body, scarf and pendant when you look down
	local LP, rig, rigHeadRel, rigShown
	pcall(function()
		LP = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("LagannPilot", 3))
		rig = LP.Get()
	end)
	if rig then
		rig.Parent = folder
		-- first person: no head, hair, goggles or arms of his own (your view and your hands are the camera ones)
		LP.SetHidden(rig, { "Head", "Hair", "Goggles", "Face", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand" }, true)
		for _, p in ipairs(rig.Scarf:GetChildren()) do if p:IsA("BasePart") then p.Transparency = 1 end end -- (the wrap would hide the chest from above)
		rigHeadRel = rig.HumanoidRootPart.CFrame:ToObjectSpace(rig.Head.CFrame)
		LP.Pose(rig, CF(0, -1000, 0), {})
	end
	local pendGlow = 0
	local faceDustPart = part(folder, V3(3, 0.5, 2), CF((eyes[1] and eyes[1].Position or o.Position) + V3(0, 2.2, 0)), C.Rock, nil, nil, "FaceDust"); faceDustPart.Transparency = 1
	local faceDust = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(150, 160, 180)), LightEmission = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.6) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.2, 2.2), Rate = 0, Speed = NumberRange.new(0.2, 1), SpreadAngle = Vector2.new(40, 40), Acceleration = V3(0, -6, 0),
		EmissionDirection = Enum.NormalId.Bottom, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }, faceDustPart)
	-- sparse drifting dust round where you stand
	local dustBox = part(folder, V3(16, 8, 14), o * CF(0, 4.5, -6), C.Rock, nil, nil, "Dust"); dustBox.Transparency = 1
	local dust = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromRGB(190, 210, 220)), LightEmission = 0.2,
		Size = NumberSequence.new(0.04), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(5, 8), Rate = mobile and 6 or 12, Speed = NumberRange.new(0.05, 0.2), SpreadAngle = Vector2.new(180, 180),
		Acceleration = V3(0, -0.03, 0), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }, dustBox)
	dust:Emit(40)

	-- lighting and post effects for the cave
	Lighting.ClockTime = 0; Lighting.Brightness = 0; Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(42, 52, 76); Lighting.OutdoorAmbient = Color3.fromRGB(30, 36, 54)
	Lighting.EnvironmentDiffuseScale = 0.4; Lighting.EnvironmentSpecularScale = 0.6
	Lighting.FogColor = Color3.fromRGB(14, 20, 34); Lighting.FogStart = 20; Lighting.FogEnd = 110
	Lighting.ExposureCompensation = 0.9
	if atmo then atmo.Density = 0; atmo.Haze = 0; atmo.Glare = 0 end
	local grade = new("ColorCorrectionEffect", { Name = "LagannRevealGrade", Saturation = 0.05, Contrast = 0.08, Brightness = 0.04, TintColor = Color3.fromRGB(220, 232, 255) }, Lighting)
	local bloom = new("BloomEffect", { Name = "LagannRevealBloom", Intensity = 0.35, Size = 16, Threshold = 1.6 }, Lighting)
	local dof = new("DepthOfFieldEffect", { Name = "LagannRevealDOF", FarIntensity = 0, NearIntensity = 0, FocusDistance = 10, InFocusRadius = 30 }, Lighting)

	camera.CameraType = Enum.CameraType.Scriptable

	---------------- camera markers and the shots
	local eye = o * CF(Mk.Eye)
	local tipPos = tipCF.Position
	local eyePos = eyes[1] and eyes[1].Position or (o * CF(Mk.Lagann + V3(1, 4.6, 2))).Position
	local yawToLagann = CFrame.lookAt(eye.Position, V3(eyePos.X, eye.Position.Y, eyePos.Z))
	local function look(from, at, roll) return CFrame.lookAt(from, at) * A(0, 0, roll or 0) end
	local function aroundHelix(t, dist, lift)
		local a = t * 3.2 * math.pi * 2
		local base = o * CF(Mk.SpiralBase)
		local y = Mk.SpiralTop - t * (Mk.SpiralTop - 0.9)
		return (base * CF(math.cos(a + 0.5) * dist, y + (lift or 0), math.sin(a + 0.5) * dist)).Position
	end
	-- head turns in first person: the eye stays put, the view turns between targets
	local function pov(fromTarget, toTarget, u, offset)
		local target = fromTarget:Lerp(toTarget, smooth(u))
		local p = eye.Position + (offset or V3())
		return CFrame.lookAt(p, target)
	end

	---------------- run
	local finished = false
	local function stop() finished = true end
	local skipConn = skip.Activated:Connect(stop)
	if not preview then
		ContextActionService:BindActionAtPriority("LagannRevealSkip", function(_, state)
			if state == Enum.UserInputState.Begin then stop() end
			return Enum.ContextActionResult.Sink
		end, false, 3000, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX)
	end
	local diedConn = hum and hum.Died:Connect(stop)
	local charConn = player and player.CharacterRemoving:Connect(stop)
	local fired = {}
	local function once(k) if fired[k] then return false end; fired[k] = true; return true end

	local ambience = snd("Ambience", 0, 1, true)
	local humSound, heartbeat
	local parts, cfs = {}, {}
	local function put(p, cf) table.insert(parts, p); table.insert(cfs, cf) end
	local gogLift = 0 -- 0 = goggles worn over your eyes, 1 = pushed up on your forehead
	local flapOpen = 0
	local swingT0 = nil
	local subtitleUntil = 0
	local t0 = os.clock()
	while not finished and not cancelRequested do
		if not preview then RunService.RenderStepped:Wait() end
		local t = X.PreviewTime or M.DebugTime or (os.clock() - t0) -- (M.DebugTime = 18 freezes the scene at 18 s, for checking a shot)
		if t >= DUR then break end
		table.clear(parts); table.clear(cfs)
		local cam, fov = camera.CFrame, CONFIG.FOV.POV
		local showArms, showBody, showGoggles, showTool = false, false, false, false
		local breathe = reducedMotion and 0 or math.sin(t * 1.6) * 0.025
		dof.FarIntensity, dof.NearIntensity = 0, 0

		if t < 0.6 then black.BackgroundTransparency = smooth(t / 0.6) elseif t < DUR - CONFIG.FadeOut then black.BackgroundTransparency = 1 end
		if ambience then ambience.Volume = 0.7 * CONFIG.Volume * smooth(t / 2.5) end

		if t < S.Follow then
			---- OPENING: an extreme close look along the pale cyan spirals; scale unclear, the corkscrew opens up
			local u = t / S.Follow
			local d = lerp(1.25, 2.6, smooth(u))
			local tt = lerp(0.03, 0.2, u)
			cam = look(aroundHelix(tt, d, 0.35), helix(tt + 0.02, 0, 0.62), rad(-6))
			fov = lerp(CONFIG.FOV.Opening, CONFIG.FOV.Opening + 8, smooth(u))
			if t > 3 and once("creak1") then snd("Creak", 0.16, 0.55) end
		elseif t < S.DrillDetail then
			---- FOLLOW THE SPIRAL: down into the dark, until a tiny metal drill tip shows at the bottom of the frame
			local u = (t - S.Follow) / (S.DrillDetail - S.Follow)
			local base = o * CF(Mk.SpiralBase)
			local from = (base * CF(0.5, lerp(6.4, 2.7, smooth(u)), lerp(3.0, 4.6, smooth(u)))).Position
			local at = (base * CF(0, lerp(5.0, 1.2, smooth(u)), 0)).Position
			cam = CFrame.lookAt(from, at)
			fov = CONFIG.FOV.Follow
			-- the tip catches the light near the end
			glint.Brightness = u > 0.78 and (0.6 + 0.6 * math.sin((t - S.Follow) * 9)) * smooth((u - 0.78) / 0.12) or 0
			if t > S.Follow + 3.5 and once("creak2") then snd("Creak", 0.12, 0.45) end
			if u > 0.85 and once("glintTone") then snd("Tone", 0.08, 1.3) end
		elseif t < S.Notice then
			---- DRILL DETAIL: an extreme diagonal close-up of the drill's spiral ridges, shallow focus
			local u = (t - S.DrillDetail) / (S.Notice - S.DrillDetail)
			-- (from the open side of the column, never inside the rock)
			local out = tipPos - (o * CF(Mk.SpiralBase)).Position
			out = V3(out.X, 0, out.Z).Unit
			local side = out:Cross(V3(0, 1, 0))
			local from = tipPos + out * lerp(1.05, 0.85, u) + V3(0, 0.38 + u * 0.05, 0) + side * lerp(0.35, 0.25, u)
			cam = CFrame.lookAt(from, tipPos + V3(0, 0.08, 0)) * A(0, 0, rad(-28))
			fov = CONFIG.FOV.DrillDetail
			dof.FocusDistance = (from - tipPos).Magnitude; dof.InFocusRadius = 1.2; dof.FarIntensity = 0.4; dof.NearIntensity = 0.2
			glint.Brightness = 0.9 + 0.3 * math.sin(t * 5)
		else
			---- the first-person shots
			showArms, showGoggles = true, true
			glint.Brightness = 0.35
			if t < S.Lagann then
				---- THE PILOT NOTICES: your left hand comes up and pushes the goggles onto your forehead; light floods the rock
				local u = (t - S.Notice) / (S.Lagann - S.Notice)
				showTool = true
				local jolt = (not reducedMotion and u > 0.62 and u < 0.8) and math.sin((u - 0.62) / 0.18 * math.pi) * 0.06 or 0 -- a small start
				cam = pov(tipPos + V3(0, 0.2, 0), tipPos + V3(-0.2, 0.35, 0), u, V3(0, breathe + jolt, 0))
				gogLift = smooth((u - 0.28) / 0.3)
				P.goggleLight.Brightness = lerp(1.2, 5, smooth((u - 0.45) / 0.25))
				grade.TintColor = Color3.fromRGB(205, 225, 255):Lerp(Color3.fromRGB(240, 244, 255), gogLift)
				if u > 0.22 and once("clothGoggles") then snd("Cloth", 0.35, 1.15) end
			elseif t < S.CoreDrill then
				---- LAGANN IN THE ROCK: turn left - a face in the stone; its long eye slit lights up green
				local u = (t - S.Lagann) / (S.CoreDrill - S.Lagann)
				showTool = true
				local lean = V3(-0.25, 0, -0.25) * smooth((u - 0.4) / 0.6) -- leaning in a little
				local turnU = smooth(u / 0.38)
				cam = CFrame.lookAt(eye.Position + lean + V3(0, breathe, 0), (tipPos + V3(-0.2, 0.35, 0)):Lerp(eyePos + V3(0, 0.3, 0), turnU))
				gogLift = 1
				local on = smooth((u - 0.3) / 0.25)
				for _, e in ipairs(eyes) do
					e.Color = Color3.fromRGB(14, 30, 20):Lerp(C.Eye, on)
					e.Material = on > 0.05 and Enum.Material.Neon or Enum.Material.SmoothPlastic
				end
				if eyeLight then eyeLight.Brightness = 4 * on * (0.92 + 0.08 * math.sin(t * 3)) end
				if on > 0.05 and once("dustFall") then faceDust:Emit(mobile and 30 or 60) end
				if on > 0.05 and once("hum") then humSound = snd("Hum", 0.0, 0.55, true) end
				if humSound then humSound.Volume = 0.28 * on * CONFIG.Volume end
			elseif t < S.Hold then
				---- THE CORE DRILL: look down; your hand pulls the jacket aside; the little drill pendant glows green
				local u = (t - S.CoreDrill) / (S.Hold - S.CoreDrill)
				showBody = true
				local down = smooth(u / 0.25)
				local body = yawToLagann
				cam = CFrame.lookAt(eye.Position + V3(0, breathe, 0), (body * CF(0, lerp(0.3, -2.1, down), lerp(-4, -0.45, down))).Position)
				flapOpen = smooth((u - 0.25) / 0.3)
				if u > 0.25 and once("clothJacket") then snd("Cloth", 0.45, 0.95) end
				if u > 0.5 and once("tone") then snd("Tone", 0.65, 0.55); swingT0 = t end
				local glow = smooth((u - 0.45) / 0.2)
				pendGlow = glow
				P.pendantLight.Brightness = glow * (3 + 1 * math.sin(t * 4.2))
				dof.FocusDistance = 1.6; dof.InFocusRadius = 1.4; dof.FarIntensity = 0.25
			else
				---- THE DISCOVERY HOLDS: look back up at the green eye beyond the rocks; breathe; fade
				local u = (t - S.Hold) / (DUR - S.Hold)
				showTool = true
				local back = V3(0.35, 0, 0.9) * smooth(u) -- a slow step back, so the cave opening frames it
				cam = CFrame.lookAt(eye.Position + back + V3(0, breathe * 1.4, 0), eyePos + V3(0, 0.6 - 0.2 * smooth(u), 0))
				P.pendantLight.Brightness = 1.8 + 0.5 * math.sin(t * 2.4)
				if eyeLight then eyeLight.Brightness = 4 * (0.9 + 0.1 * math.sin(t * 2.4)) end
				local fu = (t - (DUR - CONFIG.FadeOut)) / CONFIG.FadeOut
				if fu > 0 then black.BackgroundTransparency = 1 - smooth(fu) end
				if ambience then ambience.Volume = 0.7 * CONFIG.Volume * (1 - smooth(fu)) end
				if humSound then humSound.Volume = 0.28 * CONFIG.Volume * (1 - smooth(fu)) end
			end
		end

		---- the first-person pieces, placed relative to the camera (arms, goggles, tool) or the body (chest, pendant)
		local far = CF(0, -1000, 0)
		local sway = reducedMotion and CF() or CF(math.sin(t * 1.1) * 0.01, math.sin(t * 1.6) * 0.012, 0)
		-- right arm with the digging tool, low on the right
		local rHand = cam * sway * CF(0.62, -0.62, -1.25) * A(rad(-12), rad(-8), 0)
		put(P.RSleeve, showTool and (rHand * CF(0.05, -0.08, 0.6) * A(rad(10), 0, 0)) or far)
		put(P.RHand, showTool and rHand or far)
		local toolCF = rHand * CF(-0.05, 0.05, -0.7) * A(rad(-95), 0, 0)
		for _, p in ipairs(P.toolParts) do put(p, showTool and (toolCF * P.toolRel[p]) or far) end
		-- the goggles: over your eyes, then pushed up out of view
		local gogCF = cam * CF(0, lerp(0, 0.55, gogLift), lerp(-0.3, -0.18, gogLift)) * A(rad(lerp(0, 55, gogLift)), 0, 0)
		local gogVisible = showGoggles and gogLift < 0.98
		for _, g in ipairs(P.goggleParts) do put(g.p, gogVisible and (gogCF * g.off) or far) end
		P.GoggleLight.CFrame = cam * CF(0, 0.15, 0) * A(rad(-4), 0, 0)
		-- the left hand: up to the goggles, then down to the jacket
		local lHand
		if t >= S.Notice and t < S.Lagann then
			local u = (t - S.Notice) / (S.Lagann - S.Notice)
			local reach = smooth(u / 0.28) * (1 - smooth((u - 0.6) / 0.25))
			lHand = gogCF * CF(-0.36, lerp(-0.6, 0.1, reach), lerp(-0.25, 0.02, reach)) * A(rad(lerp(-30, 70, reach)), 0, rad(-10))
			if reach < 0.02 then lHand = nil end
		elseif showBody then
			local body = CF(eye.Position) * (yawToLagann - yawToLagann.Position)
			local u = (t - S.CoreDrill) / (S.Hold - S.CoreDrill)
			local reach = smooth((u - 0.08) / 0.18) * (1 - smooth((u - 0.82) / 0.18))
			-- the hand follows the flap's inner edge as it swings open
			local hinge = body * CF(0.78, -1.75, -0.14)
			local flapCF = hinge * A(0, rad(-75 * flapOpen), 0) * CF(-0.43, 0, 0)
			local edge = flapCF * CF(-0.42, 0.1, -0.08)
			if rig then
				local sf = rig.Scarf:FindFirstChild("ScarfFront")
				local grab = sf and sf:FindFirstChildWhichIsA("BasePart")
				if grab then edge = grab.CFrame * CF(grab.Size.X * 0.45, -grab.Size.Y * 0.2, -0.1) end
			end
			lHand = (body * CF(-0.4, -2.6, -0.32)):Lerp(edge * A(rad(-60), 0, rad(80)), reach)
		end
		put(P.LHand, lHand or far)
		put(P.LThumb, lHand and (lHand * CF(0.13, 0.04, -0.06) * A(0, 0, rad(-30))) or far)
		put(P.LSleeve, lHand and (lHand * CF(0, -0.15, 0.55) * A(rad(-15), 0, 0)) or far)
		-- body: chest, the jacket flaps, the cord and the pendant
		if showBody and rig then
			local body = CF(eye.Position) * (yawToLagann - yawToLagann.Position)
			local swing = 0
			if swingT0 and not reducedMotion then local s = t - swingT0; swing = 0.22 * math.exp(-s * 1.4) * math.sin(s * 5.5) end
			LP.SetScarfOpen(rig, flapOpen); LP.SetPendantGlow(rig, pendGlow); LP.SetPendantSwing(rig, swing)
			LP.Pose(rig, body * CF(0, -0.12, 0.62) * rigHeadRel:Inverse(), {}) -- (your eyes just in front of your chest, so you can see down it)
			rigShown = true
			local pl = rig:FindFirstChild("PendantLight", true)
			P.PendantLight.CFrame = pl and pl.CFrame or far
			for _, n in ipairs({ "Chest", "Collar", "FlapL", "FlapR" }) do put(P[n], far) end
			for _, p in ipairs(P.pendantParts) do put(p, far) end
			for _, b in ipairs(P.cord) do put(b, far) end
		elseif showBody then
			local body = CF(eye.Position) * (yawToLagann - yawToLagann.Position)
			put(P.Chest, body * CF(0, -1.75, 0.33))
			put(P.Collar, body * CF(0, -0.92, 0.3))
			put(P.FlapL, body * CF(-0.48, -1.75, -0.14))
			local hinge = body * CF(0.78, -1.75, -0.14)
			put(P.FlapR, hinge * A(0, rad(-75 * flapOpen), 0) * CF(-0.43, 0, -0.01))
			-- the pendant hangs from the cord and swings a little once the hand lets go
			local swing = 0
			if swingT0 and not reducedMotion then local s = t - swingT0; swing = 0.22 * math.exp(-s * 1.4) * math.sin(s * 5.5) end
			local hangTop = body * CF(0, -1.45, -0.18)
			local pendCF = hangTop * A(0, 0, swing) * CF(0, -0.26, -0.03) * A(0, 0, math.pi)
			for _, p in ipairs(P.pendantParts) do put(p, pendCF * P.pendantRel[p]) end
			P.PendantLight.CFrame = pendCF * CF(0, 0, -0.25)
			for i, b in ipairs(P.cord) do -- two strands from the back of the neck down to the pendant
				local side = i <= 7 and -1 or 1
				local k = ((i - 1) % 7) / 6
				local a = (body * CF(side * 0.32, -0.95, 0.18)).Position
				local bpos = (hangTop * A(0, 0, swing)).Position
				local mid = a:Lerp(bpos, k) + V3(0, -0.06 * math.sin(k * math.pi), 0)
				put(b, CF(mid))
			end
		else
			if rig and rigShown then LP.Pose(rig, CF(0, -1000, 0), {}); LP.SetPendantGlow(rig, 0); rigShown = false end
			for _, n in ipairs({ "Chest", "Collar", "FlapL", "FlapR" }) do put(P[n], far) end
			for _, p in ipairs(P.pendantParts) do put(p, far) end
			for _, b in ipairs(P.cord) do put(b, far) end
			P.PendantLight.CFrame = far
		end

		---- the sound timeline (CONFIG.Cues) and the heartbeat
		for i, cue in ipairs(CONFIG.Cues) do
			if t >= cue[1] and once("cue" .. i) then
				local s = snd(cue[2], cue[3], cue[4])
				if s and cue[5] then task.delay(cue[5], function() if s.Parent then s:Stop() end end) end
			end
		end
		local hb = CONFIG.Heartbeat
		if t >= hb.From and once("heartbeat") then heartbeat = snd("Heartbeat", 0, 1, true) end
		if heartbeat then
			heartbeat.Volume = hb.Volume * CONFIG.Volume * smooth((t - hb.From) / (hb.Peak - hb.From)) * (1 - smooth((t - hb.Peak) / (hb.To - hb.Peak)))
		end

		---- subtitles and voice (optional)
		if CONFIG.Subtitles.Enabled then
			for i, line in ipairs(CONFIG.Subtitles.Lines) do
				if t >= line[1] and once("sub" .. i) then subtitle.Text = line[2]; subtitleUntil = line[1] + (line[3] or 1.5) end
			end
			if t > subtitleUntil then subtitle.Text = "" end
		end
		if CONFIG.Voice.Enabled then
			for i, cue in ipairs(CONFIG.Voice.Cues) do
				if t >= cue[1] and cue[2] and once("voice" .. i) then
					local s = new("Sound", { SoundId = "rbxassetid://" .. cue[2], Volume = 0.8 * CONFIG.Volume }, SoundService); s:Play(); table.insert(sounds, s)
				end
			end
		end

		camera.FieldOfView = fov
		camera.CFrame = cam
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		if preview then break end
	end

	---------------- cleanup (finish, SKIP, Cancel, death, respawn)
	local function cleanup()
	skipConn:Disconnect(); if diedConn then diedConn:Disconnect() end; if charConn then charConn:Disconnect() end
	pcall(function() ContextActionService:UnbindAction("LagannRevealSkip") end)
	black.BackgroundTransparency = 0
	skip.Visible = false; subtitle.Visible = false
	for _, s in ipairs(sounds) do if s.Parent then TweenService:Create(s, TweenInfo.new(0.35), { Volume = 0 }):Play(); game:GetService("Debris"):AddItem(s, 0.4) end end
	folder:Destroy()
	grade:Destroy(); bloom:Destroy(); dof:Destroy()
	for k, v in pairs(light) do Lighting[k] = v end
	if atmo and atmoWas then for k, v in pairs(atmoWas) do atmo[k] = v end end
	for _, e in ipairs(effectsOff) do if e.Parent then e.Enabled = true end end
	for s, v in pairs(ducked) do if s.Parent then s.Volume = v end end
	camera.CFrame = camWas.CF; camera.Focus = camWas.Focus
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = camWas.Fov
	local nowChar = player and player.Character
	local nowHum = nowChar and nowChar:FindFirstChildOfClass("Humanoid")
	camera.CameraSubject = nowHum or camWas.Subject
	if hrp and hrp.Parent then hrp.Anchored = anchoredWas end
	if controls then pcall(function() controls:Enable() end) end
	for _, g in ipairs(hiddenGuis) do if g.Parent then g.Enabled = true end end
	local fade = TweenService:Create(black, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	if preview then fade:Cancel() else fade:Play(); fade.Completed:Wait() end
	gui:Destroy()
	playing, cancelRequested = false, false
	end
	if preview then M.PreviewCleanup = cleanup; return true end
	cleanup()
	return true
end

-- Studio Edit mode only: build the stage and freeze the camera at `t` seconds, to look at a shot.
-- Call M.PreviewCleanup() afterwards (it removes the stage and puts the lighting and camera back).
function M.Preview(t)
	if M.PreviewCleanup then M.PreviewCleanup(); M.PreviewCleanup = nil end
	return M.play(nil, { PreviewTime = t })
end

-- Play(character): the simple trigger
function M.Play(character)
	local Heights = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("Heights"))
	return M.play(Heights.ByName.Lagann, {}, character)
end

return M
