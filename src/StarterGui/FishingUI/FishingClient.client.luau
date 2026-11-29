-- The Fishing window (talk to Qan at the island edge by the waterfall). Looks like the reference: a dark see-through
-- panel with a thin white border and corner brackets, "Fishing", a location line and a blue [Fish] button.
-- Fish -> you hold a rod (FishingServer gives it), the line is cast off the edge, and after a while
-- a fish bites: the bobber dips, a "!" pops up and the button turns into REEL! - press it in time to catch an item
-- (shown in a pop-up with a spinning 3D preview; it goes to Inventory > Items).
-- Also here: talking to Qan (his dialogue + fishing quest), the Fish button at any edge of the island, Qan's
-- bobbing "?", the potion / quest timers (top of the screen) and small notices (ItemNotice).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local gui = script.Parent
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Items = require(folder:WaitForChild("Items"))
local FishCast, FishReel, FishStop, OpenFishing, ItemNotice = folder:WaitForChild("FishCast"), folder:WaitForChild("FishReel"), folder:WaitForChild("FishStop"), folder:WaitForChild("OpenFishing"), folder:WaitForChild("ItemNotice")
local models = ReplicatedStorage:WaitForChild("FishingModels")

local LOCATION = "Sky Island - Waterfall"
local SAR = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local WHITE = Color3.new(1, 1, 1)
local BLUE = Color3.fromRGB(110, 140, 255)
local DIM = Color3.fromRGB(170, 176, 190)
local YELLOW = Color3.fromRGB(255, 220, 60)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function brackets(f, color, L, out)
	out = out or 3
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ap = Vector2.new(c[1], c[2])
		local off = Vector2.new(c[1] == 0 and -out or out, c[2] == 0 and -out or out)
		new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(L, 2), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 6 }, f)
		new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(2, L), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 6 }, f)
	end
end

---------------------------------------------------------------- the window
local panel = new("Frame", { Name = "Panel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.fromOffset(520, 196),
	BackgroundColor3 = Color3.fromRGB(8, 12, 14), BackgroundTransparency = 0.3, BorderSizePixel = 0, Visible = false }, gui)
local scale = new("UIScale", {}, panel)
new("UIStroke", { Color = WHITE, Transparency = 0.45, Thickness = 1 }, panel)
brackets(panel, WHITE, 16)
new("TextLabel", { Name = "Title", Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, Text = "Fishing",
	FontFace = SAR, TextSize = 32, TextColor3 = WHITE }, panel)
new("Frame", { Name = "Line", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 48), Size = UDim2.new(1, -56, 0, 1), BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.55, BorderSizePixel = 0 }, panel)
new("TextLabel", { Name = "Location", Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1,
	Text = "Location \u{00B7} " .. LOCATION, FontFace = SAR, TextSize = 24, TextColor3 = WHITE }, panel)
local status = new("TextLabel", { Name = "Status", Position = UDim2.fromOffset(0, 88), Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
	Text = "Cast your line off the edge!", FontFace = SAR, TextSize = 16, TextColor3 = DIM }, panel)
-- the Fish button (dark navy, blue border and brackets, light-blue text)
local fishBtn = new("TextButton", { Name = "Fish", Position = UDim2.new(0, 34, 1, -62), Size = UDim2.fromOffset(190, 36), BackgroundColor3 = Color3.fromRGB(16, 22, 50),
	BackgroundTransparency = 0.15, BorderSizePixel = 0, Text = "Fish", FontFace = SAR, TextSize = 18, TextColor3 = BLUE, AutoButtonColor = true }, panel)
local fishStroke = new("UIStroke", { Color = BLUE, Transparency = 0.25, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, fishBtn)
brackets(fishBtn, BLUE, 8, 2)
local closeBtn = new("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1,
	Text = "X", FontFace = SAR, TextSize = 18, TextColor3 = DIM }, panel)
---------------------------------------------------------------- catch pop-up (above the window)
local popup = new("Frame", { Name = "Catch", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -14), Size = UDim2.fromOffset(300, 176),
	BackgroundColor3 = Color3.fromRGB(8, 12, 14), BackgroundTransparency = 0.25, BorderSizePixel = 0, Visible = false }, panel)
new("UIStroke", { Color = WHITE, Transparency = 0.45 }, popup)
brackets(popup, WHITE, 12)
local popVP = new("ViewportFrame", { Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 110), BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 170, 180),
	LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, -0.6) }, popup)
local popCam = new("Camera", { FieldOfView = 30 }, popVP)
popVP.CurrentCamera = popCam
local popName = new("TextLabel", { Position = UDim2.fromOffset(0, 116), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, Text = "", FontFace = SAR, TextSize = 24, TextColor3 = WHITE }, popup)
new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Thickness = 1.5 }, popName)
local popRarity = new("TextLabel", { Position = UDim2.fromOffset(0, 144), Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Text = "", FontFace = SAR, TextSize = 16, TextColor3 = DIM }, popup)
local popModel, popToken = nil, 0
RunService.RenderStepped:Connect(function(dt)
	if popModel and popup.Visible then popModel:PivotTo(popModel:GetPivot() * CFrame.Angles(0, dt * 1.4, 0)) end
end)
local function showCatch(it)
	popToken += 1
	local my = popToken
	if popModel then popModel:Destroy(); popModel = nil end
	local tmpl = models:FindFirstChild(it.Name)
	if tmpl then
		local m = tmpl:Clone()
		m:PivotTo(CFrame.new())
		m.Parent = popVP
		local cf, size = m:GetBoundingBox()
		popCam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, size.Magnitude * 0.25, -size.Magnitude * 1.7), cf.Position)
		popModel = m
	end
	popName.Text = it.Name; popName.TextColor3 = it.Color
	popRarity.Text = it.Rarity:upper() .. "  \u{00B7}  added to Inventory > Items"
	popRarity.TextColor3 = Items.RarityColor[it.Rarity] or DIM
	popup.Visible = true
	local s = popup:FindFirstChildOfClass("UIScale") or new("UIScale", {}, popup)
	s.Scale = 0.6
	TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(3.2, function() if my == popToken then popup.Visible = false end end)
end

---------------------------------------------------------------- fishing: line, bobber, bite
local qan = workspace:WaitForChild("Lobby"):WaitForChild("Qan", 30)
local FishingEdge = require(folder:WaitForChild("FishingEdge"))
local QuestAction = folder:WaitForChild("QuestAction")
local UserInputService = game:GetService("UserInputService")

-- where are you: next to Qan? next to an edge (and which way is the drop)?
local function charInfo()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return nil end
	local ok, ext = pcall(function() return char:GetExtentsSize() end)
	local half = ok and math.max(ext.X, ext.Z) / 2 or 2
	return char, hrp, hrp.Position - Vector3.new(0, hrp.Size.Y / 2 + hum.HipHeight, 0), half
end
local function nearQan(range)
	local _, hrp, _, half = charInfo()
	if not hrp or not qan then return false end
	return Vector3.new(hrp.Position.X - qan.Torso.Position.X, 0, hrp.Position.Z - qan.Torso.Position.Z).Magnitude <= range + (half or 0)
end
-- right next to Qan, ignoring your size (the Fish button stays away from him; a giant's size made "next to Qan" huge)
local function besideQan(range)
	local _, hrp = charInfo()
	if not hrp or not qan then return false end
	return Vector3.new(hrp.Position.X - qan.Torso.Position.X, 0, hrp.Position.Z - qan.Torso.Position.Z).Magnitude <= range
end
local function edgeDir(extra)
	local char, _, feet, half = charInfo()
	if not char then return nil end
	return FishingEdge.find(feet, extra or 0, { char }) -- (2 steps from your feet, whatever your height)
end
local castState = "idle" -- idle / casting / waiting / bite / reeling
local castToken = 0
local bobber, line, bobberAtt, excl

local function clearLine()
	if bobber then bobber:Destroy(); bobber = nil end
	if line then line:Destroy(); line = nil end
	if excl then excl:Destroy(); excl = nil end
end

local function rodTip()
	local char = player.Character
	local tool = char and char:FindFirstChild("Fishing Rod")
	return tool and tool:FindFirstChild("Tip", true)
end

-- your fishing motion: the rod swings in your hand (the hand's RightGrip weld is turned on top of the normal
-- tool-holding pose). Cast: rod back over the shoulder, then whipped forward; waiting: a slow sway; bite: quick jerks;
-- reel: a pull back. (Works the same on R6, R15 and the newer avatar joints.)
local ROD_SIGN = -1 -- with this sign, positive angles lift the rod up and back
local armMode, armT = "off", 0
local grip, baseC1
local function getGrip()
	local char = player.Character
	local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))
	local g = hand and hand:FindFirstChild("RightGrip")
	if g ~= grip then grip = g; baseC1 = g and g.C1 end
	return g
end
local function setArm(mode)
	if mode == "off" and grip and grip.Parent and baseC1 then grip.C1 = baseC1 end
	armMode, armT = mode, os.clock()
end
RunService.RenderStepped:Connect(function()
	if armMode == "off" then return end
	local g = getGrip()
	if not g or not baseC1 then return end
	local t = os.clock() - armT
	local a = 0
	if armMode == "cast" then
		if t < 0.28 then a = 85 * (t / 0.28)
		elseif t < 0.46 then a = 85 - 115 * ((t - 0.28) / 0.18)
		else a = -30 + 30 * math.min(1, (t - 0.46) / 0.35) end
	elseif armMode == "wait" then a = math.sin(os.clock() * 1.6) * 3
	elseif armMode == "bite" then a = -8 + math.sin(os.clock() * 30) * 6
	elseif armMode == "reel" then a = (t < 0.2) and 50 * (t / 0.2) or 50 * math.max(0, 1 - (t - 0.2) / 0.4)
	end
	g.C1 = baseC1 * CFrame.Angles(math.rad(a * ROD_SIGN), 0, 0)
end)

local function setButton(text, color)
	fishBtn.Text = text; fishBtn.TextColor3 = color; fishStroke.Color = color
	for _, b in ipairs(fishBtn:GetChildren()) do if b:IsA("Frame") then b.BackgroundColor3 = color end end
end

local function resetButton()
	castState = "idle"
	setButton("Fish", BLUE)
	fishBtn.Size = UDim2.fromOffset(190, 36)
	task.delay(0.6, function() if castState == "idle" then setArm("off") end end)
end

-- face out over the edge (the way Qan faces)
local function faceEdge()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local look = edgeDir()
	if not look and qan then look = qan.Torso.CFrame.LookVector end
	if not look then return end
	look = Vector3.new(look.X, 0, look.Z).Unit
	hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + look)
end
local showNotice -- (set further down, where the notice label is made)

-- before casting: find where the hook can land (the lagoon's water, or the drop into the abyss off an edge),
-- walk a little closer if it's out of reach, and turn to face it. Returns the landing point, "water" / "void",
-- and the direction to cast in.
local function prepareCast()
	local char, hrp, feet = charInfo()
	if not char then return nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local sc = 1
	pcall(function() sc = char:GetScale() end)
	local dir = edgeDir()
	if not dir and qan then dir = qan.Torso.CFrame.LookVector end
	if not dir then return nil end
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances = { char }
	local landing, kind, dist
	for d = 1, 30 do
		local p = feet + dir * d * sc * 0.75
		local surface = FishingEdge.waterSurface(p, { char })
		if surface then landing, kind, dist = Vector3.new(p.X, surface, p.Z), "water", d * sc * 0.75; break end
		if not workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -4 - FishingEdge.DROP, 0), params) then
			landing, kind, dist = p, "void", d * sc * 0.75; break
		end
	end
	if not landing then return nil end
	-- out of reach? walk up to it (stopping a few steps short of the water / the drop)
	local reach = 6 * sc
	if dist > reach and hum then
		local stopAt = feet + dir * (dist - 3.5 * sc)
		hum:MoveTo(Vector3.new(stopAt.X, hrp.Position.Y, stopAt.Z))
		local t0 = os.clock()
		while os.clock() - t0 < 3 do
			local flat = Vector3.new(hrp.Position.X - stopAt.X, 0, hrp.Position.Z - stopAt.Z).Magnitude
			if flat < 1.2 * sc then break end
			task.wait(0.05)
		end
		hum:MoveTo(hrp.Position) -- stop there
	end
	-- face it
	hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + dir)
	return landing, kind, dir
end

local function cast()
	if castState ~= "idle" then return end
	if player:GetAttribute("Rolling") then -- (no fishing mid-roll)
		if showNotice then showNotice(player:GetAttribute("AutoRolling") and "Turn off Auto roll to fish!" or "Wait for your roll to finish!", Color3.fromRGB(255, 215, 90)) end
		return
	end
	castState = "casting"
	castToken += 1
	local my = castToken
	popup.Visible = false
	setButton("Casting...", DIM)
	local landing, landKind, castDir = prepareCast()
	if not landing then faceEdge() end
	local ok, okCast, waitTime, react = pcall(function() return FishCast:InvokeServer() end)
	if not ok or not okCast then
		status.Text = (ok and waitTime) or "Couldn't cast."
		resetButton()
		return
	end
	-- wait for the rod to arrive in your hand
	local t0 = os.clock()
	local tip = rodTip()
	while not tip and os.clock() - t0 < 2 do task.wait(0.05); tip = rodTip() end
	if my ~= castToken then return end
	clearLine()
	getGrip()
	setArm("cast")
	task.wait(0.4) -- the bobber leaves as the rod whips forward
	if my ~= castToken then return end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local look = hrp and hrp.CFrame.LookVector or Vector3.new(0, 0, 1)
	look = Vector3.new(look.X, 0, look.Z).Unit
	local from = tip and tip.WorldPosition or (hrp and hrp.Position or Vector3.zero)
	local sc = 1 -- your size (tall heights cast further, with a bigger bobber)
	pcall(function() sc = player.Character:GetScale() end)
	local target = from + look * 9 * sc + Vector3.new(0, -8 * sc, 0) -- off the edge
	if landKind == "water" then
		-- into the lagoon, a little past the shore, floating on the surface
		local p = landing + castDir * 2 * sc
		local surface = FishingEdge.waterSurface(p, { player.Character })
		target = surface and Vector3.new(p.X, surface + 0.1 * sc, p.Z) or Vector3.new(landing.X, landing.Y + 0.1 * sc, landing.Z)
	elseif landKind == "void" then
		-- over the edge and down into the abyss
		local p = landing + castDir * 3 * sc
		target = Vector3.new(p.X, from.Y - 9 * sc, p.Z)
	else
		-- (no spot found ahead: try water straight in front)
		for d = 3, 16, 1 do
			local p = Vector3.new(from.X, hrp and hrp.Position.Y or from.Y, from.Z) + look * d * sc
			local surface = FishingEdge.waterSurface(p, { player.Character })
			if surface then target = Vector3.new(p.X, surface + 0.1 * sc, p.Z); break end
		end
	end
	bobber = new("Part", { Name = "MyBobber", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.45 * sc, Color = Color3.fromRGB(230, 40, 45), Material = Enum.Material.SmoothPlastic,
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = CFrame.new(from) }, workspace)
	new("Part", { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.3 * sc, Color = WHITE, Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false, CanQuery = false,
		CanTouch = false, CFrame = CFrame.new(from + Vector3.new(0, 0.22 * sc, 0)), Name = "Top" }, bobber)
	bobberAtt = new("Attachment", { Position = Vector3.new(0, 0.3 * sc, 0) }, bobber)
	if tip then
		line = new("Beam", { Attachment0 = tip, Attachment1 = bobberAtt, Width0 = 0.04 * sc, Width1 = 0.04 * sc, FaceCamera = true, Segments = 12, CurveSize0 = 1.2 * sc,
			Color = ColorSequence.new(Color3.fromRGB(240, 240, 240)), LightInfluence = 0 }, tip.Parent)
	end
	local topOff = Vector3.new(0, 0.22 * sc, 0)
	-- the cast: an arc out over the edge
	local dur = 0.6
	local s = os.clock()
	while os.clock() - s < dur do
		if my ~= castToken then return end
		local a = (os.clock() - s) / dur
		local p = from:Lerp(target, a) + Vector3.new(0, math.sin(a * math.pi) * 4 * sc, 0)
		bobber.CFrame = CFrame.new(p); bobber.Top.CFrame = CFrame.new(p + topOff)
		RunService.RenderStepped:Wait()
	end
	castState = "waiting"
	setArm("wait")
	status.Text = "Waiting for a bite..."
	setButton("Waiting...", DIM)
	-- bob gently until the bite
	local biteAt = os.clock() + (waitTime - 0.6)
	while os.clock() < biteAt do
		if my ~= castToken or not bobber then return end
		local y = math.sin(os.clock() * 3) * 0.12 * sc
		bobber.CFrame = CFrame.new(target + Vector3.new(0, y, 0)); bobber.Top.CFrame = CFrame.new(target + Vector3.new(0, y, 0) + topOff)
		RunService.RenderStepped:Wait()
	end
	-- a bite!
	castState = "bite"
	setArm("bite")
	status.Text = "Something's biting! Reel it in!"
	setButton("REEL!", YELLOW)
	excl = new("BillboardGui", { Size = UDim2.fromOffset(40, 50), StudsOffset = Vector3.new(0, 1.6 * sc, 0), AlwaysOnTop = true, LightInfluence = 0, Adornee = bobber }, bobber)
	local el = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "!", TextScaled = true, FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"),
		TextColor3 = YELLOW }, excl)
	new("UIStroke", { Thickness = 3, Color = Color3.fromRGB(40, 25, 0) }, el)
	local endAt = os.clock() + (react or 1.6)
	while os.clock() < endAt and castState == "bite" do
		if my ~= castToken or not bobber then return end
		local dip = ((math.floor(os.clock() * 8) % 2 == 0) and -0.45 or -0.1) * sc
		bobber.CFrame = CFrame.new(target + Vector3.new(0, dip, 0)); bobber.Top.CFrame = CFrame.new(target + Vector3.new(0, dip, 0) + topOff)
		fishBtn.Size = UDim2.fromOffset(190 + math.sin(os.clock() * 18) * 6, 36)
		RunService.RenderStepped:Wait()
	end
	if castState == "bite" and my == castToken then
		-- too slow (nothing is sent: the server's catch window has passed too)
		castState = "reeling"
		status.Text = "Too slow! It got away..."
		clearLine()
		resetButton()
	end
end

local function reel()
	if castState == "waiting" then
		-- reeled in before a bite: it's too early
		castState = "reeling"
		castToken += 1
		pcall(function() FishReel:InvokeServer() end)
		status.Text = "Too early! Wait for the \"!\""
		clearLine(); resetButton()
		return
	end
	if castState ~= "bite" then return end
	castState = "reeling"
	castToken += 1
	setArm("reel")
	setButton("Reeling...", DIM)
	local ok, caught, name = pcall(function() return FishReel:InvokeServer() end)
	-- reel the bobber back to the rod
	local tip = rodTip()
	if bobber and tip then
		local from = bobber.Position
		local s = os.clock()
		while os.clock() - s < 0.35 and bobber do
			local p = from:Lerp(tip.WorldPosition, (os.clock() - s) / 0.35)
			bobber.CFrame = CFrame.new(p); bobber.Top.CFrame = CFrame.new(p + Vector3.new(0, bobber.Size.Y * 0.5, 0))
			RunService.RenderStepped:Wait()
		end
	end
	clearLine()
	if ok and caught then
		local it = Items.ByName[name]
		status.Text = "You caught a " .. name .. "!"
		if it then showCatch(it) end
	else
		status.Text = (ok and name) or "It got away..."
	end
	resetButton()
end

fishBtn.Activated:Connect(function()
	if castState == "idle" then task.spawn(cast) else reel() end
end)
---------------------------------------------------------------- open / close
local hudWas
local function hideHud(on)
	local rollUI = player.PlayerGui:FindFirstChild("HeightRollUI")
	if not rollUI then return end
	if on then
		if hudWas == nil then hudWas = rollUI.Enabled end
		rollUI.Enabled = false
	elseif hudWas ~= nil then
		rollUI.Enabled = hudWas; hudWas = nil
	end
end

-- Roblox's tool bar would show the rod as a slot over the window: hidden while fishing
local StarterGui = game:GetService("StarterGui")
local function toolbar(on) pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, on) end) end

local function close()
	if not panel.Visible then return end
	panel.Visible = false
	player:SetAttribute("FishingOpen", nil)
	toolbar(true)
	setArm("off")
	castToken += 1
	castState = "idle"
	clearLine()
	resetButton()
	FishStop:FireServer()
	hideHud(false)
end

local opening = false
local function open()
	if panel.Visible or opening then return end
	-- going fishing stops rolling: auto roll is switched off, and a roll still playing is allowed to finish first
	if player:GetAttribute("AutoRolling") then
		player:SetAttribute("StopAutoRoll", (player:GetAttribute("StopAutoRoll") or 0) + 1)
		if showNotice then showNotice("Auto roll stopped - time to fish!", Color3.fromRGB(255, 215, 90)) end
	end
	if player:GetAttribute("Rolling") then
		opening = true
		local t0 = os.clock()
		while player:GetAttribute("Rolling") and os.clock() - t0 < 12 do task.wait(0.1) end
		opening = false
		if player:GetAttribute("Rolling") or panel.Visible then return end
	end
	player:SetAttribute("FishingOpen", true) -- (RollClient reads it: no rolling while fishing)
	local v = workspace.CurrentCamera.ViewportSize
	local target = math.clamp(math.min(v.X / 760, v.Y / 520), 0.55, 1) * 0.7 -- (a smaller window)
	status.Text = "Cast your line off the edge!"
	local _, kind = edgeDir()
	local spot = "Sky Island - Edge"
	if nearQan(20) then spot = LOCATION
	elseif kind == "water" then
		local _, hrp = charInfo()
		spot = (hrp and (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(85, 0, 95)).Magnitude < 50) and "Sky Island - Lagoon" or "Sky Island - River"
	end
	panel.Location.Text = "Location \u{00B7} " .. spot
	if kind == "water" then status.Text = "Cast your line into the water!" end
	popup.Visible = false
	resetButton()
	panel.Visible = true
	toolbar(false)
	hideHud(true)
	scale.Scale = target * 0.85
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = target }):Play()
end

closeBtn.Activated:Connect(close)
-- walking away (from Qan and from the edge) closes it
task.spawn(function()
	while true do
		task.wait(0.5)
		if panel.Visible and castState == "idle" and not nearQan(34) and not edgeDir(3) then close() end
	end
end)

---------------------------------------------------------------- talking to Qan (his dialogue + the fishing quest)
local SAYS = {
	Greeting = "Ahoy! The fish bite best right off the edge of the island.",
	Offer = "Want some work? Catch me 10 things - fish, boots, anything - and I'll pay you 100 coins.",
	Accepted = "Deal! Cast off any edge of the island. Come back when you've got 10.",
	NotNow = "No worries. The offer stands.",
	Progress = "You've caught %d of %d so far. Keep reeling them in!",
	Done = "Now that's a haul! Here's your 100 coins. Come back any time for more work.",
	CharDelay = 0.025,
}
local GREEN, RED, GOLD = Color3.fromRGB(80, 255, 120), Color3.fromRGB(255, 70, 80), Color3.fromHex("FFDC68")
local talk = new("Frame", { Name = "QanDialogue", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(820, 270),
	BackgroundTransparency = 1, Visible = false }, gui)
local talkScale = new("UIScale", {}, talk)
local talkBox = new("Frame", { Name = "Box", Size = UDim2.new(1, 0, 0, 200), BackgroundColor3 = Color3.fromRGB(8, 12, 14), BackgroundTransparency = 0.3, BorderSizePixel = 0 }, talk)
new("UIStroke", { Color = WHITE, Transparency = 0.45 }, talkBox)
brackets(talkBox, WHITE, 14)
local portrait = new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(176, 176), BackgroundColor3 = Color3.fromRGB(26, 28, 36), BackgroundTransparency = 0.15, BorderSizePixel = 0 }, talkBox)
new("UIStroke", { Color = WHITE, Transparency = 0.45 }, portrait)
brackets(portrait, WHITE, 9)
local pvp = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(165, 165, 170), LightColor = WHITE,
	LightDirection = Vector3.new(-0.4, -1, -0.8) }, portrait)
local pcam = new("Camera", { FieldOfView = 30 }, pvp)
pvp.CurrentCamera = pcam
new("TextLabel", { Position = UDim2.fromOffset(204, 12), Size = UDim2.new(1, -220, 0, 34), BackgroundTransparency = 1, Text = "Qan", FontFace = SAR, TextSize = 36,
	TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left }, talkBox)
new("Frame", { Position = UDim2.fromOffset(204, 50), Size = UDim2.new(1, -230, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.55, BorderSizePixel = 0 }, talkBox)
local talkLine = new("TextLabel", { Position = UDim2.fromOffset(204, 62), Size = UDim2.new(1, -222, 0, 96), BackgroundTransparency = 1, Text = "", FontFace = SAR, TextSize = 27,
	TextColor3 = WHITE, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, talkBox)
local skipLabel = new("TextLabel", { Position = UDim2.fromOffset(204, 168), Size = UDim2.fromOffset(220, 18), BackgroundTransparency = 1, Text = "Click to skip.", FontFace = SAR,
	TextSize = 15, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left }, talkBox)
local skipBtn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, talkBox)
local choiceRow = new("Frame", { Name = "Choices", Position = UDim2.fromOffset(0, 214), Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1 }, talk)

local typing
local function speak(str)
	local my = { skip = false }
	typing = my
	talkLine.Text = ""
	skipLabel.Visible = true
	task.spawn(function()
		for i = 1, #str do
			if typing ~= my or my.skip then break end
			talkLine.Text = string.sub(str, 1, i)
			task.wait(SAYS.CharDelay)
		end
		if typing == my then talkLine.Text = str; typing = nil; skipLabel.Visible = false end
	end)
end
skipBtn.Activated:Connect(function() if typing then typing.skip = true end end)

-- the buttons under the box: list of { label, color, fn }
local function choices(list)
	for _, c in ipairs(choiceRow:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
	local n = #list
	for i, ch in ipairs(list) do
		local w = (n == 1) and 1 or 0.3
		local x = (n == 1) and 0 or ((i - 1) * 0.35)
		if n == 2 then w = 0.48; x = (i - 1) * 0.52 end
		local b = new("TextButton", { Name = "Choice" .. i, Position = UDim2.new(x, 0, 0, 0), Size = UDim2.new(w, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(14, 16, 20),
			BackgroundTransparency = 0.25, BorderSizePixel = 0, Text = ch[1], FontFace = SAR, TextSize = 34, TextColor3 = ch[2], AutoButtonColor = true }, choiceRow)
		new("UIStroke", { Color = ch[2], Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		brackets(b, WHITE, 8, 2)
		b.Activated:Connect(function()
			if typing then typing.skip = true; return end -- the first click finishes the line
			ch[3]()
		end)
	end
end

local talkMain -- (below)
local function more(fn) choices({ { "...", WHITE, fn or talkMain } }) end

-- Qan's quests come one after another (HeightRNG.QanQuests); QuestStep says which one is yours
local QanQuests = require(folder:WaitForChild("QanQuests"))
local function myQanQuest() return QanQuests[player:GetAttribute("QuestStep") or 1] or QanQuests[1] end
local function questStep()
	local p, goal = player:GetAttribute("QuestProgress"), player:GetAttribute("QuestGoal") or 10
	local q = myQanQuest()
	if p == nil then
		speak(q.Offer)
		choices({
			{ "[ Accept ]", GREEN, function()
				local ok, okAccept, msg = pcall(function() return QuestAction:InvokeServer("accept") end)
				speak((ok and okAccept) and q.Accepted or tostring(msg))
				more()
			end },
			{ "[ Not now ]", RED, function() speak(SAYS.NotNow); more() end },
		})
	elseif p < goal then
		local what = q.Match and table.concat(q.Match, " or ") or "catches"
		speak(string.format("%s: %d of %d %s so far. Keep reeling them in!", q.Name, p, goal, what))
		more()
	else
		local ok, okClaim, msg = pcall(function() return QuestAction:InvokeServer("claim") end)
		speak((ok and okClaim) and q.Done or tostring(msg))
		more()
	end
end

local function endTalk()
	typing = nil
	talk.Visible = false
	if not panel.Visible then hideHud(false) end
end

talkMain = function()
	speak(SAYS.Greeting)
	local p, goal = player:GetAttribute("QuestProgress"), player:GetAttribute("QuestGoal") or 10
	local questLabel, questColor = "Any work?", WHITE
	if p ~= nil then
		if p < goal then questLabel = string.format("Quest %d/%d", p, goal) else questLabel, questColor = "Claim reward!", GOLD end
	end
	choices({
		{ "[ Fish ]", GREEN, function() endTalk(); open() end },
		{ questLabel, questColor, questStep },
		{ "[ Leave ]", RED, endTalk },
	})
end

-- portrait: a copy of Qan, head and shoulders
local function buildPortrait()
	for _, c in ipairs(pvp:GetChildren()) do if c:IsA("Model") then c:Destroy() end end
	if not qan then return end
	local was = qan.Archivable; qan.Archivable = true
	local ok, c = pcall(function() return qan:Clone() end)
	qan.Archivable = was
	if not ok or not c then return end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("Beam") then d:Destroy() end
	end
	c.Parent = pvp
	local head = c:FindFirstChild("Head")
	if head then
		local f = head.CFrame
		pcam.CFrame = CFrame.lookAt(f.Position + f.LookVector * 9 + Vector3.new(0, 0.4, 0), f.Position - Vector3.new(0, 0.7, 0))
	end
end

local function startTalk()
	if talk.Visible or panel.Visible then return end
	local v = workspace.CurrentCamera.ViewportSize
	talkScale.Scale = math.clamp(math.min(v.X / 1150, v.Y / 680), 0.45, 1)
	buildPortrait()
	hideHud(true)
	talk.Visible = true
	talkMain()
end
-- walking away ends the chat
task.spawn(function()
	while true do
		task.wait(0.5)
		if talk.Visible and not nearQan(20) then endTalk() end
	end
end)
player.CharacterRemoving:Connect(function() if talk.Visible then endTalk() end end)

OpenFishing.OnClientEvent:Connect(function(kind)
	if kind == "talk" then startTalk() else open() end
end)

---------------------------------------------------------------- the Fish button at any edge of the island
-- (looks like Roblox's own "E" prompt; press E or click it)
-- Back on (on request): near any water or the island's edge a Fish button shows up, at any height. false = Qan only.
local EDGE_FISHING = true
local edgeBtn = new("TextButton", { Name = "EdgeFish", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -122), Size = UDim2.fromOffset(150, 44),
	BackgroundColor3 = Color3.fromRGB(20, 22, 28), BackgroundTransparency = 0.25, BorderSizePixel = 0, Text = "", AutoButtonColor = true, Visible = false }, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, edgeBtn)
local keyBox = new("TextLabel", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.05, Text = "E", FontFace = SAR, TextSize = 18, TextColor3 = Color3.fromRGB(20, 22, 28) }, edgeBtn)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, keyBox)
local edgeKind = new("TextLabel", { Position = UDim2.fromOffset(46, 4), Size = UDim2.new(1, -52, 0, 16), BackgroundTransparency = 1, Text = "Edge", FontFace = SAR, TextSize = 13,
	TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left }, edgeBtn)
new("TextLabel", { Position = UDim2.fromOffset(46, 18), Size = UDim2.new(1, -52, 0, 22), BackgroundTransparency = 1, Text = "Fish", FontFace = SAR, TextSize = 20,
	TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left }, edgeBtn)
local function openFromEdge() if edgeBtn.Visible then edgeBtn.Visible = false; open() end end
edgeBtn.Activated:Connect(openFromEdge)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.E and edgeBtn.Visible then openFromEdge() end
end)
task.spawn(function()
	local rollUI = player:WaitForChild("PlayerGui"):WaitForChild("HeightRollUI")
	local cut = rollUI:WaitForChild("Cutscene")
	while true do
		task.wait(0.25)
		local show = false
		if EDGE_FISHING and not panel.Visible and not talk.Visible and rollUI.Enabled and not cut.Visible and not besideQan(12) then
			local d, kind = edgeDir()
			show = d ~= nil
			edgeKind.Text = (kind == "water") and "Water" or "Edge"
		end
		edgeBtn.Visible = show
	end
end)
player.CharacterRemoving:Connect(function() if panel.Visible then close() end end)

---------------------------------------------------------------- Qan's bobbing "?"
if qan then
	local q = qan:FindFirstChild("QuestionMark", true)
	if q then
		task.spawn(function()
			while q.Parent do
				q.StudsOffset = Vector3.new(0, 4.6 + math.sin(os.clock() * 2.5) * 0.25, 0)
				RunService.Heartbeat:Wait()
			end
		end)
	end
end

---------------------------------------------------------------- potion timers (top of the screen) + notices
local timers = new("Frame", { Name = "PotionTimers", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(300, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, gui)
new("UIListLayout", { Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, timers)
local function timerRow(order, color)
	local f = new("TextLabel", { LayoutOrder = order, Size = UDim2.fromOffset(260, 26), BackgroundColor3 = Color3.fromRGB(8, 12, 14), BackgroundTransparency = 0.3,
		BorderSizePixel = 0, Text = "", FontFace = SAR, TextSize = 16, TextColor3 = color, Visible = false }, timers)
	new("UIStroke", { Color = color, Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	brackets(f, color, 7, 2)
	return f
end
local luckRow = timerRow(1, Items.ByName["Lucky Potion"].Color)
local doubleRow = timerRow(2, Items.ByName["2x Roll Potion"].Color)
local questRow = timerRow(3, Color3.fromHex("EBD28B"))
questRow.Size = UDim2.fromOffset(340, 26) -- (room for the quest's name)
-- Simon's questline (quest 1 Lagann / 2 Gurren Lagann / 3 Arc Gurren Lagann), shown while one is in progress
local simonRow = timerRow(4, Color3.fromRGB(130, 255, 150))
simonRow.Size = UDim2.fromOffset(340, 26)
local function simonText()
	local function n(k, d) return player:GetAttribute(k) or d end
	if n("LagannStarted") and not n("LagannUnlocked") then
		local found = 0
		for _ in string.gmatch(n("LagannParts", ""), "[^,]+") do found += 1 end
		local total = 5
		local parts = game:GetService("ReplicatedStorage"):FindFirstChild("LagannDrillPartTemplates")
		if parts then total = math.max(1, #parts:GetChildren()) end
		if found >= total then return "Simon's Quest 1  \u{00B7}  Done! Talk to Simon" end
		local s = string.format("Simon's Quest 1  \u{00B7}  Drill parts %d / %d", found, total)
		if player:GetAttribute("Height") ~= "Atomic" then s ..= "  \u{00B7}  Equip Atomic" end
		return s
	end
	for _, q in ipairs({ { 2, "Gurren", 250, 25 }, { 3, "Arc", 750, 50 } }) do
		local k = q[2]
		if n(k .. "Started") and not n(k .. "Unlocked") then
			local r, rg, f, fg = n(k .. "Rolls", 0), n(k .. "RollGoal", q[3]), n(k .. "Fish", 0), n(k .. "FishGoal", q[4])
			if r >= rg and f >= fg then return string.format("Simon's Quest %d  \u{00B7}  Done! Talk to Simon", q[1]) end
			return string.format("Simon's Quest %d  \u{00B7}  Rolls %d / %d  \u{00B7}  Fish %d / %d", q[1], r, rg, f, fg)
		end
	end
	return nil
end
local function fmt(s) s = math.max(0, math.floor(s)); return string.format("%d:%02d", s // 60, s % 60) end
task.spawn(function()
	while true do
		local now = workspace:GetServerTimeNow()
		local l, d = player:GetAttribute("PotionLuckEnds"), player:GetAttribute("PotionDoubleEnds")
		luckRow.Visible = l ~= nil and l > now
		if luckRow.Visible then luckRow.Text = "Lucky Potion  \u{00B7}  x2 Luck  \u{00B7}  " .. fmt(l - now) end
		doubleRow.Visible = d ~= nil and d > now
		if doubleRow.Visible then doubleRow.Text = "2x Roll Potion  \u{00B7}  " .. fmt(d - now) end
		local qp, qg = player:GetAttribute("QuestProgress"), player:GetAttribute("QuestGoal") or 10
		questRow.Visible = qp ~= nil
		if qp ~= nil then
			local qn = player:GetAttribute("QuestName") or "Qan's Quest"
			questRow.Text = (qp >= qg) and ("Qan: " .. qn .. "  \u{00B7}  Done! Talk to Qan") or string.format("Qan: %s  \u{00B7}  %d / %d", qn, qp, qg)
		end
		local st = simonText()
		simonRow.Visible = st ~= nil
		if st then simonRow.Text = st end
		task.wait(0.25)
	end
end)

local notice = new("TextLabel", { Name = "Notice", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 78), Size = UDim2.fromOffset(420, 30),
	BackgroundTransparency = 1, Text = "", FontFace = SAR, TextSize = 20, TextColor3 = WHITE, Visible = false }, gui)
new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2, Transparency = 0.2 }, notice)
local noticeToken = 0
showNotice = function(text, color)
	noticeToken += 1
	local my = noticeToken
	notice.Text = text; notice.TextColor3 = color or WHITE; notice.Visible = true
	task.delay(2.5, function() if my == noticeToken then notice.Visible = false end end)
end
ItemNotice.OnClientEvent:Connect(showNotice)
-- (other scripts on this screen can show a notice too, e.g. RollClient's "Stop fishing to roll!")
local localNotice = Instance.new("BindableEvent"); localNotice.Name = "LocalNotice"; localNotice.Parent = gui
localNotice.Event:Connect(showNotice)
