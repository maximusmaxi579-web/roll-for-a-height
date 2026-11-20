-- GOLIATH - "The Giant's Shadow" (about 14 s). ModuleScript under RollClient: it plays when the server-verified roll
-- comes back as Goliath, on that player's screen only (the camera, subtitle and fades are all local, so one player's
-- cutscene or Skip never touches anyone else's). RollClient passes its helpers in X.
--   0-3    THE SHADOW   low camera behind you at the arena entrance; Goliath's shadow stretches past you, the arena goes
--                       quiet, one heavy footstep kicks up a thin ring of dust
--   3-7    THE REVEAL   one slow, continuous rise from his bronze sandals, past the engraved shin guards, across the rim of
--                       his round shield, up the rows of bronze scales, landing on his eyes as he looks down at you;
--                       his spear stands upright at the edge of the frame
--   7-11   THE DIFFERENCE  a wide, low shot with both of you in frame, sandals to helmet; he lowers his shield just enough
--                       to show his face: "You came all this way. Look up."
--   11-14  hold a beat, fade to black, the normal camera and your controls come back, fade in on the game
-- SKIP (the button - mouse or touch - or B / X on a controller) ends it at any time; dying or respawning ends it too.
-- Everything is put back either way.
-- Reduced motion (Settings > Reduced motion, or CONFIG.ReducedMotion): the long rise becomes two steady shots with a
-- fade between, and there's no screen shake.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local SoundService = game:GetService("SoundService")

---------------------------------------------------------------- SETTINGS (edit these)
local CONFIG = {
	PlayEveryTime = true,      -- false: only the first Goliath roll in a session gets the full scene (later ones skip it)
	ReducedMotion = false,     -- true: always use the steady version (players can also turn it on in Settings)
	Times = { Shadow = 3, Reveal = 4, Wide = 4, Hold = 1.8, FadeOut = 0.6, FadeIn = 0.7 }, -- seconds, per part
	-- Goliath's lines in the wide shot, in order: { text, seconds on screen, voice clip (optional, e.g. "rbxassetid://123") }
	-- (the wide shot lasts as long as the lines need)
	Lines = {
		{ "So. Another one climbs into my shadow.", 2.8 },
		{ "You came all this way. Look up.", 2.6 },
		{ "Every roll brought you closer. Every roll brought you here.", 3.4 },
		{ "Stand tall, little one. Today you become a giant.", 3.2 },
	},
	-- the Goliath rig (your model: bronze scale armour, round shield, spear, beard) in ReplicatedStorage.CutsceneModels
	ModelName = "GoliathBoss",
	SizeVsPlayer = nil,        -- how many times taller than you he is (nil = the Goliath height's real scale, x6.09)
	-- sounds (placeholders from the game's free sound set; put your own asset ids here)
	Sounds = {
		Footstep = "rbxassetid://9117876706", -- the one heavy footstep
		Rumble = "rbxassetid://9118576994",   -- low rumble under the reveal
		Whoosh = "rbxassetid://9114159112",   -- the cut to the wide shot
		Slam = "rbxassetid://9117876706",     -- his spear slammed down on the stone at the end
		Voice = nil,                          -- Goliath saying the line (e.g. "rbxassetid://123")
	},
	-- your own animations (optional). Without them, poses are made in code: head tilted down toward you, shield raised
	-- in front of the face and then lowered.
	Animations = {
		Goliath = nil, -- e.g. "rbxassetid://123" - plays on the Goliath rig for the whole scene
	},
	-- optional camera markers for art direction: a Model in ReplicatedStorage.CutsceneModels called "GoliathMarkers"
	-- with a part "Origin" (where YOU stand, facing its LookVector toward Goliath) and any of the parts "ShadowCam",
	-- "RevealStart", "RevealEnd", "WideCam" (each part's CFrame = a camera position + direction). Missing ones are
	-- worked out from the rigs' sizes instead.
	MarkersName = "GoliathMarkers",
	ShakeStuds = 0.12,         -- how far the footstep shakes the camera (kept small)
}

local M = {}
local playing = false   -- (no duplicate cutscenes)
local playedThisSession = false

local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local STONE, STONE2, STONE3 = Color3.fromRGB(128, 118, 104), Color3.fromRGB(112, 103, 92), Color3.fromRGB(150, 139, 122)
local WARM = Color3.fromRGB(255, 196, 130)
local SUB_FONT = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic)
local BTN_FONT = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local TITLE_FONT = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)
local function commas(n) local s = tostring(math.floor(n)); return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

local function sound(id, volume, pitch)
	if not id then return nil end
	local s = Instance.new("Sound")
	s.SoundId = id; s.Volume = volume or 0.6; s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	game:GetService("Debris"):AddItem(s, 15)
	return s
end

-- the bounds of a rig's body (its own parts, not gear)
local function bodyBounds(model)
	local low, high = math.huge, -math.huge
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			low = math.min(low, p.Position.Y - p.Size.Y / 2); high = math.max(high, p.Position.Y + p.Size.Y / 2)
		end
	end
	return low, high
end

function M.play(h, X)
	if playing then return true end
	if not CONFIG.PlayEveryTime and playedThisSession then return true end
	local cut, flash, bar, cur, result, choice, camera = X.cut, X.flash, X.bar, X.cur, X.result, X.choice, X.camera
	local tween, tPart, animate, smooth, easeOut = X.tween, X.tPart, X.animate, X.smooth, X.easeOut
	local V3, CF = Vector3.new, CFrame.new

	local player = Players.LocalPlayer
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local models = ReplicatedStorage:FindFirstChild("CutsceneModels")
	local template = models and models:FindFirstChild(CONFIG.ModelName)
	if not hrp or not hum or not template then return false end -- (RollClient falls back to the old Goliath scene)
	playing = true
	playedThisSession = true
	local reduced = CONFIG.ReducedMotion or player:GetAttribute("ReducedMotion") == true
	local s0 = 1
	pcall(function() s0 = char:GetScale() end)

	---------------------------------------------------------------- saved state (everything is put back in cleanup)
	local barWas, curWas = bar.Visible, cur.Visible
	result.Visible = false; bar.Visible = false; cur.Visible = false; choice.Visible = false
	local light = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, GeographicLatitude = Lighting.GeographicLatitude,
		OutdoorAmbient = Lighting.OutdoorAmbient, ExposureCompensation = Lighting.ExposureCompensation, GlobalShadows = Lighting.GlobalShadows }
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoWas = atmo and { Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare, Color = atmo.Color, Decay = atmo.Decay, Offset = atmo.Offset }
	local fov0 = camera.FieldOfView
	local anchoredWas = hrp.Anchored
	hrp.Anchored = true -- (your character stays put while you watch; nobody else is affected)
	-- the arena goes quiet: other looping sounds (music, ambience) are turned right down
	local ducked = {}
	for _, s in ipairs(game:GetDescendants()) do
		local ok, isLoop = pcall(function() return s:IsA("Sound") and s.Playing and (s.Looped or s.Parent == SoundService) end)
		if ok and isLoop then ducked[s] = s.Volume; s.Volume = s.Volume * 0.12 end
	end

	---------------------------------------------------------------- overlay: letterbox bars, subtitle, SKIP
	local overlay = Instance.new("Frame")
	overlay.Name = "GoliathOverlay"; overlay.Size = UDim2.fromScale(1, 1); overlay.BackgroundTransparency = 1; overlay.ZIndex = 14
	overlay.Parent = cut
	local barTop = Instance.new("Frame"); barTop.BackgroundColor3 = BLACK; barTop.BorderSizePixel = 0; barTop.Size = UDim2.fromScale(1, 0); barTop.ZIndex = 15; barTop.Parent = overlay
	local barBot = Instance.new("Frame"); barBot.BackgroundColor3 = BLACK; barBot.BorderSizePixel = 0; barBot.AnchorPoint = Vector2.new(0, 1)
	barBot.Position = UDim2.fromScale(0, 1); barBot.Size = UDim2.fromScale(1, 0); barBot.ZIndex = 15; barBot.Parent = overlay
	local sub = Instance.new("TextLabel")
	sub.Name = "GoliathLine"; sub.AnchorPoint = Vector2.new(0.5, 1); sub.Position = UDim2.new(0.5, 0, 0.9, -8); sub.Size = UDim2.new(0.86, 0, 0, 40)
	sub.BackgroundColor3 = BLACK; sub.BackgroundTransparency = 1; sub.TextTransparency = 1; sub.TextScaled = true; sub.FontFace = SUB_FONT
	sub.TextColor3 = Color3.fromRGB(255, 236, 205); sub.Text = ""; sub.ZIndex = 17; sub.Parent = overlay
	local subStroke = Instance.new("UIStroke"); subStroke.Color = BLACK; subStroke.Thickness = 2; subStroke.Transparency = 1; subStroke.Parent = sub
	local subSize = Instance.new("UITextSizeConstraint"); subSize.MaxTextSize = 30; subSize.MinTextSize = 16; subSize.Parent = sub
	local skip = Instance.new("TextButton")
	skip.Name = "GoliathSkip"; skip.AnchorPoint = Vector2.new(1, 1); skip.Position = UDim2.new(1, -16, 1, -14); skip.Size = UDim2.fromOffset(112, 40)
	skip.BackgroundColor3 = Color3.fromRGB(20, 18, 16); skip.BackgroundTransparency = 0.2; skip.Text = "SKIP  \u{25B6}\u{25B6}"; skip.TextSize = 18
	skip.FontFace = BTN_FONT; skip.TextColor3 = WHITE; skip.ZIndex = 20; skip.AutoButtonColor = true; skip.Selectable = true; skip.Parent = overlay
	local skipCorner = Instance.new("UICorner"); skipCorner.CornerRadius = UDim.new(0, 8); skipCorner.Parent = skip
	local skipStroke = Instance.new("UIStroke"); skipStroke.Color = WARM; skipStroke.Thickness = 1.5; skipStroke.Transparency = 0.2; skipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; skipStroke.Parent = skip
	local padHint = Instance.new("TextLabel")
	padHint.BackgroundTransparency = 1; padHint.AnchorPoint = Vector2.new(1, 1); padHint.Position = UDim2.new(1, -16, 1, -58); padHint.Size = UDim2.fromOffset(112, 16)
	padHint.Text = "or press B"; padHint.TextSize = 13; padHint.FontFace = BTN_FONT; padHint.TextColor3 = Color3.fromRGB(220, 210, 195); padHint.ZIndex = 20
	padHint.Visible = game:GetService("UserInputService").GamepadEnabled; padHint.Parent = overlay
	cut.Visible = true; cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	-- a soft dark vignette round the edges of the frame
	for _, rot in ipairs({ 0, 90 }) do
		local v = Instance.new("Frame"); v.Size = UDim2.fromScale(1, 1); v.BackgroundColor3 = BLACK; v.BorderSizePixel = 0; v.ZIndex = 14; v.Parent = overlay
		local vg = Instance.new("UIGradient"); vg.Rotation = rot; vg.Transparency = NumberSequence.new({ kp(0, 0.4), kp(0.22, 1), kp(0.78, 1), kp(1, 0.4) }); vg.Parent = v
	end
	tween(barTop, 0.6, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.6, { Size = UDim2.fromScale(1, 0.11) })
	local function say(text, dur)
		sub.Text = text
		tween(sub, 0.35, { TextTransparency = 0, BackgroundTransparency = 0.55 }); tween(subStroke, 0.35, { Transparency = 0.2 })
		task.delay(dur, function()
			if sub.Parent then tween(sub, 0.4, { TextTransparency = 1, BackgroundTransparency = 1 }); tween(subStroke, 0.4, { Transparency = 1 }) end
		end)
	end

	-- into black while the arena is set up
	flash.BackgroundColor3 = BLACK; flash.BackgroundTransparency = 1
	tween(flash, 0.35, { BackgroundTransparency = 0 }).Completed:Wait()

	---------------------------------------------------------------- the stage: a stone arena on the cutscene plain
	-- a low evening sun; the arena is turned so that Goliath stands between you and the sun (his shadow falls on you)
	Lighting.ClockTime = 17.35; Lighting.GeographicLatitude = 35; Lighting.GlobalShadows = true
	Lighting.Brightness = 2.4; Lighting.ExposureCompensation = 0
	Lighting.Ambient = Color3.fromRGB(70, 62, 56); Lighting.OutdoorAmbient = Color3.fromRGB(110, 98, 86)
	if atmo then atmo.Density = 0.32; atmo.Haze = 1.4; atmo.Glare = 0.4; atmo.Offset = 0.1; atmo.Color = Color3.fromRGB(205, 176, 140); atmo.Decay = Color3.fromRGB(110, 86, 64) end
	local rays0 = Lighting:FindFirstChildOfClass("SunRaysEffect") -- (the game's own rays: ours replace them meanwhile)
	local rays0Was = rays0 and rays0.Enabled
	if rays0 then rays0.Enabled = false end
	local grade = Instance.new("ColorCorrectionEffect"); grade.Name = "GoliathGrade"; grade.Saturation = -0.18; grade.Contrast = 0.2
	grade.TintColor = Color3.fromRGB(255, 232, 205); grade.Parent = Lighting
	local bloom = Instance.new("BloomEffect"); bloom.Name = "GoliathBloom"; bloom.Intensity = 0.55; bloom.Size = 36; bloom.Threshold = 1.25; bloom.Parent = Lighting
	local sunRays = Instance.new("SunRaysEffect"); sunRays.Name = "GoliathRays"; sunRays.Intensity = 0.1; sunRays.Spread = 0.55; sunRays.Parent = Lighting
	local dof = Instance.new("DepthOfFieldEffect"); dof.Name = "GoliathFocus"; dof.FarIntensity = 0.35; dof.NearIntensity = 0.45
	dof.InFocusRadius = 20; dof.FocusDistance = 30; dof.Parent = Lighting
	local sunDir = Lighting:GetSunDirection()
	local face = V3(sunDir.X, 0, sunDir.Z)
	face = face.Magnitude > 0.05 and face.Unit or V3(0, 0, -1) -- from you toward Goliath (and the sun)
	local up = Vector3.yAxis
	local right = face:Cross(up).Unit
	local O = X.STAGE_ORIGIN
	local fx = Instance.new("Folder"); fx.Name = "GoliathFX"; fx.Parent = workspace

	-- optional art-direction markers (positions relative to the marker "Origin" = where you stand)
	local markerModel = models:FindFirstChild(CONFIG.MarkersName)
	local markerOrigin = markerModel and markerModel:FindFirstChild("Origin")
	local stageCF = CFrame.lookAt(O, O + face)
	local function marker(name)
		local m = markerOrigin and markerModel:FindFirstChild(name)
		return m and (stageCF * markerOrigin.CFrame:ToObjectSpace(m.CFrame)) or nil
	end

	---------------------------------------------------------------- you (a stand-in copy, at your normal size)
	char.Archivable = true
	local you = char:Clone()
	char.Archivable = false
	for _, d in ipairs(you:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("Sound") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end
	end
	for _, c in ipairs(you:GetChildren()) do
		if c.Name == "HeightAura" or c.Name:sub(1, 5) == "Gear_" or c.Name == "JackpotAura" then c:Destroy() end
	end
	local yhum = you:FindFirstChildOfClass("Humanoid")
	if yhum then yhum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	you.Parent = fx
	pcall(function() you:ScaleTo(you:GetScale() / s0) end) -- (your normal size: the Goliath height hasn't grown you yet in this scene)
	you:PivotTo(CFrame.lookAt(O + up * 3, O + up * 3 + face))
	local ylow, yhigh = bodyBounds(you)
	you:PivotTo(you:GetPivot() + V3(0, O.Y + 0.15 - ylow, 0))
	local pH = yhigh - ylow
	-- your real character is hidden on your screen meanwhile
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end

	---------------------------------------------------------------- Goliath (your rig), scaled to the real height difference
	local giant = template:Clone()
	giant.Name = "Goliath"
	local tlow, thigh = bodyBounds(template)
	local ratio = CONFIG.SizeVsPlayer or ((X.Heights and X.Heights.ByName.Goliath and X.Heights.ByName.Goliath.Scale) or 6.087)
	local k = (pH * ratio) / (thigh - tlow)
	for _, d in ipairs(giant:GetDescendants()) do
		if d:IsA("BasePart") then d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CastShadow = true; d.Anchored = false end
	end
	giant.HumanoidRootPart.Anchored = true
	local ghum = giant:FindFirstChildOfClass("Humanoid")
	if ghum then ghum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; ghum.PlatformStand = true end
	giant.Parent = fx
	pcall(function() giant:ScaleTo(k) end)
	local glow0, ghigh0 = bodyBounds(giant)
	local gH = ghigh0 - glow0
	local gDist = gH * 0.62               -- where he ends up: this far in front of you
	local G1 = O + face * gDist            -- after the footstep
	local G0 = G1 + face * gH * 0.22       -- before it (one stride back)
	local function placeGiant(at)
		giant:PivotTo(CFrame.lookAt(at, at - face))
		local lo = bodyBounds(giant)
		giant:PivotTo(giant:GetPivot() + V3(0, O.Y + 0.15 - lo, 0))
	end
	placeGiant(G0)
	-- his joints (Motor6Ds only: his body model also has detail parts with names like "Neck")
	local function joint(name)
		for _, d in ipairs(giant:GetDescendants()) do if d:IsA("Motor6D") and d.Name == name then return d end end
		return nil
	end
	local head, gTorso = giant:FindFirstChild("Head"), giant:FindFirstChild("UpperTorso")
	local neck, lShoulder, lElbow = joint("Neck"), joint("LeftShoulder"), joint("LeftElbow")
	local shieldGrip = joint("ShieldGrip")
	local rShoulder, rElbow, spearGrip = joint("RightShoulder"), joint("RightElbow"), joint("SpearGrip")
	local spearRest -- (how the spear is held relative to his body, so it stays upright while the arm lifts it)
	local shieldRestC0 = shieldGrip and shieldGrip.C0
	-- his own animation, if you've given one
	local gTrack
	if CONFIG.Animations.Goliath and ghum then
		local animator = ghum:FindFirstChildOfClass("Animator") or Instance.new("Animator", ghum)
		local a = Instance.new("Animation"); a.AnimationId = CONFIG.Animations.Goliath
		pcall(function() gTrack = animator:LoadAnimation(a); gTrack.Looped = true; gTrack:Play(0.2) end)
	end
	-- warm rim light behind him, so the bronze reads clearly against the sky
	local rim = tPart(fx, V3(1, 1, 1), CF(G1 + face * gH * 0.25 + up * gH * 0.75), WHITE, Enum.Material.SmoothPlastic, 1)
	local rimLight = Instance.new("SpotLight"); rimLight.Color = WARM; rimLight.Brightness = 3.5; rimLight.Range = math.min(gH * 1.4, 60)
	rimLight.Angle = 70; rimLight.Face = Enum.NormalId.Front; rimLight.Shadows = false; rimLight.Parent = rim
	rim.CFrame = CFrame.lookAt(rim.Position, G1 + up * gH * 0.6)

	---------------------------------------------------------------- the arena: worn stone tiles, a ring wall, an entrance gap behind you
	local R = gDist + gH * 0.9
	local center = O + face * (gDist * 0.6)
	tPart(fx, V3(R * 2.6, 1, R * 2.6), CF(center - up * 0.5), STONE2, Enum.Material.Slate, 0)
	local rnd = Random.new(31)
	local tile = math.max(6, gH * 0.16)
	for i = -math.floor(R / tile), math.floor(R / tile) do
		for j = -math.floor(R / tile), math.floor(R / tile) do
			local off = right * (i * tile) + face * (j * tile)
			if off.Magnitude < R then
				local t = tPart(fx, V3(tile * 0.96, 0.25, tile * 0.96), CF(center + off + up * 0.02), STONE:Lerp(STONE3, rnd:NextNumber(0, 0.6)), Enum.Material.Slate, 0)
				t.CastShadow = false
			end
		end
	end
	local blockers = {} -- (walls and the arch: hidden whenever they'd stand between the camera and either of you)
	local wallH = gH * 0.22
	for a = 0, 355, 10 do
		local dir = (math.cos(math.rad(a)) * face + math.sin(math.rad(a)) * right)
		local behindYou = dir:Dot(-face) > 0.96 -- (the entrance gap, right behind you)
		if not behindYou then
			local p = center + dir * R
			local hgt = wallH * rnd:NextNumber(0.85, 1.15)
			local seg = tPart(fx, V3(R * 0.18, hgt, tile * 0.8), CFrame.lookAt(p + up * hgt / 2, center + up * hgt / 2), STONE:Lerp(STONE2, rnd:NextNumber()), Enum.Material.Cobblestone, 0)
			seg.CastShadow = true
			table.insert(blockers, seg)
		end
	end
	-- (no entrance arch / pillars: the gap in the wall behind you is the way in)

	---------------------------------------------------------------- dust ring under the footstep
	local dustPart = tPart(fx, V3(gH * 0.35, 0.2, gH * 0.35), CF(G1 + up * 0.3), WHITE, Enum.Material.SmoothPlastic, 1)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = X.SMOKE; dust.Color = ColorSequence.new(Color3.fromRGB(196, 178, 150), Color3.fromRGB(150, 135, 115))
	dust.LightEmission = 0; dust.LightInfluence = 1; dust.Rate = 0
	dust.Size = NumberSequence.new({ kp(0, gH * 0.03), kp(1, gH * 0.09) })
	dust.Transparency = NumberSequence.new({ kp(0, 0.45), kp(0.6, 0.75), kp(1, 1) })
	dust.Lifetime = NumberRange.new(0.9, 1.4); dust.Speed = NumberRange.new(gH * 0.35, gH * 0.5); dust.Drag = 3
	dust.Acceleration = V3(0, gH * 0.02, 0); dust.Shape = Enum.ParticleEmitterShape.Disc
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface; dust.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	dust.EmissionDirection = Enum.NormalId.Top; dust.SpreadAngle = Vector2.new(5, 5)
	dust.Parent = dustPart
	local airPart = tPart(fx, V3(gDist * 2.2, gH * 0.9, gDist * 2.2), CF(O + face * gDist * 0.5 + up * gH * 0.45), WHITE, Enum.Material.SmoothPlastic, 1)
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = X.SPARK; motes.Color = ColorSequence.new(Color3.fromRGB(255, 226, 180), Color3.fromRGB(255, 200, 140))
	motes.LightEmission = 0.35; motes.LightInfluence = 0.6; motes.Rate = 35
	motes.Size = NumberSequence.new({ kp(0, 0), kp(0.2, pH * 0.025), kp(0.8, pH * 0.025), kp(1, 0) })
	motes.Transparency = NumberSequence.new({ kp(0, 1), kp(0.2, 0.35), kp(0.8, 0.45), kp(1, 1) })
	motes.Lifetime = NumberRange.new(6, 9); motes.Speed = NumberRange.new(pH * 0.03, pH * 0.08); motes.SpreadAngle = Vector2.new(180, 180)
	motes.Acceleration = V3(0, -pH * 0.005, 0); motes.RotSpeed = NumberRange.new(-20, 20)
	motes.Shape = Enum.ParticleEmitterShape.Box; motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.Parent = airPart
	motes:Emit(120) -- (already in the air when the scene starts)

	---------------------------------------------------------------- posing (used when you haven't given him an animation)
	-- look: 0 = straight ahead, 1 = looking down at you; guard: 1 = shield up in front of his face, 0 = how he holds it;
	-- lower: 0 = still covering his face, 1 = lowered straight down until its top edge is just under his chin
	local pose = { look = 0, guard = 0, lower = 0, spear = 0 } -- spear: 0 = held, 1 = lifted for the slam
	local shieldCore = shieldGrip and shieldGrip.Part1
	local shieldR = shieldCore and math.max(shieldCore.Size.Y, shieldCore.Size.Z) / 2 or gH * 0.2
	local function headCF() return head and head.CFrame or giant:GetPivot() * CF(0, gH * 0.45, 0) end
	local guardOffset -- (shield in front of his face, relative to the upper torso)
	local poseConn = RunService.RenderStepped:Connect(function()
		if gTrack then return end
		if neck then neck.Transform = CFrame.Angles(math.rad(-18) * pose.look, 0, 0) end
		if lShoulder then lShoulder.Transform = CFrame.Angles(math.rad(80) * pose.guard, 0, math.rad(-12) * pose.guard) end
		if lElbow then lElbow.Transform = CFrame.Angles(math.rad(70) * pose.guard, 0, 0) end
		if rShoulder then rShoulder.Transform = CFrame.Angles(math.rad(28) * pose.spear, 0, 0) end
		if rElbow then rElbow.Transform = CFrame.Angles(math.rad(50) * pose.spear, 0, 0) end
		if spearGrip and gTorso then
			local jointCF = spearGrip.Part0.CFrame * spearGrip.C0
			if not spearRest then spearRest = gTorso.CFrame:ToObjectSpace(jointCF).Rotation end
			spearGrip.Transform = jointCF.Rotation:Inverse() * (gTorso.CFrame.Rotation * spearRest)
		end
		if shieldGrip and gTorso and shieldRestC0 then
			if not guardOffset then
				-- the shield itself in front of the face, its face (the core's +X, with the boss) turned forward
				-- (worked out once, from where the head is)
				local h0 = head and gTorso.CFrame:ToObjectSpace(head.CFrame).Position or V3(0, gH * 0.12, 0)
				local hs = head and head.Size.Y or gH * 0.08
				local depth = head and head.Size.Z or gH * 0.08 -- (out past his nose, not inside his head)
				guardOffset = CF(h0.X, h0.Y + hs * 0.15, h0.Z - depth * 0.75) * CFrame.Angles(0, math.rad(90), 0)
			end
			local rest = shieldGrip.Part0.CFrame * shieldRestC0
			-- up in front of the face, then (lower) dropped straight down by its radius + half the head: face showing
			local drop = (shieldR + (head and head.Size.Y * 0.55 or gH * 0.05)) * pose.lower
			local guard = gTorso.CFrame * CF(0, -drop, 0) * guardOffset * shieldGrip.C1 -- (the grip's frame that puts the shield there)
			local want = rest:Lerp(guard, pose.guard)
			shieldGrip.C0 = shieldGrip.Part0.CFrame:ToObjectSpace(want)
		end
	end)

	---------------------------------------------------------------- the camera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 55
	local shake = 0
	-- does the line a->b pass through this part's box?
	local function crosses(a, b, part)
		local cf, half = part.CFrame, part.Size / 2
		local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
		local d = lb - la
		local t0, t1 = 0, 1
		for _, ax in ipairs({ "X", "Y", "Z" }) do
			local s, e, h = la[ax], d[ax], half[ax]
			if math.abs(e) < 1e-6 then
				if s < -h or s > h then return false end
			else
				local u0, u1 = (-h - s) / e, (h - s) / e
				if u0 > u1 then u0, u1 = u1, u0 end
				t0, t1 = math.max(t0, u0), math.min(t1, u1)
				if t0 > t1 then return false end
			end
		end
		return true
	end
	-- arena pieces standing between the camera and either of you fade out (and come back when they're out of the way)
	local function unblock(camPos)
		local gp = giant:GetPivot().Position
		local targets = {
			O + up * pH * 0.1, O + up * pH * 0.9,
			V3(gp.X, O.Y + gH * 0.05, gp.Z), V3(gp.X, O.Y + gH * 0.5, gp.Z), V3(gp.X, O.Y + gH * 0.95, gp.Z),
		}
		for _, part in ipairs(blockers) do
			local inWay = false
			for _, t in ipairs(targets) do
				if crosses(camPos, t, part) then inWay = true; break end
			end
			-- (the camera being inside a piece counts too)
			if not inWay then
				local l = part.CFrame:PointToObjectSpace(camPos)
				inWay = math.abs(l.X) <= part.Size.X / 2 and math.abs(l.Y) <= part.Size.Y / 2 and math.abs(l.Z) <= part.Size.Z / 2
			end
			part.LocalTransparencyModifier = inWay and 1 or 0
		end
	end
	local swayT0 = os.clock()
	-- focus: the point the lens is sharp on; fov: the lens (smaller = longer lens, closer feel)
	local function setCam(cf, focus, fov)
		if not reduced then
			-- a very slight handheld sway (slow, smooth, a fraction of a degree)
			local t = os.clock() - swayT0
			cf = cf * CFrame.Angles(math.rad(0.3) * math.sin(t * 0.9), math.rad(0.4) * math.sin(t * 0.63 + 1.3), math.rad(0.2) * math.sin(t * 0.47 + 2.1))
		end
		if shake > 0 and not reduced then
			cf = cf * CF((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
		end
		unblock(cf.Position)
		camera.CFrame = cf
		if fov then camera.FieldOfView = fov end
		if focus then
			local d = (focus - cf.Position).Magnitude
			dof.FocusDistance = d; dof.InFocusRadius = math.max(d * 0.22, pH * 1.2)
		end
	end
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Include
	overlapParams.FilterDescendantsInstances = { giant }
	-- keep a camera position out of Goliath's body and shield (pushed outward, away from his centre line)
	local function clear(pos)
		local axis = giant:GetPivot().Position
		for _ = 1, 30 do
			if #workspace:GetPartBoundsInRadius(pos, gH * 0.035, overlapParams) == 0 then return pos end
			local out = V3(pos.X - axis.X, 0, pos.Z - axis.Z)
			pos += (out.Magnitude > 0.01 and out.Unit or right) * gH * 0.02
		end
		return pos
	end
	-- frame a list of points from a camera position looking at `look`: returns how far the farthest point is from
	-- the frame edge (1 = right on the edge), using this screen's real shape (phones too)
	local function fits(camPos, look, points, margin)
		local cf = CFrame.lookAt(camPos, look)
		local vp = camera.ViewportSize
		local aspect = vp.X / math.max(vp.Y, 1)
		-- the letterbox bars cover 9% top and bottom
		local tv = math.tan(math.rad(camera.FieldOfView / 2)) * (1 - 0.22)
		local th = math.tan(math.rad(camera.FieldOfView / 2)) * aspect
		local worst = 0
		for _, p in ipairs(points) do
			local v = cf:PointToObjectSpace(p)
			if v.Z >= -0.1 then return math.huge end
			worst = math.max(worst, math.abs(v.X / -v.Z) / th, math.abs(v.Y / -v.Z) / tv)
		end
		return worst / (margin or 0.9)
	end

	---------------------------------------------------------------- the story
	local function story()
		local Tm = CONFIG.Times
		tween(flash, 0.6, { BackgroundTransparency = 1 })
		---------------------------------------------------------------- 0-3 THE SHADOW
		local shadowCF = marker("ShadowCam")
		local camA = O - face * pH * 1.6 + right * pH * 0.35 + up * pH * 0.32
		local camB = O - face * pH * 1.25 + right * pH * 0.3 + up * pH * 0.36
		local lookA = O + face * gH * 0.5 + up * pH * 0.9
		local footAt = Tm.Shadow * 0.62
		local stepped = false
		sound(CONFIG.Sounds.Rumble, 0.35, 0.8)
		animate(Tm.Shadow, function(a)
			local t = a * Tm.Shadow
			if not stepped and t >= footAt then
				stepped = true
				placeGiant(G1)
				sound(CONFIG.Sounds.Footstep, 0.9, 0.7)
				dust:Emit(46)
				if not reduced then
					shake = CONFIG.ShakeStuds * pH
					task.delay(0.25, function() shake = 0 end)
				end
			elseif not stepped then
				-- he leans in before the step: the shadow creeps over you
				placeGiant(G0:Lerp(G1, smooth(t / footAt) * 0.25))
			end
			setCam(shadowCF or CFrame.lookAt(camA:Lerp(camB, smooth(a)), lookA), O + up * pH * 0.6, 50 - 4 * smooth(a))
		end)

		---------------------------------------------------------------- 3-7 THE REVEAL
		local gcf = giant:GetPivot()                    -- his frame: looking at you (-face)
		local gright = gcf.RightVector                  -- his right (the spear side)
		local axis = gcf.Position
		local feetY = O.Y + 0.15
		local eye = headCF() * CF(0, (head and head.Size.Y or gH * 0.1) * 0.08, -(head and head.Size.Z or gH * 0.08) * 0.35)
		local function revealPos(a)
			-- from beside his sandals (front, his right side), rising and closing in to just below his eyes
			local y = feetY + gH * (0.03 + 0.84 * a)
			local out = gH * (0.42 - 0.12 * a)
			local side = gH * (0.22 - 0.12 * a)
			return clear(V3(axis.X, y, axis.Z) + (-face) * out + gright * side)
		end
		local function revealLook(a)
			local y = feetY + gH * (0.02 + 0.84 * a)
			return V3(axis.X, y, axis.Z):Lerp(eye.Position, smooth(math.max(0, a - 0.75) / 0.25))
		end
		local startCF, endCF = marker("RevealStart"), marker("RevealEnd")
		sound(CONFIG.Sounds.Rumble, 0.5, 0.6)
		if reduced then
			-- two steady shots with a fade: his sandals and shield, then his eyes
			setCam(startCF or CFrame.lookAt(revealPos(0.1), revealLook(0.15)), revealLook(0.15), 55)
			task.wait(Tm.Reveal * 0.45)
			tween(flash, 0.3, { BackgroundTransparency = 0 }).Completed:Wait()
			pose.look = 1
			setCam(endCF or CFrame.lookAt(revealPos(1), revealLook(1)), eye.Position, 44)
			tween(flash, 0.3, { BackgroundTransparency = 1 })
			task.wait(Tm.Reveal * 0.55 - 0.6)
		else
			animate(Tm.Reveal, function(a)
				local e = smooth(a) -- one slow, continuous move
				pose.look = smooth(math.max(0, a - 0.55) / 0.45)
				-- the lens tightens as we climb (62 -> 42): his face fills the frame at the top
				if startCF and endCF then setCam(startCF:Lerp(endCF, e), revealLook(e), 62 - 20 * e)
				else setCam(CFrame.lookAt(revealPos(e), revealLook(e)), revealLook(e), 62 - 20 * e) end
			end)
		end

		---------------------------------------------------------------- 7-11 THE DIFFERENCE (wide, low angle, both of you)
		sound(CONFIG.Sounds.Whoosh, 0.35, 0.8)
		-- (his shield stays where he holds it: his face is never covered)
		camera.FieldOfView = 55 -- (the wide shot's lens, set before it's framed)
		local wideCF = marker("WideCam")
		local wideCam, wideLook
		if not wideCF then
			-- everything that must be in frame: you, head to toe, and him, sandals to helmet (with shield and spear)
			local _, gsize = giant:GetBoundingBox()
			local gpos = giant:GetPivot().Position
			local points = {
				O + up * 0.1, O + up * pH,
				V3(gpos.X, feetY, gpos.Z), V3(gpos.X, feetY + gH * 1.02, gpos.Z),
				V3(gpos.X, feetY + gH * 0.5, gpos.Z) + gright * gsize.X * 0.5, V3(gpos.X, feetY + gH * 0.5, gpos.Z) - gright * gsize.X * 0.5,
			}
			-- low, behind you and off to one side, looking up past you at him
			local dir = (-face * 0.85 + right * 0.5).Unit
			wideLook = O:Lerp(G1, 0.45) + up * gH * 0.42
			local low = up * pH * 0.45
			for d = gH * 0.4, gH * 6, gH * 0.05 do
				local camPos = O + dir * d + low
				if fits(camPos, wideLook, points, 0.9) <= 1 then wideCam = camPos; break end
			end
			wideCam = wideCam or (O + dir * gH * 2 + low)
		end
		local wideStart = wideCF or CFrame.lookAt(wideCam, wideLook)
		local giantMid = giant:GetPivot().Position
		local dollyT0 = os.clock()
		local linesTime = 0
		for _, line in ipairs(CONFIG.Lines) do linesTime += line[2] end
		local dollyTotal = 0.9 + linesTime + 1.6 + Tm.Hold + 1
		local pushBy = (wideStart.Position - giantMid).Magnitude * (reduced and 0 or 0.06)
		task.spawn(function()
			-- a slow push in for the rest of the scene (stops when the stage goes)
			while fx.Parent do
				local a = math.clamp((os.clock() - dollyT0) / dollyTotal, 0, 1)
				setCam(wideStart + wideStart.LookVector * pushBy * smooth(a), giantMid, 55)
				RunService.RenderStepped:Wait()
			end
		end)
		task.wait(0.9)
		-- his lines, one after another (each stays up for its own time; Sounds.Voice plays with the first if a line has no clip)
		for i, line in ipairs(CONFIG.Lines) do
			sound(line[3] or (i == 1 and CONFIG.Sounds.Voice) or nil, 0.8)
			say(line[1], line[2] - 0.35)
			task.wait(line[2])
		end

		---------------------------------------------------------------- the end: he lifts his spear and slams it down
		animate(0.7, function(a) pose.spear = easeOut(a) end) -- (lift)
		task.wait(0.2)
		animate(0.14, function(a) pose.spear = 1 - a * a end) -- (down, fast)
		pose.spear = 0
		-- impact: where the bottom of the spear meets the stone
		local shaft = spearGrip and spearGrip.Part1
		local hitAt = V3(giant:GetPivot().Position.X, O.Y + 0.3, giant:GetPivot().Position.Z)
		if shaft then
			local s = shaft.Size
			local axis = (s.X >= s.Y and s.X >= s.Z) and shaft.CFrame.RightVector or ((s.Y >= s.Z) and shaft.CFrame.UpVector or shaft.CFrame.LookVector)
			local len = math.max(s.X, s.Y, s.Z) / 2
			local e1, e2 = shaft.Position + axis * len, shaft.Position - axis * len
			local low = (e1.Y < e2.Y) and e1 or e2
			hitAt = V3(low.X, O.Y + 0.3, low.Z)
		end
		dustPart.CFrame = CF(hitAt)
		dust:Emit(70)
		sound(CONFIG.Sounds.Slam, 1, 0.55)
		if not reduced then
			shake = CONFIG.ShakeStuds * pH * 2.2
			task.delay(0.35, function() shake = 0 end)
		end
		task.wait(0.55)

		---------------------------------------------------------------- 11-14 the title, then back to the game
		local title = Instance.new("TextLabel")
		title.AnchorPoint = Vector2.new(0.5, 0.5); title.Position = UDim2.fromScale(0.5, 0.27); title.Size = UDim2.new(0.62, 0, 0.11, 0)
		title.BackgroundTransparency = 1; title.Text = "GOLIATH"; title.TextScaled = true; title.FontFace = TITLE_FONT
		title.TextColor3 = Color3.fromRGB(240, 196, 120); title.TextTransparency = 1; title.ZIndex = 18; title.Parent = overlay
		local titleStroke = Instance.new("UIStroke"); titleStroke.Color = Color3.fromRGB(45, 24, 8); titleStroke.Thickness = 2; titleStroke.Transparency = 1; titleStroke.Parent = title
		local odds = Instance.new("TextLabel")
		odds.AnchorPoint = Vector2.new(0.5, 0); odds.Position = UDim2.fromScale(0.5, 0.33); odds.Size = UDim2.new(0.4, 0, 0.04, 0)
		odds.BackgroundTransparency = 1; odds.Text = "1 in " .. commas((h and h.Chance) or 10000); odds.TextScaled = true; odds.FontFace = SUB_FONT
		odds.TextColor3 = Color3.fromRGB(255, 236, 205); odds.TextTransparency = 1; odds.ZIndex = 18; odds.Parent = overlay
		local titleScale = Instance.new("UIScale"); titleScale.Scale = 1.08; titleScale.Parent = title
		tween(title, 0.9, { TextTransparency = 0 }); tween(titleStroke, 0.9, { Transparency = 0.2 }); tween(titleScale, Tm.Hold + 0.6, { Scale = 1 })
		task.delay(0.35, function() if odds.Parent then tween(odds, 0.8, { TextTransparency = 0.1 }) end end)
		task.wait(Tm.Hold)
	end

	---------------------------------------------------------------- run it: SKIP, dying and respawning all end it safely
	local finished = false
	local storyThread = task.spawn(function()
		local ok, err = pcall(story)
		if not ok then warn("[Goliath cutscene] " .. tostring(err)) end
		finished = true
	end)
	local function stopEarly()
		if finished then return end
		finished = true
		pcall(task.cancel, storyThread)
	end
	local skipConn = skip.Activated:Connect(stopEarly)
	ContextActionService:BindActionAtPriority("GoliathCutsceneSkip", function(_, state)
		if state == Enum.UserInputState.Begin then stopEarly() end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX)
	local diedConn = hum.Died:Connect(stopEarly)
	local charConn = player.CharacterRemoving:Connect(stopEarly)
	while not finished do task.wait() end

	---------------------------------------------------------------- cleanup: put everything back, whatever phase we were in
	skipConn:Disconnect(); diedConn:Disconnect(); charConn:Disconnect()
	pcall(function() ContextActionService:UnbindAction("GoliathCutsceneSkip") end)
	skip.Visible = false; padHint.Visible = false
	tween(sub, 0.3, { TextTransparency = 1, BackgroundTransparency = 1 }); tween(subStroke, 0.3, { Transparency = 1 })
	tween(barTop, 0.4, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.4, { Size = UDim2.fromScale(1, 0) })
	-- fade to black; while black, everything comes back
	flash.BackgroundColor3 = BLACK
	tween(flash, CONFIG.Times.FadeOut, { BackgroundTransparency = 0 }).Completed:Wait()
	poseConn:Disconnect()
	if gTrack then pcall(function() gTrack:Stop(0) end) end
	fx:Destroy()
	grade:Destroy(); bloom:Destroy(); sunRays:Destroy(); dof:Destroy()
	if rays0 then rays0.Enabled = rays0Was end
	for key, v in pairs(light) do Lighting[key] = v end
	if atmo and atmoWas then for key, v in pairs(atmoWas) do atmo[key] = v end end
	for s, v in pairs(ducked) do if s.Parent then s.Volume = v end end
	for d, v in pairs(hidden) do if d.Parent then d.LocalTransparencyModifier = v end end
	if hrp.Parent then hrp.Anchored = anchoredWas end
	camera.FieldOfView = fov0
	camera.CameraType = Enum.CameraType.Custom
	local nowChar = player.Character
	local nowHum = nowChar and nowChar:FindFirstChildOfClass("Humanoid")
	if nowHum then camera.CameraSubject = nowHum end
	overlay:Destroy()
	tween(flash, CONFIG.Times.FadeIn, { BackgroundTransparency = 1 })
	tween(cut, 0.5, { BackgroundTransparency = 1 }).Completed:Wait()
	cut.Visible = false
	bar.Visible = barWas; cur.Visible = curWas
	playing = false
	return true
end

return M
