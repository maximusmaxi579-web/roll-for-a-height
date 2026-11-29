-- Settings for the ARCANE : DARK aura (Behemoth's aura): an arcane seal behind the body, dark crystals orbiting
-- the player, purple mist and energy ribbons at the feet, a pulse every few seconds, and Behemoth's name lettering.
-- Read by ServerScriptService.ArcaneDarkAura (mist, sparks and light, seen by everyone),
-- StarterPlayerScripts.ArcaneDarkClient (seal, crystals, ribbons and pulse, drawn on every player's screen) and
-- ReplicatedStorage.HeightRNG.Heights (Title: Behemoth's name above the head and in the HUD).
-- Sizes and distances are fractions of the character's height, so the aura fits any height.
return {
	Colors = {
		Void = Color3.fromRGB(10, 4, 24), -- the dark centre of the seal
		Face = Color3.fromRGB(22, 12, 48), -- near-black indigo crystal faces
		Violet = Color3.fromRGB(140, 60, 255), -- electric violet lines
		Edge = Color3.fromRGB(190, 120, 255), -- bright crystal edges and the seal's outer ring
		Rune = Color3.fromRGB(185, 125, 255), -- rune symbols
		Glint = Color3.fromRGB(235, 215, 255), -- lavender glints and the pulse flash
		Mist = Color3.fromRGB(120, 55, 220), -- purple mist at the feet
		Light = Color3.fromRGB(150, 80, 255), -- the soft PointLight on the character
	},

	ViewDistance = 250, -- studs; auras further from your camera than this aren't drawn
	ParticleDensity = 1, -- mist, sparks and glints (1 = default)
	MobileParticleScale = 0.5, -- phones and tablets draw this share of the particles
	ChestHeight = 0.6, -- where the aura's core sits (0 = feet, 1 = top of the head)

	Seal = {
		Enabled = true,
		Diameter = 1.0, -- the seal's width; its top stays at head height so it never crowds the title
		Center = 0.52, -- height of the seal's centre
		Behind = 0.35, -- how far behind the body (always the far side from your camera)
		Brightness = 1.6,
		OuterSpeed = 8, -- degrees per second the outer ring turns
		RuneSpeed = -4, -- degrees per second the rune band turns (negative = the other way)
		InnerPulseRate = 0.6, -- inner ring breaths per second
		InnerPulseAmount = 0.035, -- how much the inner ring grows and shrinks
		PulseBoost = 0.9, -- extra brightness when the ground pulse passes through the seal
		CenterDarkness = 0.55, -- transparency of the dark centre disc (1 = no dark centre)
		RuneCount = 12,
		RuneSeed = 1313, -- change for a different set of rune symbols
	},

	Crystals = {
		Enabled = true,
		Count = 5, -- orbiting crystals on computers and consoles
		MobileCount = 3, -- on phones and tablets
		Size = 1, -- crystal size (1 = default)
		OrbitRadius = 0.42,
		OrbitSpeed = 0.55, -- radians per second
		MinHeight = 0.22, -- lowest orbit (the crystals stay below the face)
		MaxHeight = 0.62, -- highest orbit
		EdgeThickness = 0.03, -- glowing edge lines, as a fraction of a crystal's size
		GlintRate = 0.5, -- lavender glints per second per crystal
		BigShard = true, -- one larger shard hovering off to one side
		BigShardSide = 1, -- 1 = the character's right, -1 = left
		BigShardDistance = 0.6,
		BigShardHeight = 0.55,
	},

	Ground = {
		Enabled = false, -- (no aura on the ground under anyone's feet)
		MistRate = 6, -- mist puffs per second
		SparkRate = 3, -- sparks drifting up per second
		RibbonCount = 3, -- thin energy ribbons spiralling up from the feet
		RibbonRadius = 0.32,
		RibbonRise = 0.35, -- how high the ribbons climb
		RibbonSpeed = 0.35, -- ribbon cycles per second
	},

	Pulse = {
		Interval = 4, -- seconds between pulses (ground -> seal -> crystals)
		Duration = 1.1, -- how long one pulse takes to travel out
		RingDiameter = 1.4, -- how wide the ground ring spreads
	},

	-- Behemoth's name: the title above the head (HeightRNGServer's height tag) and its name in the HUD.
	-- (The separate "ARCANE : DARK" title was removed; its lettering is Behemoth's name now.)
	Title = {
		Text = nil, -- nil = the height's name
		Font = "AccanthisADFStd", FontWeight = "Bold", FontStyle = "Normal", -- engraved serif with wide capitals
		Top = Color3.fromRGB(236, 222, 255), -- pale lavender
		Middle = Color3.fromRGB(160, 80, 255), -- rich violet
		Bottom = Color3.fromRGB(72, 14, 98), -- deep plum
		Edge = Color3.fromRGB(214, 180, 255), EdgeThickness = 1.2, -- crisp lilac edge
		Outline = Color3.fromRGB(30, 6, 46), OutlineThickness = 3.5, -- dark purple outline
		Glow = Color3.fromRGB(160, 80, 255), GlowThickness = 6, GlowTransparency = 0.72, -- soft violet glow
		WidthPx = 230, NameHeightPx = 40,
		ShowSize = true, -- the "22 ft 4 in" line under the name
		ShowOdds = false,
		OddsText = nil,
		Shine = true, ShineColor = Color3.fromRGB(236, 222, 255), ShineInterval = 5, ShineDuration = 0.9,
	},
}
