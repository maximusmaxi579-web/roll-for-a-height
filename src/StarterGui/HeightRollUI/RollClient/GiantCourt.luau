--[[ GIANT - "Ankle Breaker" (about 15 seconds, first person, on your screen only). Replaces the old Giant cutscene.
  A real game in an indoor arena: you bring the ball up the floor against a set defence (an on-ball guard picking you up,
  a 2-3 zone behind him) with your four team-mates spaced round the arc. You see through your own eyes, ball in hand:
    0-1.2 s   fade in bringing the ball up from the back court, the crowd buzzing
    1.2-10 s  you drive through the defence on a winding line - the guard at the top, the right wing closing out, the
              high post stepping up, the weak-side help sliding over, the rim protector last. Each one closes out on you,
              you hit a move (crossover, spin, behind-the-back, hesi, step-back), he bites and his ankles give out
              ("ANKLES!", a sneaker squeak, the crowd's "ohh", a thud, a moment of slow motion). The rest of the
              defence keeps shifting and rotating towards the ball the whole time; your team-mates cut and space.
    10-12 s   a clear lane: one of four dunks at random - EASTBAY, WINDMILL, TOMAHAWK or TWO-HAND - slow motion at the
              rim, the rim rattles, the net snaps, the bench and the crowd erupt
    12-15 s   you land and turn to see the whole defence on the floor; "GIANT" / "1 in 5,555 · LIMITED"; back to the game
  SKIP (or B / X on a controller) ends it at once. Dying or respawning ends it too; everything is put back either way.
  Settings: CONFIG below. ]]
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local CONFIG = {
	Dunks = { "EASTBAY", "WINDMILL", "TOMAHAWK", "TWO-HAND" }, -- one is picked at random each time
	SlowMotion = 0.4, -- speed during the ankle breaks and at the rim (1 = no slow motion)
	ShakeStuds = 0.25,
	CrowdCount = 140, -- people in the stands (fewer on phones)
	Colors = {
		Floor = Color3.fromRGB(214, 168, 112), Paint = Color3.fromRGB(32, 70, 150), Lines = Color3.fromRGB(245, 245, 245),
		Wall = Color3.fromRGB(26, 30, 46), Rim = Color3.fromRGB(235, 95, 25), Ball = Color3.fromRGB(214, 98, 30),
		Away = Color3.fromRGB(196, 36, 48), AwayTrim = Color3.fromRGB(250, 250, 250), -- the defence (red)
		Home = Color3.fromRGB(32, 78, 170), HomeTrim = Color3.fromRGB(250, 200, 60), -- your team (blue and gold)
	},
	-- Roblox Creator Store sounds (free). Swap any id here.
	Sounds = {
		Dribble = 9113731007, -- Catch Ball 12 (Pro Sound Effects): basketball bounce
		Squeak = 72827234719643, -- Sneaker Squeak
		Ooh = 9114010279, -- Crowd "Oh"s (Pro Sound Effects)
		Thud = 9113480917, -- Body Fall Thud 1 (Pro Sound Effects)
		Swish = 86727361356764, -- Basketball Hoop Swish
		Hoop = 91054432987483, -- Basketball Hoop (APM)
		Clang = 9119072660, -- metal clang (the game's own list)
		Boom = 9117876706, -- boom (the game's own list)
		Crowd = 9120975204, -- arena crowd cheering (Pro Sound Effects)
		Whoosh = 9114159112,
	},
}

-- The defence, in the order you beat them. start = where he stands in the set (court x, z; the hoop is at z = 26.4),
-- meet = where he closes out on you, fake = which way he bites (+1 = to his right as he faces you).
local DEFENCE = {
	{ num = 3, scale = 1.0, start = { -1, -4 }, meet = { -2, -9 }, fake = 1, move = "CROSSOVER" }, -- on-ball guard, picks you up
	{ num = 11, scale = 1.04, start = { 11, 8 }, meet = { 7, 3 }, fake = -1, move = "SPIN MOVE" }, -- right wing, closes out
	{ num = 23, scale = 1.1, start = { 3, 16 }, meet = { 3.5, 11 }, fake = 1, move = "BEHIND THE BACK" }, -- high post, steps up
	{ num = 30, scale = 1.06, start = { -10, 18 }, meet = { -5, 16 }, fake = -1, move = "HESI" }, -- weak-side help, slides over
	{ num = 8, scale = 1.16, start = { 0.5, 23.5 }, meet = { -1, 20.5 }, fake = 1, move = "STEP BACK" }, -- rim protector
}
-- your team-mates: spaced round the arc and in the corners, cutting a little
local TEAM = {
	{ num = 1, spot = { -15, 22 }, drift = { 0.6, -2 } }, { num = 5, spot = { 16, 21 }, drift = { -0.8, -1.6 } },
	{ num = 24, spot = { -13, 5 }, drift = { 2, 1.5 } }, { num = 33, spot = { 14, -6 }, drift = { -1.5, 2.5 } },
}

local M = {}
M.CONFIG = CONFIG
local playing = false

local A, V3, CF = CFrame.Angles, Vector3.new, CFrame.new
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function clamp01(x) return math.clamp(x, 0, 1) end
local function smooth(x) x = clamp01(x); return x * x * (3 - 2 * x) end
local function lerp(a, b, u) return a + (b - a) * u end
local function rand(a, b) return a + math.random() * (b - a) end
local function flat(v) return V3(v.X, 0, v.Z) end
local function unit(v) return v.Magnitude > 1e-4 and v.Unit or V3(0, 0, 1) end
local function part(parent, size, cf, color, mat, shape, props)
	local p = new("Part", { Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.SmoothPlastic, Shape = shape or Enum.PartType.Block,
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, parent)
	if props then for k, v in pairs(props) do p[k] = v end end
	return p
end

---------------------------------------------------------------- poses (R15 joints, radians)
-- +X on a hip lifts the leg forward, -X on a knee bends it, +X on the waist leans back, +Z raises the right arm out
-- (-Z the left), +X on a shoulder raises the arm forward, +X on an elbow bends it.
local function guardPose(t, phase, slide, handSide)
	-- a low, wide stance: weight on the toes, one hand up to contest, one low for the ball; feet chop while sliding
	local chop = math.sin(t * 13 + phase) * 0.18 * slide
	local breathe = math.sin(t * 3 + phase) * 0.04
	local up, low = 1.95 + breathe, 0.75 -- arm raise (out to the side)
	local r = handSide > 0 and up or low
	local l = handSide > 0 and low or up
	return {
		Root = A(-0.14, 0, 0), Waist = A(-0.2 + breathe, 0, 0), Neck = A(0.28, 0, 0),
		RightHip = A(0.8 + chop, 0, -0.12), RightKnee = A(-1.15 - chop, 0, 0), RightAnkle = A(0.25, 0, 0),
		LeftHip = A(0.8 - chop, 0, 0.12), LeftKnee = A(-1.15 + chop, 0, 0), LeftAnkle = A(0.25, 0, 0),
		RightShoulder = A(0.25, 0, r), LeftShoulder = A(0.25, 0, -l), RightElbow = A(0.35, 0, 0), LeftElbow = A(0.35, 0, 0),
	}
end
local function readyPose(t, phase) -- a team-mate spotting up: knees soft, hands ready for the pass
	local b = math.sin(t * 3.4 + phase) * 0.05
	return {
		Waist = A(-0.08, 0, 0), Neck = A(0.05, 0, 0),
		RightHip = A(0.35 + b, 0, 0), RightKnee = A(-0.55 - b, 0, 0), LeftHip = A(0.35 + b, 0, 0), LeftKnee = A(-0.55 - b, 0, 0),
		RightShoulder = A(0.9, 0, 0.2), LeftShoulder = A(0.9, 0, -0.2), RightElbow = A(1.1, 0, 0), LeftElbow = A(1.1, 0, 0),
	}
end
local function cheerPose(t, phase) -- arms up, jumping
	local w = math.sin(t * 12 + phase) * 0.25
	return {
		Waist = A(0.15, 0, 0), Neck = A(-0.2, 0, 0),
		RightHip = A(0.2, 0, 0), RightKnee = A(-0.3, 0, 0), LeftHip = A(0.2, 0, 0), LeftKnee = A(-0.3, 0, 0),
		RightShoulder = A(0, 0, 2.7 + w), LeftShoulder = A(0, 0, -2.7 - w), RightElbow = A(0.2, 0, 0), LeftElbow = A(0.2, 0, 0),
	}
end
local FALLEN = { -- on the floor: legs gone from under him, arms flung back
	Waist = A(0.25, 0, 0), Neck = A(-0.3, 0, 0),
	RightHip = A(1.35, 0, 0.2), RightKnee = A(-0.35, 0, 0), LeftHip = A(1.1, 0, -0.25), LeftKnee = A(-0.9, 0, 0),
	RightShoulder = A(-0.6, 0, 0.9), LeftShoulder = A(-0.4, 0, -1.1), RightElbow = A(0.3, 0, 0), LeftElbow = A(0.5, 0, 0),
}
local function poseLerp(a, b, u)
	local out = {}
	for k, cf in pairs(a) do out[k] = cf:Lerp(b[k] or CFrame.identity, u) end
	for k, cf in pairs(b) do if not a[k] then out[k] = CFrame.identity:Lerp(cf, u) end end
	return out
end

---------------------------------------------------------------- players: posable R15 figures in full kit (no physics)
local SKINS = { Color3.fromRGB(234, 184, 146), Color3.fromRGB(160, 110, 80), Color3.fromRGB(110, 72, 50), Color3.fromRGB(245, 205, 170),
	Color3.fromRGB(196, 140, 100), Color3.fromRGB(90, 58, 40), Color3.fromRGB(222, 170, 125) }
local HAIR = { Color3.fromRGB(20, 16, 14), Color3.fromRGB(60, 38, 22), Color3.fromRGB(25, 20, 18), Color3.fromRGB(110, 70, 30) }

local function makePlayer(parent, number, scale, team, trim, seed)
	local d = new("HumanoidDescription", {})
	local skin = SKINS[(seed - 1) % #SKINS + 1]
	d.HeadColor = skin; d.LeftArmColor = skin; d.RightArmColor = skin; d.LeftLegColor = skin; d.RightLegColor = skin; d.TorsoColor = team
	d.HeightScale = 1.05; d.WidthScale = 0.95; d.DepthScale = 0.95 -- (a little taller and leaner than the default body)
	local ok, fig = pcall(function() return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15) end)
	if not ok or not fig then return nil end
	fig.Name = "Player" .. number
	local hum = fig:FindFirstChildOfClass("Humanoid")
	if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; local an = hum:FindFirstChildOfClass("Animator"); if an then an:Destroy() end end
	for _, s in ipairs(fig:GetDescendants()) do if s:IsA("LuaSourceContainer") then s:Destroy() end end
	if scale and scale ~= 1 then pcall(function() fig:ScaleTo(scale) end) end -- (before it's in the world: every joint lands right)
	local root = fig:FindFirstChild("HumanoidRootPart")
	local joints, placed, order = {}, { [root] = true }, {}
	for _, j in ipairs(fig:GetDescendants()) do
		local p0, p1, c0, c1
		if j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then p0, p1, c0, c1 = j.Attachment0.Parent, j.Attachment1.Parent, j.Attachment0.CFrame, j.Attachment1.CFrame
		elseif j:IsA("Motor6D") and j.Part0 and j.Part1 then p0, p1, c0, c1 = j.Part0, j.Part1, j.C0, j.C1 end
		if p0 and p1 then table.insert(joints, { name = j.Name, p0 = p0, p1 = p1, c0 = c0, c1 = c1 }) end
	end
	local progress = true
	while progress do
		progress = false
		for _, e in ipairs(joints) do if placed[e.p0] and not placed[e.p1] then table.insert(order, e); placed[e.p1] = true; progress = true end end
	end
	for _, x in ipairs(fig:GetDescendants()) do
		if x:IsA("JointInstance") or x:IsA("WeldConstraint") or x:IsA("Constraint") then x.Enabled = false end
		if x:IsA("BasePart") then x.Anchored = true; x.CanCollide = false; x.CanQuery = false; x.CanTouch = false; x.CastShadow = true end
	end
	-- the kit (parts that ride on the body): jersey with the number, baggy shorts, socks, sneakers, hair, a headband
	local riders = {}
	local function on(bodyName, size, offset, color, mat, shape)
		local b = fig:FindFirstChild(bodyName)
		if not b then return nil end
		local p = part(fig, size, b.CFrame * offset, color, mat or Enum.Material.Fabric, shape, { CastShadow = true })
		table.insert(riders, { part = p, body = b, rel = offset })
		return p
	end
	local ut, lt, head = fig:FindFirstChild("UpperTorso"), fig:FindFirstChild("LowerTorso"), fig:FindFirstChild("Head")
	if ut then
		local s = ut.Size
		local jersey = on("UpperTorso", V3(s.X * 1.04, s.Y * 1.0, s.Z * 1.1), CF(0, -s.Y * 0.02, 0), team)
		on("UpperTorso", V3(s.X * 0.5, s.Y * 0.08, s.Z * 1.13), CF(0, s.Y * 0.45, 0), trim) -- the collar trim
		if jersey then
			for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
				local sg = new("SurfaceGui", { Face = face, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 60, LightInfluence = 1 }, jersey)
				new("TextLabel", { Size = UDim2.fromScale(1, 0.75), Position = UDim2.fromScale(0, 0.15), BackgroundTransparency = 1, Text = tostring(number), TextScaled = true,
					TextColor3 = trim, FontFace = Font.fromEnum(Enum.Font.GothamBlack), TextStrokeTransparency = 0.6 }, sg)
			end
		end
	end
	if lt then
		local s = lt.Size
		on("LowerTorso", V3(s.X * 1.12, s.Y * 1.2, s.Z * 1.15), CF(0, -s.Y * 0.05, 0), team)
	end
	for _, n in ipairs({ "LeftUpperLeg", "RightUpperLeg" }) do
		local b = fig:FindFirstChild(n)
		if b then local s = b.Size; on(n, V3(s.X * 1.3, s.Y * 0.85, s.Z * 1.3), CF(0, s.Y * 0.08, 0), team); on(n, V3(s.X * 1.33, s.Y * 0.08, s.Z * 1.33), CF(0, -s.Y * 0.32, 0), trim) end
	end
	for _, n in ipairs({ "LeftLowerLeg", "RightLowerLeg" }) do
		local b = fig:FindFirstChild(n)
		if b then local s = b.Size; on(n, V3(s.X * 1.08, s.Y * 0.4, s.Z * 1.08), CF(0, -s.Y * 0.28, 0), Color3.fromRGB(245, 245, 245)) end -- socks
	end
	for _, n in ipairs({ "LeftFoot", "RightFoot" }) do
		local b = fig:FindFirstChild(n)
		if b then
			local s = b.Size
			on(n, V3(s.X * 1.2, s.Y * 1.25, s.Z * 1.3), CF(0, 0, -s.Z * 0.1), seed % 2 == 0 and Color3.fromRGB(240, 240, 240) or Color3.fromRGB(28, 28, 32), Enum.Material.SmoothPlastic)
			on(n, V3(s.X * 1.22, s.Y * 0.3, s.Z * 1.32), CF(0, -s.Y * 0.55, -s.Z * 0.1), trim, Enum.Material.SmoothPlastic) -- the sole
		end
	end
	if head then
		local s = head.Size
		local hair = HAIR[(seed - 1) % #HAIR + 1]
		if seed % 3 ~= 0 then on("Head", V3(s.X * 1.04, s.Y * 0.32, s.Z * 1.04), CF(0, s.Y * 0.36, 0.02), hair, Enum.Material.Sand) end -- short hair
		if seed % 2 == 1 then on("Head", V3(s.X * 1.06, s.Y * 0.12, s.Z * 1.06), CF(0, s.Y * 0.18, 0), trim) end -- headband
	end
	fig.Parent = parent
	local P = { model = fig, root = root, order = order, riders = riders, parts = {}, cfs = {} }
	-- poses the figure: rootCF for the root part, pose = { [joint] = CFrame }; it stands on floorY (+ lift)
	function P.pose(rootCF, pose, floorY, lift)
		local cf = { [root] = rootCF }
		for _, e in ipairs(order) do cf[e.p1] = cf[e.p0] * e.c0 * (pose[e.name] or CFrame.identity) * e.c1:Inverse() end
		local lowest = math.huge
		for p, c in pairs(cf) do
			if p ~= root then
				local s = p.Size / 2
				for _, sx in ipairs({ -1, 1 }) do for _, sy in ipairs({ -1, 1 }) do for _, sz in ipairs({ -1, 1 }) do
					lowest = math.min(lowest, (c * V3(sx * s.X, sy * s.Y, sz * s.Z)).Y)
				end end end
			end
		end
		local dy = floorY + (lift or 0) - lowest
		table.clear(P.parts); table.clear(P.cfs)
		for p, c in pairs(cf) do table.insert(P.parts, p); table.insert(P.cfs, c + V3(0, dy, 0)) end
		for _, r in ipairs(riders) do
			local b = cf[r.body]
			if b then table.insert(P.parts, r.part); table.insert(P.cfs, (b + V3(0, dy, 0)) * r.rel) end
		end
		workspace:BulkMoveTo(P.parts, P.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	return P
end

---------------------------------------------------------------- the arena
local function buildCourt(folder, o, C, crowdN)
	local S = {}
	local floorY = o.Y
	S.floorY = floorY
	local function at(x, y, z) return CF(o.X + x, floorY + y, o.Z + z) end
	part(folder, V3(40, 1, 70), at(0, -0.5, 0), C.Floor, Enum.Material.WoodPlanks)
	part(folder, V3(70, 1, 100), at(0, -0.55, 0), Color3.fromRGB(60, 40, 30), Enum.Material.WoodPlanks)
	part(folder, V3(10, 0.02, 12), at(0, 0.01, 21), C.Paint, Enum.Material.SmoothPlastic)
	part(folder, V3(10, 0.02, 12), at(0, 0.01, -21), C.Paint, Enum.Material.SmoothPlastic)
	local function line(x, z, sx, sz) part(folder, V3(sx, 0.03, sz), at(x, 0.02, z), C.Lines, Enum.Material.SmoothPlastic) end
	line(-17.8, 0, 0.25, 64); line(17.8, 0, 0.25, 64); line(0, 0, 36, 0.25); line(0, 31.8, 36, 0.25); line(0, -31.8, 36, 0.25)
	line(-5, 21, 0.25, 12); line(5, 21, 0.25, 12); line(0, 15, 10, 0.25)
	line(-5, -21, 0.25, 12); line(5, -21, 0.25, 12); line(0, -15, 10, 0.25)
	for i = 0, 35 do -- centre circle and both three-point arcs
		local a = i / 36 * math.pi * 2
		part(folder, V3(0.25, 0.03, 0.75), at(math.cos(a) * 4.5, 0.02, math.sin(a) * 4.5) * A(0, -a, 0), C.Lines)
		if i <= 18 then
			local r, ang = 16, (i / 18) * math.pi
			part(folder, V3(0.25, 0.03, 1.45), at(math.cos(ang) * r, 0.02, 27 - math.sin(ang) * r) * A(0, -ang + math.pi / 2, 0), C.Lines)
			part(folder, V3(0.25, 0.03, 1.45), at(math.cos(ang) * r, 0.02, -27 + math.sin(ang) * r) * A(0, ang + math.pi / 2, 0), C.Lines)
		end
	end
	-- walls, roof, banners, lights, a scoreboard
	part(folder, V3(1, 26, 100), at(-34, 13, 0), C.Wall, Enum.Material.Concrete); part(folder, V3(1, 26, 100), at(34, 13, 0), C.Wall, Enum.Material.Concrete)
	part(folder, V3(70, 26, 1), at(0, 13, 48), C.Wall, Enum.Material.Concrete); part(folder, V3(70, 26, 1), at(0, 13, -48), C.Wall, Enum.Material.Concrete)
	part(folder, V3(70, 1, 100), at(0, 26, 0), Color3.fromRGB(18, 20, 30), Enum.Material.Metal)
	for i, z in ipairs({ -20, 0, 20 }) do
		local lamp = part(folder, V3(8, 0.4, 3), at(0, 25.3, z), Color3.fromRGB(255, 250, 235), Enum.Material.Neon)
		new("SurfaceLight", { Face = Enum.NormalId.Bottom, Brightness = 4, Range = 40, Angle = 85, Color = Color3.fromRGB(255, 244, 225), Shadows = i == 2 }, lamp)
	end
	for i, z in ipairs({ -30, -10, 10, 30 }) do
		part(folder, V3(0.2, 6, 4), at(-33.4, 18, z), i % 2 == 0 and C.Away or C.Home, Enum.Material.Fabric)
		part(folder, V3(0.2, 6, 4), at(33.4, 18, z), i % 2 == 0 and C.Home or C.Away, Enum.Material.Fabric)
	end
	local board = part(folder, V3(10, 4, 1), at(0, 20, 47), Color3.fromRGB(12, 12, 16), Enum.Material.SmoothPlastic)
	local sg = new("SurfaceGui", { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 40, LightInfluence = 0, Brightness = 2 }, board)
	S.score = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "HOME 98  -  99 AWAY   Q4 0:09", TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 200, 60), FontFace = Font.fromEnum(Enum.Font.Arcade) }, sg)
	-- the stands and the crowd (both sides)
	S.crowd = {}
	local colors = { C.Away, C.Home, Color3.fromRGB(240, 240, 240), Color3.fromRGB(250, 200, 60), Color3.fromRGB(40, 40, 46), Color3.fromRGB(90, 170, 90) }
	local perSide = math.floor(crowdN / 2)
	for _, side in ipairs({ -1, 1 }) do
		for r = 0, 3 do
			part(folder, V3(3, 1 + r * 1.6, 70), at(side * (22 + r * 3), (1 + r * 1.6) / 2, 0), Color3.fromRGB(70, 74, 90), Enum.Material.Concrete)
		end
		for k = 1, perSide do
			local r = (k - 1) % 4
			local z = -32 + ((k - 1) // 4) * (64 / math.max(1, perSide / 4)) + rand(-0.4, 0.4)
			local base = at(side * (22 + r * 3), 1 + r * 1.6 + 0.9, z)
			local body = part(folder, V3(1.1, 1.8, 0.9), base * A(0, side * math.pi / 2, 0), colors[math.random(#colors)], Enum.Material.SmoothPlastic)
			local headP = part(folder, V3(0.8, 0.8, 0.8), body.CFrame * CF(0, 1.3, 0), SKINS[math.random(#SKINS)], Enum.Material.SmoothPlastic)
			table.insert(S.crowd, { part = body, head = headP, base = body.CFrame, phase = rand(0, 6) })
		end
	end
	-- the hoop: pole, backboard, square, rim (a ring of segments), net
	S.rim = V3(o.X, floorY + 9, o.Z + 26.4)
	part(folder, V3(0.8, 12, 0.8), at(0, 6, 30.5), Color3.fromRGB(40, 42, 50), Enum.Material.Metal)
	part(folder, V3(0.6, 0.6, 3), at(0, 11.5, 29.2), Color3.fromRGB(40, 42, 50), Enum.Material.Metal)
	part(folder, V3(6, 3.6, 0.2), at(0, 10.4, 27.6), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, nil, { Transparency = 0.55 })
	for _, e in ipairs({ { 0, 12.2, 6, 0.15 }, { 0, 8.6, 6, 0.15 }, { -3, 10.4, 0.15, 3.6 }, { 3, 10.4, 0.15, 3.6 }, { 0, 10.2, 2, 0.12 }, { -1, 9.65, 0.12, 1.1 }, { 1, 9.65, 0.12, 1.1 }, { 0, 9.1, 2, 0.12 } }) do
		part(folder, V3(e[3], e[4], 0.05), at(e[1], e[2], 27.48), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	end
	S.rimParts = {}
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local p = part(folder, V3(0.38, 0.12, 0.12), CF(S.rim + V3(math.cos(a) * 0.95, 0, math.sin(a) * 0.95)) * A(0, -a + math.pi / 2, 0), C.Rim, Enum.Material.Metal)
		table.insert(S.rimParts, { part = p, base = p.CFrame })
	end
	part(folder, V3(0.2, 0.12, 1.2), CF(S.rim + V3(0, 0, 0.95 + 0.5)), C.Rim, Enum.Material.Metal)
	S.net = {}
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local top = S.rim + V3(math.cos(a) * 0.9, -0.05, math.sin(a) * 0.9)
		local bottom = S.rim + V3(math.cos(a) * 0.55, -1.5, math.sin(a) * 0.55)
		local p = part(folder, V3(0.05, 0.05, (top - bottom).Magnitude), CF((top + bottom) / 2, bottom), Color3.new(1, 1, 1), Enum.Material.Fabric)
		table.insert(S.net, { part = p, top = top, bottom = bottom })
	end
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
	local C = CONFIG.Colors
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local reduced = player:GetAttribute("ReducedMotion") == true
	local dunk = CONFIG.Dunks[math.random(#CONFIG.Dunks)]

	---------------- saved state
	local pg = player:WaitForChild("PlayerGui")
	local hiddenGuis = {}
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "GiantCourt" then g.Enabled = false; table.insert(hiddenGuis, g) end
	end
	local light = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
		ExposureCompensation = Lighting.ExposureCompensation, GlobalShadows = Lighting.GlobalShadows, FogEnd = Lighting.FogEnd, FogColor = Lighting.FogColor }
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoWas = atmo and { Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare }
	local effectsOff = {}
	for _, e in ipairs(Lighting:GetChildren()) do if e:IsA("PostEffect") and e.Enabled then e.Enabled = false; table.insert(effectsOff, e) end end
	local camWas = { CF = camera.CFrame, Focus = camera.Focus, Fov = camera.FieldOfView, Subject = camera.CameraSubject }
	local anchoredWas = hrp.Anchored
	hrp.Anchored = true
	local ducked = {}
	for _, s in ipairs(game:GetDescendants()) do
		local ok, isLoop = pcall(function() return s:IsA("Sound") and s.Playing and (s.Looped or s.Parent == SoundService) end)
		if ok and isLoop then ducked[s] = s.Volume; s.Volume = s.Volume * 0.1 end
	end
	local sounds = {}
	local function snd(key, vol, pitch, looped)
		local id = CONFIG.Sounds[key]
		if not id then return nil end
		local s = new("Sound", { SoundId = "rbxassetid://" .. id, Volume = vol or 0.6, PlaybackSpeed = pitch or 1, Looped = looped or false }, SoundService)
		s:Play()
		table.insert(sounds, s)
		if not looped then game:GetService("Debris"):AddItem(s, 8) end
		return s
	end

	---------------- the screen: fade, popups, title, SKIP
	local gui = new("ScreenGui", { Name = "GiantCourt", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 470, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 30 }, gui)
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 }, gui)
	local pop = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.24), Size = UDim2.fromScale(0.7, 0.12), BackgroundTransparency = 1,
		Text = "", TextScaled = true, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 1, FontFace = Font.fromEnum(Enum.Font.LuckiestGuy), ZIndex = 12 }, gui)
	local popStroke = new("UIStroke", { Color = Color3.fromRGB(20, 20, 30), Thickness = 3, Transparency = 1 }, pop)
	local popScale = new("UIScale", { Scale = 1 }, pop)
	local title = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.fromScale(0.7, 0.16), BackgroundTransparency = 1,
		Text = h.Name, TextScaled = true, TextColor3 = h.Color, TextTransparency = 1, FontFace = Font.fromEnum(Enum.Font.LuckiestGuy), ZIndex = 12 }, gui)
	local titleStroke = new("UIStroke", { Color = Color3.fromRGB(40, 20, 0), Thickness = 3, Transparency = 1 }, title)
	local Heights = X and X.Heights
	local chanceText = (Heights and Heights.FormatChance(h.Chance) or ("1 in " .. h.Chance)) .. ((Heights and h.Limited) and ("  \u{00B7}  " .. Heights.LimitedText(h)) or "")
	local sub = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.785), Size = UDim2.fromScale(0.6, 0.05), BackgroundTransparency = 1,
		Text = chanceText, TextScaled = true, TextColor3 = Color3.fromRGB(255, 230, 190), TextTransparency = 1, FontFace = Font.fromEnum(Enum.Font.GothamBold), ZIndex = 12 }, gui)
	local subStroke = new("UIStroke", { Color = Color3.fromRGB(30, 20, 10), Thickness = 2, Transparency = 1 }, sub)
	local skip = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -14), Size = UDim2.fromOffset(112, 40), Text = "SKIP  \u{25B6}\u{25B6}",
		TextSize = 18, FontFace = Font.fromEnum(Enum.Font.GothamBold), TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = Color3.fromRGB(20, 20, 26), BackgroundTransparency = 0.2, ZIndex = 25 }, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, skip)
	local popUntil = 0
	local function popup(text, color, dur, big)
		pop.Text = text; pop.TextColor3 = color or Color3.new(1, 1, 1)
		pop.TextTransparency = 0; popStroke.Transparency = 0
		popScale.Scale = big and 1.6 or 1.3
		TweenService:Create(popScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = big and 1.15 or 1 }):Play()
		popUntil = os.clock() + (dur or 0.8)
	end

	---------------- the arena, both teams, your hands and the ball
	local folder = new("Folder", { Name = "GiantCourtStage" }, workspace)
	local plain = (X and X.STAGE_ORIGIN) or V3(4000, 200, 4000)
	local o = plain + V3(0, 0, -900)
	local S = buildCourt(folder, o, C, math.floor(CONFIG.CrowdCount * (mobile and 0.5 or 1)))
	local floorY = S.floorY
	local function W(x, z) return V3(o.X + x, floorY, o.Z + z) end -- a court spot in the world (on the floor)
	local defenders = {}
	for i, d in ipairs(DEFENCE) do
		local P = makePlayer(folder, d.num, d.scale, C.Away, C.AwayTrim, i + 2)
		if P then
			P.cfg = d; P.pos = W(d.start[1], d.start[2]); P.fall = 0; P.lunge = 0; P.phase = rand(0, 6); P.vel = Vector3.zero; P.yaw = math.pi
			P.hand = (i % 2 == 0) and 1 or -1
			defenders[i] = P
		end
	end
	local mates = {}
	for i, m in ipairs(TEAM) do
		local P = makePlayer(folder, m.num, rand(0.98, 1.12), C.Home, C.HomeTrim, i + 7)
		if P then P.cfg = m; P.phase = rand(0, 6); mates[i] = P end
	end
	local skin = (char:FindFirstChild("RightHand") or char:FindFirstChild("Head") or hrp).Color
	local handR = part(folder, V3(0.55, 0.7, 0.55), CF(), skin, Enum.Material.SmoothPlastic)
	local handL = part(folder, V3(0.55, 0.7, 0.55), CF(), skin, Enum.Material.SmoothPlastic)
	local armR = part(folder, V3(0.5, 0.5, 2.2), CF(), skin, Enum.Material.SmoothPlastic)
	local armL = part(folder, V3(0.5, 0.5, 2.2), CF(), skin, Enum.Material.SmoothPlastic)
	local sleeveR = part(folder, V3(0.62, 0.62, 0.5), CF(), C.Home, Enum.Material.Fabric) -- your wristbands
	local sleeveL = part(folder, V3(0.62, 0.62, 0.5), CF(), C.Home, Enum.Material.Fabric)
	local ball = part(folder, V3(1.15, 1.15, 1.15), CF(), C.Ball, Enum.Material.Pebble, Enum.PartType.Ball)
	local seams = {}
	for _, rot in ipairs({ A(0, 0, 0), A(0, math.pi / 2, 0), A(0, 0, math.pi / 2) }) do
		local seam = part(folder, V3(0.03, 1.17, 1.17), CF(), Color3.fromRGB(25, 20, 18), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		table.insert(seams, { seam = seam, rot = rot })
	end

	Lighting.ClockTime = 0; Lighting.Brightness = 0; Lighting.GlobalShadows = true; Lighting.ExposureCompensation = 0.3
	Lighting.Ambient = Color3.fromRGB(120, 116, 112); Lighting.OutdoorAmbient = Color3.fromRGB(80, 78, 76); Lighting.FogEnd = 100000
	if atmo then atmo.Density = 0; atmo.Haze = 0; atmo.Glare = 0 end
	local bloom = new("BloomEffect", { Name = "GiantCourtBloom", Intensity = 0.4, Size = 24, Threshold = 1.6 }, Lighting)
	local grade = new("ColorCorrectionEffect", { Name = "GiantCourtGrade", Contrast = 0.1, Saturation = 0.12 }, Lighting)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 78
	local crowdLoop = snd("Crowd", 0.18, 1, true)

	---------------- your route through the defence (worked out once)
	-- for each defender: where you start the move (in front of him), and where you come out past him
	local SEG, START = 1.75, 1.2
	local startPos = W(-5, -25)
	local legs = {}
	local from = W(-4, -18)
	for i, d in ipairs(DEFENCE) do
		local meet = W(d.meet[1], d.meet[2])
		local dir = unit(flat(meet - from))
		local right = V3(-dir.Z, 0, dir.X) -- your right as you drive
		local approach = meet - dir * 1.9
		local escape = d.fake -- he bites to his right (your left), you go to your right - and the other way round
		local exit = meet + dir * 2.6 + right * escape * 2.3
		legs[i] = { from = from, approach = approach, meet = meet, dir = dir, right = right, escape = escape, exit = exit }
		from = exit
	end
	local lanePos = W(0, 23.4)
	local RUN_END = START + #legs * SEG
	local JUMP0, SLAM, DOWN, TURN, TITLE, END = RUN_END + 0.8, RUN_END + 1.45, RUN_END + 1.95, RUN_END + 2.4, RUN_END + 2.9, RUN_END + 5.2
	local EYE = 4.6
	local finished = false
	local function stop() finished = true end
	local skipConn = skip.Activated:Connect(stop)
	ContextActionService:BindActionAtPriority("GiantCourtSkip", function(_, state)
		if state == Enum.UserInputState.Begin then stop() end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX)
	local diedConn = hum.Died:Connect(stop)
	local charConn = player.CharacterRemoving:Connect(stop)

	local st = 0
	local fired = {}
	local function once(k) if fired[k] then return false end; fired[k] = true; return true end
	local shakeT = -10
	local cheer = 0
	local me = startPos -- you, on the floor
	local look = V3(0, 0, 1) -- where you look (smoothed)
	local benchJump = 0
	while not finished do
		local dt = RunService.RenderStepped:Wait()
		local speed = 1
		for i = 1, #legs do
			local b = START + (i - 1) * SEG + 1.05
			if st > b - 0.12 and st < b + 0.25 then speed = CONFIG.SlowMotion end
		end
		if st > SLAM - 0.2 and st < SLAM + 0.25 then speed = CONFIG.SlowMotion end
		st += dt * speed
		if st >= END then break end

		---- you: where you are, where you look
		local yawSpin, pitch, roll, eyeY = 0, -0.05, 0, EYE
		local escSide = 1 -- which side you go past him (your right = 1)
		local ballSide = 1 -- which hand the ball is in (your right = 1)
		local dribble = true
		local target = S.rim
		local cur -- the current leg
		if st < START then
			me = startPos:Lerp(legs[1].from, smooth(st / START))
			target = legs[1].meet
		elseif st < RUN_END then
			local i = math.floor((st - START) / SEG) + 1
			local u = (st - START) - (i - 1) * SEG
			local L = legs[i]
			cur = i
			escSide = L.escape
			target = L.meet + V3(0, 3, 0)
			if u < 0.85 then
				me = L.from:Lerp(L.approach, smooth(u / 0.85))
				ballSide = -escSide -- the ball's on the side you'll fake to
			elseif u < 1.3 then
				local k = smooth((u - 0.85) / 0.45)
				me = L.approach + L.dir * 0.3 * k - L.right * escSide * 0.5 * k
				local move = DEFENCE[i].move
				if move == "CROSSOVER" or move == "HESI" then
					ballSide = k < 0.5 and -escSide or escSide
					if move == "HESI" then eyeY = EYE - 0.35 * math.sin(k * math.pi); pitch = -0.12 * math.sin(k * math.pi) end
				elseif move == "SPIN MOVE" then
					yawSpin = escSide * k * math.pi * 2; ballSide = escSide
				elseif move == "BEHIND THE BACK" then
					ballSide = k < 0.5 and -escSide or escSide
					roll = 0.08 * math.sin(k * math.pi) * escSide
				elseif move == "STEP BACK" then
					me = me - L.dir * 1.4 * math.sin(k * math.pi); ballSide = escSide
				end
				if once("move" .. i) then popup(move .. "!", Color3.fromRGB(255, 220, 120), 0.5) end
				if u > 1.0 and once("squeak" .. i) then snd("Squeak", 0.7, rand(0.95, 1.1)) end
			else
				local k = smooth((u - 1.3) / 0.45)
				local p0 = L.approach + L.dir * 0.3 - L.right * escSide * 0.5
				me = p0:Lerp(L.exit, k)
				ballSide = escSide
				target = (legs[i + 1] and legs[i + 1].meet or S.rim) + V3(0, 3, 0)
			end
			-- the ankle break
			local P = defenders[i]
			if P then
				P.lunge = u >= 0.85 and smooth((u - 0.85) / 0.25) or 0
				if u >= 1.05 then
					P.fall = smooth((u - 1.05) / 0.35)
					if once("ankles" .. i) then
						popup("ANKLES!", Color3.fromRGB(255, 90, 80), 0.75, true)
						snd("Ooh", 0.55, rand(0.95, 1.08)); cheer = 1; benchJump = 1
						task.delay(0.35, function() if not finished then snd("Thud", 0.55, rand(0.9, 1.1)) end end)
					end
				end
			end
		elseif st < JUMP0 then
			local k = smooth((st - RUN_END) / (JUMP0 - RUN_END))
			me = legs[#legs].exit:Lerp(lanePos, k)
			if st > JUMP0 - 0.25 then dribble = false end
			if once("lane") then snd("Whoosh", 0.4, 0.8); popup("NOBODY LEFT", Color3.fromRGB(255, 255, 255), 0.7) end
		elseif st < DOWN then
			dribble = false
			local k = clamp01((st - JUMP0) / (SLAM - JUMP0))
			me = lanePos:Lerp(W(0, 25.4), smooth(k))
			eyeY = lerp(EYE, 10.9, math.sin(math.min(1, k * 1.15) * math.pi / 2))
			pitch = lerp(-0.05, -0.38, smooth(k))
			if st >= SLAM then eyeY = lerp(10.9, 10.3, smooth((st - SLAM) / (DOWN - SLAM))); pitch = -0.45 end
		else
			dribble = false
			me = W(0, 25.2)
			eyeY = lerp(10.3, EYE, smooth((st - DOWN) / 0.35))
			target = W(0, 0) + V3(0, 3, 0) -- turn round to look back at the court
			pitch = lerp(-0.4, -0.12, smooth((st - DOWN) / (TURN - DOWN)))
		end
		-- look where you're going: smoothly towards the man in front of you, then the next one, then the rim
		local wantLook = unit(flat(target - me))
		if st >= DOWN then
			-- turn round (through your right) to look back up the court at the defence on the floor
			local a = math.pi * smooth((st - DOWN) / (TURN - DOWN))
			look = V3(math.sin(a), 0, math.cos(a))
		else
			look = unit(look:Lerp(wantLook, math.min(1, dt * 7)))
		end
		local running = st < JUMP0
		local bob = running and math.sin(st * 14) * 0.06 or 0
		local eye = me + V3(0, eyeY + bob, 0)
		local camCF = CFrame.lookAt(eye, eye + look) * A(0, yawSpin, 0) * A(pitch, 0, roll)
		local since = st - shakeT
		if not reduced and since < 0.4 then
			local s = (1 - since / 0.4) ^ 2 * CONFIG.ShakeStuds
			camCF = camCF * CF(rand(-s, s), rand(-s, s), 0)
		end
		camera.CFrame = camCF

		---- the ball and your hands
		local ballPos, rHand, lHand
		if dribble then
			local hx = 0.85 * ballSide
			local hand = camCF * V3(hx, -1.3, -2.0)
			local dribbleRate = 2.6
			local u = (st * dribbleRate) % 1
			local floorPt = camCF * V3(hx * 0.9, 0, -2.3)
			local low = floorY + 0.58
			local y = low + (hand.Y - 0.55 - low) * math.abs(math.cos(math.pi * u))
			ballPos = V3(floorPt.X, y, floorPt.Z)
			if math.abs(u - 0.5) < 0.04 and once("b" .. math.floor(st * dribbleRate)) then snd("Dribble", 0.45, rand(0.95, 1.05)) end
			rHand = camCF * V3(0.85, -1.3 + (ballSide == 1 and 0 or -0.2), -2.0)
			lHand = camCF * V3(-0.85, -1.3 + (ballSide == -1 and 0 or -0.2), -2.0)
		else
			local k = clamp01((st - (JUMP0 - 0.25)) / (SLAM - (JUMP0 - 0.25)))
			local p
			if dunk == "TWO-HAND" then
				p = V3(0, -0.9, -1.6):Lerp(V3(0, 1.7, -1.2), smooth(k / 0.8))
			elseif dunk == "TOMAHAWK" then
				p = V3(0.5, -0.8, -1.6):Lerp(V3(0.6, 2.4, 0.4), smooth(k / 0.85))
			elseif dunk == "WINDMILL" then
				local th = -math.pi / 2 - smooth(k) * math.pi * 1.85
				p = V3(1.4 * math.cos(th) + 0.3, 1.5 * math.sin(th) + 0.1, -1.7)
			else -- EASTBAY: through the legs and back up the other side
				if k < 0.45 then p = V3(0.4, -0.9, -1.5):Lerp(V3(0, -3.4, -0.6), smooth(k / 0.45))
				elseif k < 0.65 then p = V3(0, -3.4, -0.6):Lerp(V3(-0.8, -1.4, -1.5), smooth((k - 0.45) / 0.2))
				else p = V3(-0.8, -1.4, -1.5):Lerp(V3(-0.3, 1.5, -1.3), smooth((k - 0.65) / 0.35)) end
			end
			ballPos = camCF * p
			if st >= SLAM - 0.08 then
				local s = clamp01((st - (SLAM - 0.08)) / 0.1)
				local through = clamp01((st - SLAM) / 0.3)
				ballPos = ballPos:Lerp(S.rim + V3(0, 0.3, 0), smooth(s)) - V3(0, 1.9 * through, 0)
				if st > SLAM + 0.3 then
					ballPos = S.rim + V3(0, -1.6 - (st - SLAM - 0.3) * 9, -0.6)
					if ballPos.Y < floorY + 0.58 then ballPos = V3(ballPos.X, floorY + 0.58, ballPos.Z) end
				end
			end
			local twoHands = dunk == "TWO-HAND" or k < 0.2
			rHand = ballPos + camCF:VectorToWorldSpace(V3(0.45, 0.05, 0.2))
			lHand = twoHands and ballPos + camCF:VectorToWorldSpace(V3(-0.45, 0.05, 0.2)) or camCF * V3(-0.9, -1.5, -1.8)
			if st >= SLAM then rHand = S.rim + V3(0.35, 0.25, -0.7); lHand = twoHands and S.rim + V3(-0.35, 0.25, -0.7) or lHand end
			if st >= DOWN then rHand = camCF * V3(0.8, -1.6, -1.6); lHand = camCF * V3(-0.8, -1.6, -1.6) end
		end
		local function armCF(hand, shoulderOff)
			local shoulder = camCF * shoulderOff
			return CF((hand + shoulder) / 2, hand), (hand - shoulder).Magnitude, CF(hand:Lerp(shoulder, 0.18), hand)
		end
		local acfR, lenR, wristR = armCF(rHand, V3(0.9, -1.9, 0.2))
		local acfL, lenL, wristL = armCF(lHand, V3(-0.9, -1.9, 0.2))
		armR.Size = V3(0.5, 0.5, math.max(0.5, lenR)); armL.Size = V3(0.5, 0.5, math.max(0.5, lenL))
		local spin = A(st * 6, 0, st * 2)
		local parts = { ball, handR, handL, armR, armL, sleeveR, sleeveL }
		local cfs = { CF(ballPos) * spin, CF(rHand) * camCF.Rotation, CF(lHand) * camCF.Rotation, acfR, acfL, wristR, wristL }
		for _, sm in ipairs(seams) do table.insert(parts, sm.seam); table.insert(cfs, CF(ballPos) * spin * sm.rot) end

		---- the defence: every man shifts with the ball; the one on you closes out, bites and goes down
		for i, P in pairs(defenders) do
			local d = P.cfg
			local L = legs[i]
			local legStart = START + (i - 1) * SEG
			local goal
			if P.fall > 0 then
				goal = P.pos -- (where he went down)
			elseif st >= legStart then
				-- closing out: he gets to his spot, then mirrors you and bites on the fake
				local u = st - legStart
				local spot = L.meet:Lerp(L.meet + (me - L.meet) * 0.15, 0.5)
				goal = flat(spot) + V3(0, floorY, 0)
				goal += L.right * (-L.escape) * 1.7 * P.lunge -- bites the wrong way
				if u < 0.75 then goal = P.pos:Lerp(goal, math.min(1, dt * 7)) end
			else
				-- in the set: sag towards the ball side, a step in front of his man (help defence)
				local home = W(d.start[1], d.start[2])
				local toBall = flat(me - home)
				goal = home + unit(toBall) * math.min(2.2, toBall.Magnitude * 0.12) + V3(math.sin(st * 1.3 + P.phase) * 0.4, 0, 0)
				if st >= legStart - 1.0 then goal = home:Lerp(L.meet, smooth((st - (legStart - 1.0)) / 1.0)) end -- he starts closing out early
			end
			local before = P.pos
			if P.fall == 0 then P.pos = before:Lerp(goal, math.min(1, dt * 9)) end
			local v = (P.pos - before) / math.max(dt, 1e-3)
			-- face you (frozen once he starts falling)
			if P.fall == 0 then
				local f = flat(me - P.pos)
				if f.Magnitude > 0.1 then P.yaw = math.atan2(-f.X, -f.Z) end
			end
			local slide = math.clamp(v.Magnitude / 6, 0, 1)
			if math.floor(st * 1.5 + P.phase) % 2 == 0 then P.hand = 1 else P.hand = -1 end
			local base = CF(P.pos) * A(0, P.yaw, 0)
			local fall = P.fall
			local rootCF = base * A(fall * 1.25, 0, d.fake * fall * 0.5) * A(0, 0, d.fake * 0.25 * P.lunge * (1 - fall))
			P.pose(rootCF, poseLerp(guardPose(st, P.phase, slide, P.hand), FALLEN, fall), floorY)
		end
		---- your team-mates: spaced out, cutting, calling for it; they go wild on the dunk
		benchJump = math.max(0, benchJump - dt * 1.2)
		for _, P in pairs(mates) do
			local m = P.cfg
			local drift = math.sin(st * 0.7 + P.phase) * 0.5 + 0.5
			local pos = W(m.spot[1] + m.drift[1] * drift, m.spot[2] + m.drift[2] * drift)
			local f = flat(me - pos)
			local yaw = math.atan2(-f.X, -f.Z)
			local celebrating = st >= SLAM
			local lift = celebrating and math.max(0, math.sin(st * 9 + P.phase)) * 1.4 or 0
			P.pose(CF(pos) * A(0, yaw, 0), celebrating and cheerPose(st, P.phase) or readyPose(st, P.phase), floorY, lift)
		end

		---- the dunk moment
		if st >= SLAM and once("slam") then
			snd("Clang", 0.7, 0.9); snd("Boom", 0.55, 1.1); snd("Swish", 0.8, 1); snd("Hoop", 0.6, 1)
			if crowdLoop then crowdLoop.Volume = 0.6 end
			snd("Crowd", 0.7, 1.05)
			flash.BackgroundTransparency = reduced and 0.85 or 0.55
			TweenService:Create(flash, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			popup(dunk .. "!", Color3.fromRGB(255, 170, 60), 1.2, true)
			shakeT = st; cheer = 1.6
			S.score.Text = "HOME 100  -  99 AWAY   Q4 0:07"
		end
		local rimK = st >= SLAM and math.max(0, 1 - (st - SLAM) / 0.7) or 0
		for _, r in ipairs(S.rimParts) do
			table.insert(parts, r.part); table.insert(cfs, r.base * CF(0, -0.18 * rimK * math.sin((st - SLAM) * 50), 0))
		end
		local netK = st >= SLAM and math.max(0, 1 - (st - SLAM) / 0.9) or 0
		for j, n in ipairs(S.net) do
			local sway = V3(math.sin(st * 30 + j) * 0.25 * netK, -0.4 * netK, math.cos(st * 27 + j) * 0.25 * netK)
			local b = n.bottom + sway
			table.insert(parts, n.part); table.insert(cfs, CF((n.top + b) / 2, b))
		end
		cheer = math.max(0, cheer - dt * 0.6)
		for _, c in ipairs(S.crowd) do
			local up = math.max(0, math.sin(st * 9 + c.phase)) * 0.6 * math.min(1, cheer)
			local bcf = c.base * CF(0, up, 0)
			table.insert(parts, c.part); table.insert(cfs, bcf)
			table.insert(parts, c.head); table.insert(cfs, bcf * CF(0, 1.3, 0))
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)

		---- screen
		black.BackgroundTransparency = smooth(st / 0.6)
		if st > END - 0.45 then black.BackgroundTransparency = 1 - smooth((st - (END - 0.45)) / 0.45) end
		if os.clock() > popUntil then pop.TextTransparency = math.min(1, pop.TextTransparency + dt * 5); popStroke.Transparency = pop.TextTransparency end
		local tk = smooth((st - TITLE) / 0.5)
		title.TextTransparency = 1 - tk; titleStroke.Transparency = 1 - tk
		sub.TextTransparency = 1 - smooth((st - TITLE - 0.3) / 0.5); subStroke.Transparency = sub.TextTransparency
		if st >= TITLE and once("title") then if X and X.sfx then X.sfx("fanfare", 0.45, 1) end end
	end

	---------------- cleanup
	skipConn:Disconnect(); diedConn:Disconnect(); charConn:Disconnect()
	pcall(function() ContextActionService:UnbindAction("GiantCourtSkip") end)
	black.BackgroundTransparency = 0
	pop.Visible = false; title.Visible = false; sub.Visible = false; skip.Visible = false
	folder:Destroy(); bloom:Destroy(); grade:Destroy()
	for k, v in pairs(light) do Lighting[k] = v end
	if atmo and atmoWas then for k, v in pairs(atmoWas) do atmo[k] = v end end
	for _, e in ipairs(effectsOff) do if e.Parent then e.Enabled = true end end
	for s, v in pairs(ducked) do if s.Parent then s.Volume = v end end
	for _, s in ipairs(sounds) do if s.Parent then TweenService:Create(s, TweenInfo.new(0.4), { Volume = 0 }):Play(); game:GetService("Debris"):AddItem(s, 0.5) end end
	camera.CFrame = camWas.CF; camera.Focus = camWas.Focus
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = camWas.Fov
	local nowChar = player.Character
	local nowHum = nowChar and nowChar:FindFirstChildOfClass("Humanoid")
	camera.CameraSubject = nowHum or camWas.Subject
	if hrp.Parent then hrp.Anchored = anchoredWas end
	for _, g in ipairs(hiddenGuis) do if g.Parent then g.Enabled = true end end
	local fade = TweenService:Create(black, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	fade:Play(); fade.Completed:Wait()
	gui:Destroy()
	playing = false
	return true
end

return M
