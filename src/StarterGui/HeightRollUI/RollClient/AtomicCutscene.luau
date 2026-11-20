-- ATOMIC - the awakening cutscene (about 30 s): blue orbital rings round a red nucleus, on a dark stage.
-- ModuleScript under RollClient; it plays when the server-verified roll comes back as Atomic, on that player's
-- screen only (other players just see the aura on them afterwards). RollClient passes its helpers in X.
--   0-4    the world goes dark, you stand alone on a grey tiled floor, one tiny white particle appears at your chest
--   4-8    the nucleus forms and charges, energy drawn into it
--   8-11   the first orbital ring is drawn round you by a travelling fragment, then spins
--   11-16  three more rings form one by one, each at its own angle
--   16-20  everything charges: rings speed up, the nucleus swells, the energy turns unstable
--   20-22  a frozen beat of silence... then the ATOMIC release: a white pulse rolls outward
--   22-25  the finished atom settles round you
--   25-27  particles gather and the word ATOMIC forms above you
--   27-30  the camera pulls back for the final showcase, then back to the game
-- A small SKIP button in the corner ends it at any time; dying also ends it. Everything is put back either way.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AtomicRings = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("AtomicRings"))

local M = {}

local WHITE, OFFWHITE, LIGHT, SILVER = Color3.fromRGB(255, 255, 255), Color3.fromRGB(242, 242, 242), Color3.fromRGB(217, 217, 217), Color3.fromRGB(192, 192, 192)
local GREY, CHARCOAL, BLACK = Color3.fromRGB(119, 119, 119), Color3.fromRGB(41, 41, 41), Color3.fromRGB(0, 0, 0)
local TITLE_FONT = Font.new("rbxasset://fonts/families/Michroma.json", Enum.FontWeight.Bold)

local BLUE, LIGHTBLUE, RED = Color3.fromRGB(45, 130, 255), Color3.fromRGB(150, 205, 255), Color3.fromRGB(255, 40, 50)
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

function M.play(h, X)
	local cut, flash, bar, cur, result, choice, camera = X.cut, X.flash, X.bar, X.cur, X.result, X.choice, X.camera
	local tween, tPart, emitter, animate, easeOut, smooth, sfx = X.tween, X.tPart, X.emitter, X.animate, X.easeOut, X.smooth, X.sfx
	local SPARK = X.SPARK
	local V3, CF = Vector3.new, CFrame.new

	local player = Players.LocalPlayer
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return end
	local s0 = 1
	pcall(function() s0 = char:GetScale() end)

	---------------------------------------------------------------- saved state (everything is put back in cleanup)
	local barWas, curWas = bar.Visible, cur.Visible
	result.Visible = false; bar.Visible = false; cur.Visible = false; choice.Visible = false
	local titleWas = { pos = cut.Title.Position, font = cut.Title.FontFace, color = cut.Title.TextColor3,
		stroke = cut.Title.UIStroke.Color, thick = cut.Title.UIStroke.Thickness }
	local light = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient, ExposureCompensation = Lighting.ExposureCompensation }
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoWas = atmo and { Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare, Color = atmo.Color, Decay = atmo.Decay, Offset = atmo.Offset }
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	local raysWas = rays and rays.Enabled
	local fov0 = camera.FieldOfView
	-- your own controls are paused (nobody else is affected)
	local controls
	pcall(function() controls = require(player.PlayerScripts:WaitForChild("PlayerModule", 2)):GetControls() end)
	if controls then pcall(function() controls:Disable() end) end

	---------------------------------------------------------------- overlay: bars, subtitle, SKIP
	local function ensure(name, make) return cut:FindFirstChild(name) or make() end
	local barTop = ensure("BarTop", function()
		local f = Instance.new("Frame"); f.Name = "BarTop"; f.BackgroundColor3 = BLACK; f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local barBot = ensure("BarBottom", function()
		local f = Instance.new("Frame"); f.Name = "BarBottom"; f.BackgroundColor3 = BLACK; f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, 1); f.Position = UDim2.fromScale(0, 1); f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local sub = ensure("Subtitle", function()
		local t = Instance.new("TextLabel"); t.Name = "Subtitle"; t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.82); t.Size = UDim2.new(0.8, 0, 0, 30); t.TextScaled = true; t.ZIndex = 16
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
		t.TextColor3 = WHITE; t.Text = ""; t.Parent = cut; return t end)
	local skip = cut:FindFirstChild("AtomicSkip") or Instance.new("TextButton")
	skip.Name = "AtomicSkip"; skip.AnchorPoint = Vector2.new(1, 1); skip.Position = UDim2.new(1, -18, 1, -14)
	skip.Size = UDim2.fromOffset(70, 24); skip.BackgroundTransparency = 1; skip.Text = "SKIP"; skip.TextSize = 14
	skip.FontFace = TITLE_FONT; skip.TextColor3 = LIGHT; skip.TextTransparency = 0.35; skip.ZIndex = 20; skip.AutoButtonColor = false
	skip.Visible = true; skip.Parent = cut
	cut.Visible = true; cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = "" -- no rarity text in this one, only ATOMIC
	sub.Text = ""; sub.TextTransparency = 0
	local glowUI = cut.Glow; glowUI.BackgroundColor3 = WHITE; glowUI.BackgroundTransparency = 1
	-- a soft dark vignette for the charging phase
	local vignette = Instance.new("Frame"); vignette.Name = "AtomicVignette"; vignette.Size = UDim2.fromScale(1, 1)
	vignette.BackgroundColor3 = BLACK; vignette.BorderSizePixel = 0; vignette.BackgroundTransparency = 1; vignette.ZIndex = 14; vignette.Parent = cut
	local vg = Instance.new("UIGradient"); vg.Transparency = NumberSequence.new({ kp(0, 0), kp(0.25, 1), kp(0.75, 1), kp(1, 0) }); vg.Parent = vignette
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.1) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.1) })

	-- into darkness
	flash.BackgroundColor3 = BLACK; flash.BackgroundTransparency = 1
	tween(flash, 0.35, { BackgroundTransparency = 0 }).Completed:Wait()
	---------------------------------------------------------------- the stage: a dark space with a grey tiled floor
	local O = X.STAGE_ORIGIN
	local up = Vector3.yAxis
	local face = V3(0, 0, 1)
	local right = face:Cross(up)
	local fx = Instance.new("Folder"); fx.Name = "AtomicFX"; fx.Parent = workspace
	tPart(fx, V3(140, 1, 140), CF(O - up * 0.5), BLACK, Enum.Material.SmoothPlastic, 0)
	local rnd = Random.new(9)
	for i = -8, 8 do
		for j = -8, 8 do
			local shade = (i + j) % 2 == 0 and CHARCOAL or Color3.fromRGB(50, 50, 52)
			local tile = tPart(fx, V3(7.7, 0.2, 7.7), CF(O + V3(i * 8, 0.1, j * 8)), shade:Lerp(GREY, rnd:NextNumber(0, 0.08)), Enum.Material.SmoothPlastic, 0)
			tile.CastShadow = false
		end
	end

	---------------------------------------------------------------- lighting: night, haze, monochrome grade, bloom
	Lighting.ClockTime = 0; Lighting.Brightness = 0.6; Lighting.ExposureCompensation = -0.1
	Lighting.Ambient = Color3.fromRGB(30, 30, 30); Lighting.OutdoorAmbient = Color3.fromRGB(38, 38, 38)
	if atmo then atmo.Density = 0.45; atmo.Haze = 1.2; atmo.Glare = 0; atmo.Offset = 0; atmo.Color = Color3.fromRGB(22, 22, 22); atmo.Decay = Color3.fromRGB(8, 8, 8) end
	if rays then rays.Enabled = false end
	local grade = Instance.new("ColorCorrectionEffect"); grade.Name = "AtomicGrade"; grade.Saturation = 0.1; grade.Contrast = 0.15
	grade.Brightness = -0.03; grade.Parent = Lighting
	local bloom = Instance.new("BloomEffect"); bloom.Name = "AtomicBloom"; bloom.Intensity = 0.35; bloom.Size = 30; bloom.Threshold = 1.6; bloom.Parent = Lighting

	---------------------------------------------------------------- you, isolated on the stage
	char.Archivable = true
	local clone = char:Clone()
	char.Archivable = false
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("Sound") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end
	end
	for _, c in ipairs(clone:GetChildren()) do
		if c.Name == "HeightAura" or c.Name:sub(1, 5) == "Gear_" or c.Name == "JackpotAura" then c:Destroy() end
	end
	local chum = clone:FindFirstChildOfClass("Humanoid")
	if chum then chum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	clone.Parent = fx
	pcall(function() clone:ScaleTo(clone:GetScale() / s0) end)
	clone:PivotTo(CFrame.lookAt(O + up * 3, O + up * 3 + face))
	local bcf, bsz = clone:GetBoundingBox()
	clone:PivotTo(clone:GetPivot() + V3(O.X - bcf.X, O.Y + 0.2 - (bcf.Y - bsz.Y / 2), O.Z - bcf.Z))
	local H = bsz.Y
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end
	local chest = O + up * (0.2 + H * 0.68)
	local centre = CFrame.lookAt(chest, chest + face)
	local lamp = tPart(fx, V3(1, 1, 1), CF(chest + face * H * 0.5 + up * H * 0.4), WHITE, nil, 1)
	local fill = Instance.new("PointLight"); fill.Color = WHITE; fill.Range = H * 2.2; fill.Brightness = 0.6; fill.Shadows = false; fill.Parent = lamp

	---------------------------------------------------------------- the atom (rings start unformed, nucleus hidden)
	local atom = AtomicRings.new(fx, H)
	for k = 1, 4 do atom.reveal[k] = 0 end
	atom.nucleusK = 0; atom.glow = 1

	-- particles: drifting motes, energy drawn inward, larger flecks outside the rings, sparks
	local moteField = tPart(fx, V3(H * 0.55, H * 0.6, H * 0.4), CF(chest), WHITE, nil, 1)
	local motes = emitter(moteField, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(LIGHTBLUE, BLUE),
		Size = NumberSequence.new({ kp(0, 0), kp(0.3, H * 0.02), kp(1, 0) }), Transparency = NumberSequence.new({ kp(0, 1), kp(0.3, 0.1), kp(1, 1) }),
		Lifetime = NumberRange.new(2.5, 4), Speed = NumberRange.new(H * 0.03, H * 0.09), SpreadAngle = Vector2.new(180, 180),
		RotSpeed = NumberRange.new(-40, 40), Shape = Enum.ParticleEmitterShape.Box, Rate = 0 })
	local gatherBall = tPart(fx, V3(H * 1.7, H * 1.7, H * 1.7), CF(chest), WHITE, nil, 1, Enum.PartType.Ball)
	local gather = emitter(gatherBall, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(LIGHTBLUE, RED),
		Size = NumberSequence.new({ kp(0, H * 0.025), kp(1, 0) }), Transparency = NumberSequence.new({ kp(0, 1), kp(0.2, 0), kp(1, 0.2) }),
		Lifetime = NumberRange.new(0.8, 0.9), Speed = NumberRange.new(H * 0.95, H * 1.05), Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, Rate = 0 })
	local outerBall = tPart(fx, V3(H * 1.9, H * 1.9, H * 1.9), CF(chest), WHITE, nil, 1, Enum.PartType.Ball)
	local outer = emitter(outerBall, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(LIGHTBLUE, BLUE),
		Size = NumberSequence.new({ kp(0, 0), kp(0.3, H * 0.045), kp(1, 0) }), Transparency = NumberSequence.new({ kp(0, 1), kp(0.3, 0.2), kp(1, 1) }),
		Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(H * 0.04, H * 0.12), Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, Rate = 0 })
	local sparkAt = tPart(fx, V3(H * 0.2, H * 0.2, H * 0.2), CF(chest), WHITE, nil, 1)
	local sparks = emitter(sparkAt, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(RED, LIGHTBLUE),
		Size = NumberSequence.new({ kp(0, H * 0.05), kp(1, 0) }), Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(H * 0.6, H * 1.4),
		SpreadAngle = Vector2.new(180, 180), Drag = 4, Rate = 0 })
	local allEmitters = { motes, gather, outer, sparks }

	---------------------------------------------------------------- camera (one loop for camera + atom + title float)
	camera.CameraType = Enum.CameraType.Scriptable
	local cam = { pos = chest + face * 16 + up * 1.5, look = chest, fov = 40 }
	local shake = 0
	local titleFloat = false
	local titleBase = cut.Title.Position
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		atom:update(centre, dt)
		local sh = shake
		camera.FieldOfView = cam.fov
		camera.CFrame = CFrame.lookAt(cam.pos, cam.look) * CF(math.random(-10, 10) / 100 * sh, math.random(-10, 10) / 100 * sh, 0)
		camera.Focus = CF(cam.look)
		if titleFloat then cut.Title.Position = titleBase + UDim2.fromOffset(0, math.sin(t * 1.6) * 5) end
	end)
	local function camMove(dur, p1, l1, f1, ease)
		local p0, l0, fv0 = cam.pos, cam.look, cam.fov
		ease = ease or smooth
		animate(dur, function(a)
			local e = ease(a)
			cam.pos = p0:Lerp(p1, e); cam.look = l0:Lerp(l1, e); cam.fov = fv0 + (f1 - fv0) * e
		end)
	end
	-- a camera angle round you: 0 = straight in front, positive = to your right
	local function around(angle, dist, height)
		return chest + (face * math.cos(angle) + right * math.sin(angle)) * dist + up * (height or 0)
	end
	-- one ring drawn round you by a travelling fragment, then left spinning
	local function formRing(k, dur, pitch)
		sfx("clang", 0.35, pitch)
		animate(dur, function(a) atom.reveal[k] = easeOut(a) end)
		atom.reveal[k] = 1
		sparks:Emit(14)
		sfx("hit", 0.25, 1.6 + k * 0.1)
	end
	---------------------------------------------------------------- the story
	local function story()
		-- 0-4  the mysterious awakening: darkness, stillness, a single white particle at your chest
		tween(flash, 1.4, { BackgroundTransparency = 1 })
		sfx("rumble", 0.25, 0.45)
		task.delay(0.9, function() atom.nucleusK = 0.06; motes.Rate = 3 end)
		task.delay(2.2, function() motes.Rate = 9; sfx("clang", 0.1, 3) end)
		camMove(4, chest + face * 10.5 + up * 0.9, chest, 36)

		-- 4-8  the nucleus forms and charges: energy is drawn into it, it becomes the brightest thing here
		gather.Rate = 26
		sfx("whoosh", 0.45, 0.6)
		task.spawn(function()
			animate(4, function(a)
				atom.nucleusK = 0.06 + 0.94 * smooth(a)
				fill.Brightness = 0.6 + a * 0.8
			end)
		end)
		task.delay(2, function() sfx("whoosh", 0.5, 0.9) end)
		camMove(4, chest + face * 7.2 + up * 0.5, chest, 33)
		sfx("hit", 0.5, 0.8); shake = 0.35
		task.delay(0.3, function() shake = 0 end)

		-- 8-11  the first orbital ring is drawn round you, then begins to spin
		gather.Rate = 10
		task.spawn(function() camMove(3, around(0.55, 8.5, H * 0.1), chest, 38) end)
		formRing(1, 2.2, 1.5)
		task.wait(0.6)

		-- 11-16  three more rings, each from a different side and at its own angle
		task.spawn(function() camMove(5, around(-0.5, 9, H * 0.18), chest, 40) end)
		formRing(2, 1.4, 1.7); task.wait(0.25)
		formRing(3, 1.4, 1.9); task.wait(0.25)
		formRing(4, 1.4, 2.1)
		motes.Rate = 12; outer.Rate = 6
		task.wait(0.3)

		-- 16-20  charging: the rings speed up, the nucleus swells and brightens, the edges close in
		sfx("rumble", 0.5, 0.7)
		task.delay(1.6, function() sfx("whoosh", 0.6, 1.2) end)
		gather.Rate = 60; outer.Rate = 18
		tween(vignette, 4, { BackgroundTransparency = 0.25 })
		tween(bloom, 4, { Intensity = 0.9 })
		local nextSpark = 0
		task.spawn(function() camMove(4, chest + face * 5.2 + up * 0.25, chest, 31) end)
		animate(4, function(a)
			atom.spinMul = 1 + 3.5 * a * a
			atom.nucleusK = 1 + 0.35 * a
			atom.glow = 1 + 1.2 * a
			fill.Brightness = 1.4 + a * 1.2
			shake = 0.35 * a
			if os.clock() > nextSpark then nextSpark = os.clock() + 0.25 + math.random() * 0.2; sparks:Emit(6) end
		end)

		-- 20-22  everything stops for a heartbeat, in silence... then the release
		atom.frozen = true
		for _, e in ipairs(allEmitters) do e.TimeScale = 0 end
		shake = 0
		task.wait(0.5)
		atom.frozen = false
		for _, e in ipairs(allEmitters) do e.TimeScale = 1 end
		gather.Rate = 0
		sfx("boom", 1, 0.55); sfx("hit", 0.8, 0.5)
		flash.BackgroundColor3 = WHITE; flash.BackgroundTransparency = 0.15
		tween(flash, 0.55, { BackgroundTransparency = 1 })
		bloom.Intensity = 2.2; tween(bloom, 1.2, { Intensity = 0.6 })
		tween(vignette, 1, { BackgroundTransparency = 1 })
		shake = 1.4
		task.delay(0.6, function() shake = 0.3 end)
		task.delay(1.2, function() shake = 0 end)
		outer:Emit(90); sparks:Emit(40)
		local pulse = tPart(fx, V3(1, 1, 1), CF(chest), RED, Enum.Material.Neon, 0.35, Enum.PartType.Ball)
		pulse.CastShadow = false
		local wave = tPart(fx, V3(0.2, 1, 1), CF(O + up * 0.25) * CFrame.Angles(0, 0, math.pi / 2), BLUE, Enum.Material.Neon, 0.2, Enum.PartType.Cylinder)
		wave.CastShadow = false
		task.spawn(function() camMove(0.9, chest + face * 9.5 + up * 1.2, chest, 42, easeOut) end)
		animate(1.1, function(a)
			local e = easeOut(a)
			pulse.Size = Vector3.one * (0.5 + H * 7 * e); pulse.Transparency = 0.35 + 0.65 * a
			wave.Size = V3(0.2, 2 + H * 16 * e, 2 + H * 16 * e); wave.Transparency = 0.2 + 0.8 * a
			atom.spinMul = 4.5 - 3.5 * e
		end)
		pulse:Destroy(); wave:Destroy()

		-- 22-25  the completed atom settles round you
		atom.spinMul = 1; atom.glow = 1.3
		motes.Rate = 8; outer.Rate = 5
		sfx("rumble", 0.2, 1.2)
		task.spawn(function() animate(1.5, function(a) atom.nucleusK = 1.35 - 0.25 * smooth(a) end) end)
		camMove(3, around(0.4, 10, H * 0.3), chest, 40)

		-- 25-27  particles gather above you and form the word ATOMIC
		local titleBall = tPart(fx, V3(H * 0.9, H * 0.25, H * 0.25), CF(O + up * (H * 1.35)), WHITE, nil, 1)
		local titleGather = emitter(titleBall, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(LIGHTBLUE),
			Size = NumberSequence.new({ kp(0, H * 0.03), kp(1, 0) }), Lifetime = NumberRange.new(0.6, 0.8), Speed = NumberRange.new(H * 0.4, H * 0.7),
			Shape = Enum.ParticleEmitterShape.Box, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, Rate = 70 })
		task.spawn(function() camMove(2, chest + face * 12 + up * (H * 0.45), chest + up * (H * 0.35), 42) end)
		task.wait(0.9)
		titleGather.Rate = 0
		cut.Title.Text = "ATOMIC"
		cut.Title.FontFace = TITLE_FONT
		cut.Title.TextColor3 = WHITE
		cut.Title.UIStroke.Color = RED; cut.Title.UIStroke.Thickness = 2.5
		local shine = Instance.new("UIGradient"); shine.Name = "AtomicShine"
		shine.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, BLUE), ColorSequenceKeypoint.new(0.4, LIGHTBLUE),
			ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(0.6, LIGHTBLUE), ColorSequenceKeypoint.new(1, BLUE) })
		shine.Offset = Vector2.new(-1, 0); shine.Parent = cut.Title
		sfx("fanfare", 0.35, 1.1); sfx("clang", 0.3, 2.2)
		tween(cut.Title, 0.9, { TextTransparency = 0 }); tween(cut.Title.UIStroke, 0.9, { Transparency = 0.2 })
		tween(glowUI, 1.2, { BackgroundTransparency = 0.9 })
		titleFloat = true
		tween(shine, 1.4, { Offset = Vector2.new(1, 0) })
		task.wait(1.5)

		-- 27-30  final showcase: the camera draws back, straight on, and holds
		camMove(2, chest + face * 15 + up * (H * 0.3), chest + up * (H * 0.2), 40)
		task.wait(1.3)
		tween(cut.Title, 0.6, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.6, { Transparency = 1 })
		tween(glowUI, 0.6, { BackgroundTransparency = 1 })
		task.wait(0.5)
	end

	---------------------------------------------------------------- run it, with SKIP and death ending it safely
	local finished = false
	local storyThread = task.spawn(function()
		local ok, err = pcall(story)
		if not ok then warn("Atomic cutscene error: " .. tostring(err)) end
		finished = true
	end)
	local function stopEarly()
		if finished then return end
		finished = true
		pcall(task.cancel, storyThread)
	end
	local skipConn = skip.Activated:Connect(stopEarly)
	local hoverIn = skip.MouseEnter:Connect(function() skip.TextTransparency = 0 end)
	local hoverOut = skip.MouseLeave:Connect(function() skip.TextTransparency = 0.35 end)
	local diedConn = hum.Died:Connect(stopEarly)
	while not finished do task.wait() end

	---------------------------------------------------------------- cleanup: put everything back, whatever phase we were in
	skipConn:Disconnect(); hoverIn:Disconnect(); hoverOut:Disconnect(); diedConn:Disconnect()
	skip.Visible = false
	titleFloat = false
	local sh = cut.Title:FindFirstChild("AtomicShine"); if sh then sh:Destroy() end
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1; cut.Chance.TextTransparency = 1; sub.TextTransparency = 1
	cut.Title.Position = titleWas.pos; cut.Title.FontFace = titleWas.font; cut.Title.TextColor3 = titleWas.color
	cut.Title.UIStroke.Color = titleWas.stroke; cut.Title.UIStroke.Thickness = titleWas.thick
	glowUI.BackgroundTransparency = 1
	vignette:Destroy()
	tween(barTop, 0.4, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.4, { Size = UDim2.fromScale(1, 0) })
	flash.BackgroundColor3 = WHITE
	tween(flash, 0.3, { BackgroundTransparency = 0 }).Completed:Wait()
	conn:Disconnect()
	atom:destroy()
	fx:Destroy()
	grade:Destroy(); bloom:Destroy()
	for k, v in pairs(light) do Lighting[k] = v end
	if atmo and atmoWas then for k, v in pairs(atmoWas) do atmo[k] = v end end
	if rays then rays.Enabled = raysWas end
	for d, v in pairs(hidden) do if d.Parent then d.LocalTransparencyModifier = v end end
	camera.FieldOfView = fov0
	camera.CameraType = Enum.CameraType.Custom
	if hum.Parent then camera.CameraSubject = hum end
	if controls then pcall(function() controls:Enable() end) end
	tween(flash, 0.7, { BackgroundTransparency = 1 })
	tween(cut, 0.5, { BackgroundTransparency = 1 }).Completed:Wait()
	cut.Visible = false
	bar.Visible = barWas; cur.Visible = curWas
end

return M
