-- Client side of the height roll UI.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local gui = script.Parent
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local RollRF, GetStateRF = folder.Roll, folder.GetState
local EquipRE, DeleteRE, AnnounceRE = folder.Equip, folder.Delete, folder.Announce

local result = gui.Result
local bar, choice, cur, cut, flash = gui.Bar, gui.Choice, gui.Current, gui.Cutscene, gui.Flash
local rollBtn, autoBtn, quickBtn = bar.Roll, bar.AutoRoll, bar.QuickRoll
local camera = workspace.CurrentCamera

local rolls, equipped = 0, "Average"
local busy, autoOn, quickOn = false, false, false
local rainbowLabels = {}
-- normal fonts (rare heights swap in their own via Heights.FontFor)
local defaultTitleFont = result.Title.FontFace
local defaultCutFont = cut.Title.FontFace
local defaultCurFont = cur.Value.FontFace

-- darken the world while a roll result is on screen
local Lighting = game:GetService("Lighting")
local dim = Lighting:FindFirstChild("RollDim") or Instance.new("ColorCorrectionEffect")
dim.Name = "RollDim"; dim.Brightness = 0; dim.Saturation = 0; dim.Contrast = 0; dim.Parent = Lighting
local function setDim(on)
	TweenService:Create(dim, TweenInfo.new(on and 0.25 or 0.5, Enum.EasingStyle.Quad), {
		Brightness = on and -0.28 or 0,
		Saturation = on and -0.25 or 0,
		Contrast = on and 0.05 or 0,
	}):Play()
end
result:GetPropertyChangedSignal("Visible"):Connect(function() setDim(result.Visible) end)

local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function setRainbow(label, on)
	local g = label:FindFirstChild("Rainbow")
	if on and not g then
		g = Instance.new("UIGradient"); g.Name = "Rainbow"
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 180, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)) })
		g.Parent = label
		rainbowLabels[label] = g
	elseif not on and g then
		g:Destroy(); rainbowLabels[label] = nil
	end
end
RunService.RenderStepped:Connect(function()
	local off = (os.clock() * 0.4) % 2 - 1
	for _, g in pairs(rainbowLabels) do g.Offset = Vector2.new(off, 0) end
end)

local function showHeight(h, lucky)
	result.Visible = true
	result.Title.Text = h.Name
	result.Title.FontFace = Heights.FontFor(h) or defaultTitleFont
	result.Title.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or h.Color
	setRainbow(result.Title, h.Rainbow)
	result.Chance.Text = Heights.FormatChance(h.Chance)
	result.HeightText.Text = Heights.Format(h.Scale)
	result.Lucky.Visible = lucky and true or false
end

local function pop(label)
	local base = label.Size
	label.Size = UDim2.new(base.X.Scale * 1.08, base.X.Offset, 0, base.Y.Offset * 1.12)
	tween(label, 0.12, { Size = base })
end

local function updateCounter()
	local n = rolls % Heights.LuckyEvery
	local c = rollBtn.Counter
	if n == Heights.LuckyEvery - 1 then
		c.Text = "LUCKY NEXT"; c.TextColor3 = Color3.fromRGB(215, 95, 0)
	else
		c.Text = string.format("%d / %d", n, Heights.LuckyEvery); c.TextColor3 = Color3.fromRGB(185, 120, 0)
	end
end

local function updateCurrent()
	local h = Heights.ByName[equipped] or Heights.List[1]
	cur.Value.Text = h.Name
	cur.Value.FontFace = Heights.FontFor(h) or defaultCurFont
	cur.Value.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or h.Color
	setRainbow(cur.Value, h.Rainbow)
	cur.Feet.Text = Heights.Format(h.Scale)
end

local function setToggle(btn, name, on)
	btn.Label.Text = name .. " : " .. (on and "ON" or "OFF")
	btn.Label.TextColor3 = on and Color3.fromRGB(20, 140, 55) or Color3.fromRGB(18, 20, 26)
	for _, c in ipairs(btn.Corners:GetChildren()) do
		c.BackgroundColor3 = on and Color3.fromRGB(20, 140, 55) or Color3.fromRGB(18, 20, 26)
	end
end

local function showChoice(on)
	choice.Visible = on
	rollBtn.Visible = not on
	quickBtn.Visible = not on
end

-- random "teaser" pick for the spinning animation: mostly common, sometimes rare
local function teaser(exclude)
	local h
	repeat
		local r = math.random()
		if r < 0.55 then h = Heights.List[math.random(1, 3)]
		elseif r < 0.85 then h = Heights.List[math.random(4, 6)]
		else h = Heights.List[math.random(7, #Heights.List)] end
	until h ~= exclude
	return h
end

local function spin()
	local delays = { 0.05, 0.05, 0.05, 0.06, 0.06, 0.07, 0.08, 0.09, 0.11, 0.13, 0.16, 0.2 }
	local last
	for _, d in ipairs(delays) do
		last = teaser(last)
		showHeight(last, false)
		pop(result.Title)
		task.wait(d)
	end
end

-- Special Skyscraper cutscene: a skyscraper rises next to you and you grow to match it.
local function skyscraperCutscene(h)
	local LocalPlayer = Players.LocalPlayer
	local Lighting = game:GetService("Lighting")
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local color = h.Color
	local s0 = 1
	pcall(function() s0 = char:GetScale() end)

	local barWas, curWas = bar.Visible, cur.Visible
	result.Visible = false; bar.Visible = false; cur.Visible = false; choice.Visible = false

	-- overlay bits (shared with the normal cutscene)
	local function ensure(name, make) return cut:FindFirstChild(name) or make() end
	local barTop = ensure("BarTop", function()
		local f = Instance.new("Frame"); f.Name = "BarTop"; f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local barBot = ensure("BarBottom", function()
		local f = Instance.new("Frame"); f.Name = "BarBottom"; f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, 1); f.Position = UDim2.fromScale(0, 1); f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local sub = ensure("Subtitle", function()
		local t = Instance.new("TextLabel"); t.Name = "Subtitle"; t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.82); t.Size = UDim2.new(0.8, 0, 0, 30); t.TextScaled = true; t.ZIndex = 16
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
		t.TextColor3 = Color3.new(1, 1, 1); t.Text = ""; t.Parent = cut; return t end)
	cut.Visible = true
	cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	tween(cut, 0.5, { BackgroundTransparency = 0.55 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	local glow = cut.Glow
	glow.BackgroundColor3 = color; glow.BackgroundTransparency = 1
	local savedClock = Lighting.ClockTime
	TweenService:Create(Lighting, TweenInfo.new(2, Enum.EasingStyle.Sine), { ClockTime = 0 }):Play()

	-- geometry
	local cf0, size0 = char:GetBoundingBox()
	local groundY = cf0.Y - size0.Y / 2
	local charH = size0.Y
	local widthRatio = math.max(size0.X, size0.Z) / size0.Y
	local p0 = Vector3.new(hrp.Position.X, groundY, hrp.Position.Z)
	local look = (p0 - camera.CFrame.Position) * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
	local fwd = look.Unit
	local right = fwd:Cross(Vector3.yAxis)
	local up = Vector3.yAxis
	local H = 90
	local W = 24
	local bOffset = H * widthRatio / 2 + W / 2 + 10
	local bBase = p0 + right * bOffset
	local mid = p0 + right * (bOffset / 2)

	local fx = Instance.new("Folder"); fx.Name = "SkyscraperFX"; fx.Parent = workspace.CurrentCamera
	local function fxPart(parent, size, cf, col, mat, trans)
		local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false
		p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
		p.Transparency = trans or 0; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent; return p
	end

	-- BUILD THE SKYSCRAPER (facing the camera)
	local building = Instance.new("Model"); building.Name = "Skyscraper"
	local face = CFrame.lookAt(bBase, bBase - fwd) -- front faces the camera
	local GLASS = Color3.fromRGB(58, 74, 102)
	local TRIM = Color3.fromRGB(196, 202, 214)
	local LIT = Color3.fromRGB(255, 214, 120)
	local DARKWIN = Color3.fromRGB(34, 46, 70)
	local tiers = { { 0, 0.58, W }, { 0.58, 0.82, W * 0.76 }, { 0.82, 0.94, W * 0.52 } }
	local rngB = Random.new(77)
	local basePart
	for ti, tr in ipairs(tiers) do
		local y0, y1, w = tr[1] * H, tr[2] * H, tr[3]
		local th = y1 - y0
		local shaft = fxPart(building, Vector3.new(w, th, w), face * CFrame.new(0, y0 + th / 2, 0), GLASS)
		if ti == 1 then basePart = shaft end
		-- corner pillars
		for _, sx in ipairs({ -1, 1 }) do for _, sz in ipairs({ -1, 1 }) do
			fxPart(building, Vector3.new(1.4, th, 1.4), face * CFrame.new(sx * w / 2, y0 + th / 2, sz * w / 2), TRIM)
		end end
		-- floor bands + windows on all four sides
		local floorH = 5
		local nWin = math.max(2, math.floor(w / 5))
		for fy = y0 + (ti == 1 and 8 or 1), y1 - 3, floorH do
			for side = 0, 3 do
				local sideCF = face * CFrame.Angles(0, side * math.pi / 2, 0)
				fxPart(building, Vector3.new(w + 0.2, 0.6, 0.4), sideCF * CFrame.new(0, fy - 0.6, -w / 2 - 0.1), TRIM)
				for k = 1, nWin do
					local x = (k - (nWin + 1) / 2) * (w / (nWin + 0.6))
					local lit = rngB:NextNumber() < 0.55
					fxPart(building, Vector3.new(w / (nWin + 1.4), floorH * 0.55, 0.3), sideCF * CFrame.new(x, fy + floorH * 0.35, -w / 2 - 0.12),
						lit and LIT or DARKWIN, lit and Enum.Material.Neon or Enum.Material.Glass)
				end
			end
		end
		-- roof cap of the tier
		fxPart(building, Vector3.new(w + 1.6, 1, w + 1.6), face * CFrame.new(0, y1 + 0.5, 0), TRIM)
	end
	-- lobby doors
	fxPart(building, Vector3.new(W * 0.35, 6, 0.4), face * CFrame.new(0, 3, -W / 2 - 0.2), Color3.fromRGB(120, 190, 230), Enum.Material.Glass)
	fxPart(building, Vector3.new(W * 0.45, 0.8, 1.2), face * CFrame.new(0, 6.6, -W / 2 - 0.4), TRIM)
	-- antenna
	local roofY = 0.94 * H + 1
	fxPart(building, Vector3.new(0.7, H - roofY, 0.7), face * CFrame.new(0, roofY + (H - roofY) / 2, 0), TRIM)
	local beacon = fxPart(building, Vector3.new(1.4, 1.4, 1.4), face * CFrame.new(0, H, 0), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	building.PrimaryPart = basePart
	local finalPivot = building:GetPivot()
	building:PivotTo(finalPivot - up * (H + 4))
	building.Parent = fx
	-- dust at the base
	local dustPart = fxPart(fx, Vector3.new(W * 1.4, 1, W * 1.4), CFrame.new(bBase + up * 0.5), Color3.new(1, 1, 1), nil, 1)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"; dust.Color = ColorSequence.new(Color3.fromRGB(200, 185, 160))
	dust.Transparency = NumberSequence.new(0.3, 1); dust.Size = NumberSequence.new(6, 16); dust.Lifetime = NumberRange.new(1.5, 2.5)
	dust.Speed = NumberRange.new(6, 14); dust.SpreadAngle = Vector2.new(70, 70); dust.Rate = 0; dust.Parent = dustPart

	-- GIANT YOU: a clone of your avatar (the real one is hidden for the cutscene)
	char.Archivable = true
	local clone = char:Clone()
	char.Archivable = false
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("Sound") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end
	end
	local chum = clone:FindFirstChildOfClass("Humanoid")
	if chum then chum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	clone.Parent = fx
	clone:PivotTo(CFrame.lookAt(hrp.Position, hrp.Position - fwd))
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end
	local function setCloneHeight(targetH)
		local _, sz = clone:GetBoundingBox()
		if sz.Y <= 0 then return end
		clone:ScaleTo(clone:GetScale() * targetH / sz.Y)
		local cf2, sz2 = clone:GetBoundingBox()
		clone:PivotTo(clone:GetPivot() + Vector3.new(p0.X - cf2.X, groundY - (cf2.Y - sz2.Y / 2), p0.Z - cf2.Z))
	end

	-- measuring tape between you and the building
	local tapeBase = p0 + right * (H * widthRatio / 2 + 4) - fwd * 2
	local tape = fxPart(fx, Vector3.new(1.6, 0.1, 0.2), CFrame.new(tapeBase), Color3.fromRGB(255, 215, 40), Enum.Material.Neon)
	local ticks = {}
	local nextTick = 0

	-- CAMERA
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local closePos = p0 - fwd * (charH * 3.4) + right * (charH * 1.4) + up * (charH * 0.9)
	local closeLook = p0 + up * (charH * 0.6)
	local D = H * 1.35
	local widePos = mid - fwd * D + up * (H * 0.12)
	local T_RISE, T_GROW, T_REVEAL, T_END = 2.4, 5.2, 8.2, 11.6
	local t0 = os.clock()
	local revealed = false
	local laser
	local function ease(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local wideA = ease((t - T_RISE) / 2.2)
		local lookUp = ease((t - T_GROW) / (T_REVEAL - T_GROW))
		local pos = closePos:Lerp(widePos, wideA)
		local target = closeLook:Lerp(mid + up * (H * (0.3 + 0.2 * lookUp)), wideA)
		if t > T_REVEAL then
			local ang = (t - T_REVEAL) * 0.06
			local off = pos - mid
			pos = mid + CFrame.Angles(0, ang, 0) * off
		end
		local shake = 0
		if t < T_RISE then shake = t / T_RISE * 0.4
		elseif t < T_GROW then shake = 1.2
		elseif t < T_REVEAL then shake = 0.4
		else shake = math.max(0, 1.5 - (t - T_REVEAL) * 1.5) end
		camera.CFrame = CFrame.lookAt(pos, target) * CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		-- skyscraper rises
		if t >= T_RISE then
			local r = 1 - (1 - math.clamp((t - T_RISE) / (T_GROW - T_RISE - 0.3), 0, 1)) ^ 3
			building:PivotTo(finalPivot - up * ((H + 4) * (1 - r)))
			dust.Rate = (r < 1) and 60 or 0
		end
		beacon.Transparency = (math.floor(t * 2) % 2 == 0) and 0 or 0.8
	end)

	-- build-up text
	task.spawn(function()
		for _, line in ipairs({ "The ground begins to shake...", "Something enormous is rising..." }) do
			for i = 1, #line do sub.Text = line:sub(1, i); task.wait(0.03) end
			task.wait(0.4)
		end
	end)
	task.wait(T_GROW)

	-- GROW TO MATCH
	sub.Text = ""
	local growStart = os.clock()
	local growDur = T_REVEAL - T_GROW - 0.2
	while true do
		local g = ease((os.clock() - growStart) / growDur)
		local hNow = charH + (H - charH) * g
		setCloneHeight(hNow)
		tape.Size = Vector3.new(1.6, math.max(0.1, hNow), 0.2)
		tape.CFrame = CFrame.new(tapeBase + up * (hNow / 2))
		while nextTick <= hNow do
			local major = (#ticks % 5 == 0)
			table.insert(ticks, fxPart(fx, Vector3.new(major and 3.2 or 2.2, 0.35, 0.3), CFrame.new(tapeBase + up * nextTick - fwd * 0.15), Color3.fromRGB(30, 30, 30)))
			nextTick += H / 30
		end
		local sc = s0 + (h.Scale - s0) * g
		sub.Text = Heights.Format(sc)
		if g >= 1 then break end
		task.wait()
	end

	-- REVEAL: laser line from your head to the roof
	local headTop = p0 + up * H
	local roof = bBase + up * H
	laser = fxPart(fx, Vector3.new(0.6, 0.6, (roof - headTop).Magnitude), CFrame.lookAt((headTop + roof) / 2, roof), Color3.fromRGB(255, 60, 60), Enum.Material.Neon)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 0
	tween(flash, 1, { BackgroundTransparency = 1 })
	TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Back), { FieldOfView = fov0 + 6 }):Play()
	glow.BackgroundTransparency = 0.45
	tween(glow, 3, { BackgroundTransparency = 0.85 })
	cut.Title.Text = h.Name; cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
	cut.Title.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or color
	setRainbow(cut.Title, h.Rainbow)
	local tSize = UDim2.new(0.9, 0, 0, 110)
	cut.Title.Size = UDim2.new(1.6, 0, 0, 200)
	TweenService:Create(cut.Title, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = tSize, TextTransparency = 0 }):Play()
	tween(cut.Title.UIStroke, 0.45, { Transparency = 0.2 })
	cut.Chance.Text = Heights.FormatChance(h.Chance)
	tween(cut.Chance, 0.5, { TextTransparency = 0 })
	sub.Text = Heights.Format(h.Scale) .. "  -  as tall as a skyscraper!"

	task.wait(T_END - T_REVEAL)

	-- OUTRO
	tween(cut.Title, 0.5, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.5, { Transparency = 1 })
	tween(cut.Chance, 0.5, { TextTransparency = 1 }); tween(sub, 0.5, { TextTransparency = 1 })
	tween(glow, 0.5, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
	TweenService:Create(Lighting, TweenInfo.new(0.8), { ClockTime = savedClock }):Play()
	tween(camera, 0.5, { FieldOfView = fov0 })
	tween(cut, 0.5, { BackgroundTransparency = 1 }).Completed:Wait()
	conn:Disconnect()
	fx:Destroy()
	for d, v in pairs(hidden) do if d.Parent then d.LocalTransparencyModifier = v end end
	cut.Visible = false
	camera.FieldOfView = fov0
	camera.CameraType = Enum.CameraType.Custom
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	Lighting.ClockTime = savedClock
	bar.Visible = barWas; cur.Visible = curWas
end

---------------------------------------------------------------- THEMED CUTSCENES
-- Every rare height gets its own little story: an entrance, something during the growth, and a punchline.
local function tPart(parent, size, cf, col, mat, trans, shape)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false
	if shape then p.Shape = shape end
	p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
	p.Transparency = trans or 0; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent; return p
end
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local function easeOut(x) x = math.clamp(x, 0, 1); return 1 - (1 - x) ^ 3 end
local function smooth(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function animate(dur, fn)
	local t0 = os.clock()
	while true do
		local a = math.clamp((os.clock() - t0) / dur, 0, 1)
		fn(a)
		if a >= 1 then break end
		RunService.RenderStepped:Wait()
	end
end
local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter"); e.Rate = 0
	for k, v in pairs(props) do pcall(function() e[k] = v end) end
	e.Parent = parent; return e
end
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local RAINBOW_SEQ = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)) })

local THEMES = {}

---------------- GIANT: basketball hoop, you dunk
THEMES.Giant = { H = 13, W = 7, intro = { "Something is changing...", "You feel... taller?" }, line = "taller than a basketball hoop!",
	build = function(m, face, H, ctx)
		local u = H / 12
		tPart(m, V3(3, 0.6, 3) * u, face * CF(0, 0.3 * u, 1 * u), Color3.fromRGB(70, 70, 76))
		tPart(m, V3(0.5, 10, 0.5) * u, face * CF(0, 5 * u, 1 * u), Color3.fromRGB(90, 92, 100))
		tPart(m, V3(0.4, 0.4, 2) * u, face * CF(0, 9.8 * u, 0), Color3.fromRGB(90, 92, 100))
		tPart(m, V3(6, 3.6, 0.25) * u, face * CF(0, 10.4 * u, -1 * u), Color3.new(1, 1, 1))
		for _, d in ipairs({ { 2, 0.15, 0, 0.6 }, { 2, 0.15, 0, -0.5 }, { 0.15, 1.1, -0.95, 0.05 }, { 0.15, 1.1, 0.95, 0.05 } }) do
			tPart(m, V3(d[1], d[2], 0.1) * u, face * CF(d[3] * u, (10.1 + d[4]) * u, -1.15 * u), Color3.fromRGB(220, 50, 50))
		end
		for k = 0, 7 do
			local ang = k / 8 * math.pi * 2
			tPart(m, V3(0.75, 0.15, 0.15) * u, face * CF(math.cos(ang) * 0.9 * u, 9.4 * u, -2.2 * u + math.sin(ang) * 0.9 * u) * ANG(0, -ang + math.pi / 2, 0), Color3.fromRGB(240, 120, 30))
			tPart(m, V3(0.06, 1.2, 0.06) * u, face * CF(math.cos(ang) * 0.7 * u, 8.8 * u, -2.2 * u + math.sin(ang) * 0.7 * u), Color3.new(1, 1, 1))
		end
		local rim = (face * CF(0, 9.4 * u, -2.2 * u)).Position
		local ball = tPart(ctx.fx, V3(1.1, 1.1, 1.1) * u, CF(rim), Color3.fromRGB(230, 110, 40), nil, 1, Enum.PartType.Ball)
		local confettiAt = tPart(ctx.fx, V3(1, 1, 1), CF(rim), Color3.new(1, 1, 1), nil, 1)
		local confetti = emitter(confettiAt, { Texture = SPARK, Color = RAINBOW_SEQ, LightEmission = 0.6, Size = NumberSequence.new(0.5 * u, 0.2 * u),
			Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(8 * u, 16 * u), SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, -20 * u, 0), Drag = 2 })
		return {
			onReveal = function()
				local start = ctx.cloneTop() + ctx.right * (H * 0.15) - ctx.fwd * 1
				ball.Transparency = 0
				animate(0.7, function(a)
					ball.CFrame = CF(start:Lerp(rim + ctx.up * 1.5 * u, a) + ctx.up * math.sin(a * math.pi) * H * 0.25) * ANG(a * 8, 0, a * 4)
				end)
				animate(0.3, function(a) ball.CFrame = CF((rim + ctx.up * 1.5 * u):Lerp(rim - ctx.up * 3 * u, a)) end)
				ctx.pop("SWISH!", Color3.fromRGB(255, 160, 50))
				confetti:Emit(80)
				ctx.kick(0.6)
				animate(0.5, function(a) ball.CFrame = CF((rim - ctx.up * 3 * u):Lerp(rim - ctx.up * 8 * u, a)) end)
			end,
		}
	end }

---------------- MEGA: a giraffe strolls in and gets the shock of its life
THEMES.Mega = { H = 17, W = 7, rise = false, intro = { "Hooves clop in the distance...", "Someone tall is coming to visit..." }, line = "taller than a giraffe!",
	build = function(m, face, H, ctx)
		local u = H / 16
		local Y, BR = Color3.fromRGB(240, 192, 80), Color3.fromRGB(150, 90, 40)
		for _, x in ipairs({ -1.2, 1.2 }) do for _, z in ipairs({ -2, 2 }) do
			tPart(m, V3(0.7, 6, 0.7) * u, face * CF(x * u, 3 * u, z * u), Y)
			tPart(m, V3(0.8, 0.5, 0.8) * u, face * CF(x * u, 0.25 * u, z * u), Color3.fromRGB(60, 45, 30))
		end end
		tPart(m, V3(3.2, 3, 6) * u, face * CF(0, 7.5 * u, 0), Y)
		tPart(m, V3(1.3, 7, 1.3) * u, face * CF(0, 11.5 * u, -2.6 * u) * ANG(-0.3, 0, 0), Y)
		tPart(m, V3(1.6, 1.5, 3) * u, face * CF(0, 14.9 * u, -4.4 * u), Y)
		for _, x in ipairs({ -0.4, 0.4 }) do
			tPart(m, V3(0.25, 0.9, 0.25) * u, face * CF(x * u, 16 * u, -3.8 * u), BR)
			tPart(m, V3(0.2, 0.25, 0.1) * u, face * CF(x * u * 2, 15.2 * u, -5.0 * u), Color3.new(0, 0, 0))
		end
		local r = Random.new(3)
		for i = 1, 16 do
			local side = (i % 2 == 0) and 1 or -1
			tPart(m, V3(0.1, 0.8, 0.8) * u, face * CF(side * 1.62 * u, (6.4 + r:NextNumber(0, 2.2)) * u, r:NextNumber(-2.6, 2.6) * u), BR)
		end
		tPart(m, V3(0.2, 2.5, 0.2) * u, face * CF(0, 7.5 * u, 3.3 * u) * ANG(0.4, 0, 0), BR)
		local hop, back = 0, 0
		return {
			update = function(t, rise)
				local walk = smooth(rise)
				local bob = math.abs(math.sin(t * 7)) * 0.5 * u * (1 - walk)
				ctx.setObj(CF(ctx.right * (55 * u * (1 - walk)) + ctx.fwd * back + ctx.up * (bob + hop)))
			end,
			onReveal = function()
				ctx.pop("WHOA!", Color3.fromRGB(255, 215, 80))
				animate(0.5, function(a) hop = math.sin(a * math.pi) * 3 * u; back = a * 4 * u end)
				hop = 0
			end,
		}
	end }

---------------- TITAN: a double-decker bus screeches in
THEMES.Titan = { H = 18, W = 22, rise = false, intro = { "You hear a horn in the distance...", "Is that a BUS?!" }, line = "as tall as a double-decker bus!",
	build = function(m, face, H, ctx)
		local u = H / 18
		local RED = Color3.fromRGB(200, 35, 40)
		tPart(m, V3(22, 7.5, 7) * u, face * CF(0, 5.3 * u, 0), RED)
		tPart(m, V3(22, 7.5, 7) * u, face * CF(0, 12.9 * u, 0), RED)
		tPart(m, V3(22.2, 0.6, 7.2) * u, face * CF(0, 16.9 * u, 0), Color3.fromRGB(170, 25, 30))
		tPart(m, V3(22.1, 0.5, 7.1) * u, face * CF(0, 9.1 * u, 0), Color3.fromRGB(235, 235, 235))
		for _, y in ipairs({ 6.6, 13.8 }) do
			tPart(m, V3(20, 3, 0.2) * u, face * CF(0, y * u, -3.55 * u), Color3.fromRGB(40, 55, 75), Enum.Material.Glass)
			for x = -8, 8, 4 do tPart(m, V3(0.4, 3.1, 0.25) * u, face * CF(x * u, y * u, -3.6 * u), RED) end
		end
		local sign = tPart(m, V3(5, 1.2, 0.2) * u, face * CF(-6 * u, 16 * u, -3.6 * u), Color3.fromRGB(255, 210, 60), Enum.Material.Neon)
		for _, x in ipairs({ -7, 7 }) do
			tPart(m, V3(3.2, 3.2, 7.4) * u, face * CF(x * u, 1.6 * u, 0), Color3.fromRGB(25, 25, 28))
			tPart(m, V3(1.4, 1.4, 7.5) * u, face * CF(x * u, 1.6 * u, 0), Color3.fromRGB(150, 150, 155))
		end
		local lights = {
			tPart(m, V3(0.3, 1, 1.2) * u, face * CF(-11.05 * u, 3 * u, -2.5 * u), Color3.fromRGB(255, 240, 180), Enum.Material.Neon),
			tPart(m, V3(0.3, 1, 1.2) * u, face * CF(-11.05 * u, 3 * u, 2.5 * u), Color3.fromRGB(255, 240, 180), Enum.Material.Neon),
		}
		local bounce, arrived = 0, false
		return {
			onRise = function() ctx.pop("HONK HONK!", Color3.fromRGB(255, 210, 60)) end,
			update = function(t, rise)
				local d = easeOut(rise)
				if rise >= 1 and not arrived then arrived = true; ctx.dust:Emit(40); ctx.kick(1.2); ctx.pop("SCREEEECH!", Color3.new(1, 1, 1)) end
				local tilt = (rise > 0.85 and rise < 1) and -0.04 or 0
				ctx.setObj(CF(ctx.right * (-120 * u * (1 - d)) + ctx.up * bounce) * CFrame.fromAxisAngle(ctx.fwd, tilt))
			end,
			onReveal = function()
				ctx.pop("BEEP BEEP!", Color3.fromRGB(255, 240, 180))
				task.spawn(function()
					for i = 1, 4 do
						for _, l in ipairs(lights) do l.Transparency = (i % 2 == 0) and 0 or 0.9 end
						task.wait(0.15)
					end
				end)
				animate(0.8, function(a) bounce = math.sin(a * math.pi * 3) * (1 - a) * 1.2 * u end)
			end,
		}
	end }

---------------- BEHEMOTH: lights flick on, then the roof blows off
THEMES.Behemoth = { H = 24, W = 18, intro = { "Your head bumps the ceiling...", "Houses suddenly look... small." }, line = "taller than a house!",
	build = function(m, face, H, ctx)
		local u = H / 24
		tPart(m, V3(16, 14, 14) * u, face * CF(0, 7 * u, 0), Color3.fromRGB(235, 222, 196))
		local roof = {}
		for i = 0, 4 do
			local p = tPart(m, V3(18, 2, 16 - i * 3.4) * u, face * CF(0, (15 + i * 2) * u, 0), Color3.fromRGB(170 - i * 8, 70, 50))
			table.insert(roof, p)
		end
		local chimney = tPart(m, V3(2, 6, 2) * u, face * CF(5 * u, 20 * u, 2 * u), Color3.fromRGB(150, 150, 155))
		local smoke = emitter(chimney, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(220, 220, 220)), Transparency = NumberSequence.new(0.3, 1),
			Size = NumberSequence.new(2 * u, 6 * u), Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(4 * u, 8 * u), EmissionDirection = Enum.NormalId.Top })
		tPart(m, V3(3, 6, 0.3) * u, face * CF(0, 3 * u, -7.05 * u), Color3.fromRGB(110, 70, 45))
		local windows = {}
		for _, y in ipairs({ 4.5, 10.5 }) do for _, x in ipairs({ -5, 0, 5 }) do
			if not (x == 0 and y == 4.5) then
				local w = tPart(m, V3(3, 3, 0.2) * u, face * CF(x * u, y * u, -7.05 * u), Color3.fromRGB(40, 50, 70), Enum.Material.Glass)
				tPart(m, V3(3.6, 0.4, 0.5) * u, face * CF(x * u, (y - 1.7) * u, -7.1 * u), Color3.new(1, 1, 1))
				table.insert(windows, w)
			end
		end end
		return {
			onGrow = function(g)
				for i, w in ipairs(windows) do
					if g > i / (#windows + 1) and w.Material ~= Enum.Material.Neon then
						w.Material = Enum.Material.Neon; w.Color = Color3.fromRGB(255, 215, 120)
					end
				end
			end,
			onReveal = function()
				ctx.pop("KNOCK KNOCK!", Color3.fromRGB(255, 215, 120))
				smoke:Emit(30)
				local starts = {}
				for i, p in ipairs(roof) do ctx.release(p); starts[i] = p.CFrame end
				animate(1.6, function(a)
					for i, p in ipairs(roof) do
						p.CFrame = starts[i] + ctx.up * (a * H * (1.2 + i * 0.25)) + ctx.right * (a * H * 0.2 * ((i % 2 == 0) and 1 or -1)) * 1
						p.CFrame = p.CFrame * ANG(a * (2 + i), a * i, 0)
					end
				end)
			end,
		}
	end }

---------------- COLOSSAL: the T-Rex stomps in, roars, then gets scared of you
THEMES.Colossal = { H = 32, W = 12, rise = false, intro = { "The ground shakes...", "Something prehistoric is coming..." }, line = "taller than a T-Rex!",
	build = function(m, face, H, ctx)
		local u = H / 32
		local G, G2 = Color3.fromRGB(70, 150, 70), Color3.fromRGB(150, 200, 120)
		for _, x in ipairs({ -3, 3 }) do
			tPart(m, V3(3, 6, 4) * u, face * CF(x * u, 9 * u, 1 * u), G)
			tPart(m, V3(2, 7, 2.4) * u, face * CF(x * u, 3.5 * u, 2 * u), G)
			tPart(m, V3(3, 1, 5) * u, face * CF(x * u, 0.5 * u, 0.5 * u), G)
		end
		tPart(m, V3(8, 9, 13) * u, face * CF(0, 15 * u, 1 * u) * ANG(-0.35, 0, 0), G)
		tPart(m, V3(6, 7, 10) * u, face * CF(0, 15 * u, -0.5 * u) * ANG(-0.35, 0, 0), G2)
		tPart(m, V3(4, 6, 4) * u, face * CF(0, 21 * u, -4.5 * u) * ANG(-0.5, 0, 0), G)
		tPart(m, V3(6, 5, 9) * u, face * CF(0, 26.5 * u, -7 * u), G)
		local jaw = tPart(m, V3(5.4, 1.6, 8) * u, face * CF(0, 23.4 * u, -7.5 * u), G)
		jaw:SetAttribute("Free", true)
		local jawRel = face * CF(0, 23.4 * u, -3.5 * u) -- hinge at the back of the jaw
		for k = -2, 2 do tPart(m, V3(0.4, 0.8, 0.4) * u, face * CF(k * 1.1 * u, 24.6 * u, -11 * u), Color3.new(1, 1, 1)) end
		for _, x in ipairs({ -3.05, 3.05 }) do tPart(m, V3(0.15, 0.8, 1) * u, face * CF(x * u, 27.5 * u, -9 * u), Color3.fromRGB(255, 220, 40), Enum.Material.Neon) end
		for _, x in ipairs({ -3.6, 3.6 }) do tPart(m, V3(1, 3, 1) * u, face * CF(x * u, 17 * u, -5.5 * u) * ANG(-0.8, 0, 0), G) end
		tPart(m, V3(5, 5, 8) * u, face * CF(0, 13 * u, 11 * u), G)
		tPart(m, V3(3.5, 3.5, 8) * u, face * CF(0, 11 * u, 18 * u), G)
		tPart(m, V3(2, 2, 7) * u, face * CF(0, 9 * u, 25 * u), G)
		for i = 0, 4 do tPart(m, V3(0.6, 2.4, 1.6) * u, face * CF(0, (21 + i * 1.4) * u, (6 - i * 2.5) * u) * ANG(0.6, 0, 0), Color3.fromRGB(40, 100, 50)) end
		local roar, lean, steps = 0, 0, 0
		local mouth = (face * CF(0, 24.5 * u, -11.5 * u)).Position
		return {
			update = function(t, rise)
				-- three stomping steps toward you during the rise
				local s = rise * 3
				local stepN = math.floor(s)
				local within = s - stepN
				if stepN > steps and steps < 3 then steps = stepN; ctx.kick(1.4); ctx.dust:Emit(25); if steps == 1 then ctx.pop("STOMP!", Color3.fromRGB(150, 220, 120)) end end
				local dist = (3 - math.min(3, stepN + easeOut(within * 1.6))) * 18 * u
				local bob = (rise < 1) and math.sin(within * math.pi) * 1.5 * u or 0
				ctx.setObj(CF(ctx.fwd * dist + ctx.up * bob) * CFrame.fromAxisAngle(ctx.right, -lean))
				jaw.CFrame = ctx.objT * jawRel * ANG(roar * 0.5, 0, 0) * CF(0, 0, -4 * u)
			end,
			onGrow = function(g)
				if g > 0.05 and roar == 0 then
					roar = 0.01
					ctx.pop("ROAAAAR!", Color3.fromRGB(120, 230, 100))
					ctx.kick(1.5)
					task.spawn(function()
						local ring = tPart(ctx.fx, V3(0.4, 2, 2), CF(mouth) * ANG(0, 0, math.pi / 2), Color3.fromRGB(200, 255, 200), Enum.Material.Neon, 0.3, Enum.PartType.Cylinder)
						animate(0.9, function(a)
							roar = math.sin(math.min(a * 2, 1) * math.pi / 2) * (1 - math.max(0, a - 0.6) / 0.4)
							ring.Size = V3(0.4, 2 + a * H * 2, 2 + a * H * 2); ring.Transparency = 0.3 + a * 0.7
							ring.CFrame = CFrame.lookAt(mouth, mouth - ctx.fwd) * ANG(0, math.pi / 2, 0)
						end)
						ring:Destroy(); roar = 0.001
					end)
				end
			end,
			onReveal = function()
				ctx.pop("...eep.", Color3.fromRGB(200, 255, 200))
				animate(0.8, function(a) lean = smooth(a) * 0.3 end)
			end,
		}
	end }

local function themedCutscene(h, th)
	local LocalPlayer = Players.LocalPlayer
	local Lighting = game:GetService("Lighting")
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local color = h.Color
	local s0 = 1
	pcall(function() s0 = char:GetScale() end)
	local barWas, curWas = bar.Visible, cur.Visible
	result.Visible = false; bar.Visible = false; cur.Visible = false; choice.Visible = false

	local function ensure(name, make) return cut:FindFirstChild(name) or make() end
	local barTop = ensure("BarTop", function()
		local f = Instance.new("Frame"); f.Name = "BarTop"; f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local barBot = ensure("BarBottom", function()
		local f = Instance.new("Frame"); f.Name = "BarBottom"; f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, 1); f.Position = UDim2.fromScale(0, 1); f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local sub = ensure("Subtitle", function()
		local t = Instance.new("TextLabel"); t.Name = "Subtitle"; t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.82); t.Size = UDim2.new(0.8, 0, 0, 30); t.TextScaled = true; t.ZIndex = 16
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
		t.TextColor3 = Color3.new(1, 1, 1); t.Text = ""; t.Parent = cut; return t end)
	cut.Visible = true
	cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	tween(cut, 0.5, { BackgroundTransparency = th.night and 0.55 or 0.7 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	local glow = cut.Glow
	glow.BackgroundColor3 = color; glow.BackgroundTransparency = 1
	local savedClock = Lighting.ClockTime
	if th.night then TweenService:Create(Lighting, TweenInfo.new(2, Enum.EasingStyle.Sine), { ClockTime = 0 }):Play() end

	local cf0, size0 = char:GetBoundingBox()
	local groundY = cf0.Y - size0.Y / 2
	local charH = size0.Y
	local widthRatio = math.max(size0.X, size0.Z) / size0.Y
	local p0 = Vector3.new(hrp.Position.X, groundY, hrp.Position.Z)
	local look = (p0 - camera.CFrame.Position) * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
	local fwd = look.Unit
	local right = fwd:Cross(Vector3.yAxis)
	local up = Vector3.yAxis
	local H, W = th.H, th.W
	local bOffset = (W > 0) and (H * widthRatio / 2 + W / 2 + math.max(3, H * 0.08)) or 0
	local bBase = p0 + right * bOffset
	local mid = p0 + right * (bOffset / 2)
	local face = CFrame.lookAt(bBase, bBase - fwd)

	local fx = Instance.new("Folder"); fx.Name = "ThemeFX"; fx.Parent = workspace.CurrentCamera
	local obj = Instance.new("Model"); obj.Name = "ThemeObject"; obj.Parent = fx
	local extraShake = 0
	local cloneH = charH
	local ctx = { fx = fx, obj = obj, face = face, H = H, W = W, p0 = p0, fwd = fwd, right = right, up = up, bBase = bBase }
	function ctx.kick(n) extraShake = math.max(extraShake, n * math.max(1, H / 60)) end
	function ctx.cloneTop() return p0 + up * cloneH end
	function ctx.pop(text, col)
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.3, 0.3 + (math.random() - 0.5) * 0.12)
		t.Size = UDim2.fromOffset(10, 10); t.TextScaled = true; t.ZIndex = 18; t.Text = text
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.TextColor3 = col or Color3.new(1, 1, 1)
		t.Rotation = math.random(-10, 10); t.Parent = cut
		local st = Instance.new("UIStroke"); st.Thickness = 4; st.Color = Color3.fromRGB(25, 20, 30); st.Parent = t
		TweenService:Create(t, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(math.min(700, 60 + #text * 34), 110) }):Play()
		task.delay(1.2, function()
			tween(t, 0.4, { TextTransparency = 1 }); tween(st, 0.4, { Transparency = 1 })
			task.delay(0.45, function() t:Destroy() end)
		end)
	end
	-- moving the theme object as a whole (parts marked "Free" are animated by the theme itself)
	local objBase = {}
	ctx.objT = CFrame.new()
	function ctx.release(p) objBase[p] = nil end
	function ctx.setObj(offset)
		local T = CFrame.new(bBase) * offset * CFrame.new(-bBase)
		ctx.objT = T
		for p, base in pairs(objBase) do p.CFrame = T * base end
	end

	local dustPart = tPart(fx, V3(math.max(W, 8) * 1.2, 1, math.max(W, 8) * 1.2), CF(bBase + up * 0.5), Color3.new(1, 1, 1), nil, 1)
	ctx.dust = emitter(dustPart, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(200, 185, 160)), Transparency = NumberSequence.new(0.3, 1),
		Size = NumberSequence.new(H * 0.06, H * 0.18), Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(H * 0.06, H * 0.15), SpreadAngle = Vector2.new(70, 70) })

	local ctl = th.build(obj, face, H, ctx) or {}
	for _, p in ipairs(obj:GetDescendants()) do
		if p:IsA("BasePart") and not p:GetAttribute("Free") then objBase[p] = p.CFrame end
	end
	local rises = th.rise ~= false and next(objBase) ~= nil
	if rises then ctx.setObj(CFrame.new(-up * (H + 4))) end

	char.Archivable = true
	local clone = char:Clone()
	char.Archivable = false
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("Sound") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end
	end
	local chum = clone:FindFirstChildOfClass("Humanoid")
	if chum then chum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	clone.Parent = fx
	clone:PivotTo(CFrame.lookAt(hrp.Position, hrp.Position - fwd))
	ctx.clone = clone
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end
	local function setCloneHeight(targetH)
		local _, sz = clone:GetBoundingBox()
		if sz.Y <= 0 then return end
		clone:ScaleTo(clone:GetScale() * targetH / sz.Y)
		local cf2, sz2 = clone:GetBoundingBox()
		clone:PivotTo(clone:GetPivot() + Vector3.new(p0.X - cf2.X, groundY - (cf2.Y - sz2.Y / 2), p0.Z - cf2.Z))
		cloneH = sz2.Y
	end

	local tapeBase = p0 + right * (H * widthRatio / 2 + math.max(2, H * 0.04)) - fwd * 2
	local tapeW = math.max(1.6, H * 0.015)
	local tape = tPart(fx, V3(tapeW, 0.1, 0.2), CF(tapeBase), Color3.fromRGB(255, 215, 40), Enum.Material.Neon)
	local ticks = {}
	local nextTick, tickN = 0, 0
	local tapeSnapped = false
	function ctx.snapTape()
		if tapeSnapped then return end
		tapeSnapped = true
		local hNow = tape.Size.Y
		tape.Transparency = 1
		for _, tk in ipairs(ticks) do tk.Transparency = 1 end
		task.spawn(function()
			local bits = {}
			for i = 1, 8 do
				local y = hNow * (i - 0.5) / 8
				local p = tPart(fx, V3(tapeW, hNow / 8, 0.2), CF(tapeBase + up * y), Color3.fromRGB(255, 215, 40), Enum.Material.Neon)
				table.insert(bits, { part = p, v = V3((math.random() - 0.5) * 2, math.random() * 0.8, (math.random() - 0.5) * 2) * H * 0.6, spin = math.random() * 6 })
			end
			animate(1.5, function(a)
				for _, bt in ipairs(bits) do
					bt.part.CFrame = bt.part.CFrame + bt.v / 60 - up * a * H * 0.02
					bt.part.CFrame = bt.part.CFrame * ANG(bt.spin / 60, bt.spin / 50, 0)
					bt.part.Transparency = a
				end
			end)
		end)
	end

	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local closePos = p0 - fwd * (charH * 3.4) + right * (charH * 1.4) + up * (charH * 0.9)
	local closeLook = p0 + up * (charH * 0.6)
	local D = H * 1.35 + math.max(W, H * 0.5) * 0.35
	local widePos = mid - fwd * D + up * (H * 0.12)
	local T_RISE, T_GROW, T_REVEAL, T_END = 2.4, 5.2, 8.2, 11.8
	local t0 = os.clock()
	local riseDone = false
	local risedOnce = false
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local wideA = smooth((t - T_RISE) / 2.2)
		local lookUp = smooth((t - T_GROW) / (T_REVEAL - T_GROW))
		local pos = closePos:Lerp(widePos, wideA)
		local target = closeLook:Lerp(mid + up * (H * (0.3 + 0.2 * lookUp)), wideA)
		if t > T_REVEAL then pos = mid + CFrame.Angles(0, (t - T_REVEAL) * 0.06, 0) * (pos - mid) end
		local shake = (t < T_RISE and t / T_RISE * 0.4) or (t < T_GROW and 0.8) or (t < T_REVEAL and 0.3) or math.max(0, 1.2 - (t - T_REVEAL) * 1.5)
		shake = shake * math.max(1, H / 90) + extraShake
		extraShake *= 0.9
		camera.CFrame = CFrame.lookAt(pos, target) * CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		local riseA = (t >= T_RISE) and easeOut((t - T_RISE) / (T_GROW - T_RISE - 0.3)) or 0
		if t >= T_RISE and not risedOnce then
			risedOnce = true
			if ctl.onRise then task.spawn(ctl.onRise) end
		end
		if rises and t >= T_RISE and not riseDone then
			ctx.setObj(CFrame.new(-up * ((H + 4) * (1 - riseA))))
			ctx.dust.Rate = (riseA < 1) and 60 or 0
			if riseA >= 1 then riseDone = true; ctx.dust.Rate = 0 end
		end
		if ctl.update then ctl.update(t, (t >= T_RISE) and math.clamp((t - T_RISE) / (T_GROW - T_RISE - 0.3), 0, 1) or 0) end
	end)

	task.spawn(function()
		for _, line in ipairs(th.intro or {}) do
			for i = 1, #line do sub.Text = line:sub(1, i); task.wait(0.03) end
			task.wait(0.4)
		end
	end)
	task.wait(T_GROW)

	sub.Text = ""
	local growStart = os.clock()
	local growDur = T_REVEAL - T_GROW - 0.2
	while true do
		local g = smooth((os.clock() - growStart) / growDur)
		local hNow = charH + (H - charH) * g
		setCloneHeight(hNow)
		if not tapeSnapped then
			tape.Size = V3(tapeW, math.max(0.1, hNow), 0.2)
			tape.CFrame = CF(tapeBase + up * (hNow / 2))
			while nextTick <= hNow do
				local major = (tickN % 5 == 0)
				table.insert(ticks, tPart(fx, V3(tapeW * (major and 2 or 1.4), math.max(0.35, H * 0.004), 0.3), CF(tapeBase + up * nextTick - fwd * 0.15), Color3.fromRGB(30, 30, 30)))
				tickN += 1
				nextTick += H / 30
			end
		end
		if ctl.onGrow then ctl.onGrow(g) end
		local sc = s0 + (h.Scale - s0) * g
		if th.infinite and g > 0.55 then
			local junk = { "#", "%", "@", "!", "?", "&", "0", "1", "9" }
			local s = ""
			for _ = 1, 8 do s ..= junk[math.random(1, #junk)] end
			sub.Text = s .. " ft"
		else
			sub.Text = Heights.Format(sc)
		end
		if g >= 1 then break end
		task.wait()
	end

	if not th.noLaser then
		local headTop = p0 + up * H
		local roof = bBase + up * H
		tPart(fx, V3(math.max(0.6, H * 0.008), math.max(0.6, H * 0.008), (roof - headTop).Magnitude), CFrame.lookAt((headTop + roof) / 2, roof), Color3.fromRGB(255, 60, 60), Enum.Material.Neon)
	end
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 0
	tween(flash, 1, { BackgroundTransparency = 1 })
	TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Back), { FieldOfView = fov0 + 6 }):Play()
	glow.BackgroundTransparency = 0.45
	tween(glow, 3, { BackgroundTransparency = 0.85 })
	cut.Title.Text = h.Name; cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
	cut.Title.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or color
	setRainbow(cut.Title, h.Rainbow)
	local tSize = UDim2.new(0.9, 0, 0, 110)
	cut.Title.Size = UDim2.new(1.6, 0, 0, 200)
	TweenService:Create(cut.Title, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = tSize, TextTransparency = 0 }):Play()
	tween(cut.Title.UIStroke, 0.45, { Transparency = 0.2 })
	cut.Chance.Text = Heights.FormatChance(h.Chance)
	tween(cut.Chance, 0.5, { TextTransparency = 0 })
	sub.Text = (th.infinite and "\u{221E} ft" or Heights.Format(h.Scale)) .. "  -  " .. th.line
	if ctl.onReveal then task.spawn(ctl.onReveal) end

	task.wait(T_END - T_REVEAL)

	tween(cut.Title, 0.5, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.5, { Transparency = 1 })
	tween(cut.Chance, 0.5, { TextTransparency = 1 }); tween(sub, 0.5, { TextTransparency = 1 })
	tween(glow, 0.5, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
	if th.night then TweenService:Create(Lighting, TweenInfo.new(0.8), { ClockTime = savedClock }):Play() end
	tween(camera, 0.5, { FieldOfView = fov0 })
	tween(cut, 0.5, { BackgroundTransparency = 1 }).Completed:Wait()
	conn:Disconnect()
	fx:Destroy()
	for d, v in pairs(hidden) do if d.Parent then d.LocalTransparencyModifier = v end end
	cut.Visible = false
	cut.Position = UDim2.fromScale(0, 0)
	camera.FieldOfView = fov0
	camera.CameraType = Enum.CameraType.Custom
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	if th.night then Lighting.ClockTime = savedClock end
	bar.Visible = barWas; cur.Visible = curWas
end

---------------------------------------------------------------- BRAWL CUTSCENES (Goliath / Hercules)
-- A giant shows up, you beat him in a quick brawl, he shrinks and you take his height.
local function brawlCutscene(h)
	local LocalPlayer = Players.LocalPlayer
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local herc = (h.Name == "Hercules")
	local color = h.Color
	local s0 = 1
	pcall(function() s0 = char:GetScale() end)
	local barWas, curWas = bar.Visible, cur.Visible
	result.Visible = false; bar.Visible = false; cur.Visible = false; choice.Visible = false

	-- overlay
	local function ensure(name, make) return cut:FindFirstChild(name) or make() end
	local barTop = ensure("BarTop", function()
		local f = Instance.new("Frame"); f.Name = "BarTop"; f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local barBot = ensure("BarBottom", function()
		local f = Instance.new("Frame"); f.Name = "BarBottom"; f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, 1); f.Position = UDim2.fromScale(0, 1); f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local sub = ensure("Subtitle", function()
		local t = Instance.new("TextLabel"); t.Name = "Subtitle"; t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.82); t.Size = UDim2.new(0.8, 0, 0, 30); t.TextScaled = true; t.ZIndex = 16
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
		t.TextColor3 = Color3.new(1, 1, 1); t.Text = ""; t.Parent = cut; return t end)
	cut.Visible = true; cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	tween(cut, 0.5, { BackgroundTransparency = 0.7 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	local glow = cut.Glow; glow.BackgroundColor3 = color; glow.BackgroundTransparency = 1
	local function pop(text, col)
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.35, 0.32 + (math.random() - 0.5) * 0.16)
		t.Size = UDim2.fromOffset(10, 10); t.TextScaled = true; t.ZIndex = 18; t.Text = text
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.TextColor3 = col or Color3.new(1, 1, 1)
		t.Rotation = math.random(-12, 12); t.Parent = cut
		local st = Instance.new("UIStroke"); st.Thickness = 4; st.Color = Color3.fromRGB(25, 20, 30); st.Parent = t
		TweenService:Create(t, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(math.min(600, 60 + #text * 36), 110) }):Play()
		task.delay(0.7, function()
			tween(t, 0.3, { TextTransparency = 1 }); tween(st, 0.3, { Transparency = 1 })
			task.delay(0.35, function() t:Destroy() end)
		end)
	end
	local function say(text)
		sub.Text = ""
		task.spawn(function() for i = 1, #text do sub.Text = text:sub(1, i); task.wait(0.025) end end)
	end

	-- geometry
	local cf0, size0 = char:GetBoundingBox()
	local groundY = cf0.Y - size0.Y / 2
	local charH = size0.Y
	local baseH = charH / s0
	local H = baseH * h.Scale -- the giant's height = your height after you win
	local p0 = Vector3.new(hrp.Position.X, groundY, hrp.Position.Z)
	local look = (p0 - camera.CFrame.Position) * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
	local fwd = look.Unit
	local right = fwd:Cross(Vector3.yAxis)
	local up = Vector3.yAxis
	local D = H * 0.45 + charH * 2.5
	local ePos = p0 + fwd * D
	local mid = (p0 + ePos) / 2
	local fx = Instance.new("Folder"); fx.Name = "BrawlFX"; fx.Parent = workspace.CurrentCamera

	---------------- the giant (blocky rig, sizes in "rig units" times E.s)
	local E = { s = H / 5.4, pos = ePos + up * H * 3, dir = -fwd, lean = 0, la = 0, ra = 0, ll = 0, rl = 0, bob = 0, ko = false }
	local es0 = E.s
	local enemy = Instance.new("Model"); enemy.Name = "Giant"; enemy.Parent = fx
	local body, unit, extras = {}, {}, {}
	local SKIN = herc and Color3.fromRGB(215, 160, 110) or Color3.fromRGB(195, 145, 105)
	local function bp(name, size, col, mat)
		local p = tPart(enemy, size, CFrame.new(), col, mat); p.Name = name; body[name] = p; unit[p] = size; return p
	end
	local function ex(on, size, off, col, mat, shape)
		local p = tPart(enemy, size, CFrame.new(), col, mat, 0, shape)
		table.insert(extras, { part = p, on = on, unit = size, off = off })
		return p
	end
	if herc then
		bp("Torso", Vector3.new(2, 2, 1), SKIN); bp("Head", Vector3.new(1.25, 1.25, 1.25), SKIN)
		bp("LArm", Vector3.new(1, 2, 1), SKIN); bp("RArm", Vector3.new(1, 2, 1), SKIN)
		bp("LLeg", Vector3.new(1, 2, 1), SKIN); bp("RLeg", Vector3.new(1, 2, 1), SKIN)
		local GOLD = Color3.fromRGB(245, 195, 60)
		ex("Torso", Vector3.new(2.1, 1.4, 1.1), CFrame.new(0, 0.25, 0), GOLD, Enum.Material.Metal)
		ex("Torso", Vector3.new(2.15, 0.9, 1.15), CFrame.new(0, -1.15, 0), Color3.fromRGB(150, 55, 40), Enum.Material.Fabric)
		ex("Torso", Vector3.new(1.9, 3.2, 0.15), CFrame.new(0, -0.5, 0.62), Color3.fromRGB(200, 30, 40), Enum.Material.Fabric)
		ex("Head", Vector3.new(1.32, 0.3, 1.32), CFrame.new(0, 0.62, 0), Color3.fromRGB(80, 50, 30))
		ex("Head", Vector3.new(1.42, 0.22, 1.42), CFrame.new(0, 0.42, 0), Color3.fromRGB(70, 160, 60))
		for _, arm in ipairs({ "LArm", "RArm" }) do ex(arm, Vector3.new(1.1, 0.35, 1.1), CFrame.new(0, -0.55, 0), GOLD, Enum.Material.Metal) end
		for _, leg in ipairs({ "LLeg", "RLeg" }) do ex(leg, Vector3.new(1.06, 0.5, 1.2), CFrame.new(0, -0.8, -0.1), Color3.fromRGB(120, 80, 45)) end
	else
		bp("Torso", Vector3.new(2, 2, 1), Color3.fromRGB(125, 85, 50)); bp("Head", Vector3.new(1.25, 1.25, 1.25), SKIN)
		bp("LArm", Vector3.new(1, 2, 1), SKIN); bp("RArm", Vector3.new(1, 2, 1), SKIN)
		bp("LLeg", Vector3.new(1, 2, 1), Color3.fromRGB(80, 55, 35)); bp("RLeg", Vector3.new(1, 2, 1), Color3.fromRGB(80, 55, 35))
		local BRONZE = Color3.fromRGB(190, 130, 60)
		ex("Head", Vector3.new(1.38, 0.55, 1.38), CFrame.new(0, 0.55, 0), BRONZE, Enum.Material.Metal)
		ex("Head", Vector3.new(0.22, 0.65, 1.25), CFrame.new(0, 0.95, 0), Color3.fromRGB(180, 30, 35))
		ex("Head", Vector3.new(1.1, 0.6, 0.3), CFrame.new(0, -0.45, -0.56), Color3.fromRGB(85, 55, 30))
		ex("Torso", Vector3.new(2.06, 0.3, 1.06), CFrame.new(0, -0.8, 0), Color3.fromRGB(50, 35, 25))
		ex("Torso", Vector3.new(1.4, 1.2, 0.1), CFrame.new(0, 0.3, -0.55), BRONZE, Enum.Material.Metal)
		ex("LArm", Vector3.new(0.25, 1.9, 1.9), CFrame.new(-0.65, -0.4, 0), BRONZE, Enum.Material.Metal)
		ex("RArm", Vector3.new(0.55, 2.6, 0.55), CFrame.new(0, -2.1, -0.3), Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
		ex("RArm", Vector3.new(0.95, 1.1, 0.95), CFrame.new(0, -3.3, -0.3), Color3.fromRGB(95, 65, 40), Enum.Material.Wood)
	end
	-- angry face
	local fg = Instance.new("SurfaceGui"); fg.Face = Enum.NormalId.Front; fg.LightInfluence = 0.5; fg.Parent = body.Head
	local function fframe(x, y, w, hgt, rot)
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(x, y); f.Size = UDim2.fromScale(w, hgt)
		f.Rotation = rot or 0; f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0; f.Parent = fg; return f
	end
	local eyes = {}
	for _, sd in ipairs({ -1, 1 }) do
		table.insert(eyes, fframe(0.5 + sd * 0.18, 0.42, 0.1, 0.17))
		fframe(0.5 + sd * 0.18, 0.27, 0.22, 0.06, -sd * 20)
	end
	fframe(0.5, 0.72, 0.34, 0.07)
	-- dizzy stars for the knockout
	local stars = {}
	for k = 1, 3 do
		local st = tPart(fx, Vector3.new(1, 1, 1), CFrame.new(), Color3.fromRGB(255, 230, 60), Enum.Material.Neon, 1)
		table.insert(stars, st)
	end
	local function updateEnemy(t)
		local s = E.s
		for p, u in pairs(unit) do p.Size = u * s end
		local feet = CFrame.lookAt(E.pos, E.pos + E.dir) * CFrame.Angles(E.lean, 0, 0)
		local r = feet * CFrame.new(0, 3 * s + E.bob, 0)
		body.Torso.CFrame = r
		body.Head.CFrame = r * CFrame.new(0, 1.625 * s, 0)
		body.LArm.CFrame = r * CFrame.new(-1.5 * s, 0.9 * s, 0) * CFrame.Angles(E.la, 0, 0) * CFrame.new(0, -0.9 * s, 0)
		body.RArm.CFrame = r * CFrame.new(1.5 * s, 0.9 * s, 0) * CFrame.Angles(E.ra, 0, 0) * CFrame.new(0, -0.9 * s, 0)
		body.LLeg.CFrame = r * CFrame.new(-0.5 * s, -1 * s, 0) * CFrame.Angles(E.ll, 0, 0) * CFrame.new(0, -1 * s, 0)
		body.RLeg.CFrame = r * CFrame.new(0.5 * s, -1 * s, 0) * CFrame.Angles(E.rl, 0, 0) * CFrame.new(0, -1 * s, 0)
		for _, e in ipairs(extras) do
			e.part.Size = e.unit * s
			e.part.CFrame = body[e.on].CFrame * CFrame.new(e.off.Position * s) * e.off.Rotation
		end
		for k, st in ipairs(stars) do
			st.Transparency = E.ko and 0 or 1
			if E.ko then
				local a = t * 4 + k / 3 * math.pi * 2
				st.Size = Vector3.new(0.5, 0.5, 0.5) * s
				st.CFrame = body.Head.CFrame * CFrame.new(math.cos(a) * s, 1.1 * s, math.sin(a) * s) * CFrame.Angles(t * 3, t * 2, 0)
			end
		end
	end

	---------------- you (a copy of your avatar; the real one is hidden)
	char.Archivable = true
	local clone = char:Clone()
	char.Archivable = false
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("Sound") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end
	end
	local chum = clone:FindFirstChildOfClass("Humanoid")
	if chum then chum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	clone.Parent = fx
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end
	local cloneH = charH
	local pivotOffset
	local function measure()
		local box, sz = clone:GetBoundingBox()
		cloneH = sz.Y
		pivotOffset = box:ToObjectSpace(clone:GetPivot())
	end
	local function placeClone(feet, dir, tilt)
		local cfm = CFrame.lookAt(feet, feet + dir) * CFrame.new(0, cloneH / 2, 0) * (tilt or CFrame.new())
		clone:PivotTo(cfm * pivotOffset)
	end
	local function setCloneHeight(targetH)
		local _, sz = clone:GetBoundingBox()
		if sz.Y > 0 then clone:ScaleTo(clone:GetScale() * targetH / sz.Y) end
		measure()
	end
	measure()
	local cloneFeet = p0
	placeClone(cloneFeet, fwd)

	---------------- camera + per-frame updates
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local shake = 0
	local camDist = 1
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		updateEnemy(t)
		local focusH = math.max(H, cloneH) * 0.45
		local camPos = mid - fwd * (H * 0.75 * camDist + charH * 3) + right * (H * 0.95 * camDist + charH * 2) + up * (H * 0.35)
		local target = mid + up * focusH
		camera.CFrame = CFrame.lookAt(camPos, target) * CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		shake *= 0.88
	end)
	local function kick(n) shake = math.max(shake, n * math.max(1, H / 40)) end
	local sparkAt = tPart(fx, Vector3.new(1, 1, 1), CFrame.new(), Color3.new(1, 1, 1), nil, 1)
	local sparks = emitter(sparkAt, { Texture = SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 240, 160), color), LightEmission = 1,
		Size = NumberSequence.new(E.s * 0.6, 0), Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(E.s * 4, E.s * 9), SpreadAngle = Vector2.new(180, 180) })
	local dustAt = tPart(fx, Vector3.new(1, 1, 1), CFrame.new(ePos), Color3.new(1, 1, 1), nil, 1)
	local dust = emitter(dustAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(200, 185, 160)), Transparency = NumberSequence.new(0.3, 1),
		Size = NumberSequence.new(E.s * 1.5, E.s * 4), Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(E.s * 2, E.s * 5), SpreadAngle = Vector2.new(180, 20) })

	---------------- 1. entrance
	say(herc and "The heavens rumble..." or "The ground starts to shake...")
	task.wait(1.2)
	if herc then
		-- marble columns rise around you like an arena
		local cols = {}
		for k = 0, 5 do
			local a = math.pi * (0.15 + k * 0.14) -- far side, away from the camera
			local dirv = (-right * math.cos(a) + fwd * math.sin(a))
			local cp = mid + dirv * (D * 0.5 + H * 0.55)
			local colH = H * 0.95
			local col = tPart(fx, Vector3.new(colH, H * 0.12, H * 0.12), CFrame.new(cp - up * colH) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(238, 234, 226), Enum.Material.Marble, 0, Enum.PartType.Cylinder)
			local cap = tPart(fx, Vector3.new(H * 0.17, H * 0.04, H * 0.17), CFrame.new(cp + up * (H * 0.02 - colH)), Color3.fromRGB(225, 220, 210), Enum.Material.Marble)
			local base = tPart(fx, Vector3.new(H * 0.17, H * 0.04, H * 0.17), CFrame.new(cp + up * (H * 0.02 - colH)), Color3.fromRGB(225, 220, 210), Enum.Material.Marble)
			table.insert(cols, { col, cap, base, cp, colH })
		end
		dustAt.CFrame = CFrame.new(mid); dust:Emit(40)
		animate(1.0, function(a)
			local e = easeOut(a)
			for _, c in ipairs(cols) do
				local y = -c[5] * (1 - e)
				c[1].CFrame = CFrame.new(c[4] + up * (c[5] / 2 + y)) * CFrame.Angles(0, 0, math.pi / 2)
				c[2].CFrame = CFrame.new(c[4] + up * (c[5] + H * 0.02 + y))
				c[3].CFrame = CFrame.new(c[4] + up * (H * 0.02 + y))
			end
			shake = math.max(shake, 0.6)
		end)
	end
	-- the giant drops from the sky
	animate(0.6, function(a) E.pos = ePos + up * H * 3 * (1 - a * a) end)
	E.pos = ePos
	dustAt.CFrame = CFrame.new(ePos); dust:Emit(50)
	kick(2.5)
	pop("BOOM!", color)
	task.wait(0.4)
	say(herc and "HERCULES: \"You dare challenge the strongest hero?\"" or "GOLIATH: \"Who dares roll on MY island?!\"")
	animate(0.6, function(a) E.la = -0.6 * a; E.ra = -0.6 * a; E.lean = -0.08 * math.sin(a * math.pi) end)
	task.wait(0.9)

	---------------- 2. (Hercules) the boulder
	local function lunge(target, dur)
		local from = cloneFeet
		animate(dur, function(a)
			local p = from:Lerp(target, easeOut(a)) + up * math.sin(a * math.pi) * cloneH * 1.2
			placeClone(p, (ePos - p) * Vector3.new(1, 0, 1), CFrame.Angles(-0.5 * a, 0, 0))
		end)
		cloneFeet = target
	end
	if herc then
		say("He throws a boulder!")
		local boulder = tPart(fx, Vector3.new(1, 1, 1) * E.s * 1.8, body.RArm.CFrame, Color3.fromRGB(120, 115, 110), Enum.Material.Slate, 0, Enum.PartType.Ball)
		animate(0.5, function(a) E.ra = math.pi * 0.9 * a; boulder.CFrame = body.RArm.CFrame * CFrame.new(0, -1.5 * E.s, 0) end)
		local bFrom = boulder.Position
		local bTo = p0 + up * cloneH * 0.6 + fwd * charH * 1.5
		animate(0.55, function(a)
			E.ra = math.pi * 0.9 * (1 - a)
			boulder.CFrame = CFrame.new(bFrom:Lerp(bTo, a) + up * math.sin(a * math.pi) * H * 0.3) * CFrame.Angles(a * 6, a * 4, 0)
			placeClone(cloneFeet, fwd, CFrame.Angles(-0.4 * a, 0, 0))
		end)
		-- you punch it to pieces
		sparkAt.CFrame = boulder.CFrame; sparks:Emit(40)
		pop("SMASH!", Color3.fromRGB(255, 200, 80)); kick(2)
		local bits = {}
		for k = 1, 10 do
			local b = tPart(fx, Vector3.new(1, 1, 1) * E.s * math.random(3, 7) / 10, boulder.CFrame, Color3.fromRGB(120, 115, 110), Enum.Material.Slate)
			table.insert(bits, { b, Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5).Unit * E.s * 20 })
		end
		boulder:Destroy()
		task.spawn(function()
			animate(1, function(a) for _, b in ipairs(bits) do b[1].CFrame = b[1].CFrame + b[2] / 60 - up * a * E.s * 0.6; b[1].Transparency = a end end)
			for _, b in ipairs(bits) do b[1]:Destroy() end
		end)
		placeClone(cloneFeet, fwd)
		task.wait(0.3)
	end

	---------------- 3. the brawl
	say(herc and "A battle of legends!" or "Take him down!")
	local words = herc and { "POW!", "WHAM!", "BAM!", "KAPOW!", "CRACK!", "BOOM!", "SMASH!", "WHACK!" } or { "POW!", "BAM!", "WHAM!", "SMASH!", "WHACK!", "KAPOW!" }
	local wordCols = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 210, 70), Color3.fromRGB(110, 200, 255), Color3.fromRGB(255, 150, 60), Color3.fromRGB(190, 120, 255) }
	for i, w in ipairs(words) do
		local side = (i % 2 == 0) and 1 or -1
		local torsoPos = body.Torso.Position
		local contact = torsoPos - E.dir * E.s * 0.9 + right * side * E.s * 0.8
		local target = Vector3.new(contact.X, math.max(groundY, contact.Y - cloneH * 0.6), contact.Z)
		lunge(target, herc and 0.16 or 0.2)
		sparkAt.CFrame = CFrame.new(contact); sparks:Emit(25)
		pop(w, wordCols[(i - 1) % #wordCols + 1]); kick(1.4)
		task.spawn(function()
			animate(0.3, function(a) E.lean = -0.28 * math.sin(a * math.pi); E.la = -0.4 + 0.6 * math.sin(a * math.pi) end)
		end)
		task.wait(herc and 0.18 or 0.25)
		-- every other hit the giant swings back and misses
		if i % 2 == 0 and i < #words then
			local hop = p0 + right * (-side) * charH * 1.5 + fwd * charH
			animate(0.35, function(a)
				E.ra = math.pi * 0.85 * math.sin(a * math.pi)
				local p = cloneFeet:Lerp(hop, a) + up * math.sin(a * math.pi) * cloneH * 1.5
				placeClone(p, fwd)
			end)
			cloneFeet = hop
			dustAt.CFrame = CFrame.new(hop + fwd * charH * 2); dust:Emit(20); kick(1)
			if herc then pop("MISS!", Color3.fromRGB(220, 220, 230)) end
		end
	end

	---------------- 4. knockout
	lunge(Vector3.new(body.Torso.Position.X, groundY, body.Torso.Position.Z) - E.dir * E.s * 1.2, 0.2)
	sparkAt.CFrame = body.Head.CFrame; sparks:Emit(60)
	flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0.2; tween(flash, 0.5, { BackgroundTransparency = 1 })
	pop("K.O.!", Color3.fromRGB(255, 70, 70)); kick(3)
	for _, e in ipairs(eyes) do e.Size = UDim2.fromScale(0.14, 0.04) end
	animate(0.8, function(a) E.lean = -1.35 * (a * a); E.la = -1.2 * a; E.ra = -1.2 * a end)
	E.ko = true
	dustAt.CFrame = CFrame.new(ePos + E.dir * -1 * H * 0.5); dust:Emit(60); kick(2.5)
	-- step back to where you started
	animate(0.4, function(a) placeClone(cloneFeet:Lerp(p0, a) + up * math.sin(a * math.pi) * cloneH, fwd) end)
	cloneFeet = p0
	placeClone(p0, fwd)
	task.wait(0.4)

	---------------- 5. you take his height
	say("You take his height!")
	local beam = tPart(fx, Vector3.new(1, 1, 1), CFrame.new(), herc and Color3.fromRGB(255, 220, 90) or Color3.fromRGB(255, 150, 60), Enum.Material.Neon, 0.3)
	local bolts = {}
	if herc then for k = 1, 4 do table.insert(bolts, tPart(fx, Vector3.new(1, 1, 1), CFrame.new(), Color3.fromRGB(255, 245, 180), Enum.Material.Neon)) end end
	local aura = emitter(sparkAt, { Texture = SPARK, Color = ColorSequence.new(color), LightEmission = 1, Size = NumberSequence.new(charH * 0.4, 0),
		Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(charH, charH * 3), SpreadAngle = Vector2.new(180, 180), Rate = 0 })
	aura.Rate = 60
	tween(glow, 0.5, { BackgroundTransparency = 0.6 })
	local growStart = os.clock()
	local growDur = 2.4
	while true do
		local g = smooth((os.clock() - growStart) / growDur)
		E.s = es0 * (1 - 0.78 * g)
		setCloneHeight(charH + (H - charH) * g)
		placeClone(p0, fwd)
		local from = body.Head.Position
		local to = p0 + up * cloneH * 0.6
		local len = (to - from).Magnitude
		beam.Size = Vector3.new(math.max(0.3, H * 0.02), math.max(0.3, H * 0.02), len)
		beam.CFrame = CFrame.lookAt((from + to) / 2, to)
		beam.Transparency = 0.25 + math.sin(os.clock() * 20) * 0.15
		sparkAt.CFrame = CFrame.new(to)
		for k, b in ipairs(bolts) do
			local a1 = from:Lerp(to, (k - 1) / #bolts) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * H * 0.08
			local a2 = from:Lerp(to, k / #bolts) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * H * 0.08
			b.Size = Vector3.new(H * 0.012, H * 0.012, (a2 - a1).Magnitude)
			b.CFrame = CFrame.lookAt((a1 + a2) / 2, a2)
		end
		if herc and math.random() < 0.08 then
			flash.BackgroundColor3 = Color3.fromRGB(255, 240, 180); flash.BackgroundTransparency = 0.7; tween(flash, 0.12, { BackgroundTransparency = 1 })
		end
		sub.Text = Heights.Format(s0 + (h.Scale - s0) * g)
		if g >= 1 then break end
		task.wait()
	end
	aura.Rate = 0
	beam:Destroy(); for _, b in ipairs(bolts) do b:Destroy() end

	---------------- 6. reveal
	flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0; tween(flash, 0.9, { BackgroundTransparency = 1 })
	kick(1.5)
	cut.Title.Text = h.Name; cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
	cut.Title.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or color
	setRainbow(cut.Title, h.Rainbow)
	local tSize = UDim2.new(0.9, 0, 0, 110)
	cut.Title.Size = UDim2.new(1.6, 0, 0, 200)
	TweenService:Create(cut.Title, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = tSize, TextTransparency = 0 }):Play()
	tween(cut.Title.UIStroke, 0.45, { Transparency = 0.2 })
	cut.Chance.Text = Heights.FormatChance(h.Chance)
	tween(cut.Chance, 0.5, { TextTransparency = 0 })
	sub.Text = Heights.Format(h.Scale) .. "  -  you took " .. (herc and "Hercules'" or "Goliath's") .. " height!"
	task.wait(3)

	---------------- outro
	tween(cut.Title, 0.5, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.5, { Transparency = 1 })
	tween(cut.Chance, 0.5, { TextTransparency = 1 }); tween(sub, 0.5, { TextTransparency = 1 })
	tween(glow, 0.5, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
	tween(cut, 0.5, { BackgroundTransparency = 1 }).Completed:Wait()
	conn:Disconnect()
	fx:Destroy()
	for d, v in pairs(hidden) do if d.Parent then d.LocalTransparencyModifier = v end end
	cut.Visible = false
	camera.FieldOfView = fov0
	camera.CameraType = Enum.CameraType.Custom
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	bar.Visible = barWas; cur.Visible = curWas
end

-- Cinematic cutscene for rare heights. Tier 1: 1 in 250+, tier 2: 1 in 777+, tier 3: 1 in 5000+.
local function cutscene(h)
	if h.Name == "Skyscraper" then return skyscraperCutscene(h) end
	if h.Name == "Goliath" or h.Name == "Hercules" then return brawlCutscene(h) end
	if THEMES[h.Name] then return themedCutscene(h, THEMES[h.Name]) end
	local LocalPlayer = Players.LocalPlayer
	local Lighting = game:GetService("Lighting")
	local tier = (h.Chance >= 5000 and 3) or (h.Chance >= 777 and 2) or 1
	local buildTime = ({ 1.1, 2.3, 3.6 })[tier]
	local holdTime = ({ 1.7, 2.3, 3.0 })[tier]
	local color = h.Color
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local s = 1
	if char then pcall(function() s = char:GetScale() end) end

	-- hide normal UI
	local barWas, curWas = bar.Visible, cur.Visible
	result.Visible = false; bar.Visible = false; cur.Visible = false; choice.Visible = false

	-- overlay pieces (created once)
	local function ensure(name, make) return cut:FindFirstChild(name) or make() end
	local barTop = ensure("BarTop", function()
		local f = Instance.new("Frame"); f.Name = "BarTop"; f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local barBot = ensure("BarBottom", function()
		local f = Instance.new("Frame"); f.Name = "BarBottom"; f.BackgroundColor3 = Color3.new(0, 0, 0); f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, 1); f.Position = UDim2.fromScale(0, 1); f.Size = UDim2.fromScale(1, 0); f.ZIndex = 15; f.Parent = cut; return f end)
	local sub = ensure("Subtitle", function()
		local t = Instance.new("TextLabel"); t.Name = "Subtitle"; t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.82); t.Size = UDim2.new(0.8, 0, 0, 30); t.TextScaled = true; t.ZIndex = 16
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
		t.TextColor3 = Color3.new(1, 1, 1); t.Text = ""; t.Parent = cut; return t end)

	cut.Visible = true
	cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	tween(cut, 0.5, { BackgroundTransparency = tier == 3 and 0.45 or 0.6 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	local glow = cut.Glow
	glow.BackgroundColor3 = color; glow.BackgroundTransparency = 1

	-- tier 3 turns day into night
	local savedClock = Lighting.ClockTime
	if tier == 3 then
		TweenService:Create(Lighting, TweenInfo.new(buildTime * 0.8, Enum.EasingStyle.Sine), { ClockTime = 0 }):Play()
	end

	-- world effects around the player (local only)
	local fx = Instance.new("Folder"); fx.Name = "RarityFX"; fx.Parent = workspace.CurrentCamera
	local beam, rings, disc
	local origin = hrp and (hrp.Position - Vector3.new(0, 3 * s, 0)) or camera.CFrame.Position
	local function fxPart(size, cf, col, trans)
		local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CastShadow = false
		p.Material = Enum.Material.Neon; p.Size = size; p.CFrame = cf; p.Color = col; p.Transparency = trans or 0; p.Parent = fx
		return p
	end
	if hrp then
		beam = fxPart(Vector3.new(4 * s, 0.2, 4 * s), CFrame.new(origin), color, 0.45)
		local sp = Instance.new("ParticleEmitter")
		sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"; sp.LightEmission = 1
		sp.Color = ColorSequence.new(color); sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2 * s), NumberSequenceKeypoint.new(1, 0) })
		sp.Lifetime = NumberRange.new(1.2, 2); sp.Rate = 25 * tier; sp.Speed = NumberRange.new(6 * s, 12 * s)
		sp.SpreadAngle = Vector2.new(25, 25); sp.EmissionDirection = Enum.NormalId.Top; sp.Parent = beam
		rings = {}
		for r = 1, tier + 1 do
			local ring = { radius = (5 + r * 2.2) * s, height = r * 2.5 * s, speed = (r % 2 == 0 and -1 or 1) * (1 + r * 0.3), cubes = {} }
			for k = 1, 10 + r * 2 do
				table.insert(ring.cubes, fxPart(Vector3.new(0.9, 0.9, 0.9) * s, CFrame.new(origin), color:Lerp(Color3.new(1, 1, 1), 0.3), 0.1))
			end
			table.insert(rings, ring)
		end
	end

	-- camera
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local a0 = hrp and math.atan2(camera.CFrame.Position.Z - hrp.Position.Z, camera.CFrame.Position.X - hrp.Position.X) or 0
	local t0 = os.clock()
	local phase = "build"
	local revealAt = buildTime
	local endAt = buildTime + holdTime
	local flashCD = 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		local build = math.clamp(t / buildTime, 0, 1)
		local after = math.max(0, t - revealAt)
		-- camera orbit
		if hrp then
			local ang = a0 + t * (0.35 + tier * 0.1)
			local dist = (tier == 3 and (34 - 20 * build) or (22 - 8 * build)) * s
			if after > 0 then dist = dist + after * 2 * s end
			local camPos = hrp.Position + Vector3.new(math.cos(ang) * dist, (2 + build * 3) * s, math.sin(ang) * dist)
			local shake = (phase == "build" and build * 0.25 * tier or math.max(0, 1.2 - after) * 0.8) * s * 0.4
			camera.CFrame = CFrame.lookAt(camPos, hrp.Position + Vector3.new(0, 1.5 * s, 0))
				* CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		end
		-- beam grows
		if beam then
			local hgt = (phase == "build" and build * 70 or 70 + after * 40) * s
			local wdt = (phase == "build" and (3 + build * 2) or (5 + math.sin(after * 8) * 0.5)) * s
			beam.Size = Vector3.new(wdt, hgt, wdt)
			beam.CFrame = CFrame.new(origin + Vector3.new(0, hgt / 2, 0)) * CFrame.Angles(0, t * 2, 0)
		end
		-- orbiting cubes
		if rings then
			for ri, ring in ipairs(rings) do
				local n = #ring.cubes
				local spread = after > 0 and (1 + after * 3) or 1
				for k, c in ipairs(ring.cubes) do
					local ang = t * ring.speed + k / n * math.pi * 2
					local y = ring.height * (0.3 + build) + math.sin(t * 2 + k) * 0.6 * s
					c.CFrame = CFrame.new(origin + Vector3.new(math.cos(ang) * ring.radius * spread, y, math.sin(ang) * ring.radius * spread)) * CFrame.Angles(t * 2, t * 3, 0)
					if after > 0 then c.Transparency = math.min(1, 0.1 + after * 0.6) end
				end
			end
		end
		-- tier 3: lightning-like colour pulses during build-up
		if tier == 3 and phase == "build" and build > 0.3 then
			flashCD -= dt
			if flashCD <= 0 then
				flashCD = 0.35 + math.random() * 0.4
				flash.BackgroundColor3 = color
				flash.BackgroundTransparency = 0.6
				tween(flash, 0.25, { BackgroundTransparency = 1 })
			end
		end
	end)

	-- build-up text
	local lines = ({
		{ "" },
		{ "Something big is coming..." },
		{ "The ground begins to shake...", "Something enormous is coming..." },
	})[tier]
	task.spawn(function()
		local per = buildTime / #lines
		for _, line in ipairs(lines) do
			for i = 1, #line do
				if phase ~= "build" then return end
				sub.Text = line:sub(1, i)
				task.wait(math.min(0.04, per * 0.5 / math.max(1, #line)))
			end
			task.wait(per * 0.5)
		end
	end)
	-- chance counter climbs during build-up (tiers 2+)
	if tier >= 2 then
		task.spawn(function()
			cut.Chance.TextTransparency = 0.2
			local steps = 24
			for i = 1, steps do
				if phase ~= "build" then return end
				local v = math.floor(2 * (h.Chance / 2) ^ (i / steps))
				cut.Chance.Text = Heights.FormatChance(v)
				task.wait(buildTime * 0.85 / steps)
			end
		end)
	end
	-- FOV pulls in during build
	tween(camera, buildTime, { FieldOfView = fov0 - 8 * tier })

	task.wait(buildTime)
	phase = "reveal"

	-- REVEAL
	sub.Text = ""
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 0
	tween(flash, 0.9, { BackgroundTransparency = 1 })
	TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Back), { FieldOfView = fov0 + 4 }):Play()
	glow.BackgroundTransparency = 0.4
	tween(glow, holdTime, { BackgroundTransparency = 0.85 })
	cut.Title.Text = h.Name; cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
	cut.Title.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or color
	setRainbow(cut.Title, h.Rainbow)
	local tSize = UDim2.new(0.9, 0, 0, 110)
	cut.Title.Size = UDim2.new(1.6, 0, 0, 200)
	TweenService:Create(cut.Title, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = tSize, TextTransparency = 0 }):Play()
	tween(cut.Title.UIStroke, 0.45, { Transparency = 0.2 })
	cut.Chance.Text = Heights.FormatChance(h.Chance)
	tween(cut.Chance, 0.5, { TextTransparency = 0 })
	sub.Text = Heights.Format(h.Scale)
	-- shockwave ring on the ground
	if hrp then
		disc = Instance.new("Part"); disc.Shape = Enum.PartType.Cylinder; disc.Anchored = true; disc.CanCollide = false; disc.CanQuery = false
		disc.Material = Enum.Material.Neon; disc.Color = color; disc.Transparency = 0.3; disc.CastShadow = false
		disc.Size = Vector3.new(0.4, 4, 4); disc.CFrame = CFrame.new(origin + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2); disc.Parent = fx
		TweenService:Create(disc, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { Size = Vector3.new(0.4, 140 * s, 140 * s), Transparency = 1 }):Play()
	end

	task.wait(holdTime)
	phase = "end"

	-- OUTRO
	tween(cut.Title, 0.5, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.5, { Transparency = 1 })
	tween(cut.Chance, 0.5, { TextTransparency = 1 }); tween(sub, 0.5, { TextTransparency = 1 })
	tween(glow, 0.5, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
	if tier == 3 then TweenService:Create(Lighting, TweenInfo.new(0.8), { ClockTime = savedClock }):Play() end
	tween(camera, 0.5, { FieldOfView = fov0 })
	tween(cut, 0.5, { BackgroundTransparency = 1 }).Completed:Wait()
	conn:Disconnect()
	fx:Destroy()
	cut.Visible = false
	camera.FieldOfView = fov0
	camera.CameraType = Enum.CameraType.Custom
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	if tier == 3 then Lighting.ClockTime = savedClock end
	bar.Visible = barWas; cur.Visible = curWas
end

local function cooldownFill()
	local fill = rollBtn.Fill
	fill.Size = UDim2.fromScale(0, 1)
	tween(fill, Heights.RollCooldown, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Linear)
	task.delay(Heights.RollCooldown, function() fill.Size = UDim2.fromScale(0, 1) end)
end

local hideToken = 0
local function hideResultSoon(delay)
	hideToken += 1
	local my = hideToken
	task.delay(delay, function()
		if my == hideToken and not busy and not choice.Visible then result.Visible = false end
	end)
end

-- small dice on the Roll button's corner: tumbles and lands on a random face every roll
local dice = Instance.new("Frame")
dice.Name = "Dice"; dice.AnchorPoint = Vector2.new(0.5, 0.5); dice.Position = UDim2.new(1, -2, 0, 2)
dice.Size = UDim2.fromOffset(28, 28); dice.BackgroundColor3 = Color3.fromRGB(252, 252, 254); dice.BorderSizePixel = 0; dice.ZIndex = 8
dice.Parent = rollBtn
Instance.new("UICorner", dice).CornerRadius = UDim.new(0, 6)
local dStroke = Instance.new("UIStroke"); dStroke.Color = Color3.fromRGB(18, 20, 26); dStroke.Thickness = 2; dStroke.Parent = dice
local diceScale = Instance.new("UIScale"); diceScale.Parent = dice
local pips = {}
for row = 0, 2 do for col = 0, 2 do
	local p = Instance.new("Frame"); p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.22 + col * 0.28, 0.22 + row * 0.28); p.Size = UDim2.fromScale(0.2, 0.2)
	p.BackgroundColor3 = Color3.fromRGB(15, 15, 18); p.BorderSizePixel = 0; p.ZIndex = 9; p.Parent = dice
	Instance.new("UICorner", p).CornerRadius = UDim.new(1, 0)
	pips[row * 3 + col + 1] = p
end end
-- which of the 9 pip spots are shown for faces 1..6
local FACES = { { 5 }, { 1, 9 }, { 1, 5, 9 }, { 1, 3, 7, 9 }, { 1, 3, 5, 7, 9 }, { 1, 3, 4, 6, 7, 9 } }
local function showFace(n)
	local on = {}
	for _, i in ipairs(FACES[n]) do on[i] = true end
	for i, p in ipairs(pips) do p.Visible = on[i] == true end
	pips[5].BackgroundColor3 = (n == 1) and Color3.fromRGB(230, 50, 60) or Color3.fromRGB(15, 15, 18)
end
showFace(6)
local diceBusy = false
local function rollDice()
	if diceBusy then return end
	diceBusy = true
	local t0 = os.clock()
	local dur = quickOn and 0.45 or 0.9
	local last = 0
	while os.clock() - t0 < dur do
		local a = (os.clock() - t0) / dur
		dice.Rotation = (1 - (1 - a) ^ 2) * 720
		diceScale.Scale = 1 + math.sin(a * math.pi * 3) * 0.18 * (1 - a)
		dice.Position = UDim2.new(1, -2, 0, 2 - math.abs(math.sin(a * math.pi * 2)) * 10 * (1 - a))
		if os.clock() - last > 0.07 then
			last = os.clock()
			local f
			repeat f = math.random(1, 6) until f ~= dice:GetAttribute("Face")
			dice:SetAttribute("Face", f); showFace(f)
		end
		RunService.RenderStepped:Wait()
	end
	dice.Rotation = 0; dice.Position = UDim2.new(1, -2, 0, 2)
	local final = math.random(1, 6)
	dice:SetAttribute("Face", final); showFace(final)
	diceScale.Scale = 1.35
	TweenService:Create(diceScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	diceBusy = false
end

local function doRoll()
	if busy then return end
	busy = true
	hideToken += 1
	showChoice(false)
	local started = os.clock()
	cooldownFill()
	task.spawn(rollDice)
	local res = RollRF:InvokeServer()
	if not res then busy = false; return end
	rolls = res.rolls
	updateCounter()
	local h = Heights.ByName[res.name]
	if not quickOn then spin() end
	if h.Chance >= Heights.CutsceneAt then cutscene(h) end
	showHeight(h, res.lucky)
	pop(result.Title)
	-- make sure the cooldown has passed before allowing another roll
	local left = Heights.RollCooldown - (os.clock() - started)
	if left > 0 then task.wait(left) end
	busy = false
	-- every roll is stored (for crafting); you choose Equip/Keep or Delete
	local curH = Heights.ByName[equipped] or Heights.List[1]
	local taller = h.Scale > curH.Scale
	if autoOn then
		if taller then EquipRE:FireServer(); equipped = h.Name; updateCurrent() end
		hideResultSoon(1.2)
	else
		choice.Equip.Label.Text = taller and "Equip" or "Keep"
		if not taller then result.HeightText.Text = Heights.Format(h.Scale) .. "  -  not taller, keep it for crafting?" end
		showChoice(true)
	end
end

local function hover(btn)
	local base = btn.BackgroundColor3
	-- light buttons darken a little on hover, dark ones lighten
	local hoverTo = (base.R + base.G + base.B > 1.5) and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
	btn.MouseEnter:Connect(function() tween(btn, 0.12, { BackgroundColor3 = base:Lerp(hoverTo, 0.08) }) end)
	btn.MouseLeave:Connect(function() tween(btn, 0.12, { BackgroundColor3 = base }) end)
end
for _, b in ipairs({ rollBtn, autoBtn, quickBtn, choice.Equip, choice.Delete }) do hover(b) end

rollBtn.Activated:Connect(function() task.spawn(doRoll) end)
choice.Equip.Activated:Connect(function()
	if choice.Equip.Label.Text == "Equip" then
		local name = result.Title.Text
		EquipRE:FireServer()
		equipped = name; updateCurrent()
	end
	-- "Keep": it's already in your storage, just close
	showChoice(false); hideResultSoon(0.8)
end)
choice.Delete.Activated:Connect(function()
	DeleteRE:FireServer()
	showChoice(false); result.Visible = false
end)
quickBtn.Activated:Connect(function() quickOn = not quickOn; setToggle(quickBtn, "Quick roll", quickOn) end)
autoBtn.Activated:Connect(function()
	autoOn = not autoOn
	setToggle(autoBtn, "Auto roll", autoOn)
	if autoOn then
		if choice.Visible then showChoice(false) end -- keep the pending roll
		task.spawn(function()
			while autoOn do
				if not busy then doRoll() end
				task.wait(0.15)
			end
		end)
	end
end)

-- announcements for very rare rolls
AnnounceRE.OnClientEvent:Connect(function(who, name)
	local h = Heights.ByName[name]; if not h then return end
	local hex = h.Color:ToHex()
	local msg = string.format('%s rolled <font color="#%s">%s</font> (%s)!', who, hex, h.Name, Heights.FormatChance(h.Chance))
	local a = gui.Announce
	a.Text = msg
	tween(a, 0.3, { TextTransparency = 0 }); tween(a.UIStroke, 0.3, { Transparency = 0.3 })
	task.delay(4, function() tween(a, 0.6, { TextTransparency = 1 }); tween(a.UIStroke, 0.6, { Transparency = 1 }) end)
	pcall(function()
		local ch = TextChatService:WaitForChild("TextChannels", 2):WaitForChild("RBXGeneral", 2)
		if ch then ch:DisplaySystemMessage(msg) end
	end)
end)

-- scale UI down on small screens
local function rescale()
	local v = camera.ViewportSize
	local s = math.clamp(math.min(v.X / 900, v.Y / 600), 0.55, 1)
	for _, o in ipairs(gui:GetChildren()) do
		local u = o:FindFirstChild("SizeScale")
		if u then u.Scale = (u:GetAttribute("Base") or 1) * s end
	end
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
rescale()

-- initial state
local st = GetStateRF:InvokeServer()
if st then rolls = st.rolls; equipped = st.equipped end
updateCounter(); updateCurrent()
setToggle(autoBtn, "Auto roll", false); setToggle(quickBtn, "Quick roll", false)

-- Studio only: preview a cutscene without rolling.
-- In the command bar during a playtest (Client view):
-- game.Players.LocalPlayer.PlayerGui.HeightRollUI.RollClient.PreviewCutscene:Fire("Skyscraper")
if RunService:IsStudio() then
	local be = Instance.new("BindableEvent"); be.Name = "PreviewCutscene"; be.Parent = script
	be.Event:Connect(function(name)
		local h = Heights.ByName[name]
		if h then task.spawn(cutscene, h) end
	end)
end

-- Admin command support: chat replies, cutscene playback, and syncing when a command changes your height.
folder:WaitForChild("Notify").OnClientEvent:Connect(function(msg)
	pcall(function()
		local ch = TextChatService:WaitForChild("TextChannels", 2):WaitForChild("RBXGeneral", 2)
		if ch then ch:DisplaySystemMessage('<font color="#FFD25A">[Heights]</font> ' .. msg) end
	end)
end)
folder:WaitForChild("PlayCutscene").OnClientEvent:Connect(function(name)
	local h = Heights.ByName[name]
	if h then task.spawn(cutscene, h) end
end)
Players.LocalPlayer:GetAttributeChangedSignal("Height"):Connect(function()
	local name = Players.LocalPlayer:GetAttribute("Height")
	if Heights.ByName[name] then
		equipped = name
		updateCurrent()
	end
end)
