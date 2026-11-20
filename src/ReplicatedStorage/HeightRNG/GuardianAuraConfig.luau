-- Settings for Hercules' Divine Guardian aura: a glowing white-gold shield in front of the chest, a halo of
-- slowly turning golden runes behind the body, a rune circle at the feet, light rays, curved wisps of light
-- and drifting sparkles. Read by ServerScriptService.HeightAuras (particles + light, seen by everyone) and by
-- StarterPlayerScripts.GuardianAuraClient (shield, halo, wisps and rays, drawn on every player's screen).
-- Change the numbers here to tune the look; everything scales with the character's height.
return {
	-- textures (drawn by tools/make_guardian_textures.py and uploaded to Roblox)
	Textures = {
		Shield = "rbxassetid://132751277654375",
		Runes = "rbxassetid://85014418724993",
		Rays = "rbxassetid://118257851001013",
		Glow = "rbxassetid://90266861016927",
		Wisp = "rbxassetid://100931043605374",
		Star = "rbxassetid://115735557003819",
	},
	-- used for the particles if a texture above can't load (Roblox's built-in sparkle)
	FallbackParticle = "rbxasset://textures/particles/sparkles_main.dds",

	Colors = {
		White = Color3.fromRGB(255, 252, 238), -- the shield's core and brightest highlights
		Pale = Color3.fromRGB(255, 236, 170), -- pale yellow
		Gold = Color3.fromRGB(232, 196, 105), -- muted gold
		Light = Color3.fromRGB(255, 220, 140), -- the PointLight on the character
	},

	Size = 1, -- overall size of the halo / shield / floor circle (1 = default)
	Brightness = 1, -- glow strength of everything (1 = default)
	ParticleDensity = 1, -- how many sparkles and wisps (1 = default; lower for busy servers)
	AnimationSpeed = 1, -- how fast the runes turn, the shield pulses and the wisps fly (1 = default)

	-- proportions, as fractions of the character's height
	HaloDiameter = 1.3, -- rune halo behind the body (extends above the head and past both sides)
	HaloLift = 0.1, -- halo centre above the chest
	HaloBehind = 0.16, -- how far behind the body the halo sits
	ShieldSize = 0.62, -- the shield picture (includes its glow margin)
	ShieldForward = 0.13, -- how far in front of the chest the shield floats
	FloorDiameter = 1.15, -- rune circle on the ground
	ChestHeight = 0.58, -- where the chest is (0 = feet, 1 = top of the head)

	MaxDrawDistance = 350, -- studs; auras further from your camera than this aren't drawn
}
