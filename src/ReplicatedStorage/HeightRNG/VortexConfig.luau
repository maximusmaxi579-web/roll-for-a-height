-- Settings for the VORTEX aura (the Vortex height, 1 in 5,000,000): an ancient prison breaking open. Four colossal
-- ruined pillars rise above the skyline round the player, heavy chains sag between them and down towards a dark
-- blue whirlpool on the ground, iron lanterns sway on the chains, and every few seconds a pulse tightens the
-- whirlpool, runs along the low chains and climbs each pillar in turn.
-- Read by ServerScriptService.VortexAura (core + light), StarterPlayerScripts.VortexClient (everything you see,
-- drawn on every player's screen) and ReplicatedStorage.HeightRNG.Heights (the "VORTEX" title above the head).
-- Sizes near the player are fractions of the character's height; the pillars are in studs.
return {
	Colors = {
		Stone = Color3.fromRGB(46, 50, 62), -- dark slate
		StoneDark = Color3.fromRGB(24, 27, 36), -- grooves and stone breaks
		CrackGlow = Color3.fromRGB(90, 175, 255), -- cracks lit from within, the line of light up each pillar
		Pulse = Color3.fromRGB(190, 235, 255), -- the travelling pulse
		Iron = Color3.fromRGB(30, 32, 40), -- chains and lantern frames
		Steel = Color3.fromRGB(150, 168, 190), -- the cold steel edge on chain links
		Frost = Color3.fromRGB(190, 220, 245), -- frosted lantern glass
		LanternCore = Color3.fromRGB(215, 240, 255), -- blue-white lantern cores
		LanternLight = Color3.fromRGB(120, 185, 255),
		Navy = Color3.fromRGB(10, 22, 62), -- the whirlpool's soft outer ring
		Cobalt = Color3.fromRGB(28, 82, 220), -- broad currents
		Cyan = Color3.fromRGB(110, 225, 255), -- thin streaks
		Ice = Color3.fromRGB(235, 248, 255), -- the small core
		Mist = Color3.fromRGB(80, 115, 185),
		Light = Color3.fromRGB(110, 170, 255), -- the PointLight on the character
	},

	-- Blender meshes and textures (Blender/Vortex/VortexAura.blend). Until they are uploaded and inserted, the
	-- aura uses Studio parts and built-in effects instead, so it works either way.
	Assets = {
		Meshes = "VortexMeshes", -- a Folder in ReplicatedStorage holding Pillar_A..D_Stone / _Cracks, Lantern_Frame, Lantern_Glass
		ChainTexture = nil, -- "rbxassetid://..." (VortexChain.png): chain links on the Beams
		CurrentsTexture = nil, -- "rbxassetid://..." (VortexCurrents.png): the whirlpool's broad currents
		StreaksTexture = nil, -- "rbxassetid://..." (VortexStreaks.png): the whirlpool's thin streaks
	},

	-- the skyline rule (off): when Enabled, every pillar's top clears the tallest building in the map
	Skyline = {
		Enabled = false,
		Top = 1007, -- world height (Y) of the tallest building in the map (measured: the tallest part is about 1,007)
		Margin = 100, -- studs the shortest pillar clears it by
	},

	Pillars = {
		Rise = 1.1, -- the shortest pillar's height, in body heights (about 80 studs on an 85 ft Vortex)
		MaxRise = 2000, -- Roblox parts can't be taller than 2,048 studs
		Stagger = { 1.0, 1.14, 1.07, 1.22 }, -- each pillar's rise, times the shortest one
		Distance = 0.9, -- base distance from the player, in body heights (close round the player)
		Width = 0.075, -- shaft thickness, as a fraction of its rise
		Tilt = 4, -- degrees each leans outward
		Follow = 6, -- how smoothly the whole formation follows the player (higher = tighter)
		MistRate = 1.5, -- mist puffs per second round each capital
		GlowWidth = 0.006, -- the line of light, as a fraction of the rise
	},

	Chains = {
		Thickness = 0.035, -- in body heights
		LinkLength = 0.07, -- one chain link on the texture, in body heights
		LowHeight = 0.9, -- the chains between the pillars near the ground, in body heights
		HighHeight = 0.75, -- the chains high up between the pillars, as a fraction of the rise
		Sag = 0.18, -- how far they hang down, as a fraction of their length
		ToWhirlpool = true, -- a low chain from each pillar down to the edge of the whirlpool
		Sway = 0.03, -- gentle movement
	},

	Lanterns = {
		Size = 0.09, -- in body heights
		Low = 2, -- lanterns low enough to see from the normal camera
		Brightness = 2.2,
		LightRange = 0.5, -- in body heights
		Sway = 6, -- degrees
		Flare = 1.6, -- extra brightness when the pulse reaches them
	},

	Whirlpool = {
		Diameter = 1.1, -- in body heights
		Spin = 0.35, -- radians per second (inward flow)
		Brightness = 1.6,
		MaxGroundGap = 1.2, -- body heights: hide the whirlpool if no ground is this close below the feet
		Flecks = 6, -- stone flecks and sparks drifting in, per second
	},

	Pulse = {
		Interval = 6, -- seconds between pulses
		Tighten = 0.12, -- how much the spiral tightens
		ChainTime = 0.9, -- seconds to run along the low chains
		ClimbTime = 2.2, -- seconds to climb a pillar
		Stagger = 0.35, -- seconds between one tower and the next
	},

	Arrival = { Time = 2 }, -- seconds: mist gathers, lanterns light one by one, the pillars rise out of a blue glow

	-- detail levels by distance from your camera (studs)
	Detail = {
		Near = 400, -- full detail
		Mid = 1200, -- simplified chains, fewer particles
		Far = 3000, -- just the four towers and the broad pulses
		MaxFull = 2, -- auras drawn in full detail at once (the nearest ones)
	},
	ParticleBudget = 1, -- mist, flecks and sparks (1 = default)
	MobileParticleScale = 0.5,

	-- the title above the head (HeightRNGServer's height tag) and Vortex's name in the HUD
	Title = {
		Text = "VORTEX",
		Font = "RomanAntique", FontWeight = "Bold", FontStyle = "Normal", -- wide uppercase serif, carved stone
		Top = Color3.fromRGB(226, 233, 242), -- frosted silver
		Middle = Color3.fromRGB(176, 214, 245), -- pale ice blue
		Bottom = Color3.fromRGB(78, 118, 165), -- steel blue
		Edge = Color3.fromRGB(235, 245, 255), EdgeThickness = 1,
		Outline = Color3.fromRGB(10, 18, 45), OutlineThickness = 3.5, -- dark navy, readable over a bright pulse
		Glow = Color3.fromRGB(90, 220, 255), GlowThickness = 5, GlowTransparency = 0.78, -- soft cyan, close to the letters
		WidthPx = 230, NameHeightPx = 42, -- size on screen
		ShowSize = false, -- show only the aura name
		ShowOdds = false,
		OddsText = nil,
		Shine = true, ShineColor = Color3.fromRGB(245, 250, 255), ShineInterval = 5.5, ShineDuration = 0.9, -- a silver glint
		Lift = 0, -- extra studs above the usual overhead spot (it stays at normal overhead height, not up the pillars)
		ViewDistance = nil, -- studs; nil = the height tag's usual distance
	},
}
