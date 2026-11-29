--[[ HERCULES aura reveal - 9.5 seconds, on your screen only. It replaces the old Hercules cutscene.
  0-1 s     AWAKEN   black; a thin golden lion crest rises out of the dark in the middle of the screen; gold dust drifts;
                     a quiet rumble grows
  1-2 s     BUILDUP  you, as Hercules, hang as a dark silhouette above a round stone platform; gold cracks spread under
                     you; stone fragments tremble and lift; the camera pushes in from low in front
  2-2.6 s   IMPACT   a one-knee landing, fist to the stone: a gold flash, a ring shockwave, stones flying out, a dust
                     burst and a short shake
  2.6-4.5 s REVEAL   the dust clears and you slowly stand; a big glowing lion crest forms behind you; the camera pulls
                     back and tilts up to frame you head to toe; gold light picks out the costume
  4.5-6.3 s LION     a golden spirit lion rises out of the cracks behind you, roars (the crest flares, the ground
                     shakes) and bursts into gold sparks
  6.3-9.5 s HERO     the pose holds while the camera circles slowly; "HERCULES" / "STRENGTH OF OLYMPUS"; stones orbit,
                     gold rises, the cracks pulse once; then it fades and your camera, movement, buttons, music and
                     lighting all come back
  Dying or respawning ends it early, cleaned up the same way. It can't play twice at once.
  Trigger:  require(script.HerculesReveal).play(h, helpers)   (RollClient does this for a Hercules roll)
  Settings: CONFIG below. Placeholders: see the note at the bottom of this file. ]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CONFIG = {
	Times = {
		Awaken = 1.0, -- black + the crest on screen
		Drop = 2.0, -- he drops
		Land = 2.12, -- the fist hits the stone (the impact)
		StandFrom = 2.9, StandTo = 4.3, -- he rises
		Lion = 4.5, LionRoar = 5.3, LionGone = 6.3, -- the spirit lion rises, roars, bursts into sparks
		Hold = 6.3, -- the hero hold and the title
		Total = 9.5,
		FadeOut = 0.45, FadeIn = 0.6, -- back to the game
	},
	Colors = {
		Gold = Color3.fromRGB(255, 211, 106), -- #FFD36A
		Bronze = Color3.fromRGB(168, 107, 50), -- #A86B32
		Crimson = Color3.fromRGB(142, 37, 53), -- #8E2535
		Charcoal = Color3.fromRGB(21, 20, 26), -- #15141A
		Ivory = Color3.fromRGB(238, 228, 204),
		Pelt = Color3.fromRGB(150, 102, 48),
		Stone = Color3.fromRGB(74, 68, 64),
	},
	Intensity = 1, -- particles, flash and shake (0.5 = calmer, 1.5 = stronger)
	MobileParticleScale = 0.5, -- phones and tablets draw this share of the particles
	ShakeStuds = 0.35, -- camera shake on the impact (off with Reduced motion)
	Title = "HERCULES",
	Subtitle = "STRENGTH OF OLYMPUS",
	Costume = true, -- dress your avatar as Hercules for the scene (tunic, sash, bracers, lion pelt) - placeholder parts
	Sounds = { Rumble = "rumble", Rise = "whoosh", Impact = "boom", Hit = "hit", Title = "fanfare", Roar = "roar" }, -- RollClient's sound list
	LionHeight = 1.5, -- the spirit lion, in body heights
	OrbitDegrees = 32, -- how far the camera circles in the hero hold
	StageOffset = Vector3.new(0, 0, 900), -- where the scene is built, from the cutscene plain (far from the lobby)
}

local M = {}
M.CONFIG = CONFIG
local playing = false

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end
local function clamp01(x) return math.clamp(x, 0, 1) end
local function smooth(x) x = clamp01(x); return x * x * (3 - 2 * x) end
local function easeOut(x) x = clamp01(x); return 1 - (1 - x) ^ 3 end
local function rand(a, b) return a + math.random() * (b - a) end
local function part(parent, size, cf, color, mat, shape, transp)
	return new("Part", { Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.SmoothPlastic, Shape = shape or Enum.PartType.Block,
		Transparency = transp or 0, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, parent)
end

---------------------------------------------------------------- the poses (joint angles, radians; R15 joints)
-- +X on a hip lifts the leg forward, -X on a knee bends it back, +X on the waist leans back, +Z raises the right arm
-- out to the side (-Z the left), +X on a shoulder raises the arm forward, +X on an elbow bends it.
local A = CFrame.Angles
local POSES = {
	Rest = {},
	Hover = { -- hanging in the air, gathered for the drop
		RightHip = A(0.55, 0, 0), RightKnee = A(-0.95, 0, 0), LeftHip = A(0.25, 0, 0), LeftKnee = A(-0.6, 0, 0),
		RightShoulder = A(0.25, 0, 0.35), LeftShoulder = A(0.25, 0, -0.35), RightElbow = A(0.5, 0, 0), LeftElbow = A(0.5, 0, 0),
		Waist = A(-0.1, 0, 0),
	},
	Kneel = { -- one knee down, the right fist driven into the stone
		Root = A(-0.18, 0, 0), Waist = A(-0.3, 0, 0), Neck = A(0.35, 0, 0),
		LeftHip = A(1.45, 0, 0), LeftKnee = A(-1.45, 0, 0), LeftAnkle = A(0.05, 0, 0),
		RightHip = A(-0.25, 0, 0), RightKnee = A(-1.65, 0, 0), RightAnkle = A(0.55, 0, 0),
		RightShoulder = A(0.55, 0, 0.12), RightElbow = A(0.1, 0, 0), RightWrist = A(0, 0, 0),
		LeftShoulder = A(1.0, 0, -0.1), LeftElbow = A(0.75, 0, 0),
	},
	Hero = { -- standing tall: chest up, fists out, a steady stance
		Waist = A(0.08, 0, 0), Neck = A(-0.05, 0, 0),
		RightShoulder = A(0.05, 0, 0.28), LeftShoulder = A(0.05, 0, -0.28), RightElbow = A(0.3, 0, 0), LeftElbow = A(0.3, 0, 0),
		RightHip = A(0.05, 0, 0), LeftHip = A(-0.05, 0, 0),
	},
}
local function poseLerp(a, b, u)
	local out = {}
	for k, cf in pairs(a) do out[k] = cf end
	for k, cf in pairs(b) do out[k] = (a[k] or CFrame.identity):Lerp(cf, u) end
	for k, cf in pairs(a) do if not b[k] then out[k] = cf:Lerp(CFrame.identity, u) end end
	return out
end

---------------------------------------------------------------- your avatar, as a posable statue
-- A copy of your character at normal size, every part anchored and moved by code (forward kinematics through its
-- joints), so it poses the same everywhere - no physics, no animation scripts, nothing that can collide.
local function makeFigure(char, parent)
	local was = char.Archivable
	char.Archivable = true
	local fig = char:Clone()
	char.Archivable = was
	if not fig then return nil end
	for _, d in ipairs(fig:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("Sound") then d:Destroy() end
	end
	-- keep the body, its accessories and clothes; drop auras, gear and anything else attached
	for _, c in ipairs(fig:GetChildren()) do
		if c:IsA("Model") or c:IsA("Folder") then c:Destroy() end
	end
	local hum = fig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		local an = hum:FindFirstChildOfClass("Animator"); if an then an:Destroy() end
	end
	pcall(function() fig:ScaleTo(1) end) -- (normal size, whatever height you are now)
	fig.Name = "HerculesFigure"
	local root = fig:FindFirstChild("HumanoidRootPart")
	if not root then fig:Destroy(); return nil end
	-- the joints, from the root outward
	local joints, byChild = {}, {}
	for _, j in ipairs(fig:GetDescendants()) do
		local p0, p1, c0, c1
		if j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
			p0, p1, c0, c1 = j.Attachment0.Parent, j.Attachment1.Parent, j.Attachment0.CFrame, j.Attachment1.CFrame
		elseif j:IsA("Motor6D") and j.Part0 and j.Part1 then
			p0, p1, c0, c1 = j.Part0, j.Part1, j.C0, j.C1
		end
		if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") and not byChild[p1] then
			local e = { name = j.Name, p0 = p0, p1 = p1, c0 = c0, c1 = c1 }
			byChild[p1] = e
			table.insert(joints, e)
		end
	end
	local order, placed = {}, { [root] = true }
	local progress = true
	while progress do
		progress = false
		for _, e in ipairs(joints) do
			if placed[e.p0] and not placed[e.p1] then table.insert(order, e); placed[e.p1] = true; progress = true end
		end
	end
	-- everything else (hair, hats, clothing layers, our costume) rides on the body part it's joined to
	local riders = {}
	local function bodyOf(p)
		for _, j in ipairs(fig:GetDescendants()) do
			local a, b
			if j:IsA("JointInstance") then a, b = j.Part0, j.Part1
			elseif j:IsA("WeldConstraint") then a, b = j.Part0, j.Part1
			elseif j:IsA("Constraint") and j.Attachment0 and j.Attachment1 then a, b = j.Attachment0.Parent, j.Attachment1.Parent end -- (hair and hats use a RigidConstraint)
			if a == p and placed[b] then return b end
			if b == p and placed[a] then return a end
		end
		return nil
	end
	for _, p in ipairs(fig:GetDescendants()) do
		if p:IsA("BasePart") and not placed[p] then
			local b = bodyOf(p)
			if b then table.insert(riders, { part = p, body = b, rel = b.CFrame:ToObjectSpace(p.CFrame) }) end
		end
	end
	for _, d in ipairs(fig:GetDescendants()) do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then d.Enabled = false end
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CastShadow = true
		end
	end
	fig.Parent = parent
	local F = { model = fig, root = root, order = order, riders = riders, parts = {}, cfs = {} }
	-- body height at rest (for framing and the ground)
	local _, size = fig:GetBoundingBox()
	F.H = size.Y
	-- poses the figure: rootCF for the root part, pose = { [jointName] = CFrame }
	function F.pose(rootCF, pose, groundY, lift)
		local cf = { [root] = rootCF }
		for _, e in ipairs(order) do
			cf[e.p1] = cf[e.p0] * e.c0 * (pose[e.name] or CFrame.identity) * e.c1:Inverse()
		end
		-- settle on the ground: the lowest point of the legs touches groundY (plus any lift)
		if groundY then
			local lowest = math.huge
			for _, n in ipairs({ "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg", "Left Leg", "Right Leg" }) do
				local p = fig:FindFirstChild(n)
				if p and cf[p] then
					local s = p.Size / 2
					for _, sx in ipairs({ -1, 1 }) do for _, sy in ipairs({ -1, 1 }) do for _, sz in ipairs({ -1, 1 }) do
						lowest = math.min(lowest, (cf[p] * Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)).Y)
					end end end
				end
			end
			if lowest < math.huge then
				local dy = groundY + (lift or 0) - lowest
				for p, c in pairs(cf) do cf[p] = c + Vector3.new(0, dy, 0) end
			end
		end
		table.clear(F.parts); table.clear(F.cfs)
		for p, c in pairs(cf) do table.insert(F.parts, p); table.insert(F.cfs, c) end
		for _, r in ipairs(riders) do
			local b = cf[r.body]
			if b then table.insert(F.parts, r.part); table.insert(F.cfs, b * r.rel) end
		end
		workspace:BulkMoveTo(F.parts, F.cfs, Enum.BulkMoveMode.FireCFrameChanged)
		return cf
	end
	return F
end

-- the costume (placeholder parts, riding on the body like accessories): ivory tunic, crimson sash, bronze bracers
-- and greaves, a lion-pelt shoulder piece with a golden clasp
local function dress(F, C)
	local fig = F.model
	local function on(bodyName, size, offset, color, mat, shape)
		local b = fig:FindFirstChild(bodyName)
		if not b then return end
		local p = part(fig, size, b.CFrame * offset, color, mat, shape)
		p.CastShadow = true
		table.insert(F.riders, { part = p, body = b, rel = offset })
		return p
	end
	local ut, lt = fig:FindFirstChild("UpperTorso"), fig:FindFirstChild("LowerTorso")
	if ut then
		local s = ut.Size
		on("UpperTorso", Vector3.new(s.X * 1.04, s.Y * 1.02, s.Z * 1.08), CFrame.new(0, 0, 0), C.Ivory, Enum.Material.Fabric) -- tunic
		on("UpperTorso", Vector3.new(s.X * 1.15, s.Y * 0.16, s.Z * 1.14), CFrame.new(0, -s.Y * 0.18, 0) * A(0, 0, math.rad(-28)), C.Crimson, Enum.Material.Fabric) -- sash
		on("UpperTorso", Vector3.new(s.X * 0.18, s.Y * 0.9, s.Z * 1.12), CFrame.new(-s.X * 0.15, 0.02, 0) * A(0, 0, math.rad(32)), Color3.fromRGB(95, 60, 34), Enum.Material.Leather) -- strap
		-- lion pelt on the left shoulder, with its golden clasp
		on("UpperTorso", Vector3.new(s.X * 0.62, s.Y * 0.55, s.Z * 1.25), CFrame.new(-s.X * 0.32, s.Y * 0.33, 0.05) * A(0, 0, math.rad(12)), C.Pelt, Enum.Material.Fabric, Enum.PartType.Ball)
		on("UpperTorso", Vector3.new(s.X * 0.5, s.Y * 0.7, s.Z * 0.35), CFrame.new(-s.X * 0.18, 0, s.Z * 0.62), C.Pelt, Enum.Material.Fabric) -- the pelt hanging down the back
		on("UpperTorso", Vector3.new(s.X * 0.16, s.X * 0.16, s.Z * 0.16), CFrame.new(-s.X * 0.08, s.Y * 0.28, -s.Z * 0.58), C.Gold, Enum.Material.Metal, Enum.PartType.Ball)
	end
	if lt then
		local s = lt.Size
		on("LowerTorso", Vector3.new(s.X * 1.1, s.Y * 1.8, s.Z * 1.14), CFrame.new(0, -s.Y * 0.35, 0), C.Ivory, Enum.Material.Fabric) -- the tunic's skirt
		on("LowerTorso", Vector3.new(s.X * 1.13, s.Y * 0.22, s.Z * 1.17), CFrame.new(0, -s.Y * 1.15, 0), C.Gold, Enum.Material.Metal) -- its gold hem
		on("LowerTorso", Vector3.new(s.X * 0.3, s.Y * 1.9, s.Z * 0.12), CFrame.new(s.X * 0.32, -s.Y * 0.55, -s.Z * 0.58), C.Crimson, Enum.Material.Fabric) -- the sash's tail
	end
	for _, n in ipairs({ "LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg" }) do
		local b = fig:FindFirstChild(n)
		if b then
			local s = b.Size
			on(n, Vector3.new(s.X * 1.12, s.Y * 0.45, s.Z * 1.12), CFrame.new(0, n:find("Arm") and -s.Y * 0.12 or s.Y * 0.05, 0), C.Bronze, Enum.Material.Metal) -- bracer / greave
			on(n, Vector3.new(s.X * 1.15, s.Y * 0.07, s.Z * 1.15), CFrame.new(0, (n:find("Arm") and -s.Y * 0.12 or s.Y * 0.05) + s.Y * 0.2, 0), C.Gold, Enum.Material.Metal) -- its gold rim
		end
	end
end

---------------------------------------------------------------- the stage
local function buildStage(folder, origin, C, density)
	local S = {}
	local top = origin.Y + 1.6
	S.top = top
	-- dark ground and the round stone platform with a ring of rim stones
	part(folder, Vector3.new(500, 2, 500), CFrame.new(origin + Vector3.new(0, -1, 0)), Color3.fromRGB(28, 26, 30), Enum.Material.Slate)
	local plat = part(folder, Vector3.new(1.6, 18, 18), CFrame.new(origin + Vector3.new(0, 0.8, 0)) * A(0, 0, math.pi / 2), C.Stone, Enum.Material.Slate, Enum.PartType.Cylinder)
	plat.CastShadow = true
	for i = 1, 24 do
		local a = i / 24 * math.pi * 2
		local p = part(folder, Vector3.new(2.3, 1.9 + rand(-0.15, 0.2), 1.2), CFrame.new(origin + Vector3.new(math.cos(a) * 9.3, 0.95, math.sin(a) * 9.3)) * A(0, -a + math.pi / 2, 0),
			C.Stone:Lerp(Color3.fromRGB(110, 100, 90), rand(0, 0.35)), Enum.Material.Slate)
		p.CastShadow = true
	end
	-- ruined columns standing in the dark behind him
	for i, spec in ipairs({ { -14, 22, 26 }, { -7, 27, 18 }, { 7, 27, 24 }, { 14, 22, 15 }, { -21, 16, 12 }, { 21, 16, 20 } }) do
		local h = spec[3]
		local base = origin + Vector3.new(spec[1], 0, spec[2])
		local col = part(folder, Vector3.new(h, 3.2, 3.2), CFrame.new(base + Vector3.new(0, h / 2, 0)) * A(0, 0, math.pi / 2), Color3.fromRGB(52, 48, 50), Enum.Material.Slate, Enum.PartType.Cylinder)
		col.CastShadow = true
		part(folder, Vector3.new(4.2, 1, 4.2), CFrame.new(base + Vector3.new(0, 0.5, 0)), Color3.fromRGB(46, 43, 45), Enum.Material.Slate)
		if i <= 4 then part(folder, Vector3.new(4.2, 1.1, 4.2), CFrame.new(base + Vector3.new(0, h + 0.55, 0)) * A(0, rand(-0.3, 0.3), rand(-0.12, 0.12)), Color3.fromRGB(46, 43, 45), Enum.Material.Slate) end
		part(folder, Vector3.new(rand(1.5, 2.6), rand(1, 1.8), rand(1.5, 2.6)), CFrame.new(base + Vector3.new(rand(-3, 3), 0.6, rand(-3, 3))) * A(rand(-0.3, 0.3), rand(0, 3), 0), Color3.fromRGB(50, 46, 48), Enum.Material.Slate)
	end
	-- gold cracks: jagged lines from the middle, hidden until they spread
	S.cracks = {}
	for i = 1, 11 do
		local a = i / 11 * math.pi * 2 + rand(-0.2, 0.2)
		local p = Vector3.new(0, 0, 0)
		local dir = a
		for k = 1, 5 do
			local len = rand(1.1, 1.9)
			dir += rand(-0.45, 0.45)
			local q = p + Vector3.new(math.cos(dir) * len, 0, math.sin(dir) * len)
			if q.Magnitude > 8.4 then break end
			local mid = (p + q) / 2
			local seg = part(folder, Vector3.new(0.13 + 0.05 * (5 - k) / 5, 0.06, (q - p).Magnitude + 0.05),
				CFrame.lookAt(origin + Vector3.new(mid.X, 1.62, mid.Z), origin + Vector3.new(q.X, 1.62, q.Z)), C.Gold, Enum.Material.Neon, nil, 1)
			table.insert(S.cracks, { part = seg, at = (k - 1) / 5 + rand(0, 0.08) })
			p = q
		end
	end
	-- stone fragments on the platform (they tremble, lift, then fly out on the impact)
	S.frags = {}
	for i = 1, 14 do
		local a = rand(0, math.pi * 2)
		local r = rand(1.5, 7.5)
		local s = rand(0.35, 0.8)
		local pos = origin + Vector3.new(math.cos(a) * r, 1.6 + s / 2, math.sin(a) * r)
		local f = part(folder, Vector3.new(s, s * rand(0.6, 1), s * rand(0.7, 1.1)), CFrame.new(pos) * A(rand(0, 3), rand(0, 3), rand(0, 3)),
			Color3.fromRGB(96, 88, 80), Enum.Material.Slate)
		f.CastShadow = true
		table.insert(S.frags, { part = f, home = pos, a = a, r = r, spin = Vector3.new(rand(-3, 3), rand(-3, 3), rand(-3, 3)), lift = rand(0.4, 1.4) })
	end
	-- the stones that orbit him in the hold
	S.orbit = {}
	for i = 1, 6 do
		local s = rand(0.35, 0.6)
		local f = part(folder, Vector3.new(s, s * 0.8, s), CFrame.new(origin + Vector3.new(0, -20, 0)), Color3.fromRGB(110, 100, 90), Enum.Material.Slate)
		table.insert(S.orbit, { part = f, phase = (i - 1) / 6 * math.pi * 2, r = rand(4.2, 5.6), y = rand(2.2, 5.2) })
	end
	-- the impact ring (flat glowing cylinder) and an emitter anchor in the middle
	S.ring = part(folder, Vector3.new(0.12, 1, 1), CFrame.new(origin + Vector3.new(0, 1.7, 0)) * A(0, 0, math.pi / 2), C.Gold, Enum.Material.Neon, Enum.PartType.Cylinder, 1)
	S.centre = part(folder, Vector3.new(0.2, 0.2, 0.2), CFrame.new(origin + Vector3.new(0, 1.7, 0)), C.Gold, nil, nil, 1)
	local at = new("Attachment", {}, S.centre)
	S.dust = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 0, Color = ColorSequence.new(Color3.fromRGB(150, 128, 96), Color3.fromRGB(70, 60, 50)),
		Size = NumberSequence.new({ kp(0, 2), kp(1, 6) }), Transparency = NumberSequence.new({ kp(0, 0.35), kp(0.6, 0.6), kp(1, 1) }),
		Lifetime = NumberRange.new(1.0, 1.8), Speed = NumberRange.new(10, 18), SpreadAngle = Vector2.new(85, 85), Drag = 3.5,
		Acceleration = Vector3.new(0, 2, 0), RotSpeed = NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360), LightInfluence = 0.4,
		EmissionDirection = Enum.NormalId.Top }, at)
	local up = part(folder, Vector3.new(16, 0.2, 16), CFrame.new(origin + Vector3.new(0, 1.8, 0)), C.Gold, nil, nil, 1)
	S.goldRise = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 0, Color = ColorSequence.new(C.Gold),
		Size = NumberSequence.new({ kp(0, 0), kp(0.2, 0.18), kp(1, 0) }), Transparency = NumberSequence.new({ kp(0, 0.2), kp(1, 1) }),
		Lifetime = NumberRange.new(2, 3.2), Speed = NumberRange.new(0.8, 2.2), SpreadAngle = Vector2.new(20, 20), LightEmission = 1, LightInfluence = 0,
		Acceleration = Vector3.new(0, 0.6, 0), EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box }, up)
	-- light: a warm key light from the front, a gold glow from the cracks
	S.key = new("SpotLight", { Color = Color3.fromRGB(255, 214, 150), Brightness = 0, Range = 40, Angle = 50, Face = Enum.NormalId.Front, Shadows = true },
		part(folder, Vector3.new(0.2, 0.2, 0.2), CFrame.lookAt(origin + Vector3.new(0, 9, 13), origin + Vector3.new(0, 3, 0)), C.Gold, nil, nil, 1))
	S.glow = new("PointLight", { Color = C.Gold, Brightness = 0, Range = 16, Shadows = false }, S.centre)
	S.density = density
	return S
end

---------------------------------------------------------------- play
function M.play(h, X)
	if playing then return true end
	local player = Players.LocalPlayer
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not (hrp and hum and camera) then return false end
	playing = true
	local C, T = CONFIG.Colors, CONFIG.Times
	local reduced = player:GetAttribute("ReducedMotion") == true
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local density = CONFIG.Intensity * (mobile and CONFIG.MobileParticleScale or 1)
	local Crest = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("HerculesCrest"))

	---------------- saved state (all put back in cleanup)
	local pg = player:WaitForChild("PlayerGui")
	local hiddenGuis = {}
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "HerculesReveal" then g.Enabled = false; table.insert(hiddenGuis, g) end
	end
	local light = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
		ExposureCompensation = Lighting.ExposureCompensation, GlobalShadows = Lighting.GlobalShadows, FogEnd = Lighting.FogEnd, FogColor = Lighting.FogColor }
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoWas = atmo and { Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare, Color = atmo.Color, Decay = atmo.Decay, Offset = atmo.Offset }
	local effectsOff = {}
	for _, e in ipairs(Lighting:GetChildren()) do
		if (e:IsA("PostEffect")) and e.Enabled then e.Enabled = false; table.insert(effectsOff, e) end
	end
	local camWas = { Type = camera.CameraType, Subject = camera.CameraSubject, Fov = camera.FieldOfView, CF = camera.CFrame, Focus = camera.Focus }
	local anchoredWas = hrp.Anchored
	hrp.Anchored = true
	local ducked = {}
	for _, s in ipairs(game:GetDescendants()) do
		local ok, isLoop = pcall(function() return s:IsA("Sound") and s.Playing and (s.Looped or s.Parent == game:GetService("SoundService")) end)
		if ok and isLoop then ducked[s] = s.Volume; s.Volume = s.Volume * 0.12 end
	end
	local sounds = {}
	local function snd(key, vol, pitch)
		local name = CONFIG.Sounds[key]
		if name and X and X.sfx then local s = X.sfx(name, vol, pitch); if s then table.insert(sounds, s) end end
	end

	---------------- the screen: black, the crest, gold dust, the title, the flash
	local gui = new("ScreenGui", { Name = "HerculesReveal", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 460,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 5 }, gui)
	local holder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.42, 0.42),
		BackgroundTransparency = 1, ZIndex = 6 }, gui)
	new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, holder) -- (square, so the crest is a full circle)
	local screenCrest = Crest.build(holder, { px = 360, color = C.Gold })
	screenCrest.GroupTransparency = 1
	screenCrest.ZIndex = 6
	local dust = {}
	for i = 1, math.floor(26 * density + 0.5) do
		local d = new("Frame", { Size = UDim2.fromOffset(rand(2, 4), rand(2, 4)), BackgroundColor3 = C.Gold, BorderSizePixel = 0, BackgroundTransparency = 1,
			Position = UDim2.fromScale(rand(0.1, 0.9), rand(0.2, 1.0)), ZIndex = 7 }, gui)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, d)
		table.insert(dust, { f = d, x = d.Position.X.Scale, y = d.Position.Y.Scale, vy = rand(0.02, 0.06), sway = rand(0, 6) })
	end
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Gold, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 }, gui)
	local title = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.fromScale(0.8, 0.13),
		BackgroundTransparency = 1, Text = CONFIG.Title, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 1,
		FontFace = Font.fromEnum(Enum.Font.Garamond), ZIndex = 10 }, gui)
	title.FontFace = Font.new(title.FontFace.Family, Enum.FontWeight.Bold)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 205)),
		ColorSequenceKeypoint.new(0.55, C.Gold), ColorSequenceKeypoint.new(1, C.Bronze) }) }, title)
	local titleStroke = new("UIStroke", { Color = Color3.fromRGB(60, 34, 12), Thickness = 2.5, Transparency = 1 }, title)
	local sub = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.865), Size = UDim2.fromScale(0.6, 0.045),
		BackgroundTransparency = 1, Text = CONFIG.Subtitle, TextScaled = true, TextColor3 = C.Gold, TextTransparency = 1,
		FontFace = Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.SemiBold), ZIndex = 10 }, gui)
	local subStroke = new("UIStroke", { Color = Color3.fromRGB(40, 22, 8), Thickness = 1.5, Transparency = 1 }, sub)

	---------------- the stage and the figure (built under the black)
	local folder = new("Folder", { Name = "HerculesRevealStage" }, workspace)
	local plain = (X and X.STAGE_ORIGIN) or Vector3.new(4000, 200, 4000)
	local origin = plain + CONFIG.StageOffset
	local S = buildStage(folder, origin, C, density)
	local F = makeFigure(char, folder)
	if not F then
		folder:Destroy(); gui:Destroy(); playing = false
		for _, g in ipairs(hiddenGuis) do g.Enabled = true end
		hrp.Anchored = anchoredWas
		return false
	end
	if CONFIG.Costume then dress(F, C) end
	local H = F.H
	local front = Vector3.new(0, 0, -1) -- he faces -Z; the camera stands on that side
	local rootCF = CFrame.lookAt(origin + Vector3.new(0, 3, 0), origin + Vector3.new(0, 3, 0) + front)
	local hl = new("Highlight", { FillColor = C.Charcoal, FillTransparency = 0, OutlineColor = C.Gold, OutlineTransparency = 0.35,
		DepthMode = Enum.HighlightDepthMode.Occluded, Adornee = F.model }, F.model)
	-- the big crest behind him (a glowing panel, both faces)
	local crestPart = part(folder, Vector3.new(H * 1.25, H * 1.25, 0.05), CFrame.lookAt(origin + Vector3.new(0, S.top - origin.Y + H * 0.72, 1.6), origin + Vector3.new(0, S.top - origin.Y + H * 0.72, 1.6) + front),
		C.Gold, nil, nil, 1)
	local crestGroups = {}
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = new("SurfaceGui", { Face = face, LightInfluence = 0, Brightness = 2.2, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
			CanvasSize = Vector2.new(600, 600), ZOffset = 0 }, crestPart)
		local cg = Crest.build(sg, { px = 600, color = C.Gold })
		cg.GroupTransparency = 1
		table.insert(crestGroups, cg)
	end
	-- the golden spirit lion (the Blender lion, glowing) waiting under the platform behind him
	local lion, lionY
	do
		local models = ReplicatedStorage:FindFirstChild("CutsceneModels")
		local src = models and models:FindFirstChild("SpiritLion")
		if src and src:IsA("BasePart") then
			lion = src:Clone()
			lion.Size = lion.Size * (H * CONFIG.LionHeight / lion.Size.Y)
			pcall(function() lion.TextureID = "" end)
			lion.Color = C.Gold; lion.Material = Enum.Material.Neon; lion.Transparency = 1
			lion.Anchored = true; lion.CanCollide = false; lion.CanQuery = false; lion.CanTouch = false; lion.CastShadow = false
			lion.CFrame = CFrame.new(origin + Vector3.new(0, -50, 0))
			lion.Parent = folder
			lionY = S.top + lion.Size.Y / 2
			new("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 0, Color = ColorSequence.new(Color3.new(1, 1, 1), C.Gold),
				Size = NumberSequence.new({ kp(0, 0.35), kp(1, 0) }), Transparency = NumberSequence.new({ kp(0, 0), kp(1, 1) }), Lifetime = NumberRange.new(0.8, 1.6),
				Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 3, 0), LightEmission = 1, LightInfluence = 0 }, lion)
		end
	end

	-- the grade: a dark, warm, high-contrast night
	Lighting.ClockTime = 21.5; Lighting.Brightness = 0.6; Lighting.GlobalShadows = true; Lighting.ExposureCompensation = 0.15
	Lighting.Ambient = Color3.fromRGB(38, 33, 32); Lighting.OutdoorAmbient = Color3.fromRGB(44, 38, 36)
	Lighting.FogEnd = 160; Lighting.FogColor = C.Charcoal
	if atmo then atmo.Density = 0.45; atmo.Haze = 2; atmo.Glare = 0; atmo.Offset = 0; atmo.Color = Color3.fromRGB(40, 34, 30); atmo.Decay = C.Charcoal end
	local grade = new("ColorCorrectionEffect", { Name = "HerculesGrade", Contrast = 0.18, Saturation = 0.05, TintColor = Color3.fromRGB(255, 236, 214) }, Lighting)
	local bloom = new("BloomEffect", { Name = "HerculesBloom", Intensity = 0.6, Size = 30, Threshold = 1.4 }, Lighting)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 55

	---------------- run (one frame loop); dying or respawning ends it
	local finished = false
	local diedConn = hum.Died:Connect(function() finished = true end)
	local charConn = player.CharacterRemoving:Connect(function() finished = true end)
	local t0 = os.clock()
	local fired = {}
	local function once(key) if fired[key] then return false end; fired[key] = true; return true end
	local shakeT, shakeAmp = -10, 1
	local function lookCF(pos, at) return CFrame.lookAt(pos, at) end
	local camA = lookCF(origin + Vector3.new(0, 2.2, -24), origin + Vector3.new(0, H * 1.1 + 1.6, 0)) -- far, low
	local camB = lookCF(origin + Vector3.new(0, 2.4, -13), origin + Vector3.new(0, H * 0.9 + 1.6, 0)) -- pushed in
	local camC = lookCF(origin + Vector3.new(0, 1.9, -17.5), origin + Vector3.new(0, H * 0.95 + 1.6, 0)) -- pulled back, tilted up: head to toe
	local camD = lookCF(origin + Vector3.new(2.5, 2.4, -21), origin + Vector3.new(0, H * 1.15 + 1.6, 1.5)) -- wider and higher: him and the lion
	local function orbitCam(u) -- the slow circle in the hero hold
		local ang = math.rad(-CONFIG.OrbitDegrees * 0.4 + CONFIG.OrbitDegrees * u)
		return lookCF(origin + Vector3.new(math.sin(ang) * 18.5, 2.2, -math.cos(ang) * 18.5), origin + Vector3.new(0, H * 0.95 + 1.6, 0))
	end
	local tick = 0

	while not finished do
		local t = os.clock() - t0
		if t >= T.Total then break end
		local dt = RunService.RenderStepped:Wait()
		t = os.clock() - t0
		tick += dt

		------ AWAKEN (0-1): the crest rises out of the black, gold dust drifts
		local crestIn = smooth(t / 0.8)
		local crestOut = smooth((t - (T.Awaken - 0.25)) / 0.3)
		screenCrest.GroupTransparency = 1 - crestIn * 0.95 * (1 - crestOut)
		holder.Size = UDim2.fromScale(0.36 + 0.08 * crestIn, 0.36 + 0.08 * crestIn)
		for _, d in ipairs(dust) do
			d.y -= d.vy * dt
			if d.y < 0.05 then d.y = 1.0 end
			d.f.Position = UDim2.fromScale(d.x + math.sin(t * 1.3 + d.sway) * 0.01, d.y)
			d.f.BackgroundTransparency = 1 - (0.75 * crestIn) * (1 - crestOut)
		end
		if t < 0.1 and once("rumble") then snd("Rumble", 0.25, 0.75) end
		if t >= T.Awaken - 0.25 then black.BackgroundTransparency = smooth((t - (T.Awaken - 0.25)) / 0.35) end

		------ the figure
		local groundY = S.top
		if t < T.Drop then
			-- hanging above the platform as a silhouette, sinking slightly, trembling with power
			local hover = H * (0.75 - 0.12 * smooth((t - T.Awaken) / (T.Drop - T.Awaken)))
			F.pose(rootCF, POSES.Hover, groundY, hover + math.sin(t * 9) * 0.03)
		elseif t < T.Land then
			local u = clamp01((t - T.Drop) / (T.Land - T.Drop))
			F.pose(rootCF, poseLerp(POSES.Hover, POSES.Kneel, smooth(u)), groundY, H * 0.63 * (1 - u * u))
		elseif t < T.StandFrom then
			F.pose(rootCF, POSES.Kneel, groundY, 0)
		elseif t < T.StandTo then
			local u = smooth((t - T.StandFrom) / (T.StandTo - T.StandFrom))
			F.pose(rootCF, poseLerp(POSES.Kneel, POSES.Hero, u), groundY, 0)
		else
			local breathe = math.sin(t * 2.2) * 0.02
			local p = poseLerp(POSES.Hero, POSES.Hero, 1)
			p.Waist = POSES.Hero.Waist * A(breathe, 0, 0)
			F.pose(rootCF, p, groundY, 0)
		end

		------ BUILDUP (1-2): cracks spread, fragments tremble and lift, the silhouette's outline glows
		local build = clamp01((t - T.Awaken) / (T.Drop - T.Awaken))
		for _, c in ipairs(S.cracks) do
			local on = clamp01((build - c.at) * 6)
			c.part.Transparency = 1 - on * 0.85
		end
		S.glow.Brightness = 1.2 * build
		for _, f in ipairs(S.frags) do
			if t < T.Land then
				local j = 0.05 * build
				f.part.CFrame = CFrame.new(f.home + Vector3.new(rand(-j, j), f.lift * smooth(build) * 0.6, rand(-j, j))) * A(f.spin.X * build * 0.2, f.spin.Y * build * 0.2, 0)
			end
		end
		if t >= T.Awaken and once("rise") then snd("Rise", 0.35, 0.7) end

		------ IMPACT (2.12)
		if t >= T.Land and once("impact") then
			snd("Impact", 0.7, 0.9); snd("Hit", 0.5, 0.6)
			flash.BackgroundTransparency = reduced and 0.75 or 0.3
			TweenService:Create(flash, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
			S.dust:Emit(math.floor(40 * density + 0.5))
			S.ring.Transparency = 0.15
			S.ring.Size = Vector3.new(0.12, 2, 2)
			TweenService:Create(S.ring, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { Size = Vector3.new(0.12, 34, 34), Transparency = 1 }):Play()
			S.glow.Brightness = 6
			TweenService:Create(S.glow, TweenInfo.new(0.8), { Brightness = 1.6 }):Play()
			for _, f in ipairs(S.frags) do
				local out = Vector3.new(math.cos(f.a), 0, math.sin(f.a))
				local goal = f.home + out * rand(6, 12) + Vector3.new(0, rand(1.5, 4), 0)
				TweenService:Create(f.part, TweenInfo.new(rand(0.5, 0.8), Enum.EasingStyle.Quad), { CFrame = CFrame.new(goal) * A(rand(0, 6), rand(0, 6), 0), Transparency = 1 }):Play()
			end
			shakeT, shakeAmp = t, 1
		end

		------ REVEAL (2.6-4.5): the silhouette lifts, the crest forms behind him, the key light comes up
		local rev = smooth((t - 2.6) / 1.2)
		hl.FillTransparency = rev
		hl.OutlineTransparency = 0.35 + 0.65 * rev
		for _, cg in ipairs(crestGroups) do cg.GroupTransparency = 1 - 0.95 * smooth((t - 3.0) / 1.3) end
		S.key.Brightness = 3.2 * rev
		if t >= 3.0 and once("crest") then snd("Rise", 0.4, 1.0) end

		------ LION (4.5-6.3): the spirit lion rises out of the cracks behind him, roars, then bursts into gold sparks
		if lion then
			if t >= T.Lion and t < T.LionGone then
				local rise = easeOut((t - T.Lion) / 0.8)
				local roarK = math.sin(clamp01((t - T.LionRoar) / 0.45) * math.pi) -- swells on the roar
				local s = 1 + 0.06 * roarK
				lion.CFrame = CFrame.new(origin.X, lionY - lion.Size.Y * (1 - rise), origin.Z + 4.2) * CFrame.new(0, 0, 0)
				lion.Transparency = 1 - 0.75 * rise - 0.2 * roarK
				lion.Size = lion.Size -- (kept; the swell is in the light)
				S.glow.Brightness = math.max(S.glow.Brightness, 1.6 + 4 * roarK)
				for _, cg in ipairs(crestGroups) do cg.GroupTransparency = 0.05 - 0.05 * roarK end
				if t >= T.Lion and once("lionRise") then snd("Rise", 0.45, 0.6); snd("Rumble", 0.3, 0.9) end
				if t >= T.LionRoar and once("roar") then snd("Roar", 0.65, 0.85); shakeT, shakeAmp = t, 0.5 end
			elseif t >= T.LionGone and once("lionGone") then
				local pe = lion:FindFirstChildOfClass("ParticleEmitter")
				if pe then pe:Emit(math.floor(45 * density + 0.5)) end
				TweenService:Create(lion, TweenInfo.new(0.5), { Transparency = 1 }):Play()
				snd("Hit", 0.35, 1.3)
			end
		end

		------ HERO (6.3-9.5): title, orbiting stones, rising gold, one pulse through the cracks
		local hold = clamp01((t - T.Hold) / 0.6)
		title.TextTransparency = 1 - hold
		titleStroke.Transparency = 1 - hold * 0.8
		sub.TextTransparency = 1 - smooth((t - T.Hold - 0.25) / 0.6)
		subStroke.Transparency = 1 - smooth((t - T.Hold - 0.25) / 0.6) * 0.7
		if t >= T.Hold and once("title") then
			snd("Title", 0.45, 1)
			S.goldRise.Rate = 14 * density
		end
		for _, o in ipairs(S.orbit) do
			if t >= T.Hold - 0.3 then
				local a = o.phase + t * 0.6
				o.part.CFrame = CFrame.new(origin + Vector3.new(math.cos(a) * o.r, S.top - origin.Y + o.y + math.sin(t * 1.4 + o.phase) * 0.25, math.sin(a) * o.r)) * A(t, t * 0.7, 0)
				o.part.Transparency = 1 - smooth((t - (T.Hold - 0.3)) / 0.5)
			end
		end
		if t >= T.Hold + 0.3 then
			local pulse = math.sin(clamp01((t - T.Hold - 0.3) / 0.8) * math.pi)
			for _, c in ipairs(S.cracks) do c.part.Transparency = 0.15 - 0.15 * pulse end
			S.glow.Brightness = 1.6 + 3 * pulse
		elseif t > T.Land + 0.8 and t < T.Hold then
			for _, c in ipairs(S.cracks) do c.part.Transparency = 0.15 + 0.35 * rev end -- (the cracks dim a little as the dust settles)
		end

		------ the camera: push in (1-2), shake (impact), pull back and tilt up (2.6-4.5), then a slow drift
		local cam
		if t < T.Drop then cam = camA:Lerp(camB, smooth((t - T.Awaken) / (T.Drop - T.Awaken)))
		elseif t < 2.6 then cam = camB
		elseif t < T.Lion then cam = camB:Lerp(camC, smooth((t - 2.6) / (T.Lion - 2.6)))
		elseif t < T.Hold then cam = camC:Lerp(camD, smooth((t - T.Lion) / 0.9))
		else cam = camD:Lerp(orbitCam(smooth((t - T.Hold) / (T.Total - T.Hold))), smooth((t - T.Hold) / 1.0)) end
		local since = t - shakeT
		if not reduced and since < 0.45 then
			local k = (1 - since / 0.45) ^ 2 * CONFIG.ShakeStuds * CONFIG.Intensity * shakeAmp
			cam = cam * CFrame.new(rand(-k, k), rand(-k, k), 0)
		end
		camera.CFrame = cam

		------ fade out at the very end
		if t >= T.Total - T.FadeOut then
			local u = clamp01((t - (T.Total - T.FadeOut)) / T.FadeOut)
			black.BackgroundTransparency = 1 - u
			title.TextTransparency = math.max(title.TextTransparency, u)
			sub.TextTransparency = math.max(sub.TextTransparency, u)
		end
	end

	---------------- cleanup: put everything back (also after dying / respawning)
	diedConn:Disconnect(); charConn:Disconnect()
	black.BackgroundTransparency = 0
	title.Visible = false; sub.Visible = false; holder.Visible = false
	for _, d in ipairs(dust) do d.f.Visible = false end
	folder:Destroy()
	grade:Destroy(); bloom:Destroy()
	for k, v in pairs(light) do Lighting[k] = v end
	if atmo and atmoWas then for k, v in pairs(atmoWas) do atmo[k] = v end end
	for _, e in ipairs(effectsOff) do if e.Parent then e.Enabled = true end end
	for s, v in pairs(ducked) do if s.Parent then s.Volume = v end end
	for _, s in ipairs(sounds) do if s.Parent then TweenService:Create(s, TweenInfo.new(0.4), { Volume = 0 }):Play() end end
	camera.CFrame = camWas.CF; camera.Focus = camWas.Focus -- (the game camera carries on from where it was)
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = camWas.Fov
	local nowChar = player.Character
	local nowHum = nowChar and nowChar:FindFirstChildOfClass("Humanoid")
	camera.CameraSubject = nowHum or camWas.Subject
	if hrp.Parent then hrp.Anchored = anchoredWas end
	for _, g in ipairs(hiddenGuis) do if g.Parent then g.Enabled = true end end
	local fade = TweenService:Create(black, TweenInfo.new(T.FadeIn, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	fade:Play()
	fade.Completed:Wait()
	gui:Destroy()
	playing = false
	return true
end

return M

--[[ PLACEHOLDERS (procedural stand-ins for the finished concept art) and how to replace them
  - Lion crest: built from UI rings, a band of small squares (standing in for a Greek-key border) and the Blender lion
    (ReplicatedStorage.CutsceneModels.SpiritLion) as a gold silhouette. For the finished crest, upload an image and set
    HerculesCrest.IMAGE = "rbxassetid://<id>" in ReplicatedStorage.HeightRNG.HerculesCrest.
  - Costume: simple parts riding on your avatar (ivory tunic, crimson sash, bronze bracers and greaves, a ball-and-block
    lion pelt). For the finished look, make the pieces as meshes or accessories and add them in dress().
  - Poses: code-driven (one-knee landing, rising, hero stance) - no animation asset. To use an animation instead,
    upload one and play it on the figure in place of POSES.
  - Sounds: the game's existing sound list in RollClient (rumble, whoosh, boom, hit, fanfare). Swap the names in
    CONFIG.Sounds, or add new ids to RollClient's SFX table.
  - Stage: stone platform, cracks, columns, fragments and dust are all built from parts and Roblox's built-in particle
    textures; nothing on the real map is touched. ]]
