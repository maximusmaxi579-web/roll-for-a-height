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
local STAGE_ORIGIN, buildPlain -- the open plain where the big cutscenes play out (filled in further down)

-- Cutscene sound effects (free, licensed Roblox audio: Pro Sound Effects + APM Music)
local SFX = {
	whoosh = 9114159112, clang = 9119072660, hit = 9113513576, boom = 9117876706, rock = 9125869809,
	horn = 9114402205, screech = 9120079072, roar = 9113980319, rumble = 9118576994, fanfare = 9042409054,
	dice = 9114073627, -- the roll sound (Dice Roll, Pro Sound Effects)
}
task.spawn(function()
	local list = {}
	for _, id in pairs(SFX) do
		local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; table.insert(list, s)
	end
	pcall(function() game:GetService("ContentProvider"):PreloadAsync(list) end)
end)
local function sfx(name, volume, pitch)
	local id = SFX[name]
	if not id then return end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = pitch or 1
	s.Parent = game:GetService("SoundService")
	s:Play()
	game:GetService("Debris"):AddItem(s, 12)
	return s
end
-- every pop-up word gets a matching sound
local function popSound(text)
	local t = string.upper(text)
	if t:find("BOOM") or t:find("K.O.", 1, true) or t:find("FINAL") or t:find("STOMP") or t:find("KNOCK") or t:find("SLAM") then sfx("boom", 0.55)
	elseif t:find("CLANG") or t:find("SWORD") or t:find("SHING") then sfx("clang", 0.6)
	elseif t:find("SLICE") then sfx("rock", 0.6)
	elseif t:find("SLASH") then sfx("clang", 0.45, 1.2)
	elseif t:find("HONK") or t:find("BEEP") then sfx("horn", 0.6)
	elseif t:find("SCREE") then sfx("screech", 0.6)
	elseif t:find("ROA") then sfx("roar", 0.7)
	elseif t:find("MISS") or t:find("CROSSOVER") or t:find("WHOA") or t:find("SWISH") then sfx("whoosh", 0.5)
	elseif t:find("POW") or t:find("WHAM") or t:find("BAM") or t:find("CRACK") or t:find("SMASH") or t:find("WHACK") or t:find("ANKLES") then sfx("hit", 0.6)
	end
end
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

-- heights with a Glow colour get a bright coloured outline instead of the dark one
-- (the normal outline is remembered only at the moment the glow goes on, and put back the next time a
-- height without a glow is shown, so no other height can inherit the cyan)
local function glowFor(label, h)
	local st = label:FindFirstChildOfClass("UIStroke")
	if not st then return end
	if h and h.Glow then
		if not st:GetAttribute("Glowing") then
			st:SetAttribute("BaseColor", st.Color); st:SetAttribute("BaseThickness", st.Thickness); st:SetAttribute("Glowing", true)
		end
		st.Color = h.Glow; st.Thickness = math.max(st:GetAttribute("BaseThickness"), 2.5)
	elseif st:GetAttribute("Glowing") then
		st.Color = st:GetAttribute("BaseColor"); st.Thickness = st:GetAttribute("BaseThickness"); st:SetAttribute("Glowing", false)
	end
end
local function setRainbow(label, on)
	if label == cut.Title then sfx("fanfare", 0.5) end -- (only cutscene reveals set the title's rainbow)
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
	setRainbow(result.Title, h.Rainbow); glowFor(result.Title, h)
	result.Chance.Text = Heights.FormatChance(h.Chance) .. (h.Limited and ("  \u{00B7}  " .. Heights.LimitedText(h)) or "")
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
	setRainbow(cur.Value, h.Rainbow); glowFor(cur.Value, h)
	cur.Feet.Text = Heights.Format(h.Scale)
end

local function setToggle(btn, name, on)
	btn.Label.Text = name .. " : " .. (on and "ON" or "OFF")
	btn.Label.TextColor3 = on and Color3.fromRGB(20, 140, 55) or Color3.fromRGB(18, 20, 26)
	local icon = btn:FindFirstChild("Icon"); if icon then icon.ImageColor3 = btn.Label.TextColor3 end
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
	-- the scene plays out on the open plain, far from the lobby
	local rootAbove = hrp.Position.Y - groundY
	groundY = STAGE_ORIGIN.Y
	local p0 = STAGE_ORIGIN
	local look = Vector3.new(0, 0, -1)
	local fwd = look.Unit
	local right = fwd:Cross(Vector3.yAxis)
	local up = Vector3.yAxis
	local H = 90
	local W = 24
	local bOffset = H * widthRatio / 2 + W / 2 + 10
	local bBase = p0 + right * bOffset
	local mid = p0 + right * (bOffset / 2)

	local fx = Instance.new("Folder"); fx.Name = "SkyscraperFX"; fx.Parent = workspace.CurrentCamera
	buildPlain(fx, p0)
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
	local stand = p0 + up * rootAbove
	clone:PivotTo(CFrame.lookAt(stand, stand - fwd))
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
		camera.Focus = CFrame.new(mid + up * (H * 0.3)) -- Roblox only draws the world near the focus point
		-- skyscraper rises
		if t >= T_RISE then
			local r = 1 - (1 - math.clamp((t - T_RISE) / (T_GROW - T_RISE - 0.3), 0, 1)) ^ 3
			building:PivotTo(finalPivot - up * ((H + 4) * (1 - r)))
			dust.Rate = (r < 1) and 60 or 0
		end
		beacon.Transparency = (math.floor(t * 2) % 2 == 0) and 0 or 0.8
	end)

	-- build-up text
	task.delay(T_RISE, function() sfx("rumble", 0.5) end)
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
	setRainbow(cut.Title, h.Rainbow); glowFor(cut.Title, h)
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

-- A wide open grassy plain far away from the lobby. Themes with stage = true play their cutscene here
-- instead of wherever you happen to be standing.
STAGE_ORIGIN = Vector3.new(4000, 200, 4000)
function buildPlain(parent, origin)
	local m = Instance.new("Model"); m.Name = "Plain"; m.Parent = parent
	local GRASS = Color3.fromRGB(110, 175, 80)
	tPart(m, V3(1200, 4, 1200), CF(origin - V3(0, 2, 0)), GRASS, Enum.Material.Grass)
	-- soft rolling hills on the horizon
	local r = Random.new(11)
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2 + r:NextNumber(-0.15, 0.15)
		local dist = r:NextNumber(320, 480)
		local size = r:NextNumber(140, 260)
		tPart(m, V3(size, size, size), CF(origin + V3(math.cos(a) * dist, -size * 0.35, math.sin(a) * dist)),
			GRASS:Lerp(Color3.fromRGB(70, 130, 60), r:NextNumber()), Enum.Material.Grass, 0, Enum.PartType.Ball)
	end
	-- a few lonely trees and grass tufts so the plain doesn't look empty
	for i = 1, 8 do
		local a = r:NextNumber(0, math.pi * 2)
		local dist = r:NextNumber(90, 250)
		local p = origin + V3(math.cos(a) * dist, 0, math.sin(a) * dist)
		tPart(m, V3(2, 12, 2), CF(p + V3(0, 6, 0)), Color3.fromRGB(105, 75, 45), Enum.Material.Wood)
		tPart(m, V3(11, 11, 11), CF(p + V3(0, 14, 0)), Color3.fromRGB(70, 150, 65), Enum.Material.Grass, 0, Enum.PartType.Ball)
	end
	for i = 1, 60 do
		local p = origin + V3(r:NextNumber(-120, 120), 0.4, r:NextNumber(-120, 120))
		if (p - origin).Magnitude > 12 then
			tPart(m, V3(0.4, 0.8, 0.4), CF(p) * ANG(0, r:NextNumber(0, 6), r:NextNumber(-0.3, 0.3)), Color3.fromRGB(90, 160, 70))
		end
	end
	return m
end

---------------- GIANT: basketball hoop, you dunk
THEMES.Giant = { H = 13, W = 7, stage = true, intro = { "Something is changing...", "You feel... taller?" }, line = "taller than a basketball hoop!",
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
THEMES.Mega = { H = 17, W = 7, rise = false, stage = true, intro = { "Hooves clop in the distance...", "Someone tall is coming to visit..." }, line = "taller than a giraffe!",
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
THEMES.Titan = { H = 18, W = 22, rise = false, stage = true, intro = { "You hear a horn in the distance...", "Is that a BUS?!" }, line = "as tall as a double-decker bus!",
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
THEMES.Behemoth = { H = 24, W = 18, stage = true, intro = { "Your head bumps the ceiling...", "Houses suddenly look... small." }, line = "taller than a house!",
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
THEMES.Colossal = { H = 32, W = 12, rise = false, stage = true, intro = { "The ground shakes...", "Something prehistoric is coming..." }, line = "taller than a T-Rex!",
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
	-- staged themes move the whole scene to the open plain
	local stand = hrp.Position
	if th.stage then
		local rootAbove = hrp.Position.Y - groundY
		groundY = STAGE_ORIGIN.Y
		p0 = STAGE_ORIGIN
		look = Vector3.new(0, 0, -1)
		stand = p0 + Vector3.new(0, rootAbove, 0)
	end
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
	if th.stage then buildPlain(fx, p0) end
	local extraShake = 0
	local cloneH = charH
	local ctx = { fx = fx, obj = obj, face = face, H = H, W = W, p0 = p0, fwd = fwd, right = right, up = up, bBase = bBase }
	function ctx.kick(n) extraShake = math.max(extraShake, n * math.max(1, H / 60)) end
	function ctx.cloneTop() return p0 + up * cloneH end
	function ctx.pop(text, col)
		popSound(text)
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
	clone:PivotTo(CFrame.lookAt(stand, stand - fwd))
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
		-- Roblox only draws the world around the camera's focus point, so point it at the plain while we're out there
		if th.stage then camera.Focus = CFrame.new(mid + up * (H * 0.3)) end
		local riseA = (t >= T_RISE) and easeOut((t - T_RISE) / (T_GROW - T_RISE - 0.3)) or 0
		if t >= T_RISE and not risedOnce then
			risedOnce = true
			sfx("rumble", 0.35)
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
	setRainbow(cut.Title, h.Rainbow); glowFor(cut.Title, h)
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

---------------------------------------------------------------- THE MIGHTY SWORD (Hercules cutscene)
-- ReplicatedStorage.CutsceneModels.MightySword is the sword modelled in Blender: pivot at the grip, blade along +Y.
-- Until it's imported, a simple stand-in sword built from parts is used.
local function makeSword(parent)
	local models = ReplicatedStorage:FindFirstChild("CutsceneModels")
	local src = models and models:FindFirstChild("MightySword")
	local m
	if src then
		m = src:Clone()
	else
		m = Instance.new("Model"); m.Name = "MightySword"
		local GOLD = Color3.fromRGB(240, 190, 70)
		tPart(m, V3(0.16, 1.5, 0.035), CF(0, 0.98, 0), Color3.fromRGB(215, 220, 230), Enum.Material.Metal)
		tPart(m, V3(0.04, 1.3, 0.04), CF(0, 0.92, 0), Color3.fromRGB(255, 215, 110), Enum.Material.Neon)
		tPart(m, V3(0.62, 0.08, 0.08), CF(0, 0.22, 0), GOLD, Enum.Material.Metal)
		tPart(m, V3(0.09, 0.38, 0.09), CF(0, 0, 0), Color3.fromRGB(70, 40, 25), Enum.Material.Fabric)
		tPart(m, V3(0.13, 0.13, 0.13), CF(0, -0.24, 0), GOLD, Enum.Material.Metal, 0, Enum.PartType.Ball)
		m.WorldPivot = CF(0, 0, 0)
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CastShadow = false end
	end
	m.Parent = parent
	local _, size = m:GetBoundingBox()
	return m, size.Y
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
		popSound(text)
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
	-- the fight happens on the open plain, far from the lobby
	groundY = STAGE_ORIGIN.Y
	local p0 = STAGE_ORIGIN
	local look = Vector3.new(0, 0, -1)
	local fwd = look.Unit
	local right = fwd:Cross(Vector3.yAxis)
	local up = Vector3.yAxis
	local D = H * 0.45 + charH * 2.5
	local ePos = p0 + fwd * D
	local mid = (p0 + ePos) / 2
	local fx = Instance.new("Folder"); fx.Name = "BrawlFX"; fx.Parent = workspace.CurrentCamera
	buildPlain(fx, p0)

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
	local camOverride -- optional function returning (camPos, target) for close-up shots
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		updateEnemy(t)
		local focusH = math.max(H, cloneH) * 0.45
		local camPos = mid - fwd * (H * 0.75 * camDist + charH * 3) + right * (H * 0.95 * camDist + charH * 2) + up * (H * 0.35)
		local target = mid + up * focusH
		if camOverride then camPos, target = camOverride() end
		camera.CFrame = CFrame.lookAt(camPos, target) * CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		camera.Focus = CFrame.new(target) -- Roblox only draws the world near the focus point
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
		dustAt.CFrame = CFrame.new(mid); dust:Emit(40); sfx("rumble", 0.4)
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
		---------------- 2. the mighty sword, stuck in the ground and lit by a beam from the sky
		local hand = clone:FindFirstChild("RightHand") or clone:FindFirstChild("Right Arm")
		local sword, baseLen = makeSword(fx)
		local held, swing = false, 0 -- swing: 0 = blade straight up, about 2.4 = swung down in front
		local function swordLen() return cloneH * 0.95 end
		local function holdCF() return hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.45, 0) * CFrame.Angles(-swing, 0, 0) end
		local swordConn = RunService.RenderStepped:Connect(function()
			if held and hand.Parent then
				sword:ScaleTo(math.max(0.01, swordLen() / baseLen)) -- grows with you
				sword:PivotTo(holdCF())
			end
		end)
		fx.Destroying:Connect(function() swordConn:Disconnect() end)
		-- a glowing arc that follows each sword swing
		local function slashFx(center, facing, radius, col)
			sfx("whoosh", 0.45, 1.1 + math.random() * 0.2)
			if facing.Magnitude < 0.01 then facing = fwd end
			local frame = CFrame.lookAt(center, center + facing.Unit)
			local segs = {}
			local n = 10
			for k = 0, n - 1 do
				local a1, a2 = math.rad(-70 + 140 * k / n), math.rad(-70 + 140 * (k + 1) / n)
				local q1 = (frame * CFrame.new(0, math.sin(a1) * radius, -math.cos(a1) * radius)).Position
				local q2 = (frame * CFrame.new(0, math.sin(a2) * radius, -math.cos(a2) * radius)).Position
				local w = radius * 0.07 * (1 - math.abs(k + 0.5 - n / 2) / (n / 2) * 0.7)
				table.insert(segs, tPart(fx, V3(w, w, (q2 - q1).Magnitude), CFrame.lookAt((q1 + q2) / 2, q2), col, Enum.Material.Neon, 0.1))
			end
			task.spawn(function()
				animate(0.3, function(a) for _, s in ipairs(segs) do s.Transparency = 0.1 + 0.9 * a end end)
				for _, s in ipairs(segs) do s:Destroy() end
			end)
		end

		say("A legendary sword lies in the earth...")
		local spot = p0 - right * charH * 1.8 + fwd * charH * 0.6
		-- close-up from behind your shoulder while you go for the sword
		camOverride = function()
			local focus = (cloneFeet + spot) / 2
			return focus - fwd * charH * 4.5 + right * charH * 1.5 + up * charH * 1.6, focus + up * charH * 0.55
		end
		sword:ScaleTo(swordLen() / baseLen)
		local L = swordLen()
		local stuck = CFrame.new(spot + up * L * 0.6) * CFrame.Angles(0, 0.5, math.pi + 0.15) -- tip buried in the ground, most of the blade showing
		sword:PivotTo(stuck)
		local ray = tPart(fx, V3(H * 4, L * 0.55, L * 0.55), CFrame.new(spot + up * H * 2) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(255, 240, 170), Enum.Material.Neon, 0.8, Enum.PartType.Cylinder)
		local glowAt = tPart(fx, V3(1, 1, 1), CFrame.new(spot + up * L * 0.5), Color3.new(1, 1, 1), nil, 1)
		local glint = emitter(glowAt, { Texture = SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 235, 150)), LightEmission = 1, Rate = 12,
			Size = NumberSequence.new(L * 0.12, 0), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(L * 0.3, L * 0.8), SpreadAngle = Vector2.new(180, 180) })
		task.wait(1.2)
		-- run over and pull it out of the ground
		lunge(spot + right * charH * 0.45, 0.45)
		local lifted = stuck + up * L * 0.7
		animate(0.7, function(a)
			sword:PivotTo(stuck:Lerp(lifted, easeOut(a)) * CFrame.Angles(0, 0, math.sin(a * 40) * 0.04 * (1 - a)))
			shake = math.max(shake, 0.4)
		end)
		glint.Rate = 0
		local grabFrom = sword:GetPivot()
		animate(0.25, function(a) sword:PivotTo(grabFrom:Lerp(holdCF(), smooth(a))) end)
		held = true
		flash.BackgroundColor3 = Color3.fromRGB(255, 240, 180); flash.BackgroundTransparency = 0.2; tween(flash, 0.6, { BackgroundTransparency = 1 })
		pop("THE MIGHTY SWORD!", Color3.fromRGB(255, 215, 90)); kick(1.5)
		sparkAt.CFrame = sword:GetPivot(); sparks:Emit(40)
		task.spawn(function() animate(0.8, function(a) ray.Transparency = 0.8 + 0.2 * a end); ray:Destroy() end)
		animate(0.3, function(a) swing = 0.7 * a end) -- ready stance
		camOverride = nil -- back to the wide shot for the fight
		task.wait(0.4)

		---------------- 3. he throws a boulder - you slice it clean in half
		say("HERCULES: \"Then face my strength!\"")
		local boulder = tPart(fx, Vector3.new(1, 1, 1) * E.s * 1.8, body.RArm.CFrame, Color3.fromRGB(120, 115, 110), Enum.Material.Slate, 0, Enum.PartType.Ball)
		animate(0.5, function(a) E.ra = math.pi * 0.9 * a; boulder.CFrame = body.RArm.CFrame * CFrame.new(0, -1.5 * E.s, 0) end)
		local bFrom = boulder.Position
		local bTo = cloneFeet + up * cloneH * 0.8 + fwd * charH * 1.2
		animate(0.55, function(a)
			E.ra = math.pi * 0.9 * (1 - a)
			boulder.CFrame = CFrame.new(bFrom:Lerp(bTo, a) + up * math.sin(a * math.pi) * H * 0.3) * CFrame.Angles(a * 6, a * 4, 0)
			swing = 0.7 - 0.9 * a -- wind up
		end)
		animate(0.12, function(a) swing = -0.2 + 2.6 * a end)
		slashFx(hand.Position, fwd, L * 1.1, Color3.fromRGB(255, 240, 190))
		pop("SLICE!", Color3.fromRGB(255, 220, 120)); kick(2)
		sparkAt.CFrame = boulder.CFrame; sparks:Emit(40)
		local halves = {}
		for k = -1, 1, 2 do
			local hb = tPart(fx, boulder.Size * V3(0.5, 1, 1), boulder.CFrame * CFrame.new(k * boulder.Size.X * 0.25, 0, 0), boulder.Color, Enum.Material.Slate)
			table.insert(halves, { hb, (right * k + up * 0.4 - fwd * 0.3).Unit * H * 0.6, k })
		end
		boulder:Destroy()
		task.spawn(function()
			animate(1, function(a)
				for _, hv in ipairs(halves) do
					hv[1].CFrame = (hv[1].CFrame + hv[2] / 60 - up * a * H * 0.02) * CFrame.Angles(0, 0, hv[3] * 0.05)
					hv[1].Transparency = math.max(0, a - 0.6) / 0.4
				end
			end)
			for _, hv in ipairs(halves) do hv[1]:Destroy() end
		end)
		animate(0.2, function(a) swing = 2.4 - 1.7 * a end)
		task.wait(0.3)

		---------------- 4. sword against strength
		say("A battle of legends!")
		local hits = { "SLASH!", "CLANG!", "SHING!", "SLASH!" }
		local hitCols = { Color3.fromRGB(255, 230, 140), Color3.fromRGB(200, 220, 255) }
		for i, w in ipairs(hits) do
			local side = (i % 2 == 0) and 1 or -1
			local contact = body.Torso.Position - E.dir * E.s * 1.1 + right * side * E.s * 0.8
			lunge(V3(contact.X, groundY, contact.Z) - fwd * charH * 0.6, 0.18)
			animate(0.12, function(a) swing = 0.7 + (side > 0 and 2.0 or 1.6) * a end)
			slashFx(hand.Position, (contact - hand.Position) * V3(1, 0, 1), L, Color3.fromRGB(255, 240, 190))
			sparkAt.CFrame = CFrame.new(contact); sparks:Emit(25)
			pop(w, hitCols[i % 2 + 1]); kick(1.4)
			task.spawn(function()
				animate(0.3, function(a) E.lean = -0.28 * math.sin(a * math.pi); E.la = -0.4 + 0.6 * math.sin(a * math.pi) end)
			end)
			local s0w = swing
			animate(0.15, function(a) swing = s0w + (0.7 - s0w) * a end)
			if i % 2 == 0 and i < #hits then
				-- he swings back and you leap out of the way
				local hop = p0 + right * (-side) * charH * 1.5 + fwd * charH
				animate(0.35, function(a)
					E.ra = math.pi * 0.85 * math.sin(a * math.pi)
					local p = cloneFeet:Lerp(hop, a) + up * math.sin(a * math.pi) * cloneH * 1.5
					placeClone(p, fwd)
				end)
				cloneFeet = hop
				dustAt.CFrame = CFrame.new(hop + fwd * charH * 2); dust:Emit(20); kick(1)
				pop("MISS!", Color3.fromRGB(220, 220, 230))
			end
		end

		---------------- 5. one final strike
		say("One final strike!")
		local strikeAt = V3(body.Torso.Position.X, groundY, body.Torso.Position.Z) - E.dir * E.s * 1.4
		local leapFrom = cloneFeet
		animate(0.45, function(a)
			local p = leapFrom:Lerp(strikeAt, easeOut(a)) + up * math.sin(a * math.pi) * H * 0.55
			placeClone(p, (ePos - p) * V3(1, 0, 1), CFrame.Angles(-0.3 * a, 0, 0))
			swing = 0.7 - 1.4 * a -- raise it high
		end)
		cloneFeet = strikeAt
		animate(0.14, function(a) swing = -0.7 + 3.3 * a end)
		slashFx(hand.Position, fwd, H * 0.55, Color3.fromRGB(255, 220, 100))
		slashFx(hand.Position, fwd, H * 0.45, Color3.fromRGB(255, 255, 230))
		flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0; tween(flash, 0.7, { BackgroundTransparency = 1 })
		pop("FINAL STRIKE!", Color3.fromRGB(255, 200, 70)); kick(3)
		sparkAt.CFrame = body.Torso.CFrame; sparks:Emit(80)
		for _, e in ipairs(eyes) do e.Size = UDim2.fromScale(0.14, 0.04) end

		-- Hercules falls and fades away into golden light
		local goldAt = tPart(fx, V3(1, 1, 1), body.Torso.CFrame, Color3.new(1, 1, 1), nil, 1)
		local gold = emitter(goldAt, { Texture = SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 230, 140), Color3.fromRGB(255, 180, 60)), LightEmission = 1,
			Size = NumberSequence.new(E.s * 0.5, 0), Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(E.s, E.s * 4), SpreadAngle = Vector2.new(180, 180),
			Acceleration = V3(0, E.s * 3, 0) })
		animate(0.7, function(a) E.lean = -1.2 * (a * a); E.la = -1.0 * a; E.ra = -1.0 * a end)
		dustAt.CFrame = CFrame.new(ePos); dust:Emit(50); kick(2)
		goldAt.CFrame = body.Torso.CFrame; gold:Emit(120)
		say("Hercules fades into golden light...")
		local enemyParts = {}
		for _, d in ipairs(enemy:GetDescendants()) do if d:IsA("BasePart") then table.insert(enemyParts, d) end end
		animate(1, function(a)
			for _, d in ipairs(enemyParts) do d.Transparency = a end
			if math.random() < 0.5 then goldAt.CFrame = body.Torso.CFrame; gold:Emit(4) end
		end)
		fg.Enabled = false -- his face goes too
		-- land back where you started, sword in hand
		local backFrom = cloneFeet
		animate(0.4, function(a)
			placeClone(backFrom:Lerp(p0, a) + up * math.sin(a * math.pi) * cloneH, fwd)
			swing = 2.6 + (0.7 - 2.6) * a
		end)
		cloneFeet = p0
		placeClone(p0, fwd)
		task.wait(0.3)
	end

	---------------- 3. the brawl (Goliath only - Hercules fights with the mighty sword above)
	if not herc then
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
	end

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
	setRainbow(cut.Title, h.Rainbow); glowFor(cut.Title, h)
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

---------------------------------------------------------------- GIANT: streetball cutscene
-- You land on a park court, cross up Jack, throw down a rim-shaking dunk,
-- then stand back up and realize you're exactly as tall as the hoop.
local function buildCourt(parent, O, groundY)
	local base = Vector3.new(O.X, groundY, O.Z)
	local WHITE = Color3.fromRGB(245, 245, 245)
	tPart(parent, V3(38, 0.4, 38), CF(base + V3(0, -0.2, -4)), Color3.fromRGB(62, 64, 70), Enum.Material.Asphalt)
	tPart(parent, V3(30, 0.44, 30.3), CF(base + V3(0, -0.2, -5.15)), Color3.fromRGB(55, 105, 165))
	tPart(parent, V3(12, 0.04, 15), CF(base + V3(0, 0.03, -12.8)), Color3.fromRGB(200, 75, 55)) -- the paint
	local function line(size, pos, rot) tPart(parent, size, CF(base + pos + V3(0, 0.03, 0)) * (rot or CFrame.identity), WHITE) end
	line(V3(30, 0.06, 0.3), V3(0, 0, -20.3)) -- baseline
	line(V3(30, 0.06, 0.3), V3(0, 0, 10)) -- half-court line
	line(V3(0.3, 0.06, 30.3), V3(-15, 0, -5.15)); line(V3(0.3, 0.06, 30.3), V3(15, 0, -5.15)) -- sidelines
	line(V3(0.3, 0.06, 15), V3(-6, 0, -12.8)); line(V3(0.3, 0.06, 15), V3(6, 0, -12.8)) -- sides of the key
	line(V3(12, 0.06, 0.3), V3(0, 0, -5.3)) -- free-throw line
	line(V3(0.3, 0.06, 2.7), V3(-13, 0, -18.95)); line(V3(0.3, 0.06, 2.7), V3(13, 0, -18.95)) -- 3-point corners
	local function arc(cz, r, n)
		for i = 0, n - 1 do
			local a = math.pi * (i + 0.5) / n
			local len = 2 * r * math.sin(math.pi / n / 2) + 0.05
			line(V3(len, 0.06, 0.3), V3(math.cos(a) * r, 0, cz + math.sin(a) * r), ANG(0, -a - math.pi / 2, 0))
		end
	end
	arc(-5.3, 6, 16) -- free-throw circle
	arc(-17.6, 13, 30) -- 3-point line
	-- chain-link fence behind the court and down one side
	local GREY = Color3.fromRGB(150, 155, 160)
	for z = -22, 12, 6 do tPart(parent, V3(0.4, 9, 0.4), CF(base + V3(-18, 4.5, z)), GREY, Enum.Material.Metal) end
	for x = -18, 18, 6 do tPart(parent, V3(0.4, 9, 0.4), CF(base + V3(x, 4.5, -22.5)), GREY, Enum.Material.Metal) end
	tPart(parent, V3(0.1, 8.5, 34.5), CF(base + V3(-18, 4.25, -5)), GREY, Enum.Material.DiamondPlate, 0.7)
	tPart(parent, V3(36, 8.5, 0.1), CF(base + V3(0, 4.25, -22.5)), GREY, Enum.Material.DiamondPlate, 0.7)
	tPart(parent, V3(0.3, 0.3, 34.5), CF(base + V3(-18, 9, -5)), GREY, Enum.Material.Metal)
	tPart(parent, V3(36, 0.3, 0.3), CF(base + V3(0, 9, -22.5)), GREY, Enum.Material.Metal)
	-- court lights
	for _, z in ipairs({ -21, 9 }) do
		tPart(parent, V3(0.6, 16, 0.6), CF(base + V3(-19.5, 8, z)), Color3.fromRGB(50, 52, 58), Enum.Material.Metal)
		tPart(parent, V3(2.4, 0.8, 1.4), CF(base + V3(-18.6, 16, z)), Color3.fromRGB(255, 245, 200), Enum.Material.Neon)
	end
end

-- a full-size hoop standing at B, backboard facing +Z (toward the court). The rim parts can be bent with setRim.
local function buildHoop(parent, B)
	local u = 13 / 12
	local face = CFrame.lookAt(B, B + Vector3.new(0, 0, 1))
	local STEEL = Color3.fromRGB(90, 92, 100)
	tPart(parent, V3(3, 0.6, 3) * u, face * CF(0, 0.3 * u, 1 * u), Color3.fromRGB(70, 70, 76))
	tPart(parent, V3(0.5, 10, 0.5) * u, face * CF(0, 5 * u, 1 * u), STEEL)
	tPart(parent, V3(0.4, 0.4, 2) * u, face * CF(0, 9.8 * u, 0), STEEL)
	tPart(parent, V3(6, 3.6, 0.25) * u, face * CF(0, 10.4 * u, -1 * u), Color3.new(1, 1, 1))
	for _, d in ipairs({ { 2, 0.15, 0, 0.6 }, { 2, 0.15, 0, -0.5 }, { 0.15, 1.1, -0.95, 0.05 }, { 0.15, 1.1, 0.95, 0.05 } }) do
		tPart(parent, V3(d[1], d[2], 0.1) * u, face * CF(d[3] * u, (10.1 + d[4]) * u, -1.15 * u), Color3.fromRGB(220, 50, 50))
	end
	local hinge = face * CF(0, 9.4 * u, -1.15 * u)
	local rim = {}
	local function rimPart(size, cf, col)
		table.insert(rim, { part = tPart(parent, size, cf, col), rel = hinge:ToObjectSpace(cf) })
	end
	rimPart(V3(0.3, 0.2, 0.5) * u, face * CF(0, 9.4 * u, -1.4 * u), Color3.fromRGB(240, 120, 30))
	for k = 0, 7 do
		local ang = k / 8 * math.pi * 2
		rimPart(V3(0.75, 0.15, 0.15) * u, face * CF(math.cos(ang) * 0.9 * u, 9.4 * u, -2.2 * u + math.sin(ang) * 0.9 * u) * ANG(0, -ang + math.pi / 2, 0), Color3.fromRGB(240, 120, 30))
		rimPart(V3(0.06, 1.2, 0.06) * u, face * CF(math.cos(ang) * 0.7 * u, 8.8 * u, -2.2 * u + math.sin(ang) * 0.7 * u), Color3.new(1, 1, 1))
	end
	return {
		hinge = hinge, rim = rim,
		rimPos = (face * CF(0, 9.4 * u, -2.2 * u)).Position,
		boardZ = (face * CF(0, 0, -1 * u)).Position.Z,
		topY = (face * CF(0, 12.2 * u, 0)).Position.Y,
	}
end
local function setRim(hoop, angle) -- negative angle = pulled down
	for _, r in ipairs(hoop.rim) do r.part.CFrame = hoop.hinge * ANG(angle, 0, 0) * r.rel end
end

-- Jack: a blocky baller. Sizes are "rig units" (5.25 tall) times s.
local function makeBaller(parent, s)
	local JERSEY, SHORTS, SKIN = Color3.fromRGB(235, 235, 240), Color3.fromRGB(40, 60, 140), Color3.fromRGB(120, 80, 55)
	-- lean tilts the upper body at the hips, drop lowers the hips (to sit down), roll tips the whole body sideways
	local rig = { s = s, pos = Vector3.zero, dir = Vector3.new(0, 0, 1), lean = 0, roll = 0, drop = 0, la = 0, ra = 0, spread = 0, ll = 0, rl = 0 }
	local parts, extras = {}, {}
	local function bp(n, size, col) parts[n] = tPart(parent, size * s, CF(), col) end
	bp("Torso", V3(2, 2, 1), JERSEY); bp("Head", V3(1.25, 1.25, 1.25), SKIN)
	bp("LArm", V3(1, 2, 1), SKIN); bp("RArm", V3(1, 2, 1), SKIN)
	bp("LLeg", V3(1, 2, 1), SKIN); bp("RLeg", V3(1, 2, 1), SKIN)
	local function ex(on, size, off, col) table.insert(extras, { part = tPart(parent, size * s, CF(), col), on = on, off = CF(off * s) }) end
	for _, leg in ipairs({ "LLeg", "RLeg" }) do
		ex(leg, V3(1.08, 1.0, 1.08), V3(0, 0.5, 0), SHORTS)
		ex(leg, V3(1.08, 0.45, 1.3), V3(0, -0.8, -0.12), Color3.fromRGB(240, 240, 245))
	end
	ex("Torso", V3(2.04, 0.25, 1.04), V3(0, -0.9, 0), SHORTS)
	ex("Head", V3(1.3, 0.22, 1.3), V3(0, 0.25, 0), Color3.fromRGB(240, 240, 245)) -- headband
	local jg = Instance.new("SurfaceGui"); jg.Face = Enum.NormalId.Front; jg.LightInfluence = 0.5; jg.Parent = parts.Torso
	local num = Instance.new("TextLabel"); num.Size = UDim2.fromScale(0.6, 0.6); num.Position = UDim2.fromScale(0.2, 0.15)
	num.BackgroundTransparency = 1; num.Text = "00"; num.TextScaled = true; num.TextColor3 = SHORTS
	num.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); num.Parent = jg
	local fg = Instance.new("SurfaceGui"); fg.Face = Enum.NormalId.Front; fg.LightInfluence = 0.5; fg.Parent = parts.Head
	local function f(x, y, w, hh, rot)
		local fr = Instance.new("Frame"); fr.AnchorPoint = Vector2.new(0.5, 0.5); fr.Position = UDim2.fromScale(x, y); fr.Size = UDim2.fromScale(w, hh)
		fr.Rotation = rot or 0; fr.BackgroundColor3 = Color3.new(0, 0, 0); fr.BorderSizePixel = 0; fr.Parent = fg; return fr
	end
	local eyes = { f(0.32, 0.45, 0.1, 0.12), f(0.68, 0.45, 0.1, 0.12) }
	f(0.32, 0.3, 0.2, 0.05, 12); f(0.68, 0.3, 0.2, 0.05, -12) -- cocky brows
	local mouth = f(0.55, 0.72, 0.3, 0.06, -8) -- smirk
	function rig.surprised()
		for _, e in ipairs(eyes) do e.Size = UDim2.fromScale(0.16, 0.2); Instance.new("UICorner", e).CornerRadius = UDim.new(1, 0) end
		mouth.Rotation = 0; mouth.Position = UDim2.fromScale(0.5, 0.74); mouth.Size = UDim2.fromScale(0.18, 0.18)
		Instance.new("UICorner", mouth).CornerRadius = UDim.new(1, 0)
	end
	function rig.update()
		local sc = rig.s
		local base = CFrame.lookAt(rig.pos, rig.pos + rig.dir) * CFrame.Angles(0, 0, rig.roll)
		local hip = base * CF(0, 2 * sc - rig.drop, 0)
		local r = hip * CFrame.Angles(rig.lean, 0, 0) * CF(0, 1 * sc, 0)
		parts.Torso.CFrame = r
		parts.Head.CFrame = r * CF(0, 1.625 * sc, 0)
		parts.LArm.CFrame = r * CF(-1.5 * sc, 0.9 * sc, 0) * CFrame.Angles(rig.la, 0, -rig.spread) * CF(0, -0.9 * sc, 0)
		parts.RArm.CFrame = r * CF(1.5 * sc, 0.9 * sc, 0) * CFrame.Angles(rig.ra, 0, rig.spread) * CF(0, -0.9 * sc, 0)
		parts.LLeg.CFrame = hip * CF(-0.5 * sc, 0, 0) * CFrame.Angles(rig.ll, 0, 0) * CF(0, -1 * sc, 0)
		parts.RLeg.CFrame = hip * CF(0.5 * sc, 0, 0) * CFrame.Angles(rig.rl, 0, 0) * CF(0, -1 * sc, 0)
		for _, e in ipairs(extras) do e.part.CFrame = parts[e.on].CFrame * e.off end
	end
	return rig
end

-- Roblox's standard animations for a copy of your avatar
local function loadTracks(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local tracks = {}
	if not hum then return tracks end
	pcall(function() hum.EvaluateStateMachine = false end)
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local ids = (hum.RigType == Enum.HumanoidRigType.R6)
		and { idle = "rbxassetid://180435571", walk = "rbxassetid://180426354", run = "rbxassetid://180426354", jump = "rbxassetid://125750702", fall = "rbxassetid://180436148" }
		or { idle = "rbxassetid://507766388", walk = "rbxassetid://507777826", run = "rbxassetid://507767714", jump = "rbxassetid://507765000", fall = "rbxassetid://507767968" }
	for name, id in pairs(ids) do
		local a = Instance.new("Animation"); a.AnimationId = id
		local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
		if ok and tr then tr.Looped = (name ~= "jump"); tracks[name] = tr end
	end
	return tracks
end

local function giantCutscene(h)
	local LocalPlayer = Players.LocalPlayer
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local color = h.Color
	local s0 = 1
	pcall(function() s0 = char:GetScale() end)
	local barWas, curWas = bar.Visible, cur.Visible
	result.Visible = false; bar.Visible = false; cur.Visible = false; choice.Visible = false

	-- overlay (same letterbox + subtitle as the other cutscenes)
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
	tween(cut, 0.5, { BackgroundTransparency = 0.85 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	local glow = cut.Glow; glow.BackgroundColor3 = color; glow.BackgroundTransparency = 1
	local lastPop
	local function pop(text, col)
		popSound(text)
		if lastPop then lastPop:Destroy() end -- only one pop-up word on screen at a time
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		lastPop = t
		t.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.3, 0.3 + (math.random() - 0.5) * 0.12)
		t.Size = UDim2.fromOffset(10, 10); t.TextScaled = true; t.ZIndex = 18; t.Text = text
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.TextColor3 = col or Color3.new(1, 1, 1)
		t.Rotation = math.random(-10, 10); t.Parent = cut
		local st = Instance.new("UIStroke"); st.Thickness = 4; st.Color = Color3.fromRGB(25, 20, 30); st.Parent = t
		TweenService:Create(t, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(math.min(700, 60 + #text * 34), 110) }):Play()
		task.delay(0.9, function()
			if not t.Parent then return end
			tween(t, 0.3, { TextTransparency = 1 }); tween(st, 0.3, { Transparency = 1 })
			task.delay(0.35, function() t:Destroy() end)
		end)
	end
	local function say(text)
		sub.Text = ""
		task.spawn(function() for i = 1, #text do sub.Text = text:sub(1, i); task.wait(0.025) end end)
	end

	---------------- the court, far away from the lobby
	local O = STAGE_ORIGIN
	local groundY = O.Y + 0.4
	local up = Vector3.yAxis
	local function at(x, z) return Vector3.new(O.X + x, groundY, O.Z + z) end
	local fx = Instance.new("Folder"); fx.Name = "GiantCourtFX"
	fx.Parent = workspace -- not the camera: the copy of your avatar needs working joints to animate
	buildPlain(fx, O)
	buildCourt(fx, O, groundY)
	local hoop = buildHoop(fx, at(0, -20))
	local confettiAt = tPart(fx, V3(1, 1, 1), CF(hoop.rimPos), Color3.new(1, 1, 1), nil, 1)
	local confetti = emitter(confettiAt, { Texture = SPARK, Color = RAINBOW_SEQ, LightEmission = 0.6, Size = NumberSequence.new(0.5, 0.2),
		Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(8, 16), SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, -20, 0), Drag = 2 })
	local dustAt = tPart(fx, V3(1, 1, 1), CF(at(0, 0)), Color3.new(1, 1, 1), nil, 1)
	local dust = emitter(dustAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(200, 195, 185)), Transparency = NumberSequence.new(0.4, 1),
		Size = NumberSequence.new(1.5, 4), Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(180, 15) })

	-- the basketball
	local ballD = 1
	local ball = tPart(fx, V3(ballD, ballD, ballD), CF(at(0, 0)), Color3.fromRGB(225, 105, 30), Enum.Material.Fabric, 0, Enum.PartType.Ball)
	local seams = {}
	for _, rot in ipairs({ CFrame.identity, ANG(0, math.pi / 2, 0), ANG(0, 0, math.pi / 2) }) do
		table.insert(seams, { part = tPart(fx, V3(0.04, 1.03, 1.03) * ballD, CF(), Color3.fromRGB(25, 20, 20), nil, 0, Enum.PartType.Cylinder), rot = rot })
	end
	local spin = 0
	local function setBall(pos)
		spin += 0.2
		local bcf = CF(pos) * ANG(spin, 0, spin * 0.4)
		ball.CFrame = bcf
		for _, sm in ipairs(seams) do sm.part.CFrame = bcf * sm.rot end
	end

	---------------- you: a copy of your avatar (the real one is hidden), starting at a normal size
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
	local cRoot = clone:FindFirstChild("HumanoidRootPart")
	pcall(function() clone:ScaleTo(clone:GetScale() / s0) end)
	local box0, size0 = clone:GetBoundingBox()
	local baseH, baseOff, baseScale = size0.Y, box0:ToObjectSpace(clone:GetPivot()), clone:GetScale()
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") and d ~= cRoot then d.Anchored = false; d.Massless = true end
	end
	local k, cloneH = 1, baseH
	local function placeClone(feetPos, dir, tilt)
		local off = CFrame.new(baseOff.Position * k) * baseOff.Rotation
		clone:PivotTo(CFrame.lookAt(feetPos, feetPos + dir) * CFrame.new(0, cloneH / 2, 0) * (tilt or CFrame.identity) * off)
	end
	local function setCloneHeight(hgt)
		k = hgt / baseH; cloneH = hgt
		pcall(function() clone:ScaleTo(baseScale * k) end)
	end
	local tracks = loadTracks(clone)
	local function anim(kind, speed)
		for name, tr in pairs(tracks) do if name ~= kind and tr.IsPlaying then tr:Stop(0.15) end end
		local tr = tracks[kind]
		if tr then
			if not tr.IsPlaying then tr:Play(0.15) end
			tr:AdjustSpeed(speed or 1)
		end
	end
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end

	---------------- Jack, a head taller than you, in a defensive stance
	local pro = makeBaller(fx, cloneH * 1.3 / 5.25)
	pro.pos = at(0, 3); pro.dir = Vector3.new(0, 0, 1)
	pro.spread, pro.la, pro.ra, pro.lean = 1.0, 0.4, 0.4, -0.2
	pro.update()

	---------------- per-frame: dribbling, Jack, camera
	local toHoop = Vector3.new(0, 0, -1)
	local feet = at(0, 9)
	placeClone(feet, toHoop)
	anim("idle")
	local dribbling, dribbleX, ballPos = true, 1.1, feet
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local shake = 0
	local shot = function() return at(17, 19) + up * 7, at(0, 3) + up * 3 end
	local camPos, camLook = shot()
	local function cutTo(fn) shot = fn; camPos, camLook = fn() end
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		if dribbling then
			local hgt = ballD / 2 + cloneH * 0.4 * math.abs(math.cos(math.pi * t / 0.4))
			ballPos = feet + Vector3.new(dribbleX * cloneH / 5, hgt, -0.8 * cloneH / 5)
		end
		setBall(ballPos)
		pro.update()
		local p, l = shot()
		camPos = camPos:Lerp(p, math.min(1, dt * 4)); camLook = camLook:Lerp(l, math.min(1, dt * 6))
		camera.CFrame = CFrame.lookAt(camPos, camLook) * CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		shake *= 0.88
		-- Roblox only draws the world around the camera's focus point, so keep it on the court
		camera.Focus = CFrame.new(camLook)
	end)

	local function story()
		---------------- 1. the challenge
		say("Pickup game at the park...")
		shot = function() return at(12, 16) + up * 5, at(0, 4) + up * 3 end
		task.wait(1.6)
		say("JACK: \"You? Score on ME? Not a chance, shorty.\"")
		task.wait(2)

		---------------- 2. the crossover
		say("")
		cutTo(function() return feet + Vector3.new(5, 2.2, 6), (feet + pro.pos) / 2 + up * 2 end)
		anim("walk", 1.2)
		local from = feet
		local fakeTo = at(-1.6, 7.8)
		animate(0.4, function(a)
			local e = smooth(a)
			dribbleX = 1.1 - 2.2 * e
			feet = from:Lerp(fakeTo, e); placeClone(feet, toHoop)
			pro.pos = at(0, 3):Lerp(at(-1.4, 3.2), e)
		end)
		pop("CROSSOVER!", Color3.fromRGB(255, 210, 70))
		anim("run", 1.5)
		from = feet
		local burstTo = at(2.4, 5.5)
		animate(0.28, function(a)
			local e = easeOut(a)
			dribbleX = -1.1 + 2.2 * e
			feet = from:Lerp(burstTo, e); placeClone(feet, toHoop)
			-- Jack lunges the wrong way and his feet tangle
			pro.pos = at(-1.4, 3.2):Lerp(at(-2.6, 3.2), e)
			pro.roll = -0.18 * e; pro.ll, pro.rl = 0.35 * e, -0.35 * e
		end)
		pro.surprised()
		shake = 0.8
		task.spawn(function()
			-- he falls back onto the court and ends up sitting, propped up on his hands
			local p0, sc = pro.pos, pro.s
			local la0, ra0, ll0, rl0 = pro.la, pro.ra, pro.ll, pro.rl
			animate(0.6, function(a)
				local e = smooth(a)
				pro.pos = p0:Lerp(p0 + Vector3.new(-0.8 * sc, 0, -0.4 * sc), e)
				pro.drop = 1.5 * sc * a * a -- like gravity: slow at first, fast at the end
				pro.lean = -0.2 + 0.55 * e
				pro.roll = -0.18 * (1 - e)
				pro.ll = ll0 + (1.45 - ll0) * e; pro.rl = rl0 + (1.45 - rl0) * e
				-- arms fly up in surprise, then reach back to catch the fall
				local flail = math.sin(math.min(1, a * 1.4) * math.pi)
				pro.la = la0 + (-0.6 - la0) * e + 1.8 * flail
				pro.ra = ra0 + (-0.6 - ra0) * e + 1.6 * flail
				pro.spread = 1 - 0.6 * e
			end)
			dustAt.CFrame = CF(pro.pos + Vector3.new(0, 0.3, 0)); dust:Emit(25)
			shake = math.max(shake, 0.6)
			-- a small bounce as he hits the ground
			animate(0.25, function(a) pro.drop = 1.5 * sc - math.sin(a * math.pi) * 0.15 * sc end)
			pro.drop = 1.5 * sc
		end)
		pop("ANKLES BROKEN!", Color3.fromRGB(255, 90, 90))
		task.wait(0.35)

		---------------- 3. drive and dunk
		from = feet
		local takeoff = Vector3.new(O.X + 0.5, groundY, hoop.rimPos.Z + 4.2)
		shot = function()
			return Vector3.new(O.X + 15, groundY + 5, feet.Z + 2), Vector3.new(O.X, groundY + 5, (feet.Z + hoop.rimPos.Z) / 2)
		end
		animate(0.75, function(a)
			feet = from:Lerp(takeoff, a); placeClone(feet, (takeoff - from) * Vector3.new(1, 0, 1))
		end)
		dribbling = false
		anim("jump")
		task.delay(0.25, function() if tracks.jump then tracks.jump:AdjustSpeed(0) end end) -- hold the arms-up pose
		local hangFeet = Vector3.new(hoop.rimPos.X, hoop.rimPos.Y - cloneH * 1.05, hoop.rimPos.Z + 0.8)
		from = feet
		animate(0.5, function(a)
			feet = from:Lerp(hangFeet, easeOut(a)) + up * math.sin(a * math.pi) * 1.5
			placeClone(feet, toHoop)
			ballPos = feet + up * (cloneH + 0.5) + toHoop * (0.5 + a * 0.3)
		end)
		-- SLAM!
		pop("SLAM!", Color3.fromRGB(255, 160, 50))
		flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0.3; tween(flash, 0.4, { BackgroundTransparency = 1 })
		shake = 2
		confetti:Emit(80)
		task.spawn(function()
			local top = ballPos
			animate(0.3, function(a) ballPos = top:Lerp(hoop.rimPos - up * 2.4, a) end)
			local b0 = ballPos
			animate(0.3, function(a) ballPos = Vector3.new(b0.X, b0.Y + (groundY + ballD / 2 - b0.Y) * a * a, b0.Z + a * 1.5) end)
			local b1 = ballPos
			animate(1.1, function(a)
				local y = math.abs(math.sin(a * math.pi * 2.5)) * 3 * (1 - a)
				ballPos = Vector3.new(b1.X + a * 4, groundY + ballD / 2 + y, b1.Z + a * 9)
			end)
		end)
		-- hang on the rim and pull it down
		animate(0.7, function(a)
			local pull = -0.32 * math.sin(math.min(1, a * 4) * math.pi / 2)
			setRim(hoop, pull)
			feet = hangFeet + up * (pull * 1.5); placeClone(feet, toHoop)
		end)
		-- let go: the rim shakes back and forth
		task.spawn(function()
			animate(1.6, function(a) setRim(hoop, -0.32 * math.cos(a * math.pi * 7) * (1 - a) ^ 2) end)
			setRim(hoop, 0)
		end)
		if tracks.jump then tracks.jump:AdjustSpeed(1) end
		anim("fall")
		local land = Vector3.new(hangFeet.X, groundY, hangFeet.Z + 2.2) -- drop a little in front of the rim so there's room to grow
		from = feet
		animate(0.32, function(a) feet = from:Lerp(land, a * a); placeClone(feet, toHoop) end)
		anim("idle")
		dustAt.CFrame = CF(land + up * 0.3); dust:Emit(25); shake = 1.2
		-- crouch from the landing, right where you came down (no stepping back)
		local standAt = land
		animate(0.15, function(a)
			placeClone(standAt, toHoop, CFrame.Angles(-0.5 * a, 0, 0) * CFrame.new(0, -cloneH * 0.12 * a, 0))
		end)
		feet = standAt

		---------------- 4. you stand up... as tall as the hoop
		cutTo(function()
			return Vector3.new(O.X + 10 + cloneH * 1.1, groundY + cloneH * 0.55, standAt.Z - 2), Vector3.new(O.X, groundY + cloneH * 0.5, standAt.Z - 3.5)
		end)
		say("You stand up... something feels different.")
		local target = hoop.topY - groundY
		local hStart = cloneH
		animate(2.4, function(a)
			local g = smooth(a)
			setCloneHeight(hStart + (target - hStart) * g)
			placeClone(standAt, toHoop, CFrame.Angles(-0.5 * (1 - g), 0, 0) * CFrame.new(0, -cloneH * 0.12 * (1 - g), 0))
			shake = math.max(shake, 0.25)
		end)
		-- make sure the grown-up you stands exactly on the court (no sinking in)
		do
			local bcf, bsz = clone:GetBoundingBox()
			local gap = groundY - (bcf.Y - bsz.Y / 2)
			if math.abs(gap) > 0.02 then clone:PivotTo(clone:GetPivot() + up * gap) end
		end
		-- (the red measuring line from your head to the backboard was removed: it cut across your face)
		pop("AS TALL AS THE HOOP!", Color3.fromRGB(255, 215, 80))
		say("Wait... I'm as tall as the HOOP?!")
		task.wait(1.8)

		---------------- 5. reveal
		flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0
		tween(flash, 1, { BackgroundTransparency = 1 })
		TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Back), { FieldOfView = fov0 + 6 }):Play()
		glow.BackgroundTransparency = 0.45
		tween(glow, 3, { BackgroundTransparency = 0.85 })
		cut.Title.Text = h.Name; cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
		cut.Title.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or color
		setRainbow(cut.Title, h.Rainbow); glowFor(cut.Title, h)
		cut.Title.Size = UDim2.new(1.6, 0, 0, 200)
		TweenService:Create(cut.Title, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = UDim2.new(0.9, 0, 0, 110), TextTransparency = 0 }):Play()
		tween(cut.Title.UIStroke, 0.45, { Transparency = 0.2 })
		cut.Chance.Text = Heights.FormatChance(h.Chance)
		tween(cut.Chance, 0.5, { TextTransparency = 0 })
		sub.Text = Heights.Format(h.Scale) .. "  -  as tall as a basketball hoop!"
		task.wait(3.2)
	end
	local ok, err = pcall(story)
	if not ok then warn("Giant cutscene error: " .. tostring(err)) end

	---------------- outro (always runs, even if something above went wrong)
	tween(cut.Title, 0.5, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.5, { Transparency = 1 })
	tween(cut.Chance, 0.5, { TextTransparency = 1 }); tween(sub, 0.5, { TextTransparency = 1 })
	tween(glow, 0.5, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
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
	bar.Visible = barWas; cur.Visible = curWas
end

---------------------------------------------------------------- MEGA: ride a giraffe, stomp some trees, hop off as tall as it
-- ReplicatedStorage.CutsceneModels.Giraffe is the giraffe modelled in Blender (a MeshPart, 1.717 studs tall at size 1,
-- feet at the bottom, facing -Z). Until it's imported, a simple block giraffe is used.
local function makeCutsceneGiraffe(parent, G)
	local m = Instance.new("Model"); m.Name = "CutsceneGiraffe"
	local models = ReplicatedStorage:FindFirstChild("CutsceneModels")
	local src = models and models:FindFirstChild("Giraffe")
	local k = G / 1.717
	if src and src:IsA("BasePart") then
		local g = src:Clone()
		g.Size = (src:GetAttribute("BaseSize") or src.Size) * k
		g.CFrame = CF(0, 0.8535 * k, -0.075 * k)
		g.Anchored = true; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
		g.Parent = m
	else
		local Y, BR = Color3.fromRGB(240, 192, 80), Color3.fromRGB(150, 90, 40)
		for _, x in ipairs({ -0.11, 0.11 }) do for _, z in ipairs({ -0.17, 0.27 }) do
			tPart(m, V3(0.1, 0.62, 0.1) * k, CF(x * k, 0.31 * k, z * k), Y)
		end end
		tPart(m, V3(0.42, 0.4, 0.76) * k, CF(0, 0.62 * k, 0.05 * k), Y)
		tPart(m, V3(0.17, 0.75, 0.17) * k, CF(0, 1.05 * k, -0.31 * k) * ANG(-0.27, 0, 0), Y)
		tPart(m, V3(0.24, 0.24, 0.36) * k, CF(0, 1.45 * k, -0.52 * k), Y)
		for _, x in ipairs({ -0.05, 0.05 }) do tPart(m, V3(0.04, 0.15, 0.04) * k, CF(x * k, 1.62 * k, -0.43 * k), BR) end
	end
	m.WorldPivot = CFrame.new() -- the pivot is between its feet, on the ground, facing -Z
	m.Parent = parent
	return m
end

-- a lobby-style block tree that can be squashed flat
local function makeTree(parent, base, hgt)
	local parts = {}
	local function add(size, off, col) table.insert(parts, { p = tPart(parent, size, CF(base + off), col), size = size, off = off }) end
	add(V3(1.4, hgt * 0.55, 1.4), V3(0, hgt * 0.275, 0), Color3.fromRGB(110, 75, 45))
	add(V3(hgt * 0.6, hgt * 0.4, hgt * 0.6), V3(0, hgt * 0.7, 0), Color3.fromRGB(70, 175, 70))
	add(V3(hgt * 0.42, hgt * 0.25, hgt * 0.42), V3(0, hgt * 0.95, 0), Color3.fromRGB(90, 200, 85))
	local tree = { base = base, squashed = false }
	function tree.squash(f, lean)
		for _, it in ipairs(parts) do
			it.p.Size = V3(it.size.X * (1 + (1 - f) * 0.5), it.size.Y * f, it.size.Z * (1 + (1 - f) * 0.5))
			it.p.CFrame = CF(base + V3(it.off.X, it.off.Y * f, it.off.Z)) * ANG(0, 0, lean or 0)
		end
	end
	return tree
end

local function megaCutscene(h)
	local LocalPlayer = Players.LocalPlayer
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
	cut.Visible = true; cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	tween(cut, 0.5, { BackgroundTransparency = 0.85 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	local glow = cut.Glow; glow.BackgroundColor3 = color; glow.BackgroundTransparency = 1
	local lastPop
	local function pop(text, col)
		popSound(text)
		if lastPop then lastPop:Destroy() end
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		lastPop = t
		t.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.3, 0.3 + (math.random() - 0.5) * 0.12)
		t.Size = UDim2.fromOffset(10, 10); t.TextScaled = true; t.ZIndex = 18; t.Text = text
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.TextColor3 = col or Color3.new(1, 1, 1)
		t.Rotation = math.random(-10, 10); t.Parent = cut
		local st = Instance.new("UIStroke"); st.Thickness = 4; st.Color = Color3.fromRGB(25, 20, 30); st.Parent = t
		TweenService:Create(t, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(math.min(700, 60 + #text * 34), 110) }):Play()
		task.delay(0.9, function()
			if not t.Parent then return end
			tween(t, 0.3, { TextTransparency = 1 }); tween(st, 0.3, { Transparency = 1 })
			task.delay(0.35, function() t:Destroy() end)
		end)
	end
	local function say(text)
		sub.Text = ""
		task.spawn(function() for i = 1, #text do sub.Text = text:sub(1, i); task.wait(0.025) end end)
	end

	---------------- the open plain, far away from the lobby
	local O = STAGE_ORIGIN
	local groundY = O.Y
	local up = Vector3.yAxis
	local function at(x, z) return Vector3.new(O.X + x, groundY, O.Z + z) end
	local fx = Instance.new("Folder"); fx.Name = "MegaGiraffeFX"
	fx.Parent = workspace -- the copy of your avatar needs working joints to animate
	buildPlain(fx, O)
	local dustAt = tPart(fx, V3(1, 1, 1), CF(at(0, 0)), Color3.new(1, 1, 1), nil, 1)
	local dust = emitter(dustAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(200, 190, 165)), Transparency = NumberSequence.new(0.3, 1),
		Size = NumberSequence.new(3, 8), Lifetime = NumberRange.new(0.8, 1.5), Speed = NumberRange.new(6, 14), SpreadAngle = Vector2.new(180, 20) })
	local leafAt = tPart(fx, V3(1, 1, 1), CF(at(0, 0)), Color3.new(1, 1, 1), nil, 1)
	local leaves = emitter(leafAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(80, 190, 80)), Transparency = NumberSequence.new(0.1, 1),
		Size = NumberSequence.new(1.2, 0.4), Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(10, 20), SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, -25, 0) })

	---------------- you: a normal-size copy of your avatar (the real one is hidden)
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
	local cRoot = clone:FindFirstChild("HumanoidRootPart")
	pcall(function() clone:ScaleTo(clone:GetScale() / s0) end)
	local box0, size0 = clone:GetBoundingBox()
	local baseH, baseOff, baseScale = size0.Y, box0:ToObjectSpace(clone:GetPivot()), clone:GetScale()
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") and d ~= cRoot then d.Anchored = false; d.Massless = true end
	end
	local k, cloneH = 1, baseH
	local function placeClone(feetPos, dir, extra)
		local off = CFrame.new(baseOff.Position * k) * baseOff.Rotation
		clone:PivotTo(CFrame.lookAt(feetPos, feetPos + dir) * CFrame.new(0, cloneH / 2, 0) * (extra or CFrame.identity) * off)
	end
	local function setCloneHeight(hgt)
		k = hgt / baseH; cloneH = hgt
		pcall(function() clone:ScaleTo(baseScale * k) end)
	end
	local tracks = loadTracks(clone)
	do -- a sitting pose for riding
		local hum = clone:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if animator then
			local a = Instance.new("Animation")
			a.AnimationId = (hum.RigType == Enum.HumanoidRigType.R6) and "rbxassetid://178130996" or "rbxassetid://2506281703"
			local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
			if ok and tr then tr.Looped = true; tracks.sit = tr end
		end
	end
	local function anim(kind, speed)
		for name, tr in pairs(tracks) do if name ~= kind and tr.IsPlaying then tr:Stop(0.15) end end
		local tr = tracks[kind]
		if tr then
			if not tr.IsPlaying then tr:Play(0.15) end
			tr:AdjustSpeed(speed or 1)
		end
	end
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end

	---------------- the giraffe is exactly as tall as you'll be at Mega
	local G = baseH * h.Scale
	local giraffe = makeCutsceneGiraffe(fx, G)
	---------------- the jungle: thick trees and bushes behind and to the far sides, but the camera side
	-- (+Z, where every shot is filmed from) and the path itself stay open so you can always see the action
	do
		local jr = Random.new(11)
		local floor = tPart(fx, V3(420, 1, 420), CF(at(10, -40) - up * 0.48), Color3.fromRGB(62, 128, 48))
		floor.Material = Enum.Material.Grass
		local LEAF = { Color3.fromRGB(34, 110, 40), Color3.fromRGB(45, 135, 50), Color3.fromRGB(28, 95, 45), Color3.fromRGB(60, 150, 55) }
		local function leaf() return LEAF[jr:NextInteger(1, #LEAF)] end
		local function rainTree(p, hgt)
			local tw = math.max(1.2, hgt * 0.07)
			tPart(fx, V3(tw, hgt * 0.75, tw), CF(p + up * hgt * 0.375), Color3.fromRGB(95, 65, 40))
			for k2 = 0, 2 do
				local w = hgt * (0.55 - k2 * 0.13)
				tPart(fx, V3(w, hgt * 0.14, w), CF(p + up * hgt * (0.68 + k2 * 0.12)) * ANG(0, jr:NextNumber(0, 1.5), 0), leaf())
			end
		end
		local function palm(p, hgt)
			local lean = jr:NextNumber(-0.25, 0.25)
			local top = p + up * hgt + Vector3.new(lean * hgt * 0.3, 0, 0)
			local tw = math.max(0.9, hgt * 0.05)
			tPart(fx, V3(tw, (top - p).Magnitude, tw), CFrame.lookAt((p + top) / 2, top) * ANG(math.pi / 2, 0, 0), Color3.fromRGB(150, 110, 70))
			for f = 1, 6 do
				local a = f / 6 * math.pi * 2 + jr:NextNumber(0, 0.4)
				local frond = tPart(fx, V3(hgt * 0.08, hgt * 0.03, hgt * 0.45), CFrame.new(top) * ANG(0, a, 0) * ANG(-0.45, 0, 0) * CF(0, 0, -hgt * 0.2), leaf())
				frond.Name = "Frond"
			end
		end
		local function bush(p, sz)
			tPart(fx, V3(sz * 1.4, sz, sz * 1.2), CF(p + up * sz * 0.4) * ANG(0, jr:NextNumber(0, 3), 0), leaf())
		end
		-- open zone: the path (z near 0) and everything toward the camera, along the stretch the giraffe walks
		local function blocked(x, z) return x > -60 and x < 80 and z > -9 end
		local placed = 0
		while placed < 75 do
			local x, z = jr:NextNumber(-140, 160), jr:NextNumber(-120, 90)
			if not blocked(x, z) then
				placed += 1
				local p = at(x, z)
				if jr:NextNumber() < 0.6 then rainTree(p, G * jr:NextNumber(1.2, 2.4)) else palm(p, G * jr:NextNumber(1.0, 1.8)) end
			end
		end
		-- low bushes and ferns everywhere except right on the path and where you land
		for _ = 1, 70 do
			local x, z = jr:NextNumber(-90, 110), jr:NextNumber(-60, 40)
			if math.abs(z) > 5 and not (x < -10 and x > -40 and z > -2 and z < 12) then
				bush(at(x, z), jr:NextNumber(1, 2.2))
			end
		end
	end
	local gk = G / 1.717
	local walkDir = Vector3.new(-1, 0, 0)
	local gPos = at(48, 0)
	local bob, roll = 0, 0
	local riding = true
	local function placeGiraffe()
		giraffe:PivotTo(CFrame.lookAt(gPos, gPos + walkDir) * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, roll))
	end
	local function seatFeet()
		-- on its back, just behind the neck; the sitting pose lowers the hips, so the "feet" point sits a bit below the back
		local seat = (CFrame.lookAt(gPos, gPos + walkDir) * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, roll) * CFrame.new(0, 0.8 * gk, 0.06 * gk))
		return seat.Position - up * (cloneH * 0.32)
	end

	-- three trees in its way, shorter than the giraffe
	local trees = {}
	for i, x in ipairs({ 30, 14, -2 }) do
		table.insert(trees, makeTree(fx, at(x, (i % 2 == 0) and 1.5 or -1.5), G * 0.6))
	end
	local stompWords = { { "STOMP!", Color3.fromRGB(255, 215, 80) }, { "CRUNCH!", Color3.fromRGB(120, 230, 100) }, { "SMASH!", Color3.fromRGB(255, 140, 70) } }

	---------------- camera + per-frame updates
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local shake = 0
	local shot = function() return gPos + Vector3.new(6, G * 0.75, G * 2.2), gPos + up * G * 0.55 end
	local camPos, camLook = shot()
	local function cutTo(fn) shot = fn; camPos, camLook = fn() end
	local walking, walkT = true, 0
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		if walking then
			walkT += dt
			gPos += walkDir * dt * G * 0.65
			bob = math.abs(math.sin(walkT * 5.5)) * G * 0.025
			roll = math.sin(walkT * 5.5) * 0.03
		end
		placeGiraffe()
		if riding then placeClone(seatFeet(), walkDir) end
		-- trees under the front hooves get squashed flat
		for i, tr in ipairs(trees) do
			if not tr.squashed and (tr.base - gPos):Dot(walkDir) < 0.25 * gk then
				tr.squashed = true
				task.spawn(function()
					dustAt.CFrame = CF(tr.base + up * 1); dust:Emit(30)
					leafAt.CFrame = CF(tr.base + up * G * 0.5); leaves:Emit(40)
					shake = 1.6
					local w = stompWords[i]; pop(w[1], w[2])
					local lean = ((i % 2 == 0) and 1 or -1) * 0.25
					animate(0.18, function(a) tr.squash(1 - 0.88 * a, lean * a) end)
				end)
			end
		end
		local p, l = shot()
		camPos = camPos:Lerp(p, math.min(1, dt * 4)); camLook = camLook:Lerp(l, math.min(1, dt * 6))
		camera.CFrame = CFrame.lookAt(camPos, camLook) * CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		shake *= 0.88
		camera.Focus = CFrame.new(camLook)
	end)

	local function story()
		---------------- 1. riding in
		anim("sit")
		say("Deep in the jungle, hooves clop...")
		task.wait(1.6)
		say("You're riding a GIRAFFE?!")
		cutTo(function() return gPos + Vector3.new(-G * 0.9, G * 0.95, G * 1.3), gPos + up * G * 0.6 + walkDir * G * 0.2 end)
		task.wait(1.4)
		cutTo(function() return gPos + Vector3.new(4, G * 0.75, G * 2.2), gPos + up * G * 0.5 end)
		-- keep walking until it's past the last tree
		while gPos.X > O.X - 16 do task.wait() end
		---------------- 2. it stops
		walking = false
		animate(0.35, function(a) bob = bob * (1 - a); roll = roll * (1 - a) end)
		bob, roll = 0, 0
		task.wait(0.3)
		---------------- 3. hop off, down beside it (on the camera side)
		riding = false
		anim("jump")
		local from = seatFeet()
		-- land beside it, in front of its chest (so the camera sees you side by side), then turn to the camera
		local land = gPos + walkDir * G * 0.62 + Vector3.new(0, 0, G * 0.15)
		local toCam = Vector3.new(0, 0, 1)
		animate(0.65, function(a)
			placeClone(from:Lerp(land, a) + up * math.sin(a * math.pi) * G * 0.25, walkDir:Lerp(toCam, a))
		end)
		anim("idle")
		dustAt.CFrame = CF(land + up * 0.3); dust:Emit(20); shake = 0.6
		task.wait(0.3)
		---------------- 4. you grow until you're the same height as the giraffe
		cutTo(function() local mid = (land + gPos) / 2; return mid + Vector3.new(0, G * 0.55, G * 2.3), mid + up * G * 0.5 end)
		say("Wait... the giraffe looks smaller?!")
		local hStart = cloneH
		animate(2.4, function(a)
			setCloneHeight(hStart + (G - hStart) * smooth(a))
			placeClone(land, toCam)
			shake = math.max(shake, 0.25)
		end)
		do -- stand exactly on the ground
			local bcf, bsz = clone:GetBoundingBox()
			local gap = groundY - (bcf.Y - bsz.Y / 2)
			if math.abs(gap) > 0.02 then clone:PivotTo(clone:GetPivot() + up * gap) end
		end
		local headTop = land + up * cloneH
		local gTop = gPos + up * G
		tPart(fx, V3(0.3, 0.3, (headTop - gTop).Magnitude), CFrame.lookAt((headTop + gTop) / 2, gTop), Color3.fromRGB(255, 60, 60), Enum.Material.Neon)
		pop("SAME HEIGHT!", Color3.fromRGB(255, 215, 80))
		say("You're as tall as a giraffe!")
		task.wait(1.8)
		---------------- 5. reveal
		flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0
		tween(flash, 1, { BackgroundTransparency = 1 })
		TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Back), { FieldOfView = fov0 + 6 }):Play()
		glow.BackgroundTransparency = 0.45
		tween(glow, 3, { BackgroundTransparency = 0.85 })
		cut.Title.Text = h.Name; cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
		cut.Title.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or color
		setRainbow(cut.Title, h.Rainbow); glowFor(cut.Title, h)
		cut.Title.Size = UDim2.new(1.6, 0, 0, 200)
		TweenService:Create(cut.Title, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = UDim2.new(0.9, 0, 0, 110), TextTransparency = 0 }):Play()
		tween(cut.Title.UIStroke, 0.45, { Transparency = 0.2 })
		cut.Chance.Text = Heights.FormatChance(h.Chance)
		tween(cut.Chance, 0.5, { TextTransparency = 0 })
		sub.Text = Heights.Format(h.Scale) .. "  -  as tall as a giraffe!"
		task.wait(3.2)
	end
	local ok, err = pcall(story)
	if not ok then warn("Mega cutscene error: " .. tostring(err)) end

	---------------- outro (always runs)
	tween(cut.Title, 0.5, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.5, { Transparency = 1 })
	tween(cut.Chance, 0.5, { TextTransparency = 1 }); tween(sub, 0.5, { TextTransparency = 1 })
	tween(glow, 0.5, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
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
	bar.Visible = barWas; cur.Visible = curWas
end

---------------------------------------------------------------- COLOSSAL: an old town, a stone Colossus, and a transformation
-- You start at your normal size on a cobbled street. A towering stone Colossus (an original giant) looms over the
-- rooftops. You leap into the air, clench your fist, a huge glowing blast engulfs you... and you stand up as tall as it.
local function buildOldTown(fx, at, up, clearFn)
	local r = Random.new(21)
	local WALL = { Color3.fromRGB(236, 224, 196), Color3.fromRGB(228, 210, 175), Color3.fromRGB(240, 232, 214) }
	local ROOF = { Color3.fromRGB(150, 70, 50), Color3.fromRGB(120, 60, 45), Color3.fromRGB(95, 70, 60), Color3.fromRGB(165, 85, 55) }
	local BEAM, STONE = Color3.fromRGB(80, 52, 32), Color3.fromRGB(150, 145, 135)
	local function house(p, w, d, hgt, yaw)
		local base = CFrame.new(p) * ANG(0, yaw, 0)
		local stone = hgt * 0.35
		tPart(fx, V3(w, stone, d), base * CF(0, stone / 2, 0), STONE)
		tPart(fx, V3(w, hgt - stone, d), base * CF(0, stone + (hgt - stone) / 2, 0), WALL[r:NextInteger(1, #WALL)])
		-- timber frame on the front: corner posts, a mid beam and a couple of braces
		for _, x in ipairs({ -w / 2, -w / 6, w / 6, w / 2 }) do
			tPart(fx, V3(0.5, hgt - stone, 0.3), base * CF(x, stone + (hgt - stone) / 2, -d / 2 - 0.1), BEAM)
		end
		tPart(fx, V3(w + 0.2, 0.45, 0.3), base * CF(0, stone + (hgt - stone) * 0.5, -d / 2 - 0.12), BEAM)
		tPart(fx, V3(w + 0.2, 0.45, 0.3), base * CF(0, hgt, -d / 2 - 0.12), BEAM)
		-- windows and a door
		for _, x in ipairs({ -w / 3, w / 3 }) do
			tPart(fx, V3(w * 0.14, (hgt - stone) * 0.22, 0.2), base * CF(x, stone + (hgt - stone) * 0.75, -d / 2 - 0.12), Color3.fromRGB(55, 70, 95))
		end
		tPart(fx, V3(w * 0.18, stone * 0.8, 0.2), base * CF(0, stone * 0.4, -d / 2 - 0.12), Color3.fromRGB(90, 55, 30))
		-- steep gable roof (two tilted slabs) with a chimney
		local th = 0.75
		local half = d / 2
		local slab = half / math.cos(th) + 0.8
		local rise = half * math.tan(th)
		local roofC = ROOF[r:NextInteger(1, #ROOF)]
		for _, side in ipairs({ -1, 1 }) do
			tPart(fx, V3(w + 1, 0.6, slab), base * CF(0, hgt + rise / 2, side * half / 2) * ANG(side * th, 0, 0), roofC)
		end
		tPart(fx, V3(w - 0.2, rise * 0.95, d * 0.5), base * CF(0, hgt + rise * 0.45, 0), WALL[1])
		tPart(fx, V3(1.4, rise + 2, 1.4), base * CF(w * 0.3, hgt + rise * 0.6, half * 0.3), Color3.fromRGB(120, 70, 55))
	end
	local placed, tries = 0, 0
	while placed < 70 and tries < 3000 do
		tries += 1
		local x, z = r:NextNumber(-170, 170), r:NextNumber(-170, 90)
		if not clearFn(x, z) then
			placed += 1
			house(at(x, z), r:NextNumber(9, 14), r:NextNumber(8, 11), r:NextNumber(8, 13), (r:NextNumber() < 0.5) and 0 or math.pi / 2)
		end
	end
	-- a cobbled street where you stand
	local street = tPart(fx, V3(260, 0.2, 14), CF(at(0, 6) + up * 0.05), Color3.fromRGB(140, 132, 120))
	street.Material = Enum.Material.Cobblestone
end

-- an original stone giant: blocky stone body, moss, cracked plates, glowing eyes, steam pouring off it
local function makeColossus(fx, Gh)
	local m = Instance.new("Model"); m.Name = "Colossus"
	local STONE, DARK, MOSS = Color3.fromRGB(128, 122, 112), Color3.fromRGB(88, 84, 78), Color3.fromRGB(80, 120, 60)
	local function p(size, cf, col, mat)
		local part = tPart(m, size * Gh, cf, col, mat or Enum.Material.Slate)
		return part
	end
	local legH, torsoH = 0.44, 0.33
	for _, sx in ipairs({ -1, 1 }) do
		p(V3(0.14, legH * 0.55, 0.14), CF(sx * 0.1 * Gh, legH * 0.275 * Gh, 0), STONE)              -- shin
		p(V3(0.16, legH * 0.5, 0.16), CF(sx * 0.1 * Gh, legH * 0.72 * Gh, 0), DARK)                 -- thigh
		p(V3(0.17, 0.05, 0.22), CF(sx * 0.1 * Gh, 0.025 * Gh, -0.03 * Gh), DARK)                   -- foot
		p(V3(0.12, 0.03, 0.06), CF(sx * 0.1 * Gh, legH * 0.52 * Gh, -0.08 * Gh), MOSS, Enum.Material.Grass) -- moss on the knee
	end
	local tY = legH + torsoH / 2
	p(V3(0.42, torsoH, 0.24), CF(0, tY * Gh, 0), STONE)
	p(V3(0.44, 0.05, 0.26), CF(0, (legH + 0.02) * Gh, 0), DARK)                                     -- belt
	p(V3(0.3, 0.12, 0.05), CF(0, (tY + 0.05) * Gh, -0.13 * Gh), DARK)                              -- chest plate
	p(V3(0.12, 0.05, 0.03), CF(-0.1 * Gh, (tY - 0.08) * Gh, -0.125 * Gh), MOSS, Enum.Material.Grass)
	for _, sx in ipairs({ -1, 1 }) do
		p(V3(0.18, 0.08, 0.28), CF(sx * 0.26 * Gh, (legH + torsoH - 0.01) * Gh, 0) * ANG(0, 0, sx * -0.2), DARK) -- shoulder plate
		p(V3(0.11, 0.2, 0.11), CF(sx * 0.27 * Gh, (legH + torsoH - 0.12) * Gh, 0), STONE)                         -- upper arm
		p(V3(0.1, 0.2, 0.1), CF(sx * 0.28 * Gh, (legH + torsoH - 0.32) * Gh, -0.02 * Gh), STONE)                  -- forearm
		p(V3(0.12, 0.1, 0.12), CF(sx * 0.28 * Gh, (legH + torsoH - 0.46) * Gh, -0.02 * Gh), DARK)                 -- fist
	end
	local headY = legH + torsoH + 0.09
	p(V3(0.18, 0.18, 0.18), CF(0, headY * Gh, -0.01 * Gh), STONE)
	p(V3(0.2, 0.04, 0.05), CF(0, (headY + 0.035) * Gh, -0.095 * Gh), DARK)                           -- heavy brow
	for _, sx in ipairs({ -1, 1 }) do
		p(V3(0.04, 0.025, 0.02), CF(sx * 0.045 * Gh, (headY + 0.005) * Gh, -0.1 * Gh), Color3.fromRGB(110, 230, 255), Enum.Material.Neon)
	end
	p(V3(0.07, 0.015, 0.02), CF(0, (headY - 0.05) * Gh, -0.1 * Gh), DARK)                            -- grim mouth
	local steamAt = tPart(m, V3(0.4, 0.3, 0.3) * Gh, CF(0, (legH + torsoH * 0.8) * Gh, 0), Color3.new(1, 1, 1), nil, 1)
	emitter(steamAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(240, 240, 240)), Transparency = NumberSequence.new(0.45, 1),
		Size = NumberSequence.new(Gh * 0.08, Gh * 0.25), Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(Gh * 0.05, Gh * 0.12),
		SpreadAngle = Vector2.new(40, 40), Acceleration = V3(0, Gh * 0.06, 0), Rate = 14 })
	m.WorldPivot = CFrame.new()
	m.Parent = fx
	return m
end

local function colossalCutscene(h)
	local LocalPlayer = Players.LocalPlayer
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
	cut.Visible = true; cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	tween(cut, 0.5, { BackgroundTransparency = 0.85 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	local glow = cut.Glow; glow.BackgroundColor3 = color; glow.BackgroundTransparency = 1
	local lastPop
	local function pop(text, col)
		popSound(text)
		if lastPop then lastPop:Destroy() end
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		lastPop = t
		t.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.3, 0.3 + (math.random() - 0.5) * 0.12)
		t.Size = UDim2.fromOffset(10, 10); t.TextScaled = true; t.ZIndex = 18; t.Text = text
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.TextColor3 = col or Color3.new(1, 1, 1)
		t.Rotation = math.random(-10, 10); t.Parent = cut
		local st = Instance.new("UIStroke"); st.Thickness = 4; st.Color = Color3.fromRGB(25, 20, 30); st.Parent = t
		TweenService:Create(t, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(math.min(700, 60 + #text * 34), 110) }):Play()
		task.delay(0.9, function()
			if not t.Parent then return end
			tween(t, 0.3, { TextTransparency = 1 }); tween(st, 0.3, { Transparency = 1 })
			task.delay(0.35, function() t:Destroy() end)
		end)
	end
	local function say(text)
		sub.Text = ""
		task.spawn(function() for i = 1, #text do sub.Text = text:sub(1, i); task.wait(0.025) end end)
	end

	local O = STAGE_ORIGIN
	local groundY = O.Y
	local up = Vector3.yAxis
	local function at(x, z) return Vector3.new(O.X + x, groundY, O.Z + z) end
	local fx = Instance.new("Folder"); fx.Name = "ColossalTownFX"
	fx.Parent = workspace

	---------------- you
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
	local cRoot = clone:FindFirstChild("HumanoidRootPart")
	pcall(function() clone:ScaleTo(clone:GetScale() / s0) end)
	local box0, size0 = clone:GetBoundingBox()
	local baseH, baseOff, baseScale = size0.Y, box0:ToObjectSpace(clone:GetPivot()), clone:GetScale()
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") and d ~= cRoot then d.Anchored = false; d.Massless = true end
	end
	local k, cloneH = 1, baseH
	local function placeClone(feetPos, dir)
		local off = CFrame.new(baseOff.Position * k) * baseOff.Rotation
		clone:PivotTo(CFrame.lookAt(feetPos, feetPos + dir) * CFrame.new(0, cloneH / 2, 0) * off)
	end
	local function setCloneHeight(hgt)
		k = hgt / baseH; cloneH = hgt
		pcall(function() clone:ScaleTo(baseScale * k) end)
	end
	local cloneVis = {}
	for _, d in ipairs(clone:GetDescendants()) do
		if (d:IsA("BasePart") and d ~= cRoot) or d:IsA("Decal") then cloneVis[d] = d.Transparency end
	end
	local function showClone(on) for d, v in pairs(cloneVis) do if d.Parent then d.Transparency = on and v or 1 end end end
	local tracks = loadTracks(clone)
	local function anim(kind, speed)
		for name, tr in pairs(tracks) do if name ~= kind and tr.IsPlaying then tr:Stop(0.15) end end
		local tr = tracks[kind]
		if tr then if not tr.IsPlaying then tr:Play(0.15) end; tr:AdjustSpeed(speed or 1) end
	end
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end

	---------------- the town and the Colossus (exactly your Colossal height)
	local G = baseH * h.Scale
	local youPos = at(12, 6)
	local giantPos = at(-16, -20)
	local function clear(x, z)
		-- keep the camera side (+Z), the street, and the space round you and the Colossus open
		if z > -14 and x > -75 and x < 75 then return true end
		if (Vector2.new(x, z) - Vector2.new(-16, -20)).Magnitude < 20 then return true end
		return false
	end
	buildPlain(fx, O)
	buildOldTown(fx, at, up, clear)
	local giant = makeColossus(fx, G)
	local toYou = (youPos - giantPos) * Vector3.new(1, 0, 1)
	local giantCF = CFrame.lookAt(giantPos, giantPos + toYou)
	giant:PivotTo(giantCF)
	local dustAt = tPart(fx, V3(1, 1, 1), CF(youPos), Color3.new(1, 1, 1), nil, 1)
	local dust = emitter(dustAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(215, 205, 190)), Transparency = NumberSequence.new(0.3, 1),
		Size = NumberSequence.new(4, 12), Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(8, 20), SpreadAngle = Vector2.new(180, 25) })
	local steamAt = tPart(fx, V3(6, 1, 6), CF(youPos), Color3.new(1, 1, 1), nil, 1)
	local steam = emitter(steamAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(245, 245, 245)), Transparency = NumberSequence.new(0.35, 1),
		Size = NumberSequence.new(G * 0.08, G * 0.3), Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(G * 0.05, G * 0.15),
		SpreadAngle = Vector2.new(40, 40), Acceleration = V3(0, G * 0.08, 0), Rate = 0 })

	---------------- camera
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local shake = 0
	local breathe = 0
	local shot = function() return youPos + Vector3.new(5, 2.5, 13), giantPos + up * G * 0.7 end
	local camPos, camLook = shot()
	local function cutTo(fn) shot = fn; camPos, camLook = fn() end
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		breathe = math.sin(t * 1.6) * G * 0.006
		giant:PivotTo(giantCF + up * breathe)
		local p, l = shot()
		camPos = camPos:Lerp(p, math.min(1, dt * 3)); camLook = camLook:Lerp(l, math.min(1, dt * 4))
		camera.CFrame = CFrame.lookAt(camPos, camLook) * CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		shake *= 0.9
		camera.Focus = CFrame.new(camLook)
	end)

	local function story()
		---------------- 1. small you, looking up at the Colossus over the rooftops
		placeClone(youPos, (giantPos - youPos) * Vector3.new(1, 0, 1))
		anim("idle")
		say("A stone Colossus looms over the old town...")
		task.wait(2.2)
		cutTo(function() return youPos + Vector3.new(7, 3, 15), youPos + up * 3 end)
		say("You clench your fist...")
		task.wait(1.2)
		---------------- 2. leap into the air
		anim("jump")
		task.delay(0.25, function() if tracks.jump then tracks.jump:AdjustSpeed(0) end end) -- hold the arms-up pose
		local face = (giantPos - youPos) * Vector3.new(1, 0, 1)
		local apex = baseH * 2.2
		cutTo(function() return youPos + Vector3.new(8, 5, 18), youPos + up * (apex * 0.7) end)
		animate(0.55, function(a) placeClone(youPos + up * apex * easeOut(a), face) end)
		pop("!!!", Color3.fromRGB(255, 230, 120))
		task.wait(0.2)
		---------------- 3. the blast: a glowing sphere and a shockwave ring engulf you
		local center = youPos + up * apex
		cutTo(function() local mid = (youPos + giantPos) / 2; return mid + Vector3.new(0, G * 0.55, G * 2.6), mid + up * G * 0.5 end)
		flash.BackgroundColor3 = Color3.fromRGB(255, 240, 200); flash.BackgroundTransparency = 0
		tween(flash, 0.8, { BackgroundTransparency = 1 })
		sfx("rumble", 0.5)
		shake = 3
		local orb = tPart(fx, V3(1, 1, 1), CF(center), Color3.fromRGB(255, 200, 90), Enum.Material.Neon, 0.05, Enum.PartType.Ball)
		local core = tPart(fx, V3(1, 1, 1), CF(center), Color3.fromRGB(255, 250, 230), Enum.Material.Neon, 0, Enum.PartType.Ball)
		local ring = tPart(fx, V3(0.6, 1, 1), CF(youPos + up * 1) * ANG(0, 0, math.pi / 2), Color3.fromRGB(255, 220, 140), Enum.Material.Neon, 0.1, Enum.PartType.Cylinder)
		dustAt.CFrame = CF(youPos + up * 1); dust:Emit(60)
		pop("BOOOM!", Color3.fromRGB(255, 190, 80))
		local D = G * 1.5
		animate(0.5, function(a)
			local e = easeOut(a)
			orb.Size = V3(1, 1, 1) * (1 + (D - 1) * e)
			core.Size = orb.Size * 0.75
			local cpos = center:Lerp(youPos + up * G * 0.5, e)
			orb.CFrame = CF(cpos); core.CFrame = CF(cpos)
			ring.Size = V3(0.6, 1 + G * 4 * e, 1 + G * 4 * e)
			ring.Transparency = 0.1 + 0.8 * a
		end)
		---------------- 4. inside the light, you grow
		showClone(false)
		setCloneHeight(G)
		placeClone(youPos, face)
		anim("idle")
		-- give the scaled body a moment to settle (its limbs follow the root a frame later), then stand it
		-- exactly on the street; measuring straight away read the old pose and sank you into the ground
		task.wait(0.35)
		for _ = 1, 3 do
			local bcf, bsz = clone:GetBoundingBox()
			local gap = groundY - (bcf.Y - bsz.Y / 2)
			if math.abs(gap) <= 0.02 then break end
			clone:PivotTo(clone:GetPivot() + up * gap)
			task.wait()
		end
		cloneH = select(2, clone:GetBoundingBox()).Y
		task.wait(0.15)
		showClone(true)
		steam.Rate = 40
		steamAt.CFrame = CF(youPos + up * G * 0.4); steamAt.Size = V3(G * 0.3, G * 0.5, G * 0.3)
		animate(0.9, function(a)
			orb.Transparency = a; core.Transparency = a
			orb.Size = V3(1, 1, 1) * D * (1 + 0.15 * a); core.Size = orb.Size * 0.75
			ring.Transparency = 1
		end)
		orb:Destroy(); core:Destroy(); ring:Destroy()
		task.delay(1.6, function() steam.Rate = 10 end)
		shake = 1.2
		---------------- 5. same height as the Colossus
		local headTop = youPos + up * cloneH
		local giantTop = giantPos + up * G
		tPart(fx, V3(0.35, 0.35, (headTop - giantTop).Magnitude), CFrame.lookAt((headTop + giantTop) / 2, giantTop), Color3.fromRGB(255, 60, 60), Enum.Material.Neon)
		pop("SAME HEIGHT!", Color3.fromRGB(255, 215, 80))
		say("You're as tall as the Colossus!")
		task.wait(2)
		---------------- 6. reveal
		flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0
		tween(flash, 1, { BackgroundTransparency = 1 })
		TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Back), { FieldOfView = fov0 + 6 }):Play()
		glow.BackgroundTransparency = 0.45
		tween(glow, 3, { BackgroundTransparency = 0.85 })
		cut.Title.Text = h.Name; cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
		cut.Title.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or color
		setRainbow(cut.Title, h.Rainbow); glowFor(cut.Title, h)
		cut.Title.Size = UDim2.new(1.6, 0, 0, 200)
		TweenService:Create(cut.Title, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = UDim2.new(0.9, 0, 0, 110), TextTransparency = 0 }):Play()
		tween(cut.Title.UIStroke, 0.45, { Transparency = 0.2 })
		cut.Chance.Text = Heights.FormatChance(h.Chance)
		tween(cut.Chance, 0.5, { TextTransparency = 0 })
		sub.Text = Heights.Format(h.Scale) .. "  -  as tall as a colossus!"
		task.wait(3.2)
	end
	local ok, err = pcall(story)
	if not ok then warn("Colossal cutscene error: " .. tostring(err)) end

	tween(cut.Title, 0.5, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.5, { Transparency = 1 })
	tween(cut.Chance, 0.5, { TextTransparency = 1 }); tween(sub, 0.5, { TextTransparency = 1 })
	tween(glow, 0.5, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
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
	bar.Visible = barWas; cur.Visible = curWas
end

---------------------------------------------------------------- TITAN: slay a grinning ogre, then become a giant yourself
-- An original giant (a chunky grinning ogre with a glowing weak spot on the back of its neck). You draw two glowing
-- sabres (ReplicatedStorage.CutsceneModels.Sabre, modelled in Blender; simple stand-ins until it's imported), leap up
-- behind it, slash the weak spot, it topples... and then you grow to Titan height.
local function makeOgre(fx, Gh)
	local m = Instance.new("Model"); m.Name = "Ogre"
	local SKIN, BELLY, CLOTH = Color3.fromRGB(118, 150, 78), Color3.fromRGB(165, 185, 112), Color3.fromRGB(110, 75, 45)
	local function p(size, pos, col, mat, shape, rot)
		return tPart(m, size * Gh, CF(pos * Gh) * (rot or CFrame.identity), col, mat, 0, shape)
	end
	for _, sx in ipairs({ -1, 1 }) do
		p(V3(0.17, 0.3, 0.17), V3(sx * 0.12, 0.17, 0), SKIN)
		p(V3(0.2, 0.06, 0.26), V3(sx * 0.12, 0.03, -0.03), SKIN)
		p(V3(0.12, 0.38, 0.12), V3(sx * 0.32, 0.53, -0.02), SKIN, nil, nil, ANG(0, 0, sx * 0.12))
		p(V3(0.15, 0.13, 0.15), V3(sx * 0.35, 0.32, -0.03), SKIN)
		p(V3(0.04, 0.1, 0.04), V3(sx * 0.09, 1.02, -0.02), Color3.fromRGB(235, 225, 195), nil, nil, ANG(0, 0, -sx * 0.4)) -- horns
	end
	p(V3(0.46, 0.38, 0.3), V3(0, 0.56, 0.01), SKIN)
	p(V3(0.44, 0.36, 0.34), V3(0, 0.5, -0.04), BELLY, nil, Enum.PartType.Ball)
	p(V3(0.44, 0.12, 0.32), V3(0, 0.33, 0), CLOTH, Enum.Material.Fabric)
	p(V3(0.18, 0.12, 0.02), V3(0, 0.25, -0.16), CLOTH, Enum.Material.Fabric)
	-- head: wide grin, tusks, little eyes under a heavy brow
	p(V3(0.27, 0.22, 0.24), V3(0, 0.86, -0.01), SKIN)
	p(V3(0.29, 0.04, 0.06), V3(0, 0.93, -0.12), Color3.fromRGB(90, 115, 60))
	for _, sx in ipairs({ -1, 1 }) do
		p(V3(0.04, 0.035, 0.02), V3(sx * 0.06, 0.89, -0.13), Color3.fromRGB(255, 240, 120), Enum.Material.Neon)
		p(V3(0.025, 0.06, 0.025), V3(sx * 0.07, 0.82, -0.135), Color3.new(1, 1, 1), nil, nil, ANG(0, 0, sx * 0.2))
	end
	p(V3(0.19, 0.045, 0.02), V3(0, 0.8, -0.13), Color3.fromRGB(60, 20, 25))
	p(V3(0.16, 0.018, 0.022), V3(0, 0.81, -0.132), Color3.new(1, 1, 1))
	-- the weak spot on the back of its neck
	local spot = p(V3(0.11, 0.07, 0.03), V3(0, 0.74, 0.14), Color3.fromRGB(255, 140, 40), Enum.Material.Neon)
	spot.Name = "WeakSpot"
	m.WorldPivot = CFrame.new()
	m.Parent = fx
	return m, spot
end

local function makeSabre(parent, k)
	local models = ReplicatedStorage:FindFirstChild("CutsceneModels")
	local src = models and models:FindFirstChild("Sabre")
	local b
	if src and src:IsA("BasePart") then
		b = src:Clone()
		b.Size = (src:GetAttribute("BaseSize") or src.Size) * k
		b:SetAttribute("Grip", V3(-0.0083, -0.9375, 0) * k) -- the grip, relative to the mesh centre (blade along +Y)
	else
		b = Instance.new("Part")
		b.Size = V3(0.12, 2.6, 0.04) * k; b.Color = Color3.fromRGB(120, 235, 255); b.Material = Enum.Material.Neon
		b:SetAttribute("Grip", V3(0, -1.3, 0) * k)
	end
	b.Name = "Sabre"; b.Anchored = false; b.CanCollide = false; b.CanQuery = false; b.CanTouch = false; b.Massless = true
	b.Parent = parent
	return b
end

local function titanCutscene(h)
	local LocalPlayer = Players.LocalPlayer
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
	cut.Visible = true; cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	tween(cut, 0.5, { BackgroundTransparency = 0.85 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.11) })
	local glow = cut.Glow; glow.BackgroundColor3 = color; glow.BackgroundTransparency = 1
	local lastPop
	local function pop(text, col)
		popSound(text)
		if lastPop then lastPop:Destroy() end
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		lastPop = t
		t.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.3, 0.3 + (math.random() - 0.5) * 0.12)
		t.Size = UDim2.fromOffset(10, 10); t.TextScaled = true; t.ZIndex = 18; t.Text = text
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.TextColor3 = col or Color3.new(1, 1, 1)
		t.Rotation = math.random(-10, 10); t.Parent = cut
		local st = Instance.new("UIStroke"); st.Thickness = 4; st.Color = Color3.fromRGB(25, 20, 30); st.Parent = t
		TweenService:Create(t, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(math.min(700, 60 + #text * 34), 110) }):Play()
		task.delay(0.9, function()
			if not t.Parent then return end
			tween(t, 0.3, { TextTransparency = 1 }); tween(st, 0.3, { Transparency = 1 })
			task.delay(0.35, function() t:Destroy() end)
		end)
	end
	local function say(text)
		sub.Text = ""
		task.spawn(function() for i = 1, #text do sub.Text = text:sub(1, i); task.wait(0.025) end end)
	end

	local O = STAGE_ORIGIN
	local groundY = O.Y
	local up = Vector3.yAxis
	local function at(x, z) return Vector3.new(O.X + x, groundY, O.Z + z) end
	local fx = Instance.new("Folder"); fx.Name = "TitanSlayFX"
	fx.Parent = workspace
	buildPlain(fx, O)

	---------------- you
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
	local cRoot = clone:FindFirstChild("HumanoidRootPart")
	pcall(function() clone:ScaleTo(clone:GetScale() / s0) end)
	local box0, size0 = clone:GetBoundingBox()
	local baseH, baseOff, baseScale = size0.Y, box0:ToObjectSpace(clone:GetPivot()), clone:GetScale()
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") and d ~= cRoot then d.Anchored = false; d.Massless = true end
	end
	local k, cloneH = 1, baseH
	local function placeClone(feetPos, dir, extra)
		local off = CFrame.new(baseOff.Position * k) * baseOff.Rotation
		clone:PivotTo(CFrame.lookAt(feetPos, feetPos + dir) * CFrame.new(0, cloneH / 2, 0) * (extra or CFrame.identity) * off)
	end
	local function setCloneHeight(hgt)
		k = hgt / baseH; cloneH = hgt
		pcall(function() clone:ScaleTo(baseScale * k) end)
	end
	local tracks = loadTracks(clone)
	local function anim(kind, speed)
		for name, tr in pairs(tracks) do if name ~= kind and tr.IsPlaying then tr:Stop(0.15) end end
		local tr = tracks[kind]
		if tr then if not tr.IsPlaying then tr:Play(0.15) end; tr:AdjustSpeed(speed or 1) end
	end
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end

	---------------- the giant: as tall as you'll be at Titan height
	local G = baseH * h.Scale
	local ogre, weakSpot = makeOgre(fx, G)
	local youPos = at(0, 10)
	local ogreStart, ogreStop = at(0, -45), at(0, -8)
	local ogrePos = ogreStart
	local ogreTilt, ogreBob = 0, 0
	local walking = true
	local function placeOgre()
		-- faces +Z (toward you); tipping forward pivots round its toes
		local base = CFrame.lookAt(ogrePos, ogrePos + Vector3.new(0, 0, 1))
		local toe = CFrame.new(0, 0, -0.15 * G)
		ogre:PivotTo(base * CFrame.new(0, ogreBob, 0) * toe * CFrame.Angles(-ogreTilt, 0, 0) * toe:Inverse())
	end
	placeOgre()
	local dustAt = tPart(fx, V3(1, 1, 1), CF(ogreStop), Color3.new(1, 1, 1), nil, 1)
	local dust = emitter(dustAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(205, 195, 175)), Transparency = NumberSequence.new(0.3, 1),
		Size = NumberSequence.new(4, 12), Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(8, 20), SpreadAngle = Vector2.new(180, 25) })
	local sparkAt = tPart(fx, V3(1, 1, 1), CF(ogreStop), Color3.new(1, 1, 1), nil, 1)
	local sparks = emitter(sparkAt, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromRGB(140, 240, 255)),
		LightEmission = 1, Size = NumberSequence.new(1.2, 0), Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(15, 30), SpreadAngle = Vector2.new(180, 180) })

	---------------- camera
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local shake = 0
	local shot = function() return youPos + Vector3.new(9, 3.5, 12), ogrePos + up * G * 0.6 end
	local camPos, camLook = shot()
	local function cutTo(fn) shot = fn; camPos, camLook = fn() end
	local walkT = 0
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function(dt)
		if walking then
			walkT += dt
			local f = math.clamp(walkT / 3.2, 0, 1)
			ogrePos = ogreStart:Lerp(ogreStop, f)
			ogreBob = math.abs(math.sin(walkT * 4)) * G * 0.02
			if math.sin(walkT * 4) * math.sin((walkT - dt) * 4) < 0 then shake = math.max(shake, 0.5) end
			if f >= 1 then walking = false; ogreBob = 0 end
		end
		placeOgre()
		local p, l = shot()
		camPos = camPos:Lerp(p, math.min(1, dt * 3)); camLook = camLook:Lerp(l, math.min(1, dt * 4))
		camera.CFrame = CFrame.lookAt(camPos, camLook) * CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		shake *= 0.9
		camera.Focus = CFrame.new(camLook)
	end)

	local function story()
		---------------- 1. the giant lumbers in
		placeClone(youPos, Vector3.new(0, 0, -1))
		anim("idle")
		say("A grinning giant lumbers toward you...")
		task.wait(3.4)
		---------------- 2. draw your blades
		cutTo(function() return youPos + Vector3.new(4, 3, 7), youPos + up * 2.5 end)
		say("You draw your blades.")
		local blades = {}
		for _, handName in ipairs({ "RightHand", "LeftHand", "Right Arm", "Left Arm" }) do
			local hand = clone:FindFirstChild(handName)
			if hand and #blades < 2 then
				local b = makeSabre(fx, 0.8)
				local grip = b:GetAttribute("Grip")
				-- held in the fist in a ready stance: blades angled down and out to the sides so they're easy to see
				local outward = (handName:find("Right") and 1 or -1)
				local gripCF = hand.CFrame * CF(0, -hand.Size.Y * 0.35, 0) * ANG(0, 0, outward * 0.75) * ANG(math.pi * 0.85, 0, 0)
				b.CFrame = gripCF * CF(-grip)
				local w = Instance.new("WeldConstraint"); w.Part0 = hand; w.Part1 = b; w.Parent = b
				table.insert(blades, b)
			end
		end
		pop("SHING!", Color3.fromRGB(150, 240, 255))
		task.wait(1.2)
		---------------- 3. leap up behind it and slash the weak spot
		-- film from behind the giant so the weak spot and the slash are in view
		cutTo(function() return ogrePos + Vector3.new(G * 1.15, G * 0.85, -G * 1.25), ogrePos + up * G * 0.7 end)
		anim("jump")
		task.delay(0.25, function() if tracks.jump then tracks.jump:AdjustSpeed(0) end end)
		local from = youPos
		local target = weakSpot.Position + Vector3.new(0, -cloneH * 0.55, -cloneH * 0.6) -- just behind and below the spot
		local peak = math.max(from.Y, target.Y) + G * 0.35
		animate(0.9, function(a)
			local e = smooth(a)
			local p = from:Lerp(target, e)
			p = Vector3.new(p.X + math.sin(a * math.pi) * G * 0.25, p.Y + (peak - math.max(from.Y, target.Y)) * math.sin(a * math.pi), p.Z)
			placeClone(p, Vector3.new(0, 0, -1))
		end)
		-- SLASH: a glowing X across the weak spot
		local xs = {}
		for _, r in ipairs({ 0.7, -0.7 }) do
			table.insert(xs, tPart(fx, V3(0.3, 0.3, 0.3), CF(weakSpot.Position + Vector3.new(0, 0, 0.3)) * ANG(0, 0, r), Color3.fromRGB(170, 245, 255), Enum.Material.Neon))
		end
		sparkAt.CFrame = CF(weakSpot.Position); sparks:Emit(70)
		flash.BackgroundColor3 = Color3.fromRGB(200, 245, 255); flash.BackgroundTransparency = 0.2
		tween(flash, 0.5, { BackgroundTransparency = 1 })
		pop("SLASH!", Color3.fromRGB(140, 235, 255))
		shake = 2
		weakSpot.Color = Color3.fromRGB(60, 40, 30); weakSpot.Material = Enum.Material.SmoothPlastic
		animate(0.45, function(a)
			for _, x in ipairs(xs) do
				x.Size = V3(G * 0.5 * easeOut(a), 0.25, 0.25)
				x.Transparency = a * a
			end
		end)
		for _, x in ipairs(xs) do x:Destroy() end
		---------------- 4. it topples face-first; you drop to the ground behind it
		task.spawn(function()
			animate(1.2, function(a) ogreTilt = 1.45 * a * a end)
			dustAt.CFrame = CF(ogrePos + Vector3.new(0, 1, -G * 0.4)); dust:Emit(70)
			shake = 3
			pop("THUD!", Color3.fromRGB(255, 200, 120))
		end)
		anim("fall")
		local fallFrom = target
		local land = at(0, (ogreStop - O).Z - G * 0.45) -- on the ground behind it (it falls the other way)
		animate(0.6, function(a) placeClone(fallFrom:Lerp(land, a * a), Vector3.new(0, 0, -1)) end)
		anim("idle")
		for _, b in ipairs(blades) do b:Destroy() end
		task.wait(1.0)
		---------------- 5. golden energy, and you grow to Titan height
		local face = Vector3.new(1, 0, 0.6).Unit
		cutTo(function() return land + Vector3.new(G * 1.6, G * 0.5, G * 1.4), land + up * G * 0.5 end)
		say("The giant slayer... becomes a giant!")
		local auraAt = tPart(fx, V3(2, 2, 2), CF(land + up * 2), Color3.new(1, 1, 1), nil, 1)
		local aura = emitter(auraAt, { Texture = "rbxasset://textures/particles/fire_sparks_main.dds", Color = ColorSequence.new(Color3.fromRGB(255, 220, 90)),
			LightEmission = 1, Size = NumberSequence.new(1.2, 0.2), Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(6, 14),
			SpreadAngle = Vector2.new(180, 180), Rate = 120 })
		local hStart = cloneH
		animate(2.4, function(a)
			setCloneHeight(hStart + (G - hStart) * smooth(a))
			placeClone(land, face)
			auraAt.Size = V3(1, 1, 1) * cloneH * 0.5; auraAt.CFrame = CF(land + up * cloneH * 0.5)
			shake = math.max(shake, 0.3)
		end)
		task.wait(0.2)
		do
			local bcf, bsz = clone:GetBoundingBox()
			local gap = groundY - (bcf.Y - bsz.Y / 2)
			if math.abs(gap) > 0.02 then clone:PivotTo(clone:GetPivot() + up * gap) end
		end
		aura.Rate = 0
		sparkAt.CFrame = CF(land + up * G * 0.5); sparks:Emit(80)
		pop("TITAN!", Color3.fromRGB(255, 215, 80))
		task.wait(1.6)
		---------------- 6. reveal
		flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0
		tween(flash, 1, { BackgroundTransparency = 1 })
		TweenService:Create(camera, TweenInfo.new(0.5, Enum.EasingStyle.Back), { FieldOfView = fov0 + 6 }):Play()
		glow.BackgroundTransparency = 0.45
		tween(glow, 3, { BackgroundTransparency = 0.85 })
		cut.Title.Text = h.Name; cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
		cut.Title.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or color
		setRainbow(cut.Title, h.Rainbow); glowFor(cut.Title, h)
		cut.Title.Size = UDim2.new(1.6, 0, 0, 200)
		TweenService:Create(cut.Title, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = UDim2.new(0.9, 0, 0, 110), TextTransparency = 0 }):Play()
		tween(cut.Title.UIStroke, 0.45, { Transparency = 0.2 })
		cut.Chance.Text = Heights.FormatChance(h.Chance)
		tween(cut.Chance, 0.5, { TextTransparency = 0 })
		sub.Text = Heights.Format(h.Scale) .. "  -  as tall as the giant you toppled!"
		task.wait(3.2)
	end
	local ok, err = pcall(story)
	if not ok then warn("Titan cutscene error: " .. tostring(err)) end

	tween(cut.Title, 0.5, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.5, { Transparency = 1 })
	tween(cut.Chance, 0.5, { TextTransparency = 1 }); tween(sub, 0.5, { TextTransparency = 1 })
	tween(glow, 0.5, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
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
	bar.Visible = barWas; cur.Visible = curWas
end

---------------------------------------------------------------- BEHEMOTH: a colossal ancient giant awakens
-- 1 fade to black · 2 huge footsteps + deep bass · 3 the ground cracks under you · 4 green energy erupts ·
-- 5 you grow at terrifying speed while the camera pulls back · 6 mountains and clouds end up tiny next to you ·
-- 7 a giant green spiky aura explodes outward · 8 "BEHEMOTH" slams onto the screen · 9 a shockwave ends it.
local AURA_SHARD = "rbxassetid://95019776219684" -- the spiky energy shard texture (also used by the jackpot aura)
-- Studio-only test hook: set workspace attribute CutsceneHold = "<name>" to pause a cutscene at that moment
local function holdPoint(name)
	if not RunService:IsStudio() then return end
	while workspace:GetAttribute("CutsceneHold") == name do task.wait() end
end

local function behemothCutscene(h)
	local LocalPlayer = Players.LocalPlayer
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
	cut.Visible = true; cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	local glow = cut.Glow; glow.BackgroundColor3 = color; glow.BackgroundTransparency = 1
	local lastPop
	local function pop(text, col)
		popSound(text)
		if lastPop then lastPop:Destroy() end
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5)
		lastPop = t
		t.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.3, 0.3 + (math.random() - 0.5) * 0.12)
		t.Size = UDim2.fromOffset(10, 10); t.TextScaled = true; t.ZIndex = 18; t.Text = text
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.TextColor3 = col or Color3.new(1, 1, 1)
		t.Rotation = math.random(-10, 10); t.Parent = cut
		local st = Instance.new("UIStroke"); st.Thickness = 4; st.Color = Color3.fromRGB(25, 20, 30); st.Parent = t
		TweenService:Create(t, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(math.min(700, 60 + #text * 34), 110) }):Play()
		task.delay(0.9, function()
			if not t.Parent then return end
			tween(t, 0.3, { TextTransparency = 1 }); tween(st, 0.3, { Transparency = 1 })
			task.delay(0.35, function() t:Destroy() end)
		end)
	end
	local function say(text)
		sub.Text = ""
		task.spawn(function() for i = 1, #text do sub.Text = text:sub(1, i); task.wait(0.025) end end)
	end

	---------------- 1. fade to black (the world is built behind the black)
	flash.BackgroundColor3 = Color3.new(0, 0, 0)
	flash.BackgroundTransparency = 1
	tween(flash, 0.6, { BackgroundTransparency = 0 })
	tween(barTop, 0.6, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.6, { Size = UDim2.fromScale(1, 0.11) })
	task.wait(0.6)

	local O = STAGE_ORIGIN
	local groundY = O.Y
	local up = Vector3.yAxis
	local function at(x, z) return Vector3.new(O.X + x, groundY, O.Z + z) end
	local fx = Instance.new("Folder"); fx.Name = "BehemothFX"
	fx.Parent = workspace
	local atmo = game:GetService("Lighting"):FindFirstChildOfClass("Atmosphere")
	local atmoDensity, atmoHaze = atmo and atmo.Density, atmo and atmo.Haze
	if atmo then atmo.Density = 0; atmo.Haze = 0 end
	buildPlain(fx, O)

	-- far-off mountains (big now... tiny later) and a layer of clouds
	local mr = Random.new(5)
	-- the camera backs away along this direction as you grow, so leave a wide gap there
	local camSide = math.atan2(Vector3.new(0.55, 0, 1).Unit.Z, Vector3.new(0.55, 0, 1).Unit.X)
	local function onCamSide(a, width)
		local d = math.abs((a - camSide + math.pi) % (2 * math.pi) - math.pi)
		return d < width
	end
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2 + mr:NextNumber(-0.2, 0.2)
		if onCamSide(a, 1.1) then continue end
		local dist = mr:NextNumber(170, 260)
		local sz = mr:NextNumber(70, 115)
		local p = at(math.cos(a) * dist, math.sin(a) * dist)
		local peak = CF(p) * ANG(0, mr:NextNumber(0, 6), 0) * ANG(math.rad(45), 0, math.rad(35.26))
		tPart(fx, V3(sz, sz, sz), peak, Color3.fromRGB(105, 110, 118), Enum.Material.Rock)
		tPart(fx, V3(sz, sz, sz) * 0.3, CF(p + up * sz * 0.62) * (peak - peak.Position), Color3.fromRGB(245, 248, 255), Enum.Material.Snow)
	end
	for i = 1, 30 do
		local a, dist = mr:NextNumber(0, math.pi * 2), mr:NextNumber(30, 300)
		if onCamSide(a, 0.9) and dist > 25 then continue end
		local c = tPart(fx, V3(mr:NextNumber(40, 90), mr:NextNumber(5, 9), mr:NextNumber(25, 50)), CF(at(math.cos(a) * dist, math.sin(a) * dist) + up * mr:NextNumber(110, 150)) * ANG(0, mr:NextNumber(0, 3), 0), Color3.new(1, 1, 1))
		c.Transparency = 0.15; c.CastShadow = false
	end

	---------------- you
	char.Archivable = true
	local clone = char:Clone()
	char.Archivable = false
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("Sound") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end
	end
	local chum = clone:FindFirstChildOfClass("Humanoid")
	if chum then chum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	for _, c in ipairs(clone:GetChildren()) do
		if c.Name == "HeightAura" or c.Name:sub(1, 5) == "Gear_" or c.Name == "JackpotAura" then c:Destroy() end
	end
	clone.Parent = fx
	local cRoot = clone:FindFirstChild("HumanoidRootPart")
	pcall(function() clone:ScaleTo(clone:GetScale() / s0) end)
	local box0, size0 = clone:GetBoundingBox()
	local baseH, baseOff, baseScale = size0.Y, box0:ToObjectSpace(clone:GetPivot()), clone:GetScale()
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") and d ~= cRoot then d.Anchored = false; d.Massless = true end
	end
	local k, cloneH = 1, baseH
	local youPos = at(0, 0)
	local face = Vector3.new(0.45, 0, 1).Unit -- turned slightly toward the camera
	local function placeClone()
		local off = CFrame.new(baseOff.Position * k) * baseOff.Rotation
		clone:PivotTo(CFrame.lookAt(youPos, youPos + face) * CFrame.new(0, cloneH / 2, 0) * off)
	end
	local function setCloneHeight(hgt)
		k = hgt / baseH; cloneH = hgt
		pcall(function() clone:ScaleTo(baseScale * k) end)
	end
	placeClone()
	local tracks = loadTracks(clone)
	if tracks.idle then tracks.idle:Play() end
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end

	---------------- effects
	local GREEN, MINT = Color3.fromRGB(60, 255, 140), Color3.fromRGB(190, 255, 215)
	local dustAt = tPart(fx, V3(1, 1, 1), CF(youPos), Color3.new(1, 1, 1), nil, 1)
	local dust = emitter(dustAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(150, 140, 120)), Transparency = NumberSequence.new(0.3, 1),
		Size = NumberSequence.new(6, 18), Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(10, 30), SpreadAngle = Vector2.new(180, 15) })
	local riseAt = tPart(fx, V3(40, 1, 40), CF(youPos), Color3.new(1, 1, 1), nil, 1)
	local rising = emitter(riseAt, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(MINT, GREEN), LightEmission = 1,
		Size = NumberSequence.new(1.4, 0), Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(12, 28), SpreadAngle = Vector2.new(15, 15), Rate = 0 })

	---------------- camera: distance follows your size
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local shake = 0
	local camDir = Vector3.new(0.55, 0, 1).Unit
	local shot = function() return youPos + camDir * (cloneH * 1.25 + 9) + up * (cloneH * 0.3 + 2.5), youPos + up * (cloneH * 0.55) end
	local camPos, camLook = shot()
	local conn = RunService.RenderStepped:Connect(function(dt)
		local p, l = shot()
		camPos = camPos:Lerp(p, math.min(1, dt * 5)); camLook = camLook:Lerp(l, math.min(1, dt * 6))
		local sh = shake * math.max(1, cloneH / 30)
		camera.CFrame = CFrame.lookAt(camPos, camLook) * CFrame.new(math.random(-10, 10) / 10 * sh, math.random(-10, 10) / 10 * sh, 0)
		shake *= 0.9
		camera.Focus = CFrame.new(camLook)
	end)

	local function story()
		---------------- 2. in the dark: huge footsteps and a deep bass rumble
		say("Something ancient stirs...")
		sfx("rumble", 0.8, 0.6)
		for i = 1, 3 do
			sfx("boom", 0.75, 0.45)
			shake = 1.5
			task.wait(0.75)
		end
		-- fade back in on you, still normal-sized
		tween(flash, 0.8, { BackgroundTransparency = 1 })
		tween(cut, 0.8, { BackgroundTransparency = 0.88 })
		say("The earth trembles beneath you.")
		for i = 1, 2 do
			sfx("boom", 0.7, 0.5); shake = 1.2
			dustAt.CFrame = CF(youPos + up * 0.5); dust:Emit(15)
			task.wait(0.6)
		end

		---------------- 3. the ground cracks apart, 4. green energy erupts
		sfx("rock", 0.8, 0.7); sfx("rumble", 0.7, 0.8)
		pop("CRACK!", Color3.fromRGB(150, 255, 170))
		local cracks, beams = {}, {}
		local cr = Random.new(9)
		for i = 1, 12 do
			local a = i / 12 * math.pi * 2 + cr:NextNumber(-0.2, 0.2)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local L = cr:NextNumber(26, 46)
			local dark = tPart(fx, V3(1.4, 0.3, 1), CF(youPos), Color3.fromRGB(25, 20, 18))
			local core = tPart(fx, V3(0.6, 0.35, 1), CF(youPos), GREEN, Enum.Material.Neon)
			table.insert(cracks, { dark = dark, core = core, dir = dir, L = L })
		end
		-- chunks of ground heave up and tilt
		for i = 1, 16 do
			local a, d = cr:NextNumber(0, math.pi * 2), cr:NextNumber(5, 26)
			local p = youPos + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			local sz = cr:NextNumber(2.5, 5.5)
			local chunk = tPart(fx, V3(sz, sz * 0.6, sz), CF(p), Color3.fromRGB(95, 80, 60), Enum.Material.Ground)
			local tilt = ANG(cr:NextNumber(-0.6, 0.6), cr:NextNumber(0, 3), cr:NextNumber(-0.6, 0.6))
			task.spawn(function() animate(0.5, function(e) chunk.CFrame = CF(p + up * (sz * 0.4 * easeOut(e))) * tilt end) end)
		end
		animate(0.7, function(a)
			for _, c in ipairs(cracks) do
				local len = c.L * easeOut(a)
				local mid = youPos + c.dir * (len / 2) + up * 0.12
				local cf = CFrame.lookAt(mid, mid + c.dir)
				c.dark.Size = V3(1.4, 0.3, math.max(0.1, len)); c.dark.CFrame = cf
				c.core.Size = V3(0.6, 0.35, math.max(0.1, len)); c.core.CFrame = cf
			end
			shake = math.max(shake, 1)
		end)
		-- green pillars of light burst out of the cracks
		sfx("whoosh", 0.7, 0.7)
		rising.Rate = 160
		for _, c in ipairs(cracks) do
			local p = youPos + c.dir * (c.L * 0.6)
			local b = tPart(fx, V3(1, 2.5, 2.5), CF(p) * ANG(0, 0, math.pi / 2), GREEN, Enum.Material.Neon, 0.3, Enum.PartType.Cylinder)
			table.insert(beams, { part = b, pos = p })
		end
		animate(0.5, function(a)
			for _, b in ipairs(beams) do
				local hgt = 45 * easeOut(a)
				b.part.Size = V3(hgt, 2.5, 2.5); b.part.CFrame = CF(b.pos + up * hgt / 2) * ANG(0, 0, math.pi / 2)
			end
		end)
		say("Green energy erupts from the earth!")
		task.wait(0.4)

		---------------- 5. you grow... and grow... the camera pulls back with you
		say("You are... AWAKENING.")
		sfx("rumble", 0.9, 0.5); sfx("roar", 0.5, 0.55)
		local HUGE = 240 -- about 3x the mountains, clouds round your waist; your real height is shown in the reveal
		local hStart = cloneH
		task.spawn(function()
			animate(1.2, function(a) for _, b in ipairs(beams) do b.part.Transparency = 0.2 + 0.8 * a end end)
			for _, b in ipairs(beams) do b.part:Destroy() end
		end)
		-- freeze every body part while growing: the limbs then resize instantly with the body (no lag a frame
		-- behind), and the real size can be measured each frame to keep your feet planted on the ground
		for _, tr in pairs(tracks) do if tr.IsPlaying then tr:Stop(0) end end
		for _, d in ipairs(clone:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
		local function standOnGround()
			local bcf, bsz = clone:GetBoundingBox()
			clone:PivotTo(clone:GetPivot() + Vector3.new(youPos.X - bcf.X, groundY - (bcf.Y - bsz.Y / 2), youPos.Z - bcf.Z))
			cloneH = bsz.Y
		end
		local h0 = cloneH
		animate(4.2, function(a)
			local g = a * a * (3 - 2 * a)
			local want = h0 + (HUGE - h0) * g ^ 1.6
			pcall(function() clone:ScaleTo(baseScale * want / baseH) end)
			standOnGround()
			riseAt.Size = V3(1, 1, 1) * math.max(40, cloneH * 0.5); riseAt.CFrame = CF(youPos)
			shake = math.max(shake, 0.6)
		end)
		standOnGround()
		rising.Rate = 0
		task.wait(0.25)

		---------------- 6. mountains and clouds are tiny now
		say("Mountains... clouds... all tiny beneath you.")
		task.wait(1.6)
		holdPoint("tiny")

		holdPoint("aura")

		---------------- 8. BEHEMOTH slams onto the screen
		sfx("boom", 1, 0.5); sfx("fanfare", 0.5)
		glow.BackgroundTransparency = 0.4
		tween(glow, 3, { BackgroundTransparency = 0.85 })
		cut.Title.Text = string.upper(h.Name); cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
		cut.Title.TextColor3 = color -- Behemoth's purple
		setRainbow(cut.Title, false)
		cut.Title.Size = UDim2.new(3, 0, 0, 420)
		cut.Title.TextTransparency = 0.6
		TweenService:Create(cut.Title, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Size = UDim2.new(0.9, 0, 0, 120), TextTransparency = 0 }):Play()
		tween(cut.Title.UIStroke, 0.35, { Transparency = 0.1 })
		task.wait(0.35)
		shake = 3.5
		TweenService:Create(camera, TweenInfo.new(0.4, Enum.EasingStyle.Back), { FieldOfView = fov0 + 10 }):Play()
		-- a little pulse after the slam
		TweenService:Create(cut.Title, TweenInfo.new(0.15), { Size = UDim2.new(0.97, 0, 0, 135) }):Play()
		task.delay(0.15, function() TweenService:Create(cut.Title, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.new(0.9, 0, 0, 120) }):Play() end)
		cut.Chance.Text = Heights.FormatChance(h.Chance)
		tween(cut.Chance, 0.5, { TextTransparency = 0 })
		sub.Text = Heights.Format(h.Scale) .. "  -  the ancient giant has awakened!"
		task.wait(2.6)

		---------------- 9. a final shockwave washes over everything
		sfx("whoosh", 0.9, 0.4); sfx("boom", 0.8, 0.7)
		local core = cloneH
		local wave = tPart(fx, V3(2, 1, 1), CF(youPos + up * core * 0.4) * ANG(0, 0, math.pi / 2), Color3.fromRGB(230, 255, 240), Enum.Material.Neon, 0.1, Enum.PartType.Cylinder)
		animate(0.6, function(a)
			wave.Size = V3(2 + core * 0.3 * a, core * 14 * a, core * 14 * a)
			wave.Transparency = 0.1 + 0.6 * a
		end)
		flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0
		shake = 2
	end
	local ok, err = pcall(story)
	if not ok then warn("Behemoth cutscene error: " .. tostring(err)) end

	---------------- back to normal gameplay (from behind the white flash)
	tween(cut.Title, 0.4, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.4, { Transparency = 1 })
	tween(cut.Chance, 0.4, { TextTransparency = 1 }); tween(sub, 0.4, { TextTransparency = 1 })
	tween(glow, 0.4, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
	task.wait(0.35)
	conn:Disconnect()
	fx:Destroy()
	if atmo then atmo.Density = atmoDensity; atmo.Haze = atmoHaze end
	for d, v in pairs(hidden) do if d.Parent then d.LocalTransparencyModifier = v end end
	camera.FieldOfView = fov0
	camera.CameraType = Enum.CameraType.Custom
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	tween(flash, 0.8, { BackgroundTransparency = 1 })
	tween(cut, 0.6, { BackgroundTransparency = 1 }).Completed:Wait()
	cut.Visible = false
	bar.Visible = barWas; cur.Visible = curWas
end

---------------------------------------------------------------- GOLIATH: an ancient giant whose size terrifies the world
-- ~11 s. 0.0 sky darkens + thunder · 1.3 footsteps in the gloom · 3.0 reveal, camera circles from below, golden aura
-- erupts · 4.2 spectral footprints stamp in · 5.4 rapid growth, clouds split · 7.9 "GOLIATH" · 10.2 shockwave + return.
local function goliathCutscene(h)
	local LocalPlayer = Players.LocalPlayer
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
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
	cut.Visible = true; cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	local GOLD, ORANGE, PALE = Color3.fromRGB(255, 190, 70), Color3.fromRGB(255, 120, 30), Color3.fromRGB(255, 235, 170)
	local glow = cut.Glow; glow.BackgroundColor3 = ORANGE; glow.BackgroundTransparency = 1
	local function say(text)
		sub.Text = ""
		task.spawn(function() for i = 1, #text do sub.Text = text:sub(1, i); task.wait(0.02) end end)
	end
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0.11) })

	---------------- stage (hidden behind a quick black fade)
	flash.BackgroundColor3 = Color3.new(0, 0, 0); flash.BackgroundTransparency = 1
	tween(flash, 0.3, { BackgroundTransparency = 0 }).Completed:Wait()
	local O = STAGE_ORIGIN
	local groundY = O.Y
	local up = Vector3.yAxis
	local youPos = O
	local fx = Instance.new("Folder"); fx.Name = "GoliathFX"
	fx.Parent = workspace
	buildPlain(fx, O)
	-- lighting: saved here, restored at the end
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoDensity, atmoHaze = atmo and atmo.Density, atmo and atmo.Haze
	if atmo then atmo.Density = 0; atmo.Haze = 0 end
	local savedBrightness = Lighting.Brightness
	local storm = Instance.new("ColorCorrectionEffect"); storm.Name = "GoliathStorm"; storm.Parent = Lighting
	-- a cloud deck that your head will punch through
	local cr = Random.new(17)
	local clouds = {}
	for i = 1, 26 do
		local a, d = cr:NextNumber(0, math.pi * 2), cr:NextNumber(0, 75)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = youPos + dir * d + up * cr:NextNumber(88, 104)
		local c = tPart(fx, V3(cr:NextNumber(30, 55), cr:NextNumber(5, 8), cr:NextNumber(20, 34)), CF(p) * ANG(0, cr:NextNumber(0, 3), 0), Color3.fromRGB(150, 150, 160))
		c.CastShadow = false; c.Transparency = 0.1
		table.insert(clouds, { part = c, base = c.CFrame, dir = (d < 3) and Vector3.new(1, 0, 0) or dir })
	end

	---------------- you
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
	local baseScale = clone:GetScale()
	local face = Vector3.new(0, 0, 1)
	local cloneH = 5
	local function standOnGround()
		local bcf, bsz = clone:GetBoundingBox()
		clone:PivotTo(clone:GetPivot() + Vector3.new(youPos.X - bcf.X, groundY - (bcf.Y - bsz.Y / 2), youPos.Z - bcf.Z))
		cloneH = bsz.Y
	end
	clone:PivotTo(CFrame.lookAt(youPos + up * 3, youPos + up * 3 + face))
	standOnGround()
	local baseH = cloneH
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end

	---------------- aura (layers: spikes, embers, dust + debris, rotating rings, lightning)
	local field = tPart(fx, V3(3, 5, 2), CF(youPos + up * 2.5), Color3.new(1, 1, 1), nil, 1)
	local spikes = emitter(field, { Texture = AURA_SHARD, LightEmission = 0.9, LightInfluence = 0, Brightness = 1.6,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, PALE), ColorSequenceKeypoint.new(0.4, GOLD), ColorSequenceKeypoint.new(1, ORANGE) }),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.2, 0.2), NumberSequenceKeypoint.new(0.75, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		Drag = 3, ZOffset = -1.5 })
	local embers = emitter(field, { Texture = "rbxasset://textures/particles/fire_sparks_main.dds", LightEmission = 1, Color = ColorSequence.new(GOLD, ORANGE),
		Shape = Enum.ParticleEmitterShape.Sphere, SpreadAngle = Vector2.new(25, 25), Rotation = NumberRange.new(0, 360) })
	local dustAt = tPart(fx, V3(24, 1, 24), CF(youPos + up * 0.5), Color3.new(1, 1, 1), nil, 1)
	local dust = emitter(dustAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(190, 160, 120)), Transparency = NumberSequence.new(0.5, 1),
		Lifetime = NumberRange.new(1.5, 2.6), SpreadAngle = Vector2.new(20, 20), EmissionDirection = Enum.NormalId.Top })
	local function sizeAura()
		local H = cloneH
		field.Size = V3(H * 0.45, H * 0.95, H * 0.35); field.CFrame = CF(youPos + up * H * 0.48)
		spikes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, H * 0.12), NumberSequenceKeypoint.new(0.25, H * 0.3), NumberSequenceKeypoint.new(1, H * 0.36) })
		spikes.Lifetime = NumberRange.new(0.4, 0.65); spikes.Speed = NumberRange.new(H * 0.12, H * 0.22); spikes.Acceleration = Vector3.new(0, H * 0.25, 0)
		embers.Size = NumberSequence.new(H * 0.05, 0); embers.Lifetime = NumberRange.new(0.8, 1.4); embers.Speed = NumberRange.new(H * 0.3, H * 0.6)
		dustAt.Size = V3(H * 2.5, 1, H * 2.5)
		dust.Size = NumberSequence.new(H * 0.25, H * 0.6); dust.Speed = NumberRange.new(H * 0.2, H * 0.5)
	end
	sizeAura()
	-- floating debris: small rocks that drift upward round you
	local debris = {}
	for i = 1, 22 do
		local a = cr:NextNumber(0, math.pi * 2)
		local rock = tPart(fx, V3(1, 1, 1), CF(youPos), Color3.fromRGB(110, 90, 65), Enum.Material.Slate, 1)
		table.insert(debris, { part = rock, a = a, r = cr:NextNumber(0.5, 1.4), phase = cr:NextNumber(), speed = cr:NextNumber(0.25, 0.5), sz = cr:NextNumber(0.04, 0.09) })
	end
	-- two counter-rotating rings of glowing motes
	local rings = {}
	for ri, lvl in ipairs({ 0.3, 0.72 }) do
		for i = 1, 12 do
			local m = tPart(fx, V3(1, 1, 1), CF(youPos), (i % 2 == 0) and GOLD or PALE, Enum.Material.Neon, 1, Enum.PartType.Ball)
			table.insert(rings, { part = m, a = i / 12 * math.pi * 2, lvl = lvl, dirn = (ri == 1) and 1 or -1 })
		end
	end
	local auraOn = false
	local function bolt(a, b)
		local pts = { a }
		for i = 1, 5 do
			local p = a:Lerp(b, i / 6)
			table.insert(pts, p + Vector3.new(cr:NextNumber(-1, 1), cr:NextNumber(-1, 1), cr:NextNumber(-1, 1)) * (a - b).Magnitude * 0.1)
		end
		table.insert(pts, b)
		local segs = {}
		local w = math.max(0.25, cloneH * 0.012)
		for i = 1, #pts - 1 do
			local p1, p2 = pts[i], pts[i + 1]
			table.insert(segs, tPart(fx, V3(w, w, (p2 - p1).Magnitude), CFrame.lookAt((p1 + p2) / 2, p2), Color3.fromRGB(255, 245, 190), Enum.Material.Neon))
		end
		task.delay(0.09, function() for _, sg in ipairs(segs) do sg:Destroy() end end)
	end

	---------------- camera: low, circling
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local shake, orbit, orbitSpeed, low = 0, 0.6, 0, 0.12
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		orbit += orbitSpeed * dt
		local H = cloneH
		local dir = Vector3.new(math.sin(orbit), 0, math.cos(orbit))
		local pos = youPos + dir * (H * 1.35 + 9) + up * (H * low + 1.2)
		local sh = shake * math.max(1, H / 30)
		camera.CFrame = CFrame.lookAt(pos, youPos + up * (H * 0.62)) * CFrame.new(math.random(-10, 10) / 10 * sh, math.random(-10, 10) / 10 * sh, 0)
		camera.Focus = CFrame.new(youPos + up * H * 0.5)
		shake *= 0.9
		if auraOn then
			for _, d in ipairs(debris) do
				local f = (t * d.speed + d.phase) % 1
				d.part.Size = V3(1, 1, 1) * H * d.sz
				d.part.Transparency = (f < 0.1 and 1 - f * 10) or (f > 0.8 and (f - 0.8) * 5) or 0
				d.part.CFrame = CF(youPos + Vector3.new(math.cos(d.a) * H * d.r, f * H * 1.1, math.sin(d.a) * H * d.r)) * ANG(t * 2 + d.a, t * 1.5, 0)
			end
			for _, r in ipairs(rings) do
				local a = r.a + t * 2.2 * r.dirn
				r.part.Size = V3(1, 1, 1) * H * 0.045; r.part.Transparency = 0.1
				r.part.CFrame = CF(youPos + Vector3.new(math.cos(a) * H * 0.62, H * r.lvl + math.sin(a * 2) * H * 0.04, math.sin(a) * H * 0.62))
			end
			if math.random() < 0.35 then
				local a = math.random() * math.pi * 2
				local base = youPos + Vector3.new(math.cos(a) * H * 0.6, 0, math.sin(a) * H * 0.6)
				bolt(base + up * H * (0.2 + math.random() * 0.9), base + Vector3.new(math.random(-1, 1) * H * 0.2, H * math.random() * 0.15, math.random(-1, 1) * H * 0.2))
			end
		end
	end)

	local function thunder(vol)
		sfx("boom", vol or 0.8, 0.55); sfx("rumble", 0.5, 0.7)
		local was = storm.Brightness
		storm.Brightness = 0.35
		task.delay(0.07, function() storm.Brightness = was end)
		task.delay(0.16, function() storm.Brightness = 0.2 end)
		task.delay(0.22, function() storm.Brightness = was end)
	end

	local function story()
		---------------- 0.0 - 1.3  the sky darkens, thunder rolls
		tween(flash, 0.5, { BackgroundTransparency = 1 })
		tween(storm, 1.2, { Brightness = -0.32, Contrast = 0.25, Saturation = -0.35, TintColor = Color3.fromRGB(190, 170, 200) })
		tween(Lighting, 1.2, { Brightness = savedBrightness * 0.35 })
		for _, c in ipairs(clouds) do tween(c.part, 1.2, { Color = Color3.fromRGB(70, 68, 82) }) end
		say("The sky darkens...")
		task.wait(0.5); thunder(0.9)
		task.wait(0.8)
		---------------- 1.3 - 3.0  massive footsteps before you're seen (camera stares up at the storm)
		tween(cut, 0.3, { BackgroundTransparency = 0.25 })
		say("Something enormous is coming.")
		for i = 1, 3 do
			sfx("boom", 0.6 + i * 0.12, 0.42); shake = 0.8 + i * 0.5
			task.wait(0.55)
		end
		---------------- 3.0 - 4.2  reveal: the camera circles from below, the aura erupts out of the ground
		thunder(1)
		tween(cut, 0.4, { BackgroundTransparency = 0.9 })
		orbitSpeed = 1.1
		auraOn = true
		spikes.Rate = 200; embers.Rate = 90; dust.Rate = 40
		spikes:Emit(60); dust:Emit(30)
		local ring0 = tPart(fx, V3(0.5, 2, 2), CF(youPos + up * 0.4) * ANG(0, 0, math.pi / 2), GOLD, Enum.Material.Neon, 0.15, Enum.PartType.Cylinder)
		task.spawn(function()
			animate(0.7, function(a) ring0.Size = V3(0.5, 2 + 70 * easeOut(a), 2 + 70 * easeOut(a)); ring0.Transparency = 0.15 + 0.85 * a end)
			ring0:Destroy()
		end)
		sfx("whoosh", 0.8, 0.6)
		shake = 1.6
		say("A golden aura erupts from the earth!")
		task.wait(1.2)
		---------------- 4.2 - 5.4  giant spectral footprints stamp in around you
		local prints = {}
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2 + 0.3
			local p = youPos + Vector3.new(math.cos(a) * 17, 0.15, math.sin(a) * 17)
			local cf = CFrame.lookAt(p, p + Vector3.new(math.cos(a), 0, math.sin(a)))
			local set = { tPart(fx, V3(5, 0.25, 8), cf, ORANGE, Enum.Material.Neon, 0.45) }
			for tI = -1.5, 1.5 do
				table.insert(set, tPart(fx, V3(1.3, 0.25, 1.6), cf * CF(tI * 1.25, 0, -5.2 + math.abs(tI) * 0.35), GOLD, Enum.Material.Neon, 0.45))
			end
			table.insert(prints, set)
			sfx("boom", 0.5, 0.7 + i * 0.03); shake = math.max(shake, 0.9)
			task.wait(0.17)
		end
		task.wait(0.2)
		---------------- 5.4 - 7.9  rapid growth; the clouds split apart round your head
		say("GROWING...")
		sfx("rumble", 0.9, 0.5); sfx("roar", 0.55, 0.5)
		low = 0.06
		local HUGE = 150
		for _, d in ipairs(clone:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
		local split = false
		animate(2.3, function(a)
			local g = a * a * (3 - 2 * a)
			pcall(function() clone:ScaleTo(baseScale * (baseH + (HUGE - baseH) * g ^ 1.5) / baseH) end)
			standOnGround(); sizeAura()
			shake = math.max(shake, 0.7)
			for _, set in ipairs(prints) do for _, p in ipairs(set) do p.Transparency = 0.45 + 0.55 * a end end
			if not split and cloneH > 82 then
				split = true
				thunder(1); sfx("whoosh", 0.9, 0.45)
				task.spawn(function()
					animate(0.9, function(e)
						for _, c in ipairs(clouds) do c.part.CFrame = c.base + c.dir * (130 * easeOut(e)) end
					end)
				end)
			end
		end)
		for _, set in ipairs(prints) do for _, p in ipairs(set) do p:Destroy() end end
		say("The clouds part before you.")
		orbitSpeed = 0.35
		task.wait(0.2)
		holdPoint("goliath")
		---------------- 7.9 - 10.2  GOLIATH
		thunder(1); sfx("fanfare", 0.5)
		flash.BackgroundColor3 = PALE; flash.BackgroundTransparency = 0.2
		tween(flash, 0.6, { BackgroundTransparency = 1 })
		glow.BackgroundTransparency = 0.45; tween(glow, 2.5, { BackgroundTransparency = 0.85 })
		cut.Title.Text = string.upper(h.Name); cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
		cut.Title.TextColor3 = GOLD
		setRainbow(cut.Title, false)
		cut.Title.Size = UDim2.new(3, 0, 0, 440); cut.Title.TextTransparency = 0.6
		TweenService:Create(cut.Title, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Size = UDim2.new(0.95, 0, 0, 150), TextTransparency = 0 }):Play()
		tween(cut.Title.UIStroke, 0.3, { Transparency = 0.1 })
		task.wait(0.3)
		shake = 3.5
		TweenService:Create(camera, TweenInfo.new(0.4, Enum.EasingStyle.Back), { FieldOfView = fov0 + 10 }):Play()
		cut.Chance.Text = Heights.FormatChance(h.Chance)
		tween(cut.Chance, 0.4, { TextTransparency = 0 })
		sub.Text = Heights.Format(h.Scale) .. "  -  the world trembles before you!"
		task.wait(2.0)
		---------------- 10.2 - 11  the final shockwave
		spikes.Rate = 0; embers.Rate = 0; dust.Rate = 0
		sfx("boom", 1, 0.6); sfx("whoosh", 0.9, 0.4)
		local wave = tPart(fx, V3(3, 1, 1), CF(youPos + up * cloneH * 0.3) * ANG(0, 0, math.pi / 2), PALE, Enum.Material.Neon, 0.1, Enum.PartType.Cylinder)
		animate(0.55, function(a)
			wave.Size = V3(3 + cloneH * 0.3 * a, cloneH * 14 * a, cloneH * 14 * a); wave.Transparency = 0.1 + 0.6 * a
		end)
		flash.BackgroundColor3 = Color3.new(1, 1, 1); flash.BackgroundTransparency = 0
		shake = 2
	end
	local ok, err = pcall(story)
	if not ok then warn("Goliath cutscene error: " .. tostring(err)) end

	---------------- back to gameplay
	tween(cut.Title, 0.4, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.4, { Transparency = 1 })
	tween(cut.Chance, 0.4, { TextTransparency = 1 }); tween(sub, 0.4, { TextTransparency = 1 })
	tween(glow, 0.4, { BackgroundTransparency = 1 })
	tween(barTop, 0.5, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.5, { Size = UDim2.fromScale(1, 0) })
	task.wait(0.35)
	conn:Disconnect()
	fx:Destroy()
	storm:Destroy()
	Lighting.Brightness = savedBrightness
	if atmo then atmo.Density = atmoDensity; atmo.Haze = atmoHaze end
	for d, v in pairs(hidden) do if d.Parent then d.LocalTransparencyModifier = v end end
	camera.FieldOfView = fov0
	camera.CameraType = Enum.CameraType.Custom
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	tween(flash, 0.8, { BackgroundTransparency = 1 })
	tween(cut, 0.6, { BackgroundTransparency = 1 }).Completed:Wait()
	cut.Visible = false
	bar.Visible = barWas; cur.Visible = curWas
end

---------------------------------------------------------------- HERCULES: the demigod of strength descends from the heavens
-- ~14.5 s. 0 freeze, horn, golden sky · 1 swirling clouds, light pillars, ground runes · 3 spirit lion + chains ·
-- 5 aura erupts, you grow · 7 pull back: wings, runes, bloom · 9 silence, title letter by letter · 11 shockwave · 13 settle.
local function makeSpiritLion(parent)
	-- built 10 studs tall; pivot between its paws, facing -Z. Everything glows.
	local m = Instance.new("Model"); m.Name = "SpiritLion"
	local models = ReplicatedStorage:FindFirstChild("CutsceneModels")
	local src = models and models:FindFirstChild("SpiritLion")
	if src and src:IsA("BasePart") then
		-- the lion modelled in Blender: faces -Z, paws at the bottom; a golden glow outline makes it look like energy
		local g = src:Clone()
		local k = 10.8 / g.Size.Y
		g.Size = g.Size * k
		g.CFrame = CF(0, g.Size.Y / 2, 0.11 * k * (src.Size.Y / 1.9139))
		g.Anchored = true; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false; g.CastShadow = false
		g.Transparency = 1
		g.Parent = m
		local hl = Instance.new("Highlight"); hl.Name = "Glow"; hl.Adornee = m
		hl.FillColor = Color3.fromRGB(255, 215, 110); hl.FillTransparency = 1; hl.OutlineColor = Color3.fromRGB(255, 245, 200); hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded; hl.Parent = m
		m.WorldPivot = CFrame.new()
		m.Parent = parent
		return m
	end
	local GOLD, MANE = Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 140, 40)
	local function p(size, pos, col, shape, rot)
		return tPart(m, size, CF(pos) * (rot or CFrame.identity), col or GOLD, Enum.Material.Neon, 1, shape)
	end
	p(V3(4.2, 4, 8), V3(0, 5.2, 1))                                    -- body
	p(V3(4.6, 4.6, 3.4), V3(0, 5.6, -2.6))                             -- chest
	for _, sx in ipairs({ -1, 1 }) do
		p(V3(1.3, 3.4, 1.5), V3(sx * 1.4, 1.7, -3))                    -- front legs
		p(V3(1.3, 3.4, 1.7), V3(sx * 1.4, 1.7, 4))                     -- back legs
		p(V3(1.7, 0.7, 2.1), V3(sx * 1.4, 0.35, -3.4))                 -- paws
		p(V3(1.7, 0.7, 2.1), V3(sx * 1.4, 0.35, 3.7))
		p(V3(0.9, 1.1, 0.5), V3(sx * 1.5, 10.2, -4.3), MANE)           -- ears
		p(V3(0.55, 0.4, 0.2), V3(sx * 0.85, 8.6, -6.55), Color3.new(1, 1, 1)).Name = "Eye"
	end
	p(V3(6.6, 6.6, 4.4), V3(0, 7.6, -3.9), MANE, Enum.PartType.Ball)   -- mane
	for i = 1, 9 do                                                    -- mane spikes
		local a = i / 9 * math.pi * 2
		p(V3(1, 2.4, 1), V3(math.cos(a) * 3.3, 7.6 + math.sin(a) * 3.3, -3.6), MANE, nil, ANG(0, 0, a - math.pi / 2))
	end
	p(V3(3.4, 3.4, 3), V3(0, 8, -5.2))                                 -- head
	p(V3(2.2, 1.7, 1.7), V3(0, 7.3, -6.8), Color3.fromRGB(255, 230, 150)) -- muzzle
	p(V3(0.8, 0.5, 0.3), V3(0, 7.85, -7.65), MANE)                     -- nose
	p(V3(0.6, 0.6, 5), V3(0, 6.2, 6.8), nil, nil, ANG(0.5, 0, 0))      -- tail
	p(V3(1.3, 1.3, 1.3), V3(0, 7.6, 9), MANE, Enum.PartType.Ball)      -- tail tuft
	m.WorldPivot = CFrame.new()
	m.Parent = parent
	return m
end

local function herculesCutscene(h)
	local LocalPlayer = Players.LocalPlayer
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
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
	cut.Visible = true; cut.BackgroundTransparency = 1
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	local GOLD, ORANGE, PALE, WHITE = Color3.fromRGB(255, 200, 70), Color3.fromRGB(255, 140, 40), Color3.fromRGB(255, 240, 185), Color3.new(1, 1, 1)
	local glow = cut.Glow; glow.BackgroundColor3 = GOLD; glow.BackgroundTransparency = 1
	local function say(text)
		sub.Text = ""
		task.spawn(function() for i = 1, #text do sub.Text = text:sub(1, i); task.wait(0.02) end end)
	end
	tween(barTop, 0.4, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.4, { Size = UDim2.fromScale(1, 0.11) })

	---------------- stage, behind a quick white-gold flash (the "freeze")
	flash.BackgroundColor3 = PALE; flash.BackgroundTransparency = 1
	tween(flash, 0.25, { BackgroundTransparency = 0 }).Completed:Wait()
	local O = STAGE_ORIGIN
	local groundY = O.Y
	local up = Vector3.yAxis
	local youPos = O
	local face = Vector3.new(0, 0, 1)
	local right = face:Cross(up)
	local fx = Instance.new("Folder"); fx.Name = "HerculesFX"
	fx.Parent = workspace
	buildPlain(fx, O)
	-- lighting (saved and restored)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoDensity, atmoHaze = atmo and atmo.Density, atmo and atmo.Haze
	if atmo then atmo.Density = 0; atmo.Haze = 0 end
	local savedBrightness = Lighting.Brightness
	local heaven = Instance.new("ColorCorrectionEffect"); heaven.Name = "HerculesHeaven"; heaven.Parent = Lighting
	local bloom = Instance.new("BloomEffect"); bloom.Name = "HerculesBloom"; bloom.Intensity = 0; bloom.Size = 20; bloom.Threshold = 1.8; bloom.Parent = Lighting
	local r = Random.new(31)

	-- golden clouds swirling overhead (they part later), far trees that will bend in the shockwave
	local clouds = {}
	for i = 1, 24 do
		local c = tPart(fx, V3(r:NextNumber(30, 52), r:NextNumber(5, 8), r:NextNumber(18, 30)), CF(youPos), Color3.fromRGB(255, 225, 150))
		c.CastShadow = false; c.Transparency = 0.15
		table.insert(clouds, { part = c, a = r:NextNumber(0, math.pi * 2), rad = r:NextNumber(8, 75), y = r:NextNumber(92, 108) })
	end
	local cloudSpin, cloudPush = 0, 0
	local trees = {}
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local base = youPos + dir * r:NextNumber(340, 420)
		local trunk = tPart(fx, V3(5, 30, 5), CF(base + up * 15), Color3.fromRGB(105, 75, 45), Enum.Material.Wood)
		local top = tPart(fx, V3(26, 26, 26), CF(base + up * 38), Color3.fromRGB(70, 150, 65), Enum.Material.Grass, 0, Enum.PartType.Ball)
		table.insert(trees, { trunk = trunk, top = top, base = base, dir = dir, dist = (base - youPos).Magnitude, bend = 0 })
	end
	local function bendTree(t, k)
		local axis = up:Cross(t.dir)
		local rot = CFrame.fromAxisAngle(axis, k)
		t.trunk.CFrame = CF(t.base) * rot * CF(0, 15, 0)
		t.top.CFrame = CF(t.base) * rot * CF(0, 38, 0)
	end

	---------------- you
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
	local baseScale = clone:GetScale()
	local cloneH = 5
	local function standOnGround()
		local bcf, bsz = clone:GetBoundingBox()
		clone:PivotTo(clone:GetPivot() + Vector3.new(youPos.X - bcf.X, groundY - (bcf.Y - bsz.Y / 2), youPos.Z - bcf.Z))
		cloneH = bsz.Y
	end
	clone:PivotTo(CFrame.lookAt(youPos + up * 3, youPos + up * 3 + face))
	standOnGround()
	local baseH = cloneH
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end

	---------------- aura
	local field = tPart(fx, V3(3, 5, 2), CF(youPos + up * 2.5), WHITE, nil, 1)
	local spikes = emitter(field, { Texture = AURA_SHARD, LightEmission = 1, LightInfluence = 0, Brightness = 2,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.35, GOLD), ColorSequenceKeypoint.new(1, ORANGE) }),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.2, 0.2), NumberSequenceKeypoint.new(0.75, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		Drag = 3, ZOffset = -1.5 })
	local embers = emitter(field, { Texture = "rbxasset://textures/particles/fire_sparks_main.dds", LightEmission = 1, Color = ColorSequence.new(PALE, GOLD),
		Shape = Enum.ParticleEmitterShape.Sphere, SpreadAngle = Vector2.new(20, 20), Rotation = NumberRange.new(0, 360) })
	local sunGlow = emitter(field, { Texture = "rbxasset://textures/particles/sparkles_main.dds", LightEmission = 1, Color = ColorSequence.new(PALE),
		Transparency = NumberSequence.new(0.55, 1), Speed = NumberRange.new(0), RotSpeed = NumberRange.new(40), Lifetime = NumberRange.new(0.6, 0.9), ZOffset = -3 })
	local light = Instance.new("PointLight"); light.Color = GOLD; light.Brightness = 0; light.Range = 30; light.Parent = field
	local skyAt = tPart(fx, V3(160, 1, 160), CF(youPos + up * 85), WHITE, nil, 1)
	local motes = emitter(skyAt, { Texture = "rbxasset://textures/particles/sparkles_main.dds", LightEmission = 1, Color = ColorSequence.new(PALE, GOLD),
		Size = NumberSequence.new(1.6, 0.4), Lifetime = NumberRange.new(5, 7), Speed = NumberRange.new(10, 16), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(8, 8), Rate = 0 })
	local function sizeAura()
		local H = cloneH
		field.Size = V3(H * 0.45, H * 0.95, H * 0.35); field.CFrame = CF(youPos + up * H * 0.48)
		spikes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, H * 0.12), NumberSequenceKeypoint.new(0.25, H * 0.3), NumberSequenceKeypoint.new(1, H * 0.36) })
		spikes.Lifetime = NumberRange.new(0.4, 0.65); spikes.Speed = NumberRange.new(H * 0.12, H * 0.22); spikes.Acceleration = Vector3.new(0, H * 0.25, 0)
		embers.Size = NumberSequence.new(H * 0.05, 0); embers.Lifetime = NumberRange.new(0.9, 1.6); embers.Speed = NumberRange.new(H * 0.4, H * 0.8)
		sunGlow.Size = NumberSequence.new(H * 1.6, H * 2.2)
		light.Range = math.min(60, H * 3)
	end
	sizeAura()

	-- ground: a glowing disc ringed with Greek letters, cracks, floating rocks
	local disc = tPart(fx, V3(0.2, 30, 30), CF(youPos + up * 0.12) * ANG(0, 0, math.pi / 2), GOLD, Enum.Material.Neon, 1, Enum.PartType.Cylinder)
	-- ancient runes built from glowing bars: each is a list of { x, y, turn, length } in a 1x1 box
	local HP = math.pi / 2
	local RUNES = {
		{ { -0.2, 0, -0.38, 1.05 }, { 0.2, 0, 0.38, 1.05 } },                              -- lambda
		{ { -0.2, 0, -0.38, 1.05 }, { 0.2, 0, 0.38, 1.05 }, { 0, -0.45, HP, 0.9 } },       -- delta
		{ { -0.35, 0, 0, 1 }, { 0.35, 0, 0, 1 }, { 0, 0.45, HP, 0.95 } },                  -- pi
		{ { 0, 0.4, HP, 0.9 }, { 0, 0, HP, 0.6 }, { 0, -0.4, HP, 0.9 } },                  -- xi
		{ { 0, 0, 0, 1 }, { 0, 0.45, HP, 0.9 } },                                          -- tau
		{ { 0, 0, 0.6, 1.1 }, { 0, 0, -0.6, 1.1 } },                                       -- chi
		{ { 0, 0, 0, 1.1 }, { -0.25, 0.1, 0, 0.5 }, { 0.25, 0.1, 0, 0.5 }, { 0, -0.15, HP, 0.6 } }, -- psi
	}
	local function glyph(i)
		local bars = {}
		for _, b in ipairs(RUNES[(i - 1) % #RUNES + 1]) do
			local part = tPart(fx, V3(0.1, 0.1, 0.1), CF(youPos), (i % 2 == 0) and GOLD or PALE, Enum.Material.Neon, 1)
			part.CastShadow = false
			table.insert(bars, { part = part, x = b[1], y = b[2], rot = b[3], len = b[4] })
		end
		return bars
	end
	local function placeGlyph(bars, cf, size)
		for _, b in ipairs(bars) do
			b.part.Size = V3(size * 0.13, size * b.len, size * 0.06)
			b.part.CFrame = cf * CF(b.x * size, b.y * size, 0) * ANG(0, 0, b.rot)
		end
	end
	local groundRunes, backRunes = {}, {}
	for i = 1, 10 do groundRunes[i] = glyph(i) end
	for i = 1, 12 do backRunes[i] = glyph(i + 3) end
	local function showGlyphs(list, on, dur)
		for _, bars in ipairs(list) do
			for _, b in ipairs(bars) do tween(b.part, dur or 0.5, { Transparency = on and 0.15 or 1 }) end
		end
	end
	local rocks = {}
	for i = 1, 20 do
		local rock = tPart(fx, V3(1, 1, 1), CF(youPos), Color3.fromRGB(120, 105, 85), Enum.Material.Slate, 1)
		table.insert(rocks, { part = rock, a = r:NextNumber(0, math.pi * 2), rr = r:NextNumber(0.6, 1.5), phase = r:NextNumber(), speed = r:NextNumber(0.2, 0.45), sz = r:NextNumber(0.04, 0.09) })
	end
	-- orbiting golden chains (two tilted loops of links)
	local links = {}
	for ci = 1, 2 do
		for i = 1, 16 do
			local l = tPart(fx, V3(1, 1, 1), CF(youPos), GOLD, Enum.Material.Neon, 1)
			table.insert(links, { part = l, a = i / 16 * math.pi * 2, tilt = (ci == 1) and 0.5 or -0.5, dirn = (ci == 1) and 1 or -1 })
		end
	end
	local pillars = {}
	local function pillar(pos, width)
		local pl = tPart(fx, V3(1, width, width), CF(pos) * ANG(0, 0, math.pi / 2), PALE, Enum.Material.Neon, 1, Enum.PartType.Cylinder)
		pl.CastShadow = false
		table.insert(pillars, pl)
		task.spawn(function()
			animate(0.5, function(a)
				local hgt = 260 * easeOut(a)
				pl.Size = V3(hgt, width, width); pl.CFrame = CF(pos + up * (260 - hgt / 2)) * ANG(0, 0, math.pi / 2)
				pl.Transparency = 1 - 0.45 * a
			end)
		end)
		return pl
	end
	local function bolt(a, b, w)
		local pts = { a }
		for i = 1, 5 do
			table.insert(pts, a:Lerp(b, i / 6) + Vector3.new(r:NextNumber(-1, 1), r:NextNumber(-1, 1), r:NextNumber(-1, 1)) * (a - b).Magnitude * 0.1)
		end
		table.insert(pts, b)
		local segs = {}
		for i = 1, #pts - 1 do
			table.insert(segs, tPart(fx, V3(w, w, (pts[i + 1] - pts[i]).Magnitude), CFrame.lookAt((pts[i] + pts[i + 1]) / 2, pts[i + 1]), Color3.fromRGB(255, 240, 170), Enum.Material.Neon))
		end
		task.delay(0.1, function() for _, sg in ipairs(segs) do sg:Destroy() end end)
	end
	local function ringWave(col, reach, dur, y)
		local w = tPart(fx, V3(0.6, 2, 2), CF(youPos + up * (y or 0.5)) * ANG(0, 0, math.pi / 2), col, Enum.Material.Neon, 0.15, Enum.PartType.Cylinder)
		task.spawn(function()
			animate(dur, function(a) w.Size = V3(0.6 + reach * 0.01 * a, 2 + reach * easeOut(a), 2 + reach * easeOut(a)); w.Transparency = 0.72 + 0.28 * a end)
			w:Destroy()
		end)
	end

	---------------- the spirit lion
	local lion = makeSpiritLion(fx)
	local lionParts = {}
	for _, d in ipairs(lion:GetDescendants()) do if d:IsA("BasePart") then table.insert(lionParts, d) end end
	local lionAlpha, lionTilt, lionK = 1, 0, 1
	local lionPos = youPos - face * 9
	local function setLionAlpha(a)
		lionAlpha = a
		for _, p in ipairs(lionParts) do p.Transparency = (p.Name == "Eye") and math.clamp(a * 1.2 - 0.2, 0, 1) or (0.15 + 0.85 * a) end
		local hl = lion:FindFirstChild("Glow")
		if hl then hl.FillTransparency = 0.55 + 0.45 * a; hl.OutlineTransparency = a end
	end
	local function placeLion()
		-- pivot faces -Z; make that point along 'face'. Tilting rears its front up.
		lion:PivotTo(CFrame.lookAt(lionPos, lionPos + face) * CFrame.Angles(lionTilt, 0, 0))
	end
	local function scaleLion(heightStuds)
		lionK = heightStuds / 10.8
		pcall(function() lion:ScaleTo(lionK) end)
	end
	scaleLion(9); placeLion()

	---------------- camera
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local shake, orbit, orbitSpeed = 0, 0.5, 0
	local distK, lowK, lookK = 1.5, 0.3, 0.55
	local distT, lowT, lookT = 1.5, 0.3, 0.55
	local auraOn, chainsOn, rocksOn, skyBolts, wingsK, runeSpin = false, false, false, false, 0, 0
	local wings = {}
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		local H = cloneH
		orbit += orbitSpeed * dt
		local kk = math.min(1, dt * 2.5)
		distK += (distT - distK) * kk; lowK += (lowT - lowK) * kk; lookK += (lookT - lookK) * kk
		local dir = Vector3.new(math.sin(orbit), 0, math.cos(orbit))
		local pos = youPos + dir * (H * distK + 9) + up * (H * lowK + 1.2)
		local sh = shake * math.max(1, H / 30)
		camera.CFrame = CFrame.lookAt(pos, youPos + up * (H * lookK)) * CFrame.new(math.random(-10, 10) / 10 * sh, math.random(-10, 10) / 10 * sh, 0)
		camera.Focus = CFrame.new(youPos + up * H * 0.5)
		shake *= 0.9
		-- clouds swirl, and later open up
		cloudSpin += dt * 0.5
		for _, c in ipairs(clouds) do
			local a = c.a + cloudSpin
			local rad = c.rad + cloudPush
			c.part.CFrame = CF(youPos + Vector3.new(math.cos(a) * rad, c.y, math.sin(a) * rad)) * ANG(0, -a, 0)
		end
		-- ground letters circle the disc
		for i, gl in ipairs(groundRunes) do
			local a = i / #groundRunes * math.pi * 2 + t * 0.6
			local rad = math.max(11, H * 0.9)
			-- lying flat on the ground, tops pointing outward
			placeGlyph(gl, CF(youPos + Vector3.new(math.cos(a) * rad, 0.35, math.sin(a) * rad)) * ANG(0, -a - HP, 0) * ANG(-HP, 0, 0), math.max(3, H * 0.14))
		end
		-- the big rune wheel turning behind you
		runeSpin += dt * 0.7
		local wheelC = youPos + up * (H * 0.62) - face * (H * 0.4)
		for i, gl in ipairs(backRunes) do
			local a = i / #backRunes * math.pi * 2 + runeSpin
			local gp = wheelC + right * (math.cos(a) * H * 0.95) + up * (math.sin(a) * H * 0.95)
			placeGlyph(gl, CFrame.lookAt(gp, gp + face) * ANG(0, 0, a - HP), H * 0.13)
		end
		if rocksOn then
			for _, d in ipairs(rocks) do
				local f = (t * d.speed + d.phase) % 1
				d.part.Size = V3(1, 1, 1) * math.max(0.6, H * d.sz)
				d.part.Transparency = (f < 0.1 and 1 - f * 10) or (f > 0.8 and (f - 0.8) * 5) or 0
				local rad = math.max(7, H * d.rr)
				d.part.CFrame = CF(youPos + Vector3.new(math.cos(d.a) * rad, f * math.max(14, H * 1.1), math.sin(d.a) * rad)) * ANG(t * 2 + d.a, t * 1.5, 0)
			end
		end
		if chainsOn then
			for _, l in ipairs(links) do
				local a = l.a + t * 1.8 * l.dirn
				local rad = math.max(5, H * 0.55)
				local local3 = CFrame.Angles(l.tilt, 0, l.tilt * 0.6) * Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad)
				local sz = math.max(0.5, H * 0.05)
				l.part.Size = V3(sz * 0.45, sz * 0.9, sz * 0.45)
				l.part.CFrame = CF(youPos + up * (H * 0.5) + local3) * ANG(a, (l.a * 8 % 2 < 1) and 0 or math.pi / 2, 0)
				l.part.Transparency = 0.05
			end
		end
		if skyBolts and math.random() < 0.12 then
			local a = math.random() * math.pi * 2
			local p1 = youPos + Vector3.new(math.cos(a) * 60, 110, math.sin(a) * 60)
			bolt(p1, p1 + Vector3.new(math.random(-40, 40), -math.random(20, 50), math.random(-40, 40)), 1.2)
		end
		if auraOn and math.random() < 0.3 then
			local a = math.random() * math.pi * 2
			local base = youPos + Vector3.new(math.cos(a) * H * 0.6, 0, math.sin(a) * H * 0.6)
			bolt(base + up * H * (0.2 + math.random() * 0.9), base + Vector3.new(math.random(-1, 1) * H * 0.2, H * math.random() * 0.15, math.random(-1, 1) * H * 0.2), math.max(0.25, H * 0.012))
		end
		-- wings: feathers fan out from your upper back
		if #wings > 0 then
			local anchor = youPos + up * (H * 0.74) - face * (H * 0.1)
			local B = CFrame.lookAt(anchor, anchor + face)
			for _, f in ipairs(wings) do
				local len = H * f.len * wingsK
				f.part.Size = V3(H * 0.07, math.max(0.1, len), H * 0.015)
				f.part.CFrame = B * CFrame.Angles(0, 0, -f.side * (f.ang + math.sin(t * 2.2) * 0.05)) * CF(0, len / 2 + H * 0.06, 0)
				f.part.Transparency = 0.4 + 0.6 * (1 - math.min(1, wingsK))
			end
		end
		placeLion()
	end)

	local function thunder(vol)
		sfx("boom", vol or 0.8, 0.55)
		local was = heaven.Brightness
		heaven.Brightness = was + 0.3
		task.delay(0.08, function() heaven.Brightness = was end)
	end

	local function story()
		---------------- 0.0 - 1.0  freeze. A horn from the heavens. The sky turns gold, lights drift down, the camera rises.
		tween(flash, 0.6, { BackgroundTransparency = 1 })
		sfx("horn", 0.8, 0.5)
		tween(heaven, 1.0, { TintColor = Color3.fromRGB(255, 226, 160), Brightness = 0.04, Contrast = 0.12, Saturation = 0.1 })
		motes.Rate = 35; motes:Emit(40)
		lowT, lookT = 1.1, 1.4
		say("The heavens open...")
		task.wait(1.4)
		---------------- 1.0 - 3.0  clouds swirl, pillars of light, lightning, ground runes, floating rocks, the anthem
		sfx("fanfare", 0.55, 0.85)
		lowT, lookT, distT = 0.35, 0.55, 1.7
		orbitSpeed = 1.3
		skyBolts = true
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2
			pillar(youPos + Vector3.new(math.cos(a) * 55, 0, math.sin(a) * 55), 7)
		end
		tween(disc, 0.8, { Transparency = 0.8 })
		showGlyphs(groundRunes, true, 0.8)
		rocksOn = true
		say("Light breaks through the clouds.")
		task.wait(0.6); thunder(0.7)
		task.wait(0.7); thunder(0.9)
		task.wait(0.6)
		---------------- 3.0 - 5.0  the spirit lion appears and roars; chains orbit; the ground cracks; waves roll out
		say("A lion of pure light answers the call!")
		task.spawn(function() animate(1.0, function(a) setLionAlpha(1 - a) end) end)
		chainsOn = true
		task.wait(0.8)
		sfx("roar", 0.9, 0.8); shake = 1.6
		task.spawn(function() animate(0.5, function(a) lionTilt = 0.22 * math.sin(a * math.pi) end); lionTilt = 0 end)
		sfx("rock", 0.7, 0.7)
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2 + r:NextNumber(-0.2, 0.2)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local L = r:NextNumber(18, 34)
			local mid = youPos + dir * (L / 2) + up * 0.14
			local dark = tPart(fx, V3(1.1, 0.3, 0.1), CFrame.lookAt(mid, mid + dir), Color3.fromRGB(30, 22, 15))
			local core = tPart(fx, V3(0.45, 0.35, 0.1), CFrame.lookAt(mid, mid + dir), GOLD, Enum.Material.Neon)
			task.spawn(function() animate(0.45, function(e) dark.Size = V3(1.1, 0.3, L * easeOut(e)); core.Size = V3(0.45, 0.35, L * easeOut(e)) end) end)
		end
		for i = 1, 3 do
			ringWave(GOLD, 90, 0.7); shake = math.max(shake, 1 + i * 0.4)
			sfx("whoosh", 0.5, 0.7 + i * 0.1)
			task.wait(0.3)
		end
		task.wait(0.5)
		---------------- 5.0 - 7.0  you blaze with light; the aura erupts; pillars surround you; you grow
		say("Divine strength floods through you.")
		distT = 1.0
		auraOn = true
		spikes.Rate = 220; embers.Rate = 160; light.Brightness = 4
		spikes:Emit(80); embers:Emit(120)
		thunder(1); sfx("rumble", 0.9, 0.5)
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2 + 0.4
			pillar(youPos + Vector3.new(math.cos(a) * 24, 0, math.sin(a) * 24), 4)
		end
		task.spawn(function() animate(0.5, function(a) lionTilt = 0.4 * smooth(a) end) end) -- the lion lifts its head to the sky
		task.wait(0.3)
		local HUGE = 150
		for _, d in ipairs(clone:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
		local split = false
		animate(2.2, function(a)
			local g = a * a * (3 - 2 * a)
			pcall(function() clone:ScaleTo(baseScale * (baseH + (HUGE - baseH) * g ^ 1.5) / baseH) end)
			standOnGround(); sizeAura()
			-- the lion grows with you and steps round to your side
			scaleLion(9 + (HUGE * 0.62 - 9) * g ^ 1.5)
			lionPos = (youPos - face * 9):Lerp(youPos + right * (HUGE * 0.78) - face * (HUGE * 0.1), g)
			lionTilt = 0.4 * (1 - g)
			disc.Size = V3(0.2, math.max(30, cloneH * 2.2), math.max(30, cloneH * 2.2)); disc.Transparency = 0.8 + 0.12 * g
			shake = math.max(shake, 0.8)
			if not split and cloneH > 85 then
				split = true
				thunder(1); sfx("whoosh", 0.9, 0.45)
				task.spawn(function() animate(1.0, function(e) cloudPush = 150 * easeOut(e) end) end)
			end
		end)
		---------------- 7.0 - 9.0  pull far back: wings of light, the rune wheel, everything brighter
		distT, lowT, orbitSpeed = 1.75, 0.1, 0.3
		say("")
		spikes.Rate = 70; embers.Rate = 70
		spikes.ZOffset = -cloneH * 0.6; light.Brightness = 0
		for _, pl in ipairs(pillars) do tween(pl, 0.6, { Transparency = 0.88 }) end
		spikes.Brightness = 1; spikes.LightEmission = 0.6
		spikes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(0.75, 0.7), NumberSequenceKeypoint.new(1, 1) })
		for _, side in ipairs({ -1, 1 }) do
			for i = 1, 7 do
				local f = tPart(fx, V3(1, 1, 1), CF(youPos), (i % 2 == 0) and PALE or GOLD, Enum.Material.Neon, 1)
				f.CastShadow = false
				table.insert(wings, { part = f, side = side, ang = 0.35 + i * 0.2, len = 0.95 - i * 0.07 })
			end
		end
		task.spawn(function() animate(0.9, function(a) wingsK = easeOut(a) end) end)
		showGlyphs(backRunes, true, 0.8)
		tween(bloom, 1.2, { Intensity = 0.4 })
		tween(Lighting, 1.2, { Brightness = savedBrightness + 0.5 })
		sfx("whoosh", 0.7, 0.6)
		task.wait(2.0)
		holdPoint("hercules")
		---------------- 9.0 - 11.0  silence. The title lands one letter at a time.
		skyBolts = false; auraOn = false
		orbitSpeed = 0.08
		spikes.Rate = 40; embers.Rate = 40
		task.wait(0.2)
		local name = string.upper(h.Name)
		cut.Title.FontFace = Heights.FontFor(h) or defaultCutFont
		cut.Title.TextColor3 = GOLD
		setRainbow(cut.Title, false)
		cut.Title.Size = UDim2.new(0.95, 0, 0, 150)
		cut.Title.Text = ""; cut.Title.TextTransparency = 0; cut.Title.UIStroke.Transparency = 0.1
		glow.BackgroundTransparency = 0.6
		for i = 1, #name do
			cut.Title.Text = name:sub(1, i)
			sfx("boom", 0.75, 0.75 + i * 0.03); shake = 1.4
			cut.Title.Size = UDim2.new(1.02, 0, 0, 165)
			TweenService:Create(cut.Title, TweenInfo.new(0.11), { Size = UDim2.new(0.95, 0, 0, 150) }):Play()
			task.wait(0.13)
		end
		cut.Chance.Text = "The Divine Titan   -   " .. Heights.FormatChance(h.Chance)
		tween(cut.Chance, 0.5, { TextTransparency = 0 })
		sub.Text = Heights.Format(h.Scale)
		tween(glow, 1.2, { BackgroundTransparency = 0.8 })
		task.wait(1.3)
		---------------- 11.0 - 13.0  final roar, arms raised, the golden shockwave
		sfx("roar", 1, 0.7); shake = 2
		task.spawn(function() animate(0.5, function(a) lionTilt = 0.3 * math.sin(a * math.pi) end); lionTilt = 0 end)
		-- raise both arms (the body is frozen, so swing the arm parts round each shoulder)
		local arms = {}
		for _, side in ipairs({ { "Right", -1 }, { "Left", 1 } }) do
			local upper = clone:FindFirstChild(side[1] .. "UpperArm") or clone:FindFirstChild(side[1] .. " Arm")
			if upper then
				local pivot = (upper.CFrame * CF(0, upper.Size.Y / 2, 0)).Position
				for _, n in ipairs({ side[1] .. "UpperArm", side[1] .. "LowerArm", side[1] .. "Hand", side[1] .. " Arm" }) do
					local part = clone:FindFirstChild(n)
					if part then table.insert(arms, { part = part, cf0 = part.CFrame, pivot = pivot, sign = side[2] }) end
				end
			end
		end
		animate(0.35, function(a)
			for _, arm in ipairs(arms) do
				arm.part.CFrame = CF(arm.pivot) * CFrame.fromAxisAngle(face, arm.sign * 2.5 * easeOut(a)) * CF(-arm.pivot) * arm.cf0
			end
		end)
		sfx("boom", 1, 0.5); sfx("whoosh", 1, 0.4)
		flash.BackgroundColor3 = WHITE; flash.BackgroundTransparency = 0.05
		tween(flash, 0.9, { BackgroundTransparency = 1 })
		shake = 4.5
		local wave = tPart(fx, V3(3, 1, 1), CF(youPos + up * 6) * ANG(0, 0, math.pi / 2), PALE, Enum.Material.Neon, 0.1, Enum.PartType.Cylinder)
		local dustAt = tPart(fx, V3(1, 1, 1), CF(youPos + up * 2), WHITE, nil, 1)
		local dust = emitter(dustAt, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(225, 205, 160)), Transparency = NumberSequence.new(0.4, 1),
			Size = NumberSequence.new(30, 80), Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(120, 260), SpreadAngle = Vector2.new(180, 6) })
		dust:Emit(60)
		animate(1.3, function(a)
			local rad = 520 * easeOut(a)
			wave.Size = V3(3 + 30 * a, rad * 2, rad * 2); wave.Transparency = 0.1 + 0.9 * a
			for _, t in ipairs(trees) do
				local since = (rad - t.dist) / 140
				if since > 0 then bendTree(t, 0.6 * math.exp(-since * 2.2) * math.cos(since * 5)) end
			end
		end)
		wave:Destroy()
		for _, t in ipairs(trees) do bendTree(t, 0) end
		---------------- 13.0 - 14.5  it all settles: lion and wings dissolve, the title fades
		say("")
		local lionFade = Instance.new("Part")
		task.spawn(function()
			local burstAt = tPart(fx, V3(cloneH * 0.4, cloneH * 0.5, cloneH * 0.8), CF(lionPos + up * cloneH * 0.3), WHITE, nil, 1)
			emitter(burstAt, { Texture = "rbxasset://textures/particles/sparkles_main.dds", LightEmission = 1, Color = ColorSequence.new(PALE, GOLD), Shape = Enum.ParticleEmitterShape.Box,
				Size = NumberSequence.new(8, 0), Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(10, 30), SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, 20, 0) }):Emit(90)
			animate(0.9, function(a) setLionAlpha(a); wingsK = 1 - a end)
		end)
		showGlyphs(backRunes, false, 0.8); showGlyphs(groundRunes, false, 0.8)
		chainsOn = false
		for _, l in ipairs(links) do tween(l.part, 0.6, { Transparency = 1 }) end
		for _, pl in ipairs(pillars) do tween(pl, 0.8, { Transparency = 1 }) end
		spikes.Rate = 0; embers.Rate = 12; sunGlow.Rate = 0; motes.Rate = 0
		tween(bloom, 1, { Intensity = 0 }); tween(Lighting, 1, { Brightness = savedBrightness })
		tween(cut.Title, 1, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 1, { Transparency = 1 })
		tween(cut.Chance, 1, { TextTransparency = 1 }); tween(sub, 1, { TextTransparency = 1 })
		tween(glow, 1, { BackgroundTransparency = 1 })
		task.wait(1.3)
	end
	local ok, err = pcall(story)
	if not ok then warn("Hercules cutscene error: " .. tostring(err)) end

	---------------- back to gameplay
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1; cut.Chance.TextTransparency = 1; sub.TextTransparency = 1
	glow.BackgroundTransparency = 1
	tween(barTop, 0.4, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.4, { Size = UDim2.fromScale(1, 0) })
	flash.BackgroundColor3 = WHITE
	tween(flash, 0.3, { BackgroundTransparency = 0 }).Completed:Wait()
	conn:Disconnect()
	fx:Destroy()
	heaven:Destroy(); bloom:Destroy()
	Lighting.Brightness = savedBrightness
	if atmo then atmo.Density = atmoDensity; atmo.Haze = atmoHaze end
	for d, v in pairs(hidden) do if d.Parent then d.LocalTransparencyModifier = v end end
	camera.FieldOfView = fov0
	camera.CameraType = Enum.CameraType.Custom
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	tween(flash, 0.7, { BackgroundTransparency = 1 })
	tween(cut, 0.5, { BackgroundTransparency = 1 }).Completed:Wait()
	cut.Visible = false
	bar.Visible = barWas; cur.Visible = curWas
end

-- Skyscraper "Above The Clouds" lives in the SkyscraperCutscene module; it borrows these helpers.
local function skyscraperLegend(h)
	return require(script:WaitForChild("SkyscraperCutscene")).play(h, {
		cut = cut, flash = flash, bar = bar, cur = cur, result = result, choice = choice, camera = camera, Heights = Heights,
		tween = tween, tPart = tPart, emitter = emitter, animate = animate, easeOut = easeOut, smooth = smooth, sfx = sfx,
		STAGE_ORIGIN = STAGE_ORIGIN, AURA_SHARD = AURA_SHARD, SPARK = SPARK, SMOKE = SMOKE, holdPoint = holdPoint,
	})
end

-- Cinematic cutscene for rare heights. Tier 1: 1 in 250+, tier 2: 1 in 777+, tier 3: 1 in 5000+.
-- Atomic's awakening lives in the AtomicCutscene module (same helpers as Skyscraper)
local function atomicLegend(h)
	return require(script:WaitForChild("AtomicCutscene")).play(h, {
		cut = cut, flash = flash, bar = bar, cur = cur, result = result, choice = choice, camera = camera, Heights = Heights,
		tween = tween, tPart = tPart, emitter = emitter, animate = animate, easeOut = easeOut, smooth = smooth, sfx = sfx,
		STAGE_ORIGIN = STAGE_ORIGIN, AURA_SHARD = AURA_SHARD, SPARK = SPARK, SMOKE = SMOKE, holdPoint = holdPoint,
	})
end

-- Goliath's "The Giant's Shadow" lives in the GoliathCutscene module (same helpers; settings at the top of it)
local function goliathShadow(h)
	local ok, played = pcall(function()
		return require(script:WaitForChild("GoliathCutscene")).play(h, {
			cut = cut, flash = flash, bar = bar, cur = cur, result = result, choice = choice, camera = camera, Heights = Heights,
			tween = tween, tPart = tPart, emitter = emitter, animate = animate, easeOut = easeOut, smooth = smooth, sfx = sfx,
			STAGE_ORIGIN = STAGE_ORIGIN, SPARK = SPARK, SMOKE = SMOKE,
		})
	end)
	if not ok then warn("[Goliath cutscene] " .. tostring(played)) end
	return ok and played
end

-- the 4-second aura reveal (black, blue edge glow, cyan flash, your character) before some heights' cutscenes;
-- which heights is set in the AuraReveal module
local function auraReveal(h, quickRoll)
	local ok, err = pcall(function()
		local AR = require(script:WaitForChild("AuraReveal"))
		if AR.shouldPlay(h, quickRoll) then AR.play(h, { bar = bar, cur = cur, sfx = sfx }) end
	end)
	if not ok then warn("[Aura reveal] " .. tostring(err)) end
end

-- Hercules' own 6-second aura reveal (HerculesReveal module); it replaces the old Hercules cutscene
local function herculesReveal(h)
	local ok, played = pcall(function()
		return require(script:WaitForChild("HerculesReveal")).play(h, { sfx = sfx, STAGE_ORIGIN = STAGE_ORIGIN })
	end)
	if not ok then warn("[Hercules reveal] " .. tostring(played)) end
	return ok and played
end

-- heights that only get the short aura reveal, not their own (main) cutscene
local NO_MAIN_CUTSCENE = { Mega = true, Titan = true, Behemoth = true, Colossal = true }

-- Giant's "Ankle Breaker" (GiantCourt module): first person on an indoor court; it replaces the old Giant cutscene
local function giantCourt(h)
	local ok, played = pcall(function()
		return require(script:WaitForChild("GiantCourt")).play(h, { sfx = sfx, STAGE_ORIGIN = STAGE_ORIGIN, Heights = Heights })
	end)
	if not ok then warn("[Giant court] " .. tostring(played)) end
	return ok and played
end

-- Zeus's 12-second reveal (ZeusReveal module): it replaces the old Zeus cutscene
local function zeusReveal(h)
	local ok, played = pcall(function()
		return require(script:WaitForChild("ZeusReveal")).play(h, { sfx = sfx, STAGE_ORIGIN = STAGE_ORIGIN, Heights = Heights })
	end)
	if not ok then warn("[Zeus reveal] " .. tostring(played)) end
	return ok and played
end

-- Lagann's 25-second first-person discovery scene (LagannReveal module)
local function lagannReveal(h)
	local ok, played = pcall(function()
		return require(script:WaitForChild("LagannReveal")).play(h, { sfx = sfx, STAGE_ORIGIN = STAGE_ORIGIN, Heights = Heights })
	end)
	if not ok then warn("[Lagann reveal] " .. tostring(played)) end
	return ok and played
end

-- Arc Gurren Lagann's 20-second galaxy cutscene (ArcReveal module)
local function arcReveal(h)
	local ok, played = pcall(function()
		return require(script:WaitForChild("ArcReveal")).play(h)
	end)
	if not ok then warn("[Arc Gurren Lagann reveal] " .. tostring(played)) end
	return ok and played
end

-- Gurren Lagann's cutscene with Darkestman and Simon in the desert (GurrenReveal module)
local function gurrenReveal(h)
	local ok, played = pcall(function()
		return require(script:WaitForChild("GurrenReveal")).play(h, { sfx = sfx, STAGE_ORIGIN = STAGE_ORIGIN, Heights = Heights })
	end)
	if not ok then warn("[Gurren Lagann reveal] " .. tostring(played)) end
	return ok and played
end

local function cutscene(h)
	if h.Name == "Arc Gurren Lagann" and arcReveal(h) then return end
	if h.Name == "Gurren Lagann" and gurrenReveal(h) then return end
	if h.Name == "Lagann" and lagannReveal(h) then return end
	if h.Name == "Hercules" and herculesReveal(h) then return end
	if h.Name == "Zeus" and zeusReveal(h) then return end -- (if it can't play, the old scene plays instead) -- (if it can't play, the old scene plays instead)
	auraReveal(h)
	if NO_MAIN_CUTSCENE[h.Name] then return end
	if h.Name == "Giant" and giantCourt(h) then return end -- (if it can't play, the old Giant scene plays instead)
	if h.Name == "Atomic" then return atomicLegend(h) end
	if h.Name == "Skyscraper" then return skyscraperLegend(h) end
	if h.Name == "Goliath" then if goliathShadow(h) then return end; return goliathCutscene(h) end -- (the old scene is the fallback)
	if h.Name == "Hercules" then return herculesCutscene(h) end
	if h.Name == "Goliath" or h.Name == "Hercules" then return brawlCutscene(h) end
	if h.Name == "Giant" then return giantCutscene(h) end
	if h.Name == "Mega" then return megaCutscene(h) end
	if h.Name == "Colossal" then return colossalCutscene(h) end
	if h.Name == "Titan" then return titanCutscene(h) end
	if h.Name == "Behemoth" then return behemothCutscene(h) end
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
	setRainbow(cut.Title, h.Rainbow); glowFor(cut.Title, h)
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

-- Collections: "Replay Cutscene" fires the HeightRollUI.ReplayCutscene BindableEvent with a height name
do
	local replay = script.Parent:FindFirstChild("ReplayCutscene") or Instance.new("BindableEvent")
	replay.Name = "ReplayCutscene"
	replay.Parent = script.Parent
	replay.Event:Connect(function(name)
		local h = Heights.ByName[name or ""]
		if not h or busy or cut.Visible then return end
		busy = true
		local resultWas, choiceWas = result.Visible, choice.Visible
		local ok, err = pcall(cutscene, h)
		if not ok then warn("[Collections] replay " .. tostring(name) .. ": " .. tostring(err)) end
		result.Visible = resultWas; choice.Visible = choiceWas
		busy = false
	end)
end

local function setRolling(on) Players.LocalPlayer:SetAttribute("Rolling", on or nil) end -- (FishingClient reads it: no fishing mid-roll)
local function doRoll()
	if busy then return end
	-- no rolling while fishing or using the workshop
	local fishing, shop = Players.LocalPlayer:GetAttribute("FishingOpen"), Players.LocalPlayer:GetAttribute("ShopOpen")
	if fishing or shop then
		local fishingUI = Players.LocalPlayer.PlayerGui:FindFirstChild("FishingUI")
		local n = fishingUI and fishingUI:FindFirstChild("LocalNotice")
		if n and not autoOn then n:Fire(fishing and "Stop fishing to roll!" or "Close the workshop to roll!", Color3.fromRGB(255, 215, 90)) end
		return
	end
	busy = true
	setRolling(true)
	hideToken += 1
	showChoice(false)
	local started = os.clock()
	cooldownFill()
	task.spawn(rollDice)
	-- roll sound every time you roll (faster and shorter on quick roll)
	local rollSound = sfx("dice", 0.7, quickOn and 1.35 or 1.1)
	local function stopRollSound()
		if rollSound and rollSound.Parent then
			TweenService:Create(rollSound, TweenInfo.new(0.2), { Volume = 0 }):Play()
			game:GetService("Debris"):AddItem(rollSound, 0.25)
		end
	end
	local res = RollRF:InvokeServer()
	if not res then stopRollSound(); busy = false; setRolling(false); return end
	rolls = res.rolls
	updateCounter()
	local h = Heights.ByName[res.name]
	if not quickOn then spin() end
	stopRollSound()
	if h.Chance >= Heights.CutsceneAt then cutscene(h) else auraReveal(h, quickOn) end -- (commons: the aura reveal)
	-- a little pop as the result lands (higher pitch for lucky rolls)
	sfx("hit", 0.35, res.lucky and 1.6 or 1.35)
	showHeight(h, res.lucky)
	pop(result.Title)
	-- make sure the cooldown has passed before allowing another roll
	local left = Heights.RollCooldown - (os.clock() - started)
	if left > 0 then task.wait(left) end
	busy = false
	setRolling(false)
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
-- Auto roll and Quick roll are game passes (IDs and the prices shown in HeightRNG.Passes; free while an ID is 0).
-- Without the pass the button shows its price and opens the purchase prompt; buying unlocks it straight away.
local Passes = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("Passes"))
local MarketplaceService = game:GetService("MarketplaceService")
local function owns(key)
	return (Passes[key] or 0) == 0 or Players.LocalPlayer:GetAttribute(key .. "Pass") == true
end
local function showLocked(btn, name, key, on)
	if owns(key) then setToggle(btn, name, on)
	else
		setToggle(btn, name, false)
		btn.Label.Text = name .. " : R$" .. tostring(Passes[key .. "Price"] or "")
	end
end
local function showQuick() showLocked(quickBtn, "Quick roll", "QuickRoll", quickOn) end
local function showAuto() showLocked(autoBtn, "Auto roll", "AutoRoll", autoOn) end
local prompted = {} -- (only a purchase made right now switches the feature on; owning it from before doesn't)
local function promptPass(key)
	prompted[key] = true
	pcall(function() MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, Passes[key]) end)
end
quickBtn.Activated:Connect(function()
	if not owns("QuickRoll") then promptPass("QuickRoll") return end
	quickOn = not quickOn; showQuick()
end)
Players.LocalPlayer:GetAttributeChangedSignal("QuickRollPass"):Connect(function()
	if owns("QuickRoll") and prompted.QuickRoll then quickOn = true end -- (just bought it: switch it on)
	showQuick()
end)
Players.LocalPlayer:GetAttributeChangedSignal("AutoRollPass"):Connect(showAuto)
autoBtn.Activated:Connect(function()
	if not owns("AutoRoll") then promptPass("AutoRoll") return end
	autoOn = not autoOn
	setToggle(autoBtn, "Auto roll", autoOn)
	Players.LocalPlayer:SetAttribute("AutoRolling", autoOn or nil) -- (FishingClient: "Turn off Auto roll to fish!")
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

-- going fishing switches auto roll off (FishingClient sets the attribute StopAutoRoll)
Players.LocalPlayer:GetAttributeChangedSignal("StopAutoRoll"):Connect(function()
	if autoOn then
		autoOn = false
		setToggle(autoBtn, "Auto roll", false)
		Players.LocalPlayer:SetAttribute("AutoRolling", nil)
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
showAuto(); showQuick()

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
