-- Settings for Lanky's "Aquatic" aura: a tall spinning water vortex beside the character, a glowing shallow pool
-- under the feet with spreading ripples, a cyan starburst in front of the chest and a thin stream of water
-- orbiting the torso. Every few seconds a pulse ripples through the pool and lights the vortex from bottom to top.
-- Read by ServerScriptService.AquaticAura (core + soft light), StarterPlayerScripts.AquaticClient (everything you
-- see, drawn on every player's screen) and ReplicatedStorage.HeightRNG.Heights (the "Lanky" title above the head).
-- Sizes and distances are fractions of the character's height, so the aura fits any height.
return {
	Colors = {
		Deep = Color3.fromRGB(8, 34, 110), -- dark blue gaps inside the vortex
		Water = Color3.fromRGB(35, 135, 255), -- translucent water ribbons
		Edge = Color3.fromRGB(110, 235, 255), -- bright cyan ribbon edges, ripples, droplets
		Foam = Color3.fromRGB(225, 250, 255), -- white-cyan highlights, the starburst core
		Pool = Color3.fromRGB(45, 160, 255), -- the pool's glow
		Light = Color3.fromRGB(80, 170, 255), -- the soft PointLight on the character
	},

	ViewDistance = 200, -- studs; auras further from your camera than this aren't drawn
	ParticleDensity = 1, -- droplets and streaks (1 = default)
	MobileParticleScale = 0.5, -- phones and tablets draw this share of the particles
	ChestHeight = 0.62, -- where the aura's core sits (0 = feet, 1 = top of the head)

	Vortex = {
		Enabled = true,
		Height = 1.3, -- how tall
		TipRadius = 0.03, -- the narrow tip at the ground
		MouthRadius = 0.36, -- the wide mouth at the top
		Sides = { 1, -1 }, -- one tornado on each side (1 = the character's right, -1 = left); remove one for a single tornado
		Offset = 0.85, -- how far to the side of the body centre
		Back = 0.12, -- how far behind the body
		Follow = 10, -- how tightly it follows while running (higher = tighter)
		Strands = 5, MobileStrands = 3, -- water ribbons in the spiral
		Segments = 14, MobileSegments = 9, -- pieces per ribbon (smoother spiral)
		SpinSpeed = 3, -- radians per second
		Twist = 1.6, -- turns each ribbon makes from tip to mouth
		RibbonWidth = 0.075,
		RibbonTransparency = 0.5,
		Brightness = 1.4,
		MouthRipple = 0.07, -- how much the mouth's rim ripples
		DropletRate = 5, -- droplets per second peeling off the mouth
	},

	Pool = {
		Enabled = false, -- (no aura on the ground under anyone's feet)
		Diameter = 1.0,
		Brightness = 1.5,
		RippleTime = 2.4, -- seconds for one of the two soft ripples to spread and fade
		StreakRate = 4, -- fine blue streaks per second rising round the edge
	},

	Starburst = {
		Enabled = false, -- (switched off: no starburst on the chest)
		Size = 0.2,
		Height = 0.66, -- chest height
		Forward = 0.16, -- how far in front of the chest
		Brightness = 2.5,
		TwinkleSpeed = 2.5,
	},

	Stream = {
		Enabled = true,
		Radius = 0.3, -- orbit round the torso
		Height = 0.6,
		Tilt = 25, -- degrees
		Speed = 2.6, -- radians per second
		TrailLife = 0.35, -- seconds the blue trail lasts
	},

	Pulse = {
		Interval = 3.5, -- seconds between pulses
		RiseTime = 0.9, -- how long the glow takes to climb the vortex
		Boost = 1.6, -- how much brighter it gets
	},

	-- the title above the head (HeightRNGServer's height tag) and Lanky's name in the HUD
	Title = {
		Text = "Lanky", -- nil = the height's name
		Font = "Nunito", FontWeight = "Heavy", FontStyle = "Normal", -- bold, slightly condensed, rounded
		Top = Color3.fromRGB(205, 248, 255), -- light cyan
		Middle = Color3.fromRGB(55, 175, 255), -- vivid sky blue
		Bottom = Color3.fromRGB(16, 76, 190), -- deep ocean blue
		Edge = nil, -- (no inner edge line)
		Outline = Color3.fromRGB(6, 18, 52), -- crisp dark navy
		OutlineThickness = 3,
		Glow = Color3.fromRGB(70, 190, 255),
		GlowThickness = 4, GlowTransparency = 0.84, -- soft, so it stays readable on phones
		WidthPx = 190, NameHeightPx = 38,
		ShowSize = true, -- the "7 ft 2 in" line under the name
		ShowOdds = false, -- a smaller white odds label above the name
		OddsText = nil, -- nil = the real odds ("1 in 6"); or e.g. "1 in 40,000"
		Shine = false,
	},
}
