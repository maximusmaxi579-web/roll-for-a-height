--[[ LagannPilot - the young pilot from the Lagann cutscene, as a poseable R15 character.

  Look (from the turnaround reference): blocky Roblox body with bare skin arms, messy navy hair with bangs, brown
  leather goggles with amber lenses, a thick olive scarf with a torn olive cape, a dark shirt, brown shorts with a
  leather belt, a silver buckle and a grey sash, grey wrapped socks, chunky dark-brown boots, a gold drill pendant on a
  cord (it can glow green), and a big digging drill hanging at the right hip.

  The model lives at ReplicatedStorage.LagannPilot (built once in Studio with LagannPilot.Build()). Every accessory is a
  separate Model of real 3D parts riding on a body part:
    Hair, Goggles, Scarf (with ScarfFront, the end that can be pulled aside), Cape, Pendant, HipDrill,
    Belt, Shorts, Socks, Boots
  Each accessory part has a "Ride" attribute (the body part it follows) and "RideCF" (where it sits on that part).

  API (works on a clone, anchored, no physics needed):
    LagannPilot.Get()                         -> a fresh clone of ReplicatedStorage.LagannPilot (nil if it isn't there)
    LagannPilot.Pose(model, rootCF, pose)     -> place it: root at rootCF, joints turned by pose = { LeftShoulder = CFrame, ... }
    LagannPilot.SetGoggles(model, a)          -> 0 = pushed up on the forehead, 1 = down over the eyes (any value between)
    LagannPilot.SetPendantGlow(model, a)      -> 0 = plain gold, 1 = glowing emerald (with a light)
    LagannPilot.SetPendantSwing(model, angle) -> swing the pendant on its cord (radians)
    LagannPilot.SetScarfOpen(model, a)        -> 0 = scarf end hanging over the chest, 1 = pulled aside
    LagannPilot.SetHidden(model, names, hidden) -> hide body parts / accessories (e.g. the head for first person)
  Changes show on the next Pose() call.

  The goggles use ReplicatedStorage.PilotGoggles (the Blender model: Strap, Housings, Lenses) when it's there,
  otherwise a stand-in made of parts. The drills use ReplicatedStorage.LagannDrill (otherwise a cone of parts).
  No uploaded assets or animation ids are needed: poses are joint angles set from code. ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local M = {}

local V3, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

-- the classic Roblox "Smile" face: avatar shop item 144075659 (made by Roblox); its decal texture is 144080495
M.FACE = 144075659
M.FACE_TEXTURE = "rbxassetid://144080495"

-- 5 ft 1 in: in this game Average (5 ft 9 in) is scale 1, so 61 / 69
M.SCALE = 61 / 69

M.COLORS = {
	Skin = Color3.fromRGB(214, 164, 120),
	Hair = Color3.fromRGB(30, 34, 58), HairHi = Color3.fromRGB(50, 58, 92),
	Shirt = Color3.fromRGB(44, 46, 58),
	Shorts = Color3.fromRGB(92, 64, 54), ShortsDark = Color3.fromRGB(78, 54, 46),
	Belt = Color3.fromRGB(92, 58, 40), Buckle = Color3.fromRGB(176, 178, 186),
	Sash = Color3.fromRGB(176, 174, 168),
	Scarf = Color3.fromRGB(84, 90, 64), ScarfDark = Color3.fromRGB(68, 74, 52),
	Socks = Color3.fromRGB(178, 178, 182), SocksDark = Color3.fromRGB(150, 150, 156),
	Boots = Color3.fromRGB(58, 42, 38), BootsCuff = Color3.fromRGB(70, 52, 46),
	Strap = Color3.fromRGB(96, 60, 38), Housing = Color3.fromRGB(128, 86, 52), Lens = Color3.fromRGB(252, 204, 138),
	Gold = Color3.fromRGB(232, 172, 60), GoldGlow = Color3.fromRGB(255, 206, 90), Green = Color3.fromRGB(90, 255, 140),
	Steel = Color3.fromRGB(122, 126, 136), SteelDark = Color3.fromRGB(88, 92, 100),
	Cord = Color3.fromRGB(70, 50, 38),
}

---------------------------------------------------------------- building (Studio / server only)
local function newPart(group, ride, size, cf, color, mat, shape, class)
	local p = Instance.new(class or "Part")
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	if shape then p.Shape = shape end
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Ride", ride.Name)
	p:SetAttribute("RideCF", ride.CFrame:ToObjectSpace(cf))
	p.Parent = group
	return p
end
local function ellipsoid(group, ride, size, cf, color, mat)
	local p = newPart(group, ride, size, cf, color, mat)
	local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.Sphere; m.Parent = p
	return p
end
-- a triangular fin pointing along +Y of `base` (two wedges back to back)
local function fin(group, ride, base, len, width, thick, color, mat)
	local size = V3(thick, len, width / 2)
	newPart(group, ride, size, base * CF(0, len / 2, -width / 4), color, mat, nil, "WedgePart")
	newPart(group, ride, size, base * CF(0, len / 2, width / 4) * A(0, math.pi, 0), color, mat, nil, "WedgePart")
end
local function spike(group, ride, base, len, width, color)
	fin(group, ride, base, len, width, width * 0.55, color)
	fin(group, ride, base * A(0, math.pi / 2, 0), len, width, width * 0.55, color)
end
-- copies a model's parts in as riders (recoloured), centred on `cf` with the model's +Y along cf's +Y
local function drillInto(group, ride, len, cf, bitColor, ridgeColor, mat)
	local src = ReplicatedStorage:FindFirstChild("LagannDrill")
	if src and src:IsA("Model") then
		local d = src:Clone()
		d:ScaleTo(d:GetScale() * (len / math.max(d:GetExtentsSize().Y, 0.01)))
		local bb = d:GetBoundingBox()
		d:PivotTo(cf * (bb:Inverse() * d:GetPivot()))
		for _, p in ipairs(d:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
				if p.Name == "Bit" then p.Color = bitColor; p.Material = mat or Enum.Material.Metal end
				if p.Name == "Glow" then p.Color = ridgeColor; p.Material = mat or Enum.Material.Metal end
				p:SetAttribute("Ride", ride.Name); p:SetAttribute("RideCF", ride.CFrame:ToObjectSpace(p.CFrame))
				p.Parent = group
			end
		end
		d:Destroy()
	else
		for i = 0, 5 do
			local w = len * 0.42 * (1 - i / 6)
			local p = newPart(group, ride, V3(len * 0.17, w, w), cf * CF(0, -len / 2 + (i + 0.5) * len / 6, 0) * A(0, 0, math.pi / 2),
				i % 2 == 0 and bitColor or ridgeColor, mat or Enum.Material.Metal, Enum.PartType.Cylinder)
			p.Name = i % 2 == 0 and "Bit" or "Glow"
		end
	end
end

-- the goggles: the Blender model if it's in ReplicatedStorage, otherwise parts. Two places are stored on every part:
-- RideCF (pushed up on the forehead) and RideCFEyes (down over the eyes).
local function buildGoggles(model, head, C)
	local g = Instance.new("Model"); g.Name = "Goggles"; g.Parent = model
	local hs = head.Size
	local forehead = head.CFrame * CF(0, hs.Y * 0.42, hs.Z * 0.04) * A(rad(16), 0, 0)
	local eyes = head.CFrame * CF(0, hs.Y * 0.06, 0)
	local src = ReplicatedStorage:FindFirstChild("PilotGoggles")
	local placed = {}
	if src and src:IsA("Model") and src:FindFirstChild("Strap", true) and src:FindFirstChild("Lenses", true) then
		local d = src:Clone()
		local strap, lenses = d:FindFirstChild("Strap", true), d:FindFirstChild("Lenses", true)
		-- which way is up and which way is the front in the imported model
		local sizes = { strap.Size.X, strap.Size.Y, strap.Size.Z }
		local axes = { strap.CFrame.RightVector, strap.CFrame.UpVector, -strap.CFrame.LookVector }
		local thin = 1
		for i = 2, 3 do if sizes[i] < sizes[thin] then thin = i end end
		local up = axes[thin]; if up.Y < 0 then up = -up end
		local front = lenses.Position - strap.Position
		front = (front - up * front:Dot(up)).Unit
		local right = front:Cross(up)
		local width = 0
		for _, p in ipairs(d:GetDescendants()) do
			if p:IsA("BasePart") then
				for _, sx in ipairs({ -1, 1 }) do
					local corner = p.CFrame:VectorToWorldSpace(p.Size / 2 * V3(sx, 1, 1))
					width = math.max(width, math.abs((p.Position - strap.Position + corner):Dot(right)) * 2)
				end
			end
		end
		d:ScaleTo(d:GetScale() * (hs.X * 1.16 / math.max(width, 0.01)))
		local frame = CFrame.lookAt(strap.Position, strap.Position + front, up)
		local function at(target)
			local t = {}
			for _, p in ipairs(d:GetDescendants()) do if p:IsA("BasePart") then t[p] = target * frame:ToObjectSpace(p.CFrame) end end
			return t
		end
		local up1, eyes1 = at(forehead), at(eyes)
		for _, p in ipairs(d:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
				if p.Name == "Strap" then p.Color = C.Strap; p.Material = Enum.Material.Leather
				elseif p.Name == "Lenses" then p.Color = C.Lens; p.Material = Enum.Material.Glass; p.Transparency = 0.15
				else p.Color = C.Housing; p.Material = Enum.Material.Metal end
				p.CFrame = up1[p]
				p:SetAttribute("Ride", "Head"); p:SetAttribute("RideCF", head.CFrame:ToObjectSpace(up1[p])); p:SetAttribute("RideCFEyes", head.CFrame:ToObjectSpace(eyes1[p]))
				p.Parent = g
			end
		end
		d:Destroy()
		g:SetAttribute("Source", "PilotGoggles")
	else
		-- stand-in: a strap band round the head, two lens housings with amber lenses
		local function both(make) -- make(frame) builds parts at a frame; record both places
			local before = {}
			for _, p in ipairs(g:GetChildren()) do before[p] = true end
			make(forehead)
			local list = {}
			for _, p in ipairs(g:GetChildren()) do if not before[p] then table.insert(list, p) end end
			for _, p in ipairs(list) do
				local rel = forehead:ToObjectSpace(p.CFrame)
				p:SetAttribute("RideCFEyes", head.CFrame:ToObjectSpace(eyes * rel))
			end
		end
		both(function(f)
			local N = 14
			for i = 0, N - 1 do
				local a = (i + 0.5) / N * math.pi * 2
				local r = V3(math.sin(a) * hs.X * 0.56, 0, -math.cos(a) * hs.Z * 0.58)
				newPart(g, head, V3(hs.X * 0.27, hs.Y * 0.15, 0.06), f * CF(r) * A(0, -a, 0), C.Strap, Enum.Material.Leather).Name = "Strap"
			end
			for _, s in ipairs({ -1, 1 }) do
				local c = f * CF(s * hs.X * 0.2, 0, -hs.Z * 0.66) * A(0, math.pi / 2, 0)
				newPart(g, head, V3(hs.Z * 0.16, hs.Y * 0.34, hs.Y * 0.34), c, C.Housing, Enum.Material.Metal, Enum.PartType.Cylinder).Name = "Housing"
				local l = newPart(g, head, V3(hs.Z * 0.18, hs.Y * 0.26, hs.Y * 0.26), c * CF(-0.01, 0, 0), C.Lens, Enum.Material.Glass, Enum.PartType.Cylinder)
				l.Name = "Lenses"; l.Transparency = 0.15
			end
		end)
		g:SetAttribute("Source", "Parts")
	end
	g:SetAttribute("Down", 0)
end

function M.Build()
	local C = M.COLORS
	local d = Instance.new("HumanoidDescription")
	d.HeadColor = C.Skin; d.LeftArmColor = C.Skin; d.RightArmColor = C.Skin
	d.TorsoColor = C.Shirt; d.LeftLegColor = C.Shorts; d.RightLegColor = C.Shorts
	local model = Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	model.Name = "LagannPilot"
	model:ScaleTo(M.SCALE) -- (before the accessories, so they're all fitted at this size)
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local animate = model:FindFirstChild("Animate"); if animate then animate:Destroy() end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false end
	end
	model:PivotTo(CF(0, 500, 0))
	local function bp(n) return model:FindFirstChild(n) end
	local head, ut, lt = bp("Head"), bp("UpperTorso"), bp("LowerTorso")
	------ face: a classic Roblox head (the built-in "Head" mesh shape) with the classic Smile decal.
	-- The default avatar head is a newer animated head with its own painted face, so it's hidden under this one.
	local fc = head:FindFirstChildOfClass("FaceControls"); if fc then fc:Destroy() end
	for _, dcl in ipairs(head:GetChildren()) do if dcl:IsA("Decal") then dcl:Destroy() end end
	head.Transparency = 1
	local faceGroup = Instance.new("Model"); faceGroup.Name = "Face"; faceGroup.Parent = model
	local hk = head.Size.Y / 1.25
	local classic = newPart(faceGroup, head, V3(2, 1, 1) * hk, head.CFrame, C.Skin)
	classic.Name = "ClassicHead"
	local hm = Instance.new("SpecialMesh"); hm.MeshType = Enum.MeshType.Head; hm.Scale = V3(1.25, 1.25, 1.25); hm.Parent = classic
	local face = Instance.new("Decal"); face.Name = "face"; face.Face = Enum.NormalId.Front; face.Texture = M.FACE_TEXTURE; face.Parent = classic
	local hs, ts, ls = head.Size, ut.Size, lt.Size
	local function group(name) local g = Instance.new("Model"); g.Name = name; g.Parent = model; return g end

	------ hair: a rounded cap, messy pointed tufts all round, bangs over the forehead
	local hair = group("Hair")
	local hc = head.CFrame * CF(0, hs.Y * 0.38, hs.Z * 0.05) -- (high enough to leave the face's eyes clear)
	ellipsoid(hair, head, V3(hs.X * 1.14, hs.Y * 0.7, hs.Z * 1.18), hc, C.Hair)
	ellipsoid(hair, head, V3(hs.X * 1.12, hs.Y * 0.95, hs.Z * 0.72), head.CFrame * CF(0, -hs.Y * 0.02, hs.Z * 0.26), C.Hair)
	local TUFTS = { -- azimuth (0 = back, 180 = front), elevation, length, width
		{ 0, 55, 0.62, 0.42 }, { 0, 20, 0.55, 0.4 }, { 25, 80, 0.5, 0.36 }, { -25, 80, 0.5, 0.36 }, { 45, 40, 0.5, 0.36 }, { -45, 40, 0.5, 0.36 },
		{ 90, 25, 0.42, 0.34 }, { -90, 25, 0.42, 0.34 }, { 80, -10, 0.36, 0.3 }, { -80, -10, 0.36, 0.3 }, { 135, 50, 0.38, 0.32 }, { -135, 50, 0.38, 0.32 },
		{ 170, 72, 0.4, 0.3 }, { 0, -15, 0.45, 0.4 }, { 30, -5, 0.4, 0.34 }, { -30, -5, 0.4, 0.34 },
	}
	for i, t in ipairs(TUFTS) do
		local az, el = rad(t[1]), rad(t[2])
		local dir = V3(math.sin(az) * math.cos(el), math.sin(el), math.cos(az) * math.cos(el))
		local up = (dir + V3(0, 0.25, 0)).Unit
		local right = up:Cross(V3(0, 0, 1)); if right.Magnitude < 0.05 then right = V3(1, 0, 0) end
		local base = hc * CF(dir * V3(hs.X * 0.46, hs.Y * 0.26, hs.Z * 0.48)) * (CFrame.fromMatrix(Vector3.zero, right.Unit, up) - Vector3.zero)
		spike(hair, head, base, hs.Y * t[3], hs.X * t[4], i % 5 == 0 and C.HairHi or C.Hair)
	end
	for i, x in ipairs({ -0.32, -0.12, 0.08, 0.28 }) do -- bangs: short points hanging over the forehead
		local base = head.CFrame * CF(x * hs.X, hs.Y * 0.55, -hs.Z * 0.52) * A(rad(170), 0, rad(x * 50 + (i % 2) * 8))
		spike(hair, head, base, hs.Y * (0.17 + (i % 2) * 0.04), hs.X * 0.22, C.Hair)
	end

	------ goggles (adjustable)
	buildGoggles(model, head, C)

	------ scarf: a thick olive wrap round the neck, its front end hanging over the chest (can be pulled aside)
	local scarf = group("Scarf")
	local neck = ut.CFrame * CF(0, ts.Y * 0.42, 0) -- (low enough that the face stays clear)
	ellipsoid(scarf, ut, V3(ts.X * 0.9, ts.Y * 0.26, ts.Z * 1.4), neck * CF(0, ts.Y * 0.02, 0), C.Scarf, Enum.Material.Fabric)
	for i = 0, 9 do -- folds round the wrap
		local a = i / 10 * math.pi * 2
		newPart(scarf, ut, V3(ts.X * 0.26, ts.Y * 0.16, ts.Z * 0.2), neck * CF(math.sin(a) * ts.X * 0.38, ts.Y * (0.03 + (i % 2) * 0.04), -math.cos(a) * ts.Z * 0.6) * A(rad(i % 2 == 0 and 8 or -6), -a, rad(10)),
			i % 3 == 0 and C.ScarfDark or C.Scarf, Enum.Material.Fabric)
	end
	ellipsoid(scarf, ut, V3(ts.X * 0.36, ts.Y * 0.24, ts.Z * 0.46), neck * CF(-ts.X * 0.24, -ts.Y * 0.08, -ts.Z * 0.5), C.Scarf, Enum.Material.Fabric) -- the knot
	local front = Instance.new("Model"); front.Name = "ScarfFront"; front.Parent = scarf
	local hinge = ut.CFrame * CF(-ts.X * 0.24, ts.Y * 0.3, -ts.Z * 0.58)
	front:SetAttribute("Hinge", ut.CFrame:ToObjectSpace(hinge))
	newPart(front, ut, V3(ts.X * 0.34, ts.Y * 0.62, 0.1), hinge * CF(ts.X * 0.1, -ts.Y * 0.3, -0.04) * A(0, 0, rad(-6)), C.Scarf, Enum.Material.Fabric)
	newPart(front, ut, V3(ts.X * 0.3, ts.Y * 0.4, 0.1), hinge * CF(ts.X * 0.14, -ts.Y * 0.72, -0.05) * A(0, 0, rad(-10)), C.ScarfDark, Enum.Material.Fabric)
	fin(front, ut, hinge * CF(ts.X * 0.16, -ts.Y * 0.92, -0.05) * A(0, 0, math.pi), ts.Y * 0.16, ts.X * 0.3, 0.1, C.ScarfDark, Enum.Material.Fabric)

	------ cape: an olive cloak from the shoulders to the knees, torn into ragged points at the bottom
	local cape = group("Cape")
	local back = ut.CFrame * CF(0, ts.Y * 0.38, ts.Z * 0.56)
	local capeLen = ts.Y * 2.1
	newPart(cape, ut, V3(ts.X * 1.3, capeLen * 0.62, 0.08), back * A(rad(-6), 0, 0) * CF(0, -capeLen * 0.31, 0), C.Scarf, Enum.Material.Fabric)
	for _, s in ipairs({ -1, 1 }) do -- it wraps a little round the shoulders
		newPart(cape, ut, V3(0.08, capeLen * 0.5, ts.Z * 0.7), ut.CFrame * CF(s * ts.X * 0.68, ts.Y * 0.1, ts.Z * 0.2) * A(rad(-4), 0, rad(-s * 6)), C.ScarfDark, Enum.Material.Fabric)
	end
	local strips = 6
	local lower = back * A(rad(-6), 0, 0) * CF(0, -capeLen * 0.62, 0)
	for i = 0, strips - 1 do
		local x = (i + 0.5) / strips * ts.X * 1.3 - ts.X * 0.65
		local len = capeLen * (0.22 + ((i * 37) % 5) * 0.05)
		local w = ts.X * 1.3 / strips
		newPart(cape, ut, V3(w * 1.02, len, 0.08), lower * CF(x, -len / 2, 0.004 * i), i % 2 == 0 and C.Scarf or C.ScarfDark, Enum.Material.Fabric)
		fin(cape, ut, lower * CF(x, -len, 0.004 * i) * A(0, 0, math.pi) * A(0, math.pi / 2, 0), capeLen * (0.1 + (i % 3) * 0.04), w * 1.0, 0.08, C.ScarfDark, Enum.Material.Fabric)
	end

	------ pendant: a small gold drill on a brown cord, hanging just below the scarf (it can glow green)
	local pend = group("Pendant")
	local hang = ut.CFrame * CF(0, ts.Y * 0.06, -ts.Z * 0.5 - 0.05)
	pend:SetAttribute("Hinge", ut.CFrame:ToObjectSpace(hang))
	for i = 1, 10 do
		local side = i <= 5 and -1 or 1
		local k = ((i - 1) % 5) / 4
		local a = (ut.CFrame * CF(side * ts.X * 0.2, ts.Y * 0.36, -ts.Z * 0.48)).Position
		newPart(pend, ut, V3(0.05, 0.05, 0.05), CF(a:Lerp(hang.Position, k)), C.Cord, Enum.Material.Fabric, Enum.PartType.Ball).Name = "Cord"
	end
	local pl = ts.Y * 0.3
	drillInto(pend, ut, pl, hang * CF(0, -pl / 2 - 0.04, 0) * A(0, 0, math.pi), C.Gold, C.GoldGlow, Enum.Material.Metal)
	local lightPart = newPart(pend, ut, V3(0.1, 0.1, 0.1), hang * CF(0, -pl / 2, -0.15), C.Gold); lightPart.Name = "PendantLight"; lightPart.Transparency = 1
	local light = Instance.new("PointLight"); light.Name = "Glow"; light.Color = C.Green; light.Range = 6; light.Brightness = 0; light.Parent = lightPart
	pend:SetAttribute("Glow", 0)

	------ belt, sash and shorts
	local belt = group("Belt")
	local top = lt.CFrame * CF(0, ls.Y * 0.32, 0)
	newPart(belt, lt, V3(ls.X * 1.08, ls.Y * 0.3, ls.Z * 1.12), top, C.Belt, Enum.Material.Leather)
	newPart(belt, lt, V3(ls.X * 1.12, ls.Y * 0.3, ls.Z * 1.16), top * CF(0, -ls.Y * 0.26, 0) * A(0, 0, rad(-3)), C.Sash, Enum.Material.Fabric)
	newPart(belt, lt, V3(ls.X * 0.26, ls.Y * 0.62, 0.08), top * CF(-ls.X * 0.22, -ls.Y * 0.5, -ls.Z * 0.6) * A(0, 0, rad(8)), C.Sash, Enum.Material.Fabric) -- the sash's tail
	newPart(belt, lt, V3(ls.X * 0.3, ls.Y * 0.36, 0.06), top * CF(ls.X * 0.04, 0, -ls.Z * 0.58), C.Buckle, Enum.Material.Metal)
	newPart(belt, lt, V3(ls.X * 0.2, ls.Y * 0.2, 0.07), top * CF(ls.X * 0.04, 0, -ls.Z * 0.585), C.Belt, Enum.Material.Leather)
	local shorts = group("Shorts")
	for _, n in ipairs({ "LeftUpperLeg", "RightUpperLeg" }) do
		local u = bp(n)
		if u then newPart(shorts, u, u.Size * V3(1.2, 0.36, 1.2), u.CFrame * CF(0, -u.Size.Y * 0.18, 0), C.ShortsDark, Enum.Material.Fabric) end
	end

	------ wrapped socks and boots
	local socks, boots = group("Socks"), group("Boots")
	for _, side in ipairs({ "Left", "Right" }) do
		local ll, ft = bp(side .. "LowerLeg"), bp(side .. "Foot")
		if ll then
			local s = ll.Size
			newPart(socks, ll, s * V3(1.06, 0.9, 1.06), ll.CFrame * CF(0, s.Y * 0.02, 0), C.Socks, Enum.Material.Fabric)
			for k = 0, 1 do newPart(socks, ll, s * V3(1.1, 0.08, 1.1), ll.CFrame * CF(0, s.Y * (0.14 - k * 0.18), 0) * A(0, 0, rad(k == 0 and 4 or -4)), C.SocksDark, Enum.Material.Fabric) end
			newPart(boots, ll, s * V3(1.26, 0.36, 1.26), ll.CFrame * CF(0, -s.Y * 0.33, 0), C.Boots, Enum.Material.Leather)
			newPart(boots, ll, s * V3(1.36, 0.12, 1.36), ll.CFrame * CF(0, -s.Y * 0.14, 0), C.BootsCuff, Enum.Material.Leather)
		end
		if ft then
			local s = ft.Size
			newPart(boots, ft, s * V3(1.3, 1.5, 1.32), ft.CFrame * CF(0, s.Y * 0.18, -s.Z * 0.08), C.Boots, Enum.Material.Leather)
			newPart(boots, ft, s * V3(1.34, 0.35, 1.36), ft.CFrame * CF(0, -s.Y * 0.38, -s.Z * 0.08), Color3.fromRGB(40, 30, 28), Enum.Material.Leather) -- sole
		end
	end

	------ the digging drill hanging at the right hip from a strap loop
	local hip = group("HipDrill")
	local hipCF = lt.CFrame * CF(ls.X * 0.68, -ls.Y * 0.35, ls.Z * 0.05) * A(rad(-12), 0, rad(-8))
	local dl = ts.Y * 0.95
	drillInto(hip, lt, dl, hipCF * CF(0, -dl / 2, 0) * A(0, 0, math.pi), C.Steel, C.SteelDark, Enum.Material.Metal)
	newPart(hip, lt, V3(ls.X * 0.36, ls.Y * 0.18, ls.Z * 0.5), hipCF * CF(0, -dl * 0.08, 0), C.Belt, Enum.Material.Leather) -- the loop
	newPart(hip, lt, V3(0.08, ls.Y * 0.5, 0.18), hipCF * CF(-ls.X * 0.1, ls.Y * 0.2, 0), C.Belt, Enum.Material.Leather)

	model.PrimaryPart = model:FindFirstChild("HumanoidRootPart")
	return model
end

---------------------------------------------------------------- posing (client or server)
local cache = setmetatable({}, { __mode = "k" })
local function info(model)
	local c = cache[model]
	if c then return c end
	c = { joints = {}, riders = {}, state = { down = 0, glow = 0, swing = 0, scarf = 0 } }
	for _, j in ipairs(model:GetDescendants()) do
		if j:IsA("Motor6D") and j.Part0 and j.Part1 then
			table.insert(c.joints, { name = j.Name, p0 = j.Part0, p1 = j.Part1, c0 = j.C0, c1 = j.C1 })
		elseif j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
			table.insert(c.joints, { name = j.Name, p0 = j.Attachment0.Parent, p1 = j.Attachment1.Parent, c0 = j.Attachment0.CFrame, c1 = j.Attachment1.CFrame })
		end
	end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("Ride") then
			local grp = p.Parent
			local hinged = grp and grp:GetAttribute("Hinge") and grp or (grp and grp.Parent and grp.Parent:GetAttribute("Hinge") and grp.Parent) or nil
			table.insert(c.riders, { p = p, ride = model:FindFirstChild(p:GetAttribute("Ride")), rel = p:GetAttribute("RideCF"), eyes = p:GetAttribute("RideCFEyes"),
				group = hinged and hinged.Name, hinge = hinged and hinged:GetAttribute("Hinge") })
		end
	end
	cache[model] = c
	return c
end

function M.Get()
	local src = ReplicatedStorage:FindFirstChild("LagannPilot")
	if not (src and src:IsA("Model")) then return nil end
	local m = src:Clone()
	for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
	return m
end

function M.SetGoggles(model, a) info(model).state.down = math.clamp(a, 0, 1) end
function M.SetPendantSwing(model, angle) info(model).state.swing = angle end
function M.SetScarfOpen(model, a) info(model).state.scarf = math.clamp(a, 0, 1) end
function M.SetPendantGlow(model, a)
	a = math.clamp(a, 0, 1)
	local pend = model:FindFirstChild("Pendant")
	if not pend then return end
	for _, p in ipairs(pend:GetDescendants()) do
		if p:IsA("BasePart") and p.Name == "Glow" then
			p.Color = M.COLORS.GoldGlow:Lerp(M.COLORS.Green, a)
			p.Material = a > 0.05 and Enum.Material.Neon or Enum.Material.Metal
		end
	end
	for _, l in ipairs(pend:GetDescendants()) do if l:IsA("PointLight") then l.Brightness = 3 * a end end
end
function M.SetHidden(model, names, hidden)
	for _, n in ipairs(names) do
		local x = model:FindFirstChild(n)
		if x then
			local list = x:IsA("BasePart") and { x } or x:GetDescendants()
			if x:IsA("BasePart") then for _, d in ipairs(x:GetChildren()) do table.insert(list, d) end end
			for _, p in ipairs(list) do
				if p:IsA("BasePart") then
					if hidden then
						if p:GetAttribute("ShownT") == nil then p:SetAttribute("ShownT", p.Transparency) end
						p.Transparency = 1
					elseif p:GetAttribute("ShownT") ~= nil then
						p.Transparency = p:GetAttribute("ShownT"); p:SetAttribute("ShownT", nil)
					end
				elseif p:IsA("Decal") then
					p.Transparency = hidden and 1 or 0
				end
			end
		end
	end
end

-- Pose(model, rootCF, pose): forward kinematics from the root; pose[jointName] = an extra CFrame turn at that joint
function M.Pose(model, rootCF, pose)
	local c = info(model)
	pose = pose or {}
	local root = model:FindFirstChild("HumanoidRootPart")
	local where = { [root] = rootCF }
	local moved = true
	while moved do
		moved = false
		for _, j in ipairs(c.joints) do
			if where[j.p0] and not where[j.p1] then
				where[j.p1] = where[j.p0] * j.c0 * (pose[j.name] or CFrame.identity) * j.c1:Inverse()
				moved = true
			end
		end
	end
	local parts, cfs = {}, {}
	for p, cf in pairs(where) do table.insert(parts, p); table.insert(cfs, cf) end
	local st = c.state
	for _, r in ipairs(c.riders) do
		local base = r.ride and where[r.ride]
		if base then
			local rel = r.rel
			if r.eyes then rel = rel:Lerp(r.eyes, st.down) end
			if r.group == "ScarfFront" and st.scarf > 0 then
				rel = r.hinge * A(0, rad(-80 * st.scarf), rad(-25 * st.scarf)) * r.hinge:Inverse() * rel
			elseif r.group == "Pendant" and st.swing ~= 0 then
				rel = r.hinge * A(0, 0, st.swing) * r.hinge:Inverse() * rel
			end
			table.insert(parts, r.p); table.insert(cfs, base * rel)
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	return where
end

return M
