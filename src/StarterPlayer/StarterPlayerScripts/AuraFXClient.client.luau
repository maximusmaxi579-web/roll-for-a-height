-- Animates the styled auras built by ServerScriptService.StyledAuras (Titan, Towering, Huge, Goliath), on every
-- player's screen. One RenderStepped for everything; auras far from the camera are skipped.
--   "AuraPulse"        gently pulses a glow (Prop = ImageTransparency / Brightness, Base, Amount, Speed)
--   "AuraImageSpin"    slowly turns an image (SpinSpeed, degrees per second)
--   "AuraOrbitTrails"  Titan: three thin curved energy trails orbiting the body
--   "AuraRibbons"      Towering: translucent gold orbital ribbons looping round the torso at different angles
-- Settings: ReplicatedStorage.HeightRNG.AuraStyles.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local S = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("AuraStyles"))

local MAX_DIST = 350
local folder = Instance.new("Folder"); folder.Name = "AuraFX"; folder.Parent = workspace.CurrentCamera

local function worldPos(obj)
	local p = obj
	while p and not p:IsA("BasePart") do
		if p:IsA("Attachment") then return p.WorldPosition end
		p = p.Parent
	end
	return p and p.Position
end

---------------------------------------------------------------- pulses + spins
local pulses, spins = {}, {}
local function track(tag, set)
	local function add(o) set[o] = { phase = math.random() * 10 } end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(o) set[o] = nil end)
	for _, o in ipairs(CollectionService:GetTagged(tag)) do add(o) end
end
track("AuraPulse", pulses)
track("AuraImageSpin", spins)

---------------------------------------------------------------- orbit trails (Titan) + ribbons (Towering)
local function newPart(size, color, transparency, mat)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Massless = true
	p.Size = size; p.Color = color; p.Transparency = transparency; p.Material = mat or Enum.Material.Neon
	p.Parent = folder
	return p
end

local trails = {} -- model -> state
local function addTrails(model)
	if trails[model] then return end
	local core = model:WaitForChild("AuraCore", 5)
	if not core or not model.Parent then return end
	local H = model:GetAttribute("OrbitH") or 5
	local ca, cb = model:GetAttribute("OrbitColorA") or Color3.new(1, 1, 1), model:GetAttribute("OrbitColorB") or Color3.new(1, 0, 0)
	local st = { core = core, H = H, wisps = {}, t = math.random() * 10 }
	for k = 1, 3 do
		local w = newPart(Vector3.one * H * 0.01, ca, 1)
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, H * 0.006, 0); a0.Parent = w
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -H * 0.006, 0); a1.Parent = w
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(ca, cb)
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
		tr.Lifetime = 0.55; tr.LightEmission = 1; tr.LightInfluence = 0; tr.FaceCamera = true; tr.Brightness = 2
		tr.Parent = w
		st.wisps[k] = { part = w, phase = (k - 1) / 3 * math.pi * 2, tilt = 0.3 + 0.3 * k, speed = (1.4 + 0.3 * k) * S.Titan.Speed, r = H * (0.38 + 0.05 * k) }
	end
	trails[model] = st
end
local function removeTrails(model)
	local st = trails[model]
	if st then for _, w in ipairs(st.wisps) do w.part:Destroy() end end
	trails[model] = nil
end
-- Towering's ribbons: each ring is an ellipse round the torso, tilted, built of short flat segments.
-- Thin lines go all the way round; wider ribbons are partial arcs that fade out at both ends.
local RIBBONS = {
	{ a = 0.30, b = 0.22, tilt = 28, roll = 0, yaw = 0, spin = 0.5, width = 0.006, alpha = 0.35, arc = 1 },
	{ a = 0.32, b = 0.24, tilt = -32, roll = 0, yaw = 50, spin = -0.36, width = 0.006, alpha = 0.4, arc = 1 },
	{ a = 0.29, b = 0.21, tilt = 38, roll = 25, yaw = 110, spin = 0.28, width = 0.03, alpha = 0.6, arc = 0.5 },
	{ a = 0.34, b = 0.25, tilt = -22, roll = -20, yaw = 160, spin = -0.24, width = 0.028, alpha = 0.65, arc = 0.45 },
	{ a = 0.31, b = 0.22, tilt = 18, roll = 40, yaw = 230, spin = 0.42, width = 0.012, alpha = 0.5, arc = 0.75 },
}
local SEGS = 32
local ribbons = {}
local function addRibbons(model)
	if ribbons[model] then return end
	local core = model:WaitForChild("AuraCore", 5)
	if not core or not model.Parent then return end
	local cfg = S.Towering
	local H = (model:GetAttribute("RibbonH") or 5) * cfg.OrbitSize
	local st = { core = core, H = H, rings = {}, t = 0 }
	for k, o in ipairs(RIBBONS) do
		local ring = { o = o, segs = {}, local_ = {}, angle = math.random() * 6 }
		local a, b = H * o.a, H * o.b
		for i = 0, SEGS - 1 do
			local f = i / SEGS
			if f <= o.arc then
				local t0, t1 = f * math.pi * 2, (i + 1) / SEGS * math.pi * 2
				local p0 = Vector3.new(a * math.cos(t0), 0, b * math.sin(t0))
				local p1 = Vector3.new(a * math.cos(t1), 0, b * math.sin(t1))
				-- partial ribbons fade out towards both ends
				local fade = (o.arc < 1) and (1 - math.sin(math.pi * f / o.arc)) or 0
				local trans = math.clamp(o.alpha + (1 - o.alpha) * fade + (cfg.Transparency - 0.5) * 0.6, 0, 1)
				local color = (i % 4 == 0) and cfg.Highlight or cfg.Gold
				local seg = newPart(Vector3.new(H * o.width, H * 0.003, (p1 - p0).Magnitude + H * 0.002), color, trans)
				table.insert(ring.segs, seg)
				table.insert(ring.local_, CFrame.lookAt((p0 + p1) / 2, p1, Vector3.yAxis))
			end
		end
		st.rings[k] = ring
	end
	ribbons[model] = st
end
local function removeRibbons(model)
	local st = ribbons[model]
	if st then for _, r in ipairs(st.rings) do for _, s in ipairs(r.segs) do s:Destroy() end end end
	ribbons[model] = nil
end

local function watch(tag, add, remove)
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(m) task.spawn(add, m) end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, m in ipairs(CollectionService:GetTagged(tag)) do task.spawn(add, m) end
end
watch("AuraOrbitTrails", addTrails, removeTrails)
watch("AuraRibbons", addRibbons, removeRibbons)

---------------------------------------------------------------- every frame
local parts, cfs = {}, {}
local function upright(core)
	local look = core.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
	return CFrame.lookAt(core.Position, core.Position + flat.Unit)
end

RunService.RenderStepped:Connect(function(dt)
	local camPos = workspace.CurrentCamera.CFrame.Position
	local now = os.clock()
	-- pulses
	for o, st in pairs(pulses) do
		if not o.Parent then pulses[o] = nil; continue end
		local p = worldPos(o)
		if p and (p - camPos).Magnitude > MAX_DIST then continue end
		local v = (o:GetAttribute("Base") or 0) + (o:GetAttribute("Amount") or 0) * math.sin(now * (o:GetAttribute("Speed") or 1) + st.phase)
		local prop = o:GetAttribute("Prop") or "ImageTransparency"
		if prop == "ImageTransparency" then v = math.clamp(v, 0, 1) end
		o[prop] = v
	end
	-- spins
	for o in pairs(spins) do
		if not o.Parent then spins[o] = nil; continue end
		o.Rotation = (o.Rotation + (o:GetAttribute("SpinSpeed") or 0) * dt) % 360
	end
	table.clear(parts); table.clear(cfs)
	-- Titan's trails
	for model, st in pairs(trails) do
		if not model.Parent or not st.core.Parent then removeTrails(model); continue end
		if (st.core.Position - camPos).Magnitude > MAX_DIST then continue end
		st.t += dt
		local base = upright(st.core)
		for _, w in ipairs(st.wisps) do
			local a = w.phase + st.t * w.speed
			local y = math.sin(a * 0.5 + w.phase) * st.H * 0.3 - st.H * 0.1
			local p = Vector3.new(math.cos(a) * w.r, y + math.sin(a) * w.r * math.sin(w.tilt) * 0.4, math.sin(a) * w.r * math.cos(w.tilt))
			table.insert(parts, w.part); table.insert(cfs, base * CFrame.new(p))
		end
	end
	-- Towering's ribbons
	local rspeed = S.Towering.RotationSpeed
	for model, st in pairs(ribbons) do
		if not model.Parent or not st.core.Parent then removeRibbons(model); continue end
		if (st.core.Position - camPos).Magnitude > MAX_DIST then continue end
		local base = upright(st.core)
		for _, ring in ipairs(st.rings) do
			local o = ring.o
			ring.angle += o.spin * rspeed * dt
			local frame = base * CFrame.Angles(0, math.rad(o.yaw), 0) * CFrame.Angles(0, 0, math.rad(o.roll)) * CFrame.Angles(math.rad(o.tilt), 0, 0) * CFrame.Angles(0, ring.angle, 0)
			for i, seg in ipairs(ring.segs) do
				table.insert(parts, seg); table.insert(cfs, frame * ring.local_[i])
			end
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)
