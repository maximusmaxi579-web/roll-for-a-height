-- AtomicRings (ModuleScript): builds and animates the Atomic aura's atom - four thin elliptical orbital rings,
-- each with its own orientation and its own spin speed, an electron travelling round each ring, and a glowing
-- white nucleus with a soft shell. Used by the Atomic cutscene and by the permanent aura (AtomicAuraClient),
-- so the aura you keep looks exactly like the one that formed in the cutscene. Blue rings, red nucleus.
--   local atom = AtomicRings.new(parent, H)     -- H = the character's height in studs (sizes scale from it)
--   atom:update(centreCFrame, dt)               -- call every frame (moves everything with one BulkMoveTo)
--   atom.reveal[k] = 0..1                       -- how much of ring k has formed (1 = complete)
--   atom.spinMul / atom.frozen / atom.nucleusK / atom.glow  -- cutscene controls
--   atom:destroy()
local AtomicRings = {}
AtomicRings.__index = AtomicRings

local BLUE, LIGHTBLUE, ELECTRON = Color3.fromRGB(45, 130, 255), Color3.fromRGB(120, 185, 255), Color3.fromRGB(190, 225, 255)
local RED, REDGLOW = Color3.fromRGB(255, 35, 45), Color3.fromRGB(255, 90, 90)
local SEGS = 36
local TAU = math.pi * 2

-- the four orbits: rolled round the front axis (0/45/90/135 degrees like the atom symbol), tilted so they have
-- depth, slightly different sizes, and each with its own spin (radians/s) and electron speed
AtomicRings.ORBITS = {
	{ roll = 0, tilt = 72, a = 0.62, b = 0.42, spin = 0.55, e = 3.4, prec = 0.95, wob = 0.35 },
	{ roll = 45, tilt = 68, a = 0.66, b = 0.44, spin = -0.38, e = -2.9, prec = -0.75, wob = 0.3 },
	{ roll = 90, tilt = 75, a = 0.60, b = 0.40, spin = 0.27, e = 3.8, prec = 0.6, wob = 0.4 },
	{ roll = 135, tilt = 64, a = 0.72, b = 0.46, spin = -0.18, e = -2.4, prec = -1.15, wob = 0.25 },
}

local function part(parent, size, color, mat, shape, transparency)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Massless = true
	p.Size = size; p.Color = color; p.Material = mat or Enum.Material.Neon
	if shape then p.Shape = shape end
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function AtomicRings.new(parent, H)
	local self = setmetatable({}, AtomicRings)
	self.H = H
	self.folder = Instance.new("Folder"); self.folder.Name = "Atom"; self.folder.Parent = parent
	self.rings, self.reveal, self.angle, self.prec = {}, {}, {}, {}
	self.spinMul, self.frozen, self.nucleusK, self.glow, self.t = 1, false, 1, 1, 0
	self.parts, self.cfs = {}, {}
	local w = math.max(0.004, H * 0.012)
	for k, o in ipairs(AtomicRings.ORBITS) do
		local ring = { o = o, segs = {}, local_ = {} }
		local a, b = H * o.a, H * o.b
		for i = 0, SEGS - 1 do
			local t0, t1 = i / SEGS * TAU, (i + 1) / SEGS * TAU
			local p0 = Vector3.new(a * math.cos(t0), 0, b * math.sin(t0))
			local p1 = Vector3.new(a * math.cos(t1), 0, b * math.sin(t1))
			local silver = (i % 3 == 0)
			local seg = part(self.folder, Vector3.new(w, w, (p1 - p0).Magnitude + w * 0.5), silver and LIGHTBLUE or BLUE, Enum.Material.Neon, nil, 1)
			seg:SetAttribute("Base", silver and 0.35 or 0.1)
			table.insert(ring.segs, seg)
			table.insert(ring.local_, CFrame.lookAt((p0 + p1) / 2, p1))
		end
		ring.electron = part(self.folder, Vector3.one * H * 0.045, ELECTRON, Enum.Material.Neon, Enum.PartType.Ball, 1)
		-- a glowing tail behind each electron so you can see it whizz round
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position = Vector3.new(0, H * 0.018, 0); a1.Position = Vector3.new(0, -H * 0.018, 0)
		a0.Parent = ring.electron; a1.Parent = ring.electron
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Color = ColorSequence.new(ELECTRON, BLUE)
		trail.Transparency = NumberSequence.new(0.1, 1)
		trail.WidthScale = NumberSequence.new(1, 0.2)
		trail.Lifetime = 0.35; trail.LightEmission = 1; trail.FaceCamera = true; trail.Enabled = false
		trail.Parent = ring.electron
		ring.trail = trail
		ring.a, ring.b = a, b
		self.rings[k] = ring
		self.reveal[k] = 1
		self.angle[k] = 0
		self.prec[k] = (k - 1) * math.pi / 2 -- start the planes spread round the body
	end
	-- the nucleus: bright red core, soft red glow shell, a red light - in front of the chest, not hidden inside it
	self.core = part(self.folder, Vector3.one * H * 0.08, RED, Enum.Material.Neon, Enum.PartType.Ball)
	self.shell = part(self.folder, Vector3.one * H * 0.14, REDGLOW, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.82)
	self.nucleusOffset = CFrame.new(0, 0, -H * 0.075) -- mostly inside the chest, a small red glow showing through
	self.light = Instance.new("PointLight"); self.light.Color = RED; self.light.Shadows = false
	self.light.Range = math.clamp(H * 1.6, 2, 30); self.light.Brightness = 1.5; self.light.Parent = self.core
	return self
end

-- the orientation of ring k at the current moment (centre * roll * tilt * its own spin)
function AtomicRings:ringFrame(centre, k)
	local o = self.rings[k].o
	local wobble = o.wob * math.sin(self.t * 0.9 + k * 1.7)
	return centre * CFrame.Angles(0, self.prec[k], 0) * CFrame.Angles(0, 0, math.rad(o.roll))
		* CFrame.Angles(math.rad(o.tilt) + wobble, 0, 0) * CFrame.Angles(0, self.angle[k], 0)
end

-- a point on ring k at orbit angle th (world space)
function AtomicRings:pointOn(centre, k, th)
	local r = self.rings[k]
	return (self:ringFrame(centre, k) * CFrame.new(r.a * math.cos(th), 0, r.b * math.sin(th))).Position
end

function AtomicRings:update(centre, dt)
	if not self.frozen then self.t += dt end
	local parts, cfs = self.parts, self.cfs
	table.clear(parts); table.clear(cfs)
	for k, ring in ipairs(self.rings) do
		if not self.frozen then
			self.angle[k] += ring.o.spin * self.spinMul * dt
			self.prec[k] += ring.o.prec * self.spinMul * dt
			ring.eAngle = (ring.eAngle or (k * 1.3)) + ring.o.e * self.spinMul * dt
		end
		local frame = self:ringFrame(centre, k)
		local shown = self.reveal[k]
		local n = #ring.segs
		for i, seg in ipairs(ring.segs) do
			table.insert(parts, seg); table.insert(cfs, frame * ring.local_[i])
			local visible = (i - 1) / n < shown
			local base = seg:GetAttribute("Base")
			-- a faint shimmer of brightness along the ring
			seg.Transparency = visible and math.clamp(base + 0.15 * math.sin(self.t * 3 + i * 0.6 + k) * (1 - self.glow * 0.5), 0, 1) or 1
		end
		-- the electron: rides the ring once it's complete (while forming, it leads the line being drawn)
		local th = shown < 1 and (shown * TAU) or (ring.eAngle or 0)
		table.insert(parts, ring.electron)
		table.insert(cfs, frame * CFrame.new(ring.a * math.cos(th), 0, ring.b * math.sin(th)))
		ring.electron.Transparency = shown > 0 and 0 or 1
		ring.trail.Enabled = shown > 0 and not self.frozen
	end
	-- nucleus pulse
	local pulse = 1 + 0.08 * math.sin(self.t * 4)
	local nk = self.nucleusK
	self.core.Size = Vector3.one * math.max(0.001, self.H * 0.08 * nk * pulse)
	self.shell.Size = Vector3.one * math.max(0.001, self.H * 0.14 * nk * (1 + 0.05 * math.sin(self.t * 2.3)))
	self.core.Transparency = nk > 0.01 and 0 or 1
	self.shell.Transparency = nk > 0.01 and 0.82 or 1
	self.light.Brightness = (1.2 + 0.6 * math.sin(self.t * 4)) * self.glow * math.min(1, nk)
	local nucleus = centre * self.nucleusOffset
	table.insert(parts, self.core); table.insert(cfs, nucleus)
	table.insert(parts, self.shell); table.insert(cfs, nucleus)
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

function AtomicRings:destroy()
	if self.folder then self.folder:Destroy(); self.folder = nil end
end

return AtomicRings
