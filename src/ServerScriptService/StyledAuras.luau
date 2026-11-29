-- Styled auras for Titan, Towering, Huge, Goliath, Big, Lagann and Gurren Lagann (used by HeightAuras instead of their old particle/3D auras).
-- Each builder adds its pieces to the character's HeightAura model: invisible anchor parts welded to the body
-- (non-collidable, massless) carrying ParticleEmitters, Beams, lights and glow images (SurfaceGui / BillboardGui).
-- Things that move are tagged for StarterPlayerScripts.AuraFXClient:
--   "AuraPulse"        a glow that gently pulses (attributes Base, Amount, Speed, Prop)
--   "AuraImageSpin"    an image that slowly turns (attribute SpinSpeed, degrees / s)
--   "AuraOrbitTrails"  curved energy trails orbiting the body (Titan)
--   "AuraRibbons"      the gold orbital ribbons (Towering)
-- Settings: ReplicatedStorage.HeightRNG.AuraStyles.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local S = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("AuraStyles"))
local T = S.Textures

local C = CFrame.new
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

local function part(m, name, size, cf)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.CFrame = cf; p.Transparency = 1
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
	p.Parent = m
	return p
end
local function weld(a, b)
	local w = Instance.new("WeldConstraint"); w.Part0 = a; w.Part1 = b; w.Parent = b
end
local function seq(c) return typeof(c) == "ColorSequence" and c or ColorSequence.new(c) end
local function emitter(parent, o)
	local e = Instance.new("ParticleEmitter")
	e.Texture = o.tex; e.Color = seq(o.color)
	e.LightEmission = o.light or 1; e.LightInfluence = 0; e.Brightness = o.bright or 1
	e.Size = o.size; e.Transparency = o.alpha
	e.Rate = o.rate; e.Lifetime = o.life; e.Speed = o.speed or NumberRange.new(0)
	e.Acceleration = o.accel or Vector3.zero; e.Drag = o.drag or 0
	e.Rotation = o.rot or NumberRange.new(0, 360); e.RotSpeed = o.rotSpeed or NumberRange.new(-30, 30)
	e.SpreadAngle = o.spread or Vector2.new(0, 0)
	e.Shape = o.shape or Enum.ParticleEmitterShape.Box
	e.ShapeStyle = o.style or Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = o.dir or Enum.NormalId.Top
	e.LockedToPart = o.locked or false
	e.ZOffset = o.z or 0
	if o.orient then e.Orientation = o.orient end
	e.Parent = parent
	return e
end
local function surface(p, face, brightness)
	local g = Instance.new("SurfaceGui")
	g.Face = face; g.LightInfluence = 0; g.Brightness = brightness
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; g.CanvasSize = Vector2.new(512, 512)
	g.ClipsDescendants = false; g.Parent = p
	return g
end
local function billboard(p, sizeStuds, brightness, offset)
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromScale(sizeStuds.X, sizeStuds.Y); b.LightInfluence = 0; b.Brightness = brightness
	b.AlwaysOnTop = false; b.MaxDistance = 600; b.StudsOffsetWorldSpace = offset or Vector3.zero
	b.Parent = p
	return b
end
local function image(parent, tex, scale, color, transparency, z)
	local i = Instance.new("ImageLabel")
	i.AnchorPoint = Vector2.new(0.5, 0.5); i.Position = UDim2.fromScale(0.5, 0.5)
	i.Size = UDim2.fromScale(scale, scale); i.BackgroundTransparency = 1
	i.Image = tex; i.ImageColor3 = color; i.ImageTransparency = transparency or 0; i.ZIndex = z or 1
	i.Parent = parent
	return i
end
local function pulse(obj, prop, base, amount, speed)
	obj:SetAttribute("Prop", prop); obj:SetAttribute("Base", base); obj:SetAttribute("Amount", amount); obj:SetAttribute("Speed", speed)
	CollectionService:AddTag(obj, "AuraPulse")
end
local function spin(obj, degPerSec)
	obj:SetAttribute("SpinSpeed", degPerSec)
	CollectionService:AddTag(obj, "AuraImageSpin")
end
local function light(parent, color, brightness, range)
	local l = Instance.new("PointLight"); l.Color = color; l.Brightness = brightness; l.Range = math.min(range, 40); l.Shadows = false
	l.Parent = parent
end

-- shared anchors: the chest core (welded to the torso), a flat piece on the floor, a box round the body
local function anchors(m, char, root, floorY, bodyH, chestK)
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or root
	local core = part(m, "AuraCore", Vector3.one * math.max(0.05, bodyH * 0.05), root.CFrame * C(0, floorY + bodyH * (chestK or 0.62), 0))
	weld(torso, core)
	return torso, core
end
local function floorPiece(m, root, floorY, D)
	local f = part(m, "AuraFloor", Vector3.new(D, 0.05, D), root.CFrame * C(0, floorY + 0.18, 0))
	weld(root, f)
	return f
end
local function bodyBox(m, root, floorY, bodyH, wK, hK, yK)
	local b = part(m, "AuraField", Vector3.new(bodyH * wK, bodyH * hK, bodyH * wK * 0.8), root.CFrame * C(0, floorY + bodyH * (yK or hK / 2), 0))
	weld(root, b)
	return b
end

local Styled = {}
---------------------------------------------------------------- TITAN: powerful red / pink energy
Styled.Titan = function(m, char, root, floorY, bodyH)
	local cfg = S.Titan
	local H = bodyH * cfg.Size
	local rate, br = cfg.ParticleRate, cfg.Brightness
	local torso, core = anchors(m, char, root, floorY, bodyH, 0.6)
	-- (no glowing circle on the ground under the feet - removed on request)
	-- wispy red flames and smoke rising round the legs and sides
	local field = bodyBox(m, root, floorY, bodyH, 0.55, 0.5, 0.22)
	emitter(field, { tex = T.Fire, color = ColorSequence.new({ ColorSequenceKeypoint.new(0, cfg.White), ColorSequenceKeypoint.new(0.3, cfg.Pink), ColorSequenceKeypoint.new(1, cfg.Crimson) }),
		size = NumberSequence.new({ kp(0, 0), kp(0.25, H * 0.09), kp(1, H * 0.02) }), alpha = NumberSequence.new({ kp(0, 1), kp(0.2, 0.35), kp(1, 1) }),
		rate = 22 * rate, life = NumberRange.new(0.6, 1.1), speed = NumberRange.new(H * 0.02, H * 0.06), accel = Vector3.new(0, H * 0.18, 0), bright = 1.6 * br })
	emitter(field, { tex = T.Smoke, color = ColorSequence.new(cfg.Red, cfg.Crimson), light = 0.4,
		size = NumberSequence.new({ kp(0, H * 0.06), kp(1, H * 0.2) }), alpha = NumberSequence.new({ kp(0, 1), kp(0.25, 0.6), kp(1, 1) }),
		rate = 7 * rate, life = NumberRange.new(1.4, 2.2), speed = NumberRange.new(H * 0.01, H * 0.03), accel = Vector3.new(0, H * 0.06, 0) })
	-- bright pink-white star flare on the front of the head, with a long horizontal streak
	local head = char:FindFirstChild("Head")
	if head then
		local hp = part(m, "HeadFlare", Vector3.one * 0.1, head.CFrame * C(head.Size.X * 0.2, head.Size.Y * 0.08, -head.Size.Z * 0.52)) -- the right eye
		weld(head, hp)
		local bb = billboard(hp, Vector2.new(H * 0.8, H * 0.2), 3 * br)
		local f = image(bb, T.Flare, 1, cfg.White, 0, 2); pulse(f, "ImageTransparency", 0.1, 0.12, 2.6)
		image(bb, T.Flare, 1, cfg.Pink, 0.3, 1).Size = UDim2.fromScale(1.15, 1.6)
	end
	-- glowing diagonal sword emblem on the chest: white core, pink-red halo
	local depth = (torso.Size.Z / 2) + 0.02
	local chest = part(m, "ChestEmblem", Vector3.new(H * 0.2, H * 0.2, 0.05), torso.CFrame * C(0, torso.Size.Y * 0.05, -depth))
	weld(torso, chest)
	local sg = surface(chest, Enum.NormalId.Front, 2.6 * br)
	local halo = image(sg, T.Sword, 1.25, cfg.Red, 0.25, 1); pulse(halo, "ImageTransparency", 0.3, 0.15, 2)
	image(sg, T.Sword, 1, cfg.White, 0, 2)
	light(core, cfg.Red, 0.8 * br, H * 0.9)
	-- thin curved energy trails orbiting the body (AuraFXClient)
	m:SetAttribute("OrbitH", bodyH); m:SetAttribute("OrbitColorA", cfg.White); m:SetAttribute("OrbitColorB", cfg.Red)
	CollectionService:AddTag(m, "AuraOrbitTrails")
end

---------------------------------------------------------------- BIG, LAGANN, GURREN LAGANN: orbiting energy trails
-- The same thin curved trails that orbit Titan (drawn by AuraFXClient, "AuraOrbitTrails"), in each height's colours,
-- with a soft glow from the chest. (These replaced their old small particles/sparks.)
local function orbitAura(colorA, colorB, glow, glowBrightness)
	return function(m, char, root, floorY, bodyH)
		local torso, core = anchors(m, char, root, floorY, bodyH, 0.55)
		light(core, glow, glowBrightness or 0.8, bodyH * 0.8)
		m:SetAttribute("OrbitH", bodyH); m:SetAttribute("OrbitColorA", colorA); m:SetAttribute("OrbitColorB", colorB)
		CollectionService:AddTag(m, "AuraOrbitTrails")
	end
end
Styled.Big = orbitAura(Color3.fromRGB(225, 255, 215), Color3.fromRGB(80, 220, 90), Color3.fromRGB(110, 235, 110), 0.6)
Styled.Lagann = orbitAura(Color3.fromRGB(220, 255, 225), Color3.fromRGB(60, 220, 110), Color3.fromRGB(120, 255, 140), 0.9)
Styled["Gurren Lagann"] = orbitAura(Color3.fromRGB(255, 235, 150), Color3.fromRGB(255, 70, 40), Color3.fromRGB(255, 140, 60), 1.1)
-- Colossal: gold-to-orange orbit trails (replaced its yellow particles and the burning-meteor 3D aura)
Styled.Colossal = orbitAura(Color3.fromRGB(255, 245, 190), Color3.fromRGB(255, 160, 40), Color3.fromRGB(255, 200, 80), 1)
Styled["Arc Gurren Lagann"] = orbitAura(Color3.fromRGB(210, 255, 235), Color3.fromRGB(120, 210, 180), Color3.fromRGB(255, 50, 70), 1.1)

---------------------------------------------------------------- TOWERING: delicate gold orbital ribbons
Styled.Towering = function(m, char, root, floorY, bodyH)
	local cfg = S.Towering
	local H = bodyH
	local torso, core = anchors(m, char, root, floorY, bodyH, 0.6)
	-- faint yellow-green haze behind the shoulders and round the torso (gently pulsing)
	local hz = part(m, "Haze", Vector3.one * 0.1, torso.CFrame * C(0, torso.Size.Y * 0.2, torso.Size.Z * 0.6))
	weld(torso, hz)
	local bb = billboard(hz, Vector2.new(H * 0.75, H * 0.6), 1.2)
	local haze = image(bb, T.Glow, 1, cfg.Haze, 0.72, 1); pulse(haze, "ImageTransparency", 0.74, 0.06, 0.9)
	-- a few translucent triangles drifting up and fading
	local field = bodyBox(m, root, floorY, bodyH, 0.6, 0.7, 0.6)
	emitter(field, { tex = T.Triangle, color = ColorSequence.new(cfg.Highlight, cfg.Gold), size = NumberSequence.new({ kp(0, 0), kp(0.3, H * 0.035), kp(1, H * 0.02) }),
		alpha = NumberSequence.new({ kp(0, 1), kp(0.3, 0.45), kp(1, 1) }), rate = 2.5 * cfg.ParticleRate, life = NumberRange.new(2, 3.5),
		speed = NumberRange.new(H * 0.01, H * 0.025), accel = Vector3.new(0, H * 0.02, 0), rotSpeed = NumberRange.new(-40, 40), light = 0.6 })
	-- the ribbons themselves are drawn and turned by AuraFXClient round AuraCore
	m:SetAttribute("RibbonH", bodyH)
	CollectionService:AddTag(m, "AuraRibbons")
end
---------------------------------------------------------------- HUGE: soft icy halo
Styled.Huge = function(m, char, root, floorY, bodyH)
	local cfg = S.Huge
	local H = bodyH * cfg.Size
	local tr, br = cfg.Transparency, cfg.Brightness
	local torso, core = anchors(m, char, root, floorY, bodyH, 0.62)
	-- bright diffused halo behind the head and shoulders, fading into pale blue mist, with broad faint rays
	local back = part(m, "Halo", Vector3.one * 0.1, torso.CFrame * C(0, torso.Size.Y * 0.3, 0)) -- inside the body
	weld(torso, back)
	local bb = billboard(back, Vector2.new(H * 1.5, H * 1.5), 1.6 * br)
	local rays = image(bb, T.Rays, 1, cfg.Ice, math.min(1, 0.55 + tr), 1); pulse(rays, "ImageTransparency", math.min(1, 0.58 + tr), 0.06, 0.5)
	image(bb, T.Glow, 0.95, cfg.Haze, math.min(1, 0.45 + tr), 2)
	local halo = image(bb, T.Glow, 0.6, cfg.Ice, math.min(1, 0.2 + tr), 3); pulse(halo, "ImageTransparency", math.min(1, 0.22 + tr), 0.1, 0.8)
	image(bb, T.Glow, 0.32, cfg.Core, math.min(1, 0.05 + tr), 4)
	-- (the pool of light under the feet and the mist round the feet were removed: no aura under anyone's feet)
	-- sparse tiny sparkles at different heights, drifting up
	local field = bodyBox(m, root, floorY, bodyH, 0.7, 1, 0.5)
	emitter(field, { tex = T.Star, color = cfg.Sparkle, size = NumberSequence.new({ kp(0, 0), kp(0.4, H * 0.02), kp(1, 0) }),
		alpha = NumberSequence.new({ kp(0, 1), kp(0.4, 0), kp(1, 1) }), rate = 5 * cfg.ParticleRate, life = NumberRange.new(1.8, 3),
		speed = NumberRange.new(0, H * 0.01), accel = Vector3.new(0, H * 0.012, 0), bright = 1.5 * br })
	light(back, cfg.Ice, 0.5 * br, H * 0.7)
end

---------------------------------------------------------------- GOLIATH: golden light pillars
Styled.Goliath = function(m, char, root, floorY, bodyH)
	local cfg = S.Goliath
	local H = bodyH
	local br = cfg.Brightness
	local torso, core = anchors(m, char, root, floorY, bodyH, 0.55)
	-- glowing band round the feet: white-yellow core, gold edges, amber halo (slow pulse)
	-- (the glowing band round the feet was removed: no aura on the ground under anyone's feet)
	-- narrow pillars of golden energy round the body, some in front and some behind, of different heights
	local n = cfg.PillarCount
	for k = 1, n do
		local a = (k - 1) / n * math.pi * 2 + 0.4
		local r = H * cfg.Spacing * (0.32 + ((k * 37) % 10) / 10 * 0.4)
		local h = H * cfg.PillarHeight * (0.42 + ((k * 53) % 10) / 10 * 0.4)
		local base = part(m, "Pillar", Vector3.one * 0.1, root.CFrame * C(math.cos(a) * r, floorY + 0.05, math.sin(a) * r))
		weld(root, base)
		local a0 = Instance.new("Attachment"); a0.Parent = base
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, h, 0); a1.Parent = base
		local function beam(width, color, trans, bright)
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = a0, a1
			b.Color = seq(color); b.Width0, b.Width1 = width, width * 0.6
			b.Transparency = NumberSequence.new({ kp(0, trans + 0.2), kp(0.15, trans), kp(0.85, trans), kp(1, 1) })
			b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = bright * br; b.FaceCamera = true; b.Segments = 6
			b.Parent = base
			return b
		end
		local glow = beam(H * 0.075, ColorSequence.new(cfg.Gold, cfg.Amber), 0.55, 1.5) -- wide soft glow
		local coreB = beam(H * 0.022, cfg.Core, 0.05, 3) -- bright narrow core
		local flick = beam(H * 0.045, ColorSequence.new(cfg.Yellow, cfg.Gold), 0.35, 2) -- flickering edges, energy flowing up
		flick.Texture = T.Pillar; flick.TextureMode = Enum.TextureMode.Wrap; flick.TextureLength = H * 0.3; flick.TextureSpeed = 1.2 + (k % 3) * 0.3
		-- (not in sync: each pillar flickers at its own speed)
		pulse(glow, "Brightness", 1.5 * br, 0.5 * br, 2 + (k % 4) * 0.7)
		pulse(coreB, "Brightness", 3 * br, 0.8 * br, 3 + (k % 3) * 0.9)
		-- a four-point star flare at the top, softly shimmering
		local bb = billboard(base, Vector2.new(H * 0.32, H * 0.09), 3 * br, Vector3.new(0, h, 0))
		local f = image(bb, T.Flare, 1, cfg.Yellow, 0, 1); pulse(f, "ImageTransparency", 0.15, 0.2, 2.5 + k * 0.4)
		-- a few embers off the pillar
		emitter(base, { tex = T.Sparks, color = cfg.Yellow, size = NumberSequence.new({ kp(0, H * 0.012), kp(1, 0) }),
			alpha = NumberSequence.new({ kp(0, 0), kp(1, 1) }), rate = 1.5 * cfg.ParticleRate, life = NumberRange.new(0.8, 1.6),
			speed = NumberRange.new(H * 0.03, H * 0.07), spread = Vector2.new(15, 15), shape = Enum.ParticleEmitterShape.Box })
	end
	-- floating golden embers and soft glowing flecks round the legs and torso
	local field = bodyBox(m, root, floorY, bodyH, 0.6, 0.75, 0.38)
	emitter(field, { tex = T.Sparks, color = ColorSequence.new(cfg.Yellow, cfg.Amber), size = NumberSequence.new({ kp(0, H * 0.015), kp(1, 0) }),
		alpha = NumberSequence.new({ kp(0, 0), kp(1, 1) }), rate = 5 * cfg.ParticleRate, life = NumberRange.new(1.2, 2.2),
		speed = NumberRange.new(H * 0.01, H * 0.03), accel = Vector3.new(0, H * 0.04, 0) })
	emitter(field, { tex = T.Glow, color = cfg.Gold, size = NumberSequence.new({ kp(0, 0), kp(0.5, H * 0.05), kp(1, 0) }),
		alpha = NumberSequence.new({ kp(0, 1), kp(0.5, 0.55), kp(1, 1) }), rate = 2 * cfg.ParticleRate, life = NumberRange.new(1.5, 2.5),
		speed = NumberRange.new(0, H * 0.01), accel = Vector3.new(0, H * 0.01, 0) })
	light(core, cfg.Gold, 0.9 * br, H * 0.8) -- (from the chest now: the band at the feet is gone)
end

return Styled
