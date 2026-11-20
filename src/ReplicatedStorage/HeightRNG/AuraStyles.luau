-- Settings for the styled auras of Titan (red/pink energy), Towering (gold orbital ribbons), Huge (icy halo) and
-- Goliath (golden light pillars). Read by ServerScriptService.StyledAuras (builds them) and
-- StarterPlayerScripts.AuraFXClient (animates them). Change the numbers here to tune them; sizes scale with the
-- character's height. Textures: tools/make_aura_textures.py + tools/make_guardian_textures.py (uploaded to Roblox).
local rgb = Color3.fromRGB
return {
	Textures = {
		Ring = "rbxassetid://103759393892138", -- soft glowing ring
		Sword = "rbxassetid://116784336655118", -- diagonal sword emblem
		Flare = "rbxassetid://132820425353396", -- 4-point star with a long horizontal streak
		Triangle = "rbxassetid://135428795225780", -- soft triangle
		Pillar = "rbxassetid://121287962194043", -- vertical streak of light
		Glow = "rbxassetid://90266861016927", -- soft round glow
		Rays = "rbxassetid://118257851001013", -- soft radial rays
		Star = "rbxassetid://115735557003819", -- small 4-point sparkle
		Smoke = "rbxasset://textures/particles/smoke_main.dds",
		Fire = "rbxasset://textures/particles/fire_main.dds",
		Sparks = "rbxasset://textures/particles/fire_sparks_main.dds",
	},

	Titan = { -- powerful red / pink energy
		White = rgb(255, 238, 243), Pink = rgb(255, 105, 145), Red = rgb(255, 38, 63), Crimson = rgb(201, 0, 37),
		Size = 1, Brightness = 1, ParticleRate = 1, Speed = 1,
	},
	Towering = { -- delicate gold orbital ribbons
		Gold = rgb(182, 166, 75), Highlight = rgb(216, 203, 118), Haze = rgb(205, 210, 120),
		Transparency = 0.5, -- how see-through the ribbons are (0 = solid)
		OrbitSize = 1, RotationSpeed = 1, ParticleRate = 1,
	},
	Huge = { -- soft icy halo
		Core = rgb(240, 252, 255), Ice = rgb(197, 239, 255), Haze = rgb(120, 175, 203), Sparkle = rgb(229, 248, 255),
		Size = 1, Brightness = 1, Transparency = 0, ParticleRate = 1,
	},
	Goliath = { -- golden light pillars
		Core = rgb(255, 251, 213), Yellow = rgb(255, 232, 120), Gold = rgb(255, 200, 61), Amber = rgb(233, 154, 32),
		PillarCount = 7, PillarHeight = 1, Spacing = 1, Brightness = 1, ParticleRate = 1,
	},
}
