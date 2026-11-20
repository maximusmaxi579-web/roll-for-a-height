-- SKYSCRAPER  -  "Above The Clouds"  (1 in 100,000)
-- Time freezes. A city of light builds itself around you, you rise with it, through the clouds,
-- a halo of rings locks in behind you, the title is raised out of the cloud sea as skyscrapers,
-- Sky Islands shrinks to a toy at your feet, and one shockwave clears the sky.
-- ModuleScript under RollClient; RollClient passes its shared cutscene helpers in X.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local M = {}

local CYAN = Color3.fromRGB(60, 230, 255)
local ICE = Color3.fromRGB(205, 250, 255)
local WHITE = Color3.new(1, 1, 1)
local SILVER = Color3.fromRGB(196, 206, 220)
local GLASS = Color3.fromRGB(34, 52, 76)
local TAU = math.pi * 2

-- 5x7 pixel letters for the title that is built out of skyscrapers
local GLYPHS = {
	S = { " ####", "#    ", "#    ", " ### ", "    #", "    #", "#### " },
	K = { "#   #", "#  # ", "# #  ", "##   ", "# #  ", "#  # ", "#   #" },
	Y = { "#   #", "#   #", " # # ", "  #  ", "  #  ", "  #  ", "  #  " },
	C = { " ####", "#    ", "#    ", "#    ", "#    ", "#    ", " ####" },
	R = { "#### ", "#   #", "#   #", "#### ", "# #  ", "#  # ", "#   #" },
	A = { " ### ", "#   #", "#   #", "#####", "#   #", "#   #", "#   #" },
	P = { "#### ", "#   #", "#   #", "#### ", "#    ", "#    ", "#    " },
	E = { "#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#####" },
}

local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

function M.play(h, X)
	local cut, flash, bar, cur, result, choice, camera = X.cut, X.flash, X.bar, X.cur, X.result, X.choice, X.camera
	local tween, tPart, emitter, animate, easeOut, smooth, sfx = X.tween, X.tPart, X.emitter, X.animate, X.easeOut, X.smooth, X.sfx
	local Heights = X.Heights
	local SPARK, SMOKE, AURA_SHARD = X.SPARK, X.SMOKE, X.AURA_SHARD
	local hold = X.holdPoint or function() end
	local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles

	local player = Players.LocalPlayer
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local s0 = 1
	pcall(function() s0 = char:GetScale() end)
	local barWas, curWas = bar.Visible, cur.Visible
	result.Visible = false; bar.Visible = false; cur.Visible = false; choice.Visible = false

	-- overlay pieces shared with the other cutscenes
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
	-- the title gets a cyan glow outline here; remember the normal one so other heights don't inherit it
	local strokeWas = { color = cut.Title.UIStroke.Color, thickness = cut.Title.UIStroke.Thickness, font = cut.Title.FontFace, textColor = cut.Title.TextColor3 }
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1
	cut.Chance.TextTransparency = 1; cut.Chance.Text = ""
	sub.Text = ""; sub.TextTransparency = 0
	local glow = cut.Glow; glow.BackgroundColor3 = CYAN; glow.BackgroundTransparency = 1
	local function say(text)
		sub.Text = ""
		task.spawn(function() for i = 1, #text do sub.Text = text:sub(1, i); task.wait(0.025) end end)
	end
	tween(barTop, 0.4, { Size = UDim2.fromScale(1, 0.11) }); tween(barBot, 0.4, { Size = UDim2.fromScale(1, 0.11) })

	---------------- the roll freezes in a flash
	flash.BackgroundColor3 = ICE; flash.BackgroundTransparency = 1
	sfx("whoosh", 0.8, 0.35)
	tween(flash, 0.2, { BackgroundTransparency = 0 }).Completed:Wait()

	local O = X.STAGE_ORIGIN
	local groundY = O.Y
	local up = Vector3.yAxis
	local youPos = O
	local face = V3(0, 0, 1)
	local right = face:Cross(up)
	local CLOUD_Y = groundY + 170
	local fx = Instance.new("Folder"); fx.Name = "SkyscraperFX"; fx.Parent = workspace
	local r = Random.new(2077)
	---------------- lighting: low sun, height fog, grey "frozen" grade (all put back at the end)
	local saved = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Exposure = Lighting.ExposureCompensation,
		Ambient = Lighting.Ambient, Outdoor = Lighting.OutdoorAmbient }
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoSaved = atmo and { Density = atmo.Density, Haze = atmo.Haze, Glare = atmo.Glare, Color = atmo.Color, Decay = atmo.Decay, Offset = atmo.Offset }
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	local raysSaved = rays and { Enabled = rays.Enabled, Intensity = rays.Intensity, Spread = rays.Spread }
	Lighting.ClockTime = 17.3
	Lighting.Brightness = 2.6; Lighting.ExposureCompensation = 0
	Lighting.Ambient = Color3.fromRGB(90, 110, 140); Lighting.OutdoorAmbient = Color3.fromRGB(140, 165, 200)
	if atmo then
		atmo.Density = 0.1; atmo.Haze = 0.6; atmo.Glare = 0.6; atmo.Offset = 0.1
		atmo.Color = Color3.fromRGB(205, 235, 255); atmo.Decay = Color3.fromRGB(110, 160, 220)
	end
	if rays then rays.Enabled = true; rays.Intensity = 0.12; rays.Spread = 0.6 end
	local grade = Instance.new("ColorCorrectionEffect"); grade.Name = "SkyscraperGrade"
	grade.Saturation = -1; grade.Contrast = 0.3; grade.Brightness = 0.02; grade.TintColor = Color3.fromRGB(220, 245, 255); grade.Parent = Lighting
	local bloom = Instance.new("BloomEffect"); bloom.Name = "SkyscraperBloom"; bloom.Intensity = 0.4; bloom.Size = 24; bloom.Threshold = 1.8; bloom.Parent = Lighting
	local sunDir = Lighting:GetSunDirection()

	---------------- stage: a dark glass city floor ringed with light, the ocean far below
	tPart(fx, V3(8000, 2, 8000), CF(youPos - up * 600), Color3.fromRGB(22, 64, 104), Enum.Material.Glass, 0)
	local function disc(rad, y, col, mat, trans)
		return tPart(fx, V3(0.2, rad * 2, rad * 2), CF(youPos + up * y) * ANG(0, 0, math.pi / 2), col, mat, trans, Enum.PartType.Cylinder)
	end
	local layer = 0
	for _, rad in ipairs({ 330, 255, 185, 120, 60 }) do
		layer += 1
		disc(rad, layer * 0.1, CYAN, Enum.Material.Neon, 0.15)
		disc(rad - 1.5, layer * 0.1 + 0.05, GLASS, Enum.Material.SmoothPlastic, 0).Reflectance = 0.25
	end
	for k = 1, 16 do
		local a = k / 16 * TAU
		local dir = V3(math.cos(a), 0, math.sin(a))
		tPart(fx, V3(0.6, 0.15, 270), CFrame.lookAt(youPos + up * 0.62 + dir * 195, youPos + up * 0.62 + dir * 400), CYAN, Enum.Material.Neon, 0.3)
	end

	-- (a spot the city keeps clear in front of your knee; the miniature island that stood here was removed)
	local miniPos = youPos + right * 90 + face * 140 + up * (CLOUD_Y - groundY + 22)

	---------------- the cloud sea (a clear hole around you, a clear runway for the title)
	local textCenter = youPos + face * 230 + up * (CLOUD_Y - groundY)
	local clouds = {}
	local function addCloud(p, size, trans)
		local c = tPart(fx, size, CF(p) * ANG(0, r:NextNumber(0, math.pi), 0), WHITE, Enum.Material.SmoothPlastic, trans)
		c.CastShadow = false
		table.insert(clouds, { part = c, base = c.CFrame, push = Vector3.zero, dist = (V3(p.X, youPos.Y, p.Z) - youPos).Magnitude })
	end
	for i = 1, 110 do
		local a, d = r:NextNumber(0, TAU), r:NextNumber(205, 1000)
		local p = youPos + V3(math.cos(a) * d, 0, math.sin(a) * d)
		local rel = p - youPos
		local along, across = rel:Dot(face), rel:Dot(right)
		if not (along > 140 and along < 330 and math.abs(across) < 270) then
			addCloud(V3(p.X, CLOUD_Y + r:NextNumber(-6, 4), p.Z), V3(r:NextNumber(70, 150), r:NextNumber(8, 16), r:NextNumber(50, 120)), 0.06)
			if i % 3 == 0 then addCloud(V3(p.X, CLOUD_Y - 16, p.Z) + right * 40, V3(r:NextNumber(110, 200), 10, r:NextNumber(90, 160)), 0.45) end
		end
	end
	-- a low cloud bank under the title, so the letters rise out of cloud
	-- (lumpy pieces of different sizes, not one flat plank)
	for k = 1, 16 do
		local along = r:NextNumber(-230, 230)
		local slab = tPart(fx, V3(r:NextNumber(50, 90), r:NextNumber(6, 12), r:NextNumber(55, 95)),
			CF(textCenter + (-right) * along + face * r:NextNumber(-22, 22) - up * r:NextNumber(2, 6)) * ANG(0, r:NextNumber(-0.4, 0.4), 0),
			WHITE, Enum.Material.SmoothPlastic, 0.04)
		slab.CastShadow = false
	end

	---------------- the energy city (holograms first, glass later)
	-- Towers modelled in Blender (Blender/Skyscrapers/*.fbx) are used when they have been imported into
	-- ReplicatedStorage.SkyscraperTowers (one Model per tower, MeshParts named ..._Body and ..._Lights).
	-- Mesh towers are full height and rise up out of the floor; without them the towers are plain blocks that stretch.
	local towerFolder = game:GetService("ReplicatedStorage"):FindFirstChild("SkyscraperTowers")
	local templates = {}
	if towerFolder then
		for _, t in ipairs(towerFolder:GetChildren()) do
			if t:IsA("Model") and t:FindFirstChildWhichIsA("BasePart", true) then table.insert(templates, t) end
		end
	end
	local city = {}
	local function setH(b, H)
		H = math.max(H, 0.1)
		if b.model then
			-- top of the tower at H above the floor; the rest is hidden below the glass floor
			local centre = (b.cf * CF(0, H - b.mh / 2, 0)).Position
			b.model:PivotTo(CF(centre) * b.cf.Rotation * b.rel)
		else
			b.body.Size = V3(b.w, H, b.d); b.body.CFrame = b.cf * CF(0, H / 2, 0)
			b.s1.Size = V3(0.5, H * 0.86, 1.4); b.s1.CFrame = b.cf * CF(b.w / 2 + 0.1, H * 0.48, 0)
			b.s2.Size = V3(0.5, H * 0.86, 1.4); b.s2.CFrame = b.cf * CF(-b.w / 2 - 0.1, H * 0.48, 0)
		end
		b.cap.CFrame = b.cf * CF(0, H + 0.4, 0)
		b.H = H
	end
	local function meshTower(b, template)
		local m = template:Clone()
		local bodies, lights = {}, {}
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
				p.Transparency = 1
				if p.Name:find("Light") then
					p.Material = Enum.Material.Neon; p.Color = ICE; table.insert(lights, p)
				else
					p.Material = Enum.Material.ForceField; p.Color = CYAN; table.insert(bodies, p)
				end
			end
		end
		m.Parent = fx
		local _, size0 = m:GetBoundingBox()
		pcall(function() m:ScaleTo(m:GetScale() * b.h2 / size0.Y) end)
		m:PivotTo(b.cf)
		local bcf, bsz = m:GetBoundingBox()
		b.rel = (CF(bcf.Position) * b.cf.Rotation):ToObjectSpace(m:GetPivot())
		b.mh = bsz.Y
		b.w, b.d = bsz.X, bsz.Z
		b.model, b.bodies, b.lights = m, bodies, lights
	end
	local miniFlat = V3(miniPos.X, youPos.Y, miniPos.Z)
	while #city < 34 do
		local a, d = r:NextNumber(0, TAU), r:NextNumber(95, 305)
		local p = youPos + V3(math.cos(a) * d, 0.7, math.sin(a) * d)
		-- keep the lane in front of you clear: the title rises there and towers would cut through the letters
		local rel = p - youPos
		local inTitleLane = rel:Dot(face) > 100 and math.abs(rel:Dot(right)) < 280
		if (p - miniFlat).Magnitude > 75 and not inTitleLane then
			local b = { a = a, w = r:NextNumber(14, 28), d = r:NextNumber(14, 28) }
			b.h1 = r:NextNumber(35, 110) * (0.6 + d / 305 * 0.6)
			b.h2 = b.h1 * r:NextNumber(2.0, 2.7)
			b.cf = CFrame.lookAt(p, V3(youPos.X, p.Y, youPos.Z)) * CFrame.Angles(0, r:NextInteger(0, 3) * math.pi / 2, 0)
			if #templates > 0 then
				meshTower(b, templates[#city % #templates + 1])
				b.cap = tPart(fx, V3(2, 2, 2), b.cf, CYAN, nil, 1) -- invisible, just carries the sparks
			else
				b.body = tPart(fx, V3(1, 1, 1), b.cf, CYAN, Enum.Material.ForceField, 1)
				b.cap = tPart(fx, V3(b.w + 0.6, 0.8, b.d + 0.6), b.cf, CYAN, Enum.Material.Neon, 1)
				b.s1 = tPart(fx, V3(1, 1, 1), b.cf, ICE, Enum.Material.Neon, 1)
				b.s2 = tPart(fx, V3(1, 1, 1), b.cf, ICE, Enum.Material.Neon, 1)
				b.bodies, b.lights = { b.body }, { b.s1, b.s2 }
			end
			b.sparks = emitter(b.cap, { Texture = SPARK, LightEmission = 1, Color = ColorSequence.new(ICE, CYAN), Size = NumberSequence.new(3, 0),
				Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(10, 30), SpreadAngle = Vector2.new(180, 180) })
			setH(b, 0.1)
			table.insert(city, b)
		end
	end

	---------------- debris frozen in mid-air
	local debris = {}
	for i = 1, 26 do
		local p
		repeat p = V3(r:NextNumber(-24, 24), 0, r:NextNumber(-24, 24)) until p.Magnitude > 4
		local d = tPart(fx, V3(r:NextNumber(0.6, 2.4), r:NextNumber(0.6, 2), r:NextNumber(0.6, 2.4)),
			CF(youPos + p + up * r:NextNumber(1.5, 15)) * ANG(r:NextNumber(0, 6), r:NextNumber(0, 6), r:NextNumber(0, 6)), Color3.fromRGB(150, 160, 178), Enum.Material.Slate)
		table.insert(debris, { part = d, cf = d.CFrame, vy = r:NextNumber(2, 7), spin = V3(r:NextNumber(-1, 1), r:NextNumber(-1, 1), r:NextNumber(-1, 1)), age = 0 })
	end
	local debrisFree = false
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
		clone:PivotTo(clone:GetPivot() + V3(youPos.X - bcf.X, groundY + 0.7 - (bcf.Y - bsz.Y / 2), youPos.Z - bcf.Z))
		cloneH = bsz.Y
	end
	clone:PivotTo(CFrame.lookAt(youPos + up * 3, youPos + up * 3 + face))
	standOnGround()
	local hidden = {}
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then hidden[d] = d.LocalTransparencyModifier; d.LocalTransparencyModifier = 1 end
	end

	-- no aura around the character in this cutscene (the halo rings are the only effect on you)
	local function setScale(k)
		pcall(function() clone:ScaleTo(baseScale * k) end)
		standOnGround()
	end

	---------------- halo: three rings and a sky-bending disc behind your head
	local RINGS = {
		{ n = 30, rad = 0.40, w = 0.020, color = CYAN, mat = Enum.Material.Neon, speed = 0.45, tilt = 0.25 },
		{ n = 44, rad = 0.56, w = 0.012, color = WHITE, mat = Enum.Material.Neon, speed = -0.28, tilt = -0.12 },
		{ n = 26, rad = 0.74, w = 0.030, color = SILVER, mat = Enum.Material.Metal, speed = 0.16, tilt = 0.05 },
	}
	local ringSegs, ringK = {}, 0
	for ri, R in ipairs(RINGS) do
		for k = 1, R.n do
			local p = tPart(fx, V3(1, 1, 1), CF(youPos), R.color, R.mat, 1)
			p.CastShadow = false
			table.insert(ringSegs, { part = p, ring = R, a = k / R.n * TAU, short = (ri == 3 and k % 2 == 0) })
		end
	end
	local distort = tPart(fx, V3(0.5, 1, 1), CF(youPos), CYAN, Enum.Material.ForceField, 1, Enum.PartType.Cylinder)
	distort.CastShadow = false
	local function placeRings(t)
		if ringK <= 0 then return end
		local H = cloneH
		local c = youPos + up * H * 0.84 - face * H * 0.2
		for _, s in ipairs(ringSegs) do
			local R = s.ring
			local rad = H * R.rad * (0.6 + 0.4 * ringK)
			local ang = s.a + t * R.speed
			local nrm = (face * math.cos(R.tilt) + up * math.sin(R.tilt)).Unit
			local u = right
			local v = nrm:Cross(u).Unit
			local pos = c + (u * math.cos(ang) + v * math.sin(ang)) * rad
			local tangent = -u * math.sin(ang) + v * math.cos(ang)
			local w = H * R.w
			s.part.Size = V3(w, w, TAU * rad / R.n * (s.short and 0.35 or 0.78))
			s.part.CFrame = CFrame.lookAt(pos, pos + tangent, nrm)
			s.part.Transparency = 1 - ringK
		end
		distort.Size = V3(0.5, H * 1.75 * ringK, H * 1.75 * ringK)
		distort.CFrame = CFrame.fromMatrix(c - face * H * 0.03, face, up)
		distort.Transparency = 1 - 0.5 * ringK * (0.8 + 0.2 * math.sin(t * 3))
	end

	-- lightning, used twice
	local function bolt(a, b, width)
		local pts = { a }
		for i = 1, 8 do
			local jitter = (b - a).Magnitude * 0.05
			table.insert(pts, a:Lerp(b, i / 9) + V3(r:NextNumber(-1, 1), r:NextNumber(-0.3, 0.3), r:NextNumber(-1, 1)) * jitter)
		end
		table.insert(pts, b)
		local segs = {}
		for i = 1, #pts - 1 do
			local p0, p1 = pts[i], pts[i + 1]
			local seg = tPart(fx, V3(width, width, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1), ICE, Enum.Material.Neon, 0)
			seg.CastShadow = false
			table.insert(segs, seg)
		end
		local l = Instance.new("PointLight"); l.Color = ICE; l.Brightness = 8; l.Range = 60; l.Parent = segs[#segs]
		task.delay(0.08, function() for _, s in ipairs(segs) do tween(s, 0.35, { Transparency = 1 }) end end)
		for _, s in ipairs(segs) do Debris:AddItem(s, 0.6) end
	end

	---------------- the title, as pixel skyscrapers on the cloud sea
	local WORD = "SKYSCRAPER"
	local CELL = 7
	local cols = #WORD * 6 - 1
	local sx = -right -- screen-right for a camera looking back at you across the title
	local pixels = {}
	for li = 1, #WORD do
		local g = GLYPHS[WORD:sub(li, li)]
		for row = 1, 7 do
			for col = 1, 5 do
				if g[row]:sub(col, col) == "#" then
					local cx = (li - 1) * 6 + (col - 1) - cols / 2 + 0.5
					table.insert(pixels, { pos = textCenter + sx * cx * CELL - face * (4 - row) * CELL, letter = li, h = 24 })
				end
			end
		end
	end
	local function setPixel(px, k)
		if not px.body then
			px.body = tPart(fx, V3(CELL - 1, 1, CELL - 1), CF(px.pos), GLASS, Enum.Material.Glass, 0)
			px.cap = tPart(fx, V3(CELL - 0.6, 0.8, CELL - 0.6), CF(px.pos), Color3.fromRGB(0, 185, 225), Enum.Material.Neon, 0.2)
			px.body.CastShadow = false
		end
		local H = px.h * k + 0.1
		px.body.Size = V3(CELL - 1, 40 + H, CELL - 1)
		px.body.CFrame = CF(px.pos + up * (H - 40) / 2)
		px.cap.CFrame = CF(px.pos + up * (H + 0.4))
	end
	---------------- camera
	camera.CameraType = Enum.CameraType.Scriptable
	local fov0 = camera.FieldOfView
	local cam = { pos = youPos + face * 5 + up * 2.6 + right * 1.2, look = youPos + up * 2.4, fov = 30 }
	local shake = 0
	local t0 = os.clock()
	local drift = 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		drift += dt * 9
		for _, c in ipairs(clouds) do c.part.CFrame = c.base + right * drift + c.push end
		if debrisFree then
			for _, d in ipairs(debris) do
				d.age += dt
				d.part.CFrame = (d.cf * ANG(d.spin.X * d.age, d.spin.Y * d.age, d.spin.Z * d.age)) + up * d.vy * d.age
			end
		end
		placeRings(t)
		local sh = shake
		shake = math.max(0, shake - dt * 3)
		camera.FieldOfView = cam.fov
		camera.CFrame = CFrame.lookAt(cam.pos, cam.look) * CF(math.random(-10, 10) / 10 * sh, math.random(-10, 10) / 10 * sh, 0)
		camera.Focus = CF(cam.look)
	end)
	local function camMove(dur, p1, l1, f1, ease, onStep)
		local p0, l0, f0 = cam.pos, cam.look, cam.fov
		ease = ease or smooth
		animate(dur, function(a)
			local e = ease(a)
			cam.pos = p0:Lerp(p1, e); cam.look = l0:Lerp(l1, e); cam.fov = f0 + (f1 - f0) * e
			if onStep then onStep(a, e) end
		end)
	end

	local function story()
		---------------- 0.0 - 1.4  TIME FREEZE. Grey world, debris hanging in the air, a slow pull back from your face.
		tween(flash, 0.5, { BackgroundTransparency = 1 })
		sfx("clang", 0.35, 2.2)
		say("Time stops.")
		local pulse = tPart(fx, V3(0.3, 4, 4), CF(youPos + up * 0.8) * ANG(0, 0, math.pi / 2), ICE, Enum.Material.Neon, 0.2, Enum.PartType.Cylinder)
		task.delay(0.6, function() sfx("clang", 0.3, 2.6) end)
		camMove(1.4, youPos + face * 16 + up * 4.5 + right * 6, youPos + up * 3, 42, smooth, function(a)
			pulse.Size = V3(0.3, 4 + 240 * a, 4 + 240 * a); pulse.Transparency = 0.2 + 0.8 * a
		end)
		pulse:Destroy()
		hold("freeze")

		---------------- 1.4 - 4.0  THE CITY OF LIGHT. Colour floods back; a scanning beam sweeps the floor and holographic towers rise.
		say("The sky starts building.")
		tween(grade, 0.6, { Saturation = 0, Contrast = 0.12, TintColor = Color3.fromRGB(240, 250, 255) })
		debrisFree = true
		sfx("rumble", 0.7, 0.8)
		local sweep = tPart(fx, V3(0.6, 1.4, 330), CF(youPos), CYAN, Enum.Material.Neon, 0.1)
		local n = 0
		animate(2.4, function(a)
			local ang = a * TAU
			local dir = V3(math.cos(ang), 0, math.sin(ang))
			sweep.CFrame = CFrame.lookAt(youPos + up * 1 + dir * 165, youPos + up * 1 + dir * 400)
			for _, b in ipairs(city) do
				if not b.born and ang >= b.a then
					b.born = os.clock()
					for _, p in ipairs(b.bodies) do p.Transparency = 0.15 end
					for _, p in ipairs(b.lights) do p.Transparency = 0.4 end
					if not b.model then b.cap.Transparency = 0.1 end
					b.sparks:Emit(14)
					n += 1
					if n % 4 == 0 then sfx("clang", 0.22, 1.6 + n * 0.02) end
				end
				if b.born then setH(b, b.h1 * easeOut((os.clock() - b.born) / 0.6)) end
			end
			local oa = 0.3 + a * 2.0
			cam.pos = youPos + V3(math.cos(oa) * 34, 5 + a * 4, math.sin(oa) * 34)
			cam.look = youPos + up * (3 + a * 2); cam.fov = 70
		end)
		animate(0.5, function()
			for _, b in ipairs(city) do if b.born then setH(b, b.h1 * easeOut((os.clock() - b.born) / 0.6)) end end
		end)
		sweep:Destroy()
		-- holograms turn to glass
		sfx("hit", 0.7, 0.6)
		for _, b in ipairs(city) do
			setH(b, b.h1)
			for _, p in ipairs(b.bodies) do p.Material = Enum.Material.Glass; p.Color = GLASS; p.Transparency = 0.05; p.Reflectance = 0.15 end
			for _, p in ipairs(b.lights) do p.Transparency = 0.1 end
		end
		hold("city")
		---------------- 4.0 - 6.4  ASCENSION I. You and the towers climb together; the camera rides a tower face straight up.
		say("")
		sfx("whoosh", 0.9, 0.7); sfx("rumble", 0.8, 0.7)
		task.delay(1.2, function() sfx("whoosh", 0.9, 1.0) end)
		local camBase = youPos + face * 110 + right * 28
		animate(2.4, function(a)
			local e = smooth(a)
			setScale(1 + 11 * e)
			for _, b in ipairs(city) do setH(b, b.h1 + (b.h2 - b.h1) * e) end
			cam.pos = camBase + up * (4 + 160 * e)
			cam.look = youPos + up * (cloneH * 0.75)
			cam.fov = 70 + 18 * e
		end)
		-- light pillars fire from the tallest towers
		table.sort(city, function(p, q) return p.h2 > q.h2 end)
		for i = 1, 8 do
			local b = city[i]
			local top = (b.cf * CF(0, b.H, 0)).Position
			local pil = tPart(fx, V3(900, 6, 6), CF(top + up * 450) * ANG(0, 0, math.pi / 2), ICE, Enum.Material.Neon, 1, Enum.PartType.Cylinder)
			pil.CastShadow = false
			task.spawn(function()
				tween(pil, 0.2, { Transparency = 0.1 }).Completed:Wait()
				task.wait(0.5)
				tween(pil, 1, { Transparency = 1, Size = V3(900, 1, 1) })
			end)
		end
		hold("rise")

		---------------- 6.4 - 8.6  ASCENSION II. Through the clouds: the camera climbs through the deck as your head breaks above it.
		sfx("whoosh", 0.6, 0.5); sfx("rumble", 0.4, 1.6)
		local camSide = youPos + right * 250 + face * 70
		animate(2.2, function(a)
			local e = smooth(a)
			setScale(12 + 33 * e)
			cam.pos = camSide + up * (CLOUD_Y - groundY - 60 + 95 * e)
			cam.look = youPos + up * (cloneH * 0.86)
			cam.fov = 80 - 6 * e
		end)
		say("Above the clouds.")
		hold("clouds")

		---------------- 8.6 - 10.8  THE HALO. Rings lock in behind your head, the sky bends, one bolt of lightning.
		sfx("horn", 0.7, 0.55)
		tween(bloom, 1, { Intensity = 0.8 })
		local H0 = cloneH
		local haloAt = function() return youPos + up * cloneH * 0.8 end
		cam.pos = youPos + face * H0 * 1.25 + up * H0 * 0.8 + right * H0 * 0.15
		cam.look = haloAt(); cam.fov = 55
		local struck = false
		animate(2.2, function(a)
			local e = smooth(a)
			setScale(45 + 19 * e)
			ringK = easeOut(math.min(1, a / 0.55))
			cam.pos = youPos + face * cloneH * (1.25 - 0.2 * e) + up * cloneH * 0.8 + right * cloneH * 0.15
			cam.look = haloAt(); cam.fov = 55 - 7 * e
			grade.TintColor = Color3.fromRGB(228, 250, 255):Lerp(Color3.fromRGB(190, 240, 255), math.sin(a * math.pi))
			if not struck and a > 0.35 then
				struck = true
				local top = youPos + up * cloneH * 0.84 - face * cloneH * 0.2 + up * cloneH * 0.74
				bolt(top + up * 700 + right * 220, top, math.max(2, cloneH * 0.012))
				sfx("boom", 0.8, 1.3); shake = 0.6
				flash.BackgroundColor3 = ICE; flash.BackgroundTransparency = 0.6
				tween(flash, 0.3, { BackgroundTransparency = 1 })
			end
		end)
		hold("halo")

		---------------- 10.8 - 13.4  THE TITLE. Skyscrapers rise out of the cloud sea and spell your height.
		say("")
		camMove(0.8, textCenter + face * 150 + up * 340, textCenter - face * 20, 50)
		local per, rise = 0.13, 0.45
		local started = os.clock()
		local lastLetter = 0
		animate(#WORD * per + rise, function()
			local t = os.clock() - started
			for _, px in ipairs(pixels) do
				local k = (t - (px.letter - 1) * per) / rise
				if k > 0 then setPixel(px, easeOut(k)) end
			end
			local li = math.floor(t / per) + 1
			if li > lastLetter and li <= #WORD then
				lastLetter = li
				sfx("clang", 0.3, 0.9 + li * 0.07)
			end
		end)
		sfx("fanfare", 0.7, 1)
		cut.Title.Text = "SKYSCRAPER"
		local font = Heights.FontFor(h)
		if font then cut.Title.FontFace = font end
		cut.Title.TextColor3 = h.Color or ICE; cut.Title.UIStroke.Color = h.Glow or CYAN; cut.Title.UIStroke.Thickness = 3
		-- the word built from towers is the title here; the on-screen title slams in on the impact
		cut.Chance.Text = "Above The Clouds   -   " .. Heights.FormatChance(h.Chance)
		sub.Text = Heights.Format(h.Scale)
		tween(glow, 1, { BackgroundTransparency = 0.85 })
		task.wait(0.9)
		hold("title")
		---------------- 13.4 - 15.0  THE WORLD IS A TOY. Straight down past your shoulder: Sky Islands, floating by your foot.
		tween(cut.Chance, 0.4, { TextTransparency = 1 })
		-- the title has been read: it sinks back into the clouds so the next shots aren't cluttered with glowing bars
		task.spawn(function()
			animate(0.6, function(a) for _, px in ipairs(pixels) do if px.body then setPixel(px, 1 - easeOut(a)) end end end)
			for _, px in ipairs(pixels) do if px.body then px.body.Transparency = 1; px.cap.Transparency = 1 end end
		end)
		sfx("whoosh", 0.4, 0.6)
		local H = cloneH
		cam.pos = youPos + right * H * 0.42 + face * H * 0.05 + up * H * 1.02
		-- straight down past your shoulder at the glass city far below
		local cityBelow = youPos + right * 170 + face * 10
		cam.look = cityBelow; cam.fov = 48
		camMove(1.6, youPos + right * H * 0.4 + face * H * 0.12 + up * H * 0.92, cityBelow, 42)
		hold("tiny")

		---------------- 15.0 - 16.8  IMPACT. Arms up, a pillar of light, a shockwave across the whole cloud sea.
		-- keep the camera within ~1x your height: low graphics settings stop drawing things far away
		cam.pos = youPos + right * H * 1.0 + face * H * 0.3 + up * (CLOUD_Y - groundY + 30)
		cam.look = youPos + up * H * 0.6; cam.fov = 80
		local arms = {}
		for _, side in ipairs({ { "Right", -1 }, { "Left", 1 } }) do
			local upper = clone:FindFirstChild(side[1] .. "UpperArm") or clone:FindFirstChild(side[1] .. " Arm")
			if upper then
				local pivot = (upper.CFrame * CF(0, upper.Size.Y / 2, 0)).Position
				for _, nm in ipairs({ side[1] .. "UpperArm", side[1] .. "LowerArm", side[1] .. "Hand", side[1] .. " Arm" }) do
					local part = clone:FindFirstChild(nm)
					if part then table.insert(arms, { part = part, cf0 = part.CFrame, pivot = pivot, sign = side[2] }) end
				end
			end
		end
		sfx("whoosh", 0.8, 0.8)
		animate(0.4, function(a)
			for _, arm in ipairs(arms) do
				arm.part.CFrame = CF(arm.pivot) * CFrame.fromAxisAngle(face, arm.sign * 2.6 * easeOut(a)) * CF(-arm.pivot) * arm.cf0
			end
		end)
		sfx("boom", 1, 0.45); sfx("boom", 0.8, 0.3); sfx("rumble", 1, 0.5)
		-- the title slams in with the shockwave
		cut.Title.TextTransparency = 0; cut.Title.UIStroke.Transparency = 0
		tween(cut.Chance, 0.3, { TextTransparency = 0 })
		flash.BackgroundColor3 = WHITE; flash.BackgroundTransparency = 0.05
		tween(flash, 0.9, { BackgroundTransparency = 1 })
		shake = 3
		bolt(youPos + up * (H + 900) + right * 150, youPos + up * H * 0.95, math.max(3, H * 0.015))
		local pillar = tPart(fx, V3(4000, 1, 1), CF(youPos + up * 2000) * ANG(0, 0, math.pi / 2), ICE, Enum.Material.Neon, 0.05, Enum.PartType.Cylinder)
		pillar.CastShadow = false
		local wave = tPart(fx, V3(2, 1, 1), CF(youPos + up * (CLOUD_Y - groundY + 6)) * ANG(0, 0, math.pi / 2), ICE, Enum.Material.Neon, 0.1, Enum.PartType.Cylinder)
		wave.CastShadow = false
		for _, b in ipairs(city) do b.shattered = false end
		animate(1.4, function(a)
			local rad = 1300 * easeOut(a)
			wave.Size = V3(2 + 20 * a, rad * 2, rad * 2); wave.Transparency = 0.1 + 0.9 * a
			pillar.Size = V3(4000, H * 0.3 * math.sin(math.min(1, a * 1.6) * math.pi * 0.5), H * 0.3 * math.sin(math.min(1, a * 1.6) * math.pi * 0.5))
			pillar.Transparency = 0.05 + 0.95 * smooth(a)
			for _, c in ipairs(clouds) do
				local since = (rad - c.dist) / 300
				if since > 0 then
					local dir = (V3(c.base.X, 0, c.base.Z) - V3(youPos.X, 0, youPos.Z)).Unit
					c.push = dir * 160 * easeOut(since) + up * 25 * easeOut(since)
				end
			end
			for _, b in ipairs(city) do
				if not b.shattered and rad > (V3(b.cf.X, 0, b.cf.Z) - V3(youPos.X, 0, youPos.Z)).Magnitude then
					b.shattered = true
					b.sparks.Size = NumberSequence.new(6, 0); b.sparks:Emit(30)
					for _, p in ipairs(b.bodies) do tween(p, 0.4, { Transparency = 1 }) end
					for _, p in ipairs(b.lights) do tween(p, 0.4, { Transparency = 1 }) end
					tween(b.cap, 0.6, { Transparency = 1 })
				end
			end
		end)
		wave:Destroy(); pillar:Destroy()
		hold("impact")
		---------------- 16.8 - 19.2  FINAL SHOT. Low over the clouds, sun behind you: a silhouette with a halo, the sky still turning.
		local sunFlat = V3(sunDir.X, 0, sunDir.Z)
		sunFlat = sunFlat.Magnitude > 0.05 and sunFlat.Unit or -face
		local function finalPos(k)
			-- a front three-quarter view down the cloud-free title runway, slowly orbiting
			local a = math.atan2(face.Z, face.X) + 0.45 - 0.3 * k
			return youPos + V3(math.cos(a), 0, math.sin(a)) * H * (1.0 - 0.08 * k) + up * (CLOUD_Y - groundY + 40)
		end
		cam.pos = finalPos(0); cam.look = youPos + up * H * 0.72; cam.fov = 75
		tween(cut.Title, 0.6, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.6, { Transparency = 1 })
		tween(cut.Chance, 0.6, { TextTransparency = 1 })
		tween(bloom, 1.5, { Intensity = 1 })
		sfx("horn", 0.5, 0.5)
		say("Above The Clouds.")
		animate(2.4, function(a)
			cam.pos = finalPos(smooth(a)); cam.look = youPos + up * H * 0.72; cam.fov = 75 - 8 * smooth(a)
		end)
		hold("final")
		say("")
		tween(cut.Title, 0.8, { TextTransparency = 1 }); tween(cut.Title.UIStroke, 0.8, { Transparency = 1 })
		tween(cut.Chance, 0.8, { TextTransparency = 1 }); tween(sub, 0.8, { TextTransparency = 1 })
		tween(glow, 0.8, { BackgroundTransparency = 1 })
		task.wait(0.6)
	end
	local ok, err = pcall(story)
	if not ok then warn("Skyscraper cutscene error: " .. tostring(err)) end

	---------------- back to gameplay
	cut.Title.TextTransparency = 1; cut.Title.UIStroke.Transparency = 1; cut.Chance.TextTransparency = 1; sub.TextTransparency = 1
	cut.Title.UIStroke.Color = strokeWas.color; cut.Title.UIStroke.Thickness = strokeWas.thickness
	cut.Title.FontFace = strokeWas.font; cut.Title.TextColor3 = strokeWas.textColor
	glow.BackgroundTransparency = 1
	tween(barTop, 0.4, { Size = UDim2.fromScale(1, 0) }); tween(barBot, 0.4, { Size = UDim2.fromScale(1, 0) })
	flash.BackgroundColor3 = WHITE
	tween(flash, 0.3, { BackgroundTransparency = 0 }).Completed:Wait()
	conn:Disconnect()
	fx:Destroy()
	grade:Destroy(); bloom:Destroy()
	Lighting.ClockTime = saved.ClockTime; Lighting.Brightness = saved.Brightness; Lighting.ExposureCompensation = saved.Exposure
	Lighting.Ambient = saved.Ambient; Lighting.OutdoorAmbient = saved.Outdoor
	if atmo and atmoSaved then for k, v in pairs(atmoSaved) do atmo[k] = v end end
	if rays and raysSaved then for k, v in pairs(raysSaved) do rays[k] = v end end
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

return M
