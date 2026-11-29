-- The Zeus aura, drawn on every player's screen (so everyone sees everyone's aura).
-- ServerScriptService.ZeusAura gives the wearer an invisible "ZeusCore" at the chest (and a warm light) and tags
-- the aura model "ZeusAura". This script adds, round it:
--   Lightning : thin jagged golden bolts (Beams: a white-hot core inside a gold-to-amber glow) that arc off the
--               shoulders and waist, sometimes forking, with short gaps between bursts so each bolt reads
--   Ground    : a bright glow at the feet, sparks that scatter across the ground and fade quickly, and little
--               branching bolts crawling over the ground (on the real ground, found with a raycast)
--   Ring      : a thin golden ring that spreads outward on a slower beat
--   Surge     : every few seconds the electricity climbs from the feet to the shoulders, flares, and settles back
-- The bolts are thin and the body is never covered, so the avatar never turns into a solid yellow silhouette.
-- Every piece is local, anchored and non-collidable (moved with one BulkMoveTo per frame), so it never affects the
-- outfit or movement. One RenderStepped loop runs everything; an aura's pieces are destroyed the moment its model
-- goes (unequip, new height, death, respawn, leaving). No textures to supply: only Roblox's built-in sparks.
-- Settings: ReplicatedStorage.HeightRNG.ZeusConfig.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("ZeusConfig"))

local TAG = "ZeusAura"
local COL = CFG.Colors
local GS = CFG.GlowStrength
local TAU = math.pi * 2
local SPARKS = "rbxasset://textures/particles/fire_sparks_main.dds"
local MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local DENSITY = CFG.ParticleDensity * (MOBILE and CFG.MobileParticleScale or 1)
local SLOTS = MOBILE and CFG.Lightning.MobileSlots or CFG.Lightning.Slots

local fxRoot = Instance.new("Folder")
fxRoot.Name = "ZeusFX"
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
local function rand(a, b) return a + math.random() * (b - a) end
local function disc(parent, size, color, transp, z)
	local f = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size, size),
		BackgroundColor3 = color, BackgroundTransparency = transp, BorderSizePixel = 0, ZIndex = z or 1 }, parent)
	ui("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	return f
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundAt(pos, H, ignore, fallbackY)
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, H * 0.4, 0), Vector3.new(0, -H * 2.5, 0), rayParams)
	return hit and hit.Position.Y or fallbackY
end

---------------------------------------------------------------- bolts
-- A bolt is a chain of attachments on one part with two Beams per link: a thin white-hot core and a wider
-- gold-to-amber glow. It can fork once (a short branch off a middle kink). Bolts are reused, never rebuilt.
local function newBolt(part, segs, H, widthScale)
	local L = CFG.Lightning
	local b = { part = part, segs = segs, atts = {}, beams = {}, batts = {}, bbeams = {}, on = false }
	local function link(a0, a1, list)
		table.insert(list, ui("Beam", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(COL.Core), Width0 = H * L.CoreWidth * widthScale,
			Width1 = H * L.CoreWidth * widthScale, Transparency = NumberSequence.new(0), LightEmission = 1, LightInfluence = 0,
			Brightness = L.Brightness * GS, FaceCamera = true, Segments = 1, Enabled = false, ZOffset = 0.1 }, part))
		table.insert(list, ui("Beam", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(COL.Gold, COL.Amber), Width0 = H * L.GlowWidth * widthScale,
			Width1 = H * L.GlowWidth * widthScale, Transparency = NumberSequence.new(0.55), LightEmission = 1, LightInfluence = 0,
			Brightness = 1.5 * GS, FaceCamera = true, Segments = 1, Enabled = false }, part))
	end
	for i = 0, segs do b.atts[i] = ui("Attachment", {}, part) end
	for i = 0, segs - 1 do link(b.atts[i], b.atts[i + 1], b.beams) end
	for i = 0, 3 do b.batts[i] = ui("Attachment", {}, part) end
	for i = 0, 2 do link(b.batts[i], b.batts[i + 1], b.bbeams) end
	return b
end

-- a jagged path from p0 to p1: kinks pushed sideways at random, none at the two ends
local function jagged(p0, p1, n, jag, flat)
	local pts = {}
	for i = 0, n do
		local u = i / n
		local off = Vector3.zero
		if i > 0 and i < n then
			off = Vector3.new(rand(-1, 1), flat and 0 or rand(-1, 1), rand(-1, 1)) * jag * math.sin(math.pi * u) * 1.6
		end
		pts[i] = p0:Lerp(p1, u) + off
	end
	return pts
end

local function setBolt(b, pts, shown, branch)
	for i = 0, b.segs do b.atts[i].Position = pts[i] end
	for i, bm in ipairs(b.beams) do bm.Enabled = (math.floor((i - 1) / 2) < (shown or b.segs)) end
	local hasBranch = branch ~= nil
	if hasBranch then for i = 0, 3 do b.batts[i].Position = branch[i] end end
	for _, bm in ipairs(b.bbeams) do bm.Enabled = hasBranch end
	b.on = true
end

local function hideBolt(b)
	if not b.on then return end
	for _, bm in ipairs(b.beams) do bm.Enabled = false end
	for _, bm in ipairs(b.bbeams) do bm.Enabled = false end
	b.on = false
end

-- a fork off one of the middle kinks, turned away from the main bolt
local function makeBranch(pts, n, jag, flat)
	local k = math.random(2, math.max(2, n - 2))
	local dir = pts[k] - pts[k - 1]
	if dir.Magnitude < 1e-3 then return nil end
	local turn = CFrame.Angles(0, rand(0.5, 0.9) * (math.random() < 0.5 and -1 or 1), 0)
	local len = (pts[n] - pts[0]).Magnitude * rand(0.3, 0.45)
	local tip = pts[k] + turn:VectorToWorldSpace(dir.Unit) * len + (flat and Vector3.zero or Vector3.new(0, rand(-0.3, 0.3) * len, 0))
	return jagged(pts[k], tip, 3, jag * 0.7, flat)
end

-- an arc off the shoulders or waist: starts close to the body at the sides or back, reaches outward
local function arcPath(H)
	local L = CFG.Lightning
	local band = L.Bands[math.random(#L.Bands)] + rand(-0.04, 0.04)
	local a0 = (math.random() < 0.5 and 0 or math.pi) + rand(-1.1, 1.1) -- the sides (and a little round the back/front)
	local a1 = a0 + rand(0.35, 0.8) * (math.random() < 0.5 and -1 or 1)
	local y0 = band * H
	local y1 = y0 + rand(-0.14, 0.05) * H -- mostly level or dipping, never up across the face
	local p0 = Vector3.new(math.cos(a0) * L.InnerRadius * H, y0, math.sin(a0) * L.InnerRadius * H)
	local p1 = Vector3.new(math.cos(a1) * L.OuterRadius * H, y1, math.sin(a1) * L.OuterRadius * H)
	return p0, p1
end

---------------------------------------------------------------- build
local function build(st)
	local H = st.bodyH
	local L, G, R, S = CFG.Lightning, CFG.Ground, CFG.Ring, CFG.Surge
	-- the body frame (moves with the body) carries the arcs and the surge
	st.body = anchorPart("BodyFrame", Vector3.one * 0.2, folder("Lightning", st.folder))
	st.arcs = {}
	if L.Enabled then
		for k = 1, SLOTS do st.arcs[k] = newBolt(st.body, L.Segments, H, 1) end
	end
	st.surges = {}
	if S.Enabled then
		for k = 1, S.Bolts do st.surges[k] = newBolt(st.body, 9, H, 1.1) end
	end
	-- the ground frame (stays on the ground) carries the glow, ring, sparks and ground bolts
	local gf = folder("Ground", st.folder)
	local D = H * math.max(R.Diameter, G.GlowDiameter * 1.4)
	st.ground = anchorPart("GroundFrame", Vector3.new(D, 0.05, D), gf)
	local sg = ui("SurfaceGui", { Face = Enum.NormalId.Top, LightInfluence = 0, Brightness = G.GlowBrightness * GS,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(256, 256), MaxDistance = math.max(CFG.ViewDistance, H * 4),
		ResetOnSpawn = false, Enabled = G.Enabled }, st.ground)
	local g = H * G.GlowDiameter / D
	st.glowOuter = disc(sg, g * 1.4, COL.Amber, 0.84, 1)
	st.glowInner = disc(sg, g, COL.Ground, 0.6, 2)
	st.glowCore = disc(sg, g * 0.3, COL.Core, 0.55, 3)
	local ring = ui("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.1, 0.1),
		BackgroundTransparency = 1, Visible = false, ZIndex = 4 }, sg)
	ui("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
	st.ring = ring
	st.ringStroke = ui("UIStroke", { Color = COL.Ring, Thickness = R.Thickness, Transparency = 0.2 }, ring)
	st.groundGui = sg
	st.ringFrac = H * R.Diameter / D
	st.glowFrac = g
	if G.Enabled then
		local at = ui("Attachment", { Position = Vector3.new(0, 0.05, 0) }, st.ground)
		st.sparks = ui("ParticleEmitter", { Texture = SPARKS, Color = ColorSequence.new(COL.Core, COL.Gold), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ kp(0, H * 0.014), kp(1, 0) }), Transparency = NumberSequence.new({ kp(0, 0), kp(0.7, 0.3), kp(1, 1) }),
			Rate = G.SparkRate * DENSITY, Lifetime = NumberRange.new(0.3, 0.55), Speed = NumberRange.new(H * 0.35, H * 0.75),
			SpreadAngle = Vector2.new(75, 75), Acceleration = Vector3.new(0, -H * 2.2, 0), Drag = 1.2,
			EmissionDirection = Enum.NormalId.Top }, at)
		st.groundBolts = { newBolt(st.ground, 5, H, 0.7), newBolt(st.ground, 5, H, 0.7) }
	else
		st.groundBolts = {}
	end
	st.light = st.core:FindFirstChild("ZeusLight")
	st.lightBase = st.light and st.light.Brightness or 0
end

---------------------------------------------------------------- the golden bolt and the floating pose
local P, B = CFG.Pose, CFG.Bolt
local ARC_RATE = B.ArcsPerSecond * (MOBILE and 0.5 or 1)
-- the bolt's zigzag (Blender\Zeus\ZeusBolt.blend) in the model's own space for a 10-stud bolt: tip, four bends, tip
local SPINE = {}
do
	local C = { { 3.0, 12.0 }, { 0.7, 7.3 }, { 3.1, 6.7 }, { 0.5, 2.0 }, { 2.3, 1.5 }, { -0.9, -3.2 } }
	local W = { 0, 1, 1, 0.85, 0.85, 0 }
	for i, p in ipairs(C) do SPINE[i] = { pos = Vector3.new(-(p[1] - 1.65) * 0.658, (p[2] - 4.4) * 0.658, 0), w = W[i] * 0.658 } end
end
local JOINTS = { Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head", RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm",
	RightWrist = "RightHand", LeftShoulder = "LeftUpperArm", LeftElbow = "LeftLowerArm", RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg", LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg" }

local function standIn(k)
	-- the same zigzag in blocks: an amber core, a gold front and a pale glowing ridge
	local model = Instance.new("Model")
	local centre = anchorPart("Centre", Vector3.one * 0.1, model)
	model.PrimaryPart = centre
	local depth = 0.6 * k
	for i = 1, #SPINE - 1 do
		local a, b = SPINE[i].pos * k, SPINE[i + 1].pos * k
		local w = math.max(SPINE[i].w, SPINE[i + 1].w, 0.35) * k
		local cf = CFrame.lookAt((a + b) / 2, b, Vector3.new(0, 0, -1))
		local len = (b - a).Magnitude
		for _, spec in ipairs({ { "Amber", Vector3.new(w * 1.4, depth, len), 0, Enum.Material.SmoothPlastic },
			{ "Gold", Vector3.new(w, depth * 0.3, len), depth * 0.45, Enum.Material.SmoothPlastic },
			{ "Ridge", Vector3.new(w * 0.22, depth * 0.1, len), depth * 0.62, Enum.Material.Neon } }) do
			local p = ui("Part", { Name = spec[1] .. i, Size = spec[2], CFrame = cf * CFrame.new(0, spec[3], 0), Color = B.Colors[spec[1]],
				Material = spec[4], Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Massless = true, CastShadow = false }, model)
			ui("WeldConstraint", { Part0 = centre, Part1 = p }, p)
		end
	end
	return model
end

local function buildBolt(st)
	local char, H = st.char, st.bodyH
	st.hrp = char:FindFirstChild("HumanoidRootPart")
	st.hum = char:FindFirstChildOfClass("Humanoid")
	st.hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	st.torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if B.Mount == "Back" and st.torso then st.hand = st.torso end -- (the bolt follows the back instead)
	-- the pose (R15 joints)
	if P.Enabled and not P.AnimationId then
		local joints = {}
		for jname, pname in pairs(JOINTS) do
			local part = char:FindFirstChild(pname)
			local j = part and part:FindFirstChild(jname)
			if j and (j:IsA("AnimationConstraint") or j:IsA("Motor6D")) then joints[jname] = j end
		end
		if joints.Root and joints.RightShoulder then st.pose = { joints = joints, w = 0, still = 0 } end
	end
	if not (B.Enabled and st.hrp and st.hand) then return end
	local k = B.Length * H / 10
	local src = ReplicatedStorage:FindFirstChild(B.Model)
	local model
	if src and src:IsA("Model") and src.PrimaryPart then
		model = src:Clone()
		model:ScaleTo(model:GetScale() * k)
	else
		model = standIn(k)
	end
	model.Name = "ZeusBolt"
	st.boltParts = {}
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Massless = true
			if p ~= model.PrimaryPart then p.Anchored = false; table.insert(st.boltParts, p) end
		end
	end
	model.PrimaryPart.Anchored = true
	if model.PrimaryPart.Transparency < 1 then table.insert(st.boltParts, model.PrimaryPart) end
	st.boltRoot = model.PrimaryPart
	st.boltK = k
	-- how far its back face sits behind its middle (so it can lie flush against his back)
	local back = 0
	local piv = model:GetPivot()
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 then back = math.max(back, piv:PointToObjectSpace(p.Position).Z + p.Size.Z / 2) end
	end
	st.boltBack = back
	st.boltLight = ui("PointLight", { Color = COL.Gold, Brightness = 0, Range = math.min(B.LightRange * H, 60), Shadows = false }, st.boltRoot)
	for _, p in ipairs(st.boltParts) do p.LocalTransparencyModifier = 1 end
	model:PivotTo(st.hrp.CFrame)
	model.Parent = st.folder
	-- short arcs along its edges, and the small spark to the ground
	st.boltArcs = {}
	for i = 1, (MOBILE and 2 or 3) do st.boltArcs[i] = newBolt(st.boltRoot, 4, H, 0.45) end
	st.spark = newBolt(st.body, 6, H, 0.6)
	st.nextSpark = rand(B.SparkEvery[1], B.SparkEvery[2])
end

local function setBoltLook(st, a) -- a: 0 hidden .. 1 solid
	if st.boltLookA == a then return end
	st.boltLookA = a
	for _, p in ipairs(st.boltParts) do p.LocalTransparencyModifier = 1 - a end
end

-- where the bolt floats this frame: just outside the hand, leaning, bobbing gently
local function boltCFrame(st, t)
	local H = st.bodyH
	if B.Mount == "Back" and st.torso then
		-- on his back: flush against it, leaning diagonally, its front facing out behind him
		local tc = st.torso.CFrame
		local off = B.BackOffset * H
		return tc * CFrame.new(off.X, off.Y, st.torso.Size.Z / 2 + st.boltBack) * CFrame.Angles(0, math.pi, 0)
			* CFrame.Angles(0, 0, -math.rad(B.BackAngle))
	end
	local rot = st.hrp.CFrame.Rotation
	local bob = math.sin(t * B.BobSpeed * TAU) * B.Bob * H
	local pos = st.hand.Position + rot:VectorToWorldSpace(B.HandOffset * H) + Vector3.new(0, bob, 0)
	return CFrame.new(pos) * rot * CFrame.Angles(0, 0, math.rad(B.Angle) + math.sin(t * 0.7) * math.rad(2))
end

-- the joint angles of the pose this moment (the hover breathes slowly)
local function poseTargets(t, H)
	local r = math.rad
	local s1 = math.sin(t * P.Speed * TAU)
	local s2 = math.sin(t * P.Speed * TAU * 0.5 + 1)
	local d = P.Sway
	return {
		Root = CFrame.new(0, (P.Hover + P.HoverBob * s1) * H, 0) * CFrame.Angles(r(P.TorsoBack * 0.3), 0, r(d * 0.3 * s2)),
		Waist = CFrame.Angles(r(P.TorsoBack * 0.7 + d * 0.3 * s1), 0, 0),
		Neck = CFrame.Angles(-r(P.TorsoBack), 0, 0), -- the head keeps facing forward
		RightShoulder = CFrame.Angles(r(P.RightArmForward), 0, r(P.RightArmRaise + d * s1)),
		RightElbow = CFrame.Angles(r(P.RightElbowBend + d * s2), 0, 0),
		RightWrist = CFrame.Angles(0, r(P.RightPalmOut), 0),
		LeftShoulder = CFrame.Angles(r(P.LeftArmForward), 0, -r(P.LeftArmOut + d * s2)),
		LeftElbow = CFrame.Angles(r(P.LeftElbowBend), 0, 0),
		RightHip = CFrame.Angles(r(P.KneeLift + d * s1), 0, 0),
		RightKnee = CFrame.Angles(-r(P.LiftedShinBend), 0, 0),
		LeftHip = CFrame.Angles(r(P.HangingLegForward + d * 0.7 * s2), 0, 0),
		LeftKnee = CFrame.Angles(-r(P.HangingLegBend + d * 0.5 * s1), 0, 0),
	}
end

---------------------------------------------------------------- lifecycle
local auras = {}

local function characterOf(model)
	local c = model.Parent
	while c and c ~= workspace and not c:FindFirstChildOfClass("Humanoid") do c = c.Parent end
	return c ~= workspace and c or nil
end

local function add(model)
	if auras[model] then return end
	local core = model:WaitForChild("ZeusCore", 5)
	local char = characterOf(model)
	if not core or not char or not model.Parent or auras[model] then return end
	local st = { model = model, core = core, char = char, bodyH = model:GetAttribute("AuraH") or 5, t = 0,
		nextStrike = 0.3, nextRing = 0.5, nextSurge = 1 + math.random() * CFG.Surge.Interval }
	st.folder = folder(char.Name, fxRoot)
	st.ignore = { char, fxRoot }
	build(st)
	buildBolt(st)
	-- the small golden ring the server put behind the upper body: it pulses gently every few seconds
	st.ringGroups = {}
	local ringPart = model:WaitForChild("ZeusRing", 3)
	if ringPart then
		for _, sg in ipairs(ringPart:GetChildren()) do
			local g = sg:FindFirstChild("ZeusRing") or sg:WaitForChild("ZeusRing", 2)
			if g then table.insert(st.ringGroups, g) end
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
	st.groundGui.Enabled = on and CFG.Ground.Enabled
	if st.sparks then st.sparks.Enabled = on end
	if not on then
		for _, b in ipairs(st.arcs) do hideBolt(b) end
		for _, b in ipairs(st.surges) do hideBolt(b) end
		for _, b in ipairs(st.groundBolts) do hideBolt(b) end
		if st.boltParts then setBoltLook(st, 0) end
		for _, b in ipairs(st.boltArcs or {}) do hideBolt(b) end
		if st.spark then hideBolt(st.spark) end
		if st.boltLight then st.boltLight.Brightness = 0 end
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
		local L, G, R, S = CFG.Lightning, CFG.Ground, CFG.Ring, CFG.Surge
		local look = st.core.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
		local base = CFrame.lookAt(pos, pos + flat.Unit)
		local bodyFloor = base * CFrame.new(0, -H * CFG.ChestHeight, 0)
		local gy = groundAt(bodyFloor.Position, H, st.ignore, bodyFloor.Position.Y)
		local ground = CFrame.new(bodyFloor.Position.X, gy, bodyFloor.Position.Z) * base.Rotation
		table.insert(parts, st.body); table.insert(cfs, bodyFloor)
		table.insert(parts, st.ground); table.insert(cfs, ground * CFrame.new(0, 0.05, 0))

		-- the golden bolt: appears on the summon (with the strongest ground pulse), then floats by the raised hand
		if st.boltRoot and st.hand.Parent then
			if not st.revealAt and t >= B.RevealDelay then
				st.revealAt = t
				if S.Enabled then st.surgeStart = t; st.nextSurge = t + S.Interval end
				if R.Enabled then st.ringStart = t; st.nextRing = t + R.Interval end
			end
			if st.revealAt then
				local e = t - st.revealAt
				setBoltLook(st, math.clamp(e / B.RevealFade, 0, 1))
				st.boost = math.max(0, 1 - e / 0.8)
				st.boltLight.Brightness = (B.LightBrightness + B.Flash * math.exp(-e * 4)) * GS
				local bcf = boltCFrame(st, t)
				table.insert(parts, st.boltRoot); table.insert(cfs, bcf)
				-- short arcs crawling along its edges
				for _, b in ipairs(st.boltArcs) do if b.on and t >= b.untilT then hideBolt(b) end end
				if math.random() < ARC_RATE * dt then
					for _, b in ipairs(st.boltArcs) do
						if not b.on then
							local k = st.boltK
							local i = math.random(1, #SPINE - 1)
							local A, Bp = SPINE[i], SPINE[i + 1]
							local u = rand(0.1, 0.7)
							local dir = (Bp.pos - A.pos).Unit
							local nrm = Vector3.new(-dir.Y, dir.X, 0) * (math.random() < 0.5 and 1 or -1)
							local w = (A.w + (Bp.w - A.w) * u) * 1.05
							local p0 = (A.pos:Lerp(Bp.pos, u) + nrm * w) * k
							local p1 = p0 + dir * (Bp.pos - A.pos).Magnitude * k * rand(0.2, 0.35)
							setBolt(b, jagged(p0, p1, b.segs, k * 0.06), nil, nil)
							b.untilT = t + rand(0.07, 0.13)
							break
						end
					end
				end
				-- now and then a small spark from the lower tip to the ground
				if st.spark.on and t >= st.spark.untilT then hideBolt(st.spark) end
				if e > 1 and t >= st.nextSpark then
					st.nextSpark = t + rand(B.SparkEvery[1], B.SparkEvery[2])
					local tip = bcf * (SPINE[#SPINE].pos * st.boltK)
					local gp = Vector3.new(tip.X + rand(-0.06, 0.06) * H, gy + 0.08, tip.Z + rand(-0.06, 0.06) * H)
					if tip.Y - gp.Y > 0.05 * H then
						setBolt(st.spark, jagged(bodyFloor:PointToObjectSpace(tip), bodyFloor:PointToObjectSpace(gp), st.spark.segs, H * 0.03), nil, nil)
						st.spark.untilT = t + 0.15
					end
				end
			end
		end

		-- arcs: one (sometimes two) at a time, with short gaps between strikes; each re-jags once (a flicker)
		if L.Enabled then
			for _, b in ipairs(st.arcs) do
				if b.on and t >= b.untilT then hideBolt(b)
				elseif b.on and b.flickAt and t >= b.flickAt then
					b.flickAt = nil
					local pts = jagged(b.p0, b.p1, b.segs, L.Jag * H)
					setBolt(b, pts, nil, b.hasBranch and makeBranch(pts, b.segs, L.Jag * H) or nil)
				end
			end
			if t >= st.nextStrike then
				local count = (math.random() < L.BurstChance) and 2 or 1
				for _, b in ipairs(st.arcs) do
					if count == 0 then break end
					if not b.on then
						b.p0, b.p1 = arcPath(H)
						local pts = jagged(b.p0, b.p1, b.segs, L.Jag * H)
						b.hasBranch = math.random() < L.BranchChance
						setBolt(b, pts, nil, b.hasBranch and makeBranch(pts, b.segs, L.Jag * H) or nil)
						b.untilT = t + L.Life * rand(0.8, 1.25)
						b.flickAt = t + L.Life * 0.5
						count -= 1
					end
				end
				st.nextStrike = t + rand(L.GapMin, L.GapMax)
			end
		end

		-- little bolts crawling across the ground
		for _, b in ipairs(st.groundBolts) do
			if b.on and t >= b.untilT then hideBolt(b) end
		end
		if G.Enabled and math.random() < G.BoltsPerSecond * dt then
			for _, b in ipairs(st.groundBolts) do
				if not b.on then
					local a = rand(0, TAU)
					local p0 = Vector3.new(math.cos(a) * H * 0.1, 0.08, math.sin(a) * H * 0.1)
					local p1 = Vector3.new(math.cos(a + rand(-0.4, 0.4)) * H * rand(0.4, 0.6), 0.08, math.sin(a + rand(-0.4, 0.4)) * H * rand(0.4, 0.6))
					local pts = jagged(p0, p1, b.segs, H * 0.04, true)
					setBolt(b, pts, nil, makeBranch(pts, b.segs, H * 0.04, true))
					b.untilT = t + 0.18
					break
				end
			end
		end

		-- the surge: electricity climbs from the feet to the shoulders, flares, then settles
		local surge = 0
		if S.Enabled then
			if t >= st.nextSurge then st.surgeStart = t; st.nextSurge = t + S.Interval end
			local e = st.surgeStart and (t - st.surgeStart)
			if e and e < S.RiseTime + S.HoldTime then
				local climb = math.clamp(e / S.RiseTime, 0, 1)
				if not st.lastJag or t - st.lastJag > 0.06 then -- re-jag often, so it crackles as it climbs
					st.lastJag = t
					for k, b in ipairs(st.surges) do
						local a = (k - 1) / #st.surges * TAU + rand(-0.4, 0.4)
						local p0 = Vector3.new(math.cos(a) * H * 0.22, H * 0.02, math.sin(a) * H * 0.22)
						local p1 = Vector3.new(math.cos(a + 0.6) * H * 0.24, H * 0.8, math.sin(a + 0.6) * H * 0.24)
						b.pts = jagged(p0, p1, b.segs, H * 0.035)
					end
				end
				for _, b in ipairs(st.surges) do setBolt(b, b.pts, math.ceil(climb * b.segs), nil) end
				surge = climb
			elseif st.surges[1] and st.surges[1].on then
				for _, b in ipairs(st.surges) do hideBolt(b) end
			end
			if e and e >= S.RiseTime + S.HoldTime then
				surge = math.max(0, 1 - (e - S.RiseTime - S.HoldTime) / 0.5) -- settle back
			end
		end
		if st.light then st.light.Brightness = st.lightBase * (1 + S.LightBoost * surge) end

		-- the glow at the feet: steady, a little flicker, brighter in a surge
		local flick = 0.04 * math.sin(t * 23) + 0.03 * math.sin(t * 37)
		st.glowInner.BackgroundTransparency = math.clamp(0.6 + flick - 0.25 * surge, 0.2, 1)
		st.glowCore.BackgroundTransparency = math.clamp(0.55 + flick - 0.3 * surge, 0.1, 1)
		-- the ring's gentle pulse (every 4 seconds)
		local rp = (t % 4) / 4
		local glowK = math.max(0, 1 - rp * 4) * math.min(1, rp * 40)
		for _, g in ipairs(st.ringGroups or {}) do g.GroupTransparency = 0.45 - 0.3 * glowK end
		local boost = st.boost or 0 -- the strongest pulse, when the bolt appears
		st.glowInner.BackgroundTransparency = math.clamp(st.glowInner.BackgroundTransparency - 0.3 * boost, 0.1, 1)
		st.glowCore.BackgroundTransparency = math.clamp(st.glowCore.BackgroundTransparency - 0.35 * boost, 0.05, 1)
		st.groundGui.Brightness = G.GlowBrightness * GS * (1 + 0.8 * surge + 1.6 * boost)

		-- the thin golden ring on its slower beat
		if R.Enabled then
			if t >= st.nextRing then st.ringStart = t; st.nextRing = t + R.Interval end
			local k = st.ringStart and (t - st.ringStart) / R.Duration
			if k and k < 1 then
				local size = st.glowFrac * 0.5 + (st.ringFrac - st.glowFrac * 0.5) * k
				st.ring.Visible = true
				st.ring.Size = UDim2.fromScale(size, size)
				st.ringStroke.Transparency = 0.15 + 0.85 * k
			elseif st.ring.Visible then
				st.ring.Visible = false
			end
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)

-- the floating pose: written over the normal animations right after they're applied, blended by a weight that
-- rises while he stands still and drops the moment he moves, jumps or sits
local MY = game:GetService("Players").LocalPlayer
RunService.PreSimulation:Connect(function(dt)
	for _, st in pairs(auras) do
		local ps = st.pose
		if not ps or not st.shown or not st.hrp or not st.hrp.Parent then continue end
		local hum = st.hum
		local v = st.hrp.AssemblyLinearVelocity
		local H = st.bodyH
		-- (small vertical jolts are ignored: settling into the hover nudges the body a little)
		local mine = MY.Character == st.char
		local state = mine and hum and hum:GetState()
		local airborne = mine and (state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
			or state == Enum.HumanoidStateType.FallingDown) or math.abs(v.Y) > 0.3 * H
		local moving = Vector3.new(v.X, 0, v.Z).Magnitude > 0.06 * H or airborne
			or (hum and (hum.Sit or (mine and hum.MoveDirection.Magnitude > 0.1)))
			or st.char:FindFirstChild("Fishing Rod") ~= nil
		ps.still = moving and 0 or ps.still + dt
		local want = (ps.still >= P.StillDelay or (st.t < P.BlendIn and not moving)) and 1 or 0
		if want > ps.w then ps.w = math.min(1, ps.w + dt / P.BlendIn) else ps.w = math.max(0, ps.w - dt / P.BlendOut) end
		if ps.w <= 0 then continue end
		local w = ps.w * ps.w * (3 - 2 * ps.w) -- eased
		local tg = poseTargets(st.t, H)
		for name, j in pairs(ps.joints) do
			local cf = tg[name]
			if cf and j.Parent then j.Transform = j.Transform:Lerp(cf, w) end
		end
	end
end)

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(m) task.spawn(add, m) end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
for _, m in ipairs(CollectionService:GetTagged(TAG)) do task.spawn(add, m) end
