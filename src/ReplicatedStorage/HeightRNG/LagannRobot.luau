--[[ LagannRobot - the Lagann height's robot body, built from Roblox primitives (Parts, cylinders and
  ellipsoid SpecialMeshes; no uploaded assets).

  A compact, chunky robot: one oversized head-shaped body (red brow armour, a round forehead device, cyan eyes, a pale
  faceplate, red jaw armour, a beige-and-bronze dome on top, faceted navy armour round the sides and back), short arms
  with beige joints, navy upper armour, big red forearm guards and small grey hands, and two short thick red legs.

  API
    LagannRobot.Build(k)            -> Model "LagannRobot", anchored, standing on its pivot (ground centre, facing -Z).
                                       k = studs per design unit; at k = 1 it's 6.4 studs tall and 7.3 wide.
    LagannRobot.Fit(character, parent) -> builds it to the character's height and welds every piece to the matching
                                       body part (body -> UpperTorso, arms -> UpperArm / LowerArm / Hand, legs -> LowerLeg /
                                       Foot) so it walks and swings with the character. The avatar is hidden while it's worn
                                       and comes back when the robot is removed.

  Model layout
    LagannRobot
    |-- Pivot              invisible, ground centre (PrimaryPart)
    |-- Body               core, side and back armour, the dome, the bronze strip, the lower red band
    |-- FaceArmor          brow, navy frames, faceplate, eyes, nose ridge, mouth, cheek guards, jaw and chin
    |-- ForeheadDevice     navy ring, bronze ring, recessed pale centre, the bronze arch above it
    |-- LeftArm / RightArm     shoulder joint, upper armour, elbow joint, forearm guard
    |-- LeftHand / RightHand   palm, fingers, thumb
    |-- LeftLeg / RightLeg     hip joint, leg, foot
  Every part has a "Bone" attribute naming the character part Fit() welds it to. ]]

local LagannRobot = {}

local RED = Color3.fromRGB(198, 40, 46)
local DARK_RED = Color3.fromRGB(128, 22, 40)
local NAVY = Color3.fromRGB(38, 48, 72)
local FACE = Color3.fromRGB(206, 192, 178)
local BEIGE = Color3.fromRGB(186, 156, 124)
local BRONZE = Color3.fromRGB(166, 116, 72)
local CYAN = Color3.fromRGB(70, 205, 225)
local YELLOW_GREEN = Color3.fromRGB(205, 222, 70)
local PALE_BLUE = Color3.fromRGB(186, 200, 212)
local HAND = Color3.fromRGB(196, 192, 186)
local MOUTH = Color3.fromRGB(120, 84, 80)

local MATTE = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local CYL = Enum.PartType.Cylinder
local rad = math.rad

-- Lagann from your Blender model (ReplicatedStorage.LagannModel, Blender\Lagann\Lagann_v2.fbx): pieces named
-- "Group__Colour" (Face, Forehead, Crown, Body, Back, LeftArm, RightArm, LeftLeg, RightLeg). The body, face and top ride
-- on the UpperTorso; each arm and leg rides on the matching limb. A cockpit seat goes on top for the pilot.
-- Falls back to the old part-built robot (BuildProcedural) when the model isn't there.
local BONES = {
	Body = "UpperTorso", Back = "UpperTorso", Face = "UpperTorso", Forehead = "UpperTorso", Crown = "UpperTorso",
	LeftArm = "LeftUpperArm", RightArm = "RightUpperArm", LeftLeg = "LeftLowerLeg", RightLeg = "RightLowerLeg",
}
LagannRobot.MODEL_HEIGHT = 6.3 -- how tall the body is at k = 1 (the seat goes on top of that)
function LagannRobot.Build(k)
	k = k or 1
	local tmpl = game:GetService("ReplicatedStorage"):FindFirstChild("LagannModel")
	if not (tmpl and tmpl:IsA("Model")) then return LagannRobot.BuildProcedural(k) end
	local model = tmpl:Clone()
	model.Name = "LagannRobot"
	local _, size = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * (LagannRobot.MODEL_HEIGHT * k / size.Y))
	local cf
	cf, size = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
	model:PivotTo(CFrame.new())
	cf, size = model:GetBoundingBox()
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
			p:SetAttribute("Bone", BONES[p:GetAttribute("Group") or ""] or "UpperTorso")
		end
	end
	-- the cockpit seat on top (the pilot sits here)
	local cockpit = Instance.new("Model"); cockpit.Name = "Cockpit"; cockpit.Parent = model
	local top = size.Y
	local zc = cf.Position.Z + size.Z * 0.12 -- (a little behind the middle, over the beige top)
	local function seatPart(name, s, c, color, mat, shape)
		local p = Instance.new("Part")
		p.Name = name; p.Size = s * k; p.CFrame = c; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
		if shape then p.Shape = shape end
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p:SetAttribute("Bone", "UpperTorso"); p.Parent = cockpit
		return p
	end
	local function at(x, y, z, rx) return CFrame.new(x * k, top + y * k, zc + z * k) * CFrame.Angles(math.rad(rx or 0), 0, 0) end
	local NAVY, RED = Color3.fromRGB(48, 66, 81), Color3.fromRGB(204, 36, 53)
	seatPart("SeatBase", Vector3.new(1.5, 0.3, 1.4), at(0, -0.05, 0), Color3.fromRGB(164, 124, 97), Enum.Material.Metal)
	seatPart("Seat", Vector3.new(1.3, 0.22, 1.2), at(0, 0.18, 0), NAVY)
	seatPart("SeatBack", Vector3.new(1.3, 1.15, 0.24), at(0, 0.73, 0.66, -10), NAVY)
	seatPart("SeatBackTrim", Vector3.new(1.38, 0.16, 0.3), at(0, 1.28, 0.75, -10), RED)
	for _, s in ipairs({ -1, 1 }) do
		seatPart("Armrest", Vector3.new(0.18, 0.4, 1.0), at(s * 0.74, 0.4, 0.05), RED)
	end
	local seatTop = seatPart("SeatTop", Vector3.new(0.2, 0.05, 0.2), at(0, 0.29, -0.05), NAVY)
	seatTop.Transparency = 1 -- marks where the pilot's hips go
	return model
end

function LagannRobot.BuildProcedural(k)
	k = k or 1
	local model = Instance.new("Model")
	model.Name = "LagannRobot"

	local groups = {}
	local function group(name)
		if not groups[name] then
			local g = Instance.new("Model"); g.Name = name; g.Parent = model
			groups[name] = g
		end
		return groups[name]
	end
	-- a CFrame in design units (rotations in degrees)
	local function at(x, y, z, rx, ry, rz)
		return CFrame.new(x * k, y * k, z * k) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0))
	end
	local function part(g, name, bone, size, cf, color, mat, shape, class)
		local p = Instance.new(class or "Part")
		p.Name = name
		p.Size = size * k
		p.CFrame = cf
		p.Color = color
		p.Material = mat or MATTE
		if shape then p.Shape = shape end
		p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false; p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p:SetAttribute("Bone", bone)
		p.Parent = group(g)
		return p
	end
	local function ellipsoid(g, name, bone, size, cf, color, mat)
		local p = part(g, name, bone, size, cf, color, mat)
		local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Sphere; mesh.Parent = p
		return p
	end
	-- a cylinder whose axis runs along Z (front to back) / X (side to side)
	local function discZ(g, name, bone, dia, depth, x, y, z, color, mat)
		return part(g, name, bone, Vector3.new(depth, dia, dia), at(x, y, z, 0, 90, 0), color, mat, CYL)
	end
	local function discX(g, name, bone, dia, len, x, y, z, color, mat)
		return part(g, name, bone, Vector3.new(len, dia, dia), at(x, y, z), color, mat, CYL)
	end
	local V = Vector3.new

	local pivot = part("Body", "Pivot", "UpperTorso", V(0.2, 0.2, 0.2), at(0, 0, 0), NAVY)
	pivot.Transparency = 1
	pivot.Parent = model

	------------------------------------------------------------ the central body (y 1.3 to 5.3, plus the dome to 6.3)
	part("Body", "Core", "UpperTorso", V(4.0, 4.0, 3.2), at(0, 3.3, 0), NAVY)
	for _, s in ipairs({ -1, 1 }) do
		part("Body", "SideArmor", "UpperTorso", V(0.4, 3.3, 2.7), at(s * 2.05, 3.25, 0.05), NAVY)
		-- chamfered back corners and the faceted back
		part("Body", "BackCorner", "UpperTorso", V(0.7, 3.2, 0.7), at(s * 1.85, 3.3, 1.45, 0, 45, 0), NAVY)
		part("Body", "BackFacet", "UpperTorso", V(1.4, 2.6, 0.35), at(s * 1.05, 3.35, 1.68, 0, s * 18, 0), NAVY)
		-- side lobes behind the face frame
		part("Body", "SideLobe", "UpperTorso", V(0.35, 1.6, 1.8), at(s * 2.25, 3.9, -0.2), NAVY)
	end
	part("Body", "BackPlate", "UpperTorso", V(1.5, 3.0, 0.4), at(0, 3.4, 1.78), NAVY)
	part("Body", "BackRidge", "UpperTorso", V(2.4, 0.3, 0.3), at(0, 4.65, 1.8), Color3.fromRGB(48, 60, 88))
	part("Body", "BottomBack", "UpperTorso", V(3.8, 0.55, 0.55), at(0, 1.4, 1.35, 45, 0, 0), NAVY)
	-- the red band round the lower front
	part("Body", "LowerBand", "UpperTorso", V(3.9, 0.75, 1.9), at(0, 1.62, -0.75), RED)
	part("Body", "LowerBandEdge", "UpperTorso", V(3.7, 0.5, 0.5), at(0, 1.35, -1.55, 45, 0, 0), RED)
	-- the dome: beige, with a bronze strip over the top from front to back
	ellipsoid("Body", "Dome", "UpperTorso", V(4.1, 2.6, 3.4), at(0, 5.0, 0.05), BEIGE)
	part("Body", "DomeRim", "UpperTorso", V(4.15, 0.25, 3.35), at(0, 4.98, 0.05), BRONZE, METAL)
	for i = 0, 8 do
		local th = rad(28 + i * 15.5)                           -- 0 = straight forward, 180 = straight back
		local y, z = 5.0 + 1.32 * math.sin(th), 0.05 - 1.72 * math.cos(th)
		local tan = Vector3.new(0, 1.32 * math.cos(th), 1.72 * math.sin(th)).Unit
		local nrm = Vector3.new(0, math.sin(th) / 1.32, -math.cos(th) / 1.72).Unit
		local pos = Vector3.new(0, y, z) * k
		part("Body", "BronzeStrip", "UpperTorso", V(0.75, 0.16, 0.62), CFrame.lookAt(pos, pos + tan, nrm), BRONZE, METAL)
	end
	------------------------------------------------------------ the cockpit seat on top (the pilot sits here)
	part("Cockpit", "SeatBase", "UpperTorso", V(1.5, 0.3, 1.4), at(0, 6.22, 0.2), BRONZE, METAL)
	part("Cockpit", "Seat", "UpperTorso", V(1.3, 0.22, 1.2), at(0, 6.4, 0.2), NAVY)
	part("Cockpit", "SeatBack", "UpperTorso", V(1.3, 1.15, 0.24), at(0, 6.95, 0.86, -10, 0, 0), NAVY)
	part("Cockpit", "SeatBackTrim", "UpperTorso", V(1.38, 0.16, 0.3), at(0, 7.5, 0.95, -10, 0, 0), RED)
	for _, s in ipairs({ -1, 1 }) do
		part("Cockpit", "Armrest", "UpperTorso", V(0.18, 0.4, 1.0), at(s * 0.74, 6.62, 0.25), RED)
		part("Cockpit", "Lever", "UpperTorso", V(0.1, 0.45, 0.1), at(s * 0.74, 6.95, -0.15, -20, 0, 0), Color3.fromRGB(60, 60, 66), METAL)
		part("Cockpit", "LeverKnob", "UpperTorso", V(0.18, 0.18, 0.18), at(s * 0.74, 7.17, -0.23), YELLOW_GREEN, nil, Enum.PartType.Ball)
	end
	local seatTop = part("Cockpit", "SeatTop", "UpperTorso", V(0.2, 0.05, 0.2), at(0, 6.51, 0.15), NAVY)
	seatTop.Transparency = 1 -- marks where the pilot's hips go
	discX("Body", "TopKnob", "UpperTorso", 0.5, 1.15, 0, 6.05, 1.2, BEIGE)

	------------------------------------------------------------ the face
	for _, s in ipairs({ -1, 1 }) do
		-- broad red brow, dipping to a V in the middle, with navy framing at the outer ends
		part("FaceArmor", "Brow", "UpperTorso", V(2.05, 0.72, 0.42), at(s * 0.98, 4.38, -1.74, 0, 0, s * 13), RED)
		part("FaceArmor", "BrowFrame", "UpperTorso", V(0.5, 1.5, 0.7), at(s * 2.0, 4.25, -1.5, 0, s * -12, 0), NAVY)
		-- yellow-green accents over angled cyan eyes, set in under the brow
		part("FaceArmor", "EyeAccent", "UpperTorso", V(0.8, 0.12, 0.1), at(s * 0.62, 4.0, -1.86, 0, 0, s * 14), YELLOW_GREEN)
		local eye = part("FaceArmor", "Eye", "UpperTorso", V(0.78, 0.17, 0.1), at(s * 0.62, 3.84, -1.85, 0, 0, s * 14), CYAN, Enum.Material.Neon)
		eye.CastShadow = false
		part("FaceArmor", "EyeSocket", "UpperTorso", V(0.95, 0.42, 0.1), at(s * 0.62, 3.9, -1.81, 0, 0, s * 14), Color3.fromRGB(70, 60, 62))
		-- cheek planes and cheek guards
		part("FaceArmor", "CheekPlane", "UpperTorso", V(0.6, 1.0, 0.3), at(s * 0.95, 3.4, -1.74, 0, s * -22, s * 6), FACE)
		part("FaceArmor", "CheekGuard", "UpperTorso", V(0.9, 1.5, 0.6), at(s * 1.45, 2.65, -1.5, 0, s * -25, s * -10), RED)
		part("FaceArmor", "JawSide", "UpperTorso", V(1.1, 0.6, 0.55), at(s * 0.85, 2.0, -1.68, 0, s * 20, s * -18), RED)
	end
	part("FaceArmor", "Faceplate", "UpperTorso", V(2.5, 1.6, 0.35), at(0, 3.45, -1.66), FACE)
	part("FaceArmor", "MouthPlate", "UpperTorso", V(1.25, 0.8, 0.3), at(0, 2.62, -1.7), FACE)
	part("FaceArmor", "LowerFace", "UpperTorso", V(3.7, 1.15, 0.5), at(0, 2.15, -1.58), RED)
	part("FaceArmor", "BrowV", "UpperTorso", V(0.7, 0.45, 0.42), at(0, 4.05, -1.74, 0, 0, 45), RED)
	-- the dark red nose ridge, running down from the brow's V
	part("FaceArmor", "NoseRidge", "UpperTorso", V(0.22, 1.05, 0.2), at(0, 3.45, -1.88), DARK_RED)
	part("FaceArmor", "NoseTip", "UpperTorso", V(0.22, 0.24, 0.24), at(0, 2.9, -1.86, 45, 0, 0), DARK_RED)
	part("FaceArmor", "Mouth", "UpperTorso", V(0.55, 0.08, 0.06), at(0, 2.5, -1.86), MOUTH)
	-- red armour round the lower face: jaw, chin
	part("FaceArmor", "Jaw", "UpperTorso", V(1.4, 0.55, 0.5), at(0, 1.92, -1.75), RED)
	part("FaceArmor", "Chin", "UpperTorso", V(0.85, 0.45, 0.3), at(0, 2.0, -2.0, -15, 0, 0), RED)

	------------------------------------------------------------ the forehead device (concentric rings, recessed centre)
	discZ("ForeheadDevice", "OuterRing", "UpperTorso", 1.05, 0.38, 0, 4.72, -1.9, NAVY)
	discZ("ForeheadDevice", "BronzeRing", "UpperTorso", 0.74, 0.5, 0, 4.72, -1.92, BRONZE, METAL)
	discZ("ForeheadDevice", "Centre", "UpperTorso", 0.44, 0.44, 0, 4.72, -1.93, PALE_BLUE)
	-- the bronze arch above it, running up onto the dome
	for _, s in ipairs({ -1, 1 }) do
		part("ForeheadDevice", "ArchPost", "UpperTorso", V(0.22, 0.65, 0.3), at(s * 0.36, 5.38, -1.58, -12, 0, 0), BRONZE, METAL)
	end
	part("ForeheadDevice", "ArchTop", "UpperTorso", V(0.94, 0.22, 0.42), at(0, 5.72, -1.45, -25, 0, 0), BRONZE, METAL)

	------------------------------------------------------------ arms (each side separate, ready to pose)
	for _, s in ipairs({ -1, 1 }) do
		local side = s < 0 and "Left" or "Right"
		local arm, hand = side .. "Arm", side .. "Hand"
		local ua, la, h = side .. "UpperArm", side .. "LowerArm", side .. "Hand"
		discX(arm, "ShoulderJoint", ua, 0.95, 0.55, s * 2.5, 4.2, 0, BEIGE)
		discX(arm, "ShoulderCap", ua, 0.6, 0.62, s * 2.5, 4.2, 0, BRONZE, METAL)
		-- tall navy upper armour, stepped at the top
		part(arm, "UpperArmor", ua, V(0.95, 1.9, 1.15), at(s * 3.05, 4.55, 0), NAVY)
		part(arm, "UpperArmorTop", ua, V(0.6, 0.55, 0.95), at(s * 3.18, 5.72, 0.05), NAVY)
		part(arm, "UpperArmorEdge", ua, V(0.18, 1.6, 0.9), at(s * 2.6, 4.55, 0), Color3.fromRGB(52, 64, 92))
		discX(arm, "ElbowJoint", la, 0.6, 0.85, s * 3.05, 3.35, 0, BEIGE)
		-- the big red forearm guard
		part(arm, "Forearm", la, V(1.2, 1.4, 1.25), at(s * 3.05, 2.55, 0), RED)
		part(arm, "ForearmCuff", la, V(1.28, 0.22, 1.32), at(s * 3.05, 3.12, 0), Color3.fromRGB(170, 32, 40))
		part(arm, "ForearmPlate", la, V(0.22, 0.95, 0.9), at(s * 3.7, 2.55, 0), RED)
		-- small light-grey mechanical hand
		part(hand, "Wrist", h, V(0.45, 0.2, 0.45), at(s * 3.05, 1.76, 0), Color3.fromRGB(120, 118, 116))
		part(hand, "Palm", h, V(0.6, 0.45, 0.62), at(s * 3.05, 1.45, 0), HAND)
		for f = -1, 1 do
			part(hand, "Finger", h, V(0.15, 0.32, 0.15), at(s * 3.05, 1.08, f * 0.19), HAND)
		end
		part(hand, "Thumb", h, V(0.15, 0.3, 0.17), at(s * 2.72, 1.32, -0.2, 0, 0, s * 25), HAND)
	end

	------------------------------------------------------------ legs
	for _, s in ipairs({ -1, 1 }) do
		local side = s < 0 and "Left" or "Right"
		local leg = side .. "Leg"
		discX(leg, "HipJoint", side .. "LowerLeg", 0.7, 0.9, s * 0.85, 1.25, 0.1, NAVY)
		part(leg, "Leg", side .. "LowerLeg", V(0.95, 0.8, 0.95), at(s * 0.85, 0.85, 0.05), RED)
		part(leg, "Foot", side .. "Foot", V(1.1, 0.48, 1.4), at(s * 0.85, 0.24, -0.12), RED)
		part(leg, "Toe", side .. "Foot", V(1.0, 0.3, 0.3), at(s * 0.85, 0.3, -0.82, 45, 0, 0), RED)
	end

	model.PrimaryPart = pivot
	model.WorldPivot = pivot.CFrame
	return model
end

-- How tall the robot is at k = 1 (to the top of the seat back)
LagannRobot.HEIGHT = 7.6

-- the avatar's own look: body parts, accessory handles, the face
local function isAvatarBit(character, d)
	if d:IsA("BasePart") then
		if d.Name == "HumanoidRootPart" then return false end
		return d.Parent == character or (d.Parent and d.Parent:IsA("Accessory") and d.Parent.Parent == character)
	end
	return d:IsA("Decal") and d.Parent and d.Parent.Name == "Head" and d.Parent.Parent == character
end
local function hideAvatar(character, saved)
	for _, d in ipairs(character:GetDescendants()) do
		if isAvatarBit(character, d) and saved[d] == nil then
			saved[d] = d.Transparency; d.Transparency = 1
		end
	end
end

-- a small posed copy of the avatar in the cockpit seat (welded to the seat; its limbs are posed through the joints)
LagannRobot.PILOT_SIZE = 0.42 -- the pilot's standing height, as a fraction of the robot's height
local SIT = { -- extra joint rotation (degrees, about X): hips forward, knees bent, hands on the levers
	LeftHip = 90, RightHip = 90, LeftKnee = -90, RightKnee = -90,
	LeftShoulder = 40, RightShoulder = 40, LeftElbow = 35, RightElbow = 35,
}
-- A chain of small links round a character's neck with a glowing core drill hanging at the chest
-- (ReplicatedStorage.LagannDrill if it's there, otherwise a little cone of parts). Parts go into `character`, anchored.
function LagannRobot.DrillChain(character)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso then return nil end
	local folder = Instance.new("Model"); folder.Name = "DrillChain"; folder.Parent = character
	local ts = torso.Size
	local top, dipY = ts.Y * 0.5, ts.Y * 0.16
	local CHAIN = Color3.fromRGB(200, 200, 208)
	local function piece(size, cf, color, mat, shape)
		local p = Instance.new("Part")
		p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.Metal
		if shape then p.Shape = shape end
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
		p.Parent = folder
		return p
	end
	-- the chain's path, in the torso's space: round the neck at the back, dipping down to the chest at the front
	local function at(th)
		local front = math.cos(th)                       -- 1 at the front, -1 at the back
		local link = ts.X * 0.075
		local x = math.sin(th) * ts.X * 0.34
		if front <= 0 then -- over the shoulders and round the back of the neck, on the surface
			return Vector3.new(x, top + link * 0.4, -front * (ts.Z * 0.5 + link * 0.3))
		end
		-- down the chest, lying on its surface
		local dip = front ^ 1.6
		local z = -(ts.Z * 0.5 + link * 0.4) * math.min(1, front * 3)
		return Vector3.new(x, top + link * 0.4 - dip * (top + link * 0.4 - dipY), z)
	end
	local N = 40
	local link = ts.X * 0.075
	for n = 0, N - 1 do
		local th = (n + 0.5) / N * math.pi * 2
		local p0, p1 = at(th - 0.05), at(th + 0.05)
		local pos = torso.CFrame:PointToWorldSpace(at(th))
		local dir = torso.CFrame:VectorToWorldSpace((p1 - p0).Unit)
		-- links alternate flat / upright, like a real chain
		local cf = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.pi / 2, n % 2 == 0 and 0 or math.pi / 2)
		piece(Vector3.new(link * 0.35, link, link * 1.3), cf, CHAIN, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	-- the bail and the core drill, tip down, hanging on the chest
	local hang = torso.CFrame * CFrame.new(at(0))
	piece(Vector3.new(link * 0.4, link * 1.6, link * 1.6), hang * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(255, 176, 40), Enum.Material.Metal, Enum.PartType.Cylinder)
	local len = ts.Y * 0.5
	local drill = game:GetService("ReplicatedStorage"):FindFirstChild("LagannDrill")
	if drill and drill:IsA("Model") then
		local d = drill:Clone(); d.Name = "CoreDrill"
		d:ScaleTo(d:GetScale() * (len / math.max(d:GetExtentsSize().Y, 0.01)))
		d:PivotTo(hang * CFrame.new(0, -link * 0.7 - len / 2, -link * 0.6) * CFrame.Angles(0, 0, math.pi))
		-- (the model's pivot isn't its centre) hang it by its top, just under the bail
		local bb, bs = d:GetBoundingBox()
		local wantTop = (hang * CFrame.new(0, -link * 0.6, -link * 0.6)).Position
		d:PivotTo(d:GetPivot() + (wantTop - (bb.Position + Vector3.new(0, bs.Y / 2, 0))))
		for _, p in ipairs(d:GetDescendants()) do
			if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true end
		end
		d.Parent = folder
	else
		for k = 0, 4 do
			local w = len * 0.42 * (1 - k / 5)
			piece(Vector3.new(len * 0.18, w, w), hang * CFrame.new(0, -link - k * len * 0.18, -link * 0.6) * CFrame.Angles(0, 0, math.pi / 2),
				k % 2 == 0 and Color3.fromRGB(170, 175, 185) or Color3.fromRGB(110, 255, 140), k % 2 == 0 and Enum.Material.Metal or Enum.Material.Neon, Enum.PartType.Cylinder)
		end
	end
	local glow = Instance.new("PointLight"); glow.Color = Color3.fromRGB(110, 255, 140); glow.Range = len * 6; glow.Brightness = 0.8
	glow.Parent = folder:FindFirstChildWhichIsA("BasePart")
	return folder
end

function LagannRobot.SeatPilot(robot, desc, robotHeight)
	local seat = robot:FindFirstChild("SeatTop", true)
	if not (seat and desc) then return nil end
	local ok, pilot = pcall(function()
		return game:GetService("Players"):CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not pilot or not robot.Parent then
		if ok and pilot then pilot:Destroy() end
		return nil
	end
	pilot.Name = "Pilot"
	local hum = pilot:FindFirstChildOfClass("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.EvaluateStateMachine = false
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	local animate = pilot:FindFirstChild("Animate"); if animate then animate:Destroy() end
	for _, d in ipairs(pilot:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true
		elseif d:IsA("BillboardGui") then d:Destroy() end
	end
	pilot:ScaleTo(pilot:GetScale() * (robotHeight * LagannRobot.PILOT_SIZE / pilot:GetExtentsSize().Y))
	-- sit: forward kinematics from the root, with the sitting rotation added at each joint
	-- (works for both Motor6D joints and the newer AnimationConstraint joints)
	local joints = {}
	for _, j in ipairs(pilot:GetDescendants()) do
		if j:IsA("Motor6D") and j.Part0 and j.Part1 then
			table.insert(joints, { name = j.Name, p0 = j.Part0, p1 = j.Part1, c0 = j.C0, c1 = j.C1 })
		elseif j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
			local x0, x1 = j.Attachment0, j.Attachment1
			table.insert(joints, { name = j.Name, p0 = x0.Parent, p1 = x1.Parent, c0 = x0.CFrame, c1 = x1.CFrame })
		end
	end
	local root = pilot.HumanoidRootPart
	local done = { [root] = true }
	local moved = true
	while moved do
		moved = false
		for _, j in ipairs(joints) do
			if done[j.p0] and not done[j.p1] then
				local turn = SIT[j.name] and CFrame.Angles(math.rad(SIT[j.name]), 0, 0) or CFrame.identity
				j.p1.CFrame = j.p0.CFrame * j.c0 * turn * j.c1:Inverse()
				done[j.p1] = true; moved = true
			end
		end
	end
	-- accessories follow their body part
	for _, acc in ipairs(pilot:GetChildren()) do
		if acc:IsA("Accessory") then
			local h = acc:FindFirstChild("Handle")
			local w = h and (h:FindFirstChildWhichIsA("Weld") or h:FindFirstChildWhichIsA("RigidConstraint"))
			if w and w:IsA("Weld") and w.Part0 and w.Part1 then
				local other = w.Part0 == h and w.Part1 or w.Part0
				if other == w.Part1 then h.CFrame = other.CFrame * w.C1 * w.C0:Inverse() else h.CFrame = other.CFrame * w.C0 * w.C1:Inverse() end
			elseif w and w:IsA("RigidConstraint") and w.Attachment0 and w.Attachment1 then
				local a0, a1 = w.Attachment0, w.Attachment1
				if a1.Parent == h then h.CFrame = a0.WorldCFrame * a1.CFrame:Inverse() else h.CFrame = a1.WorldCFrame * a0.CFrame:Inverse() end
			end
		end
	end
	-- hips on the seat, facing the robot's front
	local lt = pilot:FindFirstChild("LowerTorso") or root
	local want = seat.CFrame * CFrame.new(0, lt.Size.Y * 0.35, 0)
	local move = want * lt.CFrame:Inverse()
	for _, d in ipairs(pilot:GetDescendants()) do
		if d:IsA("BasePart") then d.CFrame = move * d.CFrame end
	end
	-- the drill chain: a little core drill on a chain round the pilot's neck
	LagannRobot.DrillChain(pilot)
	-- welded to the seat as one rigid piece
	for _, d in ipairs(pilot:GetDescendants()) do
		if d:IsA("JointInstance") or d:IsA("Constraint") then d.Enabled = false end
	end
	for _, d in ipairs(pilot:GetDescendants()) do
		if d:IsA("BasePart") then
			d:SetAttribute("LagannRobotPart", true)
			local w = Instance.new("WeldConstraint"); w.Part0 = seat; w.Part1 = d; w.Parent = d
			d.Anchored = seat.Anchored
		end
	end
	pilot.Parent = robot
	return pilot
end

-- Lifts the player's name tag (Head.HeightTag) above the seated pilot, so it doesn't cover the pilot's hair.
-- It goes back down when the robot is removed; a tag made again later (while still Lagann) is lifted too.
function LagannRobot.RaiseTag(character, pilot, robot)
	local head = character:FindFirstChild("Head")
	if not head then return end
	local cf, size = pilot:GetBoundingBox()
	local lift = math.max(0, (cf.Position.Y + size.Y / 2) - (head.Position.Y + head.Size.Y / 2)) + 0.5
	local lifted = {}
	local function raise(tag)
		if lifted[tag] or not robot.Parent then return end
		lifted[tag] = tag.StudsOffset
		tag.StudsOffset = tag.StudsOffset + Vector3.new(0, lift, 0)
	end
	local existing = head:FindFirstChild("HeightTag") or head:WaitForChild("HeightTag", 5)
	if existing then raise(existing) end
	local added = head.ChildAdded:Connect(function(c) if c.Name == "HeightTag" and c:IsA("BillboardGui") then raise(c) end end)
	robot.AncestryChanged:Connect(function()
		if robot:IsDescendantOf(game) then return end
		added:Disconnect()
		for tag, was in pairs(lifted) do if tag.Parent then tag.StudsOffset = was end end
		table.clear(lifted)
	end)
end

function LagannRobot.Fit(character, parent)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local head = character:FindFirstChild("Head")
	if not (hum and root and head) then return nil end
	local groundCF = root.CFrame * CFrame.new(0, -(hum.HipHeight + root.Size.Y / 2), 0)
	local height = (head.Position.Y + head.Size.Y / 2) - groundCF.Position.Y
	local k = height * 1.05 / LagannRobot.HEIGHT
	local saved = {}
	hideAvatar(character, saved)

	local robot = LagannRobot.Build(k)
	robot:PivotTo(groundCF)
	for _, p in ipairs(robot:GetDescendants()) do
		if p:IsA("BasePart") then
			p:SetAttribute("LagannRobotPart", true)
			local bone = character:FindFirstChild(p:GetAttribute("Bone")) or character:FindFirstChild("UpperTorso") or root
			p.Anchored = false
			local w = Instance.new("WeldConstraint"); w.Part0 = bone; w.Part1 = p; w.Parent = p
		end
	end
	robot.Parent = parent or character
	-- the player, small, sitting in the cockpit seat
	task.spawn(function()
		local ok, desc = pcall(function() return hum:GetAppliedDescription() end)
		local pilot = ok and desc and LagannRobot.SeatPilot(robot, desc, LagannRobot.HEIGHT * k)
		if pilot then LagannRobot.RaiseTag(character, pilot, robot) end
	end)

	-- accessories added later (e.g. a slow-loading hat) are hidden too
	local added = character.DescendantAdded:Connect(function()
		task.defer(function() if robot.Parent then hideAvatar(character, saved) end end)
	end)
	-- the avatar comes back when the robot goes
	robot.AncestryChanged:Connect(function()
		if robot:IsDescendantOf(game) then return end
		added:Disconnect()
		for inst, t in pairs(saved) do
			if inst.Parent then inst.Transparency = t end
		end
		table.clear(saved)
	end)
	return robot
end

---------------------------------------------------------------- Gurren Lagann: the CrimsonMech body with Lagann docked as its head
-- ReplicatedStorage.CrimsonMech (the red mech made in Blender, no head) is the body; each piece rides on the matching
-- R15 limb by its name (LeftForearm__Red -> LeftLowerArm). Lagann (Build) sits between the shoulders as the head, with
-- the player's small pilot in its cockpit seat. GURREN_BODY / GURREN_HEAD = share of the player's height.
LagannRobot.GURREN_BODY = 0.80
LagannRobot.GURREN_HEAD = 0.20
local GURREN_BONES = {
	Torso = "UpperTorso", Pelvis = "LowerTorso",
	LeftUpperArm = "LeftUpperArm", LeftForearm = "LeftLowerArm", LeftHand = "LeftHand",
	RightUpperArm = "RightUpperArm", RightForearm = "RightLowerArm", RightHand = "RightHand",
	LeftThigh = "LeftUpperLeg", LeftShin = "LeftLowerLeg", LeftFoot = "LeftFoot",
	RightThigh = "RightUpperLeg", RightShin = "RightLowerLeg", RightFoot = "RightFoot",
}
-- a standalone anchored Gurren Lagann `height` studs tall (body + Lagann head, without the pilot), pivoted at the ground centre
function LagannRobot.BuildGurren(height, modelName) -- (modelName: another Gurren Lagann model, e.g. the cutscene's film version)
	local full = game:GetService("ReplicatedStorage"):FindFirstChild(modelName or "GurrenLagannModel")
		or game:GetService("ReplicatedStorage"):FindFirstChild("GurrenLagannModel")
	if full and full:IsA("Model") then
		-- the whole Gurren Lagann from Blender (Blender\GurrenLagann\GurrenLagann.fbx): head, neck, glasses and all
		local model = full:Clone(); model.Name = "GurrenLagann"
		local _, size = model:GetBoundingBox()
		model:ScaleTo(model:GetScale() * (height / size.Y))
		local cf
		cf, size = model:GetBoundingBox()
		model.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
		model:PivotTo(CFrame.new())
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
				local group = p:GetAttribute("Group") or p.Name:match("^(.-)__") or p.Name
				p:SetAttribute("Bone", GURREN_BONES[group] or "UpperTorso")
			end
		end
		return model
	end
	local tmpl = game:GetService("ReplicatedStorage"):FindFirstChild("CrimsonMech")
	if not tmpl then return nil end
	local model = Instance.new("Model"); model.Name = "GurrenLagann"
	local mech = tmpl:Clone(); mech.Name = "Gurren"
	local _, size = mech:GetBoundingBox()
	mech:ScaleTo(mech:GetScale() * (height * LagannRobot.GURREN_BODY / size.Y))
	local cf
	cf, size = mech:GetBoundingBox()
	mech.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
	mech:PivotTo(CFrame.new())
	-- where the head goes: the top of the torso, between the shoulders
	local top, zc, n = -math.huge, 0, 0
	for _, p in ipairs(mech:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
			local group = p.Name:match("^(.-)__") or p.Name
			p:SetAttribute("Bone", GURREN_BONES[group] or "UpperTorso")
			if group == "Torso" then
				top = math.max(top, p.Position.Y + p.Size.Y / 2)
				zc += p.Position.Z; n += 1
			end
		end
	end
	if n > 0 then zc /= n end
	if top == -math.huge then top = size.Y * 0.9 end
	mech.Parent = model
	local k = height * LagannRobot.GURREN_HEAD / LagannRobot.MODEL_HEIGHT
	local head = LagannRobot.Build(k)
	head.Name = "LagannHead"
	head:PivotTo(CFrame.new(0, top - height * 0.03, zc))
	for _, p in ipairs(head:GetDescendants()) do
		if p:IsA("BasePart") then p:SetAttribute("Bone", "UpperTorso") end
	end
	head.Parent = model
	model:SetAttribute("HeadScale", k)
	return model
end

function LagannRobot.GurrenFit(character, parent)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local head = character:FindFirstChild("Head")
	if not (hum and root and head) then return nil end
	local groundCF = root.CFrame * CFrame.new(0, -(hum.HipHeight + root.Size.Y / 2), 0)
	local height = (head.Position.Y + head.Size.Y / 2) - groundCF.Position.Y
	local robot = LagannRobot.BuildGurren(height * 1.05)
	if not robot then return LagannRobot.Fit(character, parent) end
	local saved = {}
	hideAvatar(character, saved)
	robot:PivotTo(groundCF)
	-- Walking: the mech's proportions don't match the player's skeleton (long shins, short thighs), so rigid welds
	-- swing its legs around the wrong points. Instead each client drives it like a rig (StarterPlayerScripts.GurrenRigClient):
	-- the player's joint rotations are applied around the mech's OWN hips, knees, ankles, shoulders, elbows and wrists.
	-- Here: every piece's rest pose relative to the HumanoidRootPart, and the mech's joint pivots. The welds stay too,
	-- so the server (and any client without the script) still has it following the body.
	local rigged = robot.Name == "GurrenLagann" and robot:FindFirstChild("LagannHead") == nil
	if rigged then
		local box = {}
		for _, p in ipairs(robot:GetDescendants()) do
			if p:IsA("BasePart") then
				local group = p.Name:match("^(.-)__") or p.Name
				local cf = root.CFrame:ToObjectSpace(p.CFrame)
				local half = p.Size / 2
				local b = box[group] or { lo = Vector3.one * math.huge, hi = -Vector3.one * math.huge }
				-- (axis-aligned bounds in root space; good enough for pivots)
				local o, e = cf.Position, Vector3.new(
					math.abs(cf.RightVector.X) * half.X + math.abs(cf.UpVector.X) * half.Y + math.abs(cf.LookVector.X) * half.Z,
					math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z,
					math.abs(cf.RightVector.Z) * half.X + math.abs(cf.UpVector.Z) * half.Y + math.abs(cf.LookVector.Z) * half.Z)
				b.lo = b.lo:Min(o - e); b.hi = b.hi:Max(o + e)
				box[group] = b
				if group:find("__") == nil then
					local jb = box[group .. "|" .. (p.Name:match("__(%a+)") or "")] or { lo = Vector3.one * math.huge, hi = -Vector3.one * math.huge }
					jb.lo = jb.lo:Min(o - e); jb.hi = jb.hi:Max(o + e)
					box[group .. "|" .. (p.Name:match("__(%a+)") or "")] = jb
				end
				p:SetAttribute("RigGroup", group)
				p:SetAttribute("RigRest", cf)
			end
		end
		local function c(g) local b = box[g]; return b and (b.lo + b.hi) / 2 end
		local function top(g, down) local b = box[g]; if not b then return nil end local m = (b.lo + b.hi) / 2
			return Vector3.new(m.X, b.hi.Y - (b.hi.Y - b.lo.Y) * (down or 0), m.Z) end
		local H = (box.Torso and box.Torso.hi.Y or 0) - (box.LeftFoot and box.LeftFoot.lo.Y or 0)
		for _, side in ipairs({ "Left", "Right" }) do
			local hip = c(side .. "Thigh|Joint") or top(side .. "Thigh", 0.2)
			robot:SetAttribute(side .. "Hip", hip)
			robot:SetAttribute(side .. "Knee", top(side .. "Shin", 0.06))
			robot:SetAttribute(side .. "Ankle", top(side .. "Foot", 0.25))
			local sh = top(side .. "UpperArm|Joint", 0.15) or top(side .. "UpperArm", 0.3) -- (top of the shoulder ball)
			robot:SetAttribute(side .. "Shoulder", sh)
			robot:SetAttribute(side .. "Elbow", top(side .. "Forearm", 0.1))
			robot:SetAttribute(side .. "Wrist", top(side .. "Hand", 0.1))
		end
		local pel = box.Pelvis
		robot:SetAttribute("RootPivot", c("Pelvis"))
		robot:SetAttribute("Waist", pel and Vector3.new(0, pel.hi.Y, (pel.lo.Z + pel.hi.Z) / 2) or c("Torso"))
		robot:SetAttribute("Neck", box.Neck and Vector3.new(0, box.Neck.lo.Y, (box.Neck.lo.Z + box.Neck.hi.Z) / 2) or c("Head"))
		robot:SetAttribute("RigHeight", H)
		local ref = Instance.new("ObjectValue"); ref.Name = "RigCharacter"; ref.Value = character; ref.Parent = robot
		game:GetService("CollectionService"):AddTag(robot, "GurrenRig")
	end
	for _, p in ipairs(robot:GetDescendants()) do
		if p:IsA("BasePart") then
			p:SetAttribute("LagannRobotPart", true)
			local bone = character:FindFirstChild(p:GetAttribute("Bone")) or character:FindFirstChild("UpperTorso") or root
			p.Anchored = false
			local w = Instance.new("WeldConstraint"); w.Part0 = bone; w.Part1 = p; w.Parent = p
		end
	end
	robot.Parent = parent or character
	-- the player, small, in Lagann's cockpit on top
	local k = robot:GetAttribute("HeadScale") or 1
	if robot:FindFirstChild("LagannHead") then task.spawn(function()
		local ok, desc = pcall(function() return hum:GetAppliedDescription() end)
		local pilot = ok and desc and LagannRobot.SeatPilot(robot.LagannHead, desc, LagannRobot.HEIGHT * k)
		if pilot then LagannRobot.RaiseTag(character, pilot, robot) end
	end) end
	local added = character.DescendantAdded:Connect(function()
		task.defer(function() if robot.Parent then hideAvatar(character, saved) end end)
	end)
	robot.AncestryChanged:Connect(function()
		if robot:IsDescendantOf(game) then return end
		added:Disconnect()
		for inst, t in pairs(saved) do
			if inst.Parent then inst.Transparency = t end
		end
		table.clear(saved)
	end)
	return robot
end


-- ARC GURREN LAGANN: two forms from Blender (Blender\MechForms\*.fbx, made from "Armored and Flight Forms.blend").
-- ReplicatedStorage.ArcGurrenArmoredModel is worn like Gurren Lagann (its limbs follow your walk through
-- StarterPlayerScripts.GurrenRigClient); ReplicatedStorage.ArcGurrenFlightModel is the flight form, kept hidden until
-- you press E (ServerScriptService.ArcGurrenServer swaps them; StarterPlayerScripts.ArcGurrenClient flies it).
-- Each piece's RigGroup attribute says which limb it belongs to (Port = the mech's right, Starboard = its left).
local ARC_BONES = {
	Torso = "UpperTorso", Head = "Head",
	LeftUpperArm = "LeftUpperArm", LeftForearm = "LeftLowerArm", LeftThigh = "LeftUpperLeg",
	RightUpperArm = "RightUpperArm", RightForearm = "RightLowerArm", RightThigh = "RightUpperLeg",
	Flight = "HumanoidRootPart",
}
LagannRobot.ARC_FLIGHT_SIZE = 1.0 -- the flight form's size compared with the armored form (1 = as modelled)
function LagannRobot.ArcFit(character, parent)
	local RS = game:GetService("ReplicatedStorage")
	local armT, flyT = RS:FindFirstChild("ArcGurrenArmoredModel"), RS:FindFirstChild("ArcGurrenFlightModel")
	local hum = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local head = character:FindFirstChild("Head")
	if not (armT and flyT and hum and root and head) then return nil end
	local groundCF = root.CFrame * CFrame.new(0, -(hum.HipHeight + root.Size.Y / 2), 0)
	local height = ((head.Position.Y + head.Size.Y / 2) - groundCF.Position.Y) * 1.05
	local robot = Instance.new("Model"); robot.Name = "ArcGurrenLagann"
	-- armored form, standing on the ground, facing where you face
	local arm = armT:Clone(); arm.Name = "Armored"
	local _, size = arm:GetBoundingBox()
	local k = height / size.Y
	arm:ScaleTo(arm:GetScale() * k)
	local cf; cf, size = arm:GetBoundingBox()
	arm.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
	arm:PivotTo(groundCF)
	arm.Parent = robot
	-- flight form, centred on your body, nose forward
	local fly = flyT:Clone(); fly.Name = "Flight"
	fly:ScaleTo(fly:GetScale() * k * LagannRobot.ARC_FLIGHT_SIZE)
	cf = fly:GetBoundingBox()
	fly.WorldPivot = CFrame.new(cf.Position)
	fly:PivotTo(root.CFrame)
	fly.Parent = robot
	-- rest poses and joint pivots for GurrenRigClient (same attributes as Gurren Lagann)
	local box = {}
	for _, p in ipairs(robot:GetDescendants()) do
		if p:IsA("BasePart") then
			local group = p:GetAttribute("RigGroup") or "Torso"
			local rel = root.CFrame:ToObjectSpace(p.CFrame)
			p:SetAttribute("RigRest", rel)
			p:SetAttribute("Bone", ARC_BONES[group] or "UpperTorso")
			p:SetAttribute("BaseT", p.Transparency)
			p:SetAttribute("ArcForm", p:IsDescendantOf(fly) and "Flight" or "Armored")
			if p:IsDescendantOf(fly) then p.Transparency = 1 end
			local half = p.Size / 2
			local e = Vector3.new(
				math.abs(rel.RightVector.X) * half.X + math.abs(rel.UpVector.X) * half.Y + math.abs(rel.LookVector.X) * half.Z,
				math.abs(rel.RightVector.Y) * half.X + math.abs(rel.UpVector.Y) * half.Y + math.abs(rel.LookVector.Y) * half.Z,
				math.abs(rel.RightVector.Z) * half.X + math.abs(rel.UpVector.Z) * half.Y + math.abs(rel.LookVector.Z) * half.Z)
			local b = box[group] or { lo = Vector3.one * math.huge, hi = -Vector3.one * math.huge }
			b.lo = b.lo:Min(rel.Position - e); b.hi = b.hi:Max(rel.Position + e)
			box[group] = b
		end
	end
	local function c(g) local b = box[g]; return b and (b.lo + b.hi) / 2 end
	local function top(g, down) local b = box[g]; if not b then return nil end local m = (b.lo + b.hi) / 2
		return Vector3.new(m.X, b.hi.Y - (b.hi.Y - b.lo.Y) * (down or 0), m.Z) end
	for _, side in ipairs({ "Left", "Right" }) do
		robot:SetAttribute(side .. "Hip", top(side .. "Thigh", 0.04))
		robot:SetAttribute(side .. "Shoulder", c(side .. "UpperArm"))
		robot:SetAttribute(side .. "Elbow", top(side .. "Forearm", 0.08))
	end
	robot:SetAttribute("RigHeight", height)
	robot:SetAttribute("ArcForm", "Armored")
	local ref = Instance.new("ObjectValue"); ref.Name = "RigCharacter"; ref.Value = character; ref.Parent = robot
	local saved = {}
	hideAvatar(character, saved)
	for _, p in ipairs(robot:GetDescendants()) do
		if p:IsA("BasePart") then
			p:SetAttribute("LagannRobotPart", true)
			local bone = character:FindFirstChild(p:GetAttribute("Bone")) or character:FindFirstChild("UpperTorso") or root
			p.Anchored = false
			local w = Instance.new("WeldConstraint"); w.Part0 = bone; w.Part1 = p; w.Parent = p
		end
	end
	robot.Parent = parent or character
	game:GetService("CollectionService"):AddTag(robot, "GurrenRig")
	game:GetService("CollectionService"):AddTag(robot, "ArcGurren")
	local added = character.DescendantAdded:Connect(function()
		task.defer(function() if robot.Parent then hideAvatar(character, saved) end end)
	end)
	robot.AncestryChanged:Connect(function()
		if robot:IsDescendantOf(game) then return end
		added:Disconnect()
		for inst, t in pairs(saved) do
			if inst.Parent then inst.Transparency = t end
		end
		table.clear(saved)
	end)
	return robot
end

-- show one form of an Arc Gurren Lagann suit and hide the other ("Armored" or "Flight")
function LagannRobot.ArcSetForm(robot, form)
	robot:SetAttribute("ArcForm", form)
	for _, p in ipairs(robot:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("ArcForm") then
			p.Transparency = (p:GetAttribute("ArcForm") == form) and (p:GetAttribute("BaseT") or 0) or 1
		end
	end
end

return LagannRobot
