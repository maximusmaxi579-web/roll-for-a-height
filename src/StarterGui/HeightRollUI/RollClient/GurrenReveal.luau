--[[ GurrenReveal - the Gurren Lagann cutscene (plays when someone rolls Gurren Lagann; also /cutscene gurren lagann).

  DARKESTMAN (the game owner, as the Gurren pilot) and Simon combine Gurren and Lagann in the desert.
  Shot list (names and lengths in CONFIG.Shots, change them freely):
    Wreck          Gurren knocked flat in the sand, smoke drifting, Lagann in the foreground
    SplitFaces     split screen: Darkestman grinning / Simon - "Simon! We're taking this beyond the limits!"
    SimonCockpit   Simon in Lagann's seat, grips the levers - "Right! Let's do it!"
    OwnerReveal    boots and cape from below, up to his face, he raises his head, lifts the shades (eyes),
                   puts them back on (glint) - DARKESTMAN / GAME OWNER / Kamina - Gurren Pilot
    Launch         wide: Lagann leaps from the sand in an arc up over Gurren (green trail)
    DrillDrop      looking up from Gurren's shoulder: Lagann drops drill-first onto the head socket
    Lock           close-up: the drill bites, locking clamps slide in and bite, Lagann becomes the head
    SpiralCore     Lagann's face on a rainbow burst, the cyan spiral emblem igniting
    Schematic      green blueprint: spiral energy veins spread from the head through the whole body
    ArmSurge       a giant fist surges through rainbow debris
    Combined       Gurren Lagann's silhouette against the sun, then the light floods in
    DarkestCloseup Darkestman in the cockpit, points ahead - "This is our world. Let's show them what we can do!"
    Punch          wind-up, the punch shatters a sandstone pillar (shake, dust, sparks)
    Hero           low-angle hero shot in the rubble, green spiral aura - DARKESTMAN - SPIRAL BREAKER

  Everything is built in its own stage far from the map (workspace.GurrenRevealStage) on this client only; your
  character is held still and the camera, controls, UI, lighting and sounds are all put back afterwards (also when
  you skip, die or respawn). Models used: ReplicatedStorage.GurrenLagannModel (via LagannRobot.BuildGurren),
  LagannModel (LagannRobot.Build), DarkestmanModel (HeightRNG.DarkestmanPilot) and LagannPilot (Simon).
  No animation assets: every pose is joint angles set from code. Sounds: ids already used elsewhere in this game.

  API: GurrenReveal.play(h, helpers) (RollClient), .Cancel(), .IsPlaying(), .Preview(t) / .PreviewCleanup() (Studio) ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local M = {}
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local I = CFrame.identity

---------------------------------------------------------------- CONFIG (edit freely)
local CONFIG = {
	Shots = { -- { name, seconds } in order
		{ "Wreck", 3.5 }, { "SplitFaces", 4.6 }, { "SimonCockpit", 2.8 }, { "OwnerReveal", 8.0 }, { "Launch", 2.4 },
		{ "DrillDrop", 2.8 }, { "Lock", 2.8 }, { "SpiralCore", 2.6 }, { "Schematic", 4.2 }, { "ArmSurge", 2.4 },
		{ "Combined", 4.4 }, { "DarkestCloseup", 3.8 }, { "Punch", 3.2 }, { "Hero", 5.0 },
	},
	FadeOut = 0.9,
	Volume = 1,
	MechHeight = 40,           -- Gurren Lagann's height in the stage (studs)
	Letterbox = true,          -- thin cinematic bars (thinner on phones)
	Lines = { -- { shot, at (s into the shot), speaker, text, seconds }
		{ "SplitFaces", 0.3, "DARKESTMAN", "Simon! We're taking this beyond the limits!", 4.0 },
		{ "SimonCockpit", 0.25, "SIMON", "Right! Let's do it!", 2.4 },
		{ "DarkestCloseup", 0.3, "DARKESTMAN", "This is our world. Let's show them what we can do!", 3.4 },
	},
	OwnerTitle = { "DARKESTMAN", "GAME OWNER", "Kamina \u{2014} Gurren Pilot" },
	FinalTitle = "DARKESTMAN \u{2014} SPIRAL BREAKER",
	Colors = {
		Sand = Color3.fromRGB(226, 184, 128), SandDark = Color3.fromRGB(204, 158, 104),
		Rock = Color3.fromRGB(190, 112, 72), RockDark = Color3.fromRGB(150, 84, 56), RockLight = Color3.fromRGB(214, 144, 98),
		Spiral = Color3.fromRGB(90, 255, 140), Cyan = Color3.fromRGB(80, 240, 230),
		Blueprint = Color3.fromRGB(8, 46, 26), Grid = Color3.fromRGB(150, 255, 180), Vein = Color3.fromRGB(150, 255, 150),
		Owner = Color3.fromRGB(255, 70, 50), Simon = Color3.fromRGB(110, 255, 150),
	},
	Sounds = { -- free Roblox Creator Store audio (all checked: they load)
		Wind = 81404060588532,      -- Howling Wind (looped, all the way through)
		Boom = 9117876706,          -- boom
		Clang = 9119072660,         -- metal clang
		Artillery = 9113169432,     -- Artillery Distant 2 (Pro Sound Effects): deep booms
		Hum = 136758740736300,      -- electric buzz (the spiral energy rising)
		Hit = 9039690188,           -- Brassy Fat Throb (APM Music): the orchestral hit (titles)
		Servo = 9118340555,         -- Robot Servo 16 (Pro Sound Effects)
		RockSlide = 9118691272,     -- Rocks Movement 5 (Pro Sound Effects)
		Shimmer = 9116418035,       -- Magic Tone Falling Shimmer (Pro Sound Effects)
		Click = 9112939365,         -- switch click (the shades)
		Cloth = 9113837381,         -- Cloth Rub Soft Rustle (the cape)
		Static = 9119583983,        -- static burst
		Thud = 9113480917,          -- Body Fall Thud 1 (landing)
		DrillMotor = 9114242640,    -- Electric Drill, Makita (Pro Sound Effects), pitched way down = a giant drill
		MetalHeavy = 9116673678,    -- Metal Impact Heavy Clunking Hits Scraping 1 (Pro Sound Effects): the drill bite, the punch
		MetalRing = 9116673915,     -- Metal Impact Heavy Clunking Hits Scraping 3, ringing (Pro Sound Effects): the clamps lock
		MechStep = 9118240078,      -- Robot Footsteps Large Metal Clunks Heavy 1 (Pro Sound Effects)
		MechStep2 = 9118240197,     -- Robot Footsteps Large Metal Clunks Heavy 2 (Pro Sound Effects)
		Riser = 94077390731779,     -- Cinematic Riser (Daily Sounds): builds into the reveals
		Whoosh = 12222095,          -- Rocket whoosh (Roblox): the launch, the fall, the swing, transitions
		LooseRocks = 9116328255,    -- Loose Rocks 10 (Pro Sound Effects): rubble falling
		SandSilt = 9118770617,      -- Sand Silt 2 (Pro Sound Effects): sand pouring off
		ScanTone = 9126201538,      -- Wavering Tone Fast Chirp (Pro Sound Effects): the blueprint scan
		Zap = 115842676995967,      -- Laser Zap (Daily Sounds): the spiral core igniting, the glint
	},
	-- the sound timeline: { shot, at (s into the shot), sound, volume, pitch, stop after (s, optional; fades out) }
	Cues = {
		-- Wreck: rocks settling, sand pouring off the fallen mech, a groan of metal
		{ "Wreck", 0.0, "RockSlide", 0.45, 0.8 }, { "Wreck", 0.3, "SandSilt", 0.5, 0.85 }, { "Wreck", 1.1, "MechStep", 0.45, 0.55 },
		{ "Wreck", 1.6, "Static", 0.2, 0.7 }, { "Wreck", 3.15, "Whoosh", 0.3, 1.5, 0.6 },
		-- the split screen slashes in
		{ "SplitFaces", 0.0, "Whoosh", 0.35, 1.8, 0.5 }, { "SplitFaces", 0.05, "Zap", 0.3, 0.7 }, { "SplitFaces", 0.1, "Hum", 0.16, 0.6, 4.4 },
		-- Simon grips the levers
		{ "SimonCockpit", 1.0, "Servo", 0.45, 0.9 }, { "SimonCockpit", 1.3, "Click", 0.5, 1.1 },
		-- the owner reveal: cape in the wind, a riser building to the shades, click, glint, the title hit
		{ "OwnerReveal", 0.2, "Cloth", 0.5, 0.9 }, { "OwnerReveal", 2.4, "Riser", 0.5, 1.0 }, { "OwnerReveal", 3.0, "Cloth", 0.4, 1.1 },
		{ "OwnerReveal", 4.45, "Click", 0.6, 1 }, { "OwnerReveal", 5.25, "Click", 0.6, 0.9 }, { "OwnerReveal", 5.32, "Zap", 0.3, 1.6 },
		{ "OwnerReveal", 5.35, "Shimmer", 0.55, 1.3 }, { "OwnerReveal", 5.6, "Hit", 0.6, 1 },
		-- Lagann crouches and leaps
		{ "Launch", 0.25, "MechStep", 0.6, 0.75 }, { "Launch", 0.4, "Thud", 0.7, 0.7 }, { "Launch", 0.42, "SandSilt", 0.5, 1 },
		{ "Launch", 0.45, "Whoosh", 0.6, 1.0, 1.9 }, { "Launch", 0.45, "Boom", 0.35, 1.3 },
		-- the drill spins up as it falls
		{ "DrillDrop", 0.0, "DrillMotor", 0.5, 0.5, 3.2 }, { "DrillDrop", 0.0, "Hum", 0.25, 0.9, 2.8 }, { "DrillDrop", 1.5, "Whoosh", 0.45, 0.8, 1.3 },
		-- the bite: grinding metal, the boom, the clamps, the lock ringing out, the merge
		{ "Lock", 0.35, "MetalHeavy", 0.9, 0.8 }, { "Lock", 0.36, "DrillMotor", 0.5, 0.75, 0.9 }, { "Lock", 0.38, "Boom", 0.6, 0.9 },
		{ "Lock", 0.8, "Servo", 0.6, 0.8 }, { "Lock", 1.35, "MetalRing", 0.65, 0.9 }, { "Lock", 1.36, "Clang", 0.35, 1.1 },
		{ "Lock", 1.7, "Shimmer", 0.4, 0.7 }, { "Lock", 1.7, "Hum", 0.3, 1.1, 1.2 },
		-- the spiral core ignites
		{ "SpiralCore", 0.2, "Zap", 0.45, 0.8 }, { "SpiralCore", 0.25, "Shimmer", 0.6, 0.8 }, { "SpiralCore", 0.2, "Hum", 0.35, 1.2, 2.5 },
		-- the blueprint scan and the veins filling
		{ "Schematic", 0.0, "ScanTone", 0.22, 0.8, 4.1 }, { "Schematic", 0.1, "Hum", 0.3, 1.5, 4.1 }, { "Schematic", 2.0, "Static", 0.25, 1.2 },
		-- the fist surges through the debris
		{ "ArmSurge", 0.0, "Whoosh", 0.6, 0.7, 2.2 }, { "ArmSurge", 0.1, "Boom", 0.5, 0.7 }, { "ArmSurge", 0.3, "LooseRocks", 0.35, 1.2 },
		-- the combine: a riser in the dark, then light, a giant step, the orchestral hit, fists clench
		{ "Combined", 0.0, "Riser", 0.6, 0.9 }, { "Combined", 1.3, "MechStep", 0.85, 0.55 }, { "Combined", 1.3, "Hit", 0.65, 0.9 },
		{ "Combined", 1.35, "Artillery", 0.6, 1 }, { "Combined", 2.0, "Servo", 0.4, 0.7 }, { "Combined", 2.1, "MetalRing", 0.35, 0.7 },
		-- Darkestman points ahead
		{ "DarkestCloseup", 1.6, "Servo", 0.25, 1.2 }, { "DarkestCloseup", 2.0, "Cloth", 0.4, 1 },
		-- the punch: wind-up, two heavy steps, the swing, the hit, the pillar coming down
		{ "Punch", 0.2, "Servo", 0.5, 0.7 }, { "Punch", 0.5, "MechStep", 0.8, 0.6 }, { "Punch", 0.95, "MechStep2", 0.8, 0.6 },
		{ "Punch", 0.8, "Whoosh", 0.7, 0.9, 0.6 }, { "Punch", 1.15, "MetalHeavy", 1.0, 0.6 }, { "Punch", 1.15, "Boom", 0.9, 0.8 },
		{ "Punch", 1.17, "Artillery", 0.8, 0.9 }, { "Punch", 1.3, "RockSlide", 0.7, 1 }, { "Punch", 1.5, "LooseRocks", 0.7, 0.9 }, { "Punch", 2.0, "SandSilt", 0.5, 0.8 },
		-- the hero shot
		{ "Hero", 0.2, "MechStep", 0.5, 0.7 }, { "Hero", 0.5, "Hit", 0.7, 1 }, { "Hero", 0.55, "Artillery", 0.4, 0.8 }, { "Hero", 0.6, "Shimmer", 0.4, 0.6 },
	},
}
M.CONFIG = CONFIG

---------------------------------------------------------------- helpers
local function lerp(a, b, t) return a + (b - a) * t end
local function clamp01(x) return math.clamp(x, 0, 1) end
local function smooth(x) x = clamp01(x); return x * x * (3 - 2 * x) end
local function seg(u, a, b) return smooth((u - a) / (b - a)) end
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function part(parent, size, cf, color, mat, shape, name)
	local p = new("Part", { Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false,
		CanQuery = false, CanTouch = false, CastShadow = true, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth, Name = name or "Part" }, parent)
	if shape then p.Shape = shape end
	return p
end
local function ellipsoid(parent, size, cf, color, mat)
	local p = part(parent, size, cf, color, mat)
	new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
	return p
end

local playing, cancelRequested = false, false
function M.Cancel() cancelRequested = true end
M.cancel = M.Cancel
function M.IsPlaying() return playing end

---------------------------------------------------------------- the mech as a rig (pivots worked out from the pieces)
local CHAINS = {
	Pelvis = { "Root", "RootPivot", nil }, Torso = { "Waist", "Waist", "Pelvis" }, Neck = { nil, nil, "Torso" }, Head = { "Neck", "Neck", "Torso" },
}
for _, s in ipairs({ "Left", "Right" }) do
	CHAINS[s .. "Thigh"] = { s .. "Hip", s .. "Hip", "Pelvis" }; CHAINS[s .. "Shin"] = { s .. "Knee", s .. "Knee", s .. "Thigh" }
	CHAINS[s .. "Foot"] = { s .. "Ankle", s .. "Ankle", s .. "Shin" }; CHAINS[s .. "UpperArm"] = { s .. "Shoulder", s .. "Shoulder", "Torso" }
	CHAINS[s .. "Forearm"] = { s .. "Elbow", s .. "Elbow", s .. "UpperArm" }; CHAINS[s .. "Hand"] = { s .. "Wrist", s .. "Wrist", s .. "Forearm" }
end
local ORDER = { "Pelvis", "Torso", "Neck", "Head" }
for _, s in ipairs({ "Left", "Right" }) do for _, g in ipairs({ "Thigh", "Shin", "Foot", "UpperArm", "Forearm", "Hand" }) do table.insert(ORDER, s .. g) end end

local function mechRig(model)
	local pivot = model:GetPivot()
	local rig = { model = model, parts = {}, piv = {}, boxes = {} }
	local function grow(key, o, e)
		local b = rig.boxes[key] or { lo = Vector3.one * math.huge, hi = -Vector3.one * math.huge }
		b.lo = b.lo:Min(o - e); b.hi = b.hi:Max(o + e); rig.boxes[key] = b
	end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			local group = p.Name:match("^(.-)__") or p.Name
			local colour = p.Name:match("__(%a+)") or ""
			local rel = pivot:ToObjectSpace(p.CFrame)
			local h = p.Size / 2
			local e = V3(math.abs(rel.RightVector.X) * h.X + math.abs(rel.UpVector.X) * h.Y + math.abs(rel.LookVector.X) * h.Z,
				math.abs(rel.RightVector.Y) * h.X + math.abs(rel.UpVector.Y) * h.Y + math.abs(rel.LookVector.Y) * h.Z,
				math.abs(rel.RightVector.Z) * h.X + math.abs(rel.UpVector.Z) * h.Y + math.abs(rel.LookVector.Z) * h.Z)
			grow(group, rel.Position, e); grow(group .. "|" .. colour, rel.Position, e)
			table.insert(rig.parts, { p, group, rel, p.Transparency })
		end
	end
	local function c(g) local b = rig.boxes[g]; return b and (b.lo + b.hi) / 2 end
	local function top(g, down) local b = rig.boxes[g]; if not b then return nil end local m = (b.lo + b.hi) / 2
		return V3(m.X, b.hi.Y - (b.hi.Y - b.lo.Y) * (down or 0), m.Z) end
	for _, s in ipairs({ "Left", "Right" }) do
		rig.piv[s .. "Hip"] = c(s .. "Thigh|Joint") or top(s .. "Thigh", 0.2)
		rig.piv[s .. "Knee"] = top(s .. "Shin", 0.06)
		rig.piv[s .. "Ankle"] = top(s .. "Foot", 0.25)
		rig.piv[s .. "Shoulder"] = top(s .. "UpperArm|Joint", 0.15) or top(s .. "UpperArm", 0.3)
		rig.piv[s .. "Elbow"] = top(s .. "Forearm", 0.1)
		rig.piv[s .. "Wrist"] = top(s .. "Hand", 0.1)
	end
	local pel = rig.boxes.Pelvis
	rig.piv.RootPivot = c("Pelvis") or V3()
	rig.piv.Waist = pel and V3(0, pel.hi.Y, (pel.lo.Z + pel.hi.Z) / 2) or c("Torso")
	rig.piv.Neck = rig.boxes.Neck and V3(0, rig.boxes.Neck.lo.Y, (rig.boxes.Neck.lo.Z + rig.boxes.Neck.hi.Z) / 2) or c("Head")
	return rig
end
local function mechPose(rig, baseCF, pose, hidden)
	pose = pose or {}
	local frames = {}
	for _, g in ipairs(ORDER) do
		local ch = CHAINS[g]
		local parent = ch[3] and frames[ch[3]] or I
		local piv = ch[2] and rig.piv[ch[2]]
		if ch[1] and piv then
			local pc = CF(piv)
			frames[g] = parent * pc * (pose[ch[1]] or I) * pc:Inverse()
		else
			frames[g] = parent
		end
	end
	local parts, cfs = {}, {}
	for _, e in ipairs(rig.parts) do
		table.insert(parts, e[1]); table.insert(cfs, baseCF * (frames[e[2]] or frames.Torso) * e[3])
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	return frames
end
local function setGroupAlpha(rig, groups, a) -- a = 0 shown, 1 hidden
	for _, e in ipairs(rig.parts) do
		if groups[e[2]] then e[1].Transparency = lerp(e[4], 1, a) end
	end
end
local function modelAlpha(model, a, cache)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			if cache[p] == nil then cache[p] = p.Transparency end
			p.Transparency = lerp(cache[p], 1, a)
		end
	end
end
-- joint turn helpers (degrees)
local function R(x, y, z) return A(rad(x or 0), rad(y or 0), rad(z or 0)) end
-- the mech's joints turn the other way round the X axis (positive X = limb forward/up here, like the avatars)
local function RM(x, y, z) return A(rad(x or 0), rad(y or 0), rad(z or 0)) end

---------------------------------------------------------------- a simple steel drill (tip along -Y of cf)
local function buildDrill(parent, len, cf)
	local d = new("Model", { Name = "Drill" }, parent)
	local steel, ridge, gold = Color3.fromRGB(150, 156, 170), Color3.fromRGB(205, 212, 224), Color3.fromRGB(230, 180, 70)
	local n = 6
	for i = 0, n - 1 do
		local r = len * 0.42 * (1 - i / n) + len * 0.04
		local h = len / n
		part(d, V3(h * 1.02, r, r), cf * CF(0, -h * (i + 0.5), 0) * A(0, 0, math.pi / 2), steel, Enum.Material.Metal, Enum.PartType.Cylinder, "Bit")
		part(d, V3(h * 0.25, r * 1.08, r * 1.08), cf * CF(0, -h * (i + 0.15), 0) * A(0, rad(i * 40), math.pi / 2), ridge, Enum.Material.Metal, Enum.PartType.Cylinder, "Ridge")
	end
	local tip = part(d, V3(len * 0.12, len * 0.12, len * 0.12), cf * CF(0, -len * 1.02, 0), steel, Enum.Material.Metal, Enum.PartType.Ball, "Tip")
	part(d, V3(len * 0.14, len * 0.5, len * 0.5), cf * CF(0, len * 0.04, 0) * A(0, 0, math.pi / 2), gold, Enum.Material.Metal, Enum.PartType.Cylinder, "Collar")
	return d, tip
end

---------------------------------------------------------------- the desert
local function buildDesert(folder, o, C)
	local rng = Random.new(31)
	local env = new("Model", { Name = "Desert" }, folder)
	part(env, V3(1600, 4, 1600), o * CF(0, -2, 0), C.Sand, Enum.Material.Sand, nil, "Ground")
	-- dunes
	for i = 1, 26 do
		local ang, dist = rng:NextNumber(0, math.pi * 2), rng:NextNumber(70, 420)
		local w = rng:NextNumber(40, 110)
		ellipsoid(env, V3(w, rng:NextNumber(8, 22), w * rng:NextNumber(0.5, 0.9)), o * CF(math.cos(ang) * dist, -2, math.sin(ang) * dist) * A(0, ang, 0),
			i % 3 == 0 and C.SandDark or C.Sand, Enum.Material.Sand)
	end
	-- mesas: layered sandstone towers
	local function mesa(pos, w, h)
		local m = new("Model", { Name = "Mesa" }, env)
		local y = 0
		local layers = math.max(3, math.floor(h / 9))
		for l = 1, layers do
			local lh = h / layers
			local ww = w * (1 - (l - 1) * 0.05)
			part(m, V3(ww, lh, ww * 0.85), o * CF(pos + V3(rng:NextNumber(-1, 1), y + lh / 2, rng:NextNumber(-1, 1))) * A(0, rng:NextNumber(-0.2, 0.2), 0),
				l % 2 == 0 and C.Rock or C.RockLight, Enum.Material.Sandstone)
			y += lh
		end
		part(m, V3(w * 0.8, 2, w * 0.7), o * CF(pos + V3(0, y + 1, 0)), C.RockDark, Enum.Material.Sandstone)
		return m
	end
	for _, s in ipairs({ { V3(-120, 0, 160), 60, 90 }, { V3(140, 0, 210), 80, 70 }, { V3(-230, 0, -40), 70, 110 }, { V3(250, 0, -90), 50, 80 },
		{ V3(30, 0, 320), 110, 120 }, { V3(-60, 0, -260), 60, 60 }, { V3(200, 0, -260), 70, 95 } }) do
		mesa(s[1], s[2], s[3])
	end
	-- scattered boulders
	for i = 1, 40 do
		local ang, dist = rng:NextNumber(0, math.pi * 2), rng:NextNumber(18, 160)
		local s = rng:NextNumber(1.5, 6)
		local p = part(env, V3(s, s * 0.7, s * 0.9), o * CF(math.cos(ang) * dist, s * 0.25, math.sin(ang) * dist) * A(rng:NextNumber(0, 1), rng:NextNumber(0, 6), rng:NextNumber(0, 1)),
			i % 2 == 0 and C.Rock or C.RockDark, Enum.Material.Sandstone)
	end
	return env
end

---------------------------------------------------------------- a small cockpit room (for the pilot close-ups)
local function buildCockpit(folder, cf, tint)
	local m = new("Model", { Name = "Cockpit" }, folder)
	local dark, panel = Color3.fromRGB(26, 22, 26), Color3.fromRGB(70, 40, 40)
	part(m, V3(16, 1, 16), cf * CF(0, -0.5, 0), dark)
	part(m, V3(16, 1, 16), cf * CF(0, 11, 0), dark)
	part(m, V3(16, 12, 1), cf * CF(0, 5, 6), dark)
	part(m, V3(16, 12, 1), cf * CF(0, 5, -9), dark)
	part(m, V3(1, 12, 16), cf * CF(-7, 5, 0), dark)
	part(m, V3(1, 12, 16), cf * CF(7, 5, 0), dark)
	-- seat and consoles
	part(m, V3(3, 0.8, 3), cf * CF(0, 1.6, 1.5), panel)
	part(m, V3(3, 4, 0.6), cf * CF(0, 3.6, 3.1), panel)
	for _, s in ipairs({ -1, 1 }) do
		part(m, V3(1.2, 2.4, 2.4), cf * CF(s * 2.6, 1.2, -0.2), panel)
		local lever = part(m, V3(0.25, 1.6, 0.25), cf * CF(s * 2.6, 3, -0.6) * A(rad(-20), 0, 0), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
		part(m, V3(0.5, 0.5, 0.5), cf * CF(s * 2.6, 3.8, -0.9), Color3.fromRGB(230, 220, 90), Enum.Material.Neon, Enum.PartType.Ball)
	end
	-- glowing screens round the front
	for i = -2, 2 do
		local scr = part(m, V3(2.4, 1.6, 0.2), cf * CF(i * 2.6, 5.5 + math.abs(i) * 0.3, -4.5) * A(0, rad(-i * 14), 0), tint:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Neon, nil, "Screen")
		scr.Transparency = 0.35
	end
	new("PointLight", { Color = tint, Range = 10, Brightness = 0.6 }, m:FindFirstChild("Screen"))
	local fill = part(m, V3(0.2, 0.2, 0.2), cf * CF(0, 6, -3), dark); fill.Transparency = 1
	new("PointLight", { Color = Color3.fromRGB(255, 236, 220), Range = 12, Brightness = 0.7 }, fill)
	-- (the room is closed: block the desert sun so only the cockpit lights show)
	for _, c in ipairs(m:GetChildren()) do if c:IsA("BasePart") then c.CastShadow = true end end
	return m
end

---------------------------------------------------------------- the Blender accessories (cutscene only)
-- ReplicatedStorage.CutsceneAccessories.Kamina / .Simon hold the accessories made in Blender (Kamina: hair, connected
-- glasses, ragged cape, belt; Simon: goggles, scarf, pendant, hip drill) plus REF_Head / REF_Torso blocks: the
-- Blender body's head and torso. Each accessory is placed on the Roblox rig at the same spot relative to that body
-- part, scaled by the size difference, and rides on it (Ride / RideCF, like LagannPilot's own accessories). The
-- rig's own body and face are untouched; only the listed procedural accessory groups are swapped out.
local function fitAccessories(rig, setName, hide, only, headLift)
	local set = ReplicatedStorage:FindFirstChild("CutsceneAccessories")
	set = set and set:FindFirstChild(setName)
	if not set then return false end
	local refHead, refTorso
	for _, p in ipairs(set:GetChildren()) do
		if p.Name:find("REF_Head") then refHead = p elseif p.Name:find("REF_Torso") then refTorso = p end
	end
	local head, ut, lt = rig:FindFirstChild("Head"), rig:FindFirstChild("UpperTorso"), rig:FindFirstChild("LowerTorso")
	if not (refHead and refTorso and head and ut and lt) then return false end
	for _, n in ipairs(hide or {}) do local g = rig:FindFirstChild(n); if g then g:Destroy() end end
	-- the Roblox torso = UpperTorso + LowerTorso together (the Blender body has one torso block)
	local top = (ut.CFrame * CFrame.new(0, ut.Size.Y / 2, 0)).Position
	local bottom = (lt.CFrame * CFrame.new(0, -lt.Size.Y / 2, 0)).Position
	local torsoCF = CFrame.fromMatrix((top + bottom) / 2, ut.CFrame.RightVector, ut.CFrame.UpVector)
	local kHead = head.Size.Y / refHead.Size.Y
	local kTorso = (top - bottom).Magnitude / refTorso.Size.Y
	local groups = {}
	for _, p in ipairs(set:GetChildren()) do
		local wanted = true
		if only then
			wanted = false
			for _, w in ipairs(only) do if p.Name:find(w, 1, true) then wanted = true end end
		end
		if wanted and p:IsA("BasePart") and not p.Name:find("REF_") then
			local onHead = p.Name:find("_Head_") ~= nil
			local ref, k, base, ride = refHead, kHead, head.CFrame, head
			if not onHead then ref, k, base, ride = refTorso, kTorso, torsoCF, ut end
			local rel = ref.CFrame:ToObjectSpace(p.CFrame)
			local cf = base * (rel - rel.Position + rel.Position * k)
			if onHead and headLift then cf = CFrame.new(0, head.Size.Y * headLift, 0) * cf end
			local c = p:Clone()
			c.Size = p.Size * k; c.CFrame = cf
			c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.Massless = true; c.CastShadow = true
			c:SetAttribute("Ride", ride.Name)
			c:SetAttribute("RideCF", ride.CFrame:ToObjectSpace(cf))
			local gname = p.Name:find("Glasses") and "Goggles" or (p.Name:find("Cape") and "Cape") or ("Blender" .. (onHead and "Head" or "Torso"))
			local g = groups[gname]
			if not g then g = Instance.new("Model"); g.Name = gname; g.Parent = rig; groups[gname] = g end
			c.Parent = g
		end
	end
	-- the glasses (Darkestman): on the eyes normally, lifted up the forehead for the eyes reveal (LagannPilot.SetGoggles)
	if groups.Goggles then
		local lift = CFrame.new(0, head.Size.Y * 0.42, head.Size.Z * 0.06) * CFrame.Angles(math.rad(-18), 0, 0)
		for _, p in ipairs(groups.Goggles:GetChildren()) do
			local rel = p:GetAttribute("RideCF")
			p:SetAttribute("RideCFEyes", rel); p:SetAttribute("RideCF", lift * rel)
		end
	end
	-- the cape sways as one piece from the shoulders (DarkestmanPilot.Flutter)
	if groups.Cape then
		groups.Cape:SetAttribute("CapeHinge", ut.CFrame:ToObjectSpace(ut.CFrame * CFrame.new(0, ut.Size.Y * 0.48, ut.Size.Z * 0.55)))
		for _, p in ipairs(groups.Cape:GetChildren()) do p:SetAttribute("CapeRow", 3) end
	end
	return true
end

---------------------------------------------------------------- the stage + the timeline
function M.play(h, X, character)
	if playing then return true end
	X = X or {}
	local preview = X.PreviewTime ~= nil
	local player = Players.LocalPlayer
	local char = character or (player and player.Character)
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not preview and not (hrp and hum and camera) then return false end
	local LR = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("LagannRobot"))
	local LP = require(ReplicatedStorage.HeightRNG:WaitForChild("LagannPilot"))
	local DP = require(ReplicatedStorage.HeightRNG:WaitForChild("DarkestmanPilot"))
	if not ReplicatedStorage:FindFirstChild("GurrenLagannModel") then return false end
	playing, cancelRequested = true, false
	local C = CONFIG.Colors
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	-- the timeline
	local SHOT, order, total = {}, {}, 0
	for _, s in ipairs(CONFIG.Shots) do SHOT[s[1]] = { start = total, dur = s[2] }; table.insert(order, s[1]); total += s[2] end
	local DUR = total

	---------------- saved state (all put back in cleanup)
	local pg = preview and game:GetService("StarterGui") or player:WaitForChild("PlayerGui")
	local hiddenGuis = {}
	if not preview then
		for _, g in ipairs(pg:GetChildren()) do if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "GurrenReveal" then g.Enabled = false; table.insert(hiddenGuis, g) end end
	end
	local light = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
		ExposureCompensation = Lighting.ExposureCompensation, GlobalShadows = Lighting.GlobalShadows, FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart,
		FogColor = Lighting.FogColor, EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale, EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		GeographicLatitude = Lighting.GeographicLatitude }
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoWas = atmo and { Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare, Color = atmo.Color, Decay = atmo.Decay, Offset = atmo.Offset }
	local effectsOff = {}
	for _, e in ipairs(Lighting:GetChildren()) do if e:IsA("PostEffect") and e.Enabled then e.Enabled = false; table.insert(effectsOff, e) end end
	local camWas = camera and { CF = camera.CFrame, Focus = camera.Focus, Fov = camera.FieldOfView, Subject = camera.CameraSubject, Type = camera.CameraType }
	local anchoredWas = hrp and hrp.Anchored
	if hrp and not preview then hrp.Anchored = true end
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
		s:Play(); table.insert(sounds, s)
		return s
	end

	---------------- the screen
	local gui = new("ScreenGui", { Name = "GurrenReveal", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 470, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 40, BackgroundTransparency = preview and 1 or 0 }, gui)
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 39, BackgroundTransparency = 1 }, gui)
	if CONFIG.Letterbox then
		local bh = mobile and 0.045 or 0.08
		new("Frame", { Size = UDim2.fromScale(1, bh), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 30 }, gui)
		new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, bh), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 30 }, gui)
	end
	-- subtitles: speaker name + line
	local subBox = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, mobile and 0.93 or 0.9), Size = UDim2.fromScale(mobile and 0.9 or 0.7, mobile and 0.13 or 0.11),
		BackgroundTransparency = 1, ZIndex = 32, Visible = false }, gui)
	local subName = new("TextLabel", { Size = UDim2.fromScale(1, 0.38), BackgroundTransparency = 1, Font = Enum.Font.Bangers, TextScaled = true, Text = "",
		TextColor3 = C.Owner, TextStrokeTransparency = 0.2, ZIndex = 33 }, subBox)
	local subText = new("TextLabel", { Position = UDim2.fromScale(0, 0.4), Size = UDim2.fromScale(1, 0.6), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
		TextScaled = true, Text = "", TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.3, ZIndex = 33 }, subBox)
	-- title cards
	local ownerCard = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.06, 0.5), Size = UDim2.fromScale(0.5, 0.36), BackgroundTransparency = 1, ZIndex = 34, Visible = false }, gui)
	local ownerName = new("TextLabel", { Size = UDim2.fromScale(1, 0.5), BackgroundTransparency = 1, Font = Enum.Font.Bangers, TextScaled = true, Text = CONFIG.OwnerTitle[1],
		TextColor3 = Color3.fromRGB(255, 236, 120), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 35 }, ownerCard)
	new("UIStroke", { Thickness = 3, Color = Color3.fromRGB(150, 20, 20) }, ownerName)
	new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 245, 170), Color3.fromRGB(255, 110, 50)), Rotation = 90 }, ownerName)
	local ownerRole = new("TextLabel", { Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(0.8, 0.24), BackgroundColor3 = Color3.fromRGB(200, 24, 32), BorderSizePixel = 0,
		Font = Enum.Font.GothamBlack, TextScaled = true, Text = CONFIG.OwnerTitle[2], TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 35 }, ownerCard)
	new("UIPadding", { PaddingLeft = UDim.new(0.03, 0), PaddingTop = UDim.new(0.08, 0), PaddingBottom = UDim.new(0.08, 0) }, ownerRole)
	local ownerSub = new("TextLabel", { Position = UDim2.fromScale(0, 0.77), Size = UDim2.fromScale(0.8, 0.17), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true,
		Text = CONFIG.OwnerTitle[3], TextColor3 = Color3.fromRGB(210, 230, 255), TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 35 }, ownerCard)
	local finalCard = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.fromScale(0.86, 0.13), BackgroundTransparency = 1,
		Font = Enum.Font.Bangers, TextScaled = true, Text = CONFIG.FinalTitle, TextColor3 = Color3.new(1, 1, 1), ZIndex = 35, Visible = false }, gui)
	new("UIStroke", { Thickness = 3, Color = Color3.fromRGB(20, 80, 30) }, finalCard)
	new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 60)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 240, 140)), ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 255, 150)) }) }, finalCard)
	-- speed lines (thin white streaks, shown on fast shots)
	local speed = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Visible = false, ClipsDescendants = true }, gui)
	local streaks = {}
	do
		local r = Random.new(7)
		for i = 1, 26 do
			local s = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 21,
				Size = UDim2.new(r:NextNumber(0.25, 0.6), 0, 0, r:NextInteger(2, 4)), BackgroundTransparency = 0.35 }, speed)
			table.insert(streaks, { f = s, y = r:NextNumber(0, 1), ph = r:NextNumber(0, 1), sp = r:NextNumber(1.6, 3) })
		end
	end
	-- skip
	local skip = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -14), Size = UDim2.fromOffset(mobile and 128 or 112, mobile and 46 or 40),
		Text = "SKIP  \u{25B6}\u{25B6}", TextSize = 18, Font = Enum.Font.GothamBold, TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = Color3.fromRGB(16, 22, 28),
		BackgroundTransparency = 0.25, ZIndex = 45 }, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, skip)

	-- full-screen overlay shots
	local function overlay(name) return new("Frame", { Name = name, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 10, Visible = false }, gui) end
	local function rainbow(parent)
		new("UIGradient", { Rotation = 20, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 60)), ColorSequenceKeypoint.new(0.22, Color3.fromRGB(120, 230, 90)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(245, 250, 255)), ColorSequenceKeypoint.new(0.68, Color3.fromRGB(90, 120, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 90, 200)) }) }, parent)
		parent.BackgroundColor3 = Color3.new(1, 1, 1)
		local dots = {}
		local r = Random.new(11)
		for i = 1, 30 do
			local s = r:NextInteger(6, 26)
			local d = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 11 }, parent)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, d)
			table.insert(dots, { f = d, x = r:NextNumber(0, 1), y = r:NextNumber(0, 1), sp = r:NextNumber(0.2, 0.6) })
		end
		return dots
	end
	local function viewport(parent)
		local vp = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(150, 150, 160), LightColor = Color3.new(1, 1, 1),
			LightDirection = V3(-0.5, -1, -0.6), ZIndex = 12 }, parent)
		local cam = new("Camera", { FieldOfView = 40 }, vp)
		vp.CurrentCamera = cam
		return vp, cam
	end

	---------------- the stage (built under the black)
	local folder = new("Folder", { Name = "GurrenRevealStage" }, workspace)
	local origin = (X.STAGE_ORIGIN or V3(4000, 200, 4000)) + V3(900, 420, -700)
	local o = CF(origin)
	buildDesert(folder, o, C)

	-- Gurren Lagann (one model: the head pieces are hidden until Lagann docks)
	local H = CONFIG.MechHeight
	-- your film-scene Gurren Lagann from Blender (ReplicatedStorage.GurrenLagannFilmModel); the player suit's model if it's missing
	local gl
	local film = ReplicatedStorage:FindFirstChild("GurrenLagannFilmModel")
	if film then
		gl = film:Clone()
		local _, size = gl:GetBoundingBox()
		gl:ScaleTo(gl:GetScale() * (H / size.Y))
		local cf
		cf, size = gl:GetBoundingBox()
		gl.WorldPivot = CF(cf.Position - V3(0, size.Y / 2, 0))
		gl:PivotTo(I)
		for _, p in ipairs(gl:GetDescendants()) do
			if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false end
		end
	else
		gl = LR.BuildGurren(H)
	end
	gl.Name = "GurrenLagann"; gl.Parent = folder
	local rig = mechRig(gl)
	local HEADS = { Head = true }
	local headBox = rig.boxes["Head|Red"] or rig.boxes.Head -- (the helmet itself, not the tall crescent)
	local headC = headBox and (headBox.lo + headBox.hi) / 2 or V3(0, H * 0.9, 0)
	local headH = headBox and (headBox.hi.Y - headBox.lo.Y) or H * 0.18
	local neckTop = V3(0, (rig.boxes.Neck and rig.boxes.Neck.hi.Y) or (headBox and headBox.lo.Y) or H * 0.8, headC.Z)
	setGroupAlpha(rig, HEADS, 1)
	-- Lagann + its big drill
	local lagUnit = new("Model", { Name = "LagannUnit" }, folder)
	local lk = headH * 1.25 / LR.MODEL_HEIGHT
	local lag = LR.Build(lk); lag.Parent = lagUnit
	local lagH = LR.MODEL_HEIGHT * lk
	local _, drillTip = buildDrill(lagUnit, lagH * 0.9, CF(0, 0.2, 0))
	lagUnit.WorldPivot = CF(0, 0, 0)
	local lagCache = {}
	-- green trail behind Lagann when it leaps
	local trailPart = part(lagUnit, V3(0.2, 0.2, 0.2), CF(0, lagH * 0.5, 0), C.Spiral); trailPart.Transparency = 1
	local a0 = new("Attachment", { Position = V3(-lagH * 0.35, 0, 0) }, trailPart)
	local a1 = new("Attachment", { Position = V3(lagH * 0.35, 0, 0) }, trailPart)
	local trail = new("Trail", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(C.Spiral, Color3.fromRGB(200, 255, 220)), LightEmission = 1, Lifetime = 0.55,
		Transparency = NumberSequence.new(0.2, 1), FaceCamera = true, Enabled = false }, trailPart)
	-- the locking clamps round the neck socket
	local clamps = {}
	for i = 0, 3 do
		local ang = i * math.pi / 2
		local p = part(folder, V3(headH * 0.35, headH * 0.22, headH * 0.12), I, Color3.fromRGB(56, 60, 70), Enum.Material.Metal, nil, "Clamp")
		local gold = part(folder, V3(headH * 0.37, headH * 0.05, headH * 0.13), I, Color3.fromRGB(230, 180, 70), Enum.Material.Metal, nil, "ClampBand")
		table.insert(clamps, { p = p, g = gold, ang = ang })
	end
	-- the pilots
	-- Kamina's role = the GAME OWNER's real avatar, Simon's role = YOUR avatar (built by ServerScriptService.CutsceneAvatars,
	-- sized to the cutscene). If an avatar can't load, the built-in Darkestman / Simon models stand in.
	local avatars
	if not preview then
		local done = false
		task.spawn(function()
			pcall(function() avatars = ReplicatedStorage.HeightRNG:WaitForChild("GetCutsceneAvatars", 3):InvokeServer() end)
			done = true
		end)
		local w0 = os.clock()
		while not done and os.clock() - w0 < 8 do task.wait() end
	end
	if preview then -- (Studio preview: use avatars already built into ReplicatedStorage.CutsceneAvatars, if any)
		local store = ReplicatedStorage:FindFirstChild("CutsceneAvatars")
		if store then
			avatars = {}
			for _, m in ipairs(store:GetChildren()) do
				if m.Name:find("^Owner_") then avatars.owner = m elseif m.Name:find("^Player_") then avatars.player = m end
			end
		end
	end
	avatars = avatars or {}
	local usingOwner, usingPlayer = avatars.owner ~= nil, avatars.player ~= nil
	local D = usingOwner and avatars.owner:Clone() or DP.Get(); D.Parent = folder; D.Name = "OwnerPilot"
	local S = usingPlayer and avatars.player:Clone() or LP.Get(); if S then S.Parent = folder; S.Name = "PlayerPilot" end
	for _, m in ipairs({ D, S }) do
		if m then for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end end
	end
	-- costume: the owner wears Kamina's red glasses (they lift for the reveal) and cape over their own avatar;
	-- the built-in stand-ins get the full Blender accessory sets as before
	if usingOwner then
		fitAccessories(D, "Kamina", {}, { "Glasses", "Cape" }, 0.12)
	else
		fitAccessories(D, "Kamina", { "Hair", "Goggles", "Cape", "Sash" })
	end
	if S and not usingPlayer then fitAccessories(S, "Simon", { "Goggles", "Scarf", "ScarfFront", "Pendant", "HipDrill" }) end
	local playerName = (player and usingPlayer) and string.upper(player.DisplayName) or "SIMON"
	local function feet(rigModel)
		LP.Pose(rigModel, CF(0, 0, 0), {})
		local lo = math.huge
		for _, p in ipairs(rigModel:GetDescendants()) do if p:IsA("BasePart") and p.Transparency < 1 then lo = math.min(lo, p.Position.Y - p.Size.Y / 2) end end
		return -lo
	end
	local dLift = feet(D)
	LP.SetGoggles(D, 1)
	-- Darkestman's ledge, the pillar he'll punch, the cockpits
	local DPOS = V3(-16, 6, -20)
	part(folder, V3(12, 6, 10), o * CF(DPOS.X, 3, DPOS.Z), C.Rock, Enum.Material.Sandstone, nil, "Ledge")
	part(folder, V3(9, 1.2, 7), o * CF(DPOS.X, 6.4, DPOS.Z + 0.5), C.RockLight, Enum.Material.Sandstone)
	local PILLAR = V3(24, 0, -2) -- (to Gurren's right; it turns to face it for the punch)
	local pillar = new("Model", { Name = "Pillar" }, folder)
	local chunks = {}
	do
		local r = Random.new(5)
		for iy = 0, 7 do
			for ix = -1, 1 do
				local s = V3(5, 5.5, 6)
				local p = part(pillar, s, o * CF(PILLAR + V3(0, 2.75 + iy * 5.5, ix * 5)), (ix + iy) % 2 == 0 and C.Rock or C.RockLight, Enum.Material.Sandstone, nil, "Chunk")
				table.insert(chunks, { p = p, home = p.CFrame, v = V3(r:NextNumber(14, 34), r:NextNumber(8, 26), r:NextNumber(-14, 14) + ix * 8), spin = V3(r:NextNumber(-6, 6), r:NextNumber(-6, 6), r:NextNumber(-6, 6)) })
			end
		end
	end
	local gcCF = o * CF(300, 0, 0)
	local lcCF = o * CF(340, 0, 0)
	buildCockpit(folder, gcCF, Color3.fromRGB(255, 120, 80))
	buildCockpit(folder, lcCF, C.Spiral)
	-- effects
	local function emitterAt(cf, size, props)
		local p = part(folder, size, cf, C.Sand); p.Transparency = 1; p.CastShadow = false
		local e = new("ParticleEmitter", props, p)
		return e, p
	end
	local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
	local wreckSmoke = emitterAt(o * CF(0, 4, 16), V3(16, 4, 30), { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(200, 196, 190)), Size = NumberSequence.new(4, 12),
		Transparency = NumberSequence.new(0.45, 1), Lifetime = NumberRange.new(3, 5), Rate = mobile and 6 or 12, Speed = NumberRange.new(2, 5), Acceleration = V3(3, 2, 0),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Enabled = false })
	local dustBurst, dustPart = emitterAt(I, V3(6, 1, 6), { Texture = SMOKE, Color = ColorSequence.new(C.Sand), Size = NumberSequence.new(3, 10), Transparency = NumberSequence.new(0.3, 1),
		Lifetime = NumberRange.new(1.2, 2.2), Rate = 0, Speed = NumberRange.new(8, 18), SpreadAngle = Vector2.new(80, 80), Acceleration = V3(0, -4, 0),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface })
	local sparks, sparkPart = emitterAt(I, V3(2, 2, 2), { Texture = SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 120, 40)), LightEmission = 1,
		Size = NumberSequence.new(0.6, 0.1), Lifetime = NumberRange.new(0.4, 0.9), Rate = 0, Speed = NumberRange.new(14, 30), SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, -30, 0) })
	local spiralFx = new("Model", { Name = "SpiralAura" }, folder)
	local helix = {}
	for i = 1, 36 do table.insert(helix, part(spiralFx, V3(1.4, 1.4, 1.4), I, C.Spiral, Enum.Material.Neon, Enum.PartType.Ball, "Spark")) end
	local function setHelix(on, centre, radius, height, t, size)
		for i, p in ipairs(helix) do
			if not on then p.Transparency = 1 else
				local f = (i / #helix + t * 0.35) % 1
				local ang = f * math.pi * 6 + t * 3
				p.CFrame = o * CF(centre + V3(math.cos(ang) * radius, f * height, math.sin(ang) * radius))
				p.Transparency = 0.15 + 0.6 * f
				p.Size = V3(1, 1, 1) * (1.6 - f) * (size or 1)
			end
		end
	end
	local glint = part(folder, V3(0.1, 0.1, 0.1), I, Color3.new(1, 1, 1), Enum.Material.Neon, nil, "Glint")
	local glintBars = { part(folder, V3(0.06, 1.6, 0.06), I, Color3.new(1, 1, 1), Enum.Material.Neon), part(folder, V3(1.6, 0.06, 0.06), I, Color3.new(1, 1, 1), Enum.Material.Neon) }
	local glintLight = new("PointLight", { Color = Color3.new(1, 1, 1), Range = 6, Brightness = 0 }, glint)

	-- lighting: bright desert afternoon, warm haze, restrained bloom
	Lighting.ClockTime = 16.2; Lighting.GeographicLatitude = 20
	Lighting.Brightness = 3.2; Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(120, 100, 86); Lighting.OutdoorAmbient = Color3.fromRGB(170, 140, 116)
	Lighting.ExposureCompensation = 0.1; Lighting.FogStart = 200; Lighting.FogEnd = 1400; Lighting.FogColor = Color3.fromRGB(236, 206, 160)
	Lighting.EnvironmentDiffuseScale = 0.4; Lighting.EnvironmentSpecularScale = 0.3
	if atmo then atmo.Density = 0.32; atmo.Haze = 1.6; atmo.Glare = 0.4; atmo.Color = Color3.fromRGB(240, 210, 170); atmo.Decay = Color3.fromRGB(200, 140, 90); atmo.Offset = 0.1 end
	local myFx = {
		new("BloomEffect", { Name = "GurrenRevealBloom", Intensity = 0.35, Size = 26, Threshold = 1.5 }, Lighting),
		new("ColorCorrectionEffect", { Name = "GurrenRevealCC", Brightness = 0.02, Contrast = 0.12, Saturation = 0.12, TintColor = Color3.fromRGB(255, 244, 230) }, Lighting),
		new("SunRaysEffect", { Name = "GurrenRevealRays", Intensity = 0.06, Spread = 0.6 }, Lighting),
	}
	local cc = myFx[2]

	---------------- overlays
	-- split faces: two viewports (Darkestman left, Simon right) with a slanted white slash between them
	local splitOv = overlay("Split"); splitOv.BackgroundTransparency = 1
	-- the split-screen set (3D, far off): two backdrops split on a slant; Darkestman left, Simon right, one camera
	local SPL = o * CF(0, 0, -1400)
	local splitSet = new("Model", { Name = "SplitSet" }, folder)
	do
		local back = SPL * CF(0, 2, 8)
		for _, side in ipairs({ -1, 1 }) do
			local p = part(splitSet, V3(30, 60, 1), back * A(0, 0, rad(-22)) * CF(-side * 15, 0, 0), side < 0 and Color3.fromRGB(70, 110, 210) or Color3.fromRGB(150, 205, 255), Enum.Material.SmoothPlastic)
			p.CastShadow = false
		end
		local key = part(splitSet, V3(0.2, 0.2, 0.2), SPL * CF(0, 4, -6), C.Sand); key.Transparency = 1
		new("PointLight", { Color = Color3.fromRGB(255, 240, 225), Range = 14, Brightness = 0.7, Shadows = false }, key)
	end
	local slash = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 14, 1.6, 0), Rotation = 22,
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 14 }, splitOv)
	-- the rainbow studio (3D, far off to the side): a wall of glowing stripes, drifting bokeh lights, a big Lagann for the
	-- spiral-core close-up and a copy of Gurren Lagann's right arm for the fist surge
	local SC = o * CF(0, 0, 900)
	local studio = new("Model", { Name = "RainbowStudio" }, folder)
	local RAIN = { Color3.fromRGB(255, 220, 60), Color3.fromRGB(120, 230, 90), Color3.fromRGB(240, 250, 255), Color3.fromRGB(90, 120, 255), Color3.fromRGB(240, 90, 200) }
	local function rainbowAt(f)
		local x = f * (#RAIN - 1)
		local i = math.clamp(math.floor(x) + 1, 1, #RAIN - 1)
		return RAIN[i]:Lerp(RAIN[i + 1], x - (i - 1))
	end
	for i = 0, 35 do
		local f = i / 35
		local p = part(studio, V3(7.2, 260, 2), SC * CF(-125 + i * 7, 0, 70) * A(0, 0, rad(-22)), rainbowAt(f), Enum.Material.Neon, nil, "Stripe")
		p.Transparency = 0.15; p.CastShadow = false
	end
	part(studio, V3(400, 400, 2), SC * CF(0, 0, 74), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, nil, "Backing").CastShadow = false
	local bokeh = {}
	do
		local r = Random.new(11)
		for i = 1, 46 do
			local sz = r:NextNumber(0.8, 3.2)
			local p = part(studio, V3(sz, sz, sz), I, Color3.new(1, 1, 1), Enum.Material.Neon, Enum.PartType.Ball, "Bokeh")
			p.Transparency = r:NextNumber(0.1, 0.5); p.CastShadow = false
			table.insert(bokeh, { p = p, pos = V3(r:NextNumber(-60, 60), r:NextNumber(-34, 34), r:NextNumber(20, 60)), sp = r:NextNumber(2, 7) })
		end
	end
	local function driftBokeh(u, dir)
		for _, b in ipairs(bokeh) do
			local p = b.pos + dir * (u * b.sp)
			p = V3(((p.X + 60) % 120) - 60, ((p.Y + 34) % 68) - 34, p.Z)
			b.p.CFrame = SC * CF(p)
		end
	end
	local coreLag = LR.Build(2.4); coreLag.Parent = studio
	coreLag:PivotTo(SC * CF(0, -9, 0))
	local cbCF, cbSize = coreLag:GetBoundingBox()
	local faceFront = cbCF * CF(0, cbSize.Y * 0.31, -cbSize.Z * 0.5 - 0.1)
	local ring = part(studio, V3(0.2, cbSize.X * 0.3, cbSize.X * 0.3), faceFront * A(0, math.pi / 2, 0), C.Cyan, Enum.Material.Neon, Enum.PartType.Cylinder, "Ring")
	local ringIn = part(studio, V3(0.24, cbSize.X * 0.2, cbSize.X * 0.2), faceFront * CF(0, 0, -0.03) * A(0, math.pi / 2, 0), Color3.fromRGB(20, 40, 50), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, "RingInner")
	local starBars = {}
	for i = 0, 3 do table.insert(starBars, part(studio, V3(0.15, cbSize.X * (i % 2 == 0 and 0.42 or 0.26), 0.15), faceFront * CF(0, 0, -0.2) * A(0, 0, i * math.pi / 4), Color3.new(1, 1, 1), Enum.Material.Neon)) end
	local coreLight = new("PointLight", { Color = C.Cyan, Range = 20, Brightness = 0 }, ring)
	local arm = new("Model", { Name = "Arm" }, studio)
	local armRig = { parts = {} }
	for _, e in ipairs(rig.parts) do
		if e[2] == "RightUpperArm" or e[2] == "RightForearm" or e[2] == "RightHand" then
			local c = e[1]:Clone(); c.Transparency = e[4]; c.Parent = arm
			table.insert(armRig.parts, { c, e[3] })
		end
	end
	local shards = {}
	do
		local r = Random.new(9)
		for i = 1, 30 do
			local sz = V3(r:NextNumber(0.8, 4), r:NextNumber(0.8, 4), r:NextNumber(0.3, 1.2))
			local p = part(studio, sz, I, i % 3 == 0 and Color3.fromRGB(200, 40, 50) or (i % 3 == 1 and Color3.fromRGB(40, 40, 46) or Color3.fromRGB(200, 200, 210)))
			table.insert(shards, { p = p, pos = V3(r:NextNumber(-26, 26), r:NextNumber(-16, 16), r:NextNumber(-6, 14)), spin = V3(r:NextNumber(-3, 3), r:NextNumber(-3, 3), r:NextNumber(-3, 3)) })
		end
	end
	local function hideStudioBits(showCore, showArm)
		coreLag.Parent = showCore and studio or nil
		ring.Transparency = showCore and 0 or 1; ringIn.Transparency = showCore and 0 or 1
		for _, b in ipairs(starBars) do if not showCore then b.Transparency = 1 end end
		arm.Parent = showArm and studio or nil
		for _, sh in ipairs(shards) do sh.p.Transparency = showArm and 0 or 1 end
	end
	-- the blueprint: green grid, the mech's outline and the spiral veins spreading from the head
	local schemOv = overlay("Schematic"); schemOv.BackgroundColor3 = C.Blueprint
	local board = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.94, 0.94), BackgroundTransparency = 1, ZIndex = 11 }, schemOv)
	new("UIAspectRatioConstraint", { AspectRatio = 2 }, board)
	for i = 0, 20 do new("Frame", { Position = UDim2.fromScale(i / 20, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.Grid, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 11 }, board) end
	for i = 0, 10 do new("Frame", { Position = UDim2.fromScale(0, i / 10), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.Grid, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 11 }, board) end
	for i = 0, 20 do new("Frame", { Position = UDim2.fromScale(i / 20 + 0.02, -0.04), Size = UDim2.fromScale(0.008, 0.035), BackgroundColor3 = C.Grid, BorderSizePixel = 0, ZIndex = 11 }, board) end
	local function block(x, y, w, h)
		local f = new("Frame", { Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h), BackgroundColor3 = Color3.fromRGB(30, 70, 34), BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 12 }, board)
		new("UIStroke", { Color = Color3.fromRGB(200, 240, 140), Thickness = 2 }, f)
		return f
	end
	-- (lying on its side: legs to the left, arms top and bottom, the head on the right)
	block(0.06, 0.32, 0.36, 0.13); block(0.06, 0.55, 0.36, 0.13)  -- legs
	block(0.42, 0.22, 0.36, 0.56)                                  -- body
	block(0.4, 0.06, 0.32, 0.12); block(0.4, 0.82, 0.32, 0.12)     -- arms
	local headBlk = block(0.83, 0.38, 0.12, 0.24)                  -- the head (Lagann)
	new("UICorner", { CornerRadius = UDim.new(0.4, 0) }, headBlk)
	local cone = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.83, 0.5), Size = UDim2.fromScale(0.06, 0.18), BackgroundColor3 = Color3.fromRGB(150, 255, 170),
		BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = 13 }, board)
	-- the veins: random branching paths from the head to every limb, drawn in over time
	local veins = {}
	do
		local r = Random.new(3)
		local function addPath(pts, t0, t1)
			for i = 1, #pts - 1 do
				local a, b = pts[i], pts[i + 1]
				local dx, dy = b.X - a.X, (b.Y - a.Y) * 0.5
				local len = math.sqrt(dx * dx + dy * dy)
				local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((a.X + b.X) / 2, (a.Y + b.Y) / 2), Size = UDim2.new(len, 3, 0, 5),
					Rotation = math.deg(math.atan2(dy, dx)), BackgroundColor3 = C.Vein, BorderSizePixel = 0, ZIndex = 14, Visible = false }, board)
				new("UIStroke", { Color = Color3.fromRGB(20, 60, 20), Thickness = 1 }, f)
				table.insert(veins, { f = f, t = lerp(t0, t1, i / (#pts - 1)) })
			end
		end
		local targets = { V2 = nil }
		local ends = {
			{ 0.08, 0.38 }, { 0.12, 0.42 }, { 0.08, 0.6 }, { 0.12, 0.64 }, { 0.42, 0.12 }, { 0.5, 0.1 }, { 0.42, 0.88 }, { 0.52, 0.9 },
			{ 0.55, 0.3 }, { 0.6, 0.7 }, { 0.7, 0.16 }, { 0.68, 0.84 }, { 0.25, 0.37 }, { 0.25, 0.61 },
		}
		for k, e in ipairs(ends) do
			local pts = { Vector2.new(0.8, 0.5) }
			local sx, sy = 0.8, 0.5
			local steps = 7
			for i = 1, steps do
				local f = i / steps
				local x = lerp(sx, e[1], f) + r:NextNumber(-0.02, 0.02)
				local y = lerp(sy, e[2], f) + r:NextNumber(-0.035, 0.035) * (1 - f * 0.5)
				table.insert(pts, Vector2.new(x, y))
			end
			addPath(pts, 0.25 + (k % 4) * 0.12, 2.6 + (k % 3) * 0.3)
		end
	end
	local overlays = { SplitFaces = splitOv, Schematic = schemOv }

	---------------- the timeline
	local function at(name, u) return SHOT[name].start + u end
	local cues = {}
	for _, c in ipairs(CONFIG.Cues) do if SHOT[c[1]] then table.insert(cues, { at(c[1], c[2]), c[3], c[4], c[5], c[6] }) end end
	table.sort(cues, function(a, b) return a[1] < b[1] end)
	local cueI = 1
	local events = {} -- one-shot things (bursts) by time
	local function event(t, fn) table.insert(events, { t = t, fn = fn, done = false }) end
	local shake = { t0 = -1, dur = 0, amp = 0 }
	local function doShake(t, dur, amp) shake.t0, shake.dur, shake.amp = t, dur, amp end
	local function doFlash(dur)
		flash.BackgroundTransparency = 0.15
		TweenService:Create(flash, TweenInfo.new(dur or 0.12), { BackgroundTransparency = 1 }):Play()
	end
	local function burst(emitter, holder, cf, n) holder.CFrame = cf; emitter:Emit(mobile and math.ceil(n * 0.5) or n) end
	local lockPos = V3(0, headBox and headBox.lo.Y or neckTop.Y, headC.Z) -- where Lagann's base sits once docked (the drill goes down into the neck)
	-- impacts
	event(at("Launch", 0.4), function() burst(dustBurst, dustPart, o * CF(V3(16, 0.5, -8)), 30) end)
	event(at("Lock", 0.35), function(t) doShake(t, 0.45, 0.5); doFlash(0.1); burst(sparks, sparkPart, o * CF(neckTop + V3(0, 1, 0)), 60); burst(dustBurst, dustPart, o * CF(neckTop), 16) end)
	event(at("Lock", 1.35), function(t) doShake(t, 0.2, 0.25); burst(sparks, sparkPart, o * CF(neckTop + V3(0, 1, 0)), 30) end)
	event(at("Combined", 1.3), function(t) doShake(t, 0.35, 0.3) end)
	event(at("Punch", 1.15), function(t) doShake(t, 0.6, 1.1); doFlash(0.12); burst(sparks, sparkPart, o * CF(PILLAR + V3(-4, 22, 0)), 80); burst(dustBurst, dustPart, o * CF(PILLAR + V3(0, 1, 0)), 50) end)

	-- the subtitle timeline
	local lines = {}
	for _, l in ipairs(CONFIG.Lines) do if SHOT[l[1]] then table.insert(lines, { at(l[1], l[2]), l[3], l[4], l[5] }) end end

	local function cam(fromL, toL, fov, roll)
		local cf = CFrame.lookAt(o * fromL, o * toL)
		if roll then cf = cf * A(0, 0, rad(roll)) end
		return cf, fov or 50
	end
	local gIdle = function(t) return { Waist = RM(math.sin(t * 1.6) * 1.5, 0, 0), LeftShoulder = RM(0, 0, -6), RightShoulder = RM(0, 0, 6) } end
	local DROOT = function(extra) return o * CF(DPOS + V3(0, dLift, 0)) * (extra or I) end -- (facing -Z, towards the camera)

	local camCF, camFov = CF(), 50
	local function update(t)
		-- which shot
		local name, u = order[#order], 0
		for _, n in ipairs(order) do
			local s = SHOT[n]
			if t >= s.start and t < s.start + s.dur then name, u = n, t - s.start; break end
		end
		if t >= DUR then name, u = order[#order], SHOT[order[#order]].dur end
		local dur = SHOT[name].dur
		for n, ov in pairs(overlays) do ov.Visible = (n == name) end
		speed.Visible = false
		ownerCard.Visible = false; finalCard.Visible = false
		setHelix(false)
		wreckSmoke.Enabled = (name == "Wreck")
		trail.Enabled = false
		glint.Transparency = 1; for _, b in ipairs(glintBars) do b.Transparency = 1 end; glintLight.Brightness = 0
		for _, c in ipairs(clamps) do c.p.Transparency = 1; c.g.Transparency = 1 end
		cc.Brightness = 0.02
		Lighting.ExposureCompensation = 0.1

		-- default placements (each shot overrides what it needs)
		local docked = t >= at("Lock", 2.4)
		local glCF = o
		local glPose = gIdle(t)
		local lagPos, lagRot = V3(16, 0, -8), A(0, rad(-30), 0)
		local headA = docked and 0 or 1
		local lagA = docked and 1 or 0
		local dPose = { Neck = R(-4, 0, 0) }
		local flutter = 1
		local pillarBroken = t >= at("Punch", 1.15)
		local dRootOverride

		if name == "Wreck" then
			glCF = o * CF(0, 1, 12) * A(rad(48), rad(10), rad(5))
			glPose = { LeftShoulder = RM(0, 0, -55), RightShoulder = RM(-10, 0, 40), RightElbow = RM(30, 0, 0), LeftHip = RM(-12, 0, -8), RightHip = RM(8, 0, 10), Neck = RM(-10, 0, 0) }
			lagPos, lagRot = V3(-3, 0, -8), A(0, rad(10), 0)
			camCF, camFov = cam(V3(6 + u * 0.3, 2.2, -24 + u * 0.9), V3(0, 13, 20), 50)
		elseif name == "SplitFaces" then
			-- Darkestman (left, head tilted, grinning) and Simon (right, startled), side by side in the split set
			dRootOverride = SPL * CF(1.15, -2.2, 0) * A(0, rad(-28), 0)
			dPose = { Neck = R(-10 + math.sin(u * 2) * 2, 0, 6), RightShoulder = R(20, 0, 0) }
			LP.SetGoggles(D, 1)
			if S then
				LP.Pose(S, SPL * CF(-1.1, -1.6, 0.2) * A(0, rad(22), 0), { Neck = R(8 - u * 2, 0, -4), LeftShoulder = R(30, 0, 0) })
			end
			slash.Rotation = 22 + math.sin(u * 1.2) * 1
			camCF, camFov = CFrame.lookAt((SPL * CF(0, 0.15, -9)).Position, (SPL * CF(0, 0.05, 0)).Position), 22
		elseif name == "SimonCockpit" then
			if S then
				LP.SetGoggles(S, 0)
				local nod = (u > 1.2 and u < 1.7) and math.sin((u - 1.2) / 0.5 * math.pi) * 14 or 0
				LP.Pose(S, lcCF * CF(0, 2.9, 1.5), {
					LeftShoulder = R(60, 0, 0), RightShoulder = R(60, 0, 0), LeftElbow = R(25, 0, 0), RightElbow = R(25, 0, 0),
					LeftHip = R(80, 0, 0), RightHip = R(80, 0, 0), LeftKnee = R(-80, 0, 0), RightKnee = R(-80, 0, 0), Neck = R(-nod, 0, 0) })
				local sh = S.Head.CFrame
				camCF = CFrame.lookAt((sh * CF(0.9 - u * 0.1, 0.55, -4.6 + u * 0.25)).Position, sh.Position - V3(0, 0.25, 0))
				camFov = 42
			end
		elseif name == "OwnerReveal" then
			-- 1) boots and cape from a low angle, 2) up to his face, 3) head comes up, 4) shades up (eyes), back down (glint), 5) title
			local raise = seg(u, 2.6, 3.6)
			local armUp = seg(u, 3.9, 4.4) * (1 - seg(u, 5.5, 6.1))
			local shadesUp = seg(u, 4.4, 4.6) * (1 - seg(u, 5.05, 5.25))
			LP.SetGoggles(D, 1 - 0.7 * shadesUp)
			dPose = { Neck = R(lerp(16, -6, raise), 0, 0), Waist = R(lerp(4, -2, raise), 0, 0),
				RightShoulder = R(lerp(0, 120, armUp), lerp(0, 35, armUp), lerp(0, 25, armUp)), RightElbow = R(lerp(0, 110, armUp), 0, 0), RightWrist = R(lerp(0, 20, armUp), 0, 0),
				LeftShoulder = R(0, 0, -6), LeftHip = R(0, 0, -4), RightHip = R(0, 0, 4) }
			flutter = 1.25
			local root = DPOS + V3(0, dLift, 0)
			local headAt = root + V3(0, 3.3, 0)
			if u < 2.2 then
				local k = smooth(u / 2.2)
				camCF, camFov = cam(root + V3(lerp(2.6, 1.6, k), lerp(-3.3, -1.4, k), lerp(-3.6, -4.8, k)), root + V3(0.4, lerp(-2.4, 0.5, k), 0.6), 54)
			elseif u < 5.6 then
				local k = smooth((u - 2.2) / 1.2)
				camCF, camFov = cam(root + V3(lerp(1.6, 0.45, k), lerp(-1.4, 2.25, k), lerp(-4.8, -3.6, k)), root + V3(0, lerp(0.5, 2.1, k), 0), lerp(54, 38, k))
			else
				local k = smooth((u - 5.6) / 2.4)
				camCF, camFov = cam(root + V3(lerp(0.45, 2.4, k), lerp(2.25, -1.2, k), lerp(-3.6, -8.5, k)), root + V3(0, lerp(2.1, 2.2, k), 0), lerp(38, 46, k))
			end
			-- the glint on the shades as they settle back on
			if u > 5.25 and u < 5.75 then
				local g = 1 - math.abs((u - 5.5) / 0.25)
				local gp = (D.Head.CFrame * CF(D.Head.Size.X * 0.35, D.Head.Size.Y * 0.3, -D.Head.Size.Z * 0.7))
				glint.CFrame = gp; glint.Transparency = 0
				for i, b in ipairs(glintBars) do b.CFrame = gp * A(0, 0, rad(u * 90)); b.Size = (i == 1 and V3(0.06, 1.6, 0.06) or V3(1.6, 0.06, 0.06)) * (0.3 + g); b.Transparency = 1 - g end
				glintLight.Brightness = 4 * g
			end
			ownerCard.Visible = u > 5.6
			if ownerCard.Visible then
				local k = seg(u, 5.6, 6.0)
				ownerCard.Position = UDim2.fromScale(lerp(-0.2, 0.05, k), 0.52)
				ownerName.TextTransparency = 1 - k; ownerRole.BackgroundTransparency = 1 - k; ownerRole.TextTransparency = 1 - k; ownerSub.TextTransparency = 1 - k
			end
		elseif name == "Launch" then
			local k = clamp01((u - 0.4) / 1.9)
			local start, apex, finish = V3(16, 0, -8), V3(8, H * 1.25, -4), neckTop + V3(0, H * 0.75, 0)
			local p1 = start:Lerp(apex, k); local p2 = apex:Lerp(finish, k)
			lagPos = (u < 0.4) and (start - V3(0, 0.5 * math.sin(u / 0.4 * math.pi), 0)) or p1:Lerp(p2, k)
			lagRot = A(0, rad(-30 + 60 * k), rad(-20 * k))
			trail.Enabled = u > 0.4
			camCF, camFov = cam(V3(-6, 5, -56), V3(8, 18 + k * 12, -2), 55)
		elseif name == "DrillDrop" then
			local k = u / dur
			local fall = k * k
			lagPos = lockPos + V3(0, lagH * 0.9 + lerp(H * 0.75, 1.5, fall), 0)
			lagRot = A(0, rad(u * 200), 0)
			speed.Visible = true
			camCF, camFov = cam(neckTop + V3(6, -2.5, -9), neckTop + V3(0, 4 + 8 * (1 - k), 0), 62)
		elseif name == "Lock" then
			local down = seg(u, 0, 0.35)
			lagPos = lockPos + V3(0, lerp(lagH * 0.9 + 1.5, 0, down), 0)
			lagRot = A(0, rad(lerp(200 * 2.8, 720, seg(u, 0.35, 1.0))), 0) -- (screws in and ends facing front)
			-- clamps slide in and bite
			local cl = seg(u, 0.75, 1.35)
			for _, c in ipairs(clamps) do
				local dir = V3(math.cos(c.ang), 0, math.sin(c.ang))
				local pos = neckTop + dir * lerp(headH * 1.1, headH * 0.42, cl) + V3(0, headH * 0.1, 0)
				local cf = o * CF(pos, pos + dir)
				c.p.CFrame = cf; c.g.CFrame = cf * CF(0, headH * 0.05, 0)
				local fade = seg(u, 2.1, 2.5)
				c.p.Transparency = fade; c.g.Transparency = fade
			end
			-- Lagann becomes the head: it fades out as the head armour fades in (in full view)
			local merge = seg(u, 1.7, 2.4)
			headA = 1 - merge; lagA = merge
			setHelix(u > 1.6, neckTop - V3(0, 2, 0), headH * 1.1, headH * 1.6, t, 0.35)
			camCF, camFov = cam(neckTop + V3(lerp(7, 4.5, u / dur), headH * 0.45, -19), neckTop + V3(0, headH * 0.5, 0), 40)
		elseif name == "SpiralCore" then
			hideStudioBits(true, false)
			local ig = seg(u, 0.2, 0.7)
			ring.Color = Color3.fromRGB(30, 60, 70):Lerp(C.Cyan, ig)
			coreLight.Brightness = 3 * ig
			local spin = u * 40
			for i, b in ipairs(starBars) do b.Transparency = 1 - ig; b.CFrame = faceFront * CF(0, 0, -0.2) * A(0, 0, rad(spin) + (i - 1) * math.pi / 4) end
			local back = lerp(cbSize.Y * 1.25, cbSize.Y * 0.85, smooth(u / dur))
			local eye = (cbCF * CF(0, cbSize.Y * 0.1, -cbSize.Z * 0.5 - back)).Position
			camCF, camFov = CFrame.lookAt(eye, (cbCF * CF(0, cbSize.Y * 0.1, 0)).Position), 40
			driftBokeh(u, V3(0, 1, 0))
		elseif name == "Schematic" then
			local cone_k = seg(u, 0, 0.3)
			cone.BackgroundTransparency = lerp(1, 0.35, cone_k)
			for _, v in ipairs(veins) do v.f.Visible = u >= v.t end
		elseif name == "ArmSurge" then
			hideStudioBits(false, true)
			local k = u / dur
			-- the fist drives up and across the frame towards the camera (screen right = -X here)
			local base = SC * CF(lerp(12, -4, k), lerp(-9, 5, k), lerp(2, -4, k)) * A(0, 0, rad(-130)) * A(rad(-25), 0, 0)
			local parts, cfs = {}, {}
			for _, e in ipairs(armRig.parts) do table.insert(parts, e[1]); table.insert(cfs, base * CF(0, -H * 0.62, 0) * e[2]) end
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			for _, sh in ipairs(shards) do sh.p.CFrame = SC * CF(sh.pos + V3(-k * 30, k * 8, 0)) * A(sh.spin.X * k, sh.spin.Y * k, sh.spin.Z * k) end
			camCF, camFov = CFrame.lookAt((SC * CF(0, 1, -17)).Position, (SC * CF(0, 1, 0)).Position) * A(0, 0, rad(-10)), 62
			driftBokeh(u, V3(-1, 0.3, 0))
			speed.Visible = true
		elseif name == "Combined" then
			-- the silhouette first, then the light floods in
			local lit = seg(u, 1.25, 1.9)
			Lighting.ExposureCompensation = lerp(-2.6, 0.15, lit)
			cc.Brightness = lerp(-0.1, 0.05, lit)
			local fists = seg(u, 2.0, 2.8)
			glPose = { Waist = RM(lerp(6, 0, fists), 0, 0), Neck = RM(lerp(14, -4, seg(u, 0.6, 1.4)), 0, 0),
				LeftShoulder = RM(lerp(0, 18, fists), 0, lerp(-6, -24, fists)), RightShoulder = RM(lerp(0, 18, fists), 0, lerp(6, 24, fists)),
				LeftElbow = RM(lerp(0, 50, fists), 0, 0), RightElbow = RM(lerp(0, 50, fists), 0, 0),
				LeftHip = RM(0, 0, lerp(-2, -8, fists)), RightHip = RM(0, 0, lerp(2, 8, fists)) }
			setHelix(lit > 0.05, V3(0, 0, 0), H * 0.42, H * 1.15, t)
			camCF, camFov = cam(V3(lerp(3, 1, u / dur), lerp(2.5, 2, u / dur), lerp(-42, -32, smooth(u / dur))), V3(0, H * 0.58, 0), 50)
		elseif name == "DarkestCloseup" then
			local point = seg(u, 1.6, 2.2)
			LP.SetGoggles(D, 1)
			dPose = { Neck = R(-6, 0, 0), RightShoulder = R(lerp(0, 92, point), lerp(0, -10, point), 0), RightElbow = R(lerp(30, 4, point), 0, 0),
				LeftShoulder = R(40, 0, 0), LeftElbow = R(40, 0, 0), LeftHip = R(80, 0, 0), RightHip = R(80, 0, 0), LeftKnee = R(-80, 0, 0), RightKnee = R(-80, 0, 0) }
			flutter = 0.25
		elseif name == "Punch" then
			local wind = seg(u, 0.1, 0.8)
			local thrust = seg(u, 0.85, 1.15)
			local recover = seg(u, 1.8, 3.0)
			local step = lerp(0, 13, seg(u, 0.45, 1.15))
			glCF = o * CF(step, 0, -2) * A(0, rad(-90), 0)
			local sh = lerp(lerp(0, -35, wind), 88, thrust) * (1 - recover * 0.6)
			glPose = { Waist = RM(lerp(0, 8, thrust), lerp(lerp(0, 24, wind), -18, thrust) * (1 - recover), 0),
				RightShoulder = A(0, rad(lerp(0, 30, thrust)), 0) * RM(sh, 0, lerp(10, 0, thrust)), -- (swung in towards the centre line) RightElbow = RM(lerp(lerp(20, 95, wind), 2, thrust), 0, 0),
				LeftShoulder = RM(lerp(0, 30, wind), 0, -20), LeftElbow = RM(lerp(20, 80, wind), 0, 0),
				LeftHip = RM(lerp(0, 22, thrust), 0, -6), LeftKnee = RM(lerp(0, -18, thrust), 0, 0), RightHip = RM(lerp(0, -14, thrust), 0, 6) }
			speed.Visible = u > 0.8 and u < 1.25
			camCF, camFov = cam(V3(10, 10, 46), V3(17, 20, -2), 50) -- (on its right side, where the punching arm is)
		elseif name == "Hero" then
			local k = u / dur
			glCF = o * CF(0, 0, -6)
			glPose = { RightShoulder = RM(lerp(150, 165, smooth(k * 2)), 0, 18), RightElbow = RM(10, 0, 0), LeftShoulder = RM(10, 0, -20), LeftElbow = RM(60, 0, 0),
				Waist = RM(-4, 0, 0), Neck = RM(-10, 0, 0), LeftHip = RM(0, 0, -8), RightHip = RM(0, 0, 8) }
			setHelix(true, V3(0, 0, -6), H * 0.45, H * 1.2, t)
			camCF, camFov = cam(V3(lerp(9, 6, k), lerp(9, 11, k), lerp(-34, -31, k)), V3(0, H * lerp(0.7, 0.74, k), -6), lerp(52, 48, k))
			finalCard.Visible = u > 0.5
			if finalCard.Visible then finalCard.TextTransparency = 1 - seg(u, 0.5, 1.0) end
		end

		-- the mechs and pilots
		mechPose(rig, glCF, glPose)
		setGroupAlpha(rig, HEADS, headA)
		lagUnit:PivotTo(o * CF(lagPos) * lagRot)
		modelAlpha(lagUnit, lagA, lagCache)
		trailPart.Transparency = 1
		-- Darkestman: on his ledge for the reveal, in Gurren's cockpit for the close-up, otherwise (aboard) out of sight
		local dRoot = dRootOverride or ((name == "OwnerReveal") and DROOT() or gcCF * CF(0, 2.9, 1.5))
		if name ~= "OwnerReveal" and name ~= "DarkestCloseup" and name ~= "SplitFaces" then dPose = { LeftHip = R(80, 0, 0), RightHip = R(80, 0, 0), LeftKnee = R(-80, 0, 0), RightKnee = R(-80, 0, 0) } end
		LP.Pose(D, dRoot, dPose)
		DP.Flutter(D, t, flutter)
		if name == "DarkestCloseup" then
			local hh = D.Head.CFrame
			local k = u / dur
			camCF = CFrame.lookAt((hh * CF(lerp(-1.2, -0.7, k), lerp(-0.9, -0.6, k), -3.4)).Position, hh.Position + V3(0, 0.1, 0))
			camFov = 44
		end
		-- the pillar: standing, then flying apart into rubble
		for _, c in ipairs(chunks) do
			if pillarBroken then
				local tt = math.min(t - at("Punch", 1.15), 1.6)
				local pos = c.home.Position + c.v * tt + V3(0, -45, 0) * tt * tt * 0.5
				if pos.Y < (o.Y + 1.2) then pos = V3(pos.X, o.Y + 1.2, pos.Z) end
				c.p.CFrame = CF(pos) * A(c.spin.X * tt, c.spin.Y * tt, c.spin.Z * tt)
			else
				c.p.CFrame = c.home
			end
		end
		-- camera shake (impacts only)
		local sk = I
		if shake.t0 >= 0 and t - shake.t0 < shake.dur then
			local f = (1 - (t - shake.t0) / shake.dur) * shake.amp
			sk = CF(math.noise(t * 40, 1) * f, math.noise(t * 40, 2) * f, 0) * A(0, 0, rad(math.noise(t * 40, 3) * f * 2))
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = camCF * sk
		camera.FieldOfView = camFov
		-- speed streaks
		if speed.Visible then
			for _, s in ipairs(streaks) do
				local x = ((t * s.sp + s.ph) % 1) * 1.6 - 0.3
				s.f.Position = UDim2.fromScale(x, s.y); s.f.Rotation = (name == "DrillDrop") and 90 or -18
				if name == "DrillDrop" then s.f.Position = UDim2.fromScale(s.y, x) end
			end
		end
		-- subtitles
		local shown
		for _, l in ipairs(lines) do if t >= l[1] and t < l[1] + l[4] then shown = l end end
		subBox.Visible = shown ~= nil
		if shown then
			subName.Text = (shown[2] == "SIMON") and playerName or shown[2]; subName.TextColor3 = (shown[2] == "SIMON") and C.Simon or C.Owner
			subText.Text = shown[3]
		end
		return name, u
	end

	---------------- run it
	local finished = false
	local function stop() cancelRequested = true end
	local skipConn = skip.Activated:Connect(stop)
	local diedConn, charConn
	if not preview then
		ContextActionService:BindActionAtPriority("GurrenRevealSkip", function(_, state)
			if state == Enum.UserInputState.Begin then stop() end
			return Enum.ContextActionResult.Sink
		end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonB)
		if hum then diedConn = hum.Died:Connect(stop) end
		charConn = player.CharacterRemoving:Connect(stop)
	end

	local function cleanup()
		if finished then return end
		finished = true
		skipConn:Disconnect(); if diedConn then diedConn:Disconnect() end; if charConn then charConn:Disconnect() end
		pcall(function() ContextActionService:UnbindAction("GurrenRevealSkip") end)
		for _, s in ipairs(sounds) do pcall(function() s:Stop(); s:Destroy() end) end
		for s, v in pairs(ducked) do if s.Parent then s.Volume = v end end
		for k, v in pairs(light) do pcall(function() Lighting[k] = v end) end
		if atmo and atmoWas then for k, v in pairs(atmoWas) do atmo[k] = v end end
		for _, e in ipairs(myFx) do e:Destroy() end
		for _, e in ipairs(effectsOff) do if e.Parent then e.Enabled = true end end
		folder:Destroy()
		if camWas then
			camera.CameraType = camWas.Type
			camera.CameraSubject = camWas.Subject
			camera.FieldOfView = camWas.Fov
			if camWas.Type ~= Enum.CameraType.Custom then camera.CFrame = camWas.CF end
		end
		if hrp and hrp.Parent then hrp.Anchored = anchoredWas end
		if controls then pcall(function() controls:Enable() end) end
		for _, g in ipairs(hiddenGuis) do if g.Parent then g.Enabled = true end end
		gui:Destroy()
		playing = false
	end

	if preview then
		M._previewCleanup = cleanup
		local t = math.clamp(X.PreviewTime, 0, DUR - 0.01)
		for _, e in ipairs(events) do if e.t <= t and t - e.t < 0.3 then e.fn(e.t) end end
		local name = update(t)
		M._previewCam = { camera.CFrame, camera.FieldOfView, name }
		return true
	end

	-- preload every sound (up to 1.5 s, under the black) so the first cues aren't late
	do
		-- (as Sound objects: plain id strings would be fetched as images)
		local list = {}
		for _, id in pairs(CONFIG.Sounds) do table.insert(list, new("Sound", { SoundId = "rbxassetid://" .. id })) end
		local done = false
		task.spawn(function()
			pcall(function() game:GetService("ContentProvider"):PreloadAsync(list) end)
			for _, x in ipairs(list) do x:Destroy() end
			done = true
		end)
		local w0 = os.clock()
		while not done and os.clock() - w0 < 1.5 and not cancelRequested do task.wait() end
	end
	local wind = snd("Wind", 0.35, 1, true)
	TweenService:Create(black, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if finished then return end
		local t = os.clock() - t0
		while cueI <= #cues and cues[cueI][1] <= t do
			local c = cues[cueI]
			local sound = snd(c[2], c[3], c[4])
			if sound and c[5] then
				task.delay(c[5], function()
					if sound.Parent then
						TweenService:Create(sound, TweenInfo.new(0.25), { Volume = 0 }):Play()
						task.delay(0.3, function() if sound.Parent then sound:Stop() end end)
					end
				end)
			end
			cueI += 1
		end
		for _, e in ipairs(events) do if not e.done and t >= e.t then e.done = true; e.fn(t) end end
		local ok, err = pcall(update, math.min(t, DUR))
		if not ok then warn("[GurrenReveal] " .. tostring(err)); cancelRequested = true end
	end)
	while not cancelRequested and os.clock() - t0 < DUR do task.wait() end
	-- fade out and put everything back
	TweenService:Create(black, TweenInfo.new(cancelRequested and 0.25 or CONFIG.FadeOut), { BackgroundTransparency = 0 }):Play()
	if wind then TweenService:Create(wind, TweenInfo.new(0.8), { Volume = 0 }):Play() end
	task.wait(cancelRequested and 0.28 or CONFIG.FadeOut)
	conn:Disconnect()
	cleanup()
	return true
end

-- Studio: build the stage and freeze it at time t (seconds). Returns the camera CFrame, FOV and shot name.
function M.Preview(t)
	if M._previewCleanup then M._previewCleanup(); M._previewCleanup = nil end
	M.play(nil, { PreviewTime = t or 0, STAGE_ORIGIN = Vector3.new(4000, 200, 4000) })
	return M._previewCam
end
function M.PreviewCleanup()
	if M._previewCleanup then M._previewCleanup(); M._previewCleanup = nil end
	playing = false
end
function M.Duration() local d = 0 for _, s in ipairs(CONFIG.Shots) do d += s[2] end return d end

return M
