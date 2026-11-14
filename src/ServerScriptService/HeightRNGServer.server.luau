-- Server side of the height roll system: rolls, storage, gear crafting, equipping, saving, overhead tag.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local Gear = require(folder:WaitForChild("Gear"))
local Auras = require(script.Parent:WaitForChild("HeightAuras"))
local RollRF, GetStateRF = folder.Roll, folder.GetState
local EquipRE, DeleteRE, AnnounceRE = folder.Equip, folder.Delete, folder.Announce
local GetShopRF, CraftRF, EquipGearRF, OpenShopRE = folder.GetShop, folder.Craft, folder.EquipGear, folder.OpenShop
local GetInventoryRF, EquipStoredRF, DeleteHeightRF = folder.GetInventory, folder.EquipStored, folder.DeleteHeight

local store
pcall(function() store = DataStoreService:GetDataStore("HeightRNG_v1") end)

-- [player] = { rolls, last, pending, equipped, seenIntro, inv = {height=count}, gear = {name=true}, worn = {slot=gearName} }
local state = {}
local rng = Random.new()

local function serialize(st)
	return { rolls = st.rolls, equipped = st.equipped, seenIntro = st.seenIntro, inv = st.inv, gear = st.gear, worn = st.worn }
end
local function save(player)
	local st = state[player]
	if st and store then pcall(function() store:SetAsync("p_" .. player.UserId, serialize(st)) end) end
end

---------------------------------------------------------------- overhead tag
local function makeTag(char, h)
	local head = char:FindFirstChild("Head")
	if not head then return end
	local old = head:FindFirstChild("HeightTag"); if old then old:Destroy() end
	if h.Name == "Average" then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "HeightTag"; bb.Size = UDim2.fromOffset(220, 46); bb.AlwaysOnTop = false
	-- sit above the head (and any hat / horns / aura accessory), scaled with the character so big heights don't swallow it
	local s = h.Scale or 1
	bb.StudsOffset = Vector3.new(0, head.Size.Y / 2 + 1.3 * s, 0)
	bb.MaxDistance = math.max(120, 60 * s); bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 0.7); t.BackgroundTransparency = 1
	t.Text = h.Name; t.TextScaled = true; t.Font = Enum.Font.SourceSansSemibold
	t.TextColor3 = h.Color; t.Parent = bb
	local special = Heights.FontFor(h); if special then t.FontFace = special end
	local st = Instance.new("UIStroke"); st.Thickness = 1.5; st.Transparency = 0.3; st.Parent = t
	if h.Rainbow then
		t.TextColor3 = Color3.new(1, 1, 1)
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 180, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)) })
		g.Parent = t
	end
	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.fromScale(1, 0.3); sub.Position = UDim2.fromScale(0, 0.7); sub.BackgroundTransparency = 1
	sub.Text = Heights.Format(h.Scale); sub.TextScaled = true; sub.Font = Enum.Font.SourceSans
	sub.TextColor3 = Color3.fromRGB(230, 230, 230); sub.Parent = bb
	bb.Parent = head
end

---------------------------------------------------------------- gear models (worn on the back)
local function gp(model, torso, size, offset, color, mat, shape)
	local p = Instance.new("Part")
	if shape then p.Shape = shape end
	p.Size = size; p.CFrame = offset; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
	p.Parent = model
	local w = Instance.new("WeldConstraint"); w.Part0 = torso; w.Part1 = p; w.Parent = p
	return p
end

local BUILDERS = {}
BUILDERS["Casino Box"] = function(m, torso, back, s, player)
	local RED, GOLD = Color3.fromRGB(200, 30, 45), Color3.fromRGB(240, 190, 60)
	local C = CFrame.new
	gp(m, torso, Vector3.new(1.9, 2.1, 1.1) * s, back * C(0, 0, 0.55 * s), RED)
	gp(m, torso, Vector3.new(2.0, 0.2, 1.2) * s, back * C(0, 1.1 * s, 0.55 * s), GOLD, Enum.Material.Metal)
	gp(m, torso, Vector3.new(2.0, 0.2, 1.2) * s, back * C(0, -1.1 * s, 0.55 * s), GOLD, Enum.Material.Metal)
	gp(m, torso, Vector3.new(1.6, 0.8, 0.1) * s, back * C(0, 0.25 * s, 1.12 * s), Color3.fromRGB(20, 20, 25))
	local symbols = { { "7", Color3.fromRGB(230, 30, 40) }, { "BAR", Color3.fromRGB(20, 20, 20) }, { "$", Color3.fromRGB(30, 150, 60) } }
	local reels = {}
	for i, sym in ipairs(symbols) do
		local reel = gp(m, torso, Vector3.new(0.45, 0.65, 0.05) * s, back * C((i - 2) * 0.5 * s, 0.25 * s, 1.17 * s), Color3.new(1, 1, 1))
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Back; g.LightInfluence = 0; g.ClipsDescendants = true; g.Parent = reel
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextScaled = true
		t.Text = sym[1]; t.TextColor3 = sym[2]; t.Font = Enum.Font.FredokaOne; t.Parent = g
		reels[i] = t
	end
	for i = -3, 3 do
		local l = gp(m, torso, Vector3.new(0.18, 0.18, 0.1) * s, back * C(i * 0.24 * s, 0.85 * s, 1.12 * s), GOLD, Enum.Material.Neon)
		l.Name = "Light"
	end
	gp(m, torso, Vector3.new(1.2, 0.3, 0.1) * s, back * C(0, -0.5 * s, 1.12 * s), Color3.fromRGB(30, 30, 35))
	gp(m, torso, Vector3.new(0.15, 1.2, 0.15) * s, back * C(1.05 * s, 0.6 * s, 0.55 * s), Color3.fromRGB(170, 170, 180), Enum.Material.Metal)
	gp(m, torso, Vector3.new(0.4, 0.4, 0.4) * s, back * C(1.05 * s, 1.25 * s, 0.55 * s), RED, nil, Enum.PartType.Ball)
	-- blinking lights (fast during a jackpot)
	local jackpot = false
	task.spawn(function()
		local i = 0
		while m.Parent do
			i += 1
			for k, l in ipairs(m:GetChildren()) do
				if l.Name == "Light" then
					if jackpot then l.Color = (i % 2 == 0) and Color3.fromRGB(255, 255, 255) or GOLD
					else l.Color = ((k + i) % 2 == 0) and GOLD or Color3.fromRGB(255, 80, 80) end
				end
			end
			task.wait(jackpot and 0.08 or 0.35)
		end
	end)
	-- spinning reels: symbols scroll down quickly, then each reel stops a little after the one before
	local burst = Instance.new("ParticleEmitter")
	burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"; burst.Color = ColorSequence.new(GOLD); burst.LightEmission = 1
	burst.Size = NumberSequence.new(0.6 * s, 0); burst.Lifetime = NumberRange.new(0.6, 1); burst.Speed = NumberRange.new(4 * s, 8 * s)
	burst.SpreadAngle = Vector2.new(180, 180); burst.Rate = 0; burst.Parent = m:FindFirstChildWhichIsA("BasePart")
	local spinning = false
	local function spin()
		if spinning or not m.Parent then return end
		spinning = true
		-- pick the result first (1 in 8 chance of three 7s, just for fun)
		local final = {}
		local allSeven = math.random() < 0.125
		for i = 1, 3 do final[i] = allSeven and 1 or math.random(1, #symbols) end
		if not allSeven and final[1] == 1 and final[2] == 1 and final[3] == 1 then final[3] = 2 end
		local done = 0
		for i, t in ipairs(reels) do
			task.spawn(function()
				local stopAt = os.clock() + 0.7 + i * 0.35
				local k = math.random(1, #symbols)
				while os.clock() < stopAt and m.Parent do
					k = k % #symbols + 1
					local sym = symbols[k]
					t.Text = sym[1]; t.TextColor3 = sym[2]
					t.Position = UDim2.fromScale(0, -0.6)
					t:TweenPosition(UDim2.fromScale(0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Linear, 0.06, true)
					task.wait(0.07)
				end
				local f = symbols[final[i] ]
				t.Text = f[1]; t.TextColor3 = f[2]
				t.Position = UDim2.fromScale(0, -0.4)
				t:TweenPosition(UDim2.fromScale(0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Back, 0.25, true)
				done += 1
			end)
		end
		while done < 3 and m.Parent do task.wait(0.05) end
		if allSeven and m.Parent then
			jackpot = true
			burst:Emit(40)
			task.wait(2)
			jackpot = false
		end
		spinning = false
	end
	-- spin whenever you roll, and every few seconds while idle
	if player then
		local conn = player:GetAttributeChangedSignal("Rolls"):Connect(function() task.spawn(spin) end)
		m.Destroying:Connect(function() conn:Disconnect() end)
	end
	task.spawn(function()
		task.wait(1)
		while m.Parent do
			task.spawn(spin)
			task.wait(6 + math.random() * 3)
		end
	end)
end
BUILDERS["Jetpack"] = function(m, torso, back, s)
	local C = CFrame.new
	gp(m, torso, Vector3.new(1.4, 1.4, 0.3) * s, back * C(0, 0.1 * s, 0.15 * s), Color3.fromRGB(60, 62, 70))
	for _, x in ipairs({ -0.45, 0.45 }) do
		gp(m, torso, Vector3.new(1.8, 0.7, 0.7) * s, back * C(x * s, 0, 0.6 * s) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(175, 180, 190), Enum.Material.Metal, Enum.PartType.Cylinder)
		gp(m, torso, Vector3.new(0.55, 0.55, 0.55) * s, back * C(x * s, 0.9 * s, 0.6 * s), Color3.fromRGB(220, 50, 50), nil, Enum.PartType.Ball)
		local noz = gp(m, torso, Vector3.new(0.4, 0.4, 0.4) * s, back * C(x * s, -1.05 * s, 0.6 * s), Color3.fromRGB(40, 40, 45))
		local f = Instance.new("Fire"); f.Size = 2 * s; f.Heat = -6; f.Color = Color3.fromRGB(255, 140, 40); f.SecondaryColor = Color3.fromRGB(255, 230, 120); f.Parent = noz
	end
end
BUILDERS["Angel Wings"] = function(m, torso, back, s)
	for _, side in ipairs({ -1, 1 }) do
		for i = 0, 3 do
			local len = (2.6 - i * 0.45) * s
			gp(m, torso, Vector3.new(len, 0.55 * s, 0.15 * s),
				back * CFrame.new(side * (0.4 * s + len / 2), (0.7 - i * 0.45) * s, 0.4 * s) * CFrame.Angles(0, side * -0.35, side * (0.25 + i * 0.12)),
				Color3.fromRGB(250 - i * 6, 250 - i * 6, 255), Enum.Material.SmoothPlastic)
		end
	end
end
BUILDERS["Rainbow Cape"] = function(m, torso, back, s)
	local cols = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 70), Color3.fromRGB(90, 220, 110), Color3.fromRGB(70, 160, 255), Color3.fromRGB(170, 100, 255) }
	for i, c in ipairs(cols) do
		local x = (i - 3.5) * 0.36 * s
		gp(m, torso, Vector3.new(0.36 * s, 3.4 * s, 0.1 * s), back * CFrame.new(x, -0.7 * s, 0.25 * s) * CFrame.Angles(-0.12, 0, 0), c, Enum.Material.SmoothPlastic)
	end
	gp(m, torso, Vector3.new(2.3 * s, 0.25 * s, 0.3 * s), back * CFrame.new(0, 0.95 * s, 0.1 * s), Color3.fromRGB(240, 200, 60), Enum.Material.Metal)
end
BUILDERS["Dragon Wings"] = function(m, torso, back, s)
	local MEM, BONE = Color3.fromRGB(150, 35, 40), Color3.fromRGB(60, 20, 25)
	for _, side in ipairs({ -1, 1 }) do
		local base = back * CFrame.new(side * 0.5 * s, 0.6 * s, 0.4 * s) * CFrame.Angles(0, side * -0.3, side * 0.35)
		gp(m, torso, Vector3.new(4.2 * s, 0.35 * s, 0.35 * s), base * CFrame.new(side * 2.1 * s, 0.4 * s, 0), BONE)
		for i = 0, 2 do
			gp(m, torso, Vector3.new((3.6 - i * 0.9) * s, 1.0 * s, 0.12 * s), base * CFrame.new(side * (1.9 - i * 0.2) * s, (-0.3 - i * 0.9) * s, 0) * CFrame.Angles(0, 0, side * (0.1 + i * 0.12)), MEM)
		end
		gp(m, torso, Vector3.new(0.5 * s, 0.5 * s, 0.5 * s), base * CFrame.new(side * 4.2 * s, 0.5 * s, 0) * CFrame.Angles(0, 0, 0.78), BONE)
	end
end

BUILDERS["Lucky Dice"] = function(m, hand, at, s)
	local d = gp(m, hand, Vector3.new(1.1, 1.1, 1.1) * s, at * CFrame.new(0, -0.55 * s, -0.2 * s) * CFrame.Angles(0.3, 0.4, 0.2), Color3.fromRGB(250, 250, 250))
	local pips = { { 0, 0 }, { -0.28, -0.28 }, { 0.28, 0.28 }, { -0.28, 0.28 }, { 0.28, -0.28 } }
	for _, pp in ipairs(pips) do
		gp(m, hand, Vector3.new(0.2, 0.2, 0.05) * s, d.CFrame * CFrame.new(pp[1] * s, pp[2] * s, -0.56 * s), Color3.fromRGB(20, 20, 20))
	end
	for _, pp in ipairs({ { -0.25, -0.25 }, { 0.25, 0.25 } }) do
		gp(m, hand, Vector3.new(0.2, 0.05, 0.2) * s, d.CFrame * CFrame.new(pp[1] * s, 0.56 * s, pp[2] * s), Color3.fromRGB(220, 30, 40))
	end
end
BUILDERS["Magic Wand"] = function(m, hand, at, s)
	gp(m, hand, Vector3.new(0.18, 0.18, 2.6) * s, at * CFrame.new(0, -0.15 * s, -1.2 * s), Color3.fromRGB(40, 30, 50))
	gp(m, hand, Vector3.new(0.24, 0.24, 0.3) * s, at * CFrame.new(0, -0.15 * s, -0.3 * s), Color3.fromRGB(240, 200, 60), Enum.Material.Metal)
	local star = gp(m, hand, Vector3.new(0.5, 0.5, 0.15) * s, at * CFrame.new(0, -0.15 * s, -2.55 * s) * CFrame.Angles(0, 0, math.pi / 4), Color3.fromRGB(200, 140, 255), Enum.Material.Neon)
	gp(m, hand, Vector3.new(0.5, 0.5, 0.15) * s, star.CFrame * CFrame.Angles(0, 0, math.pi / 4), Color3.fromRGB(255, 220, 255), Enum.Material.Neon)
	local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/sparkles_main.dds"; e.LightEmission = 1
	e.Color = ColorSequence.new(Color3.fromRGB(220, 160, 255)); e.Size = NumberSequence.new(0.35 * s, 0); e.Rate = 10
	e.Lifetime = NumberRange.new(0.5, 0.9); e.Speed = NumberRange.new(0.5, 1.5); e.SpreadAngle = Vector2.new(180, 180); e.Parent = star
end
BUILDERS["Measuring Tape"] = function(m, hand, at, s)
	local case = gp(m, hand, Vector3.new(0.6, 1, 1) * s, at * CFrame.new(0, -0.5 * s, -0.15 * s), Color3.fromRGB(255, 205, 30))
	gp(m, hand, Vector3.new(0.62, 0.45, 0.45) * s, case.CFrame, Color3.fromRGB(40, 40, 45))
	gp(m, hand, Vector3.new(0.05, 0.25, 2.2) * s, case.CFrame * CFrame.new(0, -0.38 * s, -1.5 * s), Color3.fromRGB(255, 230, 90))
	gp(m, hand, Vector3.new(0.1, 0.35, 0.1) * s, case.CFrame * CFrame.new(0, -0.3 * s, -2.6 * s), Color3.fromRGB(150, 150, 160), Enum.Material.Metal)
end
BUILDERS["Lucky Horseshoe"] = function(m, hand, at, s)
	local GOLD = Color3.fromRGB(240, 190, 60)
	local c = at * CFrame.new(0, -0.7 * s, -0.3 * s)
	gp(m, hand, Vector3.new(0.3, 0.3, 1.1) * s, c * CFrame.new(-0.45 * s, 0, 0), GOLD, Enum.Material.Metal)
	gp(m, hand, Vector3.new(0.3, 0.3, 1.1) * s, c * CFrame.new(0.45 * s, 0, 0), GOLD, Enum.Material.Metal)
	local bottom = gp(m, hand, Vector3.new(1.2, 0.3, 0.3) * s, c * CFrame.new(0, 0, 0.55 * s), GOLD, Enum.Material.Metal)
	local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/sparkles_main.dds"; e.LightEmission = 1
	e.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120)); e.Size = NumberSequence.new(0.3 * s, 0); e.Rate = 5
	e.Lifetime = NumberRange.new(0.5, 0.9); e.Speed = NumberRange.new(0.5, 1); e.Parent = bottom
end
BUILDERS["Propeller Hat"] = function(m, head, top, s)
	local cols = { Color3.fromRGB(230, 50, 50), Color3.fromRGB(255, 210, 50), Color3.fromRGB(60, 140, 255), Color3.fromRGB(70, 200, 90) }
	for i, c in ipairs(cols) do
		gp(m, head, Vector3.new(1.3, 0.5, 0.33) * s, top * CFrame.new(0, 0.2 * s, (i - 2.5) * 0.33 * s), c)
	end
	gp(m, head, Vector3.new(0.9, 0.12, 0.5) * s, top * CFrame.new(0, 0, -0.85 * s), Color3.fromRGB(60, 140, 255))
	gp(m, head, Vector3.new(0.12, 0.5, 0.12) * s, top * CFrame.new(0, 0.7 * s, 0), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	-- propeller on a Weld so it can spin
	local blade = Instance.new("Part"); blade.Size = Vector3.new(1.8, 0.08, 0.3) * s; blade.Color = Color3.fromRGB(230, 50, 50)
	blade.CanCollide = false; blade.CanQuery = false; blade.Massless = true; blade.Anchored = false; blade.Name = "Blade"; blade.Parent = m
	local blade2 = blade:Clone(); blade2.Size = Vector3.new(0.3, 0.08, 1.8) * s; blade2.Color = Color3.fromRGB(255, 210, 50); blade2.Parent = m
	local w1 = Instance.new("Weld"); w1.Part0 = head; w1.Part1 = blade; w1.C0 = head.CFrame:ToObjectSpace(top * CFrame.new(0, 0.97 * s, 0)); w1.Parent = blade
	local w2 = Instance.new("Weld"); w2.Part0 = head; w2.Part1 = blade2; w2.C0 = w1.C0; w2.Parent = blade2
	task.spawn(function()
		local a = 0
		local base = w1.C0
		while m.Parent do
			a += 0.6
			w1.C0 = base * CFrame.Angles(0, a, 0); w2.C0 = w1.C0
			task.wait(0.05)
		end
	end)
end
BUILDERS["Golden Crown"] = function(m, head, top, s)
	local GOLD = Color3.fromRGB(250, 200, 60)
	local gems = { Color3.fromRGB(230, 40, 60), Color3.fromRGB(60, 120, 255), Color3.fromRGB(60, 220, 120) }
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local p = top * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.2 * s, -0.6 * s)
		gp(m, head, Vector3.new(0.5, 0.4, 0.12) * s, p, GOLD, Enum.Material.Metal)
		if k % 2 == 0 then
			gp(m, head, Vector3.new(0.25, 0.45, 0.12) * s, p * CFrame.new(0, 0.4 * s, 0), GOLD, Enum.Material.Metal)
			gp(m, head, Vector3.new(0.16, 0.16, 0.16) * s, p * CFrame.new(0, 0.7 * s, 0), gems[(k / 2) % 3 + 1], Enum.Material.Neon, Enum.PartType.Ball)
		end
	end
end

local SLOT_ATTACH = {
	Back = function(char)
		local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		return torso, torso and (torso.CFrame * CFrame.new(0, 0, torso.Size.Z / 2))
	end,
	Head = function(char)
		local head = char:FindFirstChild("Head")
		return head, head and (head.CFrame * CFrame.new(0, head.Size.Y / 2, 0))
	end,
	Right = function(char)
		local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		return hand, hand and (hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, 0))
	end,
	Left = function(char)
		local hand = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
		return hand, hand and (hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, 0))
	end,
}

local function applyGear(player)
	local st = state[player]; local char = player.Character
	if not st or not char then return end
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Model") and (c.Name == "BackGear" or c.Name:sub(1, 5) == "Gear_") then c:Destroy() end
	end
	local s = 1
	pcall(function() s = char:GetScale() end)
	for slot, name in pairs(st.worn) do
		local g = Gear.ByName[name]
		local attach = SLOT_ATTACH[slot]
		if g and BUILDERS[g.Name] and attach then
			local part, at = attach(char)
			if part then
				local m = Instance.new("Model"); m.Name = "Gear_" .. slot
				m.Parent = char
				BUILDERS[g.Name](m, part, at, s, player)
				for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.CollisionGroup = part.CollisionGroup end end
			end
		end
	end
	-- height aura + height accessories (skips slots that crafted gear is using)
	Auras.Apply(char, Heights.ByName[st.equipped] or Heights.List[1], st.worn)
end

---------------------------------------------------------------- height
local function applyHeight(player)
	local st = state[player]; local char = player.Character
	if not st or not char then return end
	local h = Heights.ByName[st.equipped] or Heights.List[1]
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or not char.PrimaryPart then return end
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Model") and (c.Name == "BackGear" or c.Name:sub(1, 5) == "Gear_") then c:Destroy() end
	end
	Auras.Clear(char)
	pcall(function() char:ScaleTo(h.Scale) end)
	-- big characters walk through lobby decorations (trees, lamps, signs...) instead of being pushed off course
	local group = (h.Scale >= 2) and "Giant" or "Default"
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then p.CollisionGroup = group end
	end
	hum.WalkSpeed = 16 * math.clamp(h.Scale ^ 0.5, 0.7, 1.8)
	-- keep the camera outside big characters
	player.CameraMaxZoomDistance = math.max(128, 14 * h.Scale)
	player.CameraMinZoomDistance = (h.Scale >= 1.5) and math.min(4 * h.Scale, player.CameraMaxZoomDistance - 1) or 0.5
	-- every height jumps like a normal Roblox character (no giant leaps)
	hum.JumpPower = 50
	hum.JumpHeight = 7.2
	makeTag(char, h)
	player:SetAttribute("Height", h.Name)
	applyGear(player)
end

-- Some avatar animation packs (e.g. Rthro walk/run) lean the body to one side while walking.
-- On big characters that looks like walking sideways, so everyone uses Roblox's standard walk/run.
local standardWalk = {
	-- idle: Roblox's default idle sometimes plays a "look around" that twists the whole body sideways,
	-- which looks broken on giants, so both idle slots use the calm breathing idle
	[Enum.HumanoidRigType.R15] = { walk = "http://www.roblox.com/asset/?id=507777826", run = "http://www.roblox.com/asset/?id=507767714", idle = "http://www.roblox.com/asset/?id=507766388" },
	[Enum.HumanoidRigType.R6] = { walk = "http://www.roblox.com/asset/?id=180426354", run = "http://www.roblox.com/asset/?id=180426354", idle = "http://www.roblox.com/asset/?id=180435571" },
}
local function useStandardWalk(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animate = char:FindFirstChild("Animate")
	local ids = hum and standardWalk[hum.RigType]
	if not animate or not ids then return end
	for folderName, id in pairs(ids) do
		local f = animate:FindFirstChild(folderName)
		if f then
			for _, a in ipairs(f:GetChildren()) do
				if a:IsA("Animation") and a.AnimationId ~= id then a.AnimationId = id end
			end
		end
	end
end

local function gearLuck(st)
	return Gear.TotalLuck(st.worn)
end

local function publicState(st)
	return { rolls = st.rolls, equipped = st.equipped, cooldown = Heights.RollCooldown, luckyEvery = Heights.LuckyEvery, firstJoin = not st.seenIntro }
end

Players.PlayerAdded:Connect(function(player)
	local data
	if store then pcall(function() data = store:GetAsync("p_" .. player.UserId) end) end
	state[player] = {
		rolls = (data and data.rolls) or 0,
		seenIntro = (data and data.seenIntro) or false,
		equipped = (data and Heights.ByName[data.equipped] and data.equipped) or "Average",
		inv = (data and data.inv) or {},
		gear = (data and data.gear) or {},
		worn = (data and data.worn) or {},
		last = 0, pending = nil,
	}
	player:SetAttribute("Rolls", state[player].rolls)
	-- older saves had a single back gear
	if data and data.equippedGear and Gear.ByName[data.equippedGear] and not state[player].worn.Back then
		state[player].worn.Back = data.equippedGear
	end
	-- forget gear that has been removed from the game
	for slot, name in pairs(state[player].worn) do
		if not Gear.ByName[name] then state[player].worn[slot] = nil end
	end
	for name in pairs(state[player].gear) do
		if not Gear.ByName[name] then state[player].gear[name] = nil end
	end
	player.CharacterAppearanceLoaded:Connect(function(char)
		task.wait(0.1)
		useStandardWalk(char)
		applyHeight(player)
	end)
	if player.Character then applyHeight(player) end
end)

Players.PlayerRemoving:Connect(function(player)
	save(player)
	state[player] = nil
end)

GetStateRF.OnServerInvoke = function(player)
	local st = state[player]
	return st and publicState(st)
end

---------------------------------------------------------------- rolling + storage
RollRF.OnServerInvoke = function(player)
	local st = state[player]
	if not st then return nil end
	local now = os.clock()
	if now - st.last < Heights.RollCooldown * 0.9 then return nil end
	st.last = now
	st.rolls += 1
	player:SetAttribute("Rolls", st.rolls)
	local lucky = st.rolls % Heights.LuckyEvery == 0
	local luck = (lucky and Heights.LuckyMultiplier or 1) * gearLuck(st)
	local h = Heights.Roll(luck, rng)
	-- admin /roll <height>: the next roll lands on the chosen height
	if st.forced and Heights.ByName[st.forced] then
		h = Heights.ByName[st.forced]
		st.forced = nil
	end
	st.pending = h.Name
	st.inv[h.Name] = (st.inv[h.Name] or 0) + 1 -- every roll goes into storage (Delete removes it)
	if h.Chance >= Heights.AnnounceAt then
		AnnounceRE:FireAllClients(player.DisplayName, h.Name)
	end
	return { name = h.Name, lucky = lucky, rolls = st.rolls, luck = luck }
end

EquipRE.OnServerEvent:Connect(function(player)
	local st = state[player]
	if not st or not st.pending then return end
	local cur = Heights.ByName[st.equipped] or Heights.List[1]
	local new = Heights.ByName[st.pending]
	if not new or new.Scale <= cur.Scale then st.pending = nil return end -- can only grow taller
	st.equipped = st.pending
	st.pending = nil
	applyHeight(player)
end)

DeleteRE.OnServerEvent:Connect(function(player)
	local st = state[player]
	if st and st.pending then
		local n = st.inv[st.pending] or 0
		st.inv[st.pending] = (n > 1) and (n - 1) or nil
		st.pending = nil
	end
end)

---------------------------------------------------------------- shop
GetShopRF.OnServerInvoke = function(player)
	local st = state[player]
	if not st then return nil end
	return { inv = st.inv, owned = st.gear, equipped = st.worn }
end

CraftRF.OnServerInvoke = function(player, gearName)
	local st = state[player]
	local g = Gear.ByName[gearName or ""]
	if not st or not g then return false, "Unknown gear" end
	if st.gear[g.Name] then return false, "You already own this" end
	if not Gear.CanCraft(g, st.inv) then return false, "Not enough heights" end
	for _, r in ipairs(g.Recipe) do
		local left = (st.inv[r[1]] or 0) - r[2]
		st.inv[r[1]] = (left > 0) and left or nil
	end
	st.gear[g.Name] = true
	task.spawn(save, player)
	return true, "Crafted " .. g.Name .. "!"
end

-- equip a gear into its slot, or take it off if it's already worn
EquipGearRF.OnServerInvoke = function(player, gearName)
	local st = state[player]
	local g = Gear.ByName[gearName or ""]
	if not st or not g or not st.gear[g.Name] then return false end
	if st.worn[g.Slot] == g.Name then st.worn[g.Slot] = nil else st.worn[g.Slot] = g.Name end
	applyGear(player)
	return true
end

GetInventoryRF.OnServerInvoke = function(player)
	local st = state[player]
	if not st then return nil end
	return { inv = st.inv, owned = st.gear, worn = st.worn, height = st.equipped, luck = Gear.TotalLuck(st.worn) }
end

-- equip any height you have in storage (taller or smaller)
EquipStoredRF.OnServerInvoke = function(player, name)
	local st = state[player]
	local h = Heights.ByName[name or ""]
	if not st or not h or (st.inv[h.Name] or 0) < 1 then return false, "You don't have that height" end
	if h.Name == st.equipped then return false, "That's already your height" end
	st.equipped = h.Name
	applyHeight(player)
	return true, "Equipped " .. h.Name
end

-- delete one (or all) of a stored height
DeleteHeightRF.OnServerInvoke = function(player, name, all)
	local st = state[player]
	if not st or not name or not st.inv[name] then return false end
	if all then st.inv[name] = nil else
		local n = st.inv[name] - 1
		st.inv[name] = (n > 0) and n or nil
	end
	return true
end

-- the shop door prompt
task.spawn(function()
	local shop = workspace:WaitForChild("Lobby"):WaitForChild("GearShop", 30)
	local prompt = shop and shop:FindFirstChild("ShopPrompt", true)
	if prompt then
		prompt.Triggered:Connect(function(player) OpenShopRE:FireClient(player) end)
	end
end)

---------------------------------------------------------------- admin + intro
local adminSet = Instance.new("BindableFunction")
adminSet.Name = "AdminSetHeight"
adminSet.OnInvoke = function(player, name)
	local st = state[player]
	local h = Heights.ByName[name]
	if not st or not h then return false end
	st.equipped = h.Name
	st.pending = nil
	applyHeight(player)
	return true
end
adminSet.Parent = script

local adminGive = Instance.new("BindableFunction")
adminGive.Name = "AdminGiveHeights"
adminGive.OnInvoke = function(player, name, count)
	local st = state[player]
	if not st or not Heights.ByName[name] then return false end
	st.inv[name] = (st.inv[name] or 0) + (count or 1)
	return true
end
adminGive.Parent = script

-- /roll <height>: make the player's next roll land on this height
local adminForce = Instance.new("BindableFunction")
adminForce.Name = "AdminForceRoll"
adminForce.OnInvoke = function(player, name)
	local st = state[player]
	if not st or not Heights.ByName[name] then return false end
	st.forced = name
	return true
end
adminForce.Parent = script

folder:WaitForChild("IntroDone").OnServerEvent:Connect(function(player)
	local st = state[player]
	if st and not st.seenIntro then
		st.seenIntro = true
		task.spawn(save, player)
	end
end)
