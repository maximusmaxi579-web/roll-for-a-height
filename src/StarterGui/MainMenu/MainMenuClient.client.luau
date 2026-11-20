-- MAIN MENU (StarterGui.MainMenu, a ScreenGui; this LocalScript is inside it).
-- Shows when you join: the title top-left, Changelogs + Play bottom-left, and full-screen cinematic backgrounds
-- that switch every few seconds (fade to black, switch while black, fade back in).
-- Play: stops the backgrounds, fades the whole screen to black, gives back the normal camera, controls and the
-- game's UI, then fades into the game (the first-join intro, StarterPlayerScripts.IntroCutscene, waits for this).
-- Every setting (texts, timings, scenes, changelogs) is in ReplicatedStorage.MainMenuConfig.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(ReplicatedStorage:WaitForChild("MainMenuConfig"))
local gui = script.Parent

local function finish() player:SetAttribute("MenuDone", true) end -- (lets the intro start)
if player:GetAttribute("MenuDone") or (Config.SkipInStudio and RunService:IsStudio()) then
	gui.Enabled = false
	finish()
	return
end

gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 200
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = true

local BOLD = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local SINE = Enum.EasingStyle.Sine
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

---------------------------------------------------------------- layers (back to front)
-- 1 image background (for image scenes) / 2 dark left edge / 3 scene fade / 5 title + buttons / 8 changelogs / 10 screen fade
local imageBg = new("ImageLabel", { Name = "ImageBackground", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK,
	BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop, Image = "", Visible = false, ZIndex = 1 }, gui)
local leftShade = new("Frame", { Name = "LeftShade", Size = UDim2.fromScale(0.6, 1), BackgroundColor3 = BLACK,
	BorderSizePixel = 0, ZIndex = 2 }, gui)
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.45, 0.6),
	NumberSequenceKeypoint.new(1, 1) }) }, leftShade)
local sceneFade = new("Frame", { Name = "SceneFade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK,
	BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 3 }, gui) -- starts black; the first scene fades in
local screenFade = new("Frame", { Name = "ScreenFade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK,
	BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10, Active = false }, gui)

---------------------------------------------------------------- responsive size
local scales = {}
local function fit()
	local v = camera.ViewportSize
	local s = math.clamp(math.min(v.Y / 720, v.X / 1100), 0.68, 1.25)
	for _, u in ipairs(scales) do u.Scale = s end
end

---------------------------------------------------------------- title (top-left, thin lines above and below)
local inset = GuiService:GetGuiInset().Y
local titleBlock = new("Frame", { Name = "Title", AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(18, math.max(inset, 36) + 6),
	Size = UDim2.fromOffset(380, 92), BackgroundTransparency = 1, ZIndex = 5 }, gui)
table.insert(scales, new("UIScale", {}, titleBlock))
-- a faint emblem behind the title: an upright rectangle with a small square inside
for _, size in ipairs({ Vector2.new(40, 70), Vector2.new(16, 16) }) do
	local e = new("Frame", { Name = "Emblem", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1, ZIndex = 5 }, titleBlock)
	new("UIStroke", { Color = WHITE, Transparency = 0.72, Thickness = 1.5 }, e)
end
new("Frame", { Name = "LineTop", Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE,
	BorderSizePixel = 0, ZIndex = 6 }, titleBlock)
new("Frame", { Name = "LineBottom", Position = UDim2.new(0, 0, 1, -8), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = WHITE,
	BorderSizePixel = 0, ZIndex = 6 }, titleBlock)
local titleText = new("TextLabel", { Name = "TitleText", Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 1, -24),
	BackgroundTransparency = 1, Text = Config.Title, TextColor3 = WHITE, FontFace = BOLD, TextScaled = true, ZIndex = 7 }, titleBlock)
new("UIStroke", { Color = BLACK, Thickness = 2, Transparency = 0.2 }, titleText)
new("UITextSizeConstraint", { MaxTextSize = 46 }, titleText)

---------------------------------------------------------------- buttons (bottom-left)
local buttons = new("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -22),
	Size = UDim2.fromOffset(300, 112), BackgroundTransparency = 1, ZIndex = 5 }, gui)
table.insert(scales, new("UIScale", {}, buttons))

-- angular corner accents: an "L" in each corner
local function accents(parent, color, len, thick, z)
	local box = new("Frame", { Name = "Accents", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z }, parent)
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local a = Vector2.new(c[1], c[2])
		new("Frame", { AnchorPoint = a, Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(len, thick),
			BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z }, box)
		new("Frame", { AnchorPoint = a, Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(thick, len),
			BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z }, box)
	end
	return box
end

local function makeButton(name, text, size, pos, textSize, color, primary)
	local b = new("TextButton", { Name = name, Position = pos, Size = size, BackgroundColor3 = primary and Color3.fromRGB(8, 26, 14) or Color3.fromRGB(10, 10, 14),
		BackgroundTransparency = 0.4, BorderSizePixel = 0, AutoButtonColor = false, Text = "", ZIndex = 5 }, buttons)
	local stroke = new("UIStroke", { Color = color, Thickness = primary and 1.5 or 1, Transparency = primary and 0.35 or 0.45,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	local scale = new("UIScale", {}, b)
	if primary then
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(30, 70, 40), Color3.fromRGB(5, 12, 8)) }, b)
	end
	local box = accents(b, color, primary and 14 or 9, 2, 6)
	local label = new("TextLabel", { Name = "Label", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = text,
		TextColor3 = primary and color or WHITE, FontFace = BOLD, TextSize = textSize, ZIndex = 7 }, b)
	if primary then new("UIStroke", { Color = BLACK, Thickness = 1.5, Transparency = 0.3 }, label) end
	-- subtle hover / press animation
	local over = false
	local function look()
		local T = 0.18
		tween(scale, T, { Scale = over and 1.04 or 1 })
		tween(b, T, { BackgroundTransparency = over and 0.2 or 0.4 })
		tween(stroke, T, { Transparency = over and 0.05 or (primary and 0.35 or 0.45) })
		tween(box, T, { Size = over and UDim2.new(1, 8, 1, 8) or UDim2.fromScale(1, 1) })
	end
	b.MouseEnter:Connect(function() over = true; look() end)
	b.MouseLeave:Connect(function() over = false; look() end)
	b.MouseButton1Down:Connect(function() tween(scale, 0.08, { Scale = 0.97 }) end)
	b.MouseButton1Up:Connect(function() tween(scale, 0.12, { Scale = over and 1.04 or 1 }) end)
	return b
end
local changelogBtn = makeButton("ChangelogsButton", Config.ChangelogsText, UDim2.fromOffset(200, 34), UDim2.fromOffset(0, 0), 15, WHITE, false)
local playBtn = makeButton("PlayButton", Config.PlayText, UDim2.fromOffset(300, 62), UDim2.new(0, 0, 1, -62), 30, Config.Accent, true)

---------------------------------------------------------------- changelogs panel (closeable)
local backdrop = new("TextButton", { Name = "ChangelogBackdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK,
	BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Visible = false, ZIndex = 8 }, gui)
local panel = new("CanvasGroup", { Name = "ChangelogPanel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.9, 0.78), BackgroundColor3 = Color3.fromRGB(10, 11, 15), BackgroundTransparency = 0.08,
	BorderSizePixel = 0, Visible = false, GroupTransparency = 1, ZIndex = 9 }, gui)
new("UISizeConstraint", { MaxSize = Vector2.new(500, 430) }, panel)
new("UIStroke", { Color = WHITE, Transparency = 0.6, Thickness = 1 }, panel)
local panelScale = new("UIScale", { Scale = 0.94 }, panel)
accents(panel, WHITE, 14, 2, 10)
new("TextLabel", { Name = "Heading", Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -80, 0, 34), BackgroundTransparency = 1,
	Text = Config.ChangelogsText, TextColor3 = WHITE, FontFace = BOLD, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10 }, panel)
new("Frame", { Position = UDim2.fromOffset(20, 52), Size = UDim2.new(1, -40, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.6,
	BorderSizePixel = 0, ZIndex = 10 }, panel)
local closeBtn = new("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(36, 36),
	BackgroundColor3 = Color3.fromRGB(30, 32, 40), BackgroundTransparency = 0.3, Text = "X", TextColor3 = WHITE, FontFace = BOLD, TextSize = 18,
	AutoButtonColor = true, ZIndex = 11 }, panel)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, closeBtn)
local list = new("ScrollingFrame", { Name = "Entries", Position = UDim2.fromOffset(20, 62), Size = UDim2.new(1, -40, 1, -76), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = WHITE, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 10 }, panel)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
local order = 0
local function row(text, color, size, font)
	order += 1
	new("TextLabel", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		Text = text, TextColor3 = color, FontFace = font or BOLD, TextSize = size, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10 }, list)
end
for i, entry in ipairs(Config.Changelogs or {}) do
	if i > 1 then row(" ", WHITE, 6) end
	row(entry.Version, Config.Accent, 20)
	for _, line in ipairs(entry.Lines or {}) do
		row("•  " .. line, Color3.fromRGB(215, 218, 228), 16, Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium))
	end
end

local panelOpen = false
local function openPanel()
	if panelOpen then return end
	panelOpen = true
	backdrop.Visible = true; panel.Visible = true
	tween(backdrop, 0.25, { BackgroundTransparency = 0.45 })
	tween(panel, 0.25, { GroupTransparency = 0 })
	tween(panelScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end
local function closePanel()
	if not panelOpen then return end
	panelOpen = false
	tween(backdrop, 0.2, { BackgroundTransparency = 1 })
	tween(panelScale, 0.2, { Scale = 0.94 })
	tween(panel, 0.2, { GroupTransparency = 1 }).Completed:Connect(function()
		if not panelOpen then backdrop.Visible = false; panel.Visible = false end
	end)
end
closeBtn.Activated:Connect(closePanel)
backdrop.Activated:Connect(closePanel)

fit()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

---------------------------------------------------------------- the rest of the game's UI and controls are hidden meanwhile
local playerGui = player:WaitForChild("PlayerGui")
local menuActive = true
local hidden, hiddenConns = {}, {}
local function hideGui(g)
	if g == gui or not g:IsA("ScreenGui") or hidden[g] ~= nil then return end
	if g.DisplayOrder > gui.DisplayOrder then return end -- (screens meant to cover the menu, like the loading screen, are left alone)
	hidden[g] = g.Enabled -- (restored to this on Play)
	g.Enabled = false
	hiddenConns[g] = g:GetPropertyChangedSignal("Enabled"):Connect(function()
		if menuActive and g.Enabled then hidden[g] = true; g.Enabled = false end -- (another script showed it: show it after Play)
	end)
end
for _, g in ipairs(playerGui:GetChildren()) do hideGui(g) end
local addedConn = playerGui.ChildAdded:Connect(function(g) if menuActive then hideGui(g) end end)

-- your character can't move meanwhile: it's held in place (like the intro does), also if it spawns while the menu is up
local held = {} -- [HumanoidRootPart] = was it anchored before
local function hold(char)
	local hrp = char and char:WaitForChild("HumanoidRootPart", 10)
	if menuActive and hrp and held[hrp] == nil then held[hrp] = hrp.Anchored; hrp.Anchored = true end
end
task.spawn(hold, player.Character)
local charConn = player.CharacterAdded:Connect(hold)

-- players (and their height tags and auras) aren't shown in the menu's backgrounds: hidden on this screen only,
-- shown again on Play
local turnedOff = {} -- [effect / tag] = true (they were on)
local hiddenParts = {} -- [part / decal] = true
local function hidePlayers()
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		if char then
			for _, d in ipairs(char:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") then
					d.LocalTransparencyModifier = 1; hiddenParts[d] = true
				elseif (d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Light")) and d.Enabled then
					d.Enabled = false; turnedOff[d] = true
				end
			end
		end
	end
end
local hideConn = RunService.Heartbeat:Connect(function() if menuActive then hidePlayers() end end)
local function showPlayers()
	hideConn:Disconnect()
	for d in pairs(hiddenParts) do if d.Parent then d.LocalTransparencyModifier = 0 end end
	for d in pairs(turnedOff) do if d.Parent then d.Enabled = true end end
end

---------------------------------------------------------------- backgrounds
local grade = new("ColorCorrectionEffect", { Name = "MainMenuGrade", Enabled = true }, Lighting)
local bloom = new("BloomEffect", { Name = "MainMenuBloom", Intensity = 0.3, Size = 24, Threshold = 2.2 }, Lighting)
local dof = new("DepthOfFieldEffect", { Name = "MainMenuFocus", FarIntensity = 0.45, NearIntensity = 0, InFocusRadius = 20, FocusDistance = 30 }, Lighting)
local stage = new("Folder", { Name = "MainMenuStage" }, workspace) -- this player's copies of the display figures
local scenes = Config.Scenes or {}
local running = true            -- the background cycle (stops on Play)
local sceneToken = 0
local driftConn
local showcase = ReplicatedStorage:WaitForChild("MainMenuShowcase", 25)
camera.CameraType = Enum.CameraType.Scriptable

local function clearScene()
	sceneToken += 1
	if driftConn then driftConn:Disconnect(); driftConn = nil end
	stage:ClearAllChildren()
	imageBg.Visible = false
end

-- feet / top of a figure's body (its aura not counted)
local function bodyBounds(fig)
	local low, high = math.huge, -math.huge
	for _, p in ipairs(fig:GetChildren()) do -- (the body parts; the aura is a model of its own)
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			low = math.min(low, p.Position.Y - p.Size.Y / 2); high = math.max(high, p.Position.Y + p.Size.Y / 2)
		end
	end
	return low, high
end

local function showScene(i)
	clearScene()
	local my = sceneToken
	local scene = scenes[i]
	if not scene then return end
	if scene.Image then
		imageBg.Image = scene.Image
		imageBg.Visible = true
		grade.TintColor = WHITE; grade.Saturation = 0; grade.Contrast = 0; grade.Brightness = 0
		return
	end
	local template = showcase and showcase:FindFirstChild("Scene" .. i)
	if not template then return end
	-- make sure the island round the spot is loaded (streaming), at most ~1.5 s
	local spot = scene.Spot or Vector3.new(0, 110, 0)
	local done = false
	task.spawn(function() pcall(function() player:RequestStreamAroundAsync(spot, 1.5) end); done = true end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < 1.5 do task.wait(0.05) end
	if not running or my ~= sceneToken then return end -- (Play was pressed meanwhile)
	-- stand the figure on the ground below the spot
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { stage, player.Character }
	local hit = workspace:Raycast(spot + Vector3.new(0, 30, 0), Vector3.new(0, -250, 0), params)
	local ground = hit and hit.Position or spot
	local fig = template:Clone()
	for _, d in ipairs(fig:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
	local low = bodyBounds(fig)
	local pivot = fig:GetPivot()
	local facing = CFrame.Angles(0, math.rad(scene.Facing or 0), 0)
	fig:PivotTo(CFrame.new(ground.X, ground.Y + (pivot.Y - low) + 0.05, ground.Z) * facing)
	fig.Parent = stage
	local feetY, topY = bodyBounds(fig)
	local H = topY - feetY
	local center = Vector3.new(ground.X, feetY + H * 0.55, ground.Z)
	-- the colour grade for this shot
	grade.TintColor = scene.Tint or WHITE
	grade.Saturation = scene.Saturation or 0
	grade.Contrast = scene.Contrast or 0
	grade.Brightness = scene.Brightness or 0
	local dist = (scene.CameraDistance or 1.6) * H
	dof.FocusDistance = dist; dof.InFocusRadius = math.max(H * 0.8, 6)
	-- the camera: in front of the figure (turned CameraYaw round it, CameraPitch above), slowly circling;
	-- it looks a little to the figure's left, so the figure stands on the right and the menu has the left side
	local front = (facing * CFrame.Angles(0, math.rad(scene.CameraYaw or 25), 0)).LookVector
	local t1 = os.clock()
	local total = Config.SceneDuration + Config.SceneFadeIn + Config.SceneFadeOut
	local function place()
		local a = math.clamp((os.clock() - t1) / total, 0, 1)
		local dir = CFrame.Angles(0, math.rad((Config.CameraDrift or 0) * (a - 0.5)), 0):VectorToWorldSpace(front)
		local d = dist * (1.04 - 0.06 * a) -- (a slow push in)
		local pos = center + dir * d + Vector3.new(0, math.tan(math.rad(scene.CameraPitch or 6)) * d, 0)
		local look = (center - pos).Unit
		local right = look:Cross(Vector3.yAxis).Unit
		camera.CFrame = CFrame.lookAt(pos, center - right * H * 0.45)
	end
	place()
	driftConn = RunService.RenderStepped:Connect(function()
		if running and my == sceneToken then place() end
	end)
end

local function waitTween(tw)
	if tw.PlaybackState == Enum.PlaybackState.Begin or tw.PlaybackState == Enum.PlaybackState.Playing then tw.Completed:Wait() end
end
local fadeTween
local function fade(to, t)
	if fadeTween then fadeTween:Cancel() end
	fadeTween = tween(sceneFade, t, { BackgroundTransparency = to }, SINE, Enum.EasingDirection.InOut)
	return fadeTween
end

-- the menu only appears once the loading screen (ReplicatedFirst.LoadingScreen) has finished:
-- until then the title and buttons are hidden and the background stays black
titleBlock.Visible = false; buttons.Visible = false
local function loadingDone() return player:GetAttribute("LoadingScreenDone") == true end

-- the cycle: show a scene, fade in, wait, fade to black, switch while black, again... (no input needed)
task.spawn(function()
	local t0 = os.clock()
	while not loadingDone() and os.clock() - t0 < 60 do task.wait(0.1) end
	if not running then return end
	titleBlock.Visible = true; buttons.Visible = true
	local i = 0
	while running do
		if #scenes == 0 then fade(1, Config.SceneFadeIn); break end
		i = i % #scenes + 1
		showScene(i) -- (while the screen is black)
		if not running then break end
		waitTween(fade(1, Config.SceneFadeIn))
		if not running then break end
		local t0 = os.clock()
		while running and os.clock() - t0 < Config.SceneDuration do task.wait(0.1) end
		if not running or #scenes < 2 then
			if #scenes < 2 then -- (only one scene: it just stays)
				while running do task.wait(0.25) end
			end
			break
		end
		waitTween(fade(0, Config.SceneFadeOut))
	end
end)

changelogBtn.Activated:Connect(function() if running then openPanel() end end)

---------------------------------------------------------------- Play
local started = false
local function startGame()
	if started then return end -- (no double clicks)
	started = true
	running = false -- stops the background cycle (and any scene being set up)
	playBtn.Active = false; changelogBtn.Active = false
	closePanel()
	-- the screen fade is on top of everything, so a background fade still going on underneath can't show through
	screenFade.Active = true -- (blocks clicks meanwhile)
	waitTween(tween(screenFade, Config.PlayFadeOut, { BackgroundTransparency = 0 }, SINE, Enum.EasingDirection.InOut))
	if fadeTween then fadeTween:Cancel() end
	-- fully black now: put everything back
	clearScene()
	stage:Destroy(); grade:Destroy(); bloom:Destroy(); dof:Destroy()
	for _, o in ipairs(gui:GetChildren()) do
		if o:IsA("GuiObject") and o ~= screenFade then o.Visible = false end
	end
	menuActive = false
	addedConn:Disconnect()
	for g, was in pairs(hidden) do
		if hiddenConns[g] then hiddenConns[g]:Disconnect() end
		if g.Parent then g.Enabled = was end
	end
	charConn:Disconnect()
	for hrp, was in pairs(held) do if hrp.Parent then hrp.Anchored = was end end
	showPlayers()
	local char = player.Character or player.CharacterAdded:Wait()
	local hum = char:WaitForChild("Humanoid", 5)
	local hrp = char:WaitForChild("HumanoidRootPart", 5)
	camera.CameraType = Enum.CameraType.Custom
	if hum then camera.CameraSubject = hum end
	if hrp then
		local size = 5
		pcall(function() size = char:GetExtentsSize().Y end)
		camera.CFrame = CFrame.lookAt(hrp.Position - hrp.CFrame.LookVector * size * 2.2 + Vector3.new(0, size * 0.8, 0), hrp.Position)
	end
	finish()
	task.wait(0.2)
	waitTween(tween(screenFade, Config.PlayFadeIn, { BackgroundTransparency = 1 }, SINE, Enum.EasingDirection.InOut))
	gui.Enabled = false -- (kept, disabled: it doesn't come back when you respawn)
end
playBtn.Activated:Connect(startGame)
