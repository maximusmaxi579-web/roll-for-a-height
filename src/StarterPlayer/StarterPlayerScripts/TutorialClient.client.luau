-- First-join tutorial (shown once, after the main menu and the intro; "TutorialDone" attribute, saved by the server).
-- A clean card with white outlines (text only, no icons): title, typed-out text, progress dots, Back / Next / Skip (Enter = Next).
-- The screen dims around the button being explained (a spotlight with a pulsing white ring and a bouncing arrow);
-- some steps are hands-on (press Roll to continue) and some put floating markers over people in the world.
-- Finishing or skipping fires HeightRNG.TutorialDone. Edit the steps in STEPS.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local Done = ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("TutorialDone")

local STEPS = { -- (do = what moves you on: "click" the highlighted button, or "near" = walk up to someone)
	{ title = "Welcome to Roll for a Height!", text = "Every roll gives you a random height. The rarer it is, the bigger (or tinier!) you become. Press Roll!",
	  path = { "HeightRollUI", "Bar", "Roll" }, ["do"] = "click", tag = "PRESS ROLL" },
	{ title = "Auto roll", text = "Auto roll keeps rolling for you and equips better heights. Turn it on (press it again any time to stop).",
	  path = { "HeightRollUI", "Bar", "AutoRoll" }, ["do"] = "click", tag = "TURN IT ON" },
	{ title = "Your Inventory", text = "Every height you roll is saved in your Inventory, where you can equip the one you want. Open it!",
	  label = "Inventory", ["do"] = "click", tag = "OPEN IT" },
	{ title = "Collections", text = "Collections shows every height in the game and how rare each one is. Open Collections!",
	  label = "Collections", ["do"] = "click", tag = "OPEN IT" },
	{ title = "Go fishing", text = "Walk over to Qan by the waterfall (follow the marker). He takes you fishing for coins and rare catches.",
	  world = { { path = { "Lobby", "Qan" }, label = "Qan: fishing" } }, ["do"] = "near", near = { "Lobby", "Qan" }, dist = 18 },
	{ title = "Finn's Fish Shop", text = "Right next door is Finn. Sell your catch here for coins, and buy better rods. Walk up to him!",
	  world = { { path = { "Lobby", "UpgradesShop", "Finn" }, label = "Finn: Fish Shop" } }, ["do"] = "near", near = { "Lobby", "UpgradesShop", "Finn" }, dist = 14 },
	{ title = "You're ready!", text = "That's everything. Good luck, and roll your way to the sky!", last = true },
}
-- Auto roll is a game pass (HeightRNG.Passes): players without it skip that step instead of being shown a purchase
do
	local plr = game:GetService("Players").LocalPlayer
	local Passes = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("Passes"))
	if (Passes.AutoRoll or 0) ~= 0 then
		local t0 = os.clock()
		while not plr:GetAttribute("AutoRollPass") and os.clock() - t0 < 3 do task.wait(0.2) end -- (ownership is checked on join)
		if not plr:GetAttribute("AutoRollPass") then
			for k = #STEPS, 1, -1 do
				local p = STEPS[k].path
				if p and p[3] == "AutoRoll" then table.remove(STEPS, k) end
			end
		end
	end
end

local WHITE, INK, DIM = Color3.new(1, 1, 1), Color3.fromRGB(12, 14, 20), Color3.fromRGB(190, 195, 205)
local BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local HEAVY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
local MED = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props); tw:Play(); return tw
end
local function outline(o, thick, transp) return new("UIStroke", { Color = WHITE, Thickness = thick or 2, Transparency = transp or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, o) end
local function click(pitch)
	local s = new("Sound", { SoundId = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.35, PlaybackSpeed = pitch or 1.2 }, SoundService)
	s:Play(); game:GetService("Debris"):AddItem(s, 2)
end

local function findTarget(step)
	if step.path then
		local o = pg
		for _, n in ipairs(step.path) do o = o and o:FindFirstChild(n) end
		return o
	end
	if step.label then
		for _, d in ipairs(pg:GetDescendants()) do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text == step.label and d.Visible then
				local b = d:IsA("GuiButton") and d or d:FindFirstAncestorWhichIsA("GuiButton")
				if b then return b end
			end
		end
	end
	return nil
end
local function worldTarget(path)
	local o = workspace
	for _, n in ipairs(path) do o = o and o:FindFirstChild(n) end
	return o
end

---------------------------------------------------------------- only once, and only when the normal screen is up
while player:GetAttribute("TutorialDone") == nil do task.wait(0.5) end
if player:GetAttribute("TutorialDone") then return end
local calm = 0
while calm < 1.5 do
	task.wait(0.25)
	local menu, roll, cam = pg:FindFirstChild("MainMenu"), pg:FindFirstChild("HeightRollUI"), workspace.CurrentCamera
	if (not menu or not menu.Enabled) and roll and roll.Enabled and cam and cam.CameraType == Enum.CameraType.Custom then calm += 0.25 else calm = 0 end
	if player:GetAttribute("TutorialDone") then return end
end

---------------------------------------------------------------- the screen
local gui = new("ScreenGui", { Name = "Tutorial", ResetOnSpawn = false, DisplayOrder = 450, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
local holder = new("Frame", { Name = "Holder", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
-- the dim: four dark panes around the spotlight (they don't block clicks)
local panes = {}
for k = 1, 4 do panes[k] = new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, ZIndex = 1 }, holder) end
local dimAlpha = 1
-- spotlight ring + glow + arrow + "TRY IT!" tag
local ring = new("Frame", { BackgroundTransparency = 1, Visible = false, ZIndex = 3 }, holder); corner(ring, 14)
local ringStroke = outline(ring, 3)
local glow = new("Frame", { BackgroundTransparency = 1, Visible = false, ZIndex = 2 }, holder); corner(glow, 18)
local glowStroke = outline(glow, 8, 0.75)
local arrow = new("TextLabel", { Size = UDim2.fromOffset(44, 44), BackgroundTransparency = 1, Text = "\u{25BC}", FontFace = HEAVY, TextSize = 34, TextColor3 = WHITE,
	TextStrokeTransparency = 0.2, TextStrokeColor3 = INK, Visible = false, ZIndex = 4 }, holder)
local tryTag = new("TextLabel", { Size = UDim2.fromOffset(120, 26), BackgroundColor3 = WHITE, Text = "TRY IT!", FontFace = HEAVY, TextSize = 14, TextColor3 = INK,
	Visible = false, ZIndex = 4 }, holder); corner(tryTag, 13)

-- the card
local card = new("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -260), Size = UDim2.fromOffset(500, 190),
	BackgroundColor3 = WHITE, BackgroundTransparency = 0.08, ZIndex = 10 }, gui)
corner(card, 16); outline(card, 2.5)
new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(40, 46, 60), Color3.fromRGB(14, 16, 22)), Rotation = 90 }, card)
local scale = new("UIScale", {}, card)
local compactK = 1 -- (0.7 when every spot would still cover something)
local function baseScale() local v = workspace.CurrentCamera.ViewportSize; return math.clamp(math.min(v.X / 560, v.Y / 420), 0.55, 1.05) end
local function fit() scale.Scale = baseScale() * compactK end
fit(); workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
local title = new("TextLabel", { Position = UDim2.fromOffset(22, 20), Size = UDim2.new(1, -124, 0, 30), BackgroundTransparency = 1, FontFace = HEAVY, TextSize = 22, TextColor3 = WHITE,
	TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true, Text = "", ZIndex = 11 }, card)
new("UITextSizeConstraint", { MaxTextSize = 22 }, title)
new("UIStroke", { Color = INK, Thickness = 1.5 }, title)
local stepTxt = new("TextLabel", { Position = UDim2.fromOffset(22, 50), Size = UDim2.fromOffset(160, 18), BackgroundTransparency = 1, FontFace = MED, TextSize = 13, TextColor3 = DIM,
	TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 11 }, card)
local body = new("TextLabel", { Position = UDim2.fromOffset(20, 84), Size = UDim2.new(1, -40, 0, 52), BackgroundTransparency = 1, FontFace = MED, TextSize = 16, TextColor3 = WHITE,
	TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = "", ZIndex = 11, Active = true }, card)
local dots = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 20, 1, -22), Size = UDim2.fromOffset(160, 12), BackgroundTransparency = 1, ZIndex = 11 }, card)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 7), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, dots)
local dotList = {}
for k = 1, #STEPS do
	local d = new("Frame", { Size = UDim2.fromOffset(10, 10), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 12, LayoutOrder = k }, dots)
	corner(d, 5); outline(d, 1.5)
	dotList[k] = d
end
local function button(name, text, props, filled)
	local b = new("TextButton", { Name = name, Size = UDim2.fromOffset(110, 36), BackgroundColor3 = filled and WHITE or INK, BackgroundTransparency = filled and 0 or 0.2, AutoButtonColor = false,
		Text = text, FontFace = BOLD, TextSize = 16, TextColor3 = filled and INK or WHITE, ZIndex = 12 }, card)
	for k, v in pairs(props) do b[k] = v end
	corner(b, 18); outline(b, 2)
	local s = new("UIScale", {}, b)
	b.MouseEnter:Connect(function() tween(s, 0.12, { Scale = 1.06 }) end)
	b.MouseLeave:Connect(function() tween(s, 0.12, { Scale = 1 }) end)
	b.MouseButton1Down:Connect(function() tween(s, 0.06, { Scale = 0.95 }) end)
	b.MouseButton1Up:Connect(function() tween(s, 0.1, { Scale = 1.06 }) end)
	return b
end
local nextBtn = button("NextBtn", "Next  \u{203A}", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -14) }, true)
local backBtn = button("BackBtn", "\u{2039}  Back", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -138, 1, -14), Size = UDim2.fromOffset(96, 36) }, false)
local skipBtn = button("SkipBtn", "Skip", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.fromOffset(70, 30), TextSize = 14 }, false)
local hint = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 8), Size = UDim2.fromOffset(300, 16), BackgroundTransparency = 1, FontFace = MED,
	TextSize = 12, TextColor3 = WHITE, TextTransparency = 0.25, Text = "Do it to continue", ZIndex = 10 }, card)
new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.4 }, hint)
if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then hint.Visible = false end

-- floating markers over people in the world
local markers = {}
local function clearMarkers() for _, m in ipairs(markers) do m:Destroy() end; table.clear(markers) end
local function addMarker(target, text)
	local adornee = target:IsA("Model") and (target:FindFirstChild("Head") or target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)) or target
	if not adornee then return end
	local bb = new("BillboardGui", { Adornee = adornee, Size = UDim2.fromOffset(200, 70), StudsOffset = Vector3.new(0, 4.5, 0), AlwaysOnTop = true, MaxDistance = 3000, ResetOnSpawn = false }, gui)
	local tag = new("TextLabel", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = INK, BackgroundTransparency = 0.1, Text = text, FontFace = BOLD, TextSize = 16, TextColor3 = WHITE }, bb)
	corner(tag, 17); outline(tag, 2)
	new("TextLabel", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = "\u{25BC}", FontFace = HEAVY, TextSize = 26,
		TextColor3 = WHITE, TextStrokeTransparency = 0.2, TextStrokeColor3 = INK }, bb)
	table.insert(markers, bb)
end

---------------------------------------------------------------- running it
local i, target, typing, tryConn = 0, nil, nil, nil
local hooked -- (the button whose click we're listening to)
local lastFind = 0
local function now0() if os.clock() - lastFind > 0.4 then lastFind = os.clock(); return true end return false end
local finished = false
local show
local function finish(skipped)
	if finished then return end
	finished = true
	Done:FireServer()
	clearMarkers()
	if tryConn then tryConn:Disconnect() end
	click(skipped and 0.9 or 1.5)
	if not skipped then -- a little confetti
		for k = 1, 40 do
			local c = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.25), Size = UDim2.fromOffset(math.random(6, 11), math.random(10, 16)),
				BackgroundColor3 = Color3.fromHSV(math.random(), 0.6, 1), Rotation = math.random(0, 360), BorderSizePixel = 0, ZIndex = 20 }, gui)
			local a = math.random() * math.pi * 2
			tween(c, 1.4, { Position = UDim2.new(0.5, math.cos(a) * math.random(150, 420), 0.25, math.sin(a) * math.random(80, 300) + 160), Rotation = c.Rotation + math.random(-360, 360),
				BackgroundTransparency = 1 })
		end
	end
	tween(card, 0.35, { Position = UDim2.new(0.5, 0, 0, -260) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(1.5, function() gui:Destroy() end)
end
local function typeText(str)
	local my = {}
	typing = my
	body.Text = str
	body.MaxVisibleGraphemes = 0
	task.spawn(function()
		local n = utf8.len(str) or #str
		for k = 1, n do
			if typing ~= my then return end
			body.MaxVisibleGraphemes = k
			task.wait(0.012)
		end
		body.MaxVisibleGraphemes = -1
	end)
end
local shownAt = 0
function show(n)
	i = n
	shownAt = os.clock()
	local step = STEPS[n]
	click(1.1 + n * 0.04)
	title.Text = step.title
	stepTxt.Text = "Step " .. n .. " of " .. #STEPS
	typeText(step.text)
	for k, d in ipairs(dotList) do
		tween(d, 0.2, { BackgroundTransparency = (k <= n) and 0 or 1, Size = (k == n) and UDim2.fromOffset(22, 10) or UDim2.fromOffset(10, 10) })
	end
	nextBtn.Visible = step.last == true
	nextBtn.Text = "Let's go!"
	backBtn.Visible = false
	skipBtn.Visible = not step.last
	hint.Text = step.last and "" or (step["do"] == "near" and "Walk there to continue" or "Do it to continue")
	tryTag.Text = step.tag or "TRY IT!"
	target = nil
	hooked = nil
	clearMarkers()
	for _, w in ipairs(step.world or {}) do
		local t = worldTarget(w.path)
		if t then addMarker(t, w.label) end
	end
	if tryConn then tryConn:Disconnect(); tryConn = nil end
	title.TextTransparency = 1
	tween(title, 0.25, { TextTransparency = 0 })
end
-- the step is done: a quick white flash on the card, then the next one
local advancing = false
local function stepDone(n)
	if finished or advancing or i ~= n then return end
	advancing = true
	click(1.6)
	local s = card:FindFirstChildOfClass("UIStroke")
	if s then s.Thickness = 6; tween(s, 0.4, { Thickness = 2.5 }) end
	task.delay(0.7, function() advancing = false; if not finished and i == n then show(n + 1) end end)
end
nextBtn.Activated:Connect(function() if not finished and STEPS[i].last then finish(false) end end)
backBtn.Activated:Connect(function() if not finished and i > 1 then show(i - 1) end end)
skipBtn.Activated:Connect(function() finish(true) end)
body.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then typing = nil; body.MaxVisibleGraphemes = -1 end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or finished or not gui.Parent then return end
	if (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter) and STEPS[i].last then finish(false) end
end)

local conn
conn = RunService.RenderStepped:Connect(function(dt)
	if not gui.Parent then conn:Disconnect(); return end
	local vs = holder.AbsoluteSize
	local step = STEPS[i]
	if step and not finished then
		if (step.path or step.label) and (not target or not target.Parent or not target.Visible) and now0() then
			target = findTarget(step)
		end
		if step["do"] == "click" and target and target:IsA("GuiButton") and hooked ~= target then
			hooked = target
			if tryConn then tryConn:Disconnect() end
			local n = i
			tryConn = target.Activated:Connect(function() stepDone(n) end)
		end
		if step["do"] == "near" then
			local who = worldTarget(step.near)
			local part = who and (who:IsA("Model") and (who:FindFirstChild("HumanoidRootPart") or who:FindFirstChild("Torso") or who:FindFirstChild("Head")) or who)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if part and root and (Vector3.new(part.Position.X, 0, part.Position.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude <= (step.dist or 15) and os.clock() - shownAt > 2.5 then stepDone(i) end
		end
	end
	local ok = not finished and target and target.Parent and target.Visible and target.AbsoluteSize.X > 0
	if ok then local layer = target:FindFirstAncestorWhichIsA("ScreenGui"); ok = layer and layer.Enabled end
	local now = os.clock()
	local want = finished and 1 or (ok and 0.45 or 0.7)
	dimAlpha += (want - dimAlpha) * math.min(1, dt * 8)
	if ok then
		local p, s = target.AbsolutePosition - holder.AbsolutePosition, target.AbsoluteSize
		local pad = 8
		local x0, y0, x1, y1 = p.X - pad, p.Y - pad, p.X + s.X + pad, p.Y + s.Y + pad
		-- (snapped to whole pixels so the four panes meet exactly: a fractional edge left a thin un-dimmed line)
		x0, y0, x1, y1 = math.floor(x0), math.floor(y0), math.ceil(x1), math.ceil(y1)
		local W, H = math.ceil(vs.X) + 2, math.ceil(vs.Y) + 2
		panes[1].Position, panes[1].Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(W, math.max(0, y0))
		panes[2].Position, panes[2].Size = UDim2.fromOffset(0, y1), UDim2.fromOffset(W, math.max(0, H - y1))
		panes[3].Position, panes[3].Size = UDim2.fromOffset(0, y0), UDim2.fromOffset(math.max(0, x0), y1 - y0)
		panes[4].Position, panes[4].Size = UDim2.fromOffset(x1, y0), UDim2.fromOffset(math.max(0, W - x1), y1 - y0)
		ring.Position, ring.Size = UDim2.fromOffset(x0, y0), UDim2.fromOffset(x1 - x0, y1 - y0)
		local pulse = (math.sin(now * 4) + 1) / 2
		glow.Position, glow.Size = UDim2.fromOffset(x0 - 4 - pulse * 4, y0 - 4 - pulse * 4), UDim2.fromOffset(x1 - x0 + 8 + pulse * 8, y1 - y0 + 8 + pulse * 8)
		glowStroke.Transparency = 0.55 + pulse * 0.35
		ringStroke.Thickness = 2.5 + pulse * 1.5
		local bob = math.sin(now * 5) * 6
		local above = y0 > 90
		arrow.Text = above and "\u{25BC}" or "\u{25B2}"
		local cx = math.clamp((x0 + x1) / 2, 30, vs.X - 30)
		arrow.Position = UDim2.fromOffset(cx - 22, above and (y0 - 50 + bob) or (y1 + 6 - bob))
		local step = STEPS[i]
		tryTag.Visible = step and step["do"] == "click"
		if tryTag.Visible then
			if x0 < 140 then -- (a button at the left edge: the tag goes to its right)
				tryTag.Position = UDim2.fromOffset(x1 + 12, (y0 + y1) / 2 - 13)
			else
				tryTag.Position = UDim2.fromOffset(math.clamp(cx - 60, 8, vs.X - 128), above and (y0 - 80 + bob) or (y1 + 50 - bob))
			end
		end
	else
		panes[1].Position, panes[1].Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(math.ceil(vs.X) + 2, math.ceil(vs.Y) + 2)
		for k = 2, 4 do panes[k].Size = UDim2.fromOffset(0, 0) end
		tryTag.Visible = false
	end
	for _, pnl in ipairs(panes) do pnl.BackgroundTransparency = dimAlpha end
	ring.Visible, glow.Visible, arrow.Visible = ok, ok, ok
end)

show(1)
tween(card, 0.55, { Position = UDim2.new(0.5, 0, 0, 64) }, Enum.EasingStyle.Back)

---------------------------------------------------------------- keep the card out of the way
-- When each step appears: collect what's on screen that matters (open panels such as the Inventory or Collections,
-- the roll bar, the highlighted button) and put the card in the spot that covers the least of it. It then stays
-- still for the rest of that step (it only follows screen resizes).
local function rectOf(o)
	local p, s = o.AbsolutePosition - holder.AbsolutePosition, o.AbsoluteSize
	return { p.X, p.Y, p.X + s.X, p.Y + s.Y }
end
local function overlap(r1, r2)
	local w = math.min(r1[3], r2[3]) - math.max(r1[1], r2[1])
	local h = math.min(r1[4], r2[4]) - math.max(r1[2], r2[2])
	return (w > 0 and h > 0) and w * h or 0
end
local function obstacles()
	local list, vs = {}, holder.AbsoluteSize
	local screen = vs.X * vs.Y
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled and g ~= gui then
			for _, c in ipairs(g:GetChildren()) do
				if c:IsA("GuiObject") and c.Visible then
					local s = c.AbsoluteSize
					local area = s.X * s.Y
					-- panels and bars (not tiny labels, not full-screen overlays)
					if area > 12000 and area < screen * 0.85 then
						local transparentEmpty = c.BackgroundTransparency >= 1 and #c:GetChildren() == 0
						if not transparentEmpty then table.insert(list, { r = rectOf(c), w = 1 }) end
					end
				end
			end
		end
	end
	if target and target.Parent and target.Visible then
		local r = rectOf(target)
		table.insert(list, { r = { r[1] - 60, r[2] - 90, r[3] + 160, r[4] + 60 }, w = 4 }) -- (the button + its arrow and tag matter most)
	end
	return list
end
local current = "top"
local placedFor -- (the step the card's spot was chosen for)
task.spawn(function()
	task.wait(0.8)
	while gui.Parent and not finished do
		local vs = holder.AbsoluteSize
		local cs = card.AbsoluteSize
		local spots = {
			top = Vector2.new(vs.X / 2, 64),
			bottom = Vector2.new(vs.X / 2, vs.Y - cs.Y - 120),
			right = Vector2.new(vs.X - cs.X / 2 - 16, vs.Y / 2 - cs.Y / 2),
			left = Vector2.new(cs.X / 2 + 96, vs.Y / 2 - cs.Y / 2),
			topRight = Vector2.new(vs.X - cs.X / 2 - 16, 64),
			topLeft = Vector2.new(cs.X / 2 + 96, 64),
			bottomRight = Vector2.new(vs.X - cs.X / 2 - 16, vs.Y - cs.Y - 16),
			bottomLeft = Vector2.new(cs.X / 2 + 96, vs.Y - cs.Y - 16),
		}
		local obs = obstacles()
		local function cost(name)
			local p = spots[name]
			local r = { p.X - cs.X / 2, p.Y, p.X + cs.X / 2, p.Y + cs.Y }
			local c = 0
			for _, o in ipairs(obs) do c += overlap(r, o.r) * o.w end
			-- off-screen spots are no good; small preference for the top
			if r[1] < 0 or r[3] > vs.X or r[2] < 0 or r[4] > vs.Y then c += 1e9 end
			if name ~= "top" then c += 500 end
			return c
		end
		local best, bestCost = current, cost(current)
		local fresh = i ~= placedFor
		if fresh then -- (a spot is chosen once per step; then the card stays still)
			placedFor = i
			for name in pairs(spots) do
				local c = cost(name)
				if c < bestCost then best, bestCost = name, c end
			end
		end
		-- still covering a lot wherever it goes? go compact (it re-checks next time round)
		local area = cs.X * cs.Y
		-- (judged at full size, with a margin, so it doesn't flip back and forth)
		local fullCost, fullArea = bestCost / (compactK * compactK), area / (compactK * compactK)
		local wantK = compactK
		if compactK == 1 and fullCost > fullArea * 0.12 then wantK = 0.7 end
		if compactK < 1 and fullCost < fullArea * 0.04 then wantK = 1 end
		if fresh and wantK ~= compactK then
			compactK = wantK
			tween(scale, 0.3, { Scale = baseScale() * compactK })
		end
		local p = spots[best]
		local want = UDim2.fromOffset(p.X, p.Y)
		if best ~= current then
			current = best
			tween(card, 0.35, { AnchorPoint = Vector2.new(0.5, 0), Position = want }, Enum.EasingStyle.Quint)
		elseif (card.Position.X.Offset ~= want.X.Offset or card.Position.Y.Offset ~= want.Y.Offset) and card.Position.X.Scale == 0 then
			card.Position = want -- (follow screen resizes)
		end
		task.wait(0.25)
	end
end)
