-- MAIN MENU SETTINGS: every editable setting for the main menu is in this file.
-- Used by StarterGui.MainMenu.MainMenuClient (the menu) and ServerScriptService.MainMenuShowcaseServer
-- (builds the aura display figures shown in the backgrounds).
local Config = {}

Config.SkipInStudio = false -- true: no menu when you press Play in Studio (it still shows in the real game)

---------------------------------------------------------------- text
Config.Title = "Roll for a Height"
Config.PlayText = "Play"
Config.ChangelogsText = "Changelogs"

---------------------------------------------------------------- timing (seconds)
Config.SceneDuration = 7      -- how long each background stays on screen (fade time not included)
Config.SceneFadeOut = 0.8     -- background fades completely to black...
Config.SceneFadeIn = 0.8      -- ...the scene switches while black, then fades back in
Config.PlayFadeOut = 0.7      -- Play: the whole screen fades to black...
Config.PlayFadeIn = 0.9       -- ...then fades into gameplay
Config.CameraDrift = 7        -- degrees the camera slowly circles during each 3D scene (0 = still)

---------------------------------------------------------------- colours
Config.Accent = Color3.fromRGB(70, 255, 120)     -- Play button green
Config.AccentDim = Color3.fromRGB(35, 150, 70)

---------------------------------------------------------------- backgrounds
-- Shown in this order, then round again. Each scene is ONE of:
--
--  * a 3D showcase: a display figure wearing a real height aura, standing on the island, filmed by the camera
--      { Height = "Titan",          -- a height from ReplicatedStorage.HeightRNG.Heights (its aura is used)
--        Spot = Vector3.new(x, y, z), -- where the figure stands (dropped onto the ground below this point)
--        Facing = 200,              -- which way the figure faces (degrees round the vertical; 0 = -Z)
--        Size = 3,                  -- figure scale (1 = normal 5'9" player)
--        CameraYaw = 25, CameraPitch = 8, CameraDistance = 1.6, -- angle round the figure, above it, and distance (x its height)
--        Tint = Color3, Saturation = -0.2, Contrast = 0.15, Brightness = 0 } -- the colour grade for this shot
--
--  * an image: your own artwork, full screen
--      { Image = "rbxassetid://123456789" }   -- upload the picture (Creator Hub > Decals/Images) and paste its id here
--
Config.Scenes = {
	{ Height = "Hercules", Spot = Vector3.new(14, 110, 160), Facing = 170, Size = 3,
	  CameraYaw = 45, CameraPitch = 6, CameraDistance = 1.5,
	  Tint = Color3.fromRGB(205, 210, 220), Saturation = -0.85, Contrast = 0.25, Brightness = -0.02 }, -- (grey, like the 1st reference)
	{ Height = "Atomic", Spot = Vector3.new(60, 110, 70), Facing = 215, Size = 3,
	  CameraYaw = 35, CameraPitch = 10, CameraDistance = 1.7,
	  Tint = Color3.fromRGB(185, 205, 255), Saturation = 0.1, Contrast = 0.25, Brightness = -0.05 }, -- (cool blue: the atom's rings)
	{ Height = "Goliath", Spot = Vector3.new(180, 160, 20), Facing = 250, Size = 3,
	  CameraYaw = 30, CameraPitch = 4, CameraDistance = 1.6,
	  Tint = Color3.fromRGB(255, 215, 170), Saturation = 0.1, Contrast = 0.2, Brightness = -0.02 },
	{ Height = "Skyscraper", Spot = Vector3.new(-40, 110, 170), Facing = 245, Size = 3,
	  CameraYaw = 25, CameraPitch = 8, CameraDistance = 2.0,
	  Tint = Color3.fromRGB(170, 220, 255), Saturation = 0, Contrast = 0.2, Brightness = -0.02 },
	{ Height = "Colossal", Spot = Vector3.new(-14, 110, -45), Facing = 0, Size = 3,
	  CameraYaw = 22, CameraPitch = 6, CameraDistance = 1.55,
	  Tint = Color3.fromRGB(255, 180, 200), Saturation = 0.05, Contrast = 0.2, Brightness = -0.03 },
	-- { Image = "rbxassetid://0" }, -- PLACEHOLDER: put your own artwork's image id here (and remove the "--")
}

---------------------------------------------------------------- changelogs (newest first)
Config.Changelogs = {
	{ Version = "Fishing Update", Lines = {
		"Fish with Qan at the edge of the island or in the new lagoon.",
		"New items: Lucky Potion (x2 luck) and 2x Roll Potion.",
		"Coins, and Qan's quest: catch 10 fish for 100 coins.",
		"Luck Backpack now gives x1.25 luck.",
	} },
	{ Version = "Workshop Update", Lines = {
		"Max's Workshop: craft gear from your heights.",
		"Height Storage: keep, lock and equip your heights.",
	} },
}

return Config
