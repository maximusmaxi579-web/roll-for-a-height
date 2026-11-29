-- Collections: a book button under Settings opens "Height Collections" - every height in the game, from the most
-- common to the rarest. Heights you have rolled at least once show in their own colour/font (Heights.Style, the
-- same look as the HUD); the rest say "Locked". Pick one to see your avatar on a white showroom stage wearing that
-- height's real aura (particles, shield, rings...), with its name, odds, height, a description, and (for heights
-- with a cutscene) a "Replay Cutscene" button. Light theme: white panels, black text and borders.
-- Data: ReplicatedStorage.HeightRNG.GetCollection (every height you've ever rolled).
-- Preview: ReplicatedStorage.HeightRNG.BuildPreview - the server builds a copy of your avatar with the aura into
-- your PlayerGui (only you receive it) and this script moves it onto the stage, far away from the map.
-- Replays: fires PlayerGui.HeightRollUI.ReplayCutscene (handled by RollClient).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local GetCollection = folder:WaitForChild("GetCollection")
local BuildPreview = folder:WaitForChild("BuildPreview")

local player = Players.LocalPlayer
local gui = script.Parent

local HEAD = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
-- dark theme: INK = text/borders (light), WHITE = button/row backgrounds (dark), PAPER = panel backgrounds
local INK = Color3.fromRGB(235, 238, 245)
local WHITE = Color3.fromRGB(8, 10, 16)
local PAPER = Color3.fromRGB(0, 0, 0)
local SOFT = Color3.fromRGB(170, 178, 195)
local LOCKED = Color3.fromRGB(140, 142, 148) -- grey for heights you haven't found yet
-- your showroom, far from everything (each player has their own spot; the server uses the same formula)
local STAGE = Vector3.new(-9000 - (math.abs(player.UserId) % 97) * 350, 900, -9000)

local DESCRIPTIONS = {
	Average = "Perfectly normal. Exactly 5 ft 9 in of everyday person.",
	Tall = "A little above the crowd. You can see over the fence now.",
	Lanky = "All arms and legs. Doorframes start to look nervous.",
	Big = "Broad and tall. People step aside when you walk past.",
	Huge = "Ceilings are a suggestion. Hats are hard to find.",
	Towering = "You tower over everyone. Birds use you as a landmark.",
	Giant = "Taller than a basketball hoop. Dunking is effortless.",
	Mega = "Taller than a giraffe, who now rides on your shoulder.",
	Titan = "As tall as a double-decker bus. Wears the driver's cap.",
	Behemoth = "Taller than a house. Dark crystals circle you, humming with arcane power.",
	Colossal = "Taller than a T-Rex. You carry its bone as a club.",
	Goliath = "A bronze warrior of legend. Shield up, helmet on.",
	Hercules = "A demigod. A divine guardian's shield glows on your chest.",
	Skyscraper = "Above the clouds. Lightning crackles around you.",
	Lagann = "A little digger in a big red mech. Find Simon's 5 drill parts to add it to your rolls.",
	["Arc Gurren Lagann"] = "A 50 ft armored mech that turns into a flying ship. Finish Simon's third quest to add it to your rolls, then press E to fly.",
	["Gurren Lagann"] = "Lagann docked on a giant red mech, 30 ft tall. Roll Atomic, then talk to Simon to add it to your rolls.",
	Zeus = "King of the gods, 79 ft tall. Golden lightning answers when you call.",
	Atomic = "Shrunk to 1 ft 1 in. An atom orbits you forever.",
}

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
local function plain(label, text, color)
	label.Text = text; label.TextColor3 = color or INK; label.FontFace = HEAD
	local st = label:FindFirstChild("HeightStroke"); if st then st:Destroy() end
	local gr = label:FindFirstChild("HeightGradient"); if gr then gr:Destroy() end -- (else a styled height's colours stay on the text)
end
local function tierOf(h) return Heights.TierOf(h) end

---------------------------------------------------------------- HUD button (under Settings): black book on a white tile
local hud = new("TextButton", { Name = "CollectionsButton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 24),
	Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Text = "", AutoButtonColor = true }, gui)
new("UIScale", { Scale = 0.8 }, hud)
local HUD_INK = Color3.fromRGB(15, 15, 18) -- (the HUD button keeps the white style of the other HUD buttons)
new("UIStroke", { Color = HUD_INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hud)
corners(hud, HUD_INK, 8)
do -- the book: cover tilted a little, with page edges and a bookmark ribbon
	local book = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(18, 23),
		Rotation = -12, BackgroundColor3 = HUD_INK, BorderSizePixel = 0 }, hud)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, book)
	new("Frame", { Position = UDim2.fromOffset(3, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, book) -- spine
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, -2), Size = UDim2.new(1, -8, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, book) -- page edge
	new("Frame", { Position = UDim2.new(1, -6, 0, 0), Size = UDim2.fromOffset(3, 8), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, book) -- ribbon
end
new("TextLabel", { Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -13), BackgroundTransparency = 1, Text = "Collections", TextSize = 8, FontFace = HEAD, TextColor3 = HUD_INK }, hud)
---------------------------------------------------------------- the panel (full screen; the stage shows through the middle)
local screen = new("Frame", { Name = "Collections", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
do -- keep the panels below Roblox's top bar
	local inset = GuiService:GetGuiInset()
	screen.Position = UDim2.fromOffset(0, inset.Y); screen.Size = UDim2.new(1, 0, 1, -inset.Y)
end
local content = new("Frame", { Name = "Content", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, screen)
local scale = new("UIScale", {}, content)

-- title over the avatar
local bigChance = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.1, 0), Size = UDim2.fromOffset(500, 34), BackgroundTransparency = 1,
	FontFace = HEAD, TextSize = 30, TextColor3 = INK, Text = "", ZIndex = 3 }, content)
local bigName = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.1, 0), Size = UDim2.fromOffset(600, 56), BackgroundTransparency = 1,
	FontFace = HEAD, TextSize = 54, TextColor3 = INK, Text = "", ZIndex = 3 }, content)

-- left: the list
local list = new("Frame", { Name = "List", Position = UDim2.fromOffset(28, 56), Size = UDim2.new(0, 320, 1, -100), BackgroundColor3 = PAPER,
	BackgroundTransparency = 0.05, BorderSizePixel = 0, ZIndex = 2 }, content)
new("UIStroke", { Color = INK, Thickness = 2 }, list)
local header = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2 }, list)
new("UIStroke", { Color = INK, Thickness = 2 }, header)
new("TextLabel", { Size = UDim2.new(1, -90, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = "Height Collections", FontFace = HEAD, TextSize = 23,
	TextColor3 = INK, ZIndex = 3 }, header)
local exitBtn = new("TextButton", { Name = "Exit", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.new(0, 70, 1, 0), BackgroundTransparency = 1, Text = "[Exit]",
	FontFace = HEAD, TextSize = 23, TextColor3 = INK, ZIndex = 3 }, header)
local foundLabel = new("TextLabel", { Position = UDim2.new(0, 0, 1, -22), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Text = "", FontFace = HEAD, TextSize = 18,
	TextColor3 = SOFT, ZIndex = 3 }, list)
local scroll = new("ScrollingFrame", { Position = UDim2.fromOffset(8, 46), Size = UDim2.new(1, -16, 1, -72), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 5, ScrollBarImageColor3 = INK, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3 }, list)
new("UIListLayout", { Padding = UDim.new(0, 11), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 2) }, scroll)

-- right: info card
local info = new("Frame", { Name = "Info", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -28, 0.5, 0), Size = UDim2.fromOffset(370, 480),
	BackgroundColor3 = PAPER, BackgroundTransparency = 0.05, BorderSizePixel = 0, ZIndex = 2 }, content)
corners(info, INK, 12)
new("UIStroke", { Color = INK, Thickness = 1.5, Transparency = 0.2 }, info)
local infoName = new("TextLabel", { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, FontFace = HEAD, TextSize = 44, Text = "", ZIndex = 3 }, info)
local infoChance = new("TextLabel", { Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, FontFace = HEAD, TextSize = 24, Text = "", ZIndex = 3 }, info)
new("Frame", { Position = UDim2.new(0, 20, 0, 108), Size = UDim2.new(1, -40, 0, 1), BackgroundColor3 = INK, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 3 }, info)
local infoTier = new("TextLabel", { Position = UDim2.fromOffset(0, 114), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, FontFace = HEAD, TextSize = 26, TextColor3 = INK, Text = "", ZIndex = 3 }, info)
local stats = new("Frame", { Position = UDim2.fromOffset(20, 152), Size = UDim2.new(1, -40, 0, 112), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3 }, info)
corners(stats, INK, 8)
new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.5 }, stats)
local statsText = new("TextLabel", { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 1, -16), BackgroundTransparency = 1, FontFace = HEAD, TextSize = 23, TextColor3 = INK,
	TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Center, RichText = true, TextWrapped = true, Text = "", ZIndex = 4 }, stats)
local desc = new("Frame", { Position = UDim2.fromOffset(20, 278), Size = UDim2.new(1, -40, 1, -298), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3 }, info)
corners(desc, INK, 8)
new("UIStroke", { Color = INK, Thickness = 1, Transparency = 0.5 }, desc)
local descText = new("TextLabel", { Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 1, -20), BackgroundTransparency = 1, FontFace = HEAD, TextSize = 21,
	TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Text = "", ZIndex = 4 }, desc)

-- the list and the info card are drawn 1.75x smaller than their layout size
local PANEL_SCALE = 1 / 1.75
new("UIScale", { Scale = PANEL_SCALE }, list)
new("UIScale", { Scale = PANEL_SCALE }, info)

-- bottom: replay
local replayBtn = new("TextButton", { Name = "Replay", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.fromOffset(280, 44), BackgroundColor3 = WHITE,
	BorderSizePixel = 0, Text = "Replay Cutscene", FontFace = HEAD, TextSize = 24, TextColor3 = INK, AutoButtonColor = true, ZIndex = 3, Visible = false }, content)
new("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, replayBtn)
corners(replayBtn, INK, 8)

---------------------------------------------------------------- the showroom stage (built on the client, only you see it)
local stage
local function buildStage()
	if stage then return end
	stage = Instance.new("Model"); stage.Name = "CollectionsStage"
	local function p(size, cf, color, mat, transp)
		return new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = size, CFrame = cf, Color = color,
			Material = mat or Enum.Material.SmoothPlastic, Transparency = transp or 0, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, stage)
	end
	-- like a night-time showroom: a deep navy void with faint stars, and a pale blue-grey floor with a light grid
	-- that fades into the dark. (Neon = the same colour whatever the game's lighting/time of day is.)
	local NAVY = Color3.fromRGB(6, 11, 24)
	local NEON = Enum.Material.Neon
	p(Vector3.new(160, 120, 1), CFrame.new(STAGE + Vector3.new(0, 40, -60)), NAVY, NEON) -- back
	p(Vector3.new(1, 120, 160), CFrame.new(STAGE + Vector3.new(-70, 40, 0)), NAVY, NEON) -- sides
	p(Vector3.new(1, 120, 160), CFrame.new(STAGE + Vector3.new(70, 40, 0)), NAVY, NEON)
	p(Vector3.new(160, 1, 160), CFrame.new(STAGE + Vector3.new(0, 90, 0)), NAVY, NEON) -- top
	p(Vector3.new(160, 120, 1), CFrame.new(STAGE + Vector3.new(0, 40, 60)), NAVY, NEON) -- behind the camera
	p(Vector3.new(160, 1, 160), CFrame.new(STAGE + Vector3.new(0, -2, 0)), NAVY, NEON) -- under the floor
	-- the floor and its grid
	p(Vector3.new(80, 1, 70), CFrame.new(STAGE + Vector3.new(0, -0.5, -10)), Color3.fromRGB(18, 28, 54), NEON)
	for k = -13, 13 do
		local fade = 0.6 + math.abs(k) / 13 * 0.3
		p(Vector3.new(0.07, 0.02, 70), CFrame.new(STAGE + Vector3.new(k * 3, 0.01, -10)), Color3.fromRGB(120, 160, 230), NEON, fade)
	end
	for k = -15, 8 do
		p(Vector3.new(80, 0.02, 0.07), CFrame.new(STAGE + Vector3.new(0, 0.01, k * 3)), Color3.fromRGB(120, 160, 230), NEON, 0.6 + math.max(0, -k) / 15 * 0.3)
	end
	-- the floor fades into the dark towards the back and the sides
	for k = 1, 8 do
		p(Vector3.new(80, 0.04, 4), CFrame.new(STAGE + Vector3.new(0, 0.03 + k * 0.002, -8 - k * 4)), NAVY, NEON, 1 - k / 8)
		for _, side in ipairs({ -1, 1 }) do
			p(Vector3.new(3, 0.04, 70), CFrame.new(STAGE + Vector3.new(side * (9 + k * 3), 0.03 + k * 0.002, -10)), NAVY, NEON, 1 - k / 8)
		end
	end
	-- faint stars on the void
	local rnd = Random.new(7)
	for _ = 1, 70 do
		local x, y = rnd:NextNumber(-65, 65), rnd:NextNumber(4, 75)
		local sz = rnd:NextNumber(0.12, 0.3)
		p(Vector3.new(sz, sz, 0.05), CFrame.new(STAGE + Vector3.new(x, y, -59.4)), Color3.fromRGB(190, 215, 255), NEON, rnd:NextNumber(0.2, 0.75))
	end
	local lamp = p(Vector3.new(1, 1, 1), CFrame.new(STAGE + Vector3.new(0, 12, 12)), NAVY, nil, 1)
	new("PointLight", { Range = 30, Brightness = 0.6, Color = Color3.fromRGB(150, 180, 255), Shadows = false }, lamp)
	stage.Parent = workspace
end
local ring -- coloured glow disc under the feet
local function setRing(color, transp)
	if not stage then return end
	if not ring then
		ring = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.05, 4.5, 4.5), CFrame = CFrame.new(STAGE + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = Enum.Material.Neon }, stage)
	end
	ring.Color = color; ring.Transparency = transp
end
-- the avatar on the stage
local avatar, avatarToken = nil, 0
local spin = math.pi -- start facing the camera
local function removeAvatar()
	if avatar then avatar:Destroy(); avatar = nil end
end

local function standOnStage(model)
	-- the mannequin has no face
	local head = model:FindFirstChild("Head")
	if head then
		for _, d in ipairs(head:GetChildren()) do if d:IsA("Decal") or d:IsA("SurfaceAppearance") then d:Destroy() end end
		if head:IsA("MeshPart") then pcall(function() head.TextureID = "" end) end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then root.Anchored = true end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end
	end
	model:PivotTo(CFrame.new(model:GetPivot().Position))
	local cf, size = model:GetBoundingBox()
	-- feet on the floor: use the body (not the aura) to find the bottom
	local hum = model:FindFirstChildOfClass("Humanoid")
	local bottom = cf.Position.Y - size.Y / 2
	if root and hum then bottom = root.Position.Y - root.Size.Y / 2 - hum.HipHeight end
	model:PivotTo(CFrame.new(STAGE + Vector3.new(0, model:GetPivot().Position.Y - bottom, 0)) * CFrame.Angles(0, spin, 0))
	model.Parent = workspace
end

-- a black silhouette of you, for heights you haven't found yet
local function showSilhouette()
	removeAvatar()
	local char = player.Character
	if not char then return end
	local was = char.Archivable
	char.Archivable = true
	local ok, clone = pcall(function() return char:Clone() end)
	char.Archivable = was
	if not ok or not clone then return end
	for _, c in ipairs(clone:GetChildren()) do
		if c.Name == "HeightAura" or c.Name == "BackGear" or c.Name:sub(1, 5) == "Gear_" then c:Destroy() end
	end
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") or d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("Light") then d:Destroy() end
	end
	pcall(function() clone:ScaleTo(1) end)
	new("Highlight", { FillColor = Color3.fromRGB(5, 6, 10), FillTransparency = 0, OutlineColor = Color3.fromRGB(120, 124, 136), OutlineTransparency = 0.3, DepthMode = Enum.HighlightDepthMode.Occluded }, clone)
	standOnStage(clone)
	avatar = clone
end

-- the plain blue mannequin wearing the height's real aura (built by the server, see BuildPreview);
-- locked = no aura, shown as a dark silhouette
local function showWithAura(h, locked)
	avatarToken += 1
	local token = avatarToken
	task.spawn(function()
		local ok, built = pcall(function() return BuildPreview:InvokeServer(h.Name, locked) end)
		if token ~= avatarToken then return end
		if not ok or not built then showSilhouette(); return end
		local model = workspace:WaitForChild("CollectionPreviews", 5)
		model = model and model:WaitForChild("HeightPreview_" .. player.UserId, 5)
		if token ~= avatarToken or not model then return end
		-- wait (briefly) for the aura to arrive so it appears together with the avatar
		if h.Name ~= "Average" and not locked then model:WaitForChild("HeightAura", 3) end
		if token ~= avatarToken or not model.Parent then return end
		if locked and not model:FindFirstChildOfClass("Highlight") then
			new("Highlight", { FillColor = Color3.fromRGB(5, 6, 10), FillTransparency = 0, OutlineColor = Color3.fromRGB(120, 124, 136), OutlineTransparency = 0.3,
				DepthMode = Enum.HighlightDepthMode.Occluded }, model)
		end
		if avatar ~= model then removeAvatar() end
		standOnStage(model)
		avatar = model
	end)
end

---------------------------------------------------------------- data + list
local data = { found = {}, inv = {}, equipped = "Average" }
local rows = {}
local selected

local function select(h)
	selected = h
	local found = data.found[h.Name] == true
	for name, r in pairs(rows) do
		local on = name == h.Name
		r.stroke.Thickness = on and 3 or 1.5
		r.stroke.Transparency = on and 0 or 0.35
		r.btn.BackgroundColor3 = on and Color3.fromRGB(34, 42, 62) or WHITE
	end
	if found then
		bigName.Text = h.Name; Heights.Style(bigName, h, true)
		bigChance.Text = Heights.FormatChance(h.Chance); Heights.Style(bigChance, h, true); bigChance.FontFace = HEAD
		infoName.Text = h.Name; Heights.Style(infoName, h, true)
		infoChance.Text = Heights.FormatChance(h.Chance); Heights.Style(infoChance, h, true); infoChance.FontFace = HEAD
		infoTier.Text = tierOf(h)
		local n = data.inv[h.Name] or 0
		statsText.Text = string.format("Height  <font color=\"#%s\">%s</font>\nIn storage  %d\n%s", h.Color:ToHex(),
			Heights.Format(h.Scale), n, (data.equipped == h.Name) and "<font color=\"#7CFF8A\">Equipped</font>" or "")
		descText.Text = DESCRIPTIONS[h.Name] or ""
		setRing(h.Glow or h.Color, 0.45)
		replayBtn.Visible = h.Chance >= Heights.CutsceneAt
		showWithAura(h)
	else
		plain(bigName, "???", LOCKED); plain(infoName, "???", LOCKED)
		plain(bigChance, Heights.FormatChance(h.Chance), LOCKED); plain(infoChance, Heights.FormatChance(h.Chance), LOCKED)
		infoTier.Text = "LOCKED"
		statsText.Text = "Roll this height to unlock it"
		descText.Text = "Empty"
		setRing(Color3.fromRGB(150, 155, 168), 0.6)
		replayBtn.Visible = false
		showWithAura(h, true)
	end
end

local function rebuildList()
	for _, r in pairs(rows) do r.btn:Destroy() end
	table.clear(rows)
	local count = 0
	for i, h in ipairs(Heights.List) do
		local found = data.found[h.Name] == true
		if found then count += 1 end
		local btn = new("TextButton", { Name = h.Name, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = WHITE, BorderSizePixel = 0,
			Text = "", AutoButtonColor = true, ZIndex = 4 }, scroll)
		local stroke = new("UIStroke", { Color = INK, Thickness = 1.5, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
		local label = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextSize = 25, ZIndex = 5 }, btn)
		if found then
			label.Text = h.Name
			Heights.Style(label, h, true)
		else
			plain(label, "Locked", LOCKED)
		end
		btn.Activated:Connect(function() select(h) end)
		rows[h.Name] = { btn = btn, stroke = stroke }
	end
	foundLabel.Text = string.format("Found %d / %d", count, #Heights.List)
end
---------------------------------------------------------------- open / close
local camConn
local hiddenGuis = {}
-- zoom: mouse wheel / pinch (the wheel over the height list scrolls the list instead)
local UserInputService = game:GetService("UserInputService")
local ZOOM_MIN, ZOOM_MAX, ZOOM_START = 9, 45, 25
local zoom, zoomGoal = ZOOM_START, ZOOM_START
UserInputService.InputChanged:Connect(function(input, processed)
	if not screen.Visible or processed then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		zoomGoal = math.clamp(zoomGoal - input.Position.Z * 2.5, ZOOM_MIN, ZOOM_MAX)
	end
end)
local pinchStart
UserInputService.TouchPinch:Connect(function(_, pinchScale, _, state, processed)
	if not screen.Visible or processed then return end
	if state == Enum.UserInputState.Begin then pinchStart = zoomGoal end
	if pinchStart then zoomGoal = math.clamp(pinchStart / math.max(pinchScale, 0.05), ZOOM_MIN, ZOOM_MAX) end
	if state == Enum.UserInputState.End then pinchStart = nil end
end)
local closing = false

local function close()
	if not screen.Visible then return end
	closing = true
	screen.Visible = false
	avatarToken += 1
	if camConn then camConn:Disconnect(); camConn = nil end
	removeAvatar()
	pcall(function() BuildPreview:InvokeServer(nil) end)
	if stage then stage:Destroy(); stage = nil; ring = nil end
	-- give the HUD back
	for g, was in pairs(hiddenGuis) do if g.Parent then g.Enabled = was end end
	table.clear(hiddenGuis)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end
	closing = false
	local rollUI = player.PlayerGui:FindFirstChild("HeightRollUI")
	local cut = rollUI and rollUI:FindFirstChild("Cutscene")
	hud.Visible = rollUI ~= nil and rollUI.Enabled and not (cut and cut.Visible)
end

local function open()
	local ok, res = pcall(function() return GetCollection:InvokeServer() end)
	if ok and res then data = res end
	data.found = data.found or {}; data.inv = data.inv or {}
	buildStage()
	rebuildList()
	-- hide the rest of the HUD while the showroom is up
	closing = true
	for _, g in ipairs(player.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then hiddenGuis[g] = true; g.Enabled = false end
	end
	closing = false
	local v = workspace.CurrentCamera.ViewportSize
	-- fit the screen, but never so small that the text is hard to read
	scale.Scale = math.clamp(math.min(v.X / 1300, v.Y / 680), 0.72, 1.15)
	content.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	hud.Visible = false
	screen.Visible = true
	local cam = workspace.CurrentCamera
	zoom, zoomGoal = ZOOM_START, ZOOM_START
	camConn = RunService.RenderStepped:Connect(function(dt)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = 34
		zoom += (zoomGoal - zoom) * math.min(1, dt * 10) -- smooth zoom
		cam.CFrame = CFrame.lookAt(STAGE + Vector3.new(0, 3.9 + zoom * 0.05, zoom), STAGE + Vector3.new(0, 3.9 + (zoom - ZOOM_MIN) * 0.012, 0))
		if avatar and avatar.Parent == workspace then
			spin += dt * 0.5
			avatar:PivotTo(CFrame.new(avatar:GetPivot().Position) * CFrame.Angles(0, spin, 0))
		end
	end)
	select(Heights.ByName[data.equipped] or Heights.List[1])
end

hud.Activated:Connect(function() if screen.Visible then close() else open() end end)
exitBtn.Activated:Connect(close)
replayBtn.Activated:Connect(function()
	if not selected then return end
	local rollUI = player.PlayerGui:FindFirstChild("HeightRollUI")
	local ev = rollUI and rollUI:FindFirstChild("ReplayCutscene")
	if not ev then return end
	local name = selected.Name
	close()
	ev:Fire(name)
end)
player.CharacterRemoving:Connect(function() close() end)

-- hide the button (and close the panel) during cutscenes / the intro, like Inventory and Settings
task.spawn(function()
	local rollUI = player:WaitForChild("PlayerGui"):WaitForChild("HeightRollUI")
	local cut = rollUI:WaitForChild("Cutscene")
	local function update()
		if closing then return end
		if screen.Visible then -- (while open, the HUD is switched off by us) - but a cutscene (auto roll) closes it
			if cut.Visible then close() end
			return
		end
		hud.Visible = rollUI.Enabled and not cut.Visible
		if not hud.Visible and screen.Visible then close() end
	end
	rollUI:GetPropertyChangedSignal("Enabled"):Connect(update)
	cut:GetPropertyChangedSignal("Visible"):Connect(update)
	update()
end)
