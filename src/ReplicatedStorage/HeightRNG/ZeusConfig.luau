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
		Enabled = false, -- (no aura on the ground under anyone's feet)
		GlowDiameter = 0.75,
		GlowBrightness = 1.4,
		SparkRate = 10, -- sparks per second scattering across the ground
		BoltsPerSecond = 1.2, -- little branching bolts crawling across the ground
	},

	Ring = {
		Enabled = false, -- (no aura on the ground under anyone's feet)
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

	-- The signature floating pose, drawn on every screen while Zeus stands still: he hovers, leans back a little,
	-- lifts his right knee, raises his right hand beside his head to summon the bolt and holds his left arm out for
	-- balance. When he walks, runs or jumps it blends straight back into the normal animations.
	-- Angles are in degrees; Hover and HoverBob are fractions of his height.
	Pose = {
		Enabled = false, -- (turned off: he stands and moves normally)
		AnimationId = nil, -- an uploaded idle animation ("rbxassetid://...") to play instead of this code pose
		StillDelay = 0.5, -- seconds standing still before he lifts off
		BlendIn = 0.9, -- seconds to rise into the pose (on equip: lifting his hand to summon the bolt)
		BlendOut = 0.25, -- seconds back to the normal animations when he moves or jumps
		Hover = 0.06, -- how high he floats
		HoverBob = 0.012, -- the slow up-and-down of the hover
		Speed = 0.3, -- hover cycles per second
		Sway = 3, -- the small movements in the shoulders and legs
		TorsoBack = 10, -- leaning back
		RightArmRaise = 150, RightArmForward = 10, RightElbowBend = 50, RightPalmOut = 70, -- the summoning hand
		LeftArmOut = 30, LeftArmForward = 12, LeftElbowBend = 15, -- the balancing arm
		KneeLift = 75, LiftedShinBend = 85, -- the lifted right leg
		HangingLegForward = 10, HangingLegBend = 28, -- the left leg hanging lower
	},

	-- the large faceted golden bolt floating just outside his raised hand (ReplicatedStorage.ZeusBolt, from
	-- Blender\Zeus\ZeusBolt.blend). It follows the hand everywhere, even while running. Sizes are fractions of his height.
	Bolt = {
		Enabled = true,
		Model = "ZeusBolt", -- the model in ReplicatedStorage; if it's missing, a block-built stand-in is used
		Mount = "Back", -- "Back": worn diagonally across his back, flush against it; "Hand": floating by the raised hand
		BackAngle = 30, -- how far it leans across his back, in degrees
		BackOffset = Vector3.new(0, 0.02, 0), -- from the middle of his back: sideways, up (fractions of his height)
		Length = 0.42, -- tip to tip
		Angle = 25, -- extra lean in degrees (the upper tip leans in, above his shoulder)
		HandOffset = Vector3.new(0.12, -0.08, -0.04), -- from his right hand: out to the side, up, forward
		Bob = 0.01, BobSpeed = 0.45, -- the gentle bob (cycles per second)
		RevealDelay = 0.75, -- seconds into the summon when the bolt appears (with the strongest ground pulse)
		RevealFade = 0.18, -- seconds for the solid bolt to appear
		Flash = 6, -- the glow when it appears (it settles in about a second)
		LightBrightness = 1.2, LightRange = 0.3,
		ArcsPerSecond = 6, -- short arcs crawling along its edges (half on phones)
		SparkEvery = { 2.5, 5 }, -- seconds between small sparks from the lower tip to the ground
		Colors = { -- used by the stand-in (the model keeps its own colours)
			Amber = Color3.fromRGB(150, 62, 8), Gold = Color3.fromRGB(255, 176, 18), Ridge = Color3.fromRGB(255, 246, 205),
		},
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
