--[[ Height auras + height accessories.
  Every height except Average gets a particle aura and one or more themed accessories.
  Called from HeightRNGServer (applyGear) after the character is scaled.
  Accessories skip a slot (Head / Right / Left) when the player is wearing crafted gear there.
  Moving bits (dribbling basketball, orbiting clouds, blinking light) are animated on each client
  by StarterPlayerScripts.AuraAnimator, using the tags AuraBounce / AuraOrbit / AuraBlink. ]]
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Auras = {}
local NO_AURA -- (set below, before "accessories")
-- Titan, Towering, Huge, Goliath, Big, Lagann and Gurren Lagann have styled auras (ServerScriptService.StyledAuras);
-- their particle entries below are no longer used
local Styled = require(script.Parent:WaitForChild("StyledAuras"))
local ArcaneDark = require(script.Parent:WaitForChild("ArcaneDarkAura")) -- Behemoth's ARCANE : DARK aura
local Aquatic = require(script.Parent:WaitForChild("AquaticAura")) -- Lanky's water vortex aura
local ZeusAura = require(script.Parent:WaitForChild("ZeusAura")) -- Zeus's golden lightning aura

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local PI = math.pi
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARKS = "rbxasset://textures/particles/fire_sparks_main.dds"
local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local METAL, NEON, WOOD = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Wood

---------------------------------------------------------------- helpers
local function newPart(m, size, cf, color, mat, shape)
	local p = Instance.new("Part")
	if shape then p.Shape = shape end
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
	p.CastShadow = false
	p.Parent = m
	return p
end

-- a part welded (rigidly, where it is now) to `base`
local function gp(m, base, size, cf, color, mat, shape)
	local p = newPart(m, size, cf, color, mat, shape)
	local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = p; w.Parent = p
	return p
end

local function cylY(len, dia) return V(len, dia, dia) end -- use with an A(0,0,PI/2) rotation so the axis points up
local UP = A(0, 0, PI / 2)
local FWD = A(0, PI / 2, 0) -- cylinder axis along Z (facing forward)

local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

-- particle emitter around the body. o: color (Color3 or ColorSequence), tex, size, rate, life, speed, rise, alpha, light, shape
local function emitter(parent, s, o)
	local e = Instance.new("ParticleEmitter")
	e.Texture = o.tex or SPARK
	e.Color = typeof(o.color) == "ColorSequence" and o.color or ColorSequence.new(o.color)
	e.LightEmission = o.light or 1
	local size = (o.size or 0.5) * s
	e.Size = NumberSequence.new({ kp(0, 0), kp(0.25, size), kp(1, size * (o.endSize or 0.2)) })
	local a = o.alpha or 0.2
	e.Transparency = NumberSequence.new({ kp(0, 1), kp(0.2, a), kp(0.8, a + (1 - a) * 0.4), kp(1, 1) })
	e.Rate = o.rate or 8
	local life = o.life or 1.4
	e.Lifetime = NumberRange.new(life, life * 1.5)
	e.Speed = NumberRange.new((o.speed or 0.6) * s, (o.speed or 0.6) * s * 1.6)
	e.Acceleration = V(0, (o.rise or 1.5) * s, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-(o.spin or 60), o.spin or 60)
	e.Drag = o.drag or 0
	e.Shape = o.shape or Enum.ParticleEmitterShape.Cylinder
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.EmissionDirection = Enum.NormalId.Top
	e.LightInfluence = 0
	e.Parent = parent
	return e
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)) })
local function grad(a, b) return ColorSequence.new(a, b) end
local rgb = Color3.fromRGB

---------------------------------------------------------------- auras (one table per height)
-- each entry: list of emitter settings; light = PointLight color/brightness; ring = extra emitter at the feet
local AURAS = {
	Tall = { { color = rgb(190, 235, 160), rate = 5, size = 0.35 } },
	Lanky = { aquatic = true }, -- Aquatic: water vortex, glowing pool, starburst (ServerScriptService.AquaticAura)
	Big = { { color = rgb(110, 235, 110), rate = 9, size = 0.45 }, { tex = SMOKE, color = rgb(90, 200, 90), rate = 3, size = 1.2, alpha = 0.75, light = 0.3, rise = 0.5 } },
	Huge = { { color = rgb(80, 220, 210), rate = 10, size = 0.6, alpha = 0.35, rise = 2.5, spin = 20 }, { color = rgb(200, 255, 250), rate = 6, size = 0.25 } },
	Towering = { { color = rgb(255, 225, 90), rate = 14, size = 0.5 }, light = { rgb(255, 225, 90), 1.2 } },
	Giant = { { tex = FIRE, color = grad(rgb(255, 180, 60), rgb(255, 80, 20)), rate = 14, size = 0.7, rise = 3, alpha = 0.3 },
		{ tex = SPARKS, color = rgb(255, 170, 60), rate = 8, size = 0.25, rise = 4 }, light = { rgb(255, 150, 50), 1.5 } },
	Mega = {}, -- (its pink and white particles were removed on request; the 3D halo aura stays)
	Titan = { { tex = FIRE, color = grad(rgb(255, 90, 70), rgb(160, 0, 0)), rate = 18, size = 0.8, rise = 3, alpha = 0.25 },
		{ tex = SMOKE, color = rgb(60, 20, 20), rate = 4, size = 1.5, alpha = 0.6, light = 0, rise = 1 }, light = { rgb(255, 70, 70), 1.6 }, ring = rgb(255, 80, 60) },
	Behemoth = { arcane = true }, -- ARCANE : DARK: arcane seal, orbiting crystals, title (ServerScriptService.ArcaneDarkAura)
	Colossal = { { color = grad(rgb(255, 230, 120), rgb(255, 170, 40)), rate = 22, size = 0.55 }, { tex = SPARKS, color = rgb(255, 215, 80), rate = 10, size = 0.3, rise = 5 },
		light = { rgb(255, 215, 80), 2 }, ring = rgb(255, 200, 70) },
	Goliath = { { tex = SMOKE, color = grad(rgb(215, 160, 100), rgb(140, 90, 50)), rate = 8, size = 1.3, alpha = 0.6, light = 0.2, rise = 0.6 },
		{ color = rgb(230, 150, 80), rate = 14, size = 0.4 }, light = { rgb(205, 125, 60), 1.6 }, ring = rgb(220, 140, 70) },
	Hercules = { guardian = true }, -- Divine Guardian: shield + rune halo, see guardianAura below
	-- Lagann: green drill energy spiralling up round the mech suit (ITEMS.Lagann)
	Lagann = { { color = grad(rgb(150, 255, 150), rgb(60, 210, 100)), rate = 12, size = 0.4, rise = 2.5 }, { tex = SPARKS, color = rgb(120, 255, 140), rate = 6, size = 0.25, rise = 4 },
		light = { rgb(120, 255, 140), 1.4 } },
	-- Gurren Lagann: spiral flames - orange fire and green drill sparks
	["Gurren Lagann"] = { { color = grad(rgb(255, 200, 70), rgb(255, 70, 40)), rate = 16, size = 0.6, rise = 3.5 }, { tex = SPARKS, color = rgb(120, 255, 140), rate = 8, size = 0.35, rise = 5 },
		light = { rgb(255, 140, 60), 2 } },
	Skyscraper = { electric = true }, -- pixel electric aura, see electricAura below
	Zeus = { zeus = true }, -- golden lightning, ground glow and surges (ServerScriptService.ZeusAura)
	Atomic = { atomic = true }, -- the atom (four orbital rings + nucleus), see atomicAura below
}

---------------------------------------------------------------- Atomic: four orbital rings round a white nucleus
-- The server only places an invisible "AtomicCore" at the chest (welded, so it follows you walking, running and
-- jumping) with white sparkles; every client draws the rings + nucleus round it (StarterPlayerScripts.AtomicAuraClient,
-- using ReplicatedStorage.HeightRNG.AtomicRings). Blue rings, red nucleus.
local function atomicAura(m, char, root, floorY, bodyH)
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or root
	local core = newPart(m, Vector3.one * math.max(0.05, bodyH * 0.1), root.CFrame * C(0, floorY + bodyH * 0.68, 0), Color3.new(1, 1, 1))
	core.Name = "AtomicCore"; core.Transparency = 1
	local w = Instance.new("WeldConstraint"); w.Part0 = torso; w.Part1 = core; w.Parent = core
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARK; e.LightEmission = 1; e.LightInfluence = 0
	e.Color = ColorSequence.new(Color3.fromRGB(150, 205, 255), Color3.fromRGB(45, 130, 255))
	e.Size = NumberSequence.new({ kp(0, 0), kp(0.3, bodyH * 0.035), kp(1, 0) })
	e.Transparency = NumberSequence.new({ kp(0, 1), kp(0.3, 0.1), kp(1, 1) })
	e.Rate = 7; e.Lifetime = NumberRange.new(1.2, 2.2); e.Speed = NumberRange.new(bodyH * 0.1, bodyH * 0.3)
	e.SpreadAngle = Vector2.new(180, 180); e.Drag = 1.5; e.RotSpeed = NumberRange.new(-60, 60)
	e.Parent = core
	m:SetAttribute("AtomicH", bodyH)
	CollectionService:AddTag(m, "AtomicAura")
end

---------------------------------------------------------------- Hercules: Divine Guardian
-- The server places an invisible "GuardianCore" at the chest (welded, so it follows you) carrying the parts every
-- player sees through replication: drifting four-point sparkles, curved wisps of light and a warm light. Each client
-- draws the shield, the rune halo, the floor rune circle, orbiting wisps and light shafts round it
-- (StarterPlayerScripts.GuardianAuraClient). Settings: ReplicatedStorage.HeightRNG.GuardianAuraConfig.
local function guardianAura(m, char, root, floorY, bodyH)
	local CFG = require(game:GetService("ReplicatedStorage").HeightRNG.GuardianAuraConfig)
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or root
	local core = newPart(m, Vector3.one * math.max(0.05, bodyH * 0.05), root.CFrame * C(0, floorY + bodyH * CFG.ChestHeight, 0), Color3.new(1, 1, 1))
	core.Name = "GuardianCore"; core.Transparency = 1
	local w = Instance.new("WeldConstraint"); w.Part0 = torso; w.Part1 = core; w.Parent = core
	-- a box round the body for the particles to drift off
	local field = newPart(m, V(bodyH * 0.55, bodyH * 0.95, bodyH * 0.4), root.CFrame * C(0, floorY + bodyH * 0.5, 0), Color3.new(1, 1, 1))
	field.Name = "GuardianField"; field.Transparency = 1
	local fw = Instance.new("WeldConstraint"); fw.Part0 = root; fw.Part1 = field; fw.Parent = field
	local col, dens, H = CFG.Colors, CFG.ParticleDensity, bodyH * CFG.Size
	local function pe(o)
		local e = Instance.new("ParticleEmitter")
		e.Texture = o.tex; e.LightEmission = 1; e.LightInfluence = 0; e.Brightness = 1.6 * CFG.Brightness
		e.Color = ColorSequence.new(col.White, col.Gold)
		e.Size = o.size; e.Transparency = o.alpha
		e.Rate = o.rate * dens; e.Lifetime = o.life
		e.Speed = o.speed; e.Acceleration = o.accel or Vector3.zero; e.Drag = o.drag or 0
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = o.rot or NumberRange.new(0)
		e.SpreadAngle = Vector2.new(180, 180); e.TimeScale = CFG.AnimationSpeed
		e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Parent = field
		return e
	end
	-- small four-point sparkles drifting round the body, twinkling
	pe({ tex = CFG.Textures.Star, rate = 9, life = NumberRange.new(1.6, 3),
		size = NumberSequence.new({ kp(0, 0), kp(0.2, H * 0.03), kp(0.5, H * 0.012), kp(0.8, H * 0.028), kp(1, 0) }),
		alpha = NumberSequence.new({ kp(0, 1), kp(0.2, 0), kp(0.8, 0.1), kp(1, 1) }),
		speed = NumberRange.new(H * 0.01, H * 0.04), accel = V(0, H * 0.015, 0), drag = 0.5 })
	-- curved wisps of light, slowly turning as they rise and fade
	pe({ tex = CFG.Textures.Wisp, rate = 2.5, life = NumberRange.new(1.4, 2.2),
		size = NumberSequence.new({ kp(0, H * 0.08), kp(1, H * 0.16) }),
		alpha = NumberSequence.new({ kp(0, 1), kp(0.3, 0.35), kp(0.7, 0.5), kp(1, 1) }),
		speed = NumberRange.new(0, H * 0.02), accel = V(0, H * 0.03, 0), rot = NumberRange.new(-70, 70) })
	local l = Instance.new("PointLight"); l.Color = col.Light; l.Shadows = false
	l.Brightness = 0.8 * CFG.Brightness; l.Range = math.min(H * 1.1, 45)
	l.Parent = core
	-- from the Hercules reveal: a small, soft lion crest behind the upper body, sparse rising gold, a soft foot glow
	local okCrest, Crest = pcall(function() return require(game:GetService("ReplicatedStorage").HeightRNG.HerculesCrest) end)
	if okCrest then
		local cs = bodyH * 0.42
		local crest = newPart(m, V(cs, cs, 0.05), torso.CFrame * C(0, bodyH * 0.03, torso.Size.Z / 2 + bodyH * 0.07), Color3.new(1, 1, 1))
		crest.Name = "HerculesCrest"; crest.Transparency = 1
		local cw = Instance.new("WeldConstraint"); cw.Part0 = torso; cw.Part1 = crest; cw.Parent = crest
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local sg = Instance.new("SurfaceGui")
			sg.Face = face; sg.LightInfluence = 0; sg.Brightness = 1.3; sg.MaxDistance = 400
			sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; sg.CanvasSize = Vector2.new(400, 400)
			sg.Parent = crest
			local g = Crest.build(sg, { px = 400 })
			g.GroupTransparency = 0.5 -- (subtle)
		end
	end
	pe({ tex = CFG.Textures.Star, rate = 2.5, life = NumberRange.new(2, 3),
		size = NumberSequence.new({ kp(0, 0), kp(0.25, H * 0.018), kp(1, 0) }),
		alpha = NumberSequence.new({ kp(0, 1), kp(0.2, 0.1), kp(1, 1) }),
		speed = NumberRange.new(0, H * 0.01), accel = V(0, H * 0.05, 0) })
	-- (the soft gold glow at the feet was removed: no aura on the ground under anyone's feet)
	m:SetAttribute("GuardianH", bodyH)
	CollectionService:AddTag(m, "GuardianAura")
end

---------------------------------------------------------------- Skyscraper: pixelated electric aura
-- Blue/cyan pixel flames, square sparks, energy clusters and lightning fragments burst off every body part.
-- Each body part gets an invisible copy (welded, same size) inside the HeightAura model to emit from, so the
-- aura follows the character and is removed with the rest of the aura. Flickering lightning and the pulsing
-- glow are drawn on each client by StarterPlayerScripts.ElectricAuraClient (tag "ElectricAura").
local PX = {
	square = "rbxassetid://122843511375962",
	flame = "rbxassetid://86721965331355",
	bolt = "rbxassetid://134834922251689",
	cluster = "rbxassetid://85258078806671",
}
local E_WHITE, E_CYAN, E_NEON, E_BLUE = rgb(201, 255, 255), rgb(0, 239, 255), rgb(0, 165, 255), rgb(8, 123, 255)
local ELECTRIC_PARTS = { Head = 1, UpperTorso = 1, LowerTorso = 1, Torso = 1, RightUpperArm = 1, LeftUpperArm = 1, RightLowerArm = 1, LeftLowerArm = 1,
	RightUpperLeg = 1, LeftUpperLeg = 1, RightLowerLeg = 1, LeftLowerLeg = 1, ["Right Arm"] = 1, ["Left Arm"] = 1, ["Right Leg"] = 1, ["Left Leg"] = 1 }

local function pxEmitter(parent, o)
	local e = Instance.new("ParticleEmitter")
	e.Texture = o.tex
	e.Color = o.color
	e.LightEmission = 1; e.LightInfluence = 0; e.Brightness = o.bright or 2
	e.Size = o.size
	e.Transparency = o.alpha
	e.Rate = o.rate
	e.Lifetime = o.life
	e.Speed = o.speed
	e.Acceleration = o.accel or Vector3.zero
	e.Drag = o.drag or 0
	e.Rotation = o.rot or NumberRange.new(0)
	e.RotSpeed = NumberRange.new(0) -- pixel art stays square-on
	e.SpreadAngle = o.spread or Vector2.new(15, 15)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.ZOffset = o.z or 0
	e.Parent = parent
	return e
end

local function electricAura(m, char, root, s)
	local u = 0.4 * s -- one "pixel" of the reference, scaled to the character
	local function cs(a, b, c) return ColorSequence.new({ ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(0.5, b), ColorSequenceKeypoint.new(1, c) }) end
	for _, bp in ipairs(char:GetChildren()) do
		if bp:IsA("BasePart") and ELECTRIC_PARTS[bp.Name] then
			local f = newPart(m, bp.Size * 1.05, bp.CFrame, E_CYAN)
			f.Name = "ElectricField"; f.Transparency = 1
			local w = Instance.new("WeldConstraint"); w.Part0 = bp; w.Part1 = f; w.Parent = f
			local big = (bp.Name == "UpperTorso" or bp.Name == "Torso" or bp.Name == "Head") and 1.6 or 1
			-- electric flames: pixel tongues, white-blue core fading to blue, licking upward
			pxEmitter(f, { tex = PX.flame, color = cs(E_WHITE, E_CYAN, E_BLUE), rate = 9 * big,
				size = NumberSequence.new({ kp(0, 1.6 * u), kp(0.3, 3.2 * u), kp(1, 0.8 * u) }),
				alpha = NumberSequence.new({ kp(0, 0.6), kp(0.15, 0.05), kp(0.7, 0.3), kp(1, 1) }),
				life = NumberRange.new(0.3, 0.55), speed = NumberRange.new(1 * u, 3 * u), accel = Vector3.new(0, 14 * u, 0),
				rot = NumberRange.new(-12, 12), spread = Vector2.new(25, 25), z = 0.2 })
			-- small square particles (blue) drifting up and sideways
			pxEmitter(f, { tex = PX.square, color = ColorSequence.new(E_NEON, E_BLUE), rate = 10 * big,
				size = NumberSequence.new(0.28 * u), alpha = NumberSequence.new({ kp(0, 0), kp(0.7, 0.2), kp(1, 1) }),
				life = NumberRange.new(0.5, 1), speed = NumberRange.new(2 * u, 5 * u), accel = Vector3.new(0, 4 * u, 0), drag = 1.5,
				spread = Vector2.new(70, 70) })
			-- bright cyan squares, medium size
			pxEmitter(f, { tex = PX.square, color = ColorSequence.new(E_CYAN), rate = 4 * big,
				size = NumberSequence.new({ kp(0, 0.6 * u), kp(1, 0.3 * u) }), alpha = NumberSequence.new({ kp(0, 0), kp(0.6, 0.1), kp(1, 1) }),
				life = NumberRange.new(0.4, 0.8), speed = NumberRange.new(3 * u, 6 * u), accel = Vector3.new(0, 3 * u, 0), drag = 2,
				spread = Vector2.new(50, 50) })
			-- tiny white-blue sparks that shoot away
			pxEmitter(f, { tex = PX.square, color = ColorSequence.new(E_WHITE), rate = 4 * big, bright = 3,
				size = NumberSequence.new(0.16 * u), alpha = NumberSequence.new({ kp(0, 0), kp(1, 1) }),
				life = NumberRange.new(0.2, 0.4), speed = NumberRange.new(8 * u, 14 * u), drag = 3, spread = Vector2.new(80, 80) })
			-- larger glowing energy clusters close to the body
			pxEmitter(f, { tex = PX.cluster, color = cs(E_WHITE, E_CYAN, E_NEON), rate = 2 * big,
				size = NumberSequence.new({ kp(0, 1.4 * u), kp(1, 2.4 * u) }), alpha = NumberSequence.new({ kp(0, 0.3), kp(0.3, 0.15), kp(1, 1) }),
				life = NumberRange.new(0.25, 0.45), speed = NumberRange.new(0.5 * u, 1.5 * u), rot = NumberRange.new(0, 0), z = 0.4 })
			-- pixel lightning fragments that flash for a moment
			pxEmitter(f, { tex = PX.bolt, color = ColorSequence.new(E_WHITE, E_CYAN), rate = 1 * big, bright = 3,
				size = NumberSequence.new(1.8 * u), alpha = NumberSequence.new({ kp(0, 0), kp(0.6, 0), kp(1, 1) }),
				life = NumberRange.new(0.08, 0.16), speed = NumberRange.new(0.5 * u, 1 * u), rot = NumberRange.new(-180, 180), z = 0.5 })
		end
	end
	-- the blue glow (pulsed on the client)
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or root
	local glow = Instance.new("PointLight"); glow.Name = "ElectricGlow"; glow.Color = E_NEON
	glow.Brightness = 2.2; glow.Range = math.min(60, 9 * s ^ 0.6); glow.Shadows = false
	glow.Parent = m:FindFirstChild("ElectricField") or m
	m:SetAttribute("ElectricScale", s)
	CollectionService:AddTag(m, "ElectricAura")
end

-- heights that get no aura at all (only their armour / items)
NO_AURA = { Goliath = true }

---------------------------------------------------------------- accessories
-- P = { root, head, torso, rh, lh, hum, floorY (feet height in root space), top (top of head CFrame), face (front of head CFrame) }
local ITEMS = {}

-- Heights below Giant (Tall, Lanky, Big, Huge, Towering) get no accessories, only their aura.

-- GIANT (taller than a basketball hoop): a basketball dribbling from the right hand (the red headband was removed)
ITEMS.Giant = {
	{ slot = "Right", build = function(m, P, s)
		local root = P.root
		local hand = root.CFrame:PointToObjectSpace(P.rh.Position)
		local d = 0.9 * s
		local x, z = hand.X + 0.2 * s, hand.Z - 0.6 * s
		local floor = P.floorY + d / 2
		local top = hand.Y - P.rh.Size.Y / 2 - d / 2
		local ball
		local meshes = game:GetService("ServerStorage"):FindFirstChild("AuraMeshes")
		local tmpl = meshes and meshes:FindFirstChild("BasketballMesh")
		if tmpl then
			-- the realistic ball modelled in Blender (pebbled leather, seams, bump map)
			ball = tmpl:Clone()
			ball.Size = V(d, d, d); ball.CFrame = root.CFrame * C(x, top, z)
			ball.Anchored = false; ball.CanCollide = false; ball.CanQuery = false; ball.CanTouch = false; ball.Massless = true
			ball.Parent = m
		else
			ball = newPart(m, V(d, d, d), root.CFrame * C(x, top, z), rgb(225, 105, 30), Enum.Material.Fabric, BALL)
			for _, rot in ipairs({ CFrame.identity, FWD, UP }) do
				gp(m, ball, V(0.03 * d, 1.04 * d, 1.04 * d), ball.CFrame * rot, rgb(20, 20, 20), nil, CYL)
			end
		end
		ball.Name = "Basketball"
		local w = Instance.new("Weld"); w.Name = "BounceWeld"; w.Part0 = root; w.Part1 = ball; w.C0 = C(x, top, z); w.Parent = ball
		ball:SetAttribute("X", x); ball:SetAttribute("Z", z)
		ball:SetAttribute("Floor", floor); ball:SetAttribute("Top", top)
		ball:SetAttribute("Period", 0.55 * math.sqrt(s))
		CollectionService:AddTag(ball, "AuraBounce")
	end },
}

-- MEGA (taller than a giraffe): a little giraffe riding on your shoulder
-- (the shoulder giraffe was removed from Mega on request; rename this back to ITEMS.Mega to bring it back)
ITEMS.MegaGiraffeRemoved = { { slot = "Shoulder", build = function(m, P, s)
	local t = P.torso
	local g = 1.3 * s
	local base = t.CFrame * C(-(t.Size.X / 2 - 0.15 * s), t.Size.Y / 2, 0) * A(0, 0.5, 0) -- out on the shoulder, turned slightly outward
	-- the cartoon giraffe modelled in Blender (ServerStorage.GearMeshes.GiraffeMesh); falls back to the block one below
	local gm = game:GetService("ServerStorage"):FindFirstChild("GearMeshes")
	local tmpl = gm and gm:FindFirstChild("GiraffeMesh")
	if tmpl then
		local g1 = tmpl:Clone()
		g1.Size = (tmpl:GetAttribute("BaseSize") or tmpl.Size) * g
		g1.CFrame = base * C(0, 0.8535 * g, -0.075 * g) -- its centre: feet on the shoulder, facing forward
		g1.Anchored = false; g1.CanCollide = false; g1.CanQuery = false; g1.CanTouch = false; g1.Massless = true
		g1.Parent = m
		local w = Instance.new("WeldConstraint"); w.Part0 = t; w.Part1 = g1; w.Parent = g1
		return
	end
	local YEL, BROWN = rgb(235, 185, 75), rgb(130, 75, 35)
	local body = gp(m, t, V(0.35, 0.35, 0.7) * g, base * C(0, 0.55 * g, 0), YEL)
	for _, lx in ipairs({ -0.12, 0.12 }) do
		for _, lz in ipairs({ -0.25, 0.25 }) do
			gp(m, t, V(0.1, 0.45, 0.1) * g, base * C(lx * g, 0.2 * g, lz * g), YEL)
		end
	end
	gp(m, t, V(0.14, 0.85, 0.14) * g, base * C(0, 1.0 * g, -0.42 * g) * A(-0.3, 0, 0), YEL)
	gp(m, t, V(0.16, 0.17, 0.34) * g, base * C(0, 1.45 * g, -0.62 * g), YEL)
	for _, ox in ipairs({ -0.05, 0.05 }) do
		gp(m, t, V(0.04, 0.13, 0.04) * g, base * C(ox * g, 1.58 * g, -0.52 * g), BROWN)
	end
	gp(m, t, V(0.04, 0.3, 0.04) * g, base * C(0, 0.6 * g, 0.38 * g) * A(0.5, 0, 0), BROWN)
	for i, sp in ipairs({ { 0.1, -0.2 }, { -0.05, 0.05 }, { 0.08, 0.22 } }) do
		for _, side in ipairs({ -1, 1 }) do
			gp(m, t, V(0.02, 0.11, 0.13) * g, body.CFrame * C(side * 0.18 * g, sp[1] * g, sp[2] * g), BROWN)
		end
	end
end } }

-- TITAN: (the bus driver cap was removed)
local _removedTitanCap = { { slot = "Head", build = function(m, P, s)
	local NAVY, GOLD = rgb(30, 40, 80), rgb(250, 200, 60)
	gp(m, P.head, cylY(0.4 * s, 1.2 * s), P.top * C(0, 0.12 * s, 0) * UP, NAVY, nil, CYL)
	gp(m, P.head, cylY(0.14 * s, 1.45 * s), P.top * C(0, 0.38 * s, 0) * UP, NAVY, nil, CYL)
	gp(m, P.head, V(0.95, 0.07, 0.45) * s, P.top * C(0, -0.02 * s, -0.75 * s) * A(-0.15, 0, 0), rgb(15, 15, 20))
	gp(m, P.head, V(0.32, 0.2, 0.05) * s, P.top * C(0, 0.2 * s, -0.62 * s), GOLD, METAL)
end } }

-- BEHEMOTH: (the builder's hard hat with a headlamp was removed - the ARCANE : DARK aura is its look now)
local _removedBehemothHat = { { slot = "Head", build = function(m, P, s)
	local YEL = rgb(255, 200, 30)
	gp(m, P.head, V(1.35, 1.35, 1.35) * s, P.top * C(0, -0.12 * s, 0), YEL, nil, BALL)
	gp(m, P.head, cylY(0.08 * s, 1.65 * s), P.top * C(0, -0.1 * s, 0) * UP, YEL, nil, CYL)
	gp(m, P.head, V(0.18, 0.12, 1.25) * s, P.top * C(0, 0.55 * s, 0), rgb(240, 185, 20))
	local lamp = gp(m, P.head, V(0.3, 0.3, 0.12) * s, P.top * C(0, 0.2 * s, -0.66 * s), rgb(255, 255, 230), NEON)
	local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Range = 24 * s ^ 0.5; sl.Brightness = 3; sl.Angle = 50
	sl.Color = rgb(255, 250, 220); sl.Parent = lamp
end } }

-- COLOSSAL (taller than a T-Rex): a giant dinosaur bone club
ITEMS.Colossal = { { slot = "Right", build = function(m, P, s)
	local hand = P.rh
	local at = hand.CFrame * C(0, -hand.Size.Y / 2, 0)
	local BONE = rgb(235, 225, 200)
	gp(m, hand, V(0.32, 0.32, 2.4) * s, at * C(0, -0.1 * s, -0.9 * s), BONE)
	for _, z in ipairs({ 0.3, -2.1 }) do
		for _, x in ipairs({ -0.17, 0.17 }) do
			gp(m, hand, V(0.5, 0.5, 0.5) * s, at * C(x * s, -0.1 * s, z * s), BONE, nil, BALL)
		end
	end
end } }

-- GOLIATH: the Goliath kit modelled in Studio - ServerStorage.GoliathKit is an R15 Goliath wearing it (a copy of the
-- Workspace.Goliath model). The armour (helmet, breastplate, pauldrons, bracers, tunic, belt, pteruges, greaves, sandals)
-- is fitted onto each of your own body parts, sized to them (no helmet); the shield is worn on your back. StarterPlayerScripts.GoliathGearClient moves the spear and shield as you walk (tag "GoliathGrip").
local goliathKitCache
local function goliathKit()
	if goliathKitCache ~= nil then return goliathKitCache or nil end
	local kit = game:GetService("ServerStorage"):FindFirstChild("GoliathKit")
	if not kit then goliathKitCache = false; warn("[HeightAuras] ServerStorage.GoliathKit is missing"); return nil end
	local low, high = math.huge, -math.huge -- the template's body height (feet to the top of the head)
	for _, p in ipairs(kit:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			low = math.min(low, p.Position.Y - p.Size.Y / 2); high = math.max(high, p.Position.Y + p.Size.Y / 2)
		end
	end
	goliathKitCache = { model = kit, bodyH = high - low }
	return goliathKitCache
end
local function looseGear(p)
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
end
-- the template body part a piece of armour is welded to
local function bodyPartOf(piece, kitModel)
	for _, j in ipairs(piece:GetChildren()) do
		if j:IsA("JointInstance") then
			local other = (j.Part1 == piece) and j.Part0 or j.Part1
			if other and other.Parent == kitModel then return other end
		end
	end
	for _, j in ipairs(kitModel:GetDescendants()) do -- (weld stored elsewhere)
		if j:IsA("JointInstance") and (j.Part0 == piece or j.Part1 == piece) then
			local other = (j.Part1 == piece) and j.Part0 or j.Part1
			if other and other.Parent == kitModel then return other end
		end
	end
	return nil
end
local function fitGoliathArmor(m, char)
	local kit = goliathKit()
	local srcArmor = kit and kit.model:FindFirstChild("Armor")
	if not srcArmor then return end
	local copy = srcArmor:Clone()
	copy.Name = "GoliathArmor"
	local srcList, copyList = srcArmor:GetDescendants(), copy:GetDescendants()
	local remove = {}
	local helmet = srcArmor:FindFirstChild("Helmet") -- (the helmet isn't worn)
	for i, orig in ipairs(srcList) do
		local piece = copyList[i]
		if helmet and orig:IsDescendantOf(helmet) then
			table.insert(remove, piece)
		elseif orig:IsA("BasePart") then
			local tB = bodyPartOf(orig, kit.model)
			local pB = tB and char:FindFirstChild(tB.Name)
			if not pB or not pB:IsA("BasePart") then
				table.insert(remove, piece)
			else
				-- same spot on your body part, stretched to its size (per axis)
				local r = pB.Size / tB.Size
				local rel = tB.CFrame:ToObjectSpace(orig.CFrame)
				local function f(ax) return math.abs(ax.X) * r.X + math.abs(ax.Y) * r.Y + math.abs(ax.Z) * r.Z end
				local fx, fy, fz = f(rel.XVector), f(rel.YVector), f(rel.ZVector)
				local relNew = CFrame.new(rel.Position * r) * rel.Rotation
				piece.Size = Vector3.new(orig.Size.X * fx, orig.Size.Y * fy, orig.Size.Z * fz)
				local mesh = piece:FindFirstChildOfClass("SpecialMesh")
				if mesh then
					if mesh.MeshType == Enum.MeshType.FileMesh then mesh.Scale = mesh.Scale * Vector3.new(fx, fy, fz) end
					mesh.Offset = mesh.Offset * Vector3.new(fx, fy, fz)
				end
				looseGear(piece)
				piece.CFrame = pB.CFrame * relNew
				local w = Instance.new("Weld")
				w.Name = "ArmorWeld"; w.Part0 = pB; w.Part1 = piece; w.C0 = relNew; w.Parent = piece
			end
		elseif orig:IsA("JointInstance") then
			table.insert(remove, piece) -- (the template's own welds)
		end
	end
	for _, o in ipairs(remove) do o:Destroy() end
	local h = copy:FindFirstChild("Helmet"); if h then h:Destroy() end
	copy.Parent = m
end
-- the shield, worn on the back: upright, its face (with the boss) facing out behind you, just behind the breastplate
local function goliathShieldOnBack(m, char, P)
	local kit = goliathKit()
	local srcGear = kit and kit.model:FindFirstChild("Shield")
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not srcGear or not torso then return end
	local k = P.bodyH / kit.bodyH
	local copy = srcGear:Clone()
	copy.Name = "GoliathShield"
	local grip = copy:FindFirstChildWhichIsA("Motor6D", true)
	if grip then grip:Destroy() end
	if math.abs(k - 1) > 0.001 then copy:ScaleTo(k) end
	local core = copy:FindFirstChild("ShieldCore", true)
	local boss = copy:FindFirstChild("ShieldBoss", true)
	if not core then copy:Destroy(); return end
	for _, p in ipairs(copy:GetDescendants()) do if p:IsA("BasePart") then looseGear(p) end end
	-- the shield's own axes: its face points along the core's X axis (towards the boss); "up" as it stood in the template
	local front = Vector3.xAxis
	if boss and core.CFrame:PointToObjectSpace(boss.Position).X < 0 then front = -Vector3.xAxis end
	local up = core.CFrame:VectorToObjectSpace(Vector3.yAxis)
	up = (up - front * up:Dot(front)).Unit
	local S = CFrame.fromMatrix(Vector3.zero, front, up, front:Cross(up))
	local T = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, Vector3.zAxis:Cross(Vector3.yAxis)) -- face -> behind you (+Z), up -> up
	local R = T * S:Inverse()
	-- the shield plate lies flat against the back armour (its handle and straps go inside the body, out of sight)
	local rear = core.Size.X / 2 -- (half the plate's thickness)
	local back = torso.Size.Z / 2
	local armor = m:FindFirstChild("GoliathArmor")
	if armor then
		for _, p in ipairs(armor:GetDescendants()) do
			local w = p:IsA("BasePart") and p:FindFirstChild("ArmorWeld")
			if w and w.Part0 == torso then
				local cf = torso.CFrame:ToObjectSpace(p.CFrame)
				local half = (math.abs(cf.RightVector.Z) * p.Size.X + math.abs(cf.UpVector.Z) * p.Size.Y + math.abs(cf.LookVector.Z) * p.Size.Z) / 2
				back = math.max(back, cf.Position.Z + half)
			end
		end
	end
	local C0 = CFrame.new(0, torso.Size.Y * 0.05, back + rear) * R
	copy:PivotTo(torso.CFrame * C0 * core.CFrame:Inverse() * copy:GetPivot())
	local w = Instance.new("Weld"); w.Name = "ShieldOnBack"; w.Part0 = torso; w.Part1 = core; w.C0 = C0; w.Parent = core
	copy.Parent = m
end
-- the shield / spear: a rigid model held by a grip joint (Motor6D) on a body part, scaled to your body height
local function holdGoliathGear(m, char, P, name)
	local kit = goliathKit()
	local srcGear = kit and kit.model:FindFirstChild(name)
	if not srcGear then return end
	local grip = srcGear:FindFirstChildWhichIsA("Motor6D", true)
	local tB = grip and grip.Part0
	local pB = tB and char:FindFirstChild(tB.Name)
	if not grip or not pB then return end
	local k = P.bodyH / kit.bodyH
	local copy = srcGear:Clone()
	copy.Name = "Goliath" .. name
	local gripCopy = copy:FindFirstChildWhichIsA("Motor6D", true)
	local rootCopy = gripCopy.Part1
	gripCopy:Destroy()
	if math.abs(k - 1) > 0.001 then copy:ScaleTo(k) end
	for _, p in ipairs(copy:GetDescendants()) do if p:IsA("BasePart") then looseGear(p) end end
	local r = pB.Size / tB.Size
	local C0 = CFrame.new(grip.C0.Position * r) * grip.C0.Rotation
	local C1 = CFrame.new(grip.C1.Position * k) * grip.C1.Rotation
	local want = pB.CFrame * C0 * C1:Inverse()
	copy:PivotTo(want * rootCopy.CFrame:Inverse() * copy:GetPivot())
	local motor = Instance.new("Motor6D")
	motor.Name = name .. "Grip"; motor.Part0 = pB; motor.Part1 = rootCopy; motor.C0 = C0; motor.C1 = C1
	motor:SetAttribute("Kind", name)
	motor:SetAttribute("BaseC0", C0)
	motor:SetAttribute("BodyH", P.bodyH)
	-- how it's held relative to the body in the template (GoliathGearClient keeps it held like this)
	local tRoot = kit.model:FindFirstChild("HumanoidRootPart")
	if tRoot then motor:SetAttribute("RestRel", tRoot.CFrame:ToObjectSpace(tB.CFrame * grip.C0).Rotation) end
	motor.Parent = rootCopy
	CollectionService:AddTag(motor, "GoliathGrip")
	copy.Parent = m
end
ITEMS.Goliath = {
	{ slot = "Armor", build = function(m, P, s) fitGoliathArmor(m, P.root.Parent) end },
	{ slot = "Back", build = function(m, P, s) goliathShieldOnBack(m, P.root.Parent, P) end },

	-- (the spear was removed: holdGoliathGear(m, P.root.Parent, P, "Spear") on the Right slot puts it back)
}

-- HERCULES: wooden club (the golden laurel wreath was removed)
ITEMS.Hercules = {
	{ slot = "Right", build = function(m, P, s)
		local hand = P.rh
		local at = hand.CFrame * C(0, -hand.Size.Y / 2, 0)
		local BROWN = rgb(120, 78, 42)
		gp(m, hand, V(0.9, 0.3, 0.3) * s, at * C(0, -0.1 * s, -0.25 * s) * FWD, BROWN, WOOD, CYL)
		gp(m, hand, V(1.0, 0.45, 0.45) * s, at * C(0, -0.1 * s, -1.1 * s) * FWD, BROWN, WOOD, CYL)
		gp(m, hand, V(0.9, 0.62, 0.62) * s, at * C(0, -0.1 * s, -1.95 * s) * FWD, BROWN, WOOD, CYL)
		gp(m, hand, V(0.7, 0.7, 0.7) * s, at * C(0, -0.1 * s, -2.4 * s), BROWN, WOOD, BALL)
	end },
}

-- LAGANN: the player becomes a compact, chunky robot - one oversized head-shaped body (red brow, round forehead
-- device, cyan eyes, pale faceplate, red jaw armour, beige-and-bronze dome), short arms with big red forearm guards, short
-- thick red legs. Built and fitted by ReplicatedStorage.HeightRNG.LagannRobot; the avatar is hidden while it's worn.
ITEMS["Gurren Lagann"] = {
	{ slot = "Suit", build = function(m, P, s)
		local LagannRobot = require(game:GetService("ReplicatedStorage"):WaitForChild("HeightRNG"):WaitForChild("LagannRobot"))
		LagannRobot.GurrenFit(P.root.Parent, m)
	end },
}
ITEMS["Arc Gurren Lagann"] = {
	{ slot = "Suit", build = function(m, P, s)
		local LagannRobot = require(game:GetService("ReplicatedStorage"):WaitForChild("HeightRNG"):WaitForChild("LagannRobot"))
		LagannRobot.ArcFit(P.root.Parent, m)
	end },
}
ITEMS.Lagann = {
	{ slot = "Suit", build = function(m, P, s)
		local LagannRobot = require(game:GetService("ReplicatedStorage"):WaitForChild("HeightRNG"):WaitForChild("LagannRobot"))
		LagannRobot.Fit(P.root.Parent, m)
	end },
}

-- SKYSCRAPER: rooftop antenna with a blinking red light + clouds orbiting your head
ITEMS.Skyscraper = {
	-- (the rooftop antenna with the red light was removed)
	{ slot = "Orbit", build = function(m, P, s)
		local root = P.root
		local y = root.CFrame:PointToObjectSpace(P.head.Position).Y - 0.3 * s
		for i = 1, 3 do
			local phase = (i - 1) / 3 * PI * 2
			local r = 2.6 * s
			local c0 = A(0, phase, 0) * C(r, y + (i - 2) * 0.3 * s, 0)
			local cloud = newPart(m, V(0.9, 0.9, 0.9) * s, root.CFrame * c0, rgb(250, 250, 255), nil, BALL)
			cloud.Transparency = 0.05
			for _, pf in ipairs({ { 0.5, -0.1, 0.65 }, { -0.5, -0.12, 0.7 }, { 0, 0.15, 0.75 } }) do
				local puff = gp(m, cloud, V(pf[3], pf[3], pf[3]) * s, cloud.CFrame * C(0, pf[2] * s, pf[1] * s), rgb(245, 248, 255), nil, BALL)
				puff.Transparency = 0.05
			end
			local w = Instance.new("Weld"); w.Name = "OrbitWeld"; w.Part0 = root; w.Part1 = cloud; w.C0 = c0; w.Parent = cloud
			cloud:SetAttribute("Radius", r); cloud:SetAttribute("Y", y + (i - 2) * 0.3 * s)
			cloud:SetAttribute("Phase", phase); cloud:SetAttribute("Speed", 0.6)
			CollectionService:AddTag(cloud, "AuraOrbit")
		end
	end },
}

---------------------------------------------------------------- 3D aura VFX (particles, trails, beams, lights)
-- Points below are in the units the auras were modelled in (Blender, character 2 units tall, waist at 0).
-- The models came into Roblox mirrored, so a Blender point (x, y, z) sits at (-x, z, y) in the aura.
local TAU = 2 * PI
local function B(x, y, z) return Vector3.new(-x, z, y) end

local function vfxEmitter(parent, k, o)
	local e = Instance.new("ParticleEmitter")
	e.Texture = o.tex or SPARK
	e.Color = typeof(o.color) == "ColorSequence" and o.color or ColorSequence.new(o.color or Color3.new(1, 1, 1))
	e.LightEmission = o.light or 0.7
	e.LightInfluence = 0
	local size = (o.size or 0.1) * k
	if o.grow then
		e.Size = NumberSequence.new({ kp(0, 0), kp(0.3, size), kp(1, size * (o.endSize or 0.15)) })
	else
		e.Size = NumberSequence.new({ kp(0, size), kp(1, size * (o.endSize or 0.15)) })
	end
	e.Transparency = NumberSequence.new({ kp(0, o.alpha0 or 0.1), kp(0.7, o.alpha or 0.3), kp(1, 1) })
	e.Rate = o.rate or 5
	local life = o.life or 0.6
	e.Lifetime = NumberRange.new(life, life * 1.5)
	e.Speed = NumberRange.new((o.speed or 0) * k, (o.speed or 0) * k * 1.5)
	e.SpreadAngle = Vector2.new(o.spread or 15, o.spread or 15)
	e.Acceleration = Vector3.new(0, (o.rise or 0) * k, 0)
	e.Drag = o.drag or 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-(o.spin or 90), o.spin or 90)
	e.LockedToPart = o.locked or false
	e.EmissionDirection = o.dir or Enum.NormalId.Top
	e.Parent = parent
	return e
end

-- A = { k, att, ring, trail, beam, light, made }
local VFX = {}

VFX.Giant = function(A) -- three realistic basketballs circle your head, leaving glowing trails and sparks
	-- (Giant_Ball1-3 in the AuraMeshes model: copies of BasketballMesh on a ring at head height)
	for i = 1, 3 do
		local name = "Giant_Ball" .. i
		local info = A.made[name]
		if info then
			local c = info.rel.Position / A.k -- the ball's centre, in aura units
			A.trail(name, c, 0.1, ColorSequence.new(rgb(255, 190, 90), rgb(255, 90, 20)), 0.35)
			vfxEmitter(A.att(name, c), A.k, { tex = SPARKS, color = rgb(255, 170, 70), size = 0.04, rate = 10, life = 0.4, speed = 0.3, spread = 180 })
		end
	end
	A.light("Giant_Ball1", rgb(255, 140, 50), 1.2, 3)
end

VFX.Mega = function(A) -- glitter off the halos, every sparkle star twinkles
	A.ring("Mega_Halo", 0.76, 0.15, 10, { tex = SPARK, color = grad(rgb(255, 150, 210), rgb(255, 255, 255)), size = 0.06, rate = 2, life = 0.8, speed = 0.05, spread = 180, rise = 0.1 })
	for i = 0, 9 do
		local b = TAU * i / 10 + PI / 10
		local q = B(1.3 * 0.76 * math.cos(b), 1.3 * 0.76 * math.sin(b), 0.15 - 0.12 * 0.76 * math.sin(3 * b))
		vfxEmitter(A.att("Mega_Stars", q), A.k, { tex = SPARK, color = rgb(255, 240, 250), size = 0.16, rate = 1.5, life = 0.5, locked = true, grow = true, spin = 200 })
	end
	A.light("Mega_Halo", rgb(255, 130, 200), 1.2, 4)
end

VFX.Titan = function(A) -- real fire on the flame ring, smoke, floating embers
	A.ring("Titan_Flames", 0.74, -0.97, 12, { tex = FIRE, color = grad(rgb(255, 200, 80), rgb(255, 50, 20)), size = 0.22, rate = 4, life = 0.7, speed = 0.5, rise = 0.8, grow = true, alpha = 0.35 })
	A.ring("Titan_Base", 0.74, -0.95, 6, { tex = SMOKE, color = rgb(70, 40, 35), light = 0, size = 0.3, rate = 1, life = 1.6, speed = 0.4, rise = 0.3, alpha0 = 0.6, alpha = 0.75, grow = true })
	A.ring("Titan_Embers", 0.8, -0.6, 6, { tex = SPARKS, color = rgb(255, 170, 60), size = 0.04, rate = 3, life = 1.2, speed = 0.6, rise = 0.5, spread = 40 })
	A.light("Titan_Flames", rgb(255, 90, 40), 2, 5)
end

VFX.Behemoth = function(A) -- purple energy beams linking the crystals, mist, rising rune sparks
	local function M(x, y, z) return B(x * 0.62, y * 0.62, 0.05 + z * 0.62) end
	A.ring("Behemoth_Runes", 1.345 * 0.62, 0.05, 12, { tex = SPARK, color = grad(rgb(220, 170, 255), rgb(140, 70, 255)), size = 0.05, rate = 2, life = 1, speed = 0.15, rise = 0.25, spread = 30 })
	local pts = {}
	for i = 0, 5 do
		local a = TAU * i / 6 + PI / 6
		local at = A.att("Behemoth_Crystals", M(1.66 * math.cos(a), 1.66 * math.sin(a), (i % 2 == 1) and 0.42 or -0.12))
		pts[i + 1] = at
		vfxEmitter(at, A.k, { tex = SMOKE, color = rgb(150, 80, 255), size = 0.25, rate = 1.5, life = 1.4, speed = 0.05, spread = 180, alpha0 = 0.7, alpha = 0.8, light = 0.5, grow = true })
		vfxEmitter(at, A.k, { tex = SPARK, color = rgb(230, 200, 255), size = 0.12, rate = 1, life = 0.5, locked = true, grow = true })
	end
	for i = 1, 6 do A.beam(pts[i], pts[i % 6 + 1], rgb(180, 110, 255)) end
	A.light("Behemoth_Crystals", rgb(170, 100, 255), 1.8, 5)
end

VFX.Colossal = function(A) -- every meteor is on fire and leaves a smoky fire trail as it orbits
	local function M(x, y, z) return B(x * 0.62, y * 0.62, 0.3 + z * 0.62) end
	local zs = { -0.15, 0.25, 0.05 }
	for i = 0, 2 do
		local a = TAU * i / 3
		local q = M(1.48 * math.cos(a), 1.48 * math.sin(a), zs[i + 1])
		local at = A.att("Colossal_Rocks", q)
		vfxEmitter(at, A.k, { tex = FIRE, color = grad(rgb(255, 220, 120), rgb(255, 70, 20)), size = 0.18, rate = 14, life = 0.45, speed = 0.1, spread = 180, grow = true, alpha = 0.45, light = 0.6 })
		vfxEmitter(at, A.k, { tex = SMOKE, color = rgb(90, 70, 60), light = 0, size = 0.25, rate = 6, life = 1, speed = 0.1, spread = 180, rise = 0.2, alpha0 = 0.5, alpha = 0.7, grow = true })
		A.trail("Colossal_Rocks", q, 0.2, ColorSequence.new(rgb(255, 200, 90), rgb(255, 60, 20)), 0.5)
		A.light(at, rgb(255, 120, 40), 2, 3)
	end
	A.ring("Colossal_Dust", 1.48 * 0.62, 0.3, 8, { tex = SPARKS, color = rgb(255, 215, 120), size = 0.03, rate = 2, life = 0.6, speed = 0.1, spread = 180 })
end

VFX.Goliath = function(A) -- glints flash across the shield emblems, golden dust rises
	for i = 0, 3 do
		local a = TAU * i / 4
		local q = B(1.42 * 0.62 * math.cos(a), 1.42 * 0.62 * math.sin(a), 0.05 * 0.62)
		vfxEmitter(A.att("Goliath_Bosses", q), A.k, { tex = SPARK, color = rgb(255, 240, 190), size = 0.22, rate = 0.8, life = 0.35, locked = true, grow = true, spin = 300 })
	end
	A.ring("Goliath_Shields", 0.82, -0.45, 8, { tex = SPARK, color = rgb(255, 200, 110), size = 0.04, rate = 1.5, life = 1.2, speed = 0.1, rise = 0.3, spread = 40 })
	A.light("Goliath_Bosses", rgb(255, 190, 110), 1.2, 4)
end

VFX.Hercules = function(A) -- lightning sparks crackle off the bolts, golden dust falls from the laurel
	A.ring("Hercules_Laurel", 0.36, 1.3, 8, { tex = SPARK, color = rgb(255, 225, 120), size = 0.05, rate = 2, life = 1.2, speed = 0.15, rise = -0.25, spread = 40, dir = Enum.NormalId.Bottom })
	vfxEmitter(A.att("Hercules_Laurel", B(0, 0, 1.3)), A.k, { tex = SPARK, color = rgb(255, 240, 180), size = 0.6, rate = 0.8, life = 1.6, locked = true, grow = true, alpha0 = 0.6, alpha = 0.75, spin = 20 })
	for i = 0, 3 do
		local a = TAU * i / 4 + PI / 4
		local at = A.att("Hercules_Bolts", B(0.98 * math.cos(a), 0.98 * math.sin(a), 0.05))
		vfxEmitter(at, A.k, { tex = SPARKS, color = rgb(255, 250, 200), size = 0.05, rate = 18, life = 0.25, speed = 1.2, spread = 180 })
		A.light(at, rgb(255, 240, 150), 1.5, 2.5)
	end
end

VFX.Skyscraper = function(A) -- blinking beacons, city-light sparkles, little fireworks around the city
	A.ring("Skyscraper_Lights", 0.96, -0.95, 10, { tex = SPARK, color = grad(rgb(140, 230, 255), rgb(255, 220, 140)), size = 0.03, rate = 1.5, life = 1, speed = 0.1, rise = 0.15, spread = 30 })
	A.ring("Skyscraper_Disc", 0.85, -0.93, 4, { tex = SPARKS, color = RAINBOW, size = 0.05, rate = 1.5, life = 0.9, speed = 1.6, spread = 25, drag = 2.5, rise = -0.4 })
	if A.made.Skyscraper_Beacons then CollectionService:AddTag(A.made.Skyscraper_Beacons.part, "AuraBlink") end
	A.light("Skyscraper_Lights", rgb(140, 220, 255), 1, 4)
end

local function addAuraVFX(name, made, k)
	local fn = VFX[name]
	if not fn then return end
	local A = { k = k, made = made }
	function A.att(partName, q) -- q: point in aura space (before scaling)
		local info = made[partName]
		if not info then return nil end
		local a = Instance.new("Attachment")
		a.CFrame = info.rel:Inverse() * CFrame.new(q * k)
		a.Parent = info.part
		return a
	end
	function A.ring(partName, r, z, n, o)
		local per = table.clone(o)
		for i = 0, n - 1 do
			local ang = TAU * i / n
			local at = A.att(partName, B(r * math.cos(ang), r * math.sin(ang), z))
			if at then vfxEmitter(at, k, per) end
		end
	end
	function A.trail(partName, q, half, color, life)
		local a0 = A.att(partName, q + Vector3.new(0, half, 0))
		local a1 = A.att(partName, q - Vector3.new(0, half, 0))
		if not (a0 and a1) then return end
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a0, a1
		t.Color = color
		t.Transparency = NumberSequence.new({ kp(0, 0.15), kp(1, 1) })
		t.WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0) })
		t.Lifetime = life
		t.LightEmission = 1
		t.LightInfluence = 0
		t.FaceCamera = true
		t.MinLength = 0
		t.Parent = a0.Parent
	end
	function A.beam(a0, a1, color)
		if not (a0 and a1) then return end
		local bm = Instance.new("Beam")
		bm.Attachment0, bm.Attachment1 = a0, a1
		bm.Color = ColorSequence.new(color)
		bm.Transparency = NumberSequence.new({ kp(0, 0.2), kp(0.5, 0.05), kp(1, 0.2) })
		bm.Width0, bm.Width1 = 0.05 * k, 0.05 * k
		bm.CurveSize0, bm.CurveSize1 = 0.25 * k, -0.25 * k
		bm.Segments = 16
		bm.Texture = SPARK
		bm.TextureMode = Enum.TextureMode.Wrap
		bm.TextureLength = 0.5 * k
		bm.TextureSpeed = 2
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.FaceCamera = true
		bm.Parent = a0.Parent
	end
	function A.light(target, color, brightness, range)
		if type(target) == "string" then target = made[target] and made[target].part end
		if not target then return end
		local l = Instance.new("PointLight")
		-- soft glow only: bright lights right next to the body wash the avatar out white
		l.Color = color; l.Brightness = brightness * 0.4; l.Range = math.min(range * k * 0.6, 40); l.Shadows = false
		l.Parent = target
	end
	fn(A)
end

---------------------------------------------------------------- 3D auras (modelled in Blender)
-- ServerStorage.AuraMeshes holds one model per height ("GiantAura", "MegaAura", ...). Each model's pivot is the
-- character's waist and it was built for a character 2 studs tall, so it is scaled by (body height / 2).
-- Every piece spins around the body; AuraAnimator does the spinning on each client (tag "AuraSpin").
local MESH_SPIN = { -- radians per second; pieces not listed use their aura's speed
	Giant = 1.4, Mega = 0.6, Titan = 0.35, Behemoth = 0.5, Colossal = 1.1, Goliath = 0.55, Hercules = 0.9, Skyscraper = 0.25,
	Titan_Core = -0.6, Behemoth_Crystals = -0.35, Mega_Stars = -0.6, Hercules_Laurel = 0.2,
}
local function addMeshAura(m, P, h)
	if NO_AURA[h.Name] then return end
	-- Skyscraper's 3D aura (the little city round your feet) is switched off; the model is kept in AuraMeshes
	-- Hercules' too: the Divine Guardian aura replaces it
	-- Behemoth's too: the ARCANE : DARK aura replaces it
	if h.Name == "Skyscraper" or h.Name == "Hercules" or h.Name == "Behemoth" or Styled[h.Name] then return end
	local meshes = game:GetService("ServerStorage"):FindFirstChild("AuraMeshes")
	local tmpl = meshes and meshes:FindFirstChild(h.Name .. "Aura")
	if not tmpl then return end
	local k = P.bodyH / 2
	local origin = tmpl:GetPivot()
	local center = CFrame.new(0, P.floorY + P.bodyH / 2, 0) -- the middle of the body, relative to the root part
	local made = {}
	for _, src in ipairs(tmpl:GetChildren()) do
		if src:IsA("BasePart") then
			local part = src:Clone()
			local rel = origin:ToObjectSpace(src.CFrame)
			rel = CFrame.new(rel.Position * k) * rel.Rotation
			part.Size = src.Size * k
			part.Anchored = false
			part.CFrame = P.root.CFrame * center * rel
			local w = Instance.new("Weld"); w.Name = "AuraWeld"; w.Part0 = P.root; w.Part1 = part; w.C0 = center * rel; w.Parent = part
			part:SetAttribute("AuraCenter", center)
			part:SetAttribute("AuraRel", rel)
			part:SetAttribute("AuraSpin", MESH_SPIN[src.Name] or MESH_SPIN[h.Name] or 0.5)
			part:SetAttribute("AuraBob", 0.035 * k)
			CollectionService:AddTag(part, "AuraSpin")
			part.Parent = m
			made[src.Name] = { part = part, rel = rel }
		end
	end
	addAuraVFX(h.Name, made, k)
end

---------------------------------------------------------------- apply
function Auras.Clear(char)
	for _, old in ipairs(char:GetChildren()) do
		if old.Name == "HeightAura" then old:Destroy() end
	end
end

local build

-- char: the scaled character, h: height entry from Heights.List, worn: { slot = gearName } (crafted gear)
-- Right after ScaleTo the limbs haven't moved to their new spots yet, so we build a couple of frames later.
local tokens = setmetatable({}, { __mode = "k" })
function Auras.Apply(char, h, worn)
	Auras.Clear(char)
	tokens[char] = nil
	if not h or h.Name == "Average" then return end
	local token = {}
	tokens[char] = token
	task.spawn(function()
		RunService.Heartbeat:Wait(); RunService.Heartbeat:Wait()
		if tokens[char] ~= token or not char.Parent then return end -- a newer Apply happened meanwhile
		Auras.Clear(char)
		build(char, h, worn)
	end)
end

function build(char, h, worn)
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local head = char:FindFirstChild("Head")
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not root or not hum or not head or not torso then return end
	local s = 1
	pcall(function() s = char:GetScale() end)
	worn = worn or {}

	local m = Instance.new("Model"); m.Name = "HeightAura"
	m.Parent = char

	-- aura: an invisible cylinder around the body that particles drift off of
	local floorY = -(root.Size.Y / 2 + hum.HipHeight)
	local bodyH = (root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2) - floorY
	local field = newPart(m, V(bodyH, 2.6 * s, 2.6 * s), root.CFrame * C(0, floorY + bodyH / 2, 0) * UP, Color3.new(1, 1, 1), nil, CYL)
	field.Name = "AuraField"; field.Transparency = 1
	local fw = Instance.new("WeldConstraint"); fw.Part0 = root; fw.Part1 = field; fw.Parent = field
	-- the field part is rotated so its +X axis points up; particles emit along +X (NormalId.Right)
	local cfg = AURAS[h.Name]
	if NO_AURA[h.Name] then
		cfg = nil -- (no aura: only its armour / items below)
	elseif cfg and cfg.electric then
		local ok, err = pcall(electricAura, m, char, root, s)
		if not ok then warn("[HeightAuras] electric aura: " .. tostring(err)) end
		cfg = nil
	elseif Styled[h.Name] then
		local ok, err = pcall(Styled[h.Name], m, char, root, floorY, bodyH)
		if not ok then warn("[HeightAuras] styled aura " .. h.Name .. ": " .. tostring(err)) end
		cfg = nil
	elseif cfg and cfg.guardian then
		local ok, err = pcall(guardianAura, m, char, root, floorY, bodyH)
		if not ok then warn("[HeightAuras] guardian aura: " .. tostring(err)) end
		cfg = nil
	elseif cfg and cfg.arcane then
		local ok, err = pcall(ArcaneDark.Equip, char, m)
		if not ok then warn("[HeightAuras] arcane aura: " .. tostring(err)) end
		cfg = nil
	elseif cfg and cfg.aquatic then
		local ok, err = pcall(Aquatic.Equip, char, m)
		if not ok then warn("[HeightAuras] aquatic aura: " .. tostring(err)) end
		cfg = nil
	elseif cfg and cfg.zeus then
		local ok, err = pcall(ZeusAura.Equip, char, m)
		if not ok then warn("[HeightAuras] zeus aura: " .. tostring(err)) end
		cfg = nil
	elseif cfg and cfg.atomic then
		local ok, err = pcall(atomicAura, m, char, root, floorY, bodyH)
		if not ok then warn("[HeightAuras] atomic aura: " .. tostring(err)) end
		cfg = nil
	end
	-- heights with a 3D aura get a quieter particle field, so the two don't wash the avatar out together
	local meshes = game:GetService("ServerStorage"):FindFirstChild("AuraMeshes")
	local quiet = (meshes and meshes:FindFirstChild(h.Name .. "Aura")) and 0.35 or 1
	if cfg then
		for _, o in ipairs(cfg) do
			local e = emitter(field, s, o)
			e.EmissionDirection = Enum.NormalId.Right -- +X of the field = world up
			e.Rate *= quiet
		end
		if cfg.light then
			local l = Instance.new("PointLight"); l.Color = cfg.light[1]; l.Brightness = cfg.light[2] * quiet; l.Range = math.min(10 * s ^ 0.6, 60)
			l.Shadows = false; l.Parent = field
		end
		-- (the glowing swirl at the feet - cfg.ring - was removed: no aura under anyone's feet)
	end

	-- accessories
	local P = {
		root = root, hum = hum, head = head, torso = torso, floorY = floorY, bodyH = bodyH,
		rh = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"),
		lh = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm"),
		top = head.CFrame * C(0, head.Size.Y / 2, 0),
		face = head.CFrame * C(0, 0, -head.Size.Z / 2),
	}
	-- the shield goes on the forearm, not the hand
	P.lh = char:FindFirstChild("LeftLowerArm") or P.lh
	for _, item in ipairs(ITEMS[h.Name] or {}) do
		local needs = (item.slot == "Right" and P.rh) or (item.slot == "Left" and P.lh) or true
		if needs and not worn[item.slot] then
			local ok, err = pcall(item.build, m, P, s)
			if not ok then warn("[HeightAuras] " .. h.Name .. " " .. item.slot .. ": " .. tostring(err)) end
		end
	end
	-- the 3D aura model for this height (Giant and up)
	local ok, err = pcall(addMeshAura, m, P, h)
	if not ok then warn("[HeightAuras] 3D aura for " .. h.Name .. ": " .. tostring(err)) end
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.CollisionGroup = root.CollisionGroup end
	end
end

return Auras
