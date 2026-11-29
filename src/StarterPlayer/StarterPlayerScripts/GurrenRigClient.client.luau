-- Gurren Lagann walks like a real mech: every frame, on every client, each Gurren Lagann suit (tag "GurrenRig", built
-- by LagannRobot.GurrenFit) copies its wearer's joint rotations (the walk / idle / jump animations) and applies them
-- around the mech's OWN joints - hips, knees, ankles, shoulders, elbows, wrists, waist and neck. (The mech's shins are
-- much longer than an avatar's, so welding pieces straight onto the avatar's limbs made the legs swing about the wrong points.)
-- Locally the pieces are anchored and placed here; on the server they stay welded, so it still follows you there.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local CHAINS = { -- group -> { joint name, pivot attribute, parent group }
	Pelvis = { "Root", "RootPivot", nil, true },
	Torso = { "Waist", "Waist", "Pelvis" },
	Neck = { nil, nil, "Torso" },
	Head = { "Neck", "Neck", "Torso" },
}
for _, s in ipairs({ "Left", "Right" }) do
	CHAINS[s .. "Thigh"] = { s .. "Hip", s .. "Hip", "Pelvis" }
	CHAINS[s .. "Shin"] = { s .. "Knee", s .. "Knee", s .. "Thigh" }
	CHAINS[s .. "Foot"] = { s .. "Ankle", s .. "Ankle", s .. "Shin" }
	CHAINS[s .. "UpperArm"] = { s .. "Shoulder", s .. "Shoulder", "Torso" }
	CHAINS[s .. "Forearm"] = { s .. "Elbow", s .. "Elbow", s .. "UpperArm" }
	CHAINS[s .. "Hand"] = { s .. "Wrist", s .. "Wrist", s .. "Forearm" }
end
local ORDER = { "Pelvis", "Torso", "Neck", "Head" }
for _, s in ipairs({ "Left", "Right" }) do
	for _, g in ipairs({ "Thigh", "Shin", "Foot", "UpperArm", "Forearm", "Hand" }) do table.insert(ORDER, s .. g) end
end

-- How much of the avatar's joint motion the mech copies (1 = all of it). Avatar animations are made for human
-- proportions: a full knee bend on the mech's long shins throws its feet up behind it and the torso tilt pulls the
-- pieces apart, so the mech walks with a stiffer, heavier stride. Change these to taste.
local DAMP = {
	Root = 0.2, Waist = 0.25, Neck = 0, -- (Neck 0: the head is locked to the torso)
	Hip = 0.9, Knee = 0.45, Ankle = 0.5,
	Shoulder = 0.6, Elbow = 0.55, Wrist = 0.5,
}
local MAX_DEG = { Knee = 32, Hip = 40, Ankle = 20, Waist = 8, Root = 6, Shoulder = 55 } -- caps after damping
-- smoothing: each joint eases towards the avatar's pose instead of snapping (higher = snappier)
local SMOOTH = 7
local SMOOTH_AIR = 4.5 -- (a bit softer in the air, so jumps and landings blend)

local rigs = {} -- model -> { char, parts = { {part, group, rest} }, joints = {name -> joint} }

local function setup(model)
	if rigs[model] then return end
	local ref = model:FindFirstChild("RigCharacter")
	local char = ref and ref.Value
	if not char then return end
	local parts = {}
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("RigRest") then
			for _, w in ipairs(p:GetChildren()) do if w:IsA("WeldConstraint") then w.Enabled = false end end
			p.Anchored = true
			table.insert(parts, { p, p:GetAttribute("RigGroup"), p:GetAttribute("RigRest") })
		end
	end
	local joints = {}
	for _, j in ipairs(char:GetDescendants()) do
		if j:IsA("AnimationConstraint") or j:IsA("Motor6D") then joints[j.Name] = j end
	end
	rigs[model] = { char = char, parts = parts, joints = joints, smooth = {}, hum = char:FindFirstChildOfClass("Humanoid") }
end
local function drop(model) rigs[model] = nil end
for _, m in ipairs(CollectionService:GetTagged("GurrenRig")) do task.defer(setup, m) end
CollectionService:GetInstanceAddedSignal("GurrenRig"):Connect(function(m) task.defer(setup, m) end)
CollectionService:GetInstanceRemovedSignal("GurrenRig"):Connect(drop)

local function jointCF(j, full)
	if not j then return CFrame.identity end
	local ok, t = pcall(function() return j.Transform end)
	if not ok or not t then return CFrame.identity end
	local kind = j.Name:gsub("^Left", ""):gsub("^Right", "")
	local k = DAMP[kind] or 1
	local rot = t - t.Position
	-- scale the rotation (axis-angle) and cap it
	local axis, angle = rot:ToAxisAngle()
	angle *= k
	local cap = MAX_DEG[kind] and math.rad(MAX_DEG[kind])
	if cap then angle = math.clamp(angle, -cap, cap) end
	local r = (axis.Magnitude > 1e-6) and CFrame.fromAxisAngle(axis, angle) or CFrame.identity
	if full then return CFrame.new(t.Position * k) * r end
	return r
end

RunService.RenderStepped:Connect(function(dt)
	for model, r in pairs(rigs) do
		local inAir = r.hum and (r.hum.FloorMaterial == Enum.Material.Air)
		local alpha = 1 - math.exp(-dt * (inAir and SMOOTH_AIR or SMOOTH))
		if not model.Parent then rigs[model] = nil; continue end
		local root = r.char:FindFirstChild("HumanoidRootPart")
		if not root then continue end
		local frames = {}
		for _, g in ipairs(ORDER) do
			local c = CHAINS[g]
			local parent = c[3] and frames[c[3]] or CFrame.identity
			if c[1] and c[2] then
				local piv = model:GetAttribute(c[2])
				if piv then
					local pc = CFrame.new(piv)
					local target = jointCF(r.joints[c[1]], c[4])
					local prev = r.smooth[c[1]] or target
					local eased = prev:Lerp(target, alpha)
					r.smooth[c[1]] = eased
					frames[g] = parent * pc * eased * pc:Inverse()
				else
					frames[g] = parent
				end
			else
				frames[g] = parent
			end
		end
		local base = root.CFrame
		for _, e in ipairs(r.parts) do
			local f = frames[e[2]] or frames.Torso
			e[1].CFrame = base * f * e[3]
		end
	end
end)
