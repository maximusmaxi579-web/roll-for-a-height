-- Settings: a small HUD button under Inventory that opens a panel with a Night time switch.
-- Night time is local to this player: night lighting, the sky's own stars, and a twinkling star field.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local gui = script.Parent

local BTN = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local TXT = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Regular)
local INK = Color3.fromRGB(15, 15, 18)
local WHITE = Color3.new(1, 1, 1)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corners(frame, color, L)
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ap = Vector2.new(c[1], c[2])
		local off = Vector2.new(c[1] == 0 and -2 or 2, c[2] == 0 and -2 or 2)
		new("Frame", { Name = "Corner", AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(L, 2), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 6 }, frame)
		new("Frame", { Name = "Corner", AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(2, L), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 6 }, frame)
	end
end

---------------------------------------------------------------- HUD button (under Inventory)
local hud = new("TextButton", { Name = "SettingsButton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, -23),
	Size = UDim2.fromOffset(46, 46), BackgroundColor3 = WHITE, BorderSizePixel = 0, Text = "", AutoButtonColor = true }, gui)
new("UIScale", { Scale = 0.8 }, hud) -- a bit smaller on screen (icon and label shrink with it)
new("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hud)
corners(hud, INK, 8)
-- gear icon: eight teeth around a ring with a hole
local gear = new("Frame", { Name = "GearIcon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 17), Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1 }, hud)
for i = 0, 7 do
	local a = math.rad(i * 45)
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(a) * 9.5, 0.5, -math.cos(a) * 9.5), Size = UDim2.fromOffset(5, 6),
		Rotation = i * 45, BackgroundColor3 = INK, BorderSizePixel = 0 }, gear)
end
local ring = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = INK, BorderSizePixel = 0 }, gear)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
local hole = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, ring)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, hole)
new("TextLabel", { Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -13), BackgroundTransparency = 1, Text = "Settings", TextSize = 9, FontFace = BTN, TextColor3 = INK }, hud)

---------------------------------------------------------------- panel
local panel = new("Frame", { Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(380, 332),
	BackgroundColor3 = Color3.fromRGB(245, 245, 247), BackgroundTransparency = 0.04, BorderSizePixel = 0, Visible = false }, gui)
new("UIStroke", { Color = Color3.fromRGB(150, 152, 158), Transparency = 0.4 }, panel)
corners(panel, Color3.fromRGB(45, 45, 50), 14)
local uiscale = new("UIScale", {}, panel)
new("TextLabel", { Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 4), BackgroundTransparency = 1, Text = "Settings", FontFace = BTN, TextSize = 28, TextColor3 = INK }, panel)
local closeBtn = new("TextButton", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -46, 0, 6), BackgroundTransparency = 1, Text = "X", FontFace = BTN, TextSize = 28, TextColor3 = INK }, panel)

local row = new("Frame", { Size = UDim2.new(1, -32, 0, 70), Position = UDim2.fromOffset(16, 62), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, panel)
new("UIStroke", { Color = Color3.fromRGB(200, 202, 208) }, row)
corners(row, Color3.fromRGB(45, 45, 50), 10)
new("TextLabel", { Size = UDim2.new(1, -110, 0, 26), Position = UDim2.fromOffset(14, 10), BackgroundTransparency = 1, Text = "Night time", FontFace = BTN, TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = INK }, row)
new("TextLabel", { Size = UDim2.new(1, -110, 0, 20), Position = UDim2.fromOffset(14, 36), BackgroundTransparency = 1, Text = "Dark sky with shining stars", FontFace = TXT, TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(90, 94, 102) }, row)
local switch = new("TextButton", { Name = "NightSwitch", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(60, 30),
	BackgroundColor3 = Color3.fromRGB(215, 217, 222), BorderSizePixel = 0, Text = "", AutoButtonColor = false }, row)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, switch)
new("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, switch)
local knob = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, switch)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
new("UIStroke", { Color = INK, Thickness = 2 }, knob)

-- Music row (calm background music, MusicClient listens to the LocalPlayer "MusicOn" attribute)
local musicRow = new("Frame", { Size = UDim2.new(1, -32, 0, 70), Position = UDim2.fromOffset(16, 144), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, panel)
new("UIStroke", { Color = Color3.fromRGB(200, 202, 208) }, musicRow)
corners(musicRow, Color3.fromRGB(45, 45, 50), 10)
new("TextLabel", { Size = UDim2.new(1, -110, 0, 26), Position = UDim2.fromOffset(14, 10), BackgroundTransparency = 1, Text = "Music", FontFace = BTN, TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = INK }, musicRow)
new("TextLabel", { Size = UDim2.new(1, -110, 0, 20), Position = UDim2.fromOffset(14, 36), BackgroundTransparency = 1, Text = "Calm background music", FontFace = TXT, TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(90, 94, 102) }, musicRow)
local musicSwitch = new("TextButton", { Name = "MusicSwitch", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(60, 30),
	BackgroundColor3 = INK, BorderSizePixel = 0, Text = "", AutoButtonColor = false }, musicRow)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, musicSwitch)
new("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, musicSwitch)
local musicKnob = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -26, 0.5, 0), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, musicSwitch)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, musicKnob)
new("UIStroke", { Color = INK, Thickness = 2 }, musicKnob)

-- Reduced motion row (cutscenes use steady shots instead of long camera moves, and no screen shake)
local motionRow = new("Frame", { Size = UDim2.new(1, -32, 0, 70), Position = UDim2.fromOffset(16, 226), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, panel)
new("UIStroke", { Color = Color3.fromRGB(200, 202, 208) }, motionRow)
corners(motionRow, Color3.fromRGB(45, 45, 50), 10)
new("TextLabel", { Size = UDim2.new(1, -110, 0, 26), Position = UDim2.fromOffset(14, 10), BackgroundTransparency = 1, Text = "Reduced motion", FontFace = BTN, TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = INK }, motionRow)
new("TextLabel", { Size = UDim2.new(1, -110, 0, 20), Position = UDim2.fromOffset(14, 36), BackgroundTransparency = 1, Text = "Steadier cutscene cameras, no shake", FontFace = TXT, TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(90, 94, 102) }, motionRow)
local motionSwitch = new("TextButton", { Name = "MotionSwitch", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(60, 30),
	BackgroundColor3 = Color3.fromRGB(215, 217, 222), BorderSizePixel = 0, Text = "", AutoButtonColor = false }, motionRow)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, motionSwitch)
new("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, motionSwitch)
local motionKnob = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, motionSwitch)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, motionKnob)
new("UIStroke", { Color = INK, Thickness = 2 }, motionKnob)
local function showMotion()
	local on = player:GetAttribute("ReducedMotion") == true
	TweenService:Create(motionKnob, TweenInfo.new(0.15), { Position = on and UDim2.new(1, -26, 0.5, 0) or UDim2.new(0, 4, 0.5, 0) }):Play()
	TweenService:Create(motionSwitch, TweenInfo.new(0.15), { BackgroundColor3 = on and INK or Color3.fromRGB(215, 217, 222) }):Play()
end
motionSwitch.Activated:Connect(function() player:SetAttribute("ReducedMotion", player:GetAttribute("ReducedMotion") ~= true) end)
player:GetAttributeChangedSignal("ReducedMotion"):Connect(showMotion)
showMotion()

---------------------------------------------------------------- star field (follows the camera so it always sits on the sky)
local starRoot = new("Part", { Name = "NightStars", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1, Size = Vector3.one }, nil)
local stars = {}
local rng = Random.new(7)
local TINTS = { WHITE, WHITE, Color3.fromRGB(200, 220, 255), Color3.fromRGB(255, 240, 200) }
for i = 1, 260 do
	local yaw = rng:NextNumber(0, math.pi * 2)
	local pitch = math.asin(rng:NextNumber(0.08, 1)) -- even spread over the upper sky
	local dir = Vector3.new(math.cos(pitch) * math.cos(yaw), math.sin(pitch), math.cos(pitch) * math.sin(yaw))
	local att = new("Attachment", { Position = dir * 900 }, starRoot)
	local big = rng:NextNumber() < 0.12
	local px = big and 14 or rng:NextInteger(2, 4)
	local bb = new("BillboardGui", { Size = UDim2.fromOffset(px, px), LightInfluence = 0, AlwaysOnTop = false, Adornee = att, Enabled = false, ResetOnSpawn = false }, att)
	local tint = TINTS[rng:NextInteger(1, #TINTS)]
	local parts = {}
	if big then
		-- bright star with a four-point glint
		local core = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = tint, BorderSizePixel = 0 }, bb)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, core)
		table.insert(parts, core)
		table.insert(parts, new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = tint, BorderSizePixel = 0 }, bb))
		table.insert(parts, new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = tint, BorderSizePixel = 0 }, bb))
	else
		local dot = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = tint, BorderSizePixel = 0 }, bb)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		table.insert(parts, dot)
	end
	table.insert(stars, { bb = bb, parts = parts, speed = rng:NextNumber(1.2, 3.5), phase = rng:NextNumber(0, math.pi * 2), base = big and 0 or rng:NextNumber(0, 0.35) })
end
starRoot.Parent = workspace

local starConn
local function showStars(on)
	for _, s in ipairs(stars) do s.bb.Enabled = on end
	if on and not starConn then
		local frame = 0
		starConn = RunService.RenderStepped:Connect(function()
			starRoot.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position)
			frame += 1
			if frame % 2 == 0 then
				local t = os.clock()
				for _, s in ipairs(stars) do
					local tr = math.clamp(s.base + 0.45 * (0.5 + 0.5 * math.sin(t * s.speed + s.phase)), 0, 0.85)
					for _, p in ipairs(s.parts) do p.BackgroundTransparency = tr end
				end
			end
		end)
	elseif not on and starConn then
		starConn:Disconnect(); starConn = nil
	end
end

---------------------------------------------------------------- lighting
local atm = Lighting:FindFirstChildOfClass("Atmosphere")
local sky = Lighting:FindFirstChildOfClass("Sky")
local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
local DAY = {
	light = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, ExposureCompensation = Lighting.ExposureCompensation },
	atm = atm and { Density = atm.Density, Haze = atm.Haze, Glare = atm.Glare, Color = atm.Color, Decay = atm.Decay },
	stars = sky and sky.StarCount,
}
local NIGHT = {
	light = { ClockTime = 0, Brightness = 1.2, Ambient = Color3.fromRGB(70, 76, 110), OutdoorAmbient = Color3.fromRGB(95, 105, 150), ExposureCompensation = 0.25 },
	atm = { Density = 0.25, Haze = 0, Glare = 0, Color = Color3.fromRGB(45, 55, 95), Decay = Color3.fromRGB(30, 40, 80) },
	stars = 5000,
}

local night = false
local function onMoon() return workspace.Gravity < 100 end -- the Moon trip lowers gravity and runs its own night sky

local function applyLighting(set, time)
	local info = TweenInfo.new(time, Enum.EasingStyle.Sine)
	for k, v in pairs(set.light) do
		if time > 0 and k ~= "ClockTime" then TweenService:Create(Lighting, info, { [k] = v }):Play() else Lighting[k] = v end
	end
	if atm and set.atm then
		for k, v in pairs(set.atm) do
			if time > 0 then TweenService:Create(atm, info, { [k] = v }):Play() else atm[k] = v end
		end
	end
	if sky and set.stars then sky.StarCount = set.stars end
	if rays then rays.Enabled = set ~= NIGHT end
end

local function setNight(on, time)
	night = on
	player:SetAttribute("NightTime", on)
	TweenService:Create(knob, TweenInfo.new(0.15), { Position = on and UDim2.new(1, -26, 0.5, 0) or UDim2.new(0, 4, 0.5, 0) }):Play()
	TweenService:Create(switch, TweenInfo.new(0.15), { BackgroundColor3 = on and INK or Color3.fromRGB(215, 217, 222) }):Play()
	if not onMoon() then applyLighting(on and NIGHT or DAY, time or 1) end
	showStars(on or player:GetAttribute("OnMoon") == true)
end

-- on the Moon the stars are always out (and go back to the Night time setting when you return)
player:GetAttributeChangedSignal("OnMoon"):Connect(function()
	showStars(night or player:GetAttribute("OnMoon") == true)
end)

-- a rare-height cutscene sets its own lighting (and puts it back after), so leave it alone meanwhile
local function inCutscene()
	local rollUI = player.PlayerGui:FindFirstChild("HeightRollUI")
	local cut = rollUI and rollUI:FindFirstChild("Cutscene")
	return cut ~= nil and cut.Visible
end

-- the Moon trip restores lobby daylight when you come back; put the night back if it is on
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
	if night and not onMoon() and not inCutscene() and Lighting.ClockTime > 1 then
		task.defer(function() if night and not onMoon() and not inCutscene() then applyLighting(NIGHT, 0) end end)
	end
end)

---------------------------------------------------------------- open / close
local function open()
	panel.Visible = true
	local v = workspace.CurrentCamera.ViewportSize
	local target = math.clamp(math.min(v.X / 700, v.Y / 420), 0.6, 1)
	uiscale.Scale = target * 0.85
	TweenService:Create(uiscale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = target }):Play()
end
hud.Activated:Connect(function() if panel.Visible then panel.Visible = false else open() end end)
closeBtn.Activated:Connect(function() panel.Visible = false end)
switch.Activated:Connect(function() setNight(not night) end)
local function showMusic()
	local on = player:GetAttribute("MusicOn") ~= false
	TweenService:Create(musicKnob, TweenInfo.new(0.15), { Position = on and UDim2.new(1, -26, 0.5, 0) or UDim2.new(0, 4, 0.5, 0) }):Play()
	TweenService:Create(musicSwitch, TweenInfo.new(0.15), { BackgroundColor3 = on and INK or Color3.fromRGB(215, 217, 222) }):Play()
end
musicSwitch.Activated:Connect(function() player:SetAttribute("MusicOn", player:GetAttribute("MusicOn") == false) end)
player:GetAttributeChangedSignal("MusicOn"):Connect(showMusic)
showMusic()

-- hide the button during cutscenes / the intro, like the Inventory button
local rollUI = player:WaitForChild("PlayerGui"):WaitForChild("HeightRollUI")
local cut = rollUI:WaitForChild("Cutscene")
local function updateHud()
	hud.Visible = rollUI.Enabled and not cut.Visible
	if not hud.Visible then panel.Visible = false end
end
rollUI:GetPropertyChangedSignal("Enabled"):Connect(updateHud)
cut:GetPropertyChangedSignal("Visible"):Connect(updateHud)
updateHud()
