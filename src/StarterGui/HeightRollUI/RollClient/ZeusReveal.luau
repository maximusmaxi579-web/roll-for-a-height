--[[ ZEUS aura reveal - "Sovereign of the Sky" (12 seconds, on your screen only). Replaces the old Zeus cutscene.
  The king of Olympus arrives through a storm. A presentation copy of your own avatar (your face, hair and body, like
  any Roblox character) dressed as Zeus - ivory toga with gold edging, royal-blue sash and cape, gold wrist guards,
  sandals and a laurel crown, with a blue glow when his eyes ignite - plays the part; your real character is only held still.
    0.0-1.2  THE STORM APPROACHES  near-black, distant wind and a thunder roll, faint clouds, one flicker, dark again
    1.2-2.5  THE HEAVENS OPEN      look up: clouds spiral round an opening, blue veins, three flashes, a gold shaft
    2.5-3.6  THE FIRST SIGN        low over the marble: pebbles shake and float, arcs jump, the Greek ring lights up
    3.6-4.4  SUSPENSION            Zeus hangs in the shaft as a silhouette; near silence for the last 0.2 s
    4.4-5.1  DIVINE IMPACT         the great bolt, a hard landing, flash, crack + thunder, shockwave, dust, cracks, shake
    5.1-6.5  THE KING RISES        up from his feet: power climbs into his wrist guards, he straightens, his eyes ignite
    6.5-8.0  FORGING THE THUNDERBOLT  a point of light, a jagged core, branches, a glow - he closes his hand on it (snap)
    8.0-9.5  OLYMPIAN AUTHORITY    a 35 degree orbit: the golden ring assembles, twelve marks light clockwise, arcs
    9.5-11.0 TITLE                 low hero shot: ZEUS / SOVEREIGN OF THE SKY, a light sweep, an orchestral hit
    11.0-12.0 RETURN               the title fades, the storm calms, back to the game
  Entry points:  M.play(heightTable, helpers)  (RollClient)   M.Play(character)   M.Cancel()
  Everything is put back on finish, SKIP, Cancel, death or respawn. Settings: CONFIG below. ]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

---------------------------------------------------------------- CONFIG (everything you'd want to change is here)
local CONFIG = {
	Duration = 12, -- seconds (the beats below are stretched to fit)
	Beats = { Storm = 0, Heavens = 1.2, Sign = 2.5, Suspend = 3.6, Impact = 4.4, Rise = 5.1, Forge = 6.5, Authority = 8.0, Title = 9.5, Return = 11.0 },
	Colors = {
		Midnight = Color3.fromRGB(8, 13, 33), -- #080D21
		Storm = Color3.fromRGB(36, 59, 100), -- #243B64
		Electric = Color3.fromRGB(86, 207, 255), -- #56CFFF
		White = Color3.fromRGB(239, 251, 255), -- #EFFBFF
		Gold = Color3.fromRGB(255, 214, 117), -- #FFD675
		Ivory = Color3.fromRGB(238, 230, 210), Royal = Color3.fromRGB(28, 44, 140), Marble = Color3.fromRGB(214, 214, 220),
	},
	Intensity = 1, -- lightning, particles, shake (0.5 calmer .. 1.5 stronger)
	Volume = 1, -- every sound in the scene
	ReducedMotion = false, -- force the calm version for everyone (players can also turn it on in Settings)
	ReducedFlash = false, -- softer flashes for everyone (also on with the player's Reduced motion setting)
	MobileScale = 0.55, -- phones draw this share of the clouds, particles and lightning branches
	ShakeStuds = 0.45, -- the impact shake (the only strong one)
	Title = "ZEUS", Subtitle = "S O V E R E I G N   O F   T H E   S K Y",
	BoltModel = "ZeusBolt", -- ReplicatedStorage model for the thunderbolt in his hand (the Blender bolt); missing = beams only
	-- Sound ids (Roblox Creator Store, free). Leave one nil to skip it.
	Sounds = {
		Wind = 81404060588532, -- Howling Wind
		ThunderRoll = 72113341430811, -- WX_Thunder_Rolling_01 (distant roll)
		Thunder = 9113169432, -- Artillery Distant 2 (Pro Sound Effects): deep booms, used as heavy thunder
		Hum = 136758740736300, -- ELECTRIC BUZZ (the rising hum)
		Crack = 6734393210, -- thunder strike (the main crack)
		Snap = 9119583983, -- Static burst (Pro Sound Effects): the grip snap
		Music = 9039690188, -- Brassy Fat Throb (APM Music): the orchestral hit at the title
	},
}

local M = {}
M.CONFIG = CONFIG
local playing, cancelRequested = false, false
local lastHelpers = nil

local A, V3, CF = CFrame.Angles, Vector3.new, CFrame.new
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end
local function clamp01(x) return math.clamp(x, 0, 1) end
local function smooth(x) x = clamp01(x); return x * x * (3 - 2 * x) end
local function lerp(a, b, u) return a + (b - a) * u end
local function rand(a, b) return a + math.random() * (b - a) end
local function part(parent, size, cf, color, mat, shape, props)
	local p = new("Part", { Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.SmoothPlastic, Shape = shape or Enum.PartType.Block,
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, parent)
	if props then for k, v in pairs(props) do p[k] = v end end
	return p
end

---------------------------------------------------------------- poses (R15 joints, radians)
-- +X on a hip lifts the leg forward, -X on a knee bends it, +X on the waist leans back, +Z raises the right arm out
-- (-Z the left), +X on a shoulder raises the arm forward, +X on an elbow bends it, +X on the neck tips the head back.
local POSE = {
	Suspended = { Neck = A(-0.45, 0, 0), Waist = A(-0.08, 0, 0), RightShoulder = A(0.1, 0, 0.45), LeftShoulder = A(0.1, 0, -0.45),
		RightElbow = A(0.15, 0, 0), LeftElbow = A(0.15, 0, 0), RightHip = A(0.1, 0, 0), LeftHip = A(-0.05, 0, 0), RightKnee = A(-0.2, 0, 0), LeftKnee = A(-0.1, 0, 0) },
	Landed = { Root = A(-0.12, 0, 0), Neck = A(-0.3, 0, 0), Waist = A(-0.2, 0, 0), RightHip = A(0.55, 0, 0), RightKnee = A(-0.85, 0, 0), LeftHip = A(0.45, 0, 0), LeftKnee = A(-0.75, 0, 0),
		RightShoulder = A(0.2, 0, 0.55), LeftShoulder = A(0.2, 0, -0.55), RightElbow = A(0.3, 0, 0), LeftElbow = A(0.3, 0, 0) },
	Standing = { Neck = A(0.05, 0, 0), Waist = A(0.05, 0, 0), RightShoulder = A(0.05, 0, 0.18), LeftShoulder = A(0.05, 0, -0.18), RightElbow = A(0.2, 0, 0), LeftElbow = A(0.2, 0, 0) },
	Offer = { Neck = A(0.05, 0, 0), Waist = A(0.05, 0, 0), RightShoulder = A(1.25, 0, 0.35), RightElbow = A(0.35, 0, 0), RightWrist = A(-0.3, 0, 0),
		LeftShoulder = A(0.05, 0, -0.2), LeftElbow = A(0.25, 0, 0) },
	Command = { Neck = A(0.12, 0, 0), Waist = A(0.1, 0, 0), RightShoulder = A(0.6, 0, 1.25), RightElbow = A(0.9, 0, 0), RightWrist = A(-0.2, 0, 0),
		LeftShoulder = A(0.15, 0, -0.35), LeftElbow = A(0.3, 0, 0), RightHip = A(0.05, 0, -0.06), LeftHip = A(-0.05, 0, 0.06) },
}
local function poseLerp(a, b, u)
	local out = {}
	for k, cf in pairs(a) do out[k] = cf:Lerp(b[k] or CFrame.identity, u) end
	for k, cf in pairs(b) do if not a[k] then out[k] = CFrame.identity:Lerp(cf, u) end end
	return out
end

---------------------------------------------------------------- the presentation rig: a posable copy of your avatar
local function makeFigure(char, parent)
	local was = char.Archivable
	char.Archivable = true
	local fig = char:Clone()
	char.Archivable = was
	if not fig then return nil end
	for _, d in ipairs(fig:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("Sound") then d:Destroy() end
	end
	for _, c in ipairs(fig:GetChildren()) do if c:IsA("Model") or c:IsA("Folder") then c:Destroy() end end
	local hum = fig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		local an = hum:FindFirstChildOfClass("Animator"); if an then an:Destroy() end
	end
	pcall(function() fig:ScaleTo(1) end)
	fig.Name = "ZeusFigure"
	local root = fig:FindFirstChild("HumanoidRootPart")
	if not root then fig:Destroy(); return nil end
	local joints, byChild = {}, {}
	for _, j in ipairs(fig:GetDescendants()) do
		local p0, p1, c0, c1
		if j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then p0, p1, c0, c1 = j.Attachment0.Parent, j.Attachment1.Parent, j.Attachment0.CFrame, j.Attachment1.CFrame
		elseif j:IsA("Motor6D") and j.Part0 and j.Part1 then p0, p1, c0, c1 = j.Part0, j.Part1, j.C0, j.C1 end
		if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") and not byChild[p1] then
			local e = { name = j.Name, p0 = p0, p1 = p1, c0 = c0, c1 = c1 }
			byChild[p1] = e; table.insert(joints, e)
		end
	end
	local order, placed = {}, { [root] = true }
	local progress = true
	while progress do
		progress = false
		for _, e in ipairs(joints) do if placed[e.p0] and not placed[e.p1] then table.insert(order, e); placed[e.p1] = true; progress = true end end
	end
	-- your own face, hair and accessories stay (they ride on the body part they're attached to); name tags don't
	local riders = {}
	local function bodyOf(p)
		for _, j in ipairs(fig:GetDescendants()) do
			local a, b
			if j:IsA("JointInstance") or j:IsA("WeldConstraint") then a, b = j.Part0, j.Part1
			elseif j:IsA("Constraint") and j.Attachment0 and j.Attachment1 then a, b = j.Attachment0.Parent, j.Attachment1.Parent end
			if a == p and placed[b] then return b end
			if b == p and placed[a] then return a end
		end
		return nil
	end
	for _, p in ipairs(fig:GetDescendants()) do
		if p:IsA("BasePart") and not placed[p] then
			local b = bodyOf(p)
			if b then table.insert(riders, { part = p, body = b, rel = b.CFrame:ToObjectSpace(p.CFrame) }) else p.Transparency = 1 end
		end
	end
	for _, d in ipairs(fig:GetDescendants()) do
		if d:IsA("BillboardGui") then d:Destroy()
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then d.Enabled = false
		elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CastShadow = true end
	end
	fig.Parent = parent
	local F = { model = fig, root = root, order = order, riders = riders, parts = {}, cfs = {} }
	local _, size = fig:GetBoundingBox()
	F.H = size.Y
	function F.pose(rootCF, pose, t)
		local cf = { [root] = rootCF }
		for _, e in ipairs(order) do cf[e.p1] = cf[e.p0] * e.c0 * (pose[e.name] or CFrame.identity) * e.c1:Inverse() end
		table.clear(F.parts); table.clear(F.cfs)
		for p, c in pairs(cf) do table.insert(F.parts, p); table.insert(F.cfs, c) end
		for _, r in ipairs(F.riders) do
			local b = cf[r.body]
			if b then
				local rel = r.rel
				if r.wind then rel = rel * r.wind(t) end
				table.insert(F.parts, r.part); table.insert(F.cfs, b * rel)
			end
		end
		workspace:BulkMoveTo(F.parts, F.cfs, Enum.BulkMoveMode.FireCFrameChanged)
		F.cf = cf
		return cf
	end
	function F.lowestAt(rootCF, pose) -- how far below the root the feet reach in this pose
		local cf = { [root] = rootCF }
		for _, e in ipairs(order) do cf[e.p1] = cf[e.p0] * e.c0 * (pose[e.name] or CFrame.identity) * e.c1:Inverse() end
		local lowest = math.huge
		for _, n in ipairs({ "LeftFoot", "RightFoot" }) do
			local p = fig:FindFirstChild(n)
			if p and cf[p] then lowest = math.min(lowest, cf[p].Position.Y - p.Size.Y / 2) end
		end
		return rootCF.Position.Y - lowest
	end
	return F
end

-- the Zeus costume (procedural stand-ins, riding on the body)
local function dress(F, C, windAmt)
	local fig = F.model
	local function on(bodyName, size, offset, color, mat, shape, wind)
		local b = fig:FindFirstChild(bodyName)
		if not b then return nil end
		local p = part(fig, size, b.CFrame * offset, color, mat or Enum.Material.Fabric, shape, { CastShadow = true })
		table.insert(F.riders, { part = p, body = b, rel = offset, wind = wind })
		return p
	end
	local head, ut, lt = fig:FindFirstChild("Head"), fig:FindFirstChild("UpperTorso"), fig:FindFirstChild("LowerTorso")
	local white = Color3.fromRGB(240, 240, 236)
	if head then
		-- your own face and hair stay; Zeus adds a thin gold laurel crown and a soft blue glow from the eyes
		local s = head.Size
		for i = 0, 13 do
			local a = i / 14 * math.pi * 2
			on("Head", V3(s.X * 0.16, s.Y * 0.06, s.Z * 0.07), CF(math.cos(a) * s.X * 0.58, s.Y * 0.3, math.sin(a) * s.Z * 0.58) * A(0, -a, 0.45), C.Gold, Enum.Material.Metal)
		end
		F.eyeGlow = on("Head", V3(0.05, 0.05, 0.05), CF(0, s.Y * 0.1, -s.Z * 0.7), C.Electric, Enum.Material.SmoothPlastic)
		if F.eyeGlow then F.eyeGlow.Transparency = 1; F.eyeGlow.CastShadow = false end
	end
	local function flutter(amp, speed, phase)
		return function(t) return A(math.sin(t * speed + phase) * amp * windAmt, 0, math.sin(t * speed * 1.3 + phase) * amp * 0.4 * windAmt) end
	end
	if ut then
		local s = ut.Size
		-- like a Roblox shirt: a thin layer that keeps the blocky shape
		on("UpperTorso", V3(s.X * 1.02, s.Y * 1.0, s.Z * 1.04), CF(), C.Ivory) -- toga
		on("UpperTorso", V3(s.X * 1.03, s.Y * 0.06, s.Z * 1.05), CF(0, -s.Y * 0.47, 0), C.Gold, Enum.Material.SmoothPlastic) -- gold edge
		on("UpperTorso", V3(s.X * 0.22, s.Y * 1.05, s.Z * 1.07), CF(-s.X * 0.12, 0, 0) * A(0, 0, math.rad(34)), C.Royal, Enum.Material.SmoothPlastic) -- the royal-blue sash
		on("UpperTorso", V3(s.X * 0.13, s.X * 0.13, s.Z * 0.1), CF(-s.X * 0.3, s.Y * 0.32, -s.Z * 0.54), C.Gold, Enum.Material.SmoothPlastic, Enum.PartType.Ball) -- the clasp
		-- the cape, hanging from the shoulders and moving in the wind
		local cape = CF(0, s.Y * 0.42, s.Z * 0.56)
		on("UpperTorso", V3(s.X * 0.98, s.Y * 2.3, 0.08), cape * CF(0, -s.Y * 1.15, 0.02), C.Royal, Enum.Material.SmoothPlastic, nil, flutter(0.1, 5, 0))
		on("UpperTorso", V3(s.X * 1.0, s.Y * 0.06, 0.1), cape * CF(0, -s.Y * 2.28, 0.03), C.Gold, Enum.Material.SmoothPlastic, nil, flutter(0.1, 5, 0))
	end
	if lt then
		local s = lt.Size
		on("LowerTorso", V3(s.X * 1.04, s.Y * 1.02, s.Z * 1.06), CF(), C.Ivory, Enum.Material.SmoothPlastic) -- the toga round the waist
		on("LowerTorso", V3(s.X * 1.05, s.Y * 0.12, s.Z * 1.07), CF(0, s.Y * 0.44, 0), C.Gold, Enum.Material.SmoothPlastic) -- gold belt
	end
	for _, n in ipairs({ "LeftLowerArm", "RightLowerArm" }) do
		local b = fig:FindFirstChild(n)
		if b then
			local s = b.Size
			F[n .. "Guard"] = on(n, V3(s.X * 1.05, s.Y * 0.45, s.Z * 1.05), CF(0, -s.Y * 0.2, 0), C.Gold, Enum.Material.SmoothPlastic) -- wrist guards
		end
	end
	for _, n in ipairs({ "LeftFoot", "RightFoot" }) do
		local b = fig:FindFirstChild(n)
		if b then
			local s = b.Size
			on(n, V3(s.X * 1.03, s.Y * 0.2, s.Z * 1.04), CF(0, -s.Y * 0.42, 0), C.Gold, Enum.Material.SmoothPlastic) -- sandal soles
			on(n, V3(s.X * 1.04, s.Y * 0.1, s.Z * 0.16), CF(0, s.Y * 0.1, -s.Z * 0.2), C.Gold, Enum.Material.SmoothPlastic) -- straps
		end
	end
end

---------------------------------------------------------------- lightning (beams between jittered points)
local boltHolder -- an invisible part the beams' attachments sit in
local function zigzag(p0, p1, n, jag)
	local pts = { p0 }
	local dir = p1 - p0
	local side = dir:Cross(V3(0, 1, 0)); if side.Magnitude < 0.01 then side = V3(1, 0, 0) end
	side = side.Unit
	local up = dir:Cross(side).Unit
	for i = 1, n - 1 do
		local u = i / n
		local off = (side * rand(-1, 1) + up * rand(-1, 1)) * jag * math.sin(u * math.pi)
		table.insert(pts, p0:Lerp(p1, u) + off)
	end
	table.insert(pts, p1)
	return pts
end
local function drawBolt(pts, width, color, glowColor, life, brightness)
	local made = {}
	local origin = boltHolder.Position
	local prev
	for i, p in ipairs(pts) do
		local a = new("Attachment", { Position = p - origin }, boltHolder)
		table.insert(made, a)
		if prev then
			table.insert(made, new("Beam", { Attachment0 = prev, Attachment1 = a, Width0 = width, Width1 = width, FaceCamera = true, Segments = 1,
				Color = ColorSequence.new(color), LightEmission = 1, LightInfluence = 0, Brightness = brightness or 3, Transparency = NumberSequence.new(0) }, boltHolder))
			table.insert(made, new("Beam", { Attachment0 = prev, Attachment1 = a, Width0 = width * 3.5, Width1 = width * 3.5, FaceCamera = true, Segments = 1,
				Color = ColorSequence.new(glowColor), LightEmission = 1, LightInfluence = 0, Brightness = 1.2, Transparency = NumberSequence.new(0.55) }, boltHolder))
		end
		prev = a
	end
	if life then task.delay(life, function() for _, x in ipairs(made) do x:Destroy() end end) end
	return made
end
local function strike(p0, p1, width, branches, life, C, segs)
	local pts = zigzag(p0, p1, segs or 10, (p1 - p0).Magnitude * 0.05)
	local all = drawBolt(pts, width, C.White, C.Electric, life)
	for b = 1, branches do
		local k = math.random(2, #pts - 2)
		local q = pts[k]
		local tip = q + ((p1 - p0).Unit * rand(0.2, 0.4) + V3(rand(-1, 1), rand(-0.3, 0.3), rand(-1, 1)) * 0.6).Unit * (p1 - p0).Magnitude * rand(0.12, 0.25)
		for _, x in ipairs(drawBolt(zigzag(q, tip, 4, (tip - q).Magnitude * 0.12), width * 0.5, C.White, C.Electric, life)) do table.insert(all, x) end
	end
	return all
end

---------------------------------------------------------------- the stage: marble platform, storm clouds, columns
local function buildStage(folder, o, C, detail)
	local S = { o = o }
	local top = o.Y + 1.4
	S.top = top
	part(folder, V3(600, 2, 600), CF(o + V3(0, -6, 0)), C.Midnight, Enum.Material.Slate) -- the dark below
	local plat = part(folder, V3(1.4, 21, 21), CF(o + V3(0, 0.7, 0)) * A(0, 0, math.pi / 2), C.Marble, Enum.Material.Marble, Enum.PartType.Cylinder, { CastShadow = true })
	part(folder, V3(2.6, 23.5, 23.5), CF(o + V3(0, -0.6, 0)) * A(0, 0, math.pi / 2), Color3.fromRGB(150, 150, 160), Enum.Material.Marble, Enum.PartType.Cylinder) -- the step
	-- the Greek ring on the floor: blue key segments inside a gold rim (lit in turn)
	S.key, S.rim = {}, {}
	for i = 0, 35 do
		local a = i / 36 * math.pi * 2
		local seg = part(folder, V3(1.15, 0.05, 0.22), CF(o + V3(math.cos(a) * 8.2, 1.42, math.sin(a) * 8.2)) * A(0, -a + math.pi / 2, 0), C.Electric, Enum.Material.Neon, nil, { Transparency = 1 })
		local hook = part(folder, V3(0.22, 0.05, 0.5), CF(o + V3(math.cos(a + 0.05) * 8.45, 1.42, math.sin(a + 0.05) * 8.45)) * A(0, -a, 0), C.Electric, Enum.Material.Neon, nil, { Transparency = 1 })
		table.insert(S.key, { a, seg, hook })
	end
	for i = 0, 47 do
		local a = i / 48 * math.pi * 2
		table.insert(S.rim, part(folder, V3(1.3, 0.06, 0.18), CF(o + V3(math.cos(a) * 9.6, 1.43, math.sin(a) * 9.6)) * A(0, -a + math.pi / 2, 0), C.Gold, Enum.Material.Neon, nil, { Transparency = 1 }))
	end
	-- cracks that glow out from the landing point (hidden until the impact)
	S.cracks = {}
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2 + rand(-0.2, 0.2)
		local p, dir = V3(0, 0, 0), a
		for k = 1, 4 do
			dir += rand(-0.4, 0.4)
			local q = p + V3(math.cos(dir), 0, math.sin(dir)) * rand(1.2, 1.9)
			if q.Magnitude > 7.5 then break end
			local seg = part(folder, V3(0.12, 0.05, (q - p).Magnitude + 0.05), CF(o + (p + q) / 2 + V3(0, 1.43, 0), o + q + V3(0, 1.43, 0)), C.Electric, Enum.Material.Neon, nil, { Transparency = 1 })
			table.insert(S.cracks, { part = seg, at = (k - 1) * 0.06 })
			p = q
		end
	end
	-- pebbles that shake and float
	S.pebbles = {}
	for i = 1, math.floor(14 * detail + 0.5) do
		local a, r, s = rand(0, math.pi * 2), rand(1.5, 6.5), rand(0.18, 0.4)
		local home = o + V3(math.cos(a) * r, 1.4 + s / 2, math.sin(a) * r)
		table.insert(S.pebbles, { part = part(folder, V3(s, s * 0.8, s), CF(home), C.Marble, Enum.Material.Marble, nil, { CastShadow = true }), home = home, lift = rand(0.6, 2), ph = rand(0, 6) })
	end
	-- broken Greek columns framing the far sides (nothing directly behind Zeus)
	for _, spec in ipairs({ { -24, 14, 14 }, { -30, -4, 10 }, { 24, 12, 16 }, { 31, -6, 9 } }) do
		local base = o + V3(spec[1], -1, spec[2])
		local h = spec[3]
		part(folder, V3(h, 3, 3), CF(base + V3(0, h / 2, 0)) * A(0, 0, math.pi / 2), C.Marble, Enum.Material.Marble, Enum.PartType.Cylinder, { CastShadow = true })
		part(folder, V3(4, 1, 4), CF(base + V3(0, 0.5, 0)), Color3.fromRGB(190, 190, 198), Enum.Material.Marble)
		part(folder, V3(3.6, 1, 3.6), CF(base + V3(0, h + 0.3, 0)) * A(rand(-0.2, 0.2), rand(0, 3), rand(-0.15, 0.15)), Color3.fromRGB(190, 190, 198), Enum.Material.Marble)
	end
	S.columnLight = new("PointLight", { Color = C.Electric, Brightness = 0, Range = 60, Shadows = false }, part(folder, V3(0.2, 0.2, 0.2), CF(o + V3(0, 30, 40)), C.White, nil, nil, { Transparency = 1 }))
	-- storm clouds: three spiralling layers round an opening above the platform, and a dark wall far round it
	S.clouds = {}
	S.opening = o + V3(0, 42, 4)
	local layers = detail < 1 and 2 or 3
	for L = 1, layers do
		local n = math.floor((14 + L * 4) * detail + 0.5)
		for i = 1, n do
			local a = i / n * math.pi * 2 + rand(-0.1, 0.1)
			local r = 12 + L * 9 + rand(-3, 3)
			local s = rand(12, 20) + L * 2
			local c = part(folder, V3(s * 1.6, s * 0.55, s), CF(), C.Storm:Lerp(C.Midnight, rand(0.3, 0.7)), Enum.Material.SmoothPlastic, Enum.PartType.Ball,
				{ Transparency = 0.15 + rand(0, 0.2) })
			local light = (i % 5 == 0) and new("PointLight", { Color = C.Electric, Brightness = 0, Range = s * 2, Shadows = false }, c) or nil
			table.insert(S.clouds, { part = c, a = a, r = r, y = 40 + L * 4 + rand(-2, 2), spin = 0.08 / L, light = light, tilt = rand(-0.2, 0.2) })
		end
	end
	for i = 1, math.floor(18 * detail + 0.5) do
		local a = i / math.floor(18 * detail + 0.5) * math.pi * 2
		part(folder, V3(70, 30, 40), CF(o + V3(math.cos(a) * 110, rand(5, 30), math.sin(a) * 110)) * A(0, -a, 0), C.Midnight:Lerp(C.Storm, rand(0, 0.4)), Enum.Material.SmoothPlastic, Enum.PartType.Ball, { Transparency = 0.1 })
	end
	-- the gold shaft of light through the opening
	S.shaft = part(folder, V3(40, 6, 6), CF(o + V3(0, 22, 2)) * A(0, 0, math.pi / 2), C.Gold, Enum.Material.Neon, Enum.PartType.Cylinder, { Transparency = 1 })
	S.shaftLight = new("SpotLight", { Color = C.Gold, Brightness = 0, Range = 60, Angle = 20, Face = Enum.NormalId.Bottom, Shadows = true },
		part(folder, V3(0.2, 0.2, 0.2), CF(o + V3(0, 38, 2)), C.Gold, nil, nil, { Transparency = 1 }))
	-- the impact shockwave and dust
	S.shock = part(folder, V3(0.1, 2, 2), CF(o + V3(0, 1.5, 0)) * A(0, 0, math.pi / 2), C.Electric, Enum.Material.Neon, Enum.PartType.Cylinder, { Transparency = 1 })
	local centre = part(folder, V3(0.2, 0.2, 0.2), CF(o + V3(0, 1.6, 0)), C.White, nil, nil, { Transparency = 1 })
	S.dust = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 0, Color = ColorSequence.new(Color3.fromRGB(200, 205, 215), Color3.fromRGB(120, 130, 150)),
		Size = NumberSequence.new({ kp(0, 1.5), kp(1, 5) }), Transparency = NumberSequence.new({ kp(0, 0.4), kp(0.6, 0.7), kp(1, 1) }), Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(14, 22), SpreadAngle = Vector2.new(5, 180), Drag = 4, LightInfluence = 0.5, EmissionDirection = Enum.NormalId.Right,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-50, 50) }, new("Attachment", { CFrame = A(0, 0, math.pi / 2) }, centre))
	S.mist = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 0, Color = ColorSequence.new(C.Storm, C.Midnight),
		Size = NumberSequence.new({ kp(0, 3), kp(1, 6) }), Transparency = NumberSequence.new({ kp(0, 1), kp(0.3, 0.75), kp(1, 1) }), Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(1, 2), SpreadAngle = Vector2.new(180, 10), LightInfluence = 0.6, Shape = Enum.ParticleEmitterShape.Cylinder,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface }, part(folder, V3(1, 0.5, 18), CF(o + V3(0, 1.8, 0)) * A(0, 0, math.pi / 2), C.White, nil, Enum.PartType.Cylinder, { Transparency = 1 }))
	S.fragments = {}
	for i = 1, math.floor(10 * detail + 0.5) do
		local s = rand(0.4, 0.9)
		table.insert(S.fragments, { part = part(folder, V3(s, s * 0.7, s * 1.2), CF(o + V3(0, -30, 0)), C.Marble, Enum.Material.Marble), a = rand(0, math.pi * 2), r = rand(1.5, 4), up = rand(4, 8), spin = V3(rand(-4, 4), rand(-4, 4), rand(-4, 4)) })
	end
	return S
end

---------------------------------------------------------------- play
function M.Cancel() cancelRequested = true end

function M.Play(character)
	-- a simple entry point: plays for the local player's character (the presentation rig is a copy of it)
	local Heights = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("Heights"))
	return M.play(Heights.ByName.Zeus, lastHelpers or {}, character)
end

function M.play(h, X, character)
	if playing then return true end
	X = X or {}
	lastHelpers = X
	local player = Players.LocalPlayer
	local char = character or player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not (hrp and hum and camera) then return false end
	playing, cancelRequested = true, false
	local C = CONFIG.Colors
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local detail = mobile and CONFIG.MobileScale or 1
	local reducedMotion = CONFIG.ReducedMotion or player:GetAttribute("ReducedMotion") == true
	local reducedFlash = CONFIG.ReducedFlash or reducedMotion
	local stretch = CONFIG.Duration / 12
	local B = {}
	for k, v in pairs(CONFIG.Beats) do B[k] = v * stretch end
	local DUR = CONFIG.Duration
	local Ring = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("ZeusRing"))

	---------------- saved state (all put back in cleanup)
	local pg = player:WaitForChild("PlayerGui")
	local hiddenGuis = {}
	for _, g in ipairs(pg:GetChildren()) do if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "ZeusReveal" then g.Enabled = false; table.insert(hiddenGuis, g) end end
	local light = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
		ExposureCompensation = Lighting.ExposureCompensation, GlobalShadows = Lighting.GlobalShadows, FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart, FogColor = Lighting.FogColor }
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoWas = atmo and { Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare, Color = atmo.Color, Decay = atmo.Decay, Offset = atmo.Offset }
	local effectsOff = {}
	for _, e in ipairs(Lighting:GetChildren()) do if (e:IsA("PostEffect") or e:IsA("Sky") and false) and e.Enabled then e.Enabled = false; table.insert(effectsOff, e) end end
	local camWas = { CF = camera.CFrame, Focus = camera.Focus, Fov = camera.FieldOfView, Subject = camera.CameraSubject }
	local anchoredWas = hrp.Anchored
	hrp.Anchored = true -- (your real character is held still where it stands - it's never moved)
	local ducked = {}
	for _, s in ipairs(game:GetDescendants()) do
		local ok, isLoop = pcall(function() return s:IsA("Sound") and s.Playing and (s.Looped or s.Parent == SoundService) end)
		if ok and isLoop then ducked[s] = s.Volume; s.Volume = s.Volume * 0.08 end
	end
	local sounds = {}
	local function snd(key, vol, pitch, looped)
		local id = CONFIG.Sounds[key]
		if not id then return nil end
		local s = new("Sound", { SoundId = "rbxassetid://" .. id, Volume = (vol or 0.6) * CONFIG.Volume, PlaybackSpeed = pitch or 1, Looped = looped or false }, SoundService)
		s:Play()
		table.insert(sounds, s)
		return s
	end

	---------------- the screen
	local gui = new("ScreenGui", { Name = "ZeusReveal", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 470, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 30 }, gui)
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.White, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 }, gui)
	for _, rot in ipairs({ 0, 90 }) do -- a soft vignette
		local v = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 5 }, gui)
		new("UIGradient", { Rotation = rot, Transparency = NumberSequence.new({ kp(0, 0.35), kp(0.2, 1), kp(0.8, 1), kp(1, 0.35) }) }, v)
	end
	local titleBox = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.95), Size = UDim2.fromScale(0.62, 0.2), BackgroundTransparency = 1, ZIndex = 12 }, gui)
	local titleScale = new("UIScale", { Scale = 0.92 }, titleBox)
	local title = new("TextLabel", { Size = UDim2.fromScale(1, 0.68), BackgroundTransparency = 1, Text = CONFIG.Title, TextScaled = true, TextColor3 = Color3.new(1, 1, 1),
		TextTransparency = 1, FontFace = Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.Bold), ZIndex = 12 }, titleBox)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 214)), ColorSequenceKeypoint.new(0.55, C.Gold), ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 120, 40)) }) }, title)
	local titleStroke = new("UIStroke", { Color = Color3.fromRGB(40, 26, 8), Thickness = 2.5, Transparency = 1 }, title)
	local sweep = new("Frame", { Size = UDim2.fromScale(1, 0.68), BackgroundTransparency = 1, ZIndex = 13, ClipsDescendants = true }, titleBox)
	local sweepBar = new("Frame", { Size = UDim2.fromScale(0.12, 1.4), Position = UDim2.fromScale(-0.3, -0.2), Rotation = 18, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 13 }, sweep)
	new("UIGradient", { Transparency = NumberSequence.new({ kp(0, 1), kp(0.5, 0.35), kp(1, 1) }) }, sweepBar)
	local sub = new("TextLabel", { Position = UDim2.fromScale(0, 0.72), Size = UDim2.fromScale(1, 0.24), BackgroundTransparency = 1, Text = CONFIG.Subtitle, TextScaled = true,
		TextColor3 = C.Ivory, TextTransparency = 1, FontFace = Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.SemiBold), ZIndex = 12 }, titleBox)
	local subStroke = new("UIStroke", { Color = Color3.fromRGB(20, 20, 30), Thickness = 1.5, Transparency = 1 }, sub)
	local skip = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -14), Size = UDim2.fromOffset(112, 40), Text = "SKIP  \u{25B6}\u{25B6}",
		TextSize = 18, FontFace = Font.fromEnum(Enum.Font.GothamBold), TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = Color3.fromRGB(16, 20, 34), BackgroundTransparency = 0.2, ZIndex = 25 }, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, skip)

	---------------- the stage, the rig and the effects (built under the black)
	local folder = new("Folder", { Name = "ZeusRevealStage" }, workspace)
	local plain = X.STAGE_ORIGIN or V3(4000, 200, 4000)
	local o = plain + V3(900, 0, 0)
	local S = buildStage(folder, o, C, detail)
	boltHolder = part(folder, V3(0.1, 0.1, 0.1), CF(o), C.White, nil, nil, { Transparency = 1 })
	local F = makeFigure(char, folder)
	if not F then
		folder:Destroy(); gui:Destroy(); playing = false
		for _, g in ipairs(hiddenGuis) do g.Enabled = true end
		hrp.Anchored = anchoredWas
		return false
	end
	dress(F, C, reducedMotion and 0.4 or 1)
	local H = F.H
	local facing = CFrame.lookAt(V3(), V3(0, 0, -1)) -- Zeus faces -Z: the camera works on that side
	local standRootY = S.top + F.lowestAt(CF(o) * facing, POSE.Standing)
	local function rootAt(y) return CF(o.X, y, o.Z) * facing end
	local hl = new("Highlight", { FillColor = Color3.new(0, 0, 0), FillTransparency = 0.05, OutlineColor = C.Gold, OutlineTransparency = 0.6, DepthMode = Enum.HighlightDepthMode.Occluded }, F.model)
	-- warm rim light from behind and above, and a cold key from the front
	local rim = new("SpotLight", { Color = C.Gold, Brightness = 0, Range = 24, Angle = 60, Face = Enum.NormalId.Front, Shadows = false },
		part(folder, V3(0.2, 0.2, 0.2), CFrame.lookAt(o + V3(0, 9, 7), o + V3(0, 3, 0)), C.Gold, nil, nil, { Transparency = 1 }))
	local key = new("SpotLight", { Color = Color3.fromRGB(180, 220, 255), Brightness = 0, Range = 30, Angle = 55, Face = Enum.NormalId.Front, Shadows = true },
		part(folder, V3(0.2, 0.2, 0.2), CFrame.lookAt(o + V3(4, 8, -12), o + V3(0, 3, 0)), C.White, nil, nil, { Transparency = 1 }))
	local eyeLight = F.eyeGlow and new("PointLight", { Color = C.Electric, Brightness = 0, Range = 2.5, Shadows = false }, F.eyeGlow) or nil
	-- the great golden ring behind his upper body
	local ringSize = H * 1.55
	local ringPart = part(folder, V3(ringSize, ringSize, 0.05), CF(), C.Gold, nil, nil, { Transparency = 1 })
	local rings = {}
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = new("SurfaceGui", { Face = face, LightInfluence = 0, Brightness = 2.4, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(700, 700) }, ringPart)
		local r = Ring.build(sg, { px = 700, marksOn = false })
		r.group.GroupTransparency = 1
		local sc = new("UIScale", { Scale = 0.7 }, r.group)
		table.insert(rings, { r = r, scale = sc })
	end
	-- sparks round his arms, mist round his feet
	local armSparks = {}
	for _, n in ipairs({ "LeftLowerArm", "RightLowerArm" }) do
		local p = F.model:FindFirstChild(n)
		if p then
			table.insert(armSparks, new("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 0, Color = ColorSequence.new(C.White, C.Electric),
				Size = NumberSequence.new({ kp(0, 0.15), kp(1, 0) }), Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180),
				LightEmission = 1, LightInfluence = 0, LockedToPart = true }, p))
		end
	end
	-- the thunderbolt (the Blender model if it's there), hidden until he grips it
	local boltModel
	local boltRels = {}
	local src = ReplicatedStorage:FindFirstChild(CONFIG.BoltModel)
	local rightHand = F.model:FindFirstChild("RightHand")
	if src and src:IsA("Model") and src.PrimaryPart and rightHand then
		boltModel = src:Clone()
		boltModel:ScaleTo(boltModel:GetScale() * (H * 0.55 / 10))
		for _, p in ipairs(boltModel:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.LocalTransparencyModifier = 1 end end
		boltModel.Parent = folder
		for _, p in ipairs(boltModel:GetDescendants()) do
			if p:IsA("BasePart") and p ~= boltModel.PrimaryPart then table.insert(boltRels, { part = p, rel = boltModel.PrimaryPart.CFrame:ToObjectSpace(p.CFrame) }) end
		end
		new("PointLight", { Color = C.Electric, Brightness = 0, Range = 8, Shadows = false, Name = "BoltGlow" }, boltModel.PrimaryPart)
	end
	local boltShown = 0
	-- forming lightning above the palm
	local forge = { point = part(folder, V3(0.1, 0.1, 0.1), CF(), C.White, Enum.Material.Neon, Enum.PartType.Ball, { Transparency = 1 }) }
	forge.glow = new("PointLight", { Color = C.Electric, Brightness = 0, Range = 6, Shadows = false }, forge.point)

	-- the grade
	Lighting.ClockTime = 0; Lighting.Brightness = 0; Lighting.GlobalShadows = true; Lighting.ExposureCompensation = 0.2
	Lighting.Ambient = Color3.fromRGB(40, 50, 78); Lighting.OutdoorAmbient = Color3.fromRGB(26, 34, 58)
	Lighting.FogStart = 60; Lighting.FogEnd = 220; Lighting.FogColor = C.Midnight
	if atmo then atmo.Density = 0; atmo.Haze = 0; atmo.Glare = 0 end
	local grade = new("ColorCorrectionEffect", { Name = "ZeusGrade", Contrast = 0.12, Saturation = -0.05, TintColor = Color3.fromRGB(220, 230, 255) }, Lighting)
	local bloom = new("BloomEffect", { Name = "ZeusBloom", Intensity = 0.35, Size = 22, Threshold = 1.7 }, Lighting) -- (kept low: Zeus, the ring and the bolt stay readable)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 60

	---------------- the camera shots
	local function look(from, at) return CFrame.lookAt(from, at) end
	local up = H -- body height, for framing
	local center = o + V3(0, 1.4, 0)
	local SHOTS = {
		storm = function(u) return look(o + V3(-12, 6, -30), o + V3(10, 34, 20)) * CF(0, 0, -u * 1.5) end,
		heavens = function(u) return look(o + V3(0, 6, -10), S.opening) * A(0, 0, u * 0.25) * CF(0, 0, -u * 3) end,
		sign = function(u) return look(o + V3(lerp(-7, -2.5, u), 2.1, lerp(-9, -4.5, u)), center + V3(0, 0.3, 0)) end,
		suspend = function(u) return look(o + V3(0, 2, -40 - u * 1.5), o + V3(0, 18, 0)) end,
		impact = function(u) return look(o + V3(2, 3.2, -15), o + V3(0, 3, 0)) end,
		rise = function(u) -- close to his feet, tilting up
			local tilt = smooth(u)
			return look(o + V3(1.2, 2.0 + tilt * 0.6, -4.8), o + V3(0, S.top - o.Y + lerp(0.6, up * 0.85, tilt), 0))
		end,
		forge = function(u) -- three-quarter medium shot on his right
			return look(o + V3(-5.5 + u * 0.4, S.top - o.Y + up * 0.7, -6.5), o + V3(-0.8, S.top - o.Y + up * 0.72, -0.5))
		end,
		authority = function(u) -- orbit about 35 degrees while pulling back
			local ang = math.rad(-35 + 35 * smooth(u))
			local r = lerp(9, 13, smooth(u))
			return look(o + V3(math.sin(ang) * r, S.top - o.Y + up * 0.5, -math.cos(ang) * r), o + V3(0, S.top - o.Y + up * 0.75, 0))
		end,
		title = function(u) -- low, front-facing hero shot (the whole ring round his head and shoulders)
			return look(o + V3(0, S.top - o.Y + up * 0.25, -14 + u * 0.4), o + V3(0, S.top - o.Y + up * 0.95, 0))
		end,
	}

	---------------- run
	local finished = false
	local function stop() finished = true end
	local skipConn = skip.Activated:Connect(stop)
	ContextActionService:BindActionAtPriority("ZeusRevealSkip", function(_, state)
		if state == Enum.UserInputState.Begin then stop() end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX)
	local diedConn = hum.Died:Connect(stop)
	local charConn = player.CharacterRemoving:Connect(stop)
	local fired = {}
	local function once(k) if fired[k] then return false end; fired[k] = true; return true end
	local function doFlash(strength, dur)
		local peak = reducedFlash and math.max(0.75, 1 - strength * 0.35) or (1 - strength)
		flash.BackgroundTransparency = peak
		TweenService:Create(flash, TweenInfo.new(dur or 0.25, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
	end
	local function cloudFlash(strength)
		for _, c in ipairs(S.clouds) do
			if c.light then
				c.light.Brightness = 6 * strength * CONFIG.Intensity
				TweenService:Create(c.light, TweenInfo.new(0.35), { Brightness = 0 }):Play()
			end
		end
	end
	local shakeT, shakeK = -10, 0
	local wind = snd("Wind", 0.0, 1, true)
	local hum2 -- the electrical hum
	local t0 = os.clock()
	local parts, cfs = {}, {}
	while not finished and not cancelRequested do
		RunService.RenderStepped:Wait()
		local t = os.clock() - t0
		if t >= DUR then break end
		table.clear(parts); table.clear(cfs)

		---- clouds spiral slowly round the opening
		for _, c in ipairs(S.clouds) do
			c.a += c.spin * (1 / 60)
			table.insert(parts, c.part)
			table.insert(cfs, CF(S.opening.X + math.cos(c.a) * c.r, o.Y + c.y, S.opening.Z + math.sin(c.a) * c.r) * A(c.tilt, -c.a, 0))
		end

		---- 0.0 - 1.2  THE STORM APPROACHES
		local cam
		if t < B.Heavens then
			local u = t / (B.Heavens - B.Storm)
			cam = SHOTS.storm(u)
			black.BackgroundTransparency = 0.12 + 0.1 * smooth(u) -- near black, faint clouds at the edges
			if once("roll") then snd("ThunderRoll", 0.5, 0.9); if wind then TweenService:Create(wind, TweenInfo.new(1.2), { Volume = 0.25 * CONFIG.Volume }):Play() end end
			if t > 0.55 and once("flicker") then cloudFlash(0.7); black.BackgroundTransparency = 0.45; TweenService:Create(black, TweenInfo.new(0.3), { BackgroundTransparency = 0.2 }):Play() end
		---- 1.2 - 2.5  THE HEAVENS OPEN
		elseif t < B.Sign then
			local u = (t - B.Heavens) / (B.Sign - B.Heavens)
			cam = SHOTS.heavens(u)
			if once("open") then TweenService:Create(black, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play(); hum2 = snd("Hum", 0.05, 0.8, true) end
			for i, at in ipairs({ 0.18, 0.5, 0.78 }) do
				if u > at and once("h" .. i) then
					cloudFlash(0.6 + i * 0.15)
					local a = rand(0, math.pi * 2)
					local p0 = S.opening + V3(math.cos(a) * 14, rand(-1, 2), math.sin(a) * 14)
					strike(p0, p0 + V3(math.cos(a + 1.2) * 16, rand(-3, 1), math.sin(a + 1.2) * 16), 0.35, math.floor(2 * detail + 0.5), 0.18, C, 7) -- veins across the ceiling
					doFlash(0.15, 0.2)
					snd("ThunderRoll", 0.25 + 0.1 * i, rand(0.9, 1.1))
				end
			end
			local sh = smooth((u - 0.5) / 0.5)
			S.shaft.Transparency = 1 - 0.55 * sh * 0.5
			S.shaft.Size = V3(40, 2 + 4 * sh, 2 + 4 * sh)
			S.shaftLight.Brightness = 3 * sh
			if wind then wind.Volume = (0.25 + 0.35 * u) * CONFIG.Volume end
			if hum2 then hum2.Volume = (0.05 + 0.3 * u) * CONFIG.Volume; hum2.PlaybackSpeed = 0.8 + 0.3 * u end
		---- 2.5 - 3.6  THE FIRST SIGN
		elseif t < B.Suspend then
			local u = (t - B.Sign) / (B.Suspend - B.Sign)
			cam = SHOTS.sign(u)
			for i, pb in ipairs(S.pebbles) do
				local float = smooth((u - 0.25) / 0.6) * pb.lift
				local j = 0.04 * (1 - smooth((u - 0.4) / 0.4))
				table.insert(parts, pb.part)
				table.insert(cfs, CF(pb.home + V3(rand(-j, j), float + math.sin(t * 3 + pb.ph) * 0.05, rand(-j, j))) * A(t * 0.7 + pb.ph, t * 0.4, 0))
			end
			if math.random() < 0.25 * detail and #S.pebbles > 1 then -- tiny arcs between nearby fragments
				local a, b = S.pebbles[math.random(#S.pebbles)], S.pebbles[math.random(#S.pebbles)]
				if a ~= b then strike(a.part.Position, b.part.Position, 0.05, 0, 0.08, C, 4) end
			end
			-- the Greek ring lights up round its circumference: blue key, gold rim
			local lit = smooth(u / 0.9)
			for i, k in ipairs(S.key) do
				local on = clamp01((lit - (i - 1) / #S.key) * #S.key / 3)
				k[2].Transparency = 1 - 0.85 * on; k[3].Transparency = 1 - 0.85 * on
			end
			for i, r in ipairs(S.rim) do r.Transparency = 1 - 0.8 * clamp01((lit - (i - 1) / #S.rim) * #S.rim / 4) end
			if hum2 then hum2.Volume = 0.35 * CONFIG.Volume end
		---- 3.6 - 4.4  SUSPENSION
		elseif t < B.Impact then
			local u = (t - B.Suspend) / (B.Impact - B.Suspend)
			cam = SHOTS.suspend(u)
			S.shaft.Transparency = 0.72; S.shaftLight.Brightness = 4
			if t > B.Impact - 0.2 * stretch and once("hush") then -- the silence before the strike
				if wind then TweenService:Create(wind, TweenInfo.new(0.12), { Volume = 0.02 }):Play() end
				if hum2 then TweenService:Create(hum2, TweenInfo.new(0.12), { Volume = 0 }):Play() end
			end
		---- 4.4 - 5.1  DIVINE IMPACT
		elseif t < B.Rise then
			cam = SHOTS.impact((t - B.Impact) / (B.Rise - B.Impact))
			if once("impact") then
				local landing = o + V3(0, 1.4, 0)
				strike(S.opening, landing + V3(0, H, 0), 0.9 * CONFIG.Intensity, math.floor(4 * detail + 0.5), 0.35, C, 12) -- the great bolt
				strike(landing + V3(0, H, 0), landing, 0.6, 2, 0.3, C, 5)
				doFlash(0.9, 0.22)
				snd("Crack", 0.9, 1); task.delay(0.12, function() if playing then snd("Thunder", 0.9, 0.9) end end)
				S.shock.Transparency = 0.1; S.shock.Size = V3(0.1, 2, 2)
				TweenService:Create(S.shock, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Size = V3(0.1, 34, 34), Transparency = 1 }):Play()
				S.dust:Emit(math.floor(36 * detail * CONFIG.Intensity + 0.5))
				S.mist.Rate = 3 * detail
				shakeT, shakeK = t, 1
				for _, fr in ipairs(S.fragments) do fr.t0 = t end
				for _, k in ipairs(S.key) do k[2].Transparency = 0.05; k[3].Transparency = 0.05 end
			end
			for _, c in ipairs(S.cracks) do c.part.Transparency = 1 - 0.9 * clamp01((t - B.Impact - c.at) / 0.15) end
			S.shaft.Transparency = lerp(0.6, 0.9, clamp01((t - B.Impact) / 0.5))
		---- 5.1 - 6.5  THE KING RISES
		elseif t < B.Forge then
			cam = SHOTS.rise((t - B.Rise) / (B.Forge - B.Rise))
		---- 6.5 - 8.0  FORGING THE THUNDERBOLT
		elseif t < B.Authority then
			cam = SHOTS.forge((t - B.Forge) / (B.Authority - B.Forge))
		---- 8.0 - 9.5  OLYMPIAN AUTHORITY
		elseif t < B.Title then
			cam = SHOTS.authority((t - B.Authority) / (B.Title - B.Authority))
		---- 9.5 - 12  TITLE and RETURN
		else
			cam = SHOTS.title(clamp01((t - B.Title) / (DUR - B.Title)))
		end

		---- Zeus himself: suspended, the drop and landing, rising, the offer, the command
		local pose, rootCF
		local landT = B.Impact + 0.18 * stretch
		if t < B.Impact then
			pose = POSE.Suspended
			rootCF = rootAt(standRootY + 9 + math.sin(t * 2) * 0.15)
		elseif t < landT then
			local u = (t - B.Impact) / (landT - B.Impact)
			pose = poseLerp(POSE.Suspended, POSE.Landed, u)
			rootCF = rootAt(lerp(standRootY + 9, S.top + F.lowestAt(CF(o) * facing, POSE.Landed), u * u))
		elseif t < B.Rise + 0.4 * stretch then
			pose = POSE.Landed
			rootCF = rootAt(S.top + F.lowestAt(CF(o) * facing, POSE.Landed))
		elseif t < B.Forge then
			local u = smooth((t - B.Rise - 0.4 * stretch) / (B.Forge - B.Rise - 0.6 * stretch))
			pose = poseLerp(POSE.Landed, POSE.Standing, u)
			rootCF = rootAt(lerp(S.top + F.lowestAt(CF(o) * facing, POSE.Landed), standRootY, u))
		elseif t < B.Authority + 0.4 * stretch then
			pose = poseLerp(POSE.Standing, POSE.Offer, smooth((t - B.Forge) / (0.5 * stretch)))
			if t > B.Authority - 0.3 * stretch then pose = poseLerp(POSE.Offer, POSE.Command, smooth((t - (B.Authority - 0.3 * stretch)) / (0.7 * stretch))) end
			rootCF = rootAt(standRootY)
		else
			pose = poseLerp(POSE.Offer, POSE.Command, smooth((t - (B.Authority - 0.3 * stretch)) / (0.7 * stretch)))
			pose.Waist = (pose.Waist or CFrame.identity) * A(math.sin(t * 1.6) * 0.015, 0, 0)
			rootCF = rootAt(standRootY)
		end
		local cf = F.pose(rootCF, pose, t)

		---- silhouette lifts and the light comes up as he rises
		local rev = smooth((t - B.Rise) / (1.0 * stretch))
		hl.FillTransparency = 0.05 + 0.95 * rev
		hl.OutlineTransparency = 0.6 + 0.4 * rev
		rim.Brightness = (t < B.Impact and 0.6 or 2.5) * (t >= B.Impact and 1 or 0.5)
		key.Brightness = 1.6 * rev
		-- electricity climbs from the platform into the wrist guards
		if t > B.Rise and t < B.Rise + 1.1 * stretch and math.random() < 0.35 then
			for _, n in ipairs({ "LeftLowerArmGuard", "RightLowerArmGuard" }) do
				local g = F[n]
				if g then strike(o + V3(rand(-2, 2), 1.45, rand(-2, 2)), g.Position, 0.06, 0, 0.07, C, 5) end
			end
		end
		for _, e in ipairs(armSparks) do e.Rate = (t > B.Rise and 6 or 0) * detail end
		-- his eyes ignite
		if eyeLight then eyeLight.Brightness = 3 * smooth((t - (B.Rise + 0.9 * stretch)) / (0.35 * stretch)) end
		-- fragments thrown up by the impact hang briefly, then settle away
		for _, fr in ipairs(S.fragments) do
			if fr.t0 then
				local k = t - fr.t0
				local y = fr.up * math.min(1, k * 3) - math.max(0, k - 0.9) ^ 2 * 9
				local pos = o + V3(math.cos(fr.a) * (fr.r + k * 2), 1.6 + math.max(-1, y), math.sin(fr.a) * (fr.r + k * 2))
				table.insert(parts, fr.part); table.insert(cfs, CF(pos) * A(fr.spin.X * k, fr.spin.Y * k, fr.spin.Z * k))
				fr.part.Transparency = clamp01((k - 1.2) / 0.5)
			end
		end

		---- forging the thunderbolt above his palm
		local hand = cf[rightHand]
		local palm = hand and (hand * CF(0, -0.55, -0.2)).Position or o
		if t >= B.Forge + 0.3 * stretch and t < B.Authority - 0.2 * stretch then
			local u = (t - (B.Forge + 0.3 * stretch)) / (B.Authority - B.Forge - 0.5 * stretch)
			local above = palm + V3(0, 0.6, 0)
			forge.point.CFrame = CF(above)
			if u < 0.25 then -- 1. a bright point
				forge.point.Transparency = 0; forge.point.Size = V3(1, 1, 1) * lerp(0.05, 0.35, u / 0.25)
				if math.random() < 0.4 then strike(above + V3(rand(-1.5, 1.5), rand(0, 1.5), rand(-1.5, 1.5)), above, 0.04, 0, 0.06, C, 4) end -- branches converge
			elseif u < 0.55 then -- 2. the jagged core grows
				if once("core") then strike(above - V3(0, 1.0, 0), above + V3(0, 1.3, 0), 0.14, 0, 0.5 * stretch, C, 6) end
			elseif u < 0.8 then -- 3. branches split off
				if once("branches") then strike(above + V3(0, 0.6, 0), above + V3(0.7, 1.3, 0), 0.07, 0, 0.35 * stretch, C, 3); strike(above, above + V3(-0.6, -0.4, 0), 0.07, 0, 0.35 * stretch, C, 3) end
			else -- 4. a soft glow stabilises
				forge.glow.Brightness = 3 * smooth((u - 0.8) / 0.2)
			end
		elseif t >= B.Authority - 0.2 * stretch and once("grip") then
			forge.point.Transparency = 1; forge.glow.Brightness = 0
			boltShown = 1
			snd("Snap", 0.8, 1.1)
			doFlash(0.12, 0.15)
		end
		if boltModel then
			local show = boltShown
			for _, p in ipairs(boltModel:GetDescendants()) do if p:IsA("BasePart") and p.Transparency < 1 then p.LocalTransparencyModifier = 1 - show end end
			if hand then
				local bcf = hand * CF(0, -0.45, -0.1) * A(math.rad(-15), 0, math.rad(10))
				table.insert(parts, boltModel.PrimaryPart); table.insert(cfs, bcf)
				for _, r in ipairs(boltRels) do table.insert(parts, r.part); table.insert(cfs, bcf * r.rel) end
			end
			local g = boltModel.PrimaryPart:FindFirstChild("BoltGlow")
			if g then g.Brightness = 1.5 * show end
		end
		---- the golden ring assembles behind his upper body, marks light clockwise, arcs crawl round it
		local ut = F.model:FindFirstChild("UpperTorso")
		if ut and cf[ut] then
			table.insert(parts, ringPart); table.insert(cfs, CF((cf[ut] * CF(0, up * 0.12, 1.6)).Position) * facing)
		end
		local asm = smooth((t - B.Authority) / (0.7 * stretch))
		for _, R in ipairs(rings) do
			R.r.group.GroupTransparency = 1 - asm
			R.scale.Scale = 0.7 + 0.3 * asm
			for i = 1, 12 do R.r.setMark(i, smooth((t - B.Authority - 0.25 * stretch - (i - 1) * 0.06 * stretch) / (0.12 * stretch))) end
		end
		if t > B.Authority + 0.5 * stretch and t < DUR - 0.8 and math.random() < 0.12 * detail * CONFIG.Intensity then
			local i = math.random(1, 12)
			local a1, a2 = -math.pi / 2 + (i - 1) / 12 * math.pi * 2, -math.pi / 2 + i / 12 * math.pi * 2
			local rr = ringSize * 0.45
			local rc = ringPart.CFrame
			strike(rc * V3(math.cos(a1) * rr, -math.sin(a1) * rr, -0.1), rc * V3(math.cos(a2) * rr, -math.sin(a2) * rr, -0.1), 0.05, 0, 0.09, C, 4)
		end
		if t > B.Authority + 0.6 * stretch and once("distant") then -- a distant strike outlines the columns
			strike(o + V3(28, 45, 30), o + V3(30, 0, 34), 0.5, 2, 0.2, C, 9)
			S.columnLight.Brightness = 6; TweenService:Create(S.columnLight, TweenInfo.new(0.4), { Brightness = 0 }):Play()
			snd("ThunderRoll", 0.35, 1.05)
		end

		---- title
		local ti = smooth((t - B.Title - 0.2) / (0.8 * stretch))
		local to = smooth((t - B.Return) / (0.5 * stretch))
		title.TextTransparency = 1 - ti + to; titleStroke.Transparency = 1 - ti * 0.8 + to
		sub.TextTransparency = 1 - smooth((t - B.Title - 0.5) / (0.8 * stretch)) + to; subStroke.Transparency = sub.TextTransparency
		titleScale.Scale = 0.92 + 0.08 * ti
		if t > B.Title and once("music") then snd("Music", 0.7, 1); if X.sfx then X.sfx("fanfare", 0.3, 0.9) end end
		if t > B.Title + 1.0 * stretch and once("sweep") then
			sweepBar.BackgroundTransparency = 0
			TweenService:Create(sweepBar, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(1.2, -0.2) }):Play()
		end

		---- RETURN: calm the storm and fade
		if t >= B.Return then
			local u = (t - B.Return) / (DUR - B.Return)
			if wind then wind.Volume = 0.3 * (1 - u) * CONFIG.Volume end
			S.mist.Rate = 3 * detail * (1 - u)
			black.BackgroundTransparency = 1 - smooth((u - 0.45) / 0.55)
		end

		---- camera shake (only the impact is strong), then place the camera
		local since = t - shakeT
		if not reducedMotion and since < 0.5 then
			local k = (1 - since / 0.5) ^ 3 * CONFIG.ShakeStuds * CONFIG.Intensity * shakeK
			cam = cam * CF(rand(-k, k), rand(-k, k), 0) * A(rand(-k, k) * 0.04, rand(-k, k) * 0.04, 0)
		end
		camera.CFrame = cam
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end

	---------------- cleanup (finish, SKIP, Cancel, death, respawn)
	skipConn:Disconnect(); diedConn:Disconnect(); charConn:Disconnect()
	pcall(function() ContextActionService:UnbindAction("ZeusRevealSkip") end)
	black.BackgroundTransparency = 0
	titleBox.Visible = false; skip.Visible = false
	for _, s in ipairs(sounds) do if s.Parent then TweenService:Create(s, TweenInfo.new(0.35), { Volume = 0 }):Play(); game:GetService("Debris"):AddItem(s, 0.4) end end
	folder:Destroy(); boltHolder = nil
	grade:Destroy(); bloom:Destroy()
	for k, v in pairs(light) do Lighting[k] = v end
	if atmo and atmoWas then for k, v in pairs(atmoWas) do atmo[k] = v end end
	for _, e in ipairs(effectsOff) do if e.Parent then e.Enabled = true end end
	for s, v in pairs(ducked) do if s.Parent then s.Volume = v end end
	camera.CFrame = camWas.CF; camera.Focus = camWas.Focus
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = camWas.Fov
	local nowChar = player.Character
	local nowHum = nowChar and nowChar:FindFirstChildOfClass("Humanoid")
	camera.CameraSubject = nowHum or camWas.Subject
	if hrp.Parent then hrp.Anchored = anchoredWas end
	for _, g in ipairs(hiddenGuis) do if g.Parent then g.Enabled = true end end
	local fade = TweenService:Create(black, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	fade:Play(); fade.Completed:Wait()
	gui:Destroy()
	playing, cancelRequested = false, false
	return true
end

return M
