--[[ DarkestmanPilot - DARKESTMAN, the game owner, as the Gurren pilot for the Gurren Lagann cutscene.
  A poseable R15 character in the same style as LagannPilot (Simon): every accessory is real 3D parts riding on a body
  part (attributes "Ride" + "RideCF"), so LagannPilot.Pose / SetGoggles / SetHidden work on him too.

  Look: tall and lean, bare chest with a red flame tattoo, a big blue spiky mane swept up and back, pointed red
  sunglasses (Goggles group: RideCF = pushed up on the forehead, RideCFEyes = over the eyes; LagannPilot.SetGoggles
  0..1 moves them), a long red cape (Cape group, rows tagged CapeRow 1-4, hinge at the shoulders: CapeHinge), a white
  sash, dark pants and black boots. Classic Roblox head with the Smile face (the same one Simon uses).

  API
    DarkestmanPilot.Build()  -> builds the model and stores it as ReplicatedStorage.DarkestmanModel (run once in Studio)
    DarkestmanPilot.Get()    -> a fresh anchored clone (nil if it isn't there)
    DarkestmanPilot.Flutter(model, t, strength) -> after a Pose: blows the cape (call every frame)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local M = {}
local V3, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

M.SCALE = 75 / 69 -- 6 ft 3 in (Average 5 ft 9 in is scale 1)
M.FACE_TEXTURE = "rbxassetid://144080495" -- the classic Smile decal (the same one LagannPilot uses)
M.COLORS = {
	Skin = Color3.fromRGB(196, 136, 96),
	Hair = Color3.fromRGB(44, 92, 205), HairHi = Color3.fromRGB(86, 146, 240),
	Shades = Color3.fromRGB(255, 70, 40), Lens = Color3.fromRGB(70, 8, 10),
	Tattoo = Color3.fromRGB(190, 30, 34),
	Cape = Color3.fromRGB(206, 28, 36), CapeIn = Color3.fromRGB(140, 18, 26),
	Pants = Color3.fromRGB(58, 62, 84), Sash = Color3.fromRGB(232, 226, 214),
	Boots = Color3.fromRGB(34, 30, 32), Belt = Color3.fromRGB(90, 58, 40),
}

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
local function ellipsoid(group, ride, size, cf, color)
	local p = newPart(group, ride, size, cf, color)
	local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.Sphere; m.Parent = p
	return p
end
-- a triangle pointing along +Y of `base`, flat in base's YZ plane (two wedges back to back)
local function fin(group, ride, base, len, width, thick, color, mat)
	local size = V3(thick, len, width / 2)
	local a = newPart(group, ride, size, base * CF(0, len / 2, -width / 4), color, mat, nil, "WedgePart")
	local b = newPart(group, ride, size, base * CF(0, len / 2, width / 4) * A(0, math.pi, 0), color, mat, nil, "WedgePart")
	return a, b
end

function M.Build()
	local C = M.COLORS
	local d = Instance.new("HumanoidDescription")
	d.HeadColor = C.Skin; d.LeftArmColor = C.Skin; d.RightArmColor = C.Skin; d.TorsoColor = C.Skin
	d.LeftLegColor = C.Pants; d.RightLegColor = C.Pants
	local model = Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	model.Name = "DarkestmanModel"
	model:ScaleTo(M.SCALE)
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local animate = model:FindFirstChild("Animate"); if animate then animate:Destroy() end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false end
		if p:IsA("Clothing") or p:IsA("ShirtGraphic") then p:Destroy() end
	end
	model:PivotTo(CF(0, 500, 0))
	local function bp(n) return model:FindFirstChild(n) end
	local head, ut, lt = bp("Head"), bp("UpperTorso"), bp("LowerTorso")
	local function group(name) local g = Instance.new("Model"); g.Name = name; g.Parent = model; return g end

	------ face: the classic Roblox head shape with the Smile decal (the dynamic head is hidden under it)
	local fc = head:FindFirstChildOfClass("FaceControls"); if fc then fc:Destroy() end
	for _, x in ipairs(head:GetChildren()) do if x:IsA("Decal") then x:Destroy() end end
	head.Transparency = 1
	local faceGroup = group("Face")
	local hk = head.Size.Y / 1.25
	local classic = newPart(faceGroup, head, V3(2, 1, 1) * hk, head.CFrame, C.Skin)
	classic.Name = "ClassicHead"
	local hm = Instance.new("SpecialMesh"); hm.MeshType = Enum.MeshType.Head; hm.Scale = V3(1.25, 1.25, 1.25); hm.Parent = classic
	local face = Instance.new("Decal"); face.Name = "face"; face.Face = Enum.NormalId.Front; face.Texture = M.FACE_TEXTURE; face.Parent = classic
	local hs, ts, ls = head.Size, ut.Size, lt.Size

	------ hair: a big blue mane - a rounded cap and long spikes swept up and back, a few falling over the forehead
	local hair = group("Hair")
	local hc = head.CFrame * CF(0, hs.Y * 0.42, hs.Z * 0.2)
	ellipsoid(hair, head, V3(hs.X * 1.16, hs.Y * 0.62, hs.Z * 1.12), hc, C.Hair)
	ellipsoid(hair, head, V3(hs.X * 1.14, hs.Y * 1.0, hs.Z * 0.75), head.CFrame * CF(0, -hs.Y * 0.05, hs.Z * 0.32), C.Hair) -- (back of the head)
	-- { yaw (deg, 0 = straight back), tilt back from vertical (deg), length (x head height), width }
	local spikes = {
		{ 0, 35, 1.9, 0.55 }, { 25, 40, 1.8, 0.5 }, { -25, 40, 1.8, 0.5 }, { 55, 50, 1.6, 0.48 }, { -55, 50, 1.6, 0.48 },
		{ 85, 62, 1.35, 0.45 }, { -85, 62, 1.35, 0.45 }, { 12, 12, 1.7, 0.5 }, { -12, 12, 1.7, 0.5 }, { 40, 22, 1.5, 0.45 },
		{ -40, 22, 1.5, 0.45 }, { 0, 70, 1.5, 0.55 }, { 120, 75, 1.0, 0.4 }, { -120, 75, 1.0, 0.4 },
	}
	for i, s in ipairs(spikes) do
		local base = hc * A(0, rad(s[1]), 0) * A(rad(s[2]), 0, 0) * CF(0, hs.Y * 0.18, 0)
		fin(hair, head, base, hs.Y * s[3], hs.X * s[4], hs.X * 0.16, i % 3 == 0 and C.HairHi or C.Hair)
		fin(hair, head, base * A(0, math.pi / 2, 0), hs.Y * s[3] * 0.92, hs.X * s[4] * 0.8, hs.X * 0.14, C.Hair)
	end
	-- short spikes at the hairline, swept up off the forehead (the face stays clear)
	for _, s in ipairs({ { -0.3, -25 }, { 0, 0 }, { 0.3, 25 } }) do
		local base = head.CFrame * CF(hs.X * s[1], hs.Y * 0.5, -hs.Z * 0.3) * A(rad(-25), 0, rad(-s[2]))
		fin(hair, head, base, hs.Y * 0.7, hs.X * 0.3, hs.X * 0.1, C.HairHi)
	end

	------ the pointed red sunglasses ("Goggles" so LagannPilot.SetGoggles works: 1 = over the eyes, 0 = pushed up)
	local shades = group("Goggles")
	local eyeY, eyeZ = hs.Y * 0.19, -hs.Z * 0.65
	local lift = CF(0, hs.Y * 0.42, hs.Z * 0.06) * A(rad(-18), 0, 0) -- (head space: up on the forehead)
	local function shade(cf, color, size, class, shape)
		local p = newPart(shades, head, size, cf, color, nil, shape, class)
		local rel = p:GetAttribute("RideCF")
		p:SetAttribute("RideCFEyes", rel)
		p:SetAttribute("RideCF", lift * rel)
		return p
	end
	for _, side in ipairs({ -1, 1 }) do
		-- each lens: a sharp triangle pointing up and out, flat to the face
		local centre = head.CFrame * CF(side * hs.X * 0.2, eyeY, eyeZ)
		local base = centre * A(0, math.pi / 2, 0) * A(rad(side * 62), 0, 0)
		local len, width = hs.X * 0.62, hs.Y * 0.3
		local size = V3(hs.Z * 0.05, len, width / 2)
		shade(base * CF(0, len / 2 - len * 0.18, -width / 4), C.Shades, size, "WedgePart")
		shade(base * CF(0, len / 2 - len * 0.18, width / 4) * A(0, math.pi, 0), C.Shades, size, "WedgePart")
		local lsize = V3(hs.Z * 0.03, len * 0.72, width * 0.32)
		local l1 = shade(base * CF(-hs.Z * 0.03, len * 0.26, -width * 0.16), C.Lens, lsize, "WedgePart")
		local l2 = shade(base * CF(-hs.Z * 0.03, len * 0.26, width * 0.16) * A(0, math.pi, 0), C.Lens, lsize, "WedgePart")
		l1.Name = "Lens"; l2.Name = "Lens"
	end
	shade(head.CFrame * CF(0, eyeY + hs.Y * 0.02, eyeZ - hs.Z * 0.01), C.Shades, V3(hs.X * 0.16, hs.Y * 0.07, hs.Z * 0.05)) -- the bridge

	------ the red flame tattoo on the chest
	local tat = group("Tattoo")
	local chest = ut.CFrame * CF(0, ts.Y * 0.05, -ts.Z * 0.51)
	for _, t in ipairs({ { 0, 0.12, 0, 0.55 }, { -0.22, 0.05, 28, 0.45 }, { 0.22, 0.05, -28, 0.45 }, { -0.36, -0.12, 50, 0.32 }, { 0.36, -0.12, -50, 0.32 } }) do
		local base = chest * CF(ts.X * t[1], ts.Y * t[2], 0) * A(0, math.pi / 2, 0) * A(rad(t[3]), 0, 0) * CF(0, -ts.Y * t[4] * 0.5, 0)
		fin(tat, ut, base, ts.Y * t[4], ts.X * 0.12, ts.Z * 0.03, C.Tattoo)
	end

	------ the long red cape, from the shoulders to the calves, in four rows that blow in the wind
	local cape = group("Cape")
	local topY, backZ = ts.Y * 0.48, ts.Z * 0.55
	local hinge = ut.CFrame * CF(0, topY, backZ)
	cape:SetAttribute("CapeHinge", ut.CFrame:ToObjectSpace(hinge))
	newPart(cape, ut, V3(ts.X * 1.04, ts.Y * 0.07, ts.Z * 1.06), ut.CFrame * CF(0, topY + ts.Y * 0.02, 0), C.Cape) -- the collar over the shoulders
	local rowH = (ts.Y + ls.Y + bp("RightUpperLeg").Size.Y * 1.3) / 4
	for r = 1, 4 do
		local w = ts.X * (1.12 + r * 0.12)
		local y = topY - rowH * (r - 0.5)
		local outer = newPart(cape, ut, V3(w, rowH * 1.04, ts.Z * 0.07), ut.CFrame * CF(0, y, backZ + r * ts.Z * 0.06), C.Cape)
		local inner = newPart(cape, ut, V3(w * 0.96, rowH * 1.04, ts.Z * 0.03), ut.CFrame * CF(0, y, backZ + r * ts.Z * 0.06 - ts.Z * 0.05), C.CapeIn)
		outer:SetAttribute("CapeRow", r); inner:SetAttribute("CapeRow", r)
	end
	-- a ragged bottom edge
	for i = -2, 2 do
		local w = ts.X * 1.6
		local base = ut.CFrame * CF(i * w / 5, topY - rowH * 4, backZ + 4 * ts.Z * 0.06) * A(0, math.pi / 2, 0) * A(math.pi, 0, 0)
		local a, b = fin(cape, ut, base, rowH * (0.35 + (i % 2) * 0.25), w / 5, ts.Z * 0.07, C.Cape)
		a:SetAttribute("CapeRow", 5); b:SetAttribute("CapeRow", 5)
	end

	------ sash, belt, boots
	local sash = group("Sash")
	newPart(sash, lt, V3(ls.X * 1.08, ls.Y * 0.55, ls.Z * 1.12), lt.CFrame * CF(0, ls.Y * 0.15, 0), C.Sash)
	newPart(sash, lt, V3(ls.X * 0.22, ls.Y * 1.3, ls.Z * 0.12), lt.CFrame * CF(ls.X * 0.3, -ls.Y * 0.45, -ls.Z * 0.56) * A(0, 0, rad(-8)), C.Sash) -- the knot's tail
	newPart(sash, lt, V3(ls.X * 1.1, ls.Y * 0.18, ls.Z * 1.14), lt.CFrame * CF(0, -ls.Y * 0.2, 0), C.Belt)
	local boots = group("Boots")
	for _, side in ipairs({ "Left", "Right" }) do
		local foot, low = bp(side .. "Foot"), bp(side .. "LowerLeg")
		local fs, lls = foot.Size, low.Size
		newPart(boots, foot, V3(fs.X * 1.15, fs.Y * 1.25, fs.Z * 1.2), foot.CFrame * CF(0, fs.Y * 0.05, -fs.Z * 0.06), C.Boots)
		newPart(boots, low, V3(lls.X * 1.12, lls.Y * 0.55, lls.Z * 1.12), low.CFrame * CF(0, -lls.Y * 0.22, 0), C.Boots)
		newPart(boots, low, V3(lls.X * 1.16, lls.Y * 0.08, lls.Z * 1.16), low.CFrame * CF(0, lls.Y * 0.05, 0), C.Belt)
	end

	local old = ReplicatedStorage:FindFirstChild("DarkestmanModel"); if old then old:Destroy() end
	model.Parent = ReplicatedStorage
	return model
end

function M.Get()
	local src = ReplicatedStorage:FindFirstChild("DarkestmanModel")
	if not (src and src:IsA("Model")) then return nil end
	local m = src:Clone()
	for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
	return m
end

-- after LagannPilot.Pose: swing each cape row back and forth around the shoulder line (bigger further down)
function M.Flutter(model, t, strength)
	local cape = model:FindFirstChild("Cape")
	local ut = model:FindFirstChild("UpperTorso")
	if not (cape and ut) then return end
	strength = strength or 1
	local hinge = ut.CFrame * (cape:GetAttribute("CapeHinge") or CFrame.identity)
	local parts, cfs = {}, {}
	for _, p in ipairs(cape:GetChildren()) do
		local r = p:IsA("BasePart") and p:GetAttribute("CapeRow")
		if r then
			local a = strength * (0.22 + 0.06 * r + 0.07 * r * math.sin(t * 5.2 - r * 0.9))
			local roll = strength * 0.05 * r * math.sin(t * 3.1 + r)
			table.insert(parts, p); table.insert(cfs, hinge * A(a, 0, roll) * hinge:Inverse() * p.CFrame)
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

return M
