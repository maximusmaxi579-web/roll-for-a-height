-- Settings for the Zeus aura (the Zeus height, 1 in 1,000,000): thin jagged golden lightning arcing off the
-- shoulders and waist, a bright glow at the feet with sparks and little ground bolts, a thin golden ring that
-- spreads on a slower beat, and every few seconds a surge of electricity from the feet to the shoulders.
-- Read by ServerScriptService.ZeusAura (core + warm light), StarterPlayerScripts.ZeusClient (everything you see,
-- drawn on every player's screen) and ReplicatedStorage.HeightRNG.Heights (the "Zeus" title above the head).
-- Sizes and distances are fractions of the character's height, so the aura fits any height.
return {
	Colors = {
		Core = Color3.fromRGB(255, 252, 236), -- white-hot lightning cores
		Gold = Color3.fromRGB(255, 196, 50), -- warm gold
		Amber = Color3.fromRGB(230, 135, 30), -- soft amber edges
		Ground = Color3.fromRGB(255, 205, 90), -- the glow at the feet
		Ring = Color3.fromRGB(255, 214, 110), -- the expanding ring
		Light = Color3.fromRGB(255, 200, 90), -- the PointLight on the character
	},

	ViewDistance = 220, -- studs; auras further from your camera than this aren't drawn
	GlowStrength = 1, -- brightness of every glow (1 = default)
	ParticleDensity = 1, -- sparks (1 = default)
	MobileParticleScale = 0.5, -- phones and tablets draw this share of the particles
	ChestHeight = 0.6, -- where the aura's core sits (0 = feet, 1 = top of the head)

	Lightning = {
		Enabled = true,
		Slots = 5, MobileSlots = 3, -- bolts that can be on screen at once
		GapMin = 0.15, GapMax = 0.5, -- seconds between bolts (the frequency): short gaps so each bolt reads
		BurstChance = 0.3, -- chance a strike fires two bolts at once
		Life = 0.16, -- seconds a bolt stays
		Segments = 7, -- kinks per bolt
		Jag = 0.05, -- how jagged
		BranchChance = 0.7, -- chance a bolt forks
		Bands = { 0.8, 0.5 }, -- heights the arcs come off (shoulders, waist)
		InnerRadius = 0.17, -- where a bolt starts (close to the body)
		OuterRadius = 0.5, -- how far it reaches out
		CoreWidth = 0.012, GlowWidth = 0.05,
		Brightness = 3,
	},

	Ground = {
		Enabled = true,
		GlowDiameter = 0.75,
		GlowBrightness = 1.4,
		SparkRate = 10, -- sparks per second scattering across the ground
		BoltsPerSecond = 1.2, -- little branching bolts crawling across the ground
	},

	Ring = {
		Enabled = true,
		Interval = 2.6, -- the slower beat
		Duration = 1.6,
		Diameter = 1.7,
		Thickness = 3,
	},

	Surge = {
		Enabled = true,
		Interval = 6, -- seconds between surges
		RiseTime = 0.35, -- the climb from the feet to the shoulders
		HoldTime = 0.25,
		Bolts = 3,
		LightBoost = 2.5, -- extra light at the peak (it settles back after)
	},

	-- the title above the head (HeightRNGServer's height tag) and Zeus's name in the HUD
	Title = {
		Text = nil, -- nil = the height's name ("Zeus")
		Font = "Merriweather", FontWeight = "Bold", FontStyle = "Italic", -- bold, slightly italic, mythic serif
		Top = Color3.fromRGB(255, 248, 225), -- pale ivory
		Middle = Color3.fromRGB(255, 196, 50), -- rich gold
		Bottom = Color3.fromRGB(215, 120, 20), -- warm amber
		Edge = Color3.fromRGB(255, 232, 160), EdgeThickness = 1,
		Outline = Color3.fromRGB(70, 38, 8), -- dark bronze, keeps it readable over lightning
		OutlineThickness = 3.4,
		Glow = Color3.fromRGB(255, 200, 70),
		GlowThickness = 6, GlowTransparency = 0.74, -- gentle gold glow behind the letters
		WidthPx = 200, NameHeightPx = 46,
		ShowSize = true, -- the "79 ft 0 in" line under the name
		ShowOdds = false,
		OddsText = nil,
		Shine = true, ShineColor = Color3.fromRGB(255, 252, 236), ShineInterval = 4.5, ShineDuration = 0.8,
	},
}
