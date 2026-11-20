-- ROLL FOR A HEIGHT - cinematic loading screen (LocalScript in ReplicatedFirst, so it shows the moment you join).
-- Dark black/burgundy background, a red circular height emblem, and the title as chunky 3D letters inside a
-- ViewportFrame: every letter is its own model with its own sine-wave float (each one a different phase, so a
-- slow wave runs across the title). A small blocky character with a blue glow stands on the "A" and rides it.
-- The thin metallic bar follows real progress: game loaded -> assets preloaded in batches -> your character
-- and avatar -> the island streamed in. "Skip Loading" only works once the essentials are ready.
-- When it fades out it sets the LocalPlayer attribute "LoadingScreenDone", which the intro waits for.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
ReplicatedFirst:RemoveDefaultLoadingScreen()

local TITLE = "ROLL FOR A HEIGHT"
local MIN_TIME, MAX_TIME = 4, 40
local rgb = Color3.fromRGB
local FRONT, SIDE, HIGHLIGHT = rgb(242, 242, 242), rgb(119, 119, 119), rgb(255, 255, 255)
local RED, BLUE = rgb(220, 40, 52), rgb(40, 150, 255)
local BODY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
local TIP_FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local TIPS = {
	"Roll your height, grow stronger, and reach heights nobody else can.",
	"Keep rolling to discover your true height.",
	"The taller you become, the further you can reach.",
	"Train, roll and climb your way to the top.",
	"Can you become the tallest player?",
	"Every roll brings you closer to the top.",
}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) return new("UICorner", { CornerRadius = r or UDim.new(1, 0) }, o) end
local function tween(o, t, props, style)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Sine), props)
	tw:Play(); return tw
end

---------------------------------------------------------------- layers
local gui = new("ScreenGui", { Name = "LoadingScreen", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.None })
local back = new("CanvasGroup", { Name = "Background", Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(6, 4, 6), BorderSizePixel = 0, ZIndex = 1 }, gui)
local vp = new("ViewportFrame", { Name = "TitleViewport", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2,
	Ambient = rgb(120, 112, 118), LightColor = rgb(255, 248, 244), LightDirection = Vector3.new(-0.35, -1, -0.55) }, gui)
local front = new("CanvasGroup", { Name = "Interface", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, gui)
gui.Parent = player:WaitForChild("PlayerGui")

---------------------------------------------------------------- background: black, burgundy glow, faint shapes, motes
local glowA = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(1.3, 1.1),
	BackgroundColor3 = rgb(92, 10, 24), BorderSizePixel = 0 }, back)
corner(glowA, UDim.new(0.5, 0))
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, glowA)
local shade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(0, 0, 0), BorderSizePixel = 0 }, back)
new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.45, 1),
	NumberSequenceKeypoint.new(0.75, 0.9), NumberSequenceKeypoint.new(1, 0.15) }) }, shade)
-- faint geometric outlines turning very slowly
local shapes = {}
for i, s in ipairs({ { 0.16, 0.24, 0.32, 18 }, { 0.84, 0.3, 0.26, -12 }, { 0.72, 0.78, 0.36, 30 }, { 0.26, 0.8, 0.22, -25 } }) do
	local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(s[1], s[2]), Size = UDim2.fromScale(s[3], s[3]),
		SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, Rotation = s[4] }, back)
	new("UIStroke", { Color = rgb(150, 30, 45), Thickness = 1, Transparency = 0.82 }, f)
	table.insert(shapes, { f = f, rot = s[4], speed = (i % 2 == 0 and -1 or 1) * 2.5 })
end
local motes = {}
local rnd = Random.new(4)
for i = 1, 26 do
	local m = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = rgb(255, 170, 170), BorderSizePixel = 0,
		BackgroundTransparency = 0.7 }, back)
	table.insert(motes, { f = m, x = rnd:NextNumber(), y = rnd:NextNumber(), speed = rnd:NextNumber(0.006, 0.018), phase = rnd:NextNumber(0, 6.3) })
end
---------------------------------------------------------------- the 3D title: one model per letter
local G = {
	R = { "#### ", "#   #", "#   #", "#### ", "# #  ", "#  # ", "#   #" },
	O = { " ### ", "#   #", "#   #", "#   #", "#   #", "#   #", " ### " },
	L = { "#    ", "#    ", "#    ", "#    ", "#    ", "#    ", "#####" },
	F = { "#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#    " },
	A = { " ### ", "#   #", "#   #", "#####", "#   #", "#   #", "#   #" },
	H = { "#   #", "#   #", "#   #", "#####", "#   #", "#   #", "#   #" },
	E = { "#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#####" },
	I = { "#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "#####" },
	G = { " ####", "#    ", "#    ", "#  ##", "#   #", "#   #", " ####" },
	T = { "#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  " },
}
local CW, CH, DEPTH = 1, 1.3, 2.6 -- cell width / height and letter thickness (studs)
local world = new("WorldModel", {}, vp)
local function block(parent, size, cf, color)
	return new("Part", { Anchored = true, CanCollide = false, Size = size, CFrame = cf, Color = color, Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, parent)
end
-- lay out the letters on one line, centred on x = 0
local layout, cursor = {}, 0
for ch in TITLE:gmatch(".") do
	if ch == " " then cursor += 3 * CW else table.insert(layout, { ch = ch, x = cursor }); cursor += 6 * CW end
end
local titleW = cursor - CW
local letters = {}
for i, l in ipairs(layout) do
	local m = new("Model", { Name = "Letter_" .. i .. "_" .. l.ch }, world)
	local cx = l.x - titleW / 2 + 2.5 * CW
	for row, line in ipairs(G[l.ch]) do
		-- merge runs of filled cells so each row is a few chunky bars
		local col = 1
		while col <= 5 do
			if line:sub(col, col) == "#" then
				local s = col
				while col <= 5 and line:sub(col, col) == "#" do col += 1 end
				local n = col - s
				local x = (s - 1 + n / 2) * CW - 2.5 * CW
				local y = (7 - row + 0.5) * CH
				block(m, Vector3.new(n * CW, CH, DEPTH), CFrame.new(x, y, -DEPTH / 2), SIDE)                     -- extruded body
				block(m, Vector3.new(n * CW, CH, 0.12), CFrame.new(x, y, 0.06), FRONT)                          -- white face (solid, no seams)
				if row == 1 or G[l.ch][row - 1]:sub(s, col - 1):find(" ") then
					block(m, Vector3.new(n * CW - 0.1, 0.06, DEPTH * 0.6), CFrame.new(x, y + CH / 2 + 0.02, -DEPTH * 0.3), HIGHLIGHT) -- lit top edge
				end
			else
				col += 1
			end
		end
	end
	m.WorldPivot = CFrame.new()
	local base = CFrame.new(cx, 0, 0)
	m:PivotTo(base)
	table.insert(letters, { m = m, base = base, ch = l.ch, phase = (i - 1) * 0.7, period = 3.6 + (i % 4) * 0.35 })
end
local titleH = 7 * CH


---------------------------------------------------------------- the character standing on the "A"
local standOn
for _, l in ipairs(letters) do if l.ch == "A" then standOn = l end end
local hero = new("Model", { Name = "Character" }, world)
local S = 0.62 -- small next to the letters
local SKIN, SHIRT, PANTS = rgb(245, 205, 150), rgb(40, 120, 230), rgb(30, 36, 60)
local parts = {
	legL = block(hero, Vector3.new(1, 2, 1) * S, CFrame.new(), PANTS), legR = block(hero, Vector3.new(1, 2, 1) * S, CFrame.new(), PANTS),
	torso = block(hero, Vector3.new(2, 2, 1) * S, CFrame.new(), SHIRT),
	armL = block(hero, Vector3.new(1, 2, 1) * S, CFrame.new(), SKIN), armR = block(hero, Vector3.new(1, 2, 1) * S, CFrame.new(), SKIN),
	head = block(hero, Vector3.new(1.2, 1.2, 1.2) * S, CFrame.new(), SKIN),
}
-- blue accent: a glowing ring at the feet and a stripe on the shirt
local ring = block(hero, Vector3.new(3.4, 0.08, 3.4) * S, CFrame.new(), BLUE); ring.Material = Enum.Material.Neon; ring.Transparency = 0.35
local stripe = block(hero, Vector3.new(2.02, 0.35, 1.02) * S, CFrame.new(), rgb(120, 200, 255)); stripe.Material = Enum.Material.Neon
local eyes = { block(hero, Vector3.new(0.16, 0.24, 0.05) * S, CFrame.new(), rgb(25, 25, 30)), block(hero, Vector3.new(0.16, 0.24, 0.05) * S, CFrame.new(), rgb(25, 25, 30)) }
local function placeHero(t)
	if not standOn then return end
	-- stand on the top bar of the A, riding its float
	local top = standOn.m:GetPivot() * CFrame.new(0, titleH, -DEPTH * 0.5)
	local breathe = math.sin(t * 2.2) * 0.04 * S
	local sway = math.sin(t * 1.3) * 0.06
	local hip = top * CFrame.new(0, 2 * S, 0)
	parts.legL.CFrame = hip * CFrame.new(-0.5 * S, -1 * S, 0)
	parts.legR.CFrame = hip * CFrame.new(0.5 * S, -1 * S, 0)
	parts.torso.CFrame = hip * CFrame.new(0, 1 * S + breathe, 0)
	stripe.CFrame = parts.torso.CFrame * CFrame.new(0, 0.2 * S, 0)
	local shoulder = hip * CFrame.new(0, 2 * S + breathe, 0)
	parts.armL.CFrame = shoulder * CFrame.new(-1.5 * S, 0, 0) * CFrame.Angles(0, 0, -sway) * CFrame.new(0, -1 * S, 0)
	parts.armR.CFrame = shoulder * CFrame.new(1.5 * S, 0, 0) * CFrame.Angles(0, 0, sway) * CFrame.new(0, -1 * S, 0)
	parts.head.CFrame = hip * CFrame.new(0, 2.6 * S + breathe * 1.4, 0) * CFrame.Angles(0, math.sin(t * 0.7) * 0.15, 0)
	eyes[1].CFrame = parts.head.CFrame * CFrame.new(-0.22 * S, 0.1 * S, 0.61 * S)
	eyes[2].CFrame = parts.head.CFrame * CFrame.new(0.22 * S, 0.1 * S, 0.61 * S)
	ring.CFrame = top * CFrame.new(0, 0.05, 0)
	ring.Transparency = 0.35 + 0.25 * math.sin(t * 2.5)
end
---------------------------------------------------------------- camera: fit the title to ~74% of the width, slight angle from below-left
local cam = new("Camera", { FieldOfView = 26 }, vp)
vp.CurrentCamera = cam
local LOGO_SHIFT = 0.07 -- the title sits a little right of centre to leave room for the logo
local fitted = false
local function fitCamera()
	local size = vp.AbsoluteSize
	if size.X < 2 or size.Y < 2 then return end
	fitted = true
	local aspect = size.X / size.Y
	local vfov = math.rad(cam.FieldOfView)
	local hfov = 2 * math.atan(math.tan(vfov / 2) * aspect)
	local widthShare = aspect < 1.4 and 0.66 or 0.72 -- a bit less on squarer screens (tablets) so the logo still fits
	local dist = (titleW / widthShare / 2) / math.tan(hfov / 2)
	-- aim so the title sits just above the vertical centre and a little right of centre
	local shiftX = -LOGO_SHIFT * (titleW / widthShare)
	local target = Vector3.new(shiftX, titleH * 0.5 - math.tan(vfov / 2) * dist * 0.12, 0)
	-- from a little above and to the left, so the grey sides and lit tops of the letters show
	cam.CFrame = CFrame.lookAt(target + Vector3.new(-dist * 0.2, dist * 0.16, dist), target)
end
vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitCamera)
fitCamera()
task.defer(fitCamera) -- the screen may not have a size yet on the very first frame

---------------------------------------------------------------- the red height emblem, left of the title
local logo = new("Frame", { Name = "Logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.1, 0.4), Size = UDim2.fromScale(0.2, 0.2),
	SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, ZIndex = 5 }, front)
local logoGlow = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.5, 1.5),
	BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 4 }, logo)
corner(logoGlow)
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1) }) }, logoGlow)
local outer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(14, 6, 8), BackgroundTransparency = 0.2, ZIndex = 5 }, logo)
corner(outer)
local outerStroke = new("UIStroke", { Color = RED, Thickness = 3 }, outer)
local inner = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.56, 0.56), BackgroundTransparency = 1, ZIndex = 6 }, logo)
corner(inner)
new("UIStroke", { Color = rgb(240, 240, 240), Thickness = 2, Transparency = 0.15 }, inner)
-- the vertical measuring rule with ticks, and an arrow pointing up
local rule = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.03, 0.62),
	BackgroundColor3 = rgb(245, 245, 245), BorderSizePixel = 0, ZIndex = 7 }, logo)
for k = 0, 6 do
	local long = k % 3 == 0
	new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.5, 0.25 + k * 0.095), Size = UDim2.fromScale(long and 0.12 or 0.07, 0.012),
		BackgroundColor3 = long and RED or rgb(220, 220, 220), BorderSizePixel = 0, ZIndex = 7 }, logo)
end
for _, side in ipairs({ -1, 1 }) do
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + side * 0.045, 0.2), Size = UDim2.fromScale(0.03, 0.14),
		Rotation = side * 40, BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 8 }, logo)
end
local crossH = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.008),
	BackgroundColor3 = RED, BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 6 }, logo)
local function placeLogo()
	-- just left of the title's left edge, at the title's height
	local size = vp.AbsoluteSize
	if size.X < 2 then return end
	local aspect = size.X / size.Y
	local widthShare = aspect < 1.4 and 0.66 or 0.72
	local leftEdge = 0.5 - widthShare / 2 + LOGO_SHIFT -- where the title starts (fraction of the width)
	local logoW = (0.2 * size.Y) / size.X
	logo.Position = UDim2.fromScale(math.max(logoW / 2 + 0.01, leftEdge - logoW / 2 - 0.02), 0.4)
end
vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeLogo)
placeLogo()
task.defer(placeLogo)

---------------------------------------------------------------- bottom: Loading... / Skip, metallic bar, tip
local bottom = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.new(0.78, 0, 0, 80),
	BackgroundTransparency = 1, ZIndex = 5 }, front)
local loadingText = new("TextLabel", { Size = UDim2.new(0.5, 0, 0, 18), BackgroundTransparency = 1, Text = "Loading...", FontFace = BODY, TextSize = 15,
	TextColor3 = rgb(225, 225, 228), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, bottom)
local skip = new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 0, 18), BackgroundTransparency = 1,
	Text = "Skip Loading", FontFace = BODY, TextSize = 15, TextColor3 = rgb(200, 200, 204), TextTransparency = 0.35, AutoButtonColor = false,
	TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 }, bottom)
local track = new("Frame", { Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, 0, 0, 7), BackgroundColor3 = rgb(32, 32, 35), BorderSizePixel = 0, ZIndex = 6 }, bottom)
corner(track)
new("UIStroke", { Color = rgb(205, 205, 212), Thickness = 1, Transparency = 0.45 }, track)
local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 7, ClipsDescendants = true }, track)
corner(fill)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(250, 250, 252)), ColorSequenceKeypoint.new(0.45, rgb(196, 198, 205)),
	ColorSequenceKeypoint.new(0.55, rgb(150, 152, 160)), ColorSequenceKeypoint.new(1, rgb(205, 207, 214)) }) }, fill)
local glint = new("Frame", { Size = UDim2.fromScale(0.18, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 8 }, fill)
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, glint)
local tip = new("TextLabel", { Position = UDim2.new(0, 0, 0, 44), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = TIPS[1], FontFace = TIP_FONT,
	TextSize = 15, TextWrapped = true, TextColor3 = rgb(205, 205, 210), TextTransparency = 0.3, ZIndex = 6 }, bottom)
---------------------------------------------------------------- animation (one RenderStepped for everything)
local t0 = os.clock()
local shown, target = 0, 0
local anim = RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - t0
	-- every letter floats on its own sine wave, each a step further along, so a slow wave runs across the title
	for _, l in ipairs(letters) do
		local w = (t / l.period) * math.pi * 2 + l.phase
		l.m:PivotTo(l.base * CFrame.new(0, math.sin(w) * 0.45, 0) * CFrame.Angles(math.sin(w + 1) * 0.012, 0, math.sin(w + 0.5) * 0.015))
	end
	placeHero(t)
	if not fitted then fitCamera(); placeLogo() end
	glowA.BackgroundTransparency = 0.05 + 0.08 * math.sin(t * 0.6)
	for _, s in ipairs(shapes) do s.f.Rotation = s.rot + t * s.speed end
	for _, m in ipairs(motes) do
		m.f.Position = UDim2.fromScale(m.x + math.sin(t * 0.3 + m.phase) * 0.01, (m.y - t * m.speed) % 1)
		m.f.BackgroundTransparency = 0.6 + 0.3 * math.sin(t * 1.5 + m.phase)
	end
	outerStroke.Transparency = 0.1 + 0.25 * (0.5 + 0.5 * math.sin(t * 1.8))
	logoGlow.BackgroundTransparency = 0.25 + 0.3 * (0.5 + 0.5 * math.sin(t * 1.8))
	crossH.Rotation = t * 6
	-- the bar eases toward the real progress
	shown += (target - shown) * math.min(1, dt * 4)
	if target - shown < 0.002 then shown = target end
	fill.Size = UDim2.fromScale(math.max(shown, 0.012), 1)
	glint.Position = UDim2.fromScale(((t * 0.45) % 1.4) - 0.2, 0)
	loadingText.Text = "Loading...  " .. math.floor(shown * 100 + 0.5) .. "%"
end)

-- tips: change every few seconds with a soft fade
task.spawn(function()
	local i = 1
	while gui.Parent do
		task.wait(4.5)
		if not gui.Parent then break end
		tween(tip, 0.4, { TextTransparency = 1 }).Completed:Wait()
		i = i % #TIPS + 1
		tip.Text = TIPS[i]
		tween(tip, 0.4, { TextTransparency = 0.3 })
	end
end)

---------------------------------------------------------------- real loading
local essentialReady, allDone, skipped = false, false, false
task.spawn(function()
	if not game:IsLoaded() then game.Loaded:Wait() end
	target = 0.1
	-- your character and avatar first: that's what's needed to play
	local char = player.Character or player.CharacterAdded:Wait()
	char:WaitForChild("HumanoidRootPart", 20)
	target = 0.2
	if not player:HasAppearanceLoaded() then
		local loaded = false
		local c = player.CharacterAppearanceLoaded:Connect(function() loaded = true end)
		local w = 0
		while not loaded and not player:HasAppearanceLoaded() and w < 10 do w += task.wait(0.1) end
		c:Disconnect()
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root then pcall(function() player:RequestStreamAroundAsync(root.Position, 8) end) end
	target = 0.3
	essentialReady = true
	-- then the rest of the images, sounds, meshes and effects, in batches so the bar moves as they arrive
	local list = {}
	local roots = { game:GetService("ReplicatedStorage"), game:GetService("StarterGui"), player:WaitForChild("PlayerGui") }
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby then table.insert(roots, lobby) end
	for _, r in ipairs(roots) do
		for _, d in ipairs(r:GetDescendants()) do
			if d:IsA("ImageLabel") or d:IsA("ImageButton") or d:IsA("Decal") or d:IsA("Texture") or d:IsA("Sound")
				or d:IsA("MeshPart") or d:IsA("ParticleEmitter") or d:IsA("Animation") or d:IsA("Beam") then
				table.insert(list, d)
			end
		end
	end
	local BATCH = 25
	for i = 1, #list, BATCH do
		if skipped then break end
		local batch = table.move(list, i, math.min(#list, i + BATCH - 1), 1, {})
		pcall(function() ContentProvider:PreloadAsync(batch) end)
		target = 0.3 + 0.7 * math.min(1, (i + BATCH - 1) / #list)
	end
	target = 1
	allDone = true
end)

-- Skip Loading: hover brightens it; it only skips once the essentials are in (otherwise it waits for them)
skip.MouseEnter:Connect(function() tween(skip, 0.15, { TextTransparency = 0 }) end)
skip.MouseLeave:Connect(function() tween(skip, 0.15, { TextTransparency = 0.35 }) end)
skip.Activated:Connect(function()
	skipped = true
	skip.Text = essentialReady and "Skipping..." or "Skipping when ready..."
end)

while os.clock() - t0 < MAX_TIME do
	if skipped and essentialReady then break end
	if allDone and shown > 0.995 and os.clock() - t0 >= MIN_TIME then break end
	task.wait(0.1)
end

---------------------------------------------------------------- reveal the game
target = math.max(target, shown)
tween(back, 0.9, { GroupTransparency = 1 })
tween(front, 0.9, { GroupTransparency = 1 })
tween(vp, 0.9, { ImageTransparency = 1 }).Completed:Wait()
anim:Disconnect()
player:SetAttribute("LoadingScreenDone", true)
gui:Destroy()
