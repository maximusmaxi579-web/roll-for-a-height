-- Server side of the height roll system: rolls, storage, gear crafting, equipping, saving, overhead tag.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local Gear = require(folder:WaitForChild("Gear"))
local Items = require(folder:WaitForChild("Items"))
local Auras = require(script.Parent:WaitForChild("HeightAuras"))
local RollRF, GetStateRF = folder.Roll, folder.GetState
local EquipRE, DeleteRE, AnnounceRE = folder.Equip, folder.Delete, folder.Announce
local GetShopRF, CraftRF, EquipGearRF, OpenShopRE = folder.GetShop, folder.Craft, folder.EquipGear, folder.OpenShop
local GetInventoryRF, EquipStoredRF, DeleteHeightRF = folder.GetInventory, folder.EquipStored, folder.DeleteHeight

local store
pcall(function() store = DataStoreService:GetDataStore("HeightRNG_v1") end)

-- [player] = { rolls, last, pending, equipped, seenIntro, inv = {height=count}, gear = {name=true}, worn = {slot=gearName} }
local state = {}
local updateFoundStats -- (defined below)
local showEffects -- (defined below)
local syncCopies -- (defined below)
local showCoinsAndQuest -- (defined below)
local rng = Random.new()

local function serialize(st)
	return { rolls = st.rolls, equipped = st.equipped, seenIntro = st.seenIntro, inv = st.inv, gear = st.gear, worn = st.worn, found = st.found, items = st.items, infCoins = st.infCoins, effects = st.effects, copies = st.copies, nextId = st.nextId, coins = st.coins, quest = st.quest, drills = st.drills, unlocks = st.unlocks, rods = st.rods, rod = st.rod,
		playTime = (st.playTime or 0) + (os.clock() - (st.joinedClock or os.clock())) }
end
local function save(player)
	local st = state[player]
	if st and store then pcall(function() store:SetAsync("p_" .. player.UserId, serialize(st)) end) end
end

-- stats stone: rarest height found (its "1 in N") and the sum of "1 in N" of every height found
updateFoundStats = function(player)
	local st = state[player]
	if not st then return end
	local rarest, total = 0, 0
	for name in pairs(st.found) do
		local h = Heights.ByName[name]
		if h then rarest = math.max(rarest, h.Chance); total += h.Chance end
	end
	player:SetAttribute("Rarest", rarest)
	player:SetAttribute("Collected", total)
end

---------------------------------------------------------------- overhead tag
-- Heights with a Title style (Lanky, Behemoth, Zeus - set in their aura configs) get layered lettering: a soft
-- glow, a dark outline, the gradient letters with an optional crisp edge, and a narrow shine that sweeps across
-- now and then (moved on each client by StarterPlayerScripts.HeightTitleShine, tag "HeightTitleShine").
-- Optional: a small white odds label above the name, and the size line under it.
local function styledTag(bb, h, T)
	local W, NH = T.WidthPx or 220, T.NameHeightPx or 38
	local oddsH = T.ShowOdds and math.floor(NH * 0.42) or 0
	local sizeH = T.ShowSize and 15 or 0
	bb.Size = UDim2.fromOffset(W, oddsH + NH + sizeH)
	local function label(name, y, hgt, z)
		local t = Instance.new("TextLabel"); t.Name = name
		t.Position = UDim2.fromOffset(0, y); t.Size = UDim2.new(1, 0, 0, hgt)
		t.BackgroundTransparency = 1; t.TextScaled = true; t.ZIndex = z; t.Parent = bb
		return t
	end
	local function stroke(t, color, thickness, transparency)
		local st = Instance.new("UIStroke"); st.Color = color; st.Thickness = thickness; st.Transparency = transparency or 0
		st.LineJoinMode = Enum.LineJoinMode.Round; st.Parent = t
	end
	if T.ShowOdds then
		local o = label("Odds", 0, oddsH, 5)
		o.Text = T.OddsText or Heights.FormatChance(h.Chance)
		o.Font = Enum.Font.SourceSansSemibold; o.TextColor3 = Color3.new(1, 1, 1)
		stroke(o, Color3.new(0, 0, 0), 1.2, 0.35)
	end
	local text, font = T.Text or h.Name, Heights.FontFor(h)
	local L = {}
	for i, name in ipairs({ "Glow", "Outline", "Face", "Shine" }) do
		local t = label(name, oddsH, NH, i); t.Text = text; t.FontFace = font
		L[name] = t
	end
	L.Glow.TextColor3 = T.Glow; L.Glow.TextTransparency = 0.55
	stroke(L.Glow, T.Glow, T.GlowThickness or 6, T.GlowTransparency or 0.7)
	L.Outline.TextColor3 = T.Bottom
	stroke(L.Outline, T.Outline, T.OutlineThickness or 3)
	L.Face.TextColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = h.Gradient; g.Parent = L.Face
	if T.Edge then stroke(L.Face, T.Edge, T.EdgeThickness or 1.2) end
	if T.Shine then
		L.Shine.TextColor3 = T.ShineColor or T.Top
		local sg = Instance.new("UIGradient"); sg.Name = "Shine"; sg.Rotation = 20; sg.Offset = Vector2.new(-2, 0)
		sg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.44, 1),
			NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(0.56, 1), NumberSequenceKeypoint.new(1, 1) })
		sg:SetAttribute("Interval", T.ShineInterval or 5); sg:SetAttribute("Duration", T.ShineDuration or 0.9)
		sg.Parent = L.Shine
		game:GetService("CollectionService"):AddTag(sg, "HeightTitleShine")
	else
		L.Shine:Destroy()
	end
	if T.ShowSize then
		local sub = label("Size", oddsH + NH + 1, sizeH - 1, 5)
		sub.Text = Heights.Format(h.Scale); sub.Font = Enum.Font.SourceSans; sub.TextColor3 = Color3.fromRGB(230, 230, 230)
	end
end

local function makeTag(char, h)
	local head = char:FindFirstChild("Head")
	if not head then return end
	local old = head:FindFirstChild("HeightTag"); if old then old:Destroy() end
	local bb = Instance.new("BillboardGui")
	bb.Name = "HeightTag"; bb.Size = UDim2.fromOffset(220, 46); bb.AlwaysOnTop = false
	-- sit above the head (and any hat / horns / aura accessory), scaled with the character so big heights don't swallow it
	local s = h.Scale or 1
	-- anchored by its bottom edge (SizeOffset), so at any distance the tag sits above the head instead of over it
	bb.SizeOffset = Vector2.new(0, 0.5)
	bb.StudsOffset = Vector3.new(0, head.Size.Y / 2 + 0.5 * s, 0)
	bb.MaxDistance = math.max(120, 60 * s); bb.LightInfluence = 0
	if h.Title then
		styledTag(bb, h, h.Title)
		if h.Title.Lift then bb.StudsOffset += Vector3.new(0, h.Title.Lift, 0) end
		if h.Title.ViewDistance then bb.MaxDistance = h.Title.ViewDistance end
		bb.Parent = head
		return
	end
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 0.64); t.BackgroundTransparency = 1
	t.Text = h.Name; t.TextScaled = true; t.Font = Enum.Font.SourceSansSemibold
	t.TextColor3 = h.Color; t.Parent = bb
	local special = Heights.FontFor(h); if special then t.FontFace = special end
	local st = Instance.new("UIStroke"); st.Thickness = 1.5; st.Transparency = 0.3; st.Parent = t
	if h.Glow then st.Color = h.Glow; st.Thickness = 2.5; st.Transparency = 0 end
	if h.Gradient then
		t.TextColor3 = Color3.new(1, 1, 1)
		local gr = Instance.new("UIGradient"); gr.Rotation = 90; gr.Color = h.Gradient; gr.Parent = t
	end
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
	sub.Size = UDim2.fromScale(1, 0.3); sub.Position = UDim2.fromScale(0, 0.7); sub.BackgroundTransparency = 1 -- a small gap under the name
	sub.Text = Heights.Format(h.Scale); sub.TextScaled = true; sub.Font = Enum.Font.SourceSans
	sub.TextColor3 = Color3.fromRGB(230, 230, 230); sub.Parent = bb
	if h.Tagline then -- a small line under the name (Atomic: "The Smallest of All")
		bb.Size = UDim2.fromOffset(220, 64)
		t.Size = UDim2.fromScale(1, 0.48)
		local tl = Instance.new("TextLabel"); tl.Name = "Tagline"
		tl.Size = UDim2.fromScale(1, 0.24); tl.Position = UDim2.fromScale(0, 0.5); tl.BackgroundTransparency = 1
		tl.Text = h.Tagline; tl.TextScaled = true; tl.Font = Enum.Font.SourceSansItalic
		tl.TextColor3 = h.Color; tl.Parent = bb
		local ts = Instance.new("UIStroke"); ts.Thickness = 1; ts.Transparency = 0.25; ts.Parent = tl
		sub.Size = UDim2.fromScale(1, 0.22); sub.Position = UDim2.fromScale(0, 0.77)
	end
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

---------------------------------------------------------------- JACKPOT celebration (Casino Box hits 777)
-- Green aura around your whole body + you can't move while you dance. The dance is Roblox's normal dance emote
-- (the one "/e dance" plays), played from the server so everyone sees it.
local JACKPOT_TIME = 6
local JACKPOT_CHANCE = 0.01      -- 1% of roll spins hit 777
local JACKPOT_LUCK = 7           -- a jackpot makes your rolls 7x luckier...
local JACKPOT_LUCK_TIME = 10     -- ...for this many seconds
-- the boost is stored as a server time on the player, so the roll handler (and the client UI) can see it
local function giveJackpotLuck(player)
	if player then player:SetAttribute("JackpotLuckUntil", workspace:GetServerTimeNow() + JACKPOT_LUCK_TIME) end
end
local function jackpotLuck(player)
	return (player:GetAttribute("JackpotLuckUntil") or 0) > workspace:GetServerTimeNow() and JACKPOT_LUCK or 1
end
local function jackpotCelebrate(char)
	if not char or not char.Parent or char:GetAttribute("Jackpot") then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then return end
	local s = 1
	pcall(function() s = char:GetScale() end)
	char:SetAttribute("Jackpot", true)

	local GREEN, PALE = Color3.fromRGB(40, 255, 130), Color3.fromRGB(170, 255, 210)
	local fx = Instance.new("Model"); fx.Name = "JackpotAura"; fx.Parent = char
	-- glowing green outline, like the reference art
	local hl = Instance.new("Highlight")
	hl.FillColor = GREEN; hl.FillTransparency = 1; hl.OutlineColor = PALE; hl.OutlineTransparency = 0.65
	hl.DepthMode = Enum.HighlightDepthMode.Occluded; hl.Adornee = char; hl.Parent = fx
	-- invisible box around the body that the green flames come off
	local _, size = char:GetBoundingBox()
	local field = Instance.new("Part")
	field.Name = "JackpotField"; field.Transparency = 1; field.Size = Vector3.new(size.X * 1.1, size.Y * 0.95, size.Z * 1.4)
	field.CFrame = root.CFrame * CFrame.new(0, (size.Y * 0.95) / 2 - (root.Size.Y / 2 + hum.HipHeight), 0)
	field.CanCollide = false; field.CanQuery = false; field.CanTouch = false; field.Massless = true; field.Anchored = false
	field.Parent = fx
	local w = Instance.new("WeldConstraint"); w.Part0 = root; w.Part1 = field; w.Parent = field
	local function emitter(tex, color, sz, rate, life, speed, rise, alpha)
		local e = Instance.new("ParticleEmitter")
		e.Texture = tex; e.Color = color; e.LightEmission = 1; e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, sz * s), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, alpha), NumberSequenceKeypoint.new(1, 1) })
		e.Rate = rate; e.Lifetime = NumberRange.new(life, life * 1.4); e.Speed = NumberRange.new(speed * s, speed * s * 1.5)
		e.Acceleration = Vector3.new(0, rise * s, 0); e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-90, 90)
		e.EmissionDirection = Enum.NormalId.Top; e.SpreadAngle = Vector2.new(15, 15)
		e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.Parent = field
		return e
	end
	-- spiky energy aura: sharp mint-green shards (custom texture) burst outward all round the body,
	-- pointing the way they fly and curling upward like flames, plus taller shards off the top
	local SHARD = "rbxassetid://95019776219684"
	local MINT, TEAL = Color3.fromRGB(150, 255, 205), Color3.fromRGB(35, 215, 145)
	local shardColor = ColorSequence.new({ ColorSequenceKeypoint.new(0, MINT), ColorSequenceKeypoint.new(0.35, Color3.fromRGB(70, 240, 170)), ColorSequenceKeypoint.new(1, TEAL) })
	local function shards(shape, rate, life, speed, rise, size, spread, zoff)
		local e = Instance.new("ParticleEmitter")
		e.Name = "AuraShards"; e.Texture = SHARD; e.Color = shardColor
		e.LightEmission = 0.8; e.LightInfluence = 0; e.Brightness = 1.3
		e.Orientation = Enum.ParticleOrientation.VelocityParallel -- each shard points along its flight
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.35 * s), NumberSequenceKeypoint.new(0.25, size * s), NumberSequenceKeypoint.new(1, size * 1.2 * s) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.2, 0.3), NumberSequenceKeypoint.new(0.75, 0.5), NumberSequenceKeypoint.new(1, 1) })
		e.Rate = rate; e.Lifetime = NumberRange.new(life, life * 1.6)
		e.Speed = NumberRange.new(speed * s, speed * 1.8 * s); e.Drag = 4
		e.Acceleration = Vector3.new(0, rise * s, 0)
		e.EmissionDirection = Enum.NormalId.Top
		e.Shape = shape; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface; e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		e.SpreadAngle = spread or Vector2.new(10, 10)
		e.ZOffset = zoff or -1
		e.Parent = field
		return e
	end
	shards(Enum.ParticleEmitterShape.Sphere, 220, 0.45, 1.6, 4, 3.4, nil, -1.5)                -- dense fan of spikes behind and round the body
	shards(Enum.ParticleEmitterShape.Box, 50, 0.45, 2.5, 5, 4.2, Vector2.new(50, 50), -1.5)    -- longer ones fanning up off the top
	shards(Enum.ParticleEmitterShape.Sphere, 40, 0.35, 1.2, 3, 2.2, nil, 0.5)                  -- a few smaller ones in front
	-- soft green glow behind it all
	emitter("rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(Color3.fromRGB(60, 255, 150)), 3.0, 10, 0.9, 0.6, 2, 0.85)
	local burst = emitter("rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(MINT), 0.8, 0, 1, 10, -4, 0)
	burst.SpreadAngle = Vector2.new(180, 180); burst:Emit(60)
	local light = Instance.new("PointLight"); light.Color = GREEN; light.Brightness = 3; light.Range = math.min(14 * s ^ 0.6, 60); light.Parent = field
	-- big "JACKPOT!" text over your head
	local head = char:FindFirstChild("Head")
	local bb
	if head then
		bb = Instance.new("BillboardGui"); bb.Name = "JackpotText"; bb.Size = UDim2.fromOffset(260, 70); bb.AlwaysOnTop = false
		bb.SizeOffset = Vector2.new(0, 0.5); bb.StudsOffset = Vector3.new(0, head.Size.Y / 2 + 2.6 * s, 0); bb.MaxDistance = math.max(150, 60 * s); bb.LightInfluence = 0
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 0.68); t.BackgroundTransparency = 1; t.TextScaled = true
		t.Text = "JACKPOT!"; t.Font = Enum.Font.FredokaOne; t.TextColor3 = Color3.fromRGB(120, 255, 170); t.Parent = bb
		local st = Instance.new("UIStroke"); st.Thickness = 3; st.Color = Color3.fromRGB(0, 70, 30); st.Parent = t
		local sub = Instance.new("TextLabel"); sub.Size = UDim2.fromScale(1, 0.32); sub.Position = UDim2.fromScale(0, 0.68)
		sub.BackgroundTransparency = 1; sub.TextScaled = true; sub.Font = Enum.Font.FredokaOne
		sub.Text = JACKPOT_LUCK .. "x LUCK for " .. JACKPOT_LUCK_TIME .. "s!"; sub.TextColor3 = Color3.fromRGB(255, 225, 60); sub.Parent = bb
		local st2 = Instance.new("UIStroke"); st2.Thickness = 2; st2.Color = Color3.fromRGB(90, 50, 0); st2.Parent = sub
		bb.Parent = head -- billboards attached straight to the head, like the height tag
	end
	-- stand still while dancing
	local oldSpeed, oldJump = hum.WalkSpeed, hum.JumpHeight
	hum.WalkSpeed = 0; hum.JumpHeight = 0
	-- the normal dance emote, taken from the character's own Animate script (default emote as a fallback)
	local danceTrack
	pcall(function()
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
		local animate = char:FindFirstChild("Animate")
		local folder = animate and animate:FindFirstChild("dance")
		local anim = folder and folder:FindFirstChildOfClass("Animation")
		if not anim then
			anim = Instance.new("Animation")
			anim.AnimationId = (hum.RigType == Enum.HumanoidRigType.R15) and "rbxassetid://507771019" or "rbxassetid://182435998"
		end
		danceTrack = animator:LoadAnimation(anim)
		danceTrack.Priority = Enum.AnimationPriority.Action
		danceTrack.Looped = true
		danceTrack:Play(0.2)
	end)
	task.delay(JACKPOT_TIME, function()
		if danceTrack then danceTrack:Stop(0.3) end
		if fx.Parent then fx:Destroy() end
		if bb and bb.Parent then bb:Destroy() end
		if hum.Parent then
			if hum.WalkSpeed == 0 then hum.WalkSpeed = oldSpeed end
			if hum.JumpHeight == 0 then hum.JumpHeight = oldJump end
		end
		char:SetAttribute("Jackpot", nil)
	end)
end

-- Gear modelled in Blender lives in ServerStorage.GearMeshes as MeshParts (BaseSize = size at character scale 1).
-- Returns the welded clone, or nil if the mesh is missing (the builder then falls back to the old block version).
local function meshGear(model, part, name, cf, s)
	local folder = game:GetService("ServerStorage"):FindFirstChild("GearMeshes")
	local t = folder and folder:FindFirstChild(name)
	if not t then return nil end
	local c = t:Clone()
	c.Size = (t:GetAttribute("BaseSize") or t.Size) * s
	c.CFrame = cf
	c.Anchored = false; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.Massless = true
	c.Parent = model
	local w = Instance.new("WeldConstraint"); w.Part0 = part; w.Part1 = c; w.Parent = c
	return c
end

local BUILDERS = {}
BUILDERS["Casino Box"] = function(m, torso, back, s, player)
	-- A chunky cartoon reel-drum slot machine: gold frame, round gold end caps, three real spinning reels.
	-- Machine space: front faces -Z, +Y up, units are studs at character size 1 (scaled by K).
	local RunService = game:GetService("RunService")
	local TS = game:GetService("TweenService")
	local GOLD, GOLD_DARK, RED = Color3.fromRGB(255, 196, 40), Color3.fromRGB(225, 145, 25), Color3.fromRGB(215, 35, 45)
	local C, A = CFrame.new, CFrame.Angles
	local K = 0.85 * s
	local cf0 = back * C(0, 0.3 * s, 0.75 * K + 0.05 * s) * A(0, math.pi, 0) -- front faces away from your back
	local function at(x, y, z) return cf0 * C(x * K, y * K, z * K) end
	local function piece(size, cf, color, mat, shape, name)
		local p = gp(m, torso, size * K, cf, color, mat or Enum.Material.SmoothPlastic, shape)
		if name then p.Name = name end
		return p
	end
	local function label(part, text, color, strokeColor)
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.LightInfluence = 0
		-- canvas 100px tall in the face's shape: scaled text tops out at 100px, so on the default 800x600 canvas the symbols were tiny
		g.CanvasSize = Vector2.new(math.max(20, math.floor(100 * part.Size.X / part.Size.Y)), 100); g.Parent = part
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextScaled = true
		t.Text = text; t.TextColor3 = color; t.Font = Enum.Font.FredokaOne; t.Parent = g
		-- thick dark outline on every symbol, like a cartoon sticker
		local st = Instance.new("UIStroke"); st.Thickness = 4; st.Color = strokeColor or Color3.fromRGB(45, 25, 10); st.LineJoinMode = Enum.LineJoinMode.Round; st.Parent = t
		return t
	end

	-- cabinet: red back box, fat gold top/bottom bars, round gold end caps with a red gem
	piece(Vector3.new(2.9, 1.45, 0.75), at(0, 0, 0.3), RED)
	piece(Vector3.new(3.05, 0.34, 1.3), at(0, 0.8, 0), GOLD)
	local bottom = piece(Vector3.new(3.05, 0.34, 1.3), at(0, -0.8, 0), GOLD)
	for _, sx in ipairs({ -1, 1 }) do
		piece(Vector3.new(0.42, 2.0, 2.0), at(sx * 1.55, 0, 0), GOLD, nil, Enum.PartType.Cylinder)
		piece(Vector3.new(0.46, 1.45, 1.45), at(sx * 1.57, 0, 0), GOLD_DARK, nil, Enum.PartType.Cylinder)
		piece(Vector3.new(0.36, 0.36, 0.36), at(sx * 1.8, 0, 0), RED, Enum.Material.Neon, Enum.PartType.Ball)
	end
	for _, dx in ipairs({ -0.43, 0.43 }) do
		piece(Vector3.new(0.09, 1.3, 1.1), at(dx, 0, -0.05), GOLD)
	end
	-- "BAR" plate on the bottom bar
	local plate = piece(Vector3.new(0.75, 0.24, 0.05), at(0, -0.8, -0.66), RED)
	label(plate, "BAR", Color3.new(1, 1, 1), Color3.fromRGB(90, 0, 0))
	-- light bulbs along the top bar (blink below; flash white on a jackpot)
	for i = -4, 4 do
		piece(Vector3.new(0.24, 0.24, 0.24), at(i * 0.3, 0.8, -0.66), GOLD, Enum.Material.Neon, Enum.PartType.Ball, "Light")
	end

	-- cartoon extras: a chunky "JACKPOT!" sign on top with stars, and a bold dark outline round the whole machine
	local sign = piece(Vector3.new(2.0, 0.62, 0.22), at(0, 1.32, -0.2), RED, nil, nil, "Marquee")
	piece(Vector3.new(2.16, 0.78, 0.18), at(0, 1.32, -0.12), GOLD)
	label(sign, "JACKPOT!", Color3.fromRGB(255, 225, 60), Color3.fromRGB(90, 10, 15))
	for _, sx in ipairs({ -1, 1 }) do
		local star = piece(Vector3.new(0.6, 0.6, 0.05), at(sx * 1.38, 1.4, -0.25), GOLD, nil, nil, "Star")
		star.Transparency = 1
		label(star, "★", Color3.fromRGB(255, 220, 40), Color3.fromRGB(120, 60, 0))
	end
	local outline = Instance.new("Highlight")
	outline.Name = "CartoonOutline"; outline.Adornee = m
	outline.FillTransparency = 1; outline.OutlineColor = Color3.fromRGB(40, 22, 10); outline.OutlineTransparency = 0
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = m

	-- three reels: each is a drum of 8 slats around a hub that really rotates
	local SYMBOLS = { "7", "🍒", "BAR", "🔔", "7", "💎", "🍒", "🍋" }
	local N = #SYMBOLS
	local STEP = 2 * math.pi / N
	local R = 0.6
	local slatH = 2 * R * math.tan(math.pi / N) + 0.03
	local reels = {}
	for i = 1, 3 do
		local hubCF = at((i - 2) * 0.86, 0, -0.02)
		local hub = Instance.new("Part")
		hub.Name = "ReelHub"; hub.Size = Vector3.new(0.1, 0.1, 0.1); hub.Transparency = 1; hub.CFrame = hubCF
		hub.Anchored = false; hub.CanCollide = false; hub.CanQuery = false; hub.CanTouch = false; hub.Massless = true; hub.Parent = m
		local w = Instance.new("Weld"); w.Part0 = torso; w.Part1 = hub; w.C0 = torso.CFrame:ToObjectSpace(hubCF); w.Parent = hub
		for k, sym in ipairs(SYMBOLS) do
			local slat = Instance.new("Part")
			slat.Name = "Reel"; slat.Size = Vector3.new(0.76, slatH, 0.06) * K
			slat.CFrame = hubCF * A((k - 1) * STEP, 0, 0) * C(0, 0, -R * K)
			slat.Color = Color3.fromRGB(255, 252, 240); slat.Material = Enum.Material.SmoothPlastic
			slat.Anchored = false; slat.CanCollide = false; slat.CanQuery = false; slat.CanTouch = false; slat.Massless = true
			slat.Parent = m
			local wc = Instance.new("WeldConstraint"); wc.Part0 = hub; wc.Part1 = slat; wc.Parent = slat
			if sym == "7" then label(slat, "7", Color3.fromRGB(235, 30, 45), Color3.fromRGB(120, 0, 10))
			elseif sym == "BAR" then label(slat, "BAR", Color3.fromRGB(30, 30, 30))
			else label(slat, sym, Color3.new(1, 1, 1)) end
		end
		-- start each reel showing a 7
		reels[i] = { weld = w, base = w.C0, theta = 0 }
	end

	-- pull lever on the right end (as you look at the machine)
	local pivot = piece(Vector3.new(0.1, 0.1, 0.1), at(-1.85, 0, 0), Color3.new(1, 1, 1), nil, nil, "LeverPivot")
	pivot.Transparency = 1
	local function leverPiece(size, color, mat, shape, up)
		local p = Instance.new("Part")
		if shape then p.Shape = shape end
		p.Size = size; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.Parent = m
		local w = Instance.new("Weld"); w.Part0 = pivot; w.Part1 = p; w.C0 = C(0, up, 0); w.Parent = p
		return w, up
	end
	local armW, armUp = leverPiece(Vector3.new(0.12, 1.1, 0.12) * K, GOLD, nil, nil, 0.55 * K)
	local ballW, ballUp = leverPiece(Vector3.new(0.42, 0.42, 0.42) * K, RED, nil, Enum.PartType.Ball, 1.15 * K)
	local function pullLever()
		for _, pair in ipairs({ { armW, armUp }, { ballW, ballUp } }) do
			local down = TS:Create(pair[1], TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { C0 = CFrame.Angles(-1.2, 0, 0) * C(0, pair[2], 0) })
			down:Play()
			down.Completed:Once(function()
				TS:Create(pair[1], TweenInfo.new(0.45, Enum.EasingStyle.Back), { C0 = C(0, pair[2], 0) }):Play()
			end)
		end
	end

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
	local burst = Instance.new("ParticleEmitter")
	burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"; burst.Color = ColorSequence.new(GOLD); burst.LightEmission = 1
	burst.Size = NumberSequence.new(0.6 * s, 0); burst.Lifetime = NumberRange.new(0.6, 1); burst.Speed = NumberRange.new(4 * s, 8 * s)
	burst.SpreadAngle = Vector2.new(180, 180); burst.Rate = 0; burst.Parent = bottom

	-- ROLL: every reel spins fast, then each one stops a little after the one before with a bouncy settle
	local spinning = false
	local function spin(fromRoll)
		if spinning or not m.Parent then return end
		spinning = true
		pullLever()
		-- JACKPOT_CHANCE (1%) of three 7s, but only on spins from rolling (idle spins never hit)
		local allSeven = fromRoll and math.random() < JACKPOT_CHANCE
		local final = {}
		for i = 1, 3 do final[i] = allSeven and ((math.random() < 0.5) and 1 or 5) or math.random(1, N) end
		if not allSeven and SYMBOLS[final[1]] == "7" and SYMBOLS[final[2]] == "7" and SYMBOLS[final[3]] == "7" then final[3] = 2 end
		local start = os.clock()
		local state = {}
		for i = 1, 3 do state[i] = { phase = "spin", stopAt = start + 0.6 + i * 0.45 } end
		local SPEED = 24 -- radians per second while spinning
		local done = false
		local conn
		conn = RunService.Heartbeat:Connect(function(dt)
			if not m.Parent then conn:Disconnect(); done = true; return end
			local now = os.clock()
			local finished = true
			for i, r in ipairs(reels) do
				local st = state[i]
				if st.phase == "spin" then
					r.theta -= SPEED * dt
					finished = false
					if now >= st.stopAt then
						-- the chosen slat faces front when theta = -(slot angle), modulo a full turn
						local target = -(final[i] - 1) * STEP
						local turn = 2 * math.pi
						target += turn * math.floor((r.theta - target) / turn)
						if r.theta - target < 1.2 then target -= turn end
						st.phase = "settle"; st.from = r.theta; st.to = target; st.t0 = now
					end
				elseif st.phase == "settle" then
					local f = math.min((now - st.t0) / 0.5, 1)
					local c1 = 1.9
					local e = 1 + (c1 + 1) * (f - 1) ^ 3 + c1 * (f - 1) ^ 2 -- ease out with a little bounce past the symbol
					r.theta = st.from + (st.to - st.from) * e
					if f >= 1 then st.phase = "done"; r.theta = st.to % (2 * math.pi) else finished = false end
				end
				r.weld.C0 = r.base * CFrame.Angles(r.theta, 0, 0)
			end
			if finished then conn:Disconnect(); done = true end
		end)
		while not done do task.wait(0.05) end
		if allSeven and m.Parent then
			jackpot = true
			burst:Emit(40)
			giveJackpotLuck(player)
			task.spawn(jackpotCelebrate, m.Parent)
			task.wait(2)
			jackpot = false
		end
		spinning = false
	end
	-- spin whenever you roll, and every few seconds while idle
	if player then
		local conn = player:GetAttributeChangedSignal("Rolls"):Connect(function() task.spawn(spin, true) end)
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

-- Luck Backpack: the model in ReplicatedStorage.GearModels.LuckBackpack (also shown in Max's shop), sized to the torso and
-- welded to your back, pocket facing out, with the shoulder straps coming over onto the chest
local function wearBackpack(modelName, m, torso, back, s)
	local models = game:GetService("ReplicatedStorage"):FindFirstChild("GearModels")
	local tmpl = models and models:FindFirstChild(modelName)
	if not tmpl then return end
	local g = tmpl:Clone()
	local k = torso.Size.X / 2
	pcall(function() g:ScaleTo(k) end)
	-- model -Z (pocket) faces away from your back; its +Z side (straps) sits on your back
	g:PivotTo(torso.CFrame * CFrame.new(0, torso.Size.Y * 0.02, torso.Size.Z / 2 + 0.35 * k) * CFrame.Angles(0, math.pi, 0))
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true
			local w = Instance.new("WeldConstraint"); w.Part0 = torso; w.Part1 = d; w.Parent = d
		end
	end
	g.Parent = m
	-- the straps continuing down your chest
	for _, sx in ipairs({ -1, 1 }) do
		gp(m, torso, Vector3.new(0.24 * k, torso.Size.Y * 0.95, 0.06), torso.CFrame * CFrame.new(sx * 0.42 * k, torso.Size.Y * 0.02, -torso.Size.Z / 2 - 0.03), Color3.fromRGB(52, 54, 60))
		gp(m, torso, Vector3.new(0.24 * k, 0.08, torso.Size.Z + 0.1), torso.CFrame * CFrame.new(sx * 0.42 * k, torso.Size.Y / 2 + 0.04, 0), Color3.fromRGB(52, 54, 60))
	end
end
BUILDERS["Luck Backpack"] = function(...) wearBackpack("LuckBackpack", ...) end
-- Frozen Backpack (5 Luck Backpacks): the icy model ReplicatedStorage.GearModels.FrozenBackpack, worn the same way
BUILDERS["Frozen Backpack"] = function(...) wearBackpack("FrozenBackpack", ...) end

-- Jackpot Gauntlet: the model in ReplicatedStorage.GearModels.JackpotGauntlet (also shown in Max's shop), fitted round
-- the right forearm with the slot-machine face pointing outward, every piece welded to the arm (no collisions, massless)
BUILDERS["Jackpot Gauntlet"] = function(m, hand, at, s)
	local models = game:GetService("ReplicatedStorage"):FindFirstChild("GearModels")
	local tmpl = models and models:FindFirstChild("JackpotGauntlet")
	if not tmpl then return end
	local char = hand.Parent
	local arm = char:FindFirstChild("RightLowerArm") or hand
	local g = tmpl:Clone()
	-- a little wider than the arm, so the arm is hidden inside it
	pcall(function() g:ScaleTo(math.max(arm.Size.X, arm.Size.Z) * 1.12 / 1.2) end)
	local down = (arm == hand) and -arm.Size.Y * 0.22 or -arm.Size.Y * 0.1 -- R6: on the lower part of the arm
	g:PivotTo(arm.CFrame * CFrame.new(0, down, 0) * CFrame.Angles(0, -math.pi / 2, 0)) -- face (-Z) -> the arm's outer side (+X)
	g:SetAttribute("Owner", m.Parent and game:GetService("Players"):GetPlayerFromCharacter(m.Parent) and game:GetService("Players"):GetPlayerFromCharacter(m.Parent).UserId or 0)
	game:GetService("CollectionService"):AddTag(g, "JackpotGauntlet")
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true
			local w = Instance.new("WeldConstraint"); w.Part0 = arm; w.Part1 = d; w.Parent = d
		end
	end
	g.Parent = m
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
	-- ScaleTo updates HipHeight, but the player's own client (which simulates their character) keeps using the old,
	-- shorter value until the property changes again, so you'd stand sunk into the floor. Nudge it so it's picked up.
	task.delay(0.25, function()
		if not hum.Parent then return end
		local hh = hum.HipHeight
		hum.HipHeight = hh + 0.001
		task.wait(0.1)
		if hum.Parent then hum.HipHeight = hh end
	end)
	-- big characters walk through lobby decorations (trees, lamps, signs...) instead of being pushed off course
	local group = (h.Scale >= 2) and "Giant" or "Default"
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then p.CollisionGroup = group end
	end
	hum.WalkSpeed = 16 * math.clamp(h.Scale ^ 0.5, 0.7, 1.8)
	-- keep the camera outside big characters
	player.CameraMaxZoomDistance = math.max(128, 14 * h.Scale)
	player.CameraMinZoomDistance = (h.Scale >= 1.5) and math.min(4 * h.Scale, player.CameraMaxZoomDistance - 1) or 0.5
	-- taller heights jump a little higher than normal (7.2), growing gently with size: no giant leaps
	-- (about 8 for Giant, 10 for Hercules, 10.4 for Skyscraper)
	hum.JumpPower = 50
	hum.JumpHeight = 7.2 * (1 + 0.12 * math.max(0, math.log(h.Scale, 2)))
	-- every height uses Roblox's smooth standard jump/fall (on giants, StarterPlayerScripts.GiantJumpFix
	-- removes the animation's sideways slide of the body, which scaled up into a big lurch)
	do
		local animate = char:FindFirstChild("Animate")
		local R15 = hum.RigType == Enum.HumanoidRigType.R15
		local ids = R15 and { jump = "507765000", fall = "507767968" } or { jump = "125750702", fall = "180436148" }
		for folderName, id in pairs(ids) do
			local f = animate and animate:FindFirstChild(folderName)
			if f then
				for _, a in ipairs(f:GetChildren()) do
					if a:IsA("Animation") then a.AnimationId = "http://www.roblox.com/asset/?id=" .. id end
				end
			end
		end
	end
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

---------------------------------------------------------------- potions (fishing items, used from Inventory > Items)
-- st.effects[kind] = the os.time() it runs out. The client shows the timers from the player attributes
-- PotionLuckEnds / PotionDoubleEnds (compare with workspace:GetServerTimeNow()).
local function effectLeft(st, kind)
	return math.max(0, ((st.effects or {})[kind] or 0) - os.time())
end
local LUCKY = Items.ByName["Lucky Potion"]
local function potionLuck(st)
	return effectLeft(st, "Luck") > 0 and (LUCKY and LUCKY.Mult or 2) or 1
end
showEffects = function(player, st)
	player:SetAttribute("PotionLuckEnds", effectLeft(st, "Luck") > 0 and st.effects.Luck or nil)
	player:SetAttribute("PotionDoubleEnds", effectLeft(st, "Double") > 0 and st.effects.Double or nil)
end
local ItemNoticeRE = folder:WaitForChild("ItemNotice")

---------------------------------------------------------------- stored copies (the Height Storage window)
-- st.inv[name] = how many of a height you have (crafting and Collections use this);
-- st.copies[name] = one record per stored copy: { id = unique number, r = the roll it came from, l = the luck it was
-- rolled with, t = os.time() it was rolled, k = true when locked, f = true when favourited }.
-- Older saves only had counts: those copies get records without roll info. Locked copies can't be removed or crafted.
syncCopies = function(st)
	st.copies = st.copies or {}
	st.nextId = st.nextId or 1
	for name in pairs(st.copies) do if not Heights.ByName[name] then st.copies[name] = nil end end
	for name, n in pairs(st.inv) do
		local list = st.copies[name] or {}
		st.copies[name] = list
		while #list < n do table.insert(list, 1, { id = st.nextId }); st.nextId += 1 end
		while #list > n do
			local idx
			for i, c in ipairs(list) do if not c.k then idx = i; break end end
			table.remove(list, idx or 1)
		end
	end
	for name, list in pairs(st.copies) do if not st.inv[name] or #list == 0 then st.copies[name] = nil end end
end
local function addCopy(st, name, luck)
	st.inv[name] = (st.inv[name] or 0) + 1
	st.copies = st.copies or {}
	st.nextId = st.nextId or 1
	local list = st.copies[name] or {}
	st.copies[name] = list
	local c = { id = st.nextId, r = st.rolls, l = math.floor((luck or 1) * 100 + 0.5) / 100, t = os.time() }
	st.nextId += 1
	table.insert(list, c)
	return c
end
local function unlockedCount(st, name)
	local n = 0
	for _, c in ipairs((st.copies or {})[name] or {}) do if not c.k then n += 1 end end
	return n
end
-- remove one copy: the one with this id, or else the newest unlocked one (oldest = true: the oldest unlocked)
local function removeCopy(st, name, id, oldest)
	local list = st.copies and st.copies[name]
	if not list then return false end
	local idx
	if id then
		for i, c in ipairs(list) do if c.id == id then idx = i; break end end
		if idx and list[idx].k then return false end
	elseif oldest then
		for i, c in ipairs(list) do if not c.k then idx = i; break end end
	else
		for i = #list, 1, -1 do if not list[i].k then idx = i; break end end
	end
	if not idx then return false end
	table.remove(list, idx)
	local n = (st.inv[name] or 0) - 1
	st.inv[name] = (n > 0) and n or nil
	if #list == 0 then st.copies[name] = nil end
	return true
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
		found = (data and data.found) or {}, -- every height this player has ever rolled (for Collections)
		items = (data and data.items) or {}, -- fishing catches: { [itemName] = count }
		effects = (data and data.effects) or {}, -- active potions: { Luck = os.time() it ends, Double = ... }
		copies = (data and data.copies) or {}, -- one record per stored height (see syncCopies)
		nextId = (data and data.nextId) or 1,
		coins = (data and data.coins) or 0, infCoins = (data and data.infCoins) or nil, -- (admin /coins: infinite coins) -- Coins (Qan's quest pays them)
		quest = data and data.quest or nil, -- Qan's fishing quest while you have it: { progress = catches so far }
		drills = (data and data.drills) or {}, -- Simon's quest: drill parts found { ["1"] = true, ... }
		unlocks = (data and data.unlocks) or {}, -- quest heights now in your rolls { Lagann = true }
		rods = (data and data.rods) or {}, -- fishing rods bought at Finn's Upgrades shop { ["Gilded Gold"] = true }
		rod = data and data.rod or nil, -- the rod you fish with (nil = Weathered Wood, the starter)
		playTime = (data and data.playTime) or 0, joinedClock = os.clock(), -- seconds played before this visit
		last = 0, pending = nil,
	}
	-- older saves: count what's in storage and the equipped height as found
	do
		local st0 = state[player]
		for name in pairs(st0.inv) do if Heights.ByName[name] then st0.found[name] = true end end
		st0.found[st0.equipped] = true
		st0.found.Average = true
		-- for the stats stone: play time so far (the client adds the time since JoinedAt)
		player:SetAttribute("PlayTimeBase", st0.playTime)
		player:SetAttribute("JoinedAt", workspace:GetServerTimeNow())
	end
	player:SetAttribute("Rolls", state[player].rolls)
	updateFoundStats(player)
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
	for name in pairs(state[player].items) do
		if not Items.ByName[name] then state[player].items[name] = nil end
	end
	showEffects(player, state[player])
	syncCopies(state[player])
	showCoinsAndQuest(player, state[player])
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

---------------------------------------------------------------- Jackpot Gauntlet: its reels spin on every roll
-- If they land 7-7-7, your NEXT roll gets x7 luck (once). The reels' look and animation are on the client
-- (StarterPlayerScripts.JackpotGauntletClient); the result is decided here.
local GAUNTLET_ODDS = 25   -- 1 in N chance of 7-7-7
local GAUNTLET_BOOST = 7   -- luck multiplier for the next roll after a 7-7-7
local GAUNTLET_SYMBOLS = { "7", "BAR", "$", "STAR", "GEM" }
local function spinGauntlet(player, st)
	if st.worn.Right ~= "Jackpot Gauntlet" then return end
	local hit = rng:NextInteger(1, GAUNTLET_ODDS) == 1
	local res
	if hit then
		res = { "7", "7", "7" }
	else
		repeat
			res = {}
			for i = 1, 3 do res[i] = GAUNTLET_SYMBOLS[rng:NextInteger(1, #GAUNTLET_SYMBOLS)] end
		until not (res[1] == "7" and res[2] == "7" and res[3] == "7")
	end
	if hit then
		st.gauntletBoost = GAUNTLET_BOOST
		player:SetAttribute("GauntletBoost", GAUNTLET_BOOST)
	end
	local char = player.Character
	local slot = char and char:FindFirstChild("Gear_Right")
	local g = slot and slot:FindFirstChild("JackpotGauntlet")
	if g then
		g:SetAttribute("Result", table.concat(res, ","))
		g:SetAttribute("Jackpot", hit)
		g:SetAttribute("SpinId", (g:GetAttribute("SpinId") or 0) + 1) -- clients animate the spin
	end
end

---------------------------------------------------------------- rolling + storage
---------------------------------------------------------------- Simon's questline, part 2: Gurren Lagann
-- After Lagann, Simon asks you to roll GURREN_ROLLS times and catch GURREN_FISH fish (counted from when you accept).
-- Saved in st.unlocks (GurrenStart = your roll count when you accepted, GurrenFish = catches since);
-- shown with the GurrenStarted / GurrenRolls / GurrenFish / GurrenUnlocked player attributes.
local GURREN_ROLLS, GURREN_FISH = 250, 25
local function gurrenProgress(st)
	local u = st.unlocks or {}
	if not u.GurrenStart then return 0, 0 end
	return math.clamp((st.rolls or 0) - u.GurrenStart, 0, GURREN_ROLLS), math.clamp(u.GurrenFish or 0, 0, GURREN_FISH)
end
---------------------------------------------------------------- Simon's questline, part 3: Arc Gurren Lagann
-- After Gurren Lagann, Simon asks you to roll ARC_ROLLS times and catch ARC_FISH fish (counted from when you accept).
-- Saved in st.unlocks (ArcStart = your roll count when you accepted, ArcFish = catches since, ["Arc Gurren Lagann"]);
-- shown with the ArcStarted / ArcRolls / ArcFish / ArcRollGoal / ArcFishGoal / ArcUnlocked player attributes.
local ARC_ROLLS, ARC_FISH = 750, 50
local function arcProgress(st)
	local u = st.unlocks or {}
	if not u.ArcStart then return 0, 0 end
	return math.clamp((st.rolls or 0) - u.ArcStart, 0, ARC_ROLLS), math.clamp(u.ArcFish or 0, 0, ARC_FISH)
end
local function showArc(player, st)
	local u = st.unlocks or {}
	local r, f = arcProgress(st)
	player:SetAttribute("ArcStarted", u.ArcStart ~= nil)
	player:SetAttribute("ArcRolls", r); player:SetAttribute("ArcFish", f)
	player:SetAttribute("ArcRollGoal", ARC_ROLLS); player:SetAttribute("ArcFishGoal", ARC_FISH)
	player:SetAttribute("ArcUnlocked", u["Arc Gurren Lagann"] == true)
end
local function showGurren(player, st)
	local u = st.unlocks or {}
	local r, f = gurrenProgress(st)
	player:SetAttribute("GurrenStarted", u.GurrenStart ~= nil)
	player:SetAttribute("GurrenRolls", r); player:SetAttribute("GurrenFish", f)
	player:SetAttribute("GurrenRollGoal", GURREN_ROLLS); player:SetAttribute("GurrenFishGoal", GURREN_FISH)
	player:SetAttribute("GurrenUnlocked", u["Gurren Lagann"] == true)
end

---------------------------------------------------------------- storage space (how many heights you can keep)
-- You start with STORAGE_START spaces; every roll needs one free. Buy STORAGE_STEP more at a time with coins (the
-- price goes up each time: STORAGE_COST + STORAGE_COST_UP per space bought before). Saved in st.unlocks.StorageCap.
-- Saves from before the limit keep everything: their limit starts at what they had, rounded up to the next STEP.
-- Player attributes for the storage window: StorageUsed, StorageCap, StorageCost.
local STORAGE_START, STORAGE_STEP = 100, 50
local STORAGE_COST, STORAGE_COST_UP = 250, 150
local function storageUsed(st)
	local n = 0
	for _, c in pairs(st.inv or {}) do n += c end
	return n
end
local function storageCap(st)
	st.unlocks = st.unlocks or {}
	if not st.unlocks.StorageCap then
		st.unlocks.StorageCap = math.max(STORAGE_START, math.ceil(storageUsed(st) / STORAGE_STEP) * STORAGE_STEP)
	end
	return st.unlocks.StorageCap
end
local function storageCost(st)
	local bought = math.max(0, math.floor((storageCap(st) - STORAGE_START) / STORAGE_STEP))
	return STORAGE_COST + STORAGE_COST_UP * bought
end
local function showStorage(player, st)
	player:SetAttribute("StorageUsed", storageUsed(st))
	player:SetAttribute("StorageCap", storageCap(st))
	player:SetAttribute("StorageCost", storageCost(st))
end
task.spawn(function() -- (kept up to date: rolls, removals, crafting, gifts all change it)
	while true do
		for p, st in pairs(state) do if p.Parent then pcall(showStorage, p, st) end end
		task.wait(1)
	end
end)
local fullNotice = {}
local BuyStorageRF = folder:FindFirstChild("BuyStorage") or Instance.new("RemoteFunction")
BuyStorageRF.Name = "BuyStorage"; BuyStorageRF.Parent = folder
BuyStorageRF.OnServerInvoke = function(player)
	local st = state[player]
	if not st then return false, "" end
	local cost = storageCost(st)
	if not st.infCoins then
		if (st.coins or 0) < cost then return false, "You need " .. (cost - (st.coins or 0)) .. " more coins" end
		st.coins -= cost
	end
	st.unlocks.StorageCap = storageCap(st) + STORAGE_STEP
	showCoinsAndQuest(player, st)
	showStorage(player, st)
	task.spawn(save, player)
	return true, "+" .. STORAGE_STEP .. " storage space"
end
Players.PlayerRemoving:Connect(function(p) fullNotice[p] = nil end)

RollRF.OnServerInvoke = function(player)
	local st = state[player]
	if not st then return nil end
	local now = os.clock()
	if now - st.last < Heights.RollCooldown * 0.9 then return nil end
	-- storage full: no roll (a message at most every 4 seconds, so Auto roll doesn't spam it)
	if storageUsed(st) >= storageCap(st) then
		showStorage(player, st)
		if not fullNotice[player] or now - fullNotice[player] > 4 then
			fullNotice[player] = now
			local notify = folder:FindFirstChild("Notify")
			if notify then notify:FireClient(player, string.format("Your storage is full (%d/%d)! Delete some heights or buy more space in Heights.", storageUsed(st), storageCap(st))) end
		end
		return nil
	end
	if player.Character and player.Character:FindFirstChild("Fishing Rod") then return nil end -- (no rolling while fishing)
	st.last = now
	player:SetAttribute("RollingUntil", workspace:GetServerTimeNow() + Heights.RollCooldown) -- (FishingServer: no fishing mid-roll)
	st.rolls += 1
	player:SetAttribute("Rolls", st.rolls)
	local lucky = st.rolls % Heights.LuckyEvery == 0
	local luck = (lucky and Heights.LuckyMultiplier or 1) * gearLuck(st) * jackpotLuck(player) * potionLuck(st)
	-- a 7-7-7 on the Jackpot Gauntlet last roll: x7 luck for this roll only
	if st.gauntletBoost then
		luck *= st.gauntletBoost
		st.gauntletBoost = nil
		player:SetAttribute("GauntletBoost", nil)
	end
	local h = Heights.Roll(luck, rng, st.unlocks)
	spinGauntlet(player, st)
	-- admin /roll <height>: the next roll lands on the chosen height
	if st.forced and Heights.ByName[st.forced] then
		h = Heights.ByName[st.forced]
		st.forced = nil
	end
	-- 2x Roll Potion: roll a second time; both go into storage, the better one is the result you see
	if effectLeft(st, "Double") > 0 then
		local h2 = Heights.Roll(luck, rng, st.unlocks)
		if h2.Index > h.Index then h, h2 = h2, h end
		addCopy(st, h2.Name, luck)
		st.found[h2.Name] = true
		ItemNoticeRE:FireClient(player, "2x Roll: you also got " .. h2.Name .. "!", Color3.fromRGB(95, 150, 255))
	end
	st.pending = h.Name
	st.pendingId = addCopy(st, h.Name, luck).id -- every roll goes into storage (Delete removes it)
	st.found[h.Name] = true -- and is remembered forever in Collections
	updateFoundStats(player)
	if st.found.Atomic then player:SetAttribute("HasAtomic", true) end
	if h.Name == "Atomic" then -- rolled Atomic: a white arrow to Simon's hole until you next talk to him (saved)
		st.unlocks = st.unlocks or {}; st.unlocks.AtomicArrow = true
		player:SetAttribute("AtomicArrow", true)
	end
	if st.unlocks and st.unlocks.GurrenStart then showGurren(player, st) end
	if st.unlocks and st.unlocks.ArcStart then showArc(player, st) end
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
		removeCopy(st, st.pending, st.pendingId)
		st.pending = nil
	end
end)

---------------------------------------------------------------- stats stone: luck
task.spawn(function()
	while true do
		for p, st in pairs(state) do
			local ok, l = pcall(function() return gearLuck(st) * jackpotLuck(p) * (st.gauntletBoost or 1) * potionLuck(st) end)
			if ok then p:SetAttribute("Luck", math.floor(l * 100 + 0.5) / 100) end
			pcall(showEffects, p, st) -- clears a potion's timer once it runs out
		end
		task.wait(2)
	end
end)

---------------------------------------------------------------- collections
-- the heights you've ever rolled (found), how many of each are in storage, and what's equipped
folder:WaitForChild("GetCollection").OnServerInvoke = function(player)
	local st = state[player]
	if not st then return nil end
	return { found = st.found, inv = st.inv, equipped = st.equipped }
end

-- Collections 3D preview: a plain slate-blue mannequin (Roblox's default blocky body - no clothes, accessories or
-- face) wearing a found height's real aura, standing on your own showroom spot far off the map
-- (Workspace.CollectionPreviews.HeightPreview_<UserId>; the spot is worked out from your UserId the same way
-- CollectionsClient does). locked = true builds the mannequin without an aura (the client shows it as a dark
-- silhouette for heights you haven't found). Called with nil to remove the preview.
local MANNEQUIN = Color3.fromRGB(66, 76, 100)
local function buildMannequin(player)
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor, desc.TorsoColor = MANNEQUIN, MANNEQUIN
	desc.LeftArmColor, desc.RightArmColor, desc.LeftLegColor, desc.RightLegColor = MANNEQUIN, MANNEQUIN, MANNEQUIN, MANNEQUIN
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local rig = hum and hum.RigType or Enum.HumanoidRigType.R15
	local ok, m = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, rig) end)
	if not ok or not m then return nil end
	for _, d in ipairs(m:GetDescendants()) do
		-- no face, clothes or hats; and no HumanoidDescription, which would put the face back on when it's re-applied
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Decal") or d:IsA("Sound") or d:IsA("Clothing") or d:IsA("ShirtGraphic") or d:IsA("Accessory")
			or d:IsA("HumanoidDescription") or d:IsA("FaceControls") or d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Color = MANNEQUIN; d.Material = Enum.Material.SmoothPlastic
			-- the default head is a "dynamic head" with the face painted into its texture: clear it
			if d:IsA("MeshPart") then pcall(function() d.TextureID = "" end) end
			d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
		end
	end
	return m
end

folder:WaitForChild("BuildPreview").OnServerInvoke = function(player, name, locked)
	local st = state[player]
	if not st then return false end
	local previews = workspace:FindFirstChild("CollectionPreviews")
	if not previews then previews = Instance.new("Folder"); previews.Name = "CollectionPreviews"; previews.Parent = workspace end
	local old = previews:FindFirstChild("HeightPreview_" .. player.UserId); if old then old:Destroy() end
	local h = Heights.ByName[name or ""]
	if not h then return false end
	locked = locked == true or not st.found[h.Name] -- no aura for heights you haven't found
	local now = os.clock()
	if st.lastPreview and now - st.lastPreview < 0.2 then return false end
	st.lastPreview = now
	local clone = buildMannequin(player)
	if not clone or not clone:FindFirstChild("HumanoidRootPart") then return false end
	clone.Name = "HeightPreview_" .. player.UserId
	clone:PivotTo(CFrame.new(-9000 - (math.abs(player.UserId) % 97) * 350, 905, -9000))
	clone.HumanoidRootPart.Anchored = true
	local hum = clone:FindFirstChildOfClass("Humanoid")
	if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	clone:SetAttribute("Height", h.Name)
	clone:SetAttribute("Locked", locked)
	-- Streaming only sends parts near your character; this one always streams to its owner (and nobody else)
	clone.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	clone.Parent = previews
	pcall(function() clone:AddPersistentPlayer(player) end)
	if not locked then Auras.Apply(clone, h, {}) end
	-- (just in case anything adds a face back once it's in the world)
	clone.DescendantAdded:Connect(function(d) if d:IsA("Decal") and d.Parent and d.Parent.Name == "Head" then d:Destroy() end end)
	for _, d in ipairs(clone:GetDescendants()) do if d:IsA("Decal") then d:Destroy() end end
	return true
end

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
	if st.gear[g.Name] and not g.Stack then return false, "You already own this" end
	if not Gear.CanCraft(g, st.inv, st.gear) then return false, "Not enough ingredients yet" end
	syncCopies(st)
	for _, r in ipairs(g.Recipe) do
		if not r.Gear and unlockedCount(st, r[1]) < r[2] then return false, "Some of your " .. r[1] .. " are locked" end
	end
	local unworn = false
	for _, r in ipairs(g.Recipe) do
		if r.Gear then
			-- gear used up (e.g. 5 Luck Backpacks): take them off you if none are left
			local left = Gear.Count(st.gear, r[1]) - r[2]
			st.gear[r[1]] = (left > 0) and left or nil
			if left <= 0 then
				for slot, worn in pairs(st.worn) do if worn == r[1] then st.worn[slot] = nil; unworn = true end end
			end
		else
			for _ = 1, r[2] do removeCopy(st, r[1], nil, true) end
		end
	end
	st.gear[g.Name] = g.Stack and (Gear.Count(st.gear, g.Name) + 1) or true
	if unworn then applyGear(player) end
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
	return { inv = st.inv, owned = st.gear, worn = st.worn, height = st.equipped, luck = Gear.TotalLuck(st.worn), items = st.items }
end

-- the Height Storage window: every stored copy with its record
folder:WaitForChild("GetStorage").OnServerInvoke = function(player)
	local st = state[player]
	if not st then return nil end
	syncCopies(st)
	return { copies = st.copies, equipped = st.equipped, rolls = st.rolls }
end
-- equip / remove / lock / favourite one stored copy (by its id)
local lastAction = {}
folder:WaitForChild("StorageAction").OnServerInvoke = function(player, action, name, id)
	local st = state[player]
	local h = Heights.ByName[name or ""]
	if not st or not h or type(id) ~= "number" then return false, "Nothing selected" end
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < 0.15 then return false, "" end
	lastAction[player] = now
	local c
	for _, x in ipairs((st.copies or {})[h.Name] or {}) do if x.id == id then c = x; break end end
	if not c then return false, "That height isn't in your storage" end
	if action == "equip" then
		if st.equipped == h.Name then return false, "Already equipped" end
		st.equipped = h.Name
		applyHeight(player)
		return true, "Equipped " .. h.Name
	elseif action == "remove" then
		if c.k then return false, "Unlock it first" end
		removeCopy(st, h.Name, id)
		return true, "Removed " .. h.Name
	elseif action == "lock" then
		c.k = (not c.k) or nil
		return true, c.k and "Locked" or "Unlocked"
	elseif action == "fav" then
		c.f = (not c.f) or nil
		return true, c.f and "Added to favourites" or "Removed from favourites"
	end
	return false, "Unknown action"
end
Players.PlayerRemoving:Connect(function(p) lastAction[p] = nil end)

-- use an item from Inventory > Items (potions); using one that's already active adds its time on top
folder:WaitForChild("UseItem").OnServerInvoke = function(player, name)
	local st = state[player]
	local it = Items.ByName[name or ""]
	if not st or not it then return false, "Unknown item" end
	if (st.items[it.Name] or 0) < 1 then return false, "You don't have any" end
	if not it.Use then return false, "You can't use that" end
	local n = st.items[it.Name] - 1
	st.items[it.Name] = (n > 0) and n or nil
	st.effects[it.Use] = math.max(os.time(), st.effects[it.Use] or 0) + it.Duration
	showEffects(player, st)
	task.spawn(save, player)
	return true, it.Name .. " active!"
end

---------------------------------------------------------------- Coins + Qan's fishing quest
-- Talk to Qan -> he gives you his next quest from HeightRNG.QanQuests (catch N things, or N of certain fish); bring
-- them in and he pays its reward, then has the next one (after the last, it starts again). Your place in the chain is
-- saved in st.unlocks.QanStep. Player attributes for the HUD: Coins, QuestProgress (nil = no quest), QuestGoal,
-- QuestStep (which quest), QuestName.
local QanQuests = require(folder:WaitForChild("QanQuests"))
local function qanQuest(st)
	local idx = (st.quest and st.quest.step) or (st.unlocks and st.unlocks.QanStep) or 1
	if not QanQuests[idx] then idx = 1 end
	return QanQuests[idx], idx
end
local QUEST_GOAL = QanQuests[1].Goal -- (kept for anything that reads it)
showCoinsAndQuest = function(player, st)
	local q, idx = qanQuest(st)
	player:SetAttribute("Coins", st.infCoins and 999999999 or (st.coins or 0))
	player:SetAttribute("InfiniteCoins", st.infCoins == true or nil)
	player:SetAttribute("QuestGoal", q.Goal)
	player:SetAttribute("QuestStep", idx)
	player:SetAttribute("QuestName", q.Name)
	player:SetAttribute("QuestProgress", st.quest and st.quest.progress or nil)
end
local questBusy = {}
folder:WaitForChild("QuestAction").OnServerInvoke = function(player, action)
	local st = state[player]
	if not st or questBusy[player] then return false, "" end
	questBusy[player] = true -- (one request at a time: a double click can't claim twice)
	local ok, msg = false, "Unknown action"
	if action == "accept" then
		if st.quest then ok, msg = false, "You already have this quest"
		else
			local _, idx = qanQuest(st)
			st.quest = { progress = 0, step = idx }; ok, msg = true, "Quest accepted"
		end
	elseif action == "claim" then
		if not st.quest then ok, msg = false, "You don't have a quest"
		else
			local q, idx = qanQuest(st)
			if st.quest.progress < q.Goal then ok, msg = false, "Not done yet"
			else
				st.quest = nil
				st.unlocks = st.unlocks or {}
				st.unlocks.QanStep = (idx % #QanQuests) + 1 -- (the next one; after the last, back to the first)
				st.coins = (st.coins or 0) + q.Reward
				ok, msg = true, "+" .. q.Reward .. " Coins"
				task.spawn(save, player)
			end
		end
	end
	showCoinsAndQuest(player, st)
	questBusy[player] = nil
	return ok, msg
end
Players.PlayerRemoving:Connect(function(p) questBusy[p] = nil end)
-- server-only: FishingServer calls this on every catch (counts towards the quest)
local fishCaught = Instance.new("BindableFunction")
fishCaught.Name = "FishCaught"
fishCaught.OnInvoke = function(player, itemName)
	local st = state[player]
	if st and st.quest then
		local q = qanQuest(st)
		local counts = not q.Match or (itemName and table.find(q.Match, itemName) ~= nil)
		if counts and st.quest.progress < q.Goal then
			st.quest.progress += 1
			showCoinsAndQuest(player, st)
		end
	end
	-- Simon's Gurren Lagann quest counts catches too
	if st and st.unlocks and st.unlocks.GurrenStart and not st.unlocks["Gurren Lagann"] then
		st.unlocks.GurrenFish = (st.unlocks.GurrenFish or 0) + 1
		showGurren(player, st)
	end
	-- and so does part 3 (Arc Gurren Lagann)
	if st and st.unlocks and st.unlocks.ArcStart and not st.unlocks["Arc Gurren Lagann"] then
		st.unlocks.ArcFish = (st.unlocks.ArcFish or 0) + 1
		showArc(player, st)
	end
	return true
end
fishCaught.Parent = script
-- admin / testing: give coins
local adminCoins = Instance.new("BindableFunction")
adminCoins.Name = "AdminGiveCoins"
adminCoins.OnInvoke = function(player, n)
	local st = state[player]
	if not st then return false end
	st.coins = (st.coins or 0) + (n or 0)
	showCoinsAndQuest(player, st)
	return true
end
adminCoins.Parent = script

-- server-only: FishingServer gives a caught item with this
local giveItem = Instance.new("BindableFunction")
giveItem.Name = "GiveItem"
giveItem.OnInvoke = function(player, name, count)
	local st = state[player]
	local it = Items.ByName[name or ""]
	if not st or not it then return false end
	st.items[it.Name] = (st.items[it.Name] or 0) + (count or 1)
	return true
end
giveItem.Parent = script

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
	if all then
		while removeCopy(st, name) do end
	else
		removeCopy(st, name)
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
	-- tall players can't reach the door prompt, so they get a button (RocketPromptClient); checked here: next to the shop
	local RequestShop = folder:FindFirstChild("RequestShop") or Instance.new("RemoteEvent")
	RequestShop.Name = "RequestShop"; RequestShop.Parent = folder
	RequestShop.OnServerEvent:Connect(function(player)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp or not shop then return end
		local c = shop:GetPivot().Position
		local ext = char:GetExtentsSize()
		local flat = Vector3.new(hrp.Position.X - c.X, 0, hrp.Position.Z - c.Z).Magnitude
		if flat <= 22 + math.max(ext.X, ext.Z) / 2 then OpenShopRE:FireClient(player) end -- (a little more than the client's 16, for movement)
	end)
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

-- admin / testing (server-only BindableFunction, players can't call it): give a gear and put it on
local adminGear = Instance.new("BindableFunction")
adminGear.Name = "AdminGiveGear"
adminGear.OnInvoke = function(player, name)
	local st = state[player]
	local g = Gear.ByName[name or ""]
	if not st or not g then return false end
	st.gear[g.Name] = true
	st.worn[g.Slot] = g.Name
	applyGear(player)
	return true
end
adminGear.Parent = script

local adminGive = Instance.new("BindableFunction")
adminGive.Name = "AdminGiveHeights"
adminGive.OnInvoke = function(player, name, count)
	local st = state[player]
	if not st or not Heights.ByName[name] then return false end
	for _ = 1, (count or 1) do addCopy(st, name, 1) end
	return true
end
adminGive.Parent = script
-- /giveheight: give someone a height properly - copies in their inventory, found in Collections, equipped, saved
local adminGrant = Instance.new("BindableFunction")
adminGrant.Name = "AdminGrantHeight"
adminGrant.OnInvoke = function(player, name, count, equip)
	local st = state[player]
	local h = Heights.ByName[name]
	if not st or not h then return false end
	for _ = 1, math.clamp(count or 1, 1, 100) do addCopy(st, h.Name, 1) end
	st.found[h.Name] = true
	updateFoundStats(player)
	syncCopies(st)
	if equip ~= false then
		st.equipped = h.Name
		st.pending = nil
		applyHeight(player)
	end
	task.spawn(save, player)
	return true
end
adminGrant.Parent = script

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

-- /jackpot: play the jackpot celebration (aura + dance) right now
local adminJackpot = Instance.new("BindableFunction")
adminJackpot.Name = "AdminJackpot"
adminJackpot.OnInvoke = function(player)
	if not player.Character then return false end
	giveJackpotLuck(player)
	task.spawn(jackpotCelebrate, player.Character)
	return true
end
adminJackpot.Parent = script

-- /coins: infinite coins (saved; /coins again turns it off)
local adminInf = Instance.new("BindableFunction")
adminInf.Name = "AdminInfiniteCoins"
adminInf.OnInvoke = function(player, on)
	local st = state[player]
	if not st then return nil end
	if on == nil then on = not st.infCoins end
	st.infCoins = on or nil
	showCoinsAndQuest(player, st)
	task.spawn(save, player)
	return st.infCoins == true
end
adminInf.Parent = script

-- /all: one of every height in storage (found in Collections, Lagann unlocked) + infinite coins
local adminAll = Instance.new("BindableFunction")
adminAll.Name = "AdminGiveAll"
adminAll.OnInvoke = function(player)
	local st = state[player]
	if not st then return false end
	for _, h in ipairs(Heights.List) do
		if (st.inv[h.Name] or 0) < 1 then addCopy(st, h.Name, 1) end
		st.found[h.Name] = true
	end
	st.unlocks = st.unlocks or {}
	st.unlocks.Lagann = true
	st.unlocks["Gurren Lagann"] = true
	st.unlocks["Arc Gurren Lagann"] = true
	showArc(player, st)
	player:SetAttribute("LagannUnlocked", true)
	player:SetAttribute("HasAtomic", true)
	showGurren(player, st)
	updateFoundStats(player)
	st.infCoins = true
	showCoinsAndQuest(player, st)
	task.spawn(save, player)
	return #Heights.List
end
adminAll.Parent = script

folder:WaitForChild("IntroDone").OnServerEvent:Connect(function(player)
	local st = state[player]
	if st and not st.seenIntro then
		st.seenIntro = true
		task.spawn(save, player)
	end
end)

---------------------------------------------------------------- first-join tutorial (StarterPlayerScripts.TutorialClient)
-- Shown once to brand-new players, after the intro. Finished or skipped = saved (st.unlocks.Tutorial). Players who'd
-- already seen the intro before the tutorial existed are counted as done. The client reads the "TutorialDone" attribute.
do
	local TutorialRE = folder:FindFirstChild("TutorialDone") or Instance.new("RemoteEvent")
	TutorialRE.Name = "TutorialDone"; TutorialRE.Parent = folder
	TutorialRE.OnServerEvent:Connect(function(player)
		local st = state[player]
		if not st then return end
		st.unlocks = st.unlocks or {}
		if not st.unlocks.Tutorial then st.unlocks.Tutorial = true; task.spawn(save, player) end
		player:SetAttribute("TutorialDone", true)
	end)
	local function onPlayer(player)
		task.spawn(function()
			for _ = 1, 80 do
				local st = state[player]
				if st then
					st.unlocks = st.unlocks or {}
					if st.seenIntro and not st.unlocks.Tutorial then st.unlocks.Tutorial = true end -- (an existing player)
					player:SetAttribute("TutorialDone", st.unlocks.Tutorial == true)
					return
				end
				task.wait(0.25)
			end
		end)
	end
	game:GetService("Players").PlayerAdded:Connect(onPlayer)
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do onPlayer(p) end
end

---------------------------------------------------------------- Simon's Lagann quest (ServerScriptService.LagannQuest)
-- Drill parts found and the Lagann unlock live in the save; LagannQuest reads and changes them through this bridge.
do
	local bridge = script:FindFirstChild("LagannQuestBridge") or Instance.new("BindableFunction")
	bridge.Name = "LagannQuestBridge"; bridge.Parent = script
	bridge.OnInvoke = function(player, action, arg)
		local st = state[player]
		if not st then return nil end
		st.drills = st.drills or {}; st.unlocks = st.unlocks or {}
		if action == "collect" and arg then st.drills[tostring(arg)] = true end
		if action == "unlock" then st.unlocks.Lagann = true end
		if action == "start" then st.unlocks.LagannStarted = true end
		if action == "atomicSeen" then st.unlocks.AtomicArrow = nil end -- (talked to Simon: the white arrow goes)
		player:SetAttribute("AtomicArrow", st.unlocks.AtomicArrow == true)
		if action == "startGurren" and st.unlocks.Lagann and not st.unlocks.GurrenStart then
			st.unlocks.GurrenStart = st.rolls or 0; st.unlocks.GurrenFish = 0; task.spawn(save, player)
		end
		local gr, gf = gurrenProgress(st)
		if action == "unlockGurren" and st.unlocks.GurrenStart and gr >= GURREN_ROLLS and gf >= GURREN_FISH then
			st.unlocks["Gurren Lagann"] = true; task.spawn(save, player)
		end
		if action == "startArc" and st.unlocks["Gurren Lagann"] and not st.unlocks.ArcStart then
			st.unlocks.ArcStart = st.rolls or 0; st.unlocks.ArcFish = 0; task.spawn(save, player)
		end
		local ar, af = arcProgress(st)
		if action == "unlockArc" and st.unlocks.ArcStart and ar >= ARC_ROLLS and af >= ARC_FISH then
			st.unlocks["Arc Gurren Lagann"] = true; task.spawn(save, player)
		end
		showArc(player, st)
		if st.found.Atomic then player:SetAttribute("HasAtomic", true) end
		showGurren(player, st) -- (talked to Simon: the drill parts show up, and stay shown after rejoining)
		local ids, n = {}, 0
		for k in pairs(st.drills) do n += 1; table.insert(ids, k) end
		player:SetAttribute("LagannParts", table.concat(ids, ","))
		player:SetAttribute("LagannUnlocked", st.unlocks.Lagann == true)
		if st.unlocks.LagannStarted then player:SetAttribute("LagannStarted", true) end
		return { found = n, unlocked = st.unlocks.Lagann == true, atomic = st.found.Atomic == true, gurren = st.unlocks["Gurren Lagann"] == true,
			gStarted = st.unlocks.GurrenStart ~= nil, gRolls = gr, gFish = gf, gRollGoal = GURREN_ROLLS, gFishGoal = GURREN_FISH,
			arc = st.unlocks["Arc Gurren Lagann"] == true, aStarted = st.unlocks.ArcStart ~= nil, aRolls = ar, aFish = af,
			aRollGoal = ARC_ROLLS, aFishGoal = ARC_FISH }
	end
end

---------------------------------------------------------------- Finn's Upgrades shop (fishing rods + selling catches)
-- Buy rods with coins (free with admin infinite coins), equip the one you fish with,
-- and sell Fish / Old Boots for coins. The client is StarterGui.UpgradesUI; FishingServer reads the "Rod" attribute.
do
	local Rods = require(folder:WaitForChild("Rods"))
	local UpgradesRF = folder:FindFirstChild("Upgrades") or Instance.new("RemoteFunction")
	UpgradesRF.Name = "Upgrades"; UpgradesRF.Parent = folder
	local OpenUpgrades = folder:FindFirstChild("OpenUpgrades") or Instance.new("RemoteEvent")
	OpenUpgrades.Name = "OpenUpgrades"; OpenUpgrades.Parent = folder

	local function showRod(player, st)
		st.rod = Rods.Migrate(st.rods, st.rod) -- (saves from before the voxel rods: old names -> new ones)
		local r = Rods.ByName[st.rod or ""]
		if not r or not (r.Starter or st.rods[r.Name]) then st.rod = nil; r = Rods.Starter end
		player:SetAttribute("Rod", r.Name)
	end
	local function view(st)
		return { inv = st.inv, items = st.items, coins = st.coins or 0, infCoins = st.infCoins == true, rods = st.rods, rod = (Rods.ByName[st.rod or ""] or Rods.Starter).Name }
	end

	UpgradesRF.OnServerInvoke = function(player, action, name, count)
		local st = state[player]
		if not st then return false, "Still loading..." end
		st.rods = st.rods or {}
		if action == "get" then return true, view(st) end
		if action == "buy" then
			local r = Rods.ByName[name or ""]
			if not r or r.Starter then return false, "You can't buy that" end
			if st.rods[r.Name] then return false, "You already own it" end
			if not st.infCoins then
				if (st.coins or 0) < r.Cost then return false, string.format("You need %d more coins", r.Cost - (st.coins or 0)) end
				st.coins -= r.Cost
			end
			showCoinsAndQuest(player, st)
			st.rods[r.Name] = true
			st.rod = r.Name -- (put it straight in your hands)
			showRod(player, st)
			task.spawn(save, player)
			return true, view(st), "Bought the " .. r.Name .. "!"
		end
		if action == "equip" then
			local r = Rods.ByName[name or ""]
			if not r or not (r.Starter or st.rods[r.Name]) then return false, "You don't own that rod" end
			st.rod = (not r.Starter) and r.Name or nil
			showRod(player, st)
			return true, view(st), "Now fishing with the " .. r.Name
		end
		if action == "sell" then
			local price = Rods.SellPrice[name or ""]
			if not price then return false, "Finn doesn't buy that" end
			local have = st.items[name] or 0
			local n = math.clamp(math.floor(tonumber(count) or 1), 1, have)
			if have < 1 then return false, "You don't have any" end
			st.items[name] = (have - n > 0) and (have - n) or nil
			st.coins = (st.coins or 0) + n * price
			showCoinsAndQuest(player, st)
			task.spawn(save, player)
			return true, view(st), string.format("Sold %d %s for %d coins", n, name, n * price)
		end
		return false, "?"
	end

	-- the "Rod" attribute for everyone (once their save has loaded)
	local function onPlayer(player)
		task.spawn(function()
			for _ = 1, 40 do
				local st = state[player]
				if st then st.rods = st.rods or {}; showRod(player, st); return end
				task.wait(0.25)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end

	-- talking to Finn opens the shop
	task.spawn(function()
		local finn = workspace:WaitForChild("Lobby"):WaitForChild("UpgradesShop", 30)
		local prompt = finn and finn:FindFirstChild("UpgradesPrompt", true)
		if prompt then prompt.Triggered:Connect(function(player) OpenUpgrades:FireClient(player) end) end
	end)
end
