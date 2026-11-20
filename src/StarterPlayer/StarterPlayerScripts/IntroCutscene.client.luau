-- First-join intro: bullied at school for being small, thrown in the dumpster, vows revenge, then into the game.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local GetState = folder:WaitForChild("GetState")
local IntroDone = folder:WaitForChild("IntroDone")

-- the main menu (StarterGui.MainMenu) comes first: wait until the player presses Play
if game:GetService("StarterGui"):FindFirstChild("MainMenu") and not player:GetAttribute("MenuDone") then
	player:GetAttributeChangedSignal("MenuDone"):Wait()
end

---------------------------------------------------------------- overlay (black until we know)
local gui = Instance.new("ScreenGui")
gui.Name = "IntroOverlay"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 100
local black = Instance.new("Frame"); black.Size = UDim2.fromScale(1, 1); black.BackgroundColor3 = Color3.new(0, 0, 0)
black.BorderSizePixel = 0; black.ZIndex = 50; black.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local st
for _ = 1, 40 do
	local ok, res = pcall(function() return GetState:InvokeServer() end)
	if ok and res then st = res break end
	task.wait(0.25)
end
if not st or not st.firstJoin then
	TweenService:Create(black, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
	task.delay(0.5, function() gui:Destroy() end)
	return
end

---------------------------------------------------------------- helpers
local conns, playing = {}, true
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play(); return tw
end
local function ease(a) a = math.clamp(a, 0, 1); return a * a * (3 - 2 * a) end
local function run(dur, fn)
	local t0 = os.clock()
	while playing do
		local a = math.clamp((os.clock() - t0) / dur, 0, 1)
		fn(a)
		if a >= 1 then break end
		RunService.RenderStepped:Wait()
	end
end
local camTween -- the camera move in progress (Skip cancels it, or it would keep dragging the camera to the old scene)
local function camTo(pos, look, dur)
	if not playing then return end
	if camTween then camTween:Cancel(); camTween = nil end
	local cf = CFrame.lookAt(pos, look)
	if not dur or dur <= 0 then camera.CFrame = cf return end
	camTween = tween(camera, dur, { CFrame = cf }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

-- letterbox + subtitle + title + skip
local function bar(top)
	local f = Instance.new("Frame"); f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0; f.ZIndex = 40
	f.Size = UDim2.fromScale(1, 0.1); if not top then f.AnchorPoint = Vector2.new(0, 1); f.Position = UDim2.fromScale(0, 1) end
	f.Parent = gui; return f
end
local barTop, barBot = bar(true), bar(false)
local subtitle = Instance.new("TextLabel"); subtitle.BackgroundTransparency = 1; subtitle.AnchorPoint = Vector2.new(0.5, 0.5)
subtitle.Position = UDim2.fromScale(0.5, 0.95); subtitle.Size = UDim2.new(0.8, 0, 0.05, 0); subtitle.TextScaled = true; subtitle.ZIndex = 45
subtitle.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
subtitle.TextColor3 = Color3.new(1, 1, 1); subtitle.Text = ""; subtitle.Parent = gui
local title = Instance.new("TextLabel"); title.BackgroundTransparency = 1; title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.42); title.Size = UDim2.new(0.8, 0, 0.2, 0); title.TextScaled = true; title.ZIndex = 60
title.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); title.TextColor3 = Color3.fromRGB(255, 225, 120)
title.Text = "ROLL FOR A HEIGHT"; title.TextTransparency = 1; title.Parent = gui
local tStroke = Instance.new("UIStroke"); tStroke.Thickness = 5; tStroke.Color = Color3.fromRGB(80, 40, 10); tStroke.Transparency = 1; tStroke.Parent = title
local tagline = title:Clone(); tagline.Text = "Roll for your height. Prove them wrong."; tagline.Position = UDim2.fromScale(0.5, 0.56)
tagline.Size = UDim2.new(0.7, 0, 0.06, 0); tagline.TextColor3 = Color3.new(1, 1, 1); tagline.Parent = gui
local flash = Instance.new("Frame"); flash.Size = UDim2.fromScale(1, 1); flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1; flash.BorderSizePixel = 0; flash.ZIndex = 55; flash.Parent = gui
local skip = Instance.new("TextButton"); skip.AnchorPoint = Vector2.new(1, 1); skip.Position = UDim2.new(1, -20, 1, -20)
skip.Size = UDim2.fromOffset(110, 38); skip.BackgroundColor3 = Color3.fromRGB(15, 15, 18); skip.BackgroundTransparency = 0.2
skip.TextColor3 = Color3.new(1, 1, 1); skip.Text = "Skip  >>"; skip.ZIndex = 70
skip.FontFace = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold); skip.TextSize = 18; skip.Visible = false; skip.Parent = gui
Instance.new("UICorner", skip).CornerRadius = UDim.new(0, 6)
local skStroke = Instance.new("UIStroke"); skStroke.Color = Color3.fromRGB(200, 200, 205); skStroke.Transparency = 0.4; skStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; skStroke.Parent = skip

local function typeText(label, text, speed)
	for i = 1, #text do
		if not playing then return end
		label.Text = text:sub(1, i)
		task.wait(speed or 0.035)
	end
end

---------------------------------------------------------------- the school scene (local only)
local O = Vector3.new(-3000, 300, -3000)
local scene = Instance.new("Model"); scene.Name = "IntroScene"
local function P(size, cf, color, name, mat, parent)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth; p.Name = name or "Block"
	p.Parent = parent or scene; return p
end
local function at(x, y, z) return CFrame.new(O + Vector3.new(x, y, z)) end
-- ground: grass, schoolyard, sidewalk
P(Vector3.new(400, 2, 400), at(0, -1.05, 0), Color3.fromRGB(95, 170, 80), "Grass")
P(Vector3.new(120, 2, 60), at(0, -1, -2), Color3.fromRGB(120, 122, 130), "Yard")
for x = -56, 56, 8 do P(Vector3.new(0.3, 0.05, 60), at(x, 0.02, -2), Color3.fromRGB(105, 107, 115), "Seam") end
P(Vector3.new(120, 2.2, 6), at(0, -0.9, 30), Color3.fromRGB(200, 200, 205), "Sidewalk")
-- school building: one big brick cube
local BRICK, CREAM, ROOF = Color3.fromRGB(176, 82, 62), Color3.fromRGB(235, 225, 200), Color3.fromRGB(70, 70, 80)
local CS = 46                    -- cube size
local SZ = -32 - CS / 2          -- cube centre z (front face sits at the back of the yard)
P(Vector3.new(CS, CS, CS), at(0, CS / 2, SZ), BRICK, "School")
P(Vector3.new(CS + 2, 1.5, CS + 2), at(0, CS + 0.75, SZ), ROOF, "RoofTrim")
P(Vector3.new(CS + 0.6, 1.2, CS + 0.6), at(0, 0.6, SZ), Color3.fromRGB(150, 150, 158), "Base")
for _, x in ipairs({ -CS / 2, CS / 2 }) do
	P(Vector3.new(1.6, CS, 1.6), at(x, CS / 2, SZ + CS / 2), CREAM, "Corner")
end
local front = SZ + CS / 2
-- window grid (4 x 4), skipping the middle bottom where the door is
for row = 0, 3 do
	P(Vector3.new(CS, 0.8, 0.8), at(0, 9 + row * 10 - 4.2, front + 0.2), CREAM, "Band")
	for col = 0, 3 do
		local x = -16.5 + col * 11
		if not (row == 0 and (col == 1 or col == 2)) then
			P(Vector3.new(6, 6, 0.4), at(x, 9 + row * 10, front + 0.15), Color3.fromRGB(160, 210, 240), "Window", Enum.Material.Glass)
			P(Vector3.new(6.8, 0.6, 0.9), at(x, 5.7 + row * 10, front + 0.35), CREAM, "Sill")
		end
	end
end
-- door, steps, sign, clock
P(Vector3.new(12, 12, 0.8), at(0, 6, front + 0.3), CREAM, "DoorFrame")
P(Vector3.new(10, 11, 0.6), at(0, 5.5, front + 0.6), Color3.fromRGB(90, 60, 40), "Door")
P(Vector3.new(0.4, 11, 0.7), at(0, 5.5, front + 0.7), Color3.fromRGB(60, 40, 25), "DoorSplit")
P(Vector3.new(16, 0.6, 3), at(0, 0.3, front + 1.6), Color3.fromRGB(170, 170, 178), "Step")
local sign = P(Vector3.new(24, 4, 0.5), at(0, 16, front + 0.4), Color3.fromRGB(40, 70, 140), "Sign")
local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 30; sg.Parent = sign
local sl = Instance.new("TextLabel"); sl.Size = UDim2.fromScale(1, 1); sl.BackgroundTransparency = 1; sl.Text = "BLOXWOOD HIGH"
sl.TextScaled = true; sl.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); sl.TextColor3 = Color3.new(1, 1, 1); sl.Parent = sg
P(Vector3.new(7, 7, 0.5), at(0, CS - 6, front + 0.3), Color3.new(1, 1, 1), "Clock")
P(Vector3.new(0.4, 2.8, 0.3), at(0, CS - 5.2, front + 0.6), Color3.new(0, 0, 0), "ClockHand")
P(Vector3.new(2, 0.4, 0.3), at(0.8, CS - 6, front + 0.6), Color3.new(0, 0, 0), "ClockHand")
-- flagpole + fence + trees
P(Vector3.new(0.6, 30, 0.6), at(-36, 15, -24), Color3.fromRGB(220, 220, 225), "FlagPole")
P(Vector3.new(0.2, 4, 7), at(-36, 27.5, -20.5), Color3.fromRGB(40, 90, 200), "Flag")
for x = -58, 58, 4 do P(Vector3.new(0.5, 4, 0.5), at(x, 2, 27), Color3.fromRGB(150, 150, 160), "FencePost") end
P(Vector3.new(118, 0.4, 0.3), at(0, 3.6, 27), Color3.fromRGB(150, 150, 160), "FenceRail")
for _, x in ipairs({ -70, -64, 66, 74 }) do
	P(Vector3.new(2.4, 10, 2.4), at(x, 5, -20), Color3.fromRGB(105, 70, 45), "Trunk")
	P(Vector3.new(10, 7, 10), at(x, 12, -20), Color3.fromRGB(60, 145, 60), "Leaves")
	P(Vector3.new(7, 5, 7), at(x, 17, -20), Color3.fromRGB(80, 165, 65), "Leaves")
end
-- dumpster (open box + hinged lid)
local D = O + Vector3.new(26, 0, -16)
local GREEN = Color3.fromRGB(45, 120, 70)
P(Vector3.new(11, 0.6, 6.4), CFrame.new(D + Vector3.new(0, 0.9, 0)), Color3.fromRGB(30, 60, 40), "DumpsterFloor")
P(Vector3.new(11, 5.4, 0.5), CFrame.new(D + Vector3.new(0, 3.3, 3)), GREEN, "DumpsterFront")
P(Vector3.new(11, 5.4, 0.5), CFrame.new(D + Vector3.new(0, 3.3, -3)), GREEN, "DumpsterBack")
P(Vector3.new(0.5, 5.4, 6.4), CFrame.new(D + Vector3.new(-5.3, 3.3, 0)), GREEN, "DumpsterSide")
P(Vector3.new(0.5, 5.4, 6.4), CFrame.new(D + Vector3.new(5.3, 3.3, 0)), GREEN, "DumpsterSide")
P(Vector3.new(11.6, 0.5, 0.8), CFrame.new(D + Vector3.new(0, 6, 3.2)), Color3.fromRGB(35, 95, 55), "DumpsterLip")
for _, x in ipairs({ -4.5, 4.5 }) do for _, z in ipairs({ -2.6, 2.6 }) do
	P(Vector3.new(0.8, 1.2, 0.8), CFrame.new(D + Vector3.new(x, 0.6, z)), Color3.fromRGB(25, 25, 28), "Wheel")
end end
for i = 1, 4 do
	P(Vector3.new(2.2, 1.8, 2), CFrame.new(D + Vector3.new(-3.5 + i * 1.6, 2.1, (i % 2 == 0) and 1 or -1)) * CFrame.Angles(0, i, 0.2), Color3.fromRGB(30, 30, 34), "TrashBag")
end
local trashSign = P(Vector3.new(5, 1.6, 0.1), CFrame.new(D + Vector3.new(0, 3.6, 3.3)), GREEN, "TrashLabel")
local tg = Instance.new("SurfaceGui"); tg.Face = Enum.NormalId.Front; tg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; tg.PixelsPerStud = 40; tg.Parent = trashSign
local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "TRASH"; tl.TextScaled = true
tl.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); tl.TextColor3 = Color3.fromRGB(230, 230, 230); tl.Parent = tg
local hinge = CFrame.new(D + Vector3.new(0, 6.1, -3.1))
local lid = P(Vector3.new(11.4, 0.5, 6.6), hinge * CFrame.new(0, 0, 3.3), Color3.fromRGB(35, 100, 60), "Lid")
local lidAngle = 0
local function setLid(a) lidAngle = a; lid.CFrame = hinge * CFrame.Angles(a, 0, 0) * CFrame.new(0, 0, 3.3) end
local dustPart = P(Vector3.new(10, 1, 6), CFrame.new(D + Vector3.new(0, 6.5, 0)), Color3.new(1, 1, 1), "Dust"); dustPart.Transparency = 1
local dust = Instance.new("ParticleEmitter"); dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
dust.Color = ColorSequence.new(Color3.fromRGB(190, 180, 160)); dust.Transparency = NumberSequence.new(0.3, 1)
dust.Size = NumberSequence.new(2, 5); dust.Lifetime = NumberRange.new(0.8, 1.4); dust.Speed = NumberRange.new(5, 10)
dust.SpreadAngle = Vector2.new(180, 30); dust.Rate = 0; dust.Parent = dustPart
scene.Parent = workspace

---------------------------------------------------------------- blocky bully rigs
-- Each rig = 6 body blocks + extra clothing/hair pieces attached to a body block.
local function makeRig(s, look)
	local m = Instance.new("Model"); m.Name = "Bully"
	local parts, extras = {}, {}
	local function body(n, size, col)
		local x = P(size * s, CFrame.new(O), col, n, nil, m); parts[n] = x; return x
	end
	local function extra(on, size, offset, col, mat)
		local x = P(size * s, CFrame.new(O), col, "Detail", mat, m)
		table.insert(extras, { part = x, on = on, offset = CFrame.new(offset.Position * s) * offset.Rotation })
		return x
	end
	local head = body("Head", Vector3.new(1.25, 1.25, 1.25), look.skin)
	body("Torso", Vector3.new(2, 2, 1), look.shirt)
	body("LArm", Vector3.new(1, 2, 1), look.arms or look.shirt)
	body("RArm", Vector3.new(1, 2, 1), look.arms or look.shirt)
	body("LLeg", Vector3.new(1, 2, 1), look.pants)
	body("RLeg", Vector3.new(1, 2, 1), look.pants)
	-- shoes + belt for everyone
	for _, leg in ipairs({ "LLeg", "RLeg" }) do
		extra(leg, Vector3.new(1.06, 0.42, 1.3), CFrame.new(0, -0.82, -0.12), look.shoes)
		extra(leg, Vector3.new(1.08, 0.1, 1.32), CFrame.new(0, -1.02, -0.12), Color3.fromRGB(240, 240, 240))
	end
	extra("Torso", Vector3.new(2.04, 0.25, 1.04), CFrame.new(0, -0.88, 0), Color3.fromRGB(40, 30, 25))
	-- angry face drawn on the front of the head
	local fg = Instance.new("SurfaceGui"); fg.Face = Enum.NormalId.Front; fg.LightInfluence = 0.6; fg.Parent = head
	local function fx(x, y, w, h, rot, col)
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(x, y); f.Size = UDim2.fromScale(w, h)
		f.Rotation = rot or 0; f.BackgroundColor3 = col or Color3.new(0, 0, 0); f.BorderSizePixel = 0; f.Parent = fg
		return f
	end
	if not look.shades then
		for _, side in ipairs({ -1, 1 }) do
			local e = fx(0.5 + side * 0.18, 0.42, 0.1, 0.17); Instance.new("UICorner", e).CornerRadius = UDim.new(1, 0)
			fx(0.5 + side * 0.18, 0.27, 0.22, 0.06, -side * 20) -- angry brows (inner ends low)
		end
	end
	fx(0.53, 0.72, 0.3, 0.06, -10) -- smirk
	fx(0.69, 0.68, 0.08, 0.06, -35)
	-- outfit details
	for _, d in ipairs(look.details or {}) do extra(d[1], d[2], d[3], d[4], d[5]) end
	if look.letter then
		local lg = Instance.new("SurfaceGui"); lg.Face = Enum.NormalId.Front; lg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; lg.PixelsPerStud = 60; lg.Parent = parts.Torso
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(0.42, 0.6); t.Position = UDim2.fromScale(0.52, 0.12)
		t.BackgroundTransparency = 1; t.Text = look.letter; t.TextScaled = true; t.TextColor3 = Color3.new(1, 1, 1)
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.Parent = lg
	end
	m.Parent = scene
	local rig = { parts = parts, s = s, pos = O, dir = Vector3.new(0, 0, 1), la = 0, ra = 0, ll = 0, rl = 0, lean = 0, bob = 0, side = 0 }
	function rig:update()
		local s = self.s
		local root = self.pos + Vector3.new(0, 3 * s + self.bob, 0)
		local r = CFrame.lookAt(root, root + self.dir) * CFrame.Angles(self.lean, 0, 0)
		parts.Torso.CFrame = r
		parts.Head.CFrame = r * CFrame.new(0, 1.625 * s, 0)
		parts.LArm.CFrame = r * CFrame.new(-1.5 * s, 0.9 * s, 0) * CFrame.Angles(self.la, 0, -self.side) * CFrame.new(0, -0.9 * s, 0)
		parts.RArm.CFrame = r * CFrame.new(1.5 * s, 0.9 * s, 0) * CFrame.Angles(self.ra, 0, self.side) * CFrame.new(0, -0.9 * s, 0)
		parts.LLeg.CFrame = r * CFrame.new(-0.5 * s, -1 * s, 0) * CFrame.Angles(self.ll, 0, 0) * CFrame.new(0, -1 * s, 0)
		parts.RLeg.CFrame = r * CFrame.new(0.5 * s, -1 * s, 0) * CFrame.Angles(self.rl, 0, 0) * CFrame.new(0, -1 * s, 0)
		for _, e in ipairs(extras) do e.part.CFrame = parts[e.on].CFrame * e.offset end
	end
	rig:update()
	return rig
end

local V, C = Vector3.new, CFrame.new
-- Bully 1: red letterman jacket, backwards cap
local b1 = makeRig(1.35, {
	skin = Color3.fromRGB(234, 184, 146), shirt = Color3.fromRGB(190, 35, 45), pants = Color3.fromRGB(40, 50, 80),
	shoes = Color3.fromRGB(245, 245, 245), letter = "B",
	details = {
		{ "LArm", V(1.04, 0.22, 1.04), C(0, 0.25, 0), Color3.fromRGB(245, 245, 245) },
		{ "RArm", V(1.04, 0.22, 1.04), C(0, 0.25, 0), Color3.fromRGB(245, 245, 245) },
		{ "LArm", V(1.02, 0.35, 1.02), C(0, -0.82, 0), Color3.fromRGB(234, 184, 146) },
		{ "RArm", V(1.02, 0.35, 1.02), C(0, -0.82, 0), Color3.fromRGB(234, 184, 146) },
		{ "Torso", V(1.1, 0.3, 1.06), C(0, 0.88, 0), Color3.fromRGB(245, 245, 245) },
		{ "Head", V(1.32, 0.42, 1.32), C(0, 0.72, 0), Color3.fromRGB(25, 25, 30) },
		{ "Head", V(1.1, 0.12, 0.7), C(0, 0.58, 0.9), Color3.fromRGB(25, 25, 30) },
	},
})
-- Bully 2: blue hoodie, hood down, spiky hair
local b2 = makeRig(1.4, {
	skin = Color3.fromRGB(160, 110, 80), shirt = Color3.fromRGB(45, 80, 170), pants = Color3.fromRGB(105, 108, 118),
	shoes = Color3.fromRGB(30, 30, 34),
	details = {
		{ "Head", V(1.2, 1.0, 0.45), C(0, -0.25, 0.75), Color3.fromRGB(38, 68, 150) },
		{ "Torso", V(1.3, 0.55, 0.06), C(0, -0.4, -0.52), Color3.fromRGB(38, 68, 150) },
		{ "Torso", V(0.08, 0.6, 0.06), C(-0.25, 0.55, -0.52), Color3.fromRGB(235, 235, 235) },
		{ "Torso", V(0.08, 0.6, 0.06), C(0.25, 0.55, -0.52), Color3.fromRGB(235, 235, 235) },
		{ "Head", V(1.28, 0.3, 1.28), C(0, 0.72, 0), Color3.fromRGB(45, 30, 20) },
		{ "Head", V(0.35, 0.45, 0.35), C(-0.35, 0.95, 0) * CFrame.Angles(0, 0, 0.4), Color3.fromRGB(45, 30, 20) },
		{ "Head", V(0.35, 0.5, 0.35), C(0, 1.0, 0.1), Color3.fromRGB(45, 30, 20) },
		{ "Head", V(0.35, 0.45, 0.35), C(0.35, 0.95, 0) * CFrame.Angles(0, 0, -0.4), Color3.fromRGB(45, 30, 20) },
	},
})
-- Bully 3: buzzcut, shades, gold chain, tank top and shorts
local b3 = makeRig(1.3, {
	skin = Color3.fromRGB(245, 205, 170), shirt = Color3.fromRGB(60, 140, 60), arms = Color3.fromRGB(245, 205, 170),
	pants = Color3.fromRGB(245, 205, 170), shoes = Color3.fromRGB(200, 40, 40), shades = true,
	details = {
		{ "Head", V(1.27, 0.2, 1.27), C(0, 0.62, 0), Color3.fromRGB(30, 25, 22) },
		{ "Head", V(1.1, 0.24, 0.08), C(0, 0.1, -0.64), Color3.fromRGB(15, 15, 18), Enum.Material.Glass },
		{ "Head", V(1.3, 0.08, 0.08), C(0, 0.18, -0.64), Color3.fromRGB(15, 15, 18) },
		{ "Torso", V(1.1, 0.12, 0.06), C(0, 0.55, -0.52), Color3.fromRGB(240, 200, 60), Enum.Material.Neon },
		{ "Torso", V(0.3, 0.3, 0.08), C(0, 0.35, -0.53), Color3.fromRGB(240, 200, 60), Enum.Material.Neon },
		{ "LLeg", V(1.04, 1.05, 1.04), C(0, 0.5, 0), Color3.fromRGB(110, 80, 50) },
		{ "RLeg", V(1.04, 1.05, 1.04), C(0, 0.5, 0), Color3.fromRGB(110, 80, 50) },
		{ "LArm", V(1.04, 0.5, 1.04), C(0, 0.75, 0), Color3.fromRGB(60, 140, 60) },
		{ "RArm", V(1.04, 0.5, 1.04), C(0, 0.75, 0), Color3.fromRGB(60, 140, 60) },
	},
})
local bullies = { b1, b2, b3 }

local function walk(rig, to, dur, faceTo)
	local from = rig.pos
	local d = (to - from) * Vector3.new(1, 0, 1)
	if d.Magnitude > 0.05 then rig.dir = d.Unit end
	run(dur, function(a)
		rig.pos = from:Lerp(to, a)
		local sw = math.sin(a * dur * 9) * 0.6 * (a < 1 and 1 or 0)
		rig.ll, rig.rl, rig.la, rig.ra = sw, -sw, -sw * 0.8, sw * 0.8
		rig.bob = math.abs(math.sin(a * dur * 9)) * 0.15
		rig:update()
	end)
	rig.ll, rig.rl, rig.la, rig.ra, rig.bob = 0, 0, 0, 0, 0
	if faceTo then rig.dir = ((faceTo - rig.pos) * Vector3.new(1, 0, 1)).Unit end
	rig:update()
end
local function laugh(rig, dur)
	run(dur, function(a)
		local t = a * dur
		rig.lean = 0.25 + math.sin(t * 18) * 0.06
		rig.bob = math.abs(math.sin(t * 18)) * 0.12
		rig.la, rig.ra, rig.side = -0.5, -0.5, 0.15
		rig:update()
	end)
	rig.lean, rig.bob, rig.la, rig.ra, rig.side = 0, 0, 0, 0, 0
	rig:update()
end

-- dialogue box (screen space, so it's always visible no matter where the camera is)
local dlg = Instance.new("Frame"); dlg.Name = "Dialogue"; dlg.AnchorPoint = Vector2.new(0.5, 1)
dlg.Position = UDim2.new(0.5, 0, 0.9, -12); dlg.Size = UDim2.new(0.62, 0, 0.12, 0); dlg.BackgroundColor3 = Color3.new(1, 1, 1)
dlg.ZIndex = 48; dlg.Visible = false; dlg.Parent = gui
Instance.new("UICorner", dlg).CornerRadius = UDim.new(0, 16)
local dStroke = Instance.new("UIStroke"); dStroke.Thickness = 3; dStroke.Color = Color3.fromRGB(30, 30, 30); dStroke.Parent = dlg
local dlgSize = Instance.new("UISizeConstraint"); dlgSize.MinSize = Vector2.new(320, 70); dlgSize.MaxSize = Vector2.new(760, 120); dlgSize.Parent = dlg
local nameTag = Instance.new("TextLabel"); nameTag.AnchorPoint = Vector2.new(0, 0.5); nameTag.Position = UDim2.new(0, 18, 0, 0)
nameTag.Size = UDim2.fromOffset(150, 30); nameTag.AutomaticSize = Enum.AutomaticSize.X; nameTag.ZIndex = 49
nameTag.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); nameTag.TextSize = 20; nameTag.TextColor3 = Color3.new(1, 1, 1)
nameTag.Parent = dlg
Instance.new("UICorner", nameTag).CornerRadius = UDim.new(0, 8)
local ntPad = Instance.new("UIPadding"); ntPad.PaddingLeft = UDim.new(0, 12); ntPad.PaddingRight = UDim.new(0, 12); ntPad.Parent = nameTag
local ntStroke = Instance.new("UIStroke"); ntStroke.Thickness = 2; ntStroke.Color = Color3.fromRGB(30, 30, 30); ntStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; ntStroke.Parent = nameTag
local line = Instance.new("TextLabel"); line.Position = UDim2.new(0, 20, 0, 18); line.Size = UDim2.new(1, -40, 1, -26)
line.BackgroundTransparency = 1; line.TextScaled = true; line.TextXAlignment = Enum.TextXAlignment.Left; line.ZIndex = 49
line.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); line.TextColor3 = Color3.fromRGB(25, 25, 25); line.Text = ""; line.Parent = dlg
local lineMax = Instance.new("UITextSizeConstraint"); lineMax.MaxTextSize = 30; lineMax.Parent = line

local speakers = {} -- [head part] = {name, colour}; filled in once the characters exist
local function say(part, text, hold)
	if not playing then return end
	local who = speakers[part] or { "???", Color3.fromRGB(90, 90, 90) }
	nameTag.Text = who[1]
	nameTag.BackgroundColor3 = who[2]
	line.Text = ""
	dlg.Visible = true
	typeText(line, text, 0.03)
	task.wait(hold or 1.2)
	dlg.Visible = false
end

---------------------------------------------------------------- "you": a small copy of your avatar
local char = player.Character or player.CharacterAdded:Wait()
char:WaitForChild("HumanoidRootPart")
pcall(function() if not player:HasAppearanceLoaded() then player.CharacterAppearanceLoaded:Wait() end end)
task.wait(0.2)
char.Archivable = true
local me = char:Clone()
char.Archivable = false
for _, d in ipairs(me:GetDescendants()) do
	if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("Sound") then d:Destroy()
	elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end
end
local mh = me:FindFirstChildOfClass("Humanoid")
if mh then mh.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
me.Parent = scene
pcall(function() me:ScaleTo(me:GetScale() * 0.6) end)
-- let the limbs move: only the root stays anchored, joints (Motor6Ds) drive the rest
local meRoot = me:FindFirstChild("HumanoidRootPart")
for _, d in ipairs(me:GetDescendants()) do
	if d:IsA("BasePart") and d ~= meRoot then d.Anchored = false; d.Massless = true end
end
local meAnimator
local meTracks = {}
if mh then
	pcall(function() mh.EvaluateStateMachine = false end)
	meAnimator = mh:FindFirstChildOfClass("Animator") or Instance.new("Animator", mh)
	local ids = (mh.RigType == Enum.HumanoidRigType.R6)
		and { walk = "rbxassetid://180426354", idle = "rbxassetid://180435571" }
		or { walk = "rbxassetid://507777826", idle = "rbxassetid://507766388" }
	for k, id in pairs(ids) do
		local anim = Instance.new("Animation"); anim.AnimationId = id
		local ok, track = pcall(function() return meAnimator:LoadAnimation(anim) end)
		if ok and track then track.Looped = true; meTracks[k] = track end
	end
end
local function meAnim(kind, speed)
	for k, t in pairs(meTracks) do if k ~= kind and t.IsPlaying then t:Stop(0.2) end end
	local t = meTracks[kind]
	if t then
		if not t.IsPlaying then t:Play(0.2) end
		t:AdjustSpeed(speed or 1)
	end
end
meAnim("idle")
local meHead = me:FindFirstChild("Head") or me:FindFirstChildWhichIsA("BasePart")
local _, meSize = me:GetBoundingBox()
local meH = meSize.Y
local restBox = me:GetBoundingBox()
local pivotOffset = restBox:ToObjectSpace(me:GetPivot()) -- measured once, so animated limbs don't cause jitter
local function placeMe(feetPos, dir, tilt)
	if not playing then return end
	local cf = CFrame.lookAt(feetPos, feetPos + dir) * CFrame.new(0, meH / 2, 0) * (tilt or CFrame.new())
	me:PivotTo(cf * pivotOffset)
end
-- banana peel for later
-- the swirly pile hat you come out of the bin wearing (welded to your head so it follows the animations)
local swirl = Instance.new("Model"); swirl.Name = "SwirlHat"; swirl.Parent = me
local swirlParts = {}
local swirlOn = false
local function showSwirl()
	if swirlOn or not meHead then return end
	swirlOn = true
	local h = meHead.Size.Y
	local top = meHead.CFrame * CFrame.new(0, h / 2, 0)
	local DARK = Color3.fromRGB(44, 40, 42)
	local tiers = { { 0.62, 0.24, 0 }, { 0.5, 0.22, 0.04 }, { 0.38, 0.2, -0.03 }, { 0.26, 0.18, 0.03 } }
	local y = 0
	for i, t in ipairs(tiers) do
		local d, th, off = t[1] * h * 1.6, t[2] * h, t[3] * h
		local p = Instance.new("Part"); p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(th, d, d)
		p.CFrame = top * CFrame.new(off, y + th / 2, -off) * CFrame.Angles(0, 0, math.pi / 2)
		p.Color = DARK:Lerp(Color3.fromRGB(70, 64, 66), (i % 2) * 0.35)
		p.Material = Enum.Material.SmoothPlastic; p.Reflectance = 0.06
		table.insert(swirlParts, p)
		y += th * 0.85
	end
	-- curled tip
	local tip = Instance.new("Part"); tip.Size = Vector3.new(0.16 * h, 0.32 * h, 0.16 * h)
	tip.CFrame = top * CFrame.new(0.04 * h, y + 0.12 * h, 0) * CFrame.Angles(0, 0, -0.55)
	tip.Color = DARK; tip.Material = Enum.Material.SmoothPlastic; tip.Reflectance = 0.06
	table.insert(swirlParts, tip)
	for _, p in ipairs(swirlParts) do
		p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = swirl
		local w = Instance.new("WeldConstraint"); w.Part0 = meHead; w.Part1 = p; w.Parent = p
	end
	-- twinkles
	local tw = Instance.new("ParticleEmitter"); tw.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	tw.LightEmission = 1; tw.Color = ColorSequence.new(Color3.fromRGB(255, 230, 220), Color3.fromRGB(200, 255, 200))
	tw.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35 * h), NumberSequenceKeypoint.new(1, 0) })
	tw.Lifetime = NumberRange.new(0.5, 0.8); tw.Rate = 4; tw.Speed = NumberRange.new(0); tw.Rotation = NumberRange.new(0, 90)
	tw.Parent = swirlParts[1]
end
speakers[b1.parts.Head] = { "Bully 1", Color3.fromRGB(200, 40, 45) }
speakers[b2.parts.Head] = { "Bully 2", Color3.fromRGB(45, 80, 170) }
speakers[b3.parts.Head] = { "Bully 3", Color3.fromRGB(60, 140, 60) }
speakers[meHead] = { player.DisplayName, Color3.fromRGB(240, 160, 40) }

---------------------------------------------------------------- park the real character + hide the game UI
local hrp = char:FindFirstChild("HumanoidRootPart")
local wasAnchored = hrp.Anchored
hrp.Anchored = true
local rollUI = player.PlayerGui:FindFirstChild("HeightRollUI")
if rollUI then rollUI.Enabled = false end
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
camera.CameraType = Enum.CameraType.Scriptable
local tint = Instance.new("ColorCorrectionEffect"); tint.Name = "IntroTint"; tint.Parent = Lighting

---------------------------------------------------------------- cleanup (used by both the ending and Skip)
local finished = false
local function finish()
	if finished then return end
	finished = true
	playing = false
	for _, c in ipairs(conns) do c:Disconnect() end
	tween(black, 0.3, { BackgroundTransparency = 0 })
	task.wait(0.35)
	if camTween then camTween:Cancel(); camTween = nil end
	scene:Destroy()
	tint:Destroy()
	hrp.Anchored = wasAnchored
	camera.CameraType = Enum.CameraType.Custom
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	if rollUI then rollUI.Enabled = true end
	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true) end)
	IntroDone:FireServer()
	for _, o in ipairs({ subtitle, title, tagline, skip, barTop, barBot, dlg }) do o.Visible = false end
	tween(black, 0.8, { BackgroundTransparency = 1 })
	task.delay(1, function() gui:Destroy() end)
end

---------------------------------------------------------------- THE SCENE
local function story()
	-- starting positions
	local mePos = O + Vector3.new(-34, 0, 6)
	placeMe(mePos, Vector3.new(1, 0, 0))
	b1.pos, b2.pos, b3.pos = O + Vector3.new(14, 0, -6), O + Vector3.new(18, 0, -2), O + Vector3.new(11, 0, -1)
	b1.dir, b2.dir, b3.dir = Vector3.new(1, 0, 0), Vector3.new(-1, 0, -0.3).Unit, Vector3.new(0.3, 0, -1).Unit
	for _, b in ipairs(bullies) do b:update() end
	setLid(0)

	-- 1. establishing shot
	camTo(O + Vector3.new(-50, 30, 60), O + Vector3.new(0, 10, -20), 0)
	tween(black, 1.2, { BackgroundTransparency = 1 })
	camTo(O + Vector3.new(-30, 16, 46), O + Vector3.new(-6, 6, -10), 4)
	task.spawn(typeText, subtitle, "First day at a new school...", 0.05)
	task.wait(1.4)
	-- you walk in
	meAnim("walk", 0.9)
	local walkTo = O + Vector3.new(-6, 0, 6)
	task.spawn(function()
		run(4.2, function(a)
			local p = mePos:Lerp(walkTo, a)
			placeMe(p, Vector3.new(1, 0, 0)); if a >= 1 then meAnim("idle") end
		end)
	end)
	task.wait(1.6)
	camTo(walkTo + Vector3.new(-6, 4, 16), walkTo + Vector3.new(4, 2, 0), 2.6)
	task.wait(2.6)
	subtitle.Text = ""

	-- 2. the bullies notice
	task.spawn(walk, b1, O + Vector3.new(0, 0, 4), 1.4, walkTo)
	task.spawn(walk, b2, O + Vector3.new(1, 0, 9), 1.6, walkTo)
	walk(b3, O + Vector3.new(-1, 0, 0), 1.5, walkTo)
	placeMe(walkTo, Vector3.new(1, 0, 0))
	-- low angle from behind you, looking up at them
	camTo(walkTo + Vector3.new(-5, 1.2, 3.5), O + Vector3.new(1, 5.5, 4), 0.8)
	task.wait(0.6)
	say(b1.parts.Head, "Well well... look who it is.", 0.8)
	task.spawn(laugh, b3, 1.4)
	say(b2.parts.Head, "Hey shorty! Can you even see over the lunch table?", 1)
	task.spawn(laugh, b1, 1.4); task.spawn(laugh, b2, 1.4)
	say(b3.parts.Head, "You're so tiny I almost stepped on you!", 1)
	-- close-up on you
	camTo(walkTo + Vector3.new(4.5, meH * 0.7, 2.5), walkTo + Vector3.new(0, meH * 0.75, 0), 0.6)
	task.wait(0.4)
	say(meHead, "P-please... just leave me alone...", 1, meH * 0.6 + 1)

	-- 3. into the trash
	camTo(O + Vector3.new(4, 9, 30), O + Vector3.new(12, 3, -6), 1.2)
	say(b1.parts.Head, "You know where small stuff goes? In the TRASH!", 0.6)
	-- grab
	task.spawn(walk, b1, walkTo + Vector3.new(0, 0, -2.6), 0.6, walkTo)
	walk(b2, walkTo + Vector3.new(0, 0, 2.6), 0.6, walkTo)
	for _, b in ipairs({ b1, b2 }) do b.la, b.ra = 1.4, 1.4; b:update() end
	-- open the lid while they carry you over
	task.spawn(function() run(0.8, function(a) setLid(-1.9 * ease(a)) end) end)
	local carryFrom, carryTo = walkTo, D + Vector3.new(0, 0, 8)
	meAnim("walk", 2.4) -- legs flailing while carried
	run(2.2, function(a)
		local p = carryFrom:Lerp(carryTo, ease(a))
		local kick = math.sin(a * 40) * 0.25
		placeMe(p + Vector3.new(0, 3 + math.sin(a * 20) * 0.2, 0), Vector3.new(1, 0, 0), CFrame.Angles(0, 0, kick))
		local sw = math.sin(a * 22) * 0.5
		b1.pos = p + Vector3.new(0, 0, -2.6); b2.pos = p + Vector3.new(0, 0, 2.6)
		b1.dir, b2.dir = Vector3.new(0, 0, 1), Vector3.new(0, 0, -1)
		b1.ll, b1.rl, b2.ll, b2.rl = sw, -sw, -sw, sw
		b1:update(); b2:update()
	end)
	b3.dir = ((D - b3.pos) * Vector3.new(1, 0, 1)).Unit; b3:update()
	-- the toss
	camTo(D + Vector3.new(-14, 7, 16), D + Vector3.new(0, 4, 0), 0.6)
	local tossFrom = carryTo + Vector3.new(0, 3, 0)
	local tossTo = D + Vector3.new(0, 1.2, 0)
	run(0.8, function(a)
		local p = tossFrom:Lerp(tossTo, a) + Vector3.new(0, math.sin(a * math.pi) * 7, 0)
		placeMe(p, Vector3.new(1, 0, 0), CFrame.Angles(a * math.pi * 2.5, 0, 0))
	end)
	placeMe(D + Vector3.new(0, -10, 0), Vector3.new(1, 0, 0)) -- out of sight inside
	meAnim("idle")
	-- SLAM
	run(0.18, function(a) setLid(-1.9 * (1 - a)) end)
	dust:Emit(40)
	for i = 1, 8 do
		if not playing then break end
		camera.CFrame = camera.CFrame * CFrame.new(math.random(-10, 10) / 25, math.random(-10, 10) / 25, 0)
		task.wait(0.03)
	end

	-- 4. they leave laughing
	for _, b in ipairs({ b1, b2 }) do b.la, b.ra = 0, 0; b:update() end
	task.spawn(laugh, b1, 1.6); task.spawn(laugh, b2, 1.6)
	say(b3.parts.Head, "HAHAHA! See ya, shrimp!", 0.8)
	task.spawn(walk, b1, O + Vector3.new(70, 0, 10), 3)
	task.spawn(walk, b2, O + Vector3.new(74, 0, 4), 3.2)
	task.spawn(walk, b3, O + Vector3.new(72, 0, 14), 3.1)
	tween(tint, 2, { Saturation = -0.6, Brightness = -0.1 })
	camTo(D + Vector3.new(-6, 5, 13), D + Vector3.new(0, 4, 0), 3)
	task.spawn(typeText, subtitle, "...", 0.4)
	task.wait(3)
	subtitle.Text = ""

	-- 5. rising from the trash
	run(1.4, function(a) setLid(-1.2 * ease(a) + math.sin(a * 30) * 0.03) end)
	local inside = D + Vector3.new(0, 1, 0)
	local outTop = D + Vector3.new(0, 4.6, 0.8)
	run(1.6, function(a)
		placeMe(inside:Lerp(outTop, ease(a)), Vector3.new(0, 0, 1))
		showSwirl()
	end)
	camTo(outTop + Vector3.new(0, meH * 0.75, 7), outTop + Vector3.new(0, meH * 0.75, 0), 1)
	task.wait(0.8)
	say(meHead, "...", 0.8, meH * 0.6 + 1)
	say(meHead, "I'll show them. I'll show ALL of them.", 0.9, meH * 0.6 + 1)
	-- dramatic push-in, red tint
	tween(tint, 1.2, { Saturation = 0.2, TintColor = Color3.fromRGB(255, 150, 140), Contrast = 0.25, Brightness = 0 })
	camTo(outTop + Vector3.new(0, meH * 0.8, 3.2), meHead.Position, 1.6)
	task.wait(0.6)
	say(meHead, "One day... I'll be TALLER than ALL of them!", 1.4, meH * 0.6 + 1)

	-- 6. title
	flash.BackgroundTransparency = 0
	tween(flash, 1.4, { BackgroundTransparency = 1 })
	tween(black, 0.3, { BackgroundTransparency = 0.35 })
	title.Size = UDim2.new(1.2, 0, 0.3, 0)
	TweenService:Create(title, TweenInfo.new(0.6, Enum.EasingStyle.Back), { Size = UDim2.new(0.8, 0, 0.2, 0), TextTransparency = 0 }):Play()
	tween(tStroke, 0.6, { Transparency = 0 })
	task.wait(0.7)
	tween(tagline, 0.6, { TextTransparency = 0 })
	task.wait(2.6)
end

-- don't start the story under the loading screen (ReplicatedFirst.LoadingScreen sets this when it has faded)
do
	local waited = 0
	while not player:GetAttribute("LoadingScreenDone") and waited < 45 do waited += task.wait(0.1) end
end

-- Anyone can skip the intro with the Skip button, right from the start. (In Studio you can also press K.)
skip.BackgroundTransparency = 0.2; skip.TextTransparency = 0; skStroke.Transparency = 0.4
skip.Visible = true
skip.Activated:Connect(function() task.spawn(finish) end)
if RunService:IsStudio() then
	game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.K then task.spawn(finish) end
	end)
end
local ok, err = pcall(story)
if not ok then warn("Intro cutscene error: " .. tostring(err)) end
finish()
