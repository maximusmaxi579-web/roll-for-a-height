--[[ ArcReveal - Arc Gurren Lagann's 20-second galaxy cutscene (plays when you roll Arc Gurren Lagann).

  No dialogue or captions: the camera, movement and sound tell it. Your own avatar floats in a field of neon galaxies
  (cyan left, gold above, an orange core in the middle, red / violet / white on the right), turns to a blinking blue-white
  star, launches through an electric-blue ring, races through rock fragments and colour trails, banks under a green
  streak and blooms to white with one deep impact. From the white, the galaxy field returns - and the Arc Gurren Lagann
  flight form sweeps across it - then it dissolves back to the lobby behind you and hands you control.

    0-4 s    Opening   behind you, nearly still; the star blinks twice and you turn to it
    4-7 s    Launch    over the shoulder, blue light on your face, the star flares, the hum cuts, the ring opens, you shoot off
    7-13 s   Flight    close behind, trails and tumbling rocks; a big rock wipes the lens and the camera comes alongside
    13-16 s  Core      a green-white streak, you bank under it, silhouette on the core, bloom to white + impact
    16-20 s  Reveal    white, the galaxy field again, a blue trail curls off your hand, the Arc flight form flies by,
                       dissolve to the lobby (the camera behind you) and control comes back at 20 s

  Everything is built on this client only, far from the map (workspace.ArcRevealStage). Your real character is held
  still, and the camera, controls, UI, lighting, sky and sounds are all put back afterwards (also on Skip, death or
  respawn). Skip returns you straight to the lobby view with full control.
  Models: your avatar (from your HumanoidDescription), ReplicatedStorage.ArcGurrenFlightModel.
  Sounds: ids already used (and loading) elsewhere in this game.

  API: ArcReveal.play(h) (RollClient), .Cancel(), .IsPlaying(), .Preview(t) / .PreviewCleanup() (Studio, Edit mode) ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local M = {}
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local I = CFrame.identity
local UP = V3(0, 1, 0)

---------------------------------------------------------------- CONFIG (edit freely)
local CONFIG = {
	Duration = 20,
	Origin = V3(-8000, 2500, 8000), -- where the stage is built (far from the map)
	Speed = 240,                    -- flight speed (studs / s)
	StarDistance = 2750,            -- how far away the destination star is
	AvatarHeight = 5.5,             -- your avatar's height in the scene (studs)
	Volume = 1,
	Sounds = { -- free Roblox audio already used by the other cutscenes (they load)
		Hum = 136758740736300,      -- electric buzz: the rising hum
		Whoosh = 12222095,          -- rocket whoosh: the launch, the big rock, the flyby
		Boom = 9117876706,          -- boom
		Artillery = 9113169432,     -- deep booms: the impact
		Wind = 81404060588532,      -- howling wind: the rush of the flight
		Riser = 94077390731779,     -- cinematic riser: into the push-in and into the white
		Shimmer = 9116418035,       -- falling shimmer: the ring, the reveal
		Zap = 115842676995967,      -- laser zap: the star's blinks, the ring, the green streak
	},
	Cues = { -- { at (s), sound, volume, pitch, stop after (s, optional) }
		{ 1.2, "Zap", 0.10, 2.6 }, { 2.4, "Zap", 0.14, 2.6 },
		{ 4.0, "Riser", 0.32, 0.8, 1.25 },
		{ 5.5, "Zap", 0.5, 0.9 }, { 5.5, "Shimmer", 0.45, 1.25 },
		{ 5.9, "Whoosh", 0.75, 0.9, 1.4 }, { 5.9, "Boom", 0.4, 1.4 },
		{ 9.55, "Whoosh", 0.9, 1.5, 0.7 },
		{ 13.25, "Zap", 0.45, 1.35 }, { 13.25, "Whoosh", 0.6, 1.9, 0.6 },
		{ 14.0, "Riser", 0.6, 1.0 },
		{ 16.0, "Boom", 1.0, 0.5 }, { 16.0, "Artillery", 0.85, 0.62 },
		{ 16.7, "Shimmer", 0.4, 0.75 },
		{ 17.1, "Whoosh", 0.55, 0.65, 1.6 },
		{ 19.1, "Shimmer", 0.25, 1.1 },
		-- the near-miss meteors
		{ 7.95, "Whoosh", 0.5, 0.7, 0.6 }, { 9.3, "Whoosh", 0.45, 0.8, 0.6 }, { 11.05, "Whoosh", 0.55, 0.75, 0.6 }, { 12.45, "Whoosh", 0.5, 0.7, 0.6 },
	},
	Colors = {
		Star = Color3.fromRGB(205, 232, 255), Blue = Color3.fromRGB(40, 140, 255), Ring = Color3.fromRGB(60, 170, 255),
		Green = Color3.fromRGB(110, 255, 150), Rock = Color3.fromRGB(104, 102, 98), RockNear = Color3.fromRGB(150, 147, 141),
	},
	-- { centre (relative to the stage, camera looks along -Z), radius, inner colour, outer colour, tilt X, tilt Z (degrees), arms }
	Galaxies = {
		{ V3(-430, -20, -470), 150, Color3.fromRGB(200, 250, 255), Color3.fromRGB(30, 215, 255), 58, -18, 3 },  -- cyan, left
		{ V3(-110, 240, -720), 95, Color3.fromRGB(255, 248, 200), Color3.fromRGB(255, 195, 50), 62, 25, 2 },   -- gold, above
		{ V3(40, 40, -660), 75, Color3.fromRGB(255, 235, 170), Color3.fromRGB(255, 110, 25), 40, 10, 2 },      -- orange core
		{ V3(250, 130, -610), 110, Color3.fromRGB(255, 200, 205), Color3.fromRGB(255, 45, 70), 55, 30, 3 },    -- red
		{ V3(370, -50, -520), 140, Color3.fromRGB(240, 210, 255), Color3.fromRGB(165, 65, 255), 60, -25, 3 },  -- violet
		{ V3(190, -180, -720), 85, Color3.new(1, 1, 1), Color3.fromRGB(215, 220, 255), 50, 15, 2 },           -- white
	},
	-- meteors: { start (s), seconds, from, to, size, "field" (fixed in the galaxy field) or "path" (around you while
	-- flying: x = right, y = up, z = ahead of you) }
	Meteors = {
		{ 1.6, 1.4, V3(-300, 190, -560), V3(60, 60, -470), 7, "field" },
		{ 3.1, 1.1, V3(320, 230, -640), V3(80, 120, -560), 5, "field" },
		{ 7.6, 0.9, V3(70, 30, 260), V3(-50, -12, -30), 3.2, "path" },
		{ 9.0, 0.8, V3(-60, 28, 230), V3(35, -10, -40), 2.6, "path" },
		{ 10.8, 0.7, V3(45, -20, 200), V3(-24, 14, -30), 3.6, "path" },
		{ 12.1, 0.8, V3(-80, -30, 260), V3(40, 18, -40), 4, "path" },
		{ 17.4, 1.5, V3(-320, 210, -620), V3(-40, 70, -500), 6, "field" },
		{ 18.6, 1.2, V3(340, 160, -560), V3(140, 60, -480), 5, "field" },
	},
	TrailColors = { Color3.fromRGB(30, 215, 255), Color3.fromRGB(165, 65, 255), Color3.fromRGB(255, 45, 70),
		Color3.fromRGB(255, 195, 50), Color3.fromRGB(255, 110, 25), Color3.fromRGB(60, 120, 255) },
}
M.CONFIG = CONFIG

---------------------------------------------------------------- helpers
local function clamp01(x) return math.clamp(x, 0, 1) end
local function smooth(x) x = clamp01(x); return x * x * (3 - 2 * x) end
local function seg(t, a, b) return smooth((t - a) / (b - a)) end
local function expo(x) x = clamp01(x); return x >= 1 and 1 or 1 - 2 ^ (-10 * x) end -- exponential ease-out
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function part(parent, size, cf, color, mat, shape)
	local p = new("Part", { Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.Neon, Anchored = true,
		CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, parent)
	if shape then p.Shape = shape end
	return p
end
local function beam(parent, a0, a1, w0, w1, color, transp)
	return new("Beam", { Attachment0 = a0, Attachment1 = a1, Width0 = w0, Width1 = w1, Color = ColorSequence.new(color),
		Transparency = NumberSequence.new(transp), LightEmission = 1, LightInfluence = 0, FaceCamera = true, Segments = 1 }, parent)
end

---------------------------------------------------------------- your avatar, posed from code
-- The copy is built from your HumanoidDescription (so a worn suit or a hidden avatar doesn't matter), sized to
-- CONFIG.AvatarHeight, and every part is anchored: each frame its joints are solved outward from the root
-- (forward kinematics), so it can fly at full speed without the physics joints stretching.
local function makeAvatar(parentFolder)
	local player = Players.LocalPlayer
	local desc
	if player and player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then pcall(function() desc = hum:GetAppliedDescription() end) end
	end
	if not desc then -- (no player, e.g. the Studio preview: a plain grey avatar)
		desc = Instance.new("HumanoidDescription")
		local g = Color3.fromRGB(163, 162, 165)
		desc.HeadColor, desc.TorsoColor, desc.LeftArmColor, desc.RightArmColor, desc.LeftLegColor, desc.RightLegColor = g, g, g, g, g, g
	end
	local ok, model = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15) end)
	if not ok or not model then
		ok, model = pcall(function() return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15) end)
		if not ok or not model then return nil end
	end
	model.Name = "You"
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		pcall(function() hum.EvaluateStateMachine = false end)
		hum.RequiresNeck = false; hum.BreakJointsOnDeath = false
		local an = hum:FindFirstChildOfClass("Animator"); if an then an:Destroy() end
	end
	for _, d in ipairs(model:GetDescendants()) do if d:IsA("LuaSourceContainer") or d:IsA("Sound") then d:Destroy() end end
	model:PivotTo(CF(CONFIG.Origin))
	local _, size = model:GetBoundingBox()
	if size.Y > 0.1 then pcall(function() model:ScaleTo(model:GetScale() * CONFIG.AvatarHeight / size.Y) end) end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then model:Destroy(); return nil end
	-- every joint as "a * ca * T = b * cb"
	local links = {}
	for _, j in ipairs(model:GetDescendants()) do
		if (j:IsA("Motor6D") or j:IsA("Weld")) and j.Part0 and j.Part1 then
			table.insert(links, { a = j.Part0, b = j.Part1, ca = j.C0, cb = j.C1, name = j:IsA("Motor6D") and j.Name or nil })
		elseif j:IsA("AnimationConstraint") or j:IsA("RigidConstraint") then
			local a0, a1 = j.Attachment0, j.Attachment1
			if a0 and a1 and a0.Parent and a1.Parent and a0.Parent:IsA("BasePart") and a1.Parent:IsA("BasePart") then
				table.insert(links, { a = a0.Parent, b = a1.Parent, ca = a0.CFrame, cb = a1.CFrame, name = j:IsA("AnimationConstraint") and j.Name or nil })
			end
		elseif j:IsA("WeldConstraint") and j.Part0 and j.Part1 then
			table.insert(links, { a = j.Part0, b = j.Part1, ca = I, cb = j.Part1.CFrame:Inverse() * j.Part0.CFrame })
		end
	end
	local known, order, progress = { [root] = true }, {}, true
	while progress do
		progress = false
		for _, l in ipairs(links) do
			if not l.used then
				if known[l.a] and not known[l.b] then l.used, l.dir = true, 1; known[l.b] = true; table.insert(order, l); progress = true
				elseif known[l.b] and not known[l.a] then l.used, l.dir = true, -1; known[l.a] = true; table.insert(order, l); progress = true
				elseif known[l.a] and known[l.b] then l.used = true end
			end
		end
	end
	for _, j in ipairs(model:GetDescendants()) do
		if j:IsA("JointInstance") or j:IsA("Constraint") or j:IsA("WeldConstraint") then j:Destroy() end
	end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false end
	end
	root.Transparency = 1
	model.Parent = parentFolder
	local av = { model = model, root = root, order = order,
		head = model:FindFirstChild("Head"), hand = model:FindFirstChild("LeftHand"), rhand = model:FindFirstChild("RightHand") }
	function av:pose(rootCF, pose)
		self.root.CFrame = rootCF
		for _, l in ipairs(self.order) do
			local T = (l.name and pose[l.name]) or I
			if l.dir == 1 then l.b.CFrame = l.a.CFrame * l.ca * T * l.cb:Inverse()
			else l.a.CFrame = l.b.CFrame * l.cb * T:Inverse() * l.ca:Inverse() end
		end
	end
	return av
end

-- joint poses (R15 joint names; rotations in the joint's frame)
local function D(x, y, z) return A(rad(x or 0), rad(y or 0), rad(z or 0)) end
local FLOAT = { -- drifting in space: arms loose and a little out, one knee bent
	RightShoulder = D(40, 0, 14), LeftShoulder = D(40, 0, -14), RightElbow = D(38), LeftElbow = D(44),
	RightHip = D(4, 0, 4), LeftHip = D(10, 0, -4), RightKnee = D(-10), LeftKnee = D(-26), Neck = D(-4),
}
local FLY = { -- the dive forward: right arm reaching ahead, left hand trailing at the side, legs long behind
	RightShoulder = D(150, 0, -26), RightElbow = D(10), LeftShoulder = D(-18, 0, -14), LeftElbow = D(10), LeftWrist = D(-20),
	RightHip = D(-6, 0, 3), LeftHip = D(-2, 0, -3), RightKnee = D(-14), LeftKnee = D(-6), Neck = D(40), Waist = D(-8),
}
local REVEAL = { -- floating again, the left hand lifted (the blue trail curls off it)
	RightShoulder = D(30, 0, 14), LeftShoulder = D(70, -35, 0), RightElbow = D(30), LeftElbow = D(60), LeftWrist = D(-10),
	RightHip = D(4, 0, 4), LeftHip = D(10, 0, -4), RightKnee = D(-10), LeftKnee = D(-24), Neck = D(-2),
}
local function blend(p1, p2, w)
	local out = {}
	for k, v in pairs(p1) do out[k] = v:Lerp(p2[k] or I, w) end
	for k, v in pairs(p2) do if not out[k] then out[k] = I:Lerp(v, w) end end
	return out
end

---------------------------------------------------------------- the stage
local function buildStage(folder, R)
	local O = CONFIG.Origin
	local C = CONFIG.Colors
	local rnd = Random.new(7)
	R.twinkle = {}
	local function twinkleStar(pos, size, color)
		local p = part(folder, V3(size, size, size), CF(pos), color, nil, Enum.PartType.Ball)
		table.insert(R.twinkle, { p = p, ph = rnd:NextNumber(0, 6.28), sp = rnd:NextNumber(1.5, 4.5), base = rnd:NextNumber(0, 0.3) })
	end
	-- the galaxies: glowing spiral arms and rings drawn with beams, a neon core and a soft halo
	for _, g in ipairs(CONFIG.Galaxies) do
		local centre, r, inner, outer, tx, tz, arms = O + g[1], g[2], g[3], g[4], g[5], g[6], g[7]
		local frame = CFrame.lookAt(centre, O) * A(rad(tx), 0, rad(tz))
		local anchor = part(folder, V3(1, 1, 1), frame, inner); anchor.Transparency = 1
		-- smooth curves from few beams: each attachment points along the curve (its X axis), and CurveSize0/1
		-- pull the beam into a Bezier between neighbours (Roblox stops drawing past ~2,500 beams, so fewer, curved ones)
		local function att(pos, tangent)
			local x = tangent.Unit
			return new("Attachment", { CFrame = CFrame.fromMatrix(pos, x, V3(0, 0, 1):Cross(x)) }, anchor)
		end
		local function curved(p, q, len, w0, w1, c0, c1, tr)
			local b = new("Beam", { Attachment0 = p, Attachment1 = q, Width0 = w0, Width1 = w1, CurveSize0 = len, CurveSize1 = len,
				Color = ColorSequence.new(c0, c1), Transparency = NumberSequence.new(tr[1], tr[2]), LightEmission = 1, LightInfluence = 0,
				FaceCamera = true, Segments = 20 }, anchor)
			return b
		end
		local SEGS = 12
		for arm = 0, arms - 1 do
			local base = arm * 2 * math.pi / arms
			local function at(u)
				local rr = r * (0.1 + 0.9 * u)
				local ang = base + u * 2.7 * math.pi
				local pos = V3(math.cos(ang) * rr, math.sin(ang) * rr, 0)
				local d = V3(math.cos(ang), math.sin(ang), 0) * (0.9 * r) + V3(-math.sin(ang), math.cos(ang), 0) * (rr * 2.7 * math.pi)
				return pos, d
			end
			local prev, prevU
			for i = 0, SEGS do
				local u = i / SEGS
				local pos, d = at(u)
				local a = att(pos, d)
				if prev then
					local len = d.Magnitude * (u - prevU) / 3
					local w0, w1 = r * 0.17 * (1 - 0.72 * prevU), r * 0.17 * (1 - 0.72 * u)
					curved(prev, a, len, w0, w1, inner:Lerp(outer, math.min(1, prevU * 1.4)), inner:Lerp(outer, math.min(1, u * 1.4)),
						{ 0.12 + 0.62 * prevU, 0.12 + 0.62 * u })
				end
				prev, prevU = a, u
			end
		end
		for _, ring in ipairs({ { 0.42, 0.045, 0.35 }, { 0.78, 0.03, 0.55 } }) do
			local RR = r * ring[1]
			local K = 12
			local len = 4 / 3 * math.tan(2 * math.pi / K / 4) * RR
			local atts = {}
			for i = 0, K - 1 do
				local ang = i / K * 2 * math.pi
				atts[i] = att(V3(math.cos(ang) * RR, math.sin(ang) * RR, 0), V3(-math.sin(ang), math.cos(ang), 0))
			end
			for i = 0, K - 1 do
				curved(atts[i], atts[(i + 1) % K], len, r * ring[2], r * ring[2], outer, outer, { ring[3], ring[3] })
			end
		end
		part(folder, V3(1, 1, 1) * r * 0.24, CF(centre), inner, nil, Enum.PartType.Ball)
		local halo = part(folder, V3(1, 1, 1) * r * 0.55, CF(centre), outer, nil, Enum.PartType.Ball); halo.Transparency = 0.78
		-- small stars scattered around the galaxy, twinkling
		for _ = 1, 90 do
			local ang = rnd:NextNumber(0, 2 * math.pi)
			local rr = r * rnd:NextNumber(0.3, 1.8)
			local off = (frame.RightVector * math.cos(ang) + frame.UpVector * math.sin(ang)) * rr + frame.LookVector * rnd:NextNumber(-0.4, 0.4) * r
			twinkleStar(centre + off, rnd:NextNumber(2.4, 6.0), Color3.new(1, 1, 1):Lerp(outer, rnd:NextNumber(0.05, 0.6)))
		end
	end
	-- small stars between the galaxies (nearer, so they drift past when you fly)
	for _ = 1, 160 do
		local dir = (V3(rnd:NextNumber(-1, 1), rnd:NextNumber(-0.55, 0.65), -1)).Unit
		twinkleStar(O + dir * rnd:NextNumber(160, 900), rnd:NextNumber(0.6, 2.2), Color3.new(1, 1, 1):Lerp(CONFIG.TrailColors[rnd:NextInteger(1, #CONFIG.TrailColors)], rnd:NextNumber(0, 0.4)))
	end
	-- background stars
	local starCentre = O + R.f * 1200
	for _ = 1, 260 do
		local dir = rnd:NextUnitVector()
		local p = part(folder, V3(1, 1, 1) * rnd:NextNumber(2.5, 7), CF(starCentre + dir * rnd:NextNumber(1800, 3200)),
			Color3.new(1, 1, 1):Lerp(CONFIG.TrailColors[rnd:NextInteger(1, #CONFIG.TrailColors)], 0.25), nil, Enum.PartType.Ball)
		p.Transparency = rnd:NextNumber(0, 0.5)
	end
	-- the destination star: core, halo, four-point flare
	R.star = part(folder, V3(16, 16, 16), CF(R.S), C.Star, nil, Enum.PartType.Ball)
	R.starHalo = part(folder, V3(40, 40, 40), CF(R.S), C.Blue, nil, Enum.PartType.Ball); R.starHalo.Transparency = 0.7
	R.flareA = part(folder, V3(1, 1, 1), CF(R.S), C.Star)
	R.flareB = part(folder, V3(1, 1, 1), CF(R.S), C.Star)
	-- the electric-blue ring (64 pieces)
	R.ring = {}
	for i = 1, 64 do R.ring[i] = part(folder, V3(0.07, 0.07, 0.42), CF(O), C.Ring) end
	-- colour trails along the flight path
	R.streaks = {}
	for _ = 1, 130 do
		local d = rnd:NextNumber(150, 2600)
		local ang = rnd:NextNumber(0, 2 * math.pi)
		local off = (R.fR * math.cos(ang) + R.fU * math.sin(ang)) * rnd:NextNumber(14, 140)
		local len = rnd:NextNumber(60, 260)
		local w = rnd:NextNumber(0.6, 1.6)
		local p = part(folder, V3(w, w, len), CFrame.lookAt(O + R.f * d + off, O + R.f * (d + 10) + off),
			CONFIG.TrailColors[rnd:NextInteger(1, #CONFIG.TrailColors)])
		p.Transparency = 1
		table.insert(R.streaks, p)
	end
	-- pale rock fragments tumbling at different depths
	R.rocks = {}
	for _ = 1, 150 do
		local d = rnd:NextNumber(260, 2500)
		local ang = rnd:NextNumber(0, 2 * math.pi)
		local lateral = rnd:NextNumber(5, 70)
		local pos = O + R.f * d + (R.fR * math.cos(ang) + R.fU * math.sin(ang)) * lateral
		local s = rnd:NextNumber(0.6, 4.5) * (lateral < 12 and 0.5 or 1)
		local near = lateral < 30
		local p = part(folder, V3(s * rnd:NextNumber(0.8, 1.4), s * rnd:NextNumber(0.6, 1.1), s), CF(pos),
			near and C.RockNear or C.Rock, Enum.Material.Neon)
		table.insert(R.rocks, { p = p, base = CF(pos) * A(rnd:NextNumber(0, 6), rnd:NextNumber(0, 6), 0),
			sx = rnd:NextNumber(-1.6, 1.6), sy = rnd:NextNumber(-1.6, 1.6) })
	end
	-- meteors: a glowing rock with a fiery trail
	R.meteors = {}
	for _, mt in ipairs(CONFIG.Meteors) do
		local size = mt[5]
		local rock = part(folder, V3(size, size * 0.85, size), CF(O), Color3.fromRGB(255, 170, 90))
		rock.Transparency = 1
		local a0 = new("Attachment", { Position = V3(0, size * 0.45, 0) }, rock)
		local a1 = new("Attachment", { Position = V3(0, -size * 0.45, 0) }, rock)
		local trail = new("Trail", { Attachment0 = a0, Attachment1 = a1, FaceCamera = true, LightEmission = 1, LightInfluence = 0,
			Lifetime = mt[6] == "path" and 0.35 or 0.9, MinLength = 0.05, Enabled = false,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)), ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 140, 40)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 30, 40)) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) }) }, rock)
		new("PointLight", { Color = Color3.fromRGB(255, 150, 60), Range = size * 6, Brightness = 2 }, rock)
		table.insert(R.meteors, { cfg = mt, rock = rock, trail = trail, spin = Random.new(size * 100):NextNumber(2, 5) })
	end
	R.bigRock = part(folder, V3(8, 7, 5), CF(O), C.RockNear, Enum.Material.Neon)
	R.bigRock.Transparency = 1
	-- the green-white streak
	R.green = part(folder, V3(1.3, 1.3, 140), CF(O), C.Green); R.green.Transparency = 1
	new("PointLight", { Color = C.Green, Range = 30, Brightness = 3 }, R.green)
	-- lights on you: a soft key from the camera side, a blue light for your face
	R.key = part(folder, V3(0.2, 0.2, 0.2), CF(O), C.Star); R.key.Transparency = 1
	R.keyLight = new("PointLight", { Color = Color3.fromRGB(190, 205, 255), Range = 16, Brightness = 0.8, Shadows = false }, R.key)
	R.blue = part(folder, V3(0.2, 0.2, 0.2), CF(O), C.Blue); R.blue.Transparency = 1
	R.blueLight = new("PointLight", { Color = C.Blue, Range = 5, Brightness = 0, Shadows = false }, R.blue)
	-- the blue trail off your left hand (during the flight, and the curl at the end)
	R.curl = part(folder, V3(0.1, 0.1, 0.1), CF(O), C.Blue); R.curl.Transparency = 1
	local c0 = new("Attachment", { Position = V3(0, 0.09, 0) }, R.curl)
	local c1 = new("Attachment", { Position = V3(0, -0.09, 0) }, R.curl)
	R.curlTrail = new("Trail", { Attachment0 = c0, Attachment1 = c1, Color = ColorSequence.new(Color3.fromRGB(140, 210, 255), C.Blue),
		Transparency = NumberSequence.new(0, 1), Lifetime = 0.9, LightEmission = 1, LightInfluence = 0, FaceCamera = true, Enabled = false }, R.curl)
	-- Arc Gurren Lagann's flight form (the fly-by after the white)
	local tmpl = ReplicatedStorage:FindFirstChild("ArcGurrenFlightModel")
	if tmpl then
		local arc = tmpl:Clone(); arc.Name = "ArcFlyby"
		local _, size = arc:GetBoundingBox()
		local big = math.max(size.X, size.Y, size.Z)
		if big > 0 then arc:ScaleTo(arc:GetScale() * 34 / big) end
		local cf; cf, size = arc:GetBoundingBox()
		arc.WorldPivot = CF(cf.Position)
		local core
		for _, p in ipairs(arc:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
				if not core or p.Size.Magnitude > core.Size.Magnitude then core = p end
			end
		end
		-- engine trails from the back of the two nacelles
		for _, side in ipairs({ -1, 1 }) do
			local base = core.CFrame:PointToObjectSpace(cf.Position + cf.RightVector * side * size.X * 0.36 + cf.LookVector * -size.Z * 0.45)
			local a0 = new("Attachment", { Position = base + V3(0, 0.5, 0) }, core)
			local a1 = new("Attachment", { Position = base - V3(0, 0.5, 0) }, core)
			new("Trail", { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(Color3.fromRGB(150, 230, 255), Color3.fromRGB(255, 60, 90)),
				Transparency = NumberSequence.new(0.1, 1), Lifetime = 0.7, LightEmission = 1, LightInfluence = 0, FaceCamera = true }, core)
		end
		new("PointLight", { Color = Color3.fromRGB(200, 240, 230), Range = 60, Brightness = 5 }, core)
		new("SurfaceLight", { Color = Color3.fromRGB(200, 240, 255), Range = 30, Brightness = 3, Face = Enum.NormalId.Top, Angle = 180 }, core)
		R.arc = arc
	end
end

---------------------------------------------------------------- the timeline (everything is a function of t)
local function travel(t)
	local V = CONFIG.Speed
	if t < 5.9 then return 0 end
	if t < 6.6 then local u = (t - 5.9) / 0.7; return V * 0.7 * u * u / 2 end
	return V * 0.35 + V * (math.min(t, 16) - 6.6)
end

local function update(t, R)
	local O, C = CONFIG.Origin, CONFIG.Colors
	local reveal = t >= 16.5
	-- you
	local rootCF, pose
	if reveal then
		local pos = O + V3(0, math.sin(t * 1.6) * 0.15, 0)
		rootCF = CFrame.lookAt(pos, pos + R.fFlat)
		pose = blend(FLOAT, REVEAL, seg(t, 16.6, 17.2))
		R.lookDir, R.camRoll = V3(-0.12, 0.05, -1).Unit, 0
	else
		local yaw = (t < 2.5) and V3(0, 0, -1) or V3(0, 0, -1):Lerp(R.fFlat, seg(t, 2.5, 3.5)).Unit
		local look = yaw:Lerp(R.f, seg(t, 5.6, 6.0)).Unit
		local lift = 0.6 * seg(t, 5.6, 5.95)
		local bob = math.sin(t * 1.6) * 0.15 * (1 - seg(t, 5.6, 5.9))
		local u = clamp01((t - 13.2) / 1.4)
		local bank = (t > 13.2 and t < 14.6) and math.sin(math.pi * u) or 0
		local pos = O + V3(0, lift + bob - 5 * bank, 0) + R.f * travel(t)
		rootCF = CFrame.lookAt(pos, pos + look) * A(-rad(68) * seg(t, 5.6, 6.05), 0, 0.75 * bank)
		-- alongside (9.8-13 s): roll towards the camera so the face turns into the blue light
		local turn = R.SIDE_ROLL * seg(t, 9.8, 10.4) * (1 - seg(t, 12.7, 13.2))
		if turn ~= 0 then rootCF = CF(pos) * CFrame.fromAxisAngle(R.f, turn) * rootCF.Rotation end
		pose = blend(FLOAT, FLY, seg(t, 5.6, 6.1))
		R.lookDir, R.camRoll = look, 0.75 * bank
	end
	if R.av then R.av:pose(rootCF, pose) end
	local P = rootCF.Position
	local headP = R.av and R.av.head and R.av.head.Position or P + UP

	-- the camera: first person, at your eyes (your head and body are hidden, so you see your own arms and hands)
	local fR, fFlat, f = R.fR, R.fFlat, R.f
	local eye = headP
	if R.av and R.av.head then eye = (R.av.head.CFrame * CF(0, 0.1, -0.2)).Position + (reveal and V3() or R.f * 0.15 * seg(t, 5.6, 6.1)) end
	local dir = R.lookDir or V3(0, 0, -1)
	if not reveal and t < 5.9 then
		dir = dir:Lerp((R.S - eye).Unit, seg(t, 3.6, 5.2)).Unit -- your gaze settles on the star
	elseif not reveal then
		dir = f -- flying straight at it
	end
	local cam = CFrame.lookAt(eye, eye + dir) * A(0, 0, R.camRoll or 0)
	if t < 5.6 or reveal then cam = cam * A(math.sin(t * 0.9) * 0.012, math.sin(t * 0.6) * 0.015, 0) -- drifting, breathing
	else cam = cam * A(0, 0, 0.025 * math.sin(t * 2.2)) end
	local fov
	if reveal or t < 4 then fov = 70
	elseif t < 5.6 then fov = 70 - 22 * seg(t, 4, 5.6)          -- tunnelling in on the star
	elseif t < 5.9 then fov = 48
	elseif t < 6.8 then fov = 48 + 42 * expo((t - 5.9) / 0.9)    -- the sudden acceleration
	elseif t < 13 then fov = 90
	else fov = 90 - 14 * seg(t, 13.5, 15.5) end
	-- launch kick
	if t > 5.9 and t < 6.25 then
		local k = (1 - (t - 5.9) / 0.35) * 0.25
		cam = cam * CF(math.noise(t * 40, 1) * k, math.noise(t * 40, 2) * k, 0)
	end
	R.camCF, R.fov = cam, fov

	-- the star: blinks, flares, then grows into the bright core
	local star = R.star
	local blink = (t > 1.1 and t < 1.4) and math.sin((t - 1.1) / 0.3 * math.pi) or (t > 2.3 and t < 2.6) and math.sin((t - 2.3) / 0.3 * math.pi) or 0
	if reveal then blink = (t % 1.6 < 0.25) and 0.6 or 0 end
	local grow = reveal and 0 or 380 * seg(t, 12, 16)
	local coreSize = 16 + 22 * blink + grow
	star.Size = V3(1, 1, 1) * coreSize
	R.starHalo.Size = V3(1, 1, 1) * coreSize * (2.4 + blink)
	R.starHalo.Transparency = 0.84 - 0.2 * blink
	local flare = reveal and 0 or 640 * seg(t, 4.4, 5.4) + 900 * seg(t, 13, 16)
	local face = CFrame.lookAt(R.S, cam.Position)
	R.flareA.Size = V3(math.max(0.01, flare), 7 + coreSize * 0.12, 0.4)
	R.flareB.Size = V3(7 + coreSize * 0.12, math.max(0.01, flare), 0.4)
	R.flareA.CFrame = face; R.flareB.CFrame = face
	R.flareA.Transparency = flare > 1 and 0.15 or 1; R.flareB.Transparency = R.flareA.Transparency

	-- the ring opening around you
	local ru = (t - 5.5) / 0.55
	local ringOn = ru > 0 and ru < 1.4 and not reveal
	local ringR = 0.4 + 3.4 * expo(ru)
	local rFrame = CFrame.lookAt(O + V3(0, 0.6, 0) + fFlat * 1.4, O + V3(0, 0.6, 0) + fFlat * 2.4)
	for i, p in ipairs(R.ring) do
		local ang = i / #R.ring * 2 * math.pi
		p.Transparency = ringOn and seg(t, 5.75, 6.3) or 1
		p.CFrame = rFrame * CF(math.cos(ang) * ringR, math.sin(ang) * ringR, 0) * A(0, 0, ang) * A(math.pi / 2, 0, 0)
	end

	-- twinkling stars
	for _, st in ipairs(R.twinkle) do
		st.p.Transparency = st.base + 0.55 * (0.5 + 0.5 * math.sin(t * st.sp + st.ph))
	end
	-- trails and rocks
	local streakT = reveal and 1 or (1 - 0.85 * seg(t, 6.3, 7.0))
	for _, p in ipairs(R.streaks) do p.Transparency = streakT end
	for _, r in ipairs(R.rocks) do
		r.p.CFrame = r.base * A(t * r.sx, t * r.sy, 0)
		r.p.Transparency = (t < 5.6 or reveal) and 1 or 0
	end
	-- meteors
	for _, mt in ipairs(R.meteors or {}) do
		local c = mt.cfg
		local u = (t - c[1]) / c[2]
		if u > 0 and u < 1 then
			local pos
			if c[6] == "path" then
				local v = c[3]:Lerp(c[4], u)
				pos = P + fR * v.X + R.fU * v.Y + f * v.Z
			else
				pos = O + c[3]:Lerp(c[4], u)
			end
			mt.rock.CFrame = CF(pos) * A(t * mt.spin, t * mt.spin * 0.7, 0)
			mt.rock.Transparency = 0
			mt.trail.Enabled = true
		else
			mt.rock.Transparency = 1
			mt.trail.Enabled = false
		end
	end
	-- the big rock sweeping across the lens (cover for the cut to the side camera)
	local bu = (t - 9.5) / 0.6
	if bu > 0 and bu < 1 then
		R.bigRock.Transparency = 0
		R.bigRock.CFrame = cam * CF(9 - 18 * bu, -0.4, -4.2) * A(bu * 3, bu * 2, 0)
	else R.bigRock.Transparency = 1 end
	-- the green-white streak cutting across the path
	local gu = (t - 13.2) / 0.55
	if gu > 0 and gu < 1 and not reveal then
		R.green.Transparency = 0
		local gp = P + f * 26 + UP * 5 + fR * (230 - 460 * gu)
		R.green.CFrame = CFrame.lookAt(gp, gp + fR)
	else R.green.Transparency = 1 end

	-- lights on you
	local silhouette = seg(t, 14.4, 14.9) * (reveal and 0 or 1)
	R.key.CFrame = CF(P + (cam.Position - P).Unit * 9 + UP * 3)
	R.keyLight.Brightness = (reveal and 1.6 or 0.8) * (1 - silhouette)
	local bl = 0
	if t > 4.5 and t < 5.8 then
		local u = (t - 4.5) / 1.3
		R.blue.CFrame = CF(headP + fFlat * 1.4 + fR * (1.6 - 3.2 * u))
		bl = 3.5 * math.sin(math.pi * u)
	elseif t > 9.8 and t < 13.2 then
		R.blue.CFrame = CF(headP - fR * 1.4 + f * 1.0 - UP * 0.6)
		bl = 2.4 * seg(t, 9.8, 10.3)
	end
	R.blueLight.Brightness = bl

	-- the blue trail off your left hand
	local hand = R.av and R.av.hand
	if hand then
		if t > 5.9 and t < 16 then
			R.curl.CFrame = (R.av.rhand or hand).CFrame; R.curlTrail.Enabled = true; R.curlTrail.Lifetime = 0.35
		elseif t > 16.9 and t < 18.4 then
			local u = (t - 16.9) / 1.5
			local ang = u * 2.8 * math.pi
			local rr = 0.3 + 2.0 * u
			local lookCF = CFrame.lookAt(eye, eye + dir)
			local into = (lookCF * CF(-1.1, -0.2, -4.5)).Position -- out in front of you, a little left
			local centre = hand.Position:Lerp(into, smooth(u * 1.4))
			R.curl.CFrame = CF(centre + lookCF.RightVector * (math.cos(ang) * rr * 0.6) + lookCF.UpVector * (math.sin(ang) * rr * 0.6))
			R.curlTrail.Enabled = true; R.curlTrail.Lifetime = 0.9
		else
			R.curlTrail.Enabled = false
			R.curl.CFrame = hand.CFrame
		end
	end

	-- Arc Gurren Lagann's flight form sweeping across the galaxies
	if R.arc then
		local u = (t - 16.6) / 3.3
		if u > 0 and u < 1 then
			local P0, P1, P2 = O + V3(130, -6, -110), O + V3(8, 9, -36), O + V3(-150, 34, -140)
			local function bez(x) return P0 * (1 - x) ^ 2 + P1 * 2 * (1 - x) * x + P2 * x * x end
			local pos, ahead = bez(u), bez(math.min(1, u + 0.02))
			local dir = (ahead - pos)
			if dir.Magnitude < 1e-3 then dir = V3(-1, 0, 0) end
			R.arc:PivotTo(CFrame.lookAt(pos, pos + dir.Unit) * A(0, 0, -0.6 * math.sin(math.pi * u)))
			if not R.arc.Parent then R.arc.Parent = R.folder end
		elseif R.arc.Parent then
			R.arc.Parent = nil
		end
	end

	-- the white
	local white
	if t < 16 then white = 1 - seg(t, 15.25, 16.0)
	elseif t < 16.5 then white = 0
	else white = seg(t, 16.5, 17.3) end
	R.whiteT = white
	R.bloomI = 1 + 3 * seg(t, 15.0, 16.0) * (reveal and 0 or 1)
	R.ccBright = 0.6 * seg(t, 15.2, 16.0) * (reveal and 0 or 1)
end

---------------------------------------------------------------- play
local playing, cancelRequested = false, false
function M.Cancel() cancelRequested = true end
function M.IsPlaying() return playing end

local function setup(preview)
	local O = CONFIG.Origin
	local R = {}
	R.A0 = O
	R.f = V3(-260, 62, -600).Unit
	R.fFlat = V3(R.f.X, 0, R.f.Z).Unit
	R.fR = R.fFlat:Cross(UP).Unit
	R.fU = R.fR:Cross(R.f).Unit
	R.S = O + R.f * CONFIG.StarDistance
	R.SIDE_ROLL = 0 -- (third-person side shot; 0 in first person)
	local old = workspace:FindFirstChild("ArcRevealStage"); if old then old:Destroy() end
	local folder = new("Folder", { Name = "ArcRevealStage" })
	R.folder = folder
	buildStage(folder, R)
	R.av = makeAvatar(folder)
	if R.av then -- first person: only your arms and hands show
		local keep = { LeftUpperArm = true, LeftLowerArm = true, LeftHand = true, RightUpperArm = true, RightLowerArm = true, RightHand = true }
		for _, d in ipairs(R.av.model:GetDescendants()) do
			if d:IsA("BasePart") and not keep[d.Name] then d.Transparency = 1
			elseif d:IsA("Decal") or d:IsA("Texture") then d.Transparency = 1 end
		end
	end
	folder.Parent = workspace
	return R
end

function M.play(h)
	if playing then return true end
	local player = Players.LocalPlayer
	local char = player and player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not (hrp and hum and camera) then return false end
	playing, cancelRequested = true, false

	---------------- saved state (all put back in cleanup)
	local pg = player:WaitForChild("PlayerGui")
	local hiddenGuis = {}
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "ArcReveal" then g.Enabled = false; table.insert(hiddenGuis, g) end
	end
	local light = {}
	for _, k in ipairs({ "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "ExposureCompensation", "GlobalShadows", "FogEnd",
		"FogStart", "FogColor", "EnvironmentDiffuseScale", "EnvironmentSpecularScale" }) do light[k] = Lighting[k] end
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoWas = atmo and { Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare }
	local skyWas = Lighting:FindFirstChildOfClass("Sky")
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	local cloudsWas = clouds and clouds.Enabled
	local effectsOff = {}
	for _, e in ipairs(Lighting:GetChildren()) do if e:IsA("PostEffect") and e.Enabled then e.Enabled = false; table.insert(effectsOff, e) end end
	local camWas = { Subject = camera.CameraSubject, Type = camera.CameraType, Fov = camera.FieldOfView }
	local anchoredWas = hrp.Anchored
	hrp.Anchored = true
	local controls
	pcall(function() controls = require(player.PlayerScripts:WaitForChild("PlayerModule", 2)):GetControls(); controls:Disable() end)
	local ducked = {}
	for _, s in ipairs(game:GetDescendants()) do
		local ok, isLoop = pcall(function() return s:IsA("Sound") and s.Playing and (s.Looped or s.Parent == SoundService) end)
		if ok and isLoop then ducked[s] = s.Volume; s.Volume = s.Volume * 0.05 end
	end
	local sounds = {}
	local function snd(key, vol, pitch, looped)
		local id = CONFIG.Sounds[key]
		if not id then return nil end
		local s = new("Sound", { SoundId = "rbxassetid://" .. id, Volume = (vol or 0.5) * CONFIG.Volume, PlaybackSpeed = pitch or 1, Looped = looped or false }, SoundService)
		s:Play(); table.insert(sounds, s)
		return s
	end

	---------------- the screen: black (fade in / dissolve), white (the bloom), a small Skip button
	local gui = new("ScreenGui", { Name = "ArcReveal", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 470, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(2, 3, 10), BorderSizePixel = 0, ZIndex = 40, BackgroundTransparency = 0 }, gui)
	local white = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 39, BackgroundTransparency = 1 }, gui)
	local skip = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18), Size = UDim2.fromOffset(84, 32),
		BackgroundColor3 = Color3.fromRGB(10, 12, 22), BackgroundTransparency = 0.35, AutoButtonColor = false, Text = "Skip",
		TextColor3 = Color3.new(1, 1, 1), TextSize = 16, Font = Enum.Font.GothamBold, ZIndex = 60 }, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, skip)
	new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5, Transparency = 0.25, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, skip)
	skip.MouseEnter:Connect(function() skip.BackgroundTransparency = 0.1 end)
	skip.MouseLeave:Connect(function() skip.BackgroundTransparency = 0.35 end)

	---------------- space lighting
	local sky = new("Sky", { Name = "ArcRevealSky", StarCount = 3000, CelestialBodiesShown = false })
	if skyWas then skyWas.Parent = nil end
	sky.Parent = Lighting
	if clouds then clouds.Enabled = false end
	if atmo then atmo.Density = 0; atmo.Haze = 0; atmo.Glare = 0 end
	Lighting.ClockTime = 0; Lighting.Brightness = 0; Lighting.GlobalShadows = false
	Lighting.Ambient = Color3.fromRGB(50, 54, 80); Lighting.OutdoorAmbient = Color3.fromRGB(46, 50, 78)
	Lighting.ExposureCompensation = 0.2; Lighting.FogEnd = 100000; Lighting.FogStart = 99999
	Lighting.EnvironmentDiffuseScale = 0; Lighting.EnvironmentSpecularScale = 0
	local bloom = new("BloomEffect", { Name = "ArcRevealBloom", Intensity = 1, Size = 36, Threshold = 0.8 }, Lighting)
	local cc = new("ColorCorrectionEffect", { Name = "ArcRevealCC", Saturation = 0.15, Contrast = 0.1 }, Lighting)

	---------------- the stage (built under the black)
	local okStage, R = pcall(setup, false)
	if not okStage then warn("[ArcReveal] " .. tostring(R)); R = nil end

	---------------- finishing: back to the lobby, the camera behind you, full control
	local finished = false
	local conn
	local function lobbyCamera()
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = hum
		camera.FieldOfView = camWas.Fov or 70
		local _, size = char:GetBoundingBox()
		local hgt = math.max(5, size.Y)
		local base = hrp.CFrame
		local back = base.Position - base.LookVector * hgt * 1.6 + UP * hgt * 0.55
		camera.CFrame = CFrame.lookAt(back, base.Position + UP * hgt * 0.25)
	end
	local function cleanup()
		if finished then return end
		finished = true
		if conn then conn:Disconnect() end
		for _, s in ipairs(sounds) do pcall(function() s:Stop(); s:Destroy() end) end
		for s, v in pairs(ducked) do if s.Parent then s.Volume = v end end
		for k, v in pairs(light) do pcall(function() Lighting[k] = v end) end
		if atmo and atmoWas then for k, v in pairs(atmoWas) do atmo[k] = v end end
		sky:Destroy(); if skyWas then skyWas.Parent = Lighting end
		if clouds then clouds.Enabled = cloudsWas end
		bloom:Destroy(); cc:Destroy()
		for _, e in ipairs(effectsOff) do if e.Parent then e.Enabled = true end end
		if R and R.folder then R.folder:Destroy() end
		if R and R.arc then R.arc:Destroy() end
		if hrp.Parent then hrp.Anchored = anchoredWas end
		if hum.Parent then lobbyCamera() else camera.CameraType = Enum.CameraType.Custom end
		if controls then pcall(function() controls:Enable() end) end
		for _, g in ipairs(hiddenGuis) do if g.Parent then g.Enabled = true end end
		playing = false
	end
	if not R then cleanup(); gui:Destroy(); return false end

	local skipConn = skip.Activated:Connect(function() cancelRequested = true end)
	local diedConn = hum.Died:Connect(function() cancelRequested = true end)
	local charConn = player.CharacterRemoving:Connect(function() cancelRequested = true end)

	-- preload the sounds (up to 1.5 s, under the black)
	do
		local list = {}
		for _, id in pairs(CONFIG.Sounds) do table.insert(list, new("Sound", { SoundId = "rbxassetid://" .. id })) end
		local done = false
		task.spawn(function()
			pcall(function() ContentProvider:PreloadAsync(list) end)
			for _, x in ipairs(list) do x:Destroy() end
			done = true
		end)
		local w0 = os.clock()
		while not done and os.clock() - w0 < 1.5 and not cancelRequested do task.wait() end
	end

	local cues = table.clone(CONFIG.Cues)
	table.sort(cues, function(a, b) return a[1] < b[1] end)
	local cueI = 1
	local hum1 = snd("Hum", 0, 0.55, true)
	local wind = snd("Wind", 0, 1.1, true)
	local DUR = CONFIG.Duration
	local restored = false
	local t0 = os.clock()
	conn = RunService.RenderStepped:Connect(function()
		if finished then return end
		local t = os.clock() - t0
		while cueI <= #cues and cues[cueI][1] <= t do
			local c = cues[cueI]
			local s = snd(c[2], c[3], c[4])
			if s and c[5] then
				task.delay(c[5], function()
					if s.Parent then
						TweenService:Create(s, TweenInfo.new(0.25), { Volume = 0 }):Play()
						task.delay(0.3, function() if s.Parent then s:Stop() end end)
					end
				end)
			end
			cueI += 1
		end
		-- the rising hum (cut for half a beat at 5.2 s), the rush of the flight
		if hum1 then
			local cut = (t > 5.2 and t < 5.45)
			hum1.Volume = cut and 0 or (0.12 + 0.38 * seg(t, 0, 5.2)) * (1 - seg(t, 6.0, 7.5)) * CONFIG.Volume
			hum1.PlaybackSpeed = 0.55 + 0.6 * seg(t, 0, 5.2)
		end
		if wind then wind.Volume = 0.45 * seg(t, 6.2, 7.0) * (1 - seg(t, 15.4, 16.0)) * CONFIG.Volume end
		if not restored then
			local ok, err = pcall(update, math.min(t, DUR), R)
			if not ok then warn("[ArcReveal] " .. tostring(err)); cancelRequested = true; return end
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = R.camCF
			camera.FieldOfView = R.fov
			white.BackgroundTransparency = R.whiteT
			bloom.Intensity = R.bloomI
			cc.Brightness = R.ccBright
		end
		-- fade in from black (0-1.2 s); dissolve to the lobby (19-19.5 s black, swap, 19.5-20 s reveal)
		if t < 1.2 then black.BackgroundTransparency = seg(t, 0, 1.2)
		elseif t < 19 then black.BackgroundTransparency = 1
		elseif t < 19.5 then black.BackgroundTransparency = 1 - seg(t, 19, 19.5)
		else
			if not restored then restored = true; white.BackgroundTransparency = 1; skip.Visible = false; cleanup() end
			black.BackgroundTransparency = seg(t, 19.5, 20)
		end
	end)
	while not cancelRequested and os.clock() - t0 < DUR do task.wait() end
	skipConn:Disconnect(); diedConn:Disconnect(); charConn:Disconnect()
	cleanup() -- (Skip: straight back to the lobby view with full control)
	gui:Destroy()
	return true
end

---------------------------------------------------------------- Studio preview (Edit mode): build the stage and freeze it at time t
function M.Preview(t)
	M.PreviewCleanup()
	local R = setup(true)
	M._preview = R
	update(t or 0, R)
	local camera = workspace.CurrentCamera
	camera.CFrame = R.camCF
	camera.FieldOfView = R.fov
	return R.camCF, R.fov
end
function M.PreviewCleanup()
	local R = M._preview
	if R then
		if R.folder then R.folder:Destroy() end
		if R.arc then R.arc:Destroy() end
		M._preview = nil
	end
	local old = workspace:FindFirstChild("ArcRevealStage"); if old then old:Destroy() end
end
function M.Duration() return CONFIG.Duration end

return M
