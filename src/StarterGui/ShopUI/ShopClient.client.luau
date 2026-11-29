-- Max's crafting window (opens when you talk to Max; OpenShop RemoteEvent). A tall, narrow, nearly black
-- see-through panel on the right of the screen: thin grey border with bright corner brackets, retro pixel font,
-- neon-green accents.
--   [ Gear name ]  3D preview of the gear (ViewportFrame, slowly turning)
--   [ > ]  strip: next gear, and which slot / how much luck
--   - Recipe -  (pin icon)   the heights it needs: name ......... (have/need)
--   [ Open Recipe ]  [ Auto ]
-- Server side is unchanged: GetShop (storage, owned gear, worn gear), Craft, EquipGear.
-- Assumptions (change them in CONFIG below):
--   * "Open Recipe" crafts the gear shown; once you own it, the button equips / unequips it instead.
--   * "Auto" crafts the gear shown automatically as soon as your storage has enough (checked after every roll).
--   * The pin keeps a small tracker of that recipe on screen while you play (click the pin again to remove it).
--   * The 3D previews are simple placeholder models built from parts (the real gear models live on the server).
--     Put a real model in CONFIG.Models[gearName] (e.g. a Model in ReplicatedStorage) to replace one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local gui = script.Parent
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local Gear = require(folder:WaitForChild("Gear"))
local GetShop, Craft, EquipGear, OpenShop = folder.GetShop, folder.Craft, folder.EquipGear, folder.OpenShop

---------------------------------------------------------------- CONFIG
local CONFIG = {
	Width = 300, Height = 520, -- the panel (scaled to fit the screen)
	Green = Color3.fromRGB(80, 255, 120),
	White = Color3.new(1, 1, 1),
	Dim = Color3.fromRGB(150, 154, 162),
	Background = Color3.fromRGB(4, 5, 8), BackgroundTransparency = 0.3,
	Border = Color3.fromRGB(175, 178, 186),
	Font = Font.fromEnum(Enum.Font.Arcade), -- retro pixel font
	Models = {}, -- [gearName] = Model to show instead of the placeholder
	-- what the buttons do (see the assumptions above); replace any of these to change the behaviour
	OnOpenRecipe = nil, -- function(gearName, data) ... end
	OnAuto = nil, -- function(on) ... end
	OnPin = nil, -- function(gearName or nil) ... end
}

-- real models for the preview (ReplicatedStorage.GearModels)
do
	local gm = ReplicatedStorage:FindFirstChild("GearModels")
	if gm and gm:FindFirstChild("JackpotGauntlet") then CONFIG.Models["Jackpot Gauntlet"] = gm.JackpotGauntlet end
	if gm and gm:FindFirstChild("LuckBackpack") then CONFIG.Models["Luck Backpack"] = gm.LuckBackpack end
if gm and gm:FindFirstChild("FrozenBackpack") then CONFIG.Models["Frozen Backpack"] = gm.FrozenBackpack end
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
-- thin border + short bright brackets on the corners
local function frame(parent, props)
	local f = new("Frame", props, parent)
	f.BackgroundColor3 = props.BackgroundColor3 or CONFIG.Background
	f.BackgroundTransparency = props.BackgroundTransparency or 1
	f.BorderSizePixel = 0
	new("UIStroke", { Color = CONFIG.Border, Transparency = 0.45, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ap = Vector2.new(c[1], c[2])
		local off = Vector2.new(c[1] == 0 and -1 or 1, c[2] == 0 and -1 or 1)
		new("Frame", { Name = "Bracket", AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(9, 2), BackgroundColor3 = CONFIG.White, BorderSizePixel = 0, ZIndex = 8 }, f)
		new("Frame", { Name = "Bracket", AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(2, 9), BackgroundColor3 = CONFIG.White, BorderSizePixel = 0, ZIndex = 8 }, f)
	end
	return f
end
local function text(parent, props)
	local t = new("TextLabel", props, parent)
	t.BackgroundTransparency = 1
	t.FontFace = props.FontFace or CONFIG.Font
	t.TextColor3 = props.TextColor3 or CONFIG.White
	return t
end
-- a button with subtle hover / pressed feedback
local function pixelButton(parent, label, props)
	local b = new("TextButton", props, parent)
	b.AutoButtonColor = false; b.Text = ""
	b.BackgroundColor3 = Color3.fromRGB(14, 16, 20); b.BackgroundTransparency = 0.25; b.BorderSizePixel = 0
	new("UIStroke", { Color = CONFIG.Border, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ap = Vector2.new(c[1], c[2])
		new("Frame", { AnchorPoint = ap, Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(6, 2), BackgroundColor3 = CONFIG.White, BorderSizePixel = 0, ZIndex = 8 }, b)
		new("Frame", { AnchorPoint = ap, Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(2, 6), BackgroundColor3 = CONFIG.White, BorderSizePixel = 0, ZIndex = 8 }, b)
	end
	local t = text(b, { Name = "Label", Size = UDim2.fromScale(1, 1), Text = label, TextSize = 14, ZIndex = 3 })
	local function tw(trans) TweenService:Create(b, TweenInfo.new(0.08), { BackgroundTransparency = trans }):Play() end
	b.MouseEnter:Connect(function() tw(0.05) end)
	b.MouseLeave:Connect(function() tw(0.25) end)
	b.MouseButton1Down:Connect(function() tw(0.55) end)
	b.MouseButton1Up:Connect(function() tw(0.05) end)
	return b, t
end

---------------------------------------------------------------- the panel
local LIST_W = 320 -- the workshop list (right side of the screen); the crafting panel sits on the left side
local panel = frame(gui, { Name = "Panel", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 72, 0.5, 0), -- (past the side buttons on the left edge)
	Size = UDim2.fromOffset(CONFIG.Width, CONFIG.Height), BackgroundTransparency = CONFIG.BackgroundTransparency, Visible = false })
local scale = new("UIScale", {}, panel)
local closeBtn = new("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(22, 22),
	BackgroundTransparency = 1, Text = "X", FontFace = CONFIG.Font, TextSize = 14, TextColor3 = CONFIG.Dim, ZIndex = 9 }, panel)

-- top: the preview
local preview = frame(panel, { Name = "Preview", Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 206) })
local title = text(preview, { Name = "Title", Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 24), TextSize = 22, TextColor3 = CONFIG.Green, Text = "" })
new("UIStroke", { Color = Color3.fromRGB(10, 60, 20), Thickness = 1, Transparency = 0.2 }, title)
local vp = new("ViewportFrame", { Position = UDim2.fromOffset(8, 36), Size = UDim2.new(1, -16, 1, -44), BackgroundTransparency = 1,
	Ambient = Color3.fromRGB(150, 150, 160), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.5, -1, -0.7) }, preview)
local vcam = new("Camera", { FieldOfView = 30 }, vp)
vp.CurrentCamera = vcam

-- strip: next-gear button + slot / luck
local strip = frame(panel, { Name = "Strip", Position = UDim2.fromOffset(10, 224), Size = UDim2.new(1, -20, 0, 34) })
local nextBtn = pixelButton(strip, "", { Name = "Next", Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(26, 26), ZIndex = 3 })
-- glowing green chevron
local chev = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 14), BackgroundTransparency = 1, ZIndex = 4 }, nextBtn)
for _, d in ipairs({ { 0, 1 }, { 0, -1 } }) do
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -1, 0.5, d[2] * 3.5), Size = UDim2.fromOffset(10, 3), Rotation = -d[2] * 45,
		BackgroundColor3 = CONFIG.Green, BorderSizePixel = 0, ZIndex = 4 }, chev)
end
local glow = new("UIStroke", { Color = CONFIG.Green, Transparency = 0.6, Thickness = 1 }, nextBtn)
local stripText = text(strip, { Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -46, 1, 0), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = CONFIG.Dim, Text = "" })
-- recipe
local recipeBox = frame(panel, { Name = "Recipe", Position = UDim2.fromOffset(10, 266), Size = UDim2.new(1, -20, 0, 176) })
local recipeHeading = text(recipeBox, { Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 20), TextSize = 18, TextColor3 = CONFIG.Green, Text = "- Recipe -" })
local pinBtn = new("TextButton", { Name = "Pin", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(18, 20),
	BackgroundTransparency = 1, Text = "", ZIndex = 5 }, recipeBox)
do -- a small white pin: round head, a short bar, and the needle
	local head = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(10, 8), BackgroundColor3 = CONFIG.White, BorderSizePixel = 0, ZIndex = 5 }, pinBtn)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, head)
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(14, 2), BackgroundColor3 = CONFIG.White, BorderSizePixel = 0, ZIndex = 5 }, pinBtn)
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(2, 9), BackgroundColor3 = CONFIG.White, BorderSizePixel = 0, ZIndex = 5 }, pinBtn)
end
local rows = new("Frame", { Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -28, 1, -50), BackgroundTransparency = 1 }, recipeBox)
new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, rows)
local statusLabel = text(panel, { Position = UDim2.fromOffset(10, 446), Size = UDim2.new(1, -20, 0, 14), TextSize = 12, TextColor3 = CONFIG.Green, Text = "" })

-- bottom buttons
local openBtn, openLabel = pixelButton(panel, "Open Recipe", { Name = "OpenRecipe", Position = UDim2.new(0, 10, 1, -54), Size = UDim2.new(0.62, -10, 0, 42), ZIndex = 2 })
openLabel.TextSize = 19

local autoBtn, autoLabel = pixelButton(panel, "Auto", { Name = "Auto", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 1, -54), Size = UDim2.new(0.38, -14, 0, 42), ZIndex = 2 })
autoLabel.TextSize = 17

---------------------------------------------------------------- placeholder 3D models for the preview
local function part(m, size, cf, color, shape, mat)
	return new("Part", { Anchored = true, Size = size, CFrame = cf, Color = color, Shape = shape or Enum.PartType.Block, Material = mat or Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, m)
end
local PLACEHOLDERS = {
}
local shown
local function showModel(name)
	if shown then shown:Destroy(); shown = nil end
	local m
	if CONFIG.Models[name] then
		m = CONFIG.Models[name]:Clone()
	else
		m = Instance.new("Model")
		local build = PLACEHOLDERS[name]
		if build then build(m) else part(m, Vector3.one * 1.5, CFrame.new(), Color3.fromRGB(120, 120, 130)) end
	end
	m.Parent = vp
	shown = m
	m.WorldPivot = CFrame.new((m:GetBoundingBox()).Position) -- turn round an upright centre (not the first part's rotation)
	local cf, size = m:GetBoundingBox()
	local r = size.Magnitude
	vcam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, r * 0.25, -r * 1.7), cf.Position) -- from the front (-Z)
end
local spin = 0
RunService.RenderStepped:Connect(function(dt)
	if not panel.Visible or not shown then return end
	spin += dt * 0.8
	shown:PivotTo(CFrame.new(shown:GetPivot().Position) * CFrame.Angles(0, spin, 0))
	glow.Transparency = 0.45 + 0.25 * math.sin(os.clock() * 3) -- the chevron gently glows
end)
---------------------------------------------------------------- data + rendering
local data = { inv = {}, owned = {}, equipped = {} }
local index -- the gear shown (nil = nothing picked yet)
local autoOn = false
local pinned -- gear name

local function current() return Gear.List[index] end
local function isWorn(name) local g = Gear.ByName[name]; return g and data.equipped[g.Slot] == name end

local function render()
	local g = current()
	if not g then -- nothing picked yet: "[ Select a Recipe ]"
		title.Text = "[ Select a Recipe ]"; title.TextColor3 = CONFIG.White
		recipeHeading.TextColor3 = CONFIG.White
		preview.BackgroundTransparency = 1
		stripText.Text = ""
		for _, c in ipairs(rows:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
		openLabel.Text = "Open Recipe"; openLabel.TextColor3 = CONFIG.Dim
		autoLabel.TextColor3 = autoOn and CONFIG.Green or CONFIG.White
		pinBtn:FindFirstChildWhichIsA("Frame").BackgroundColor3 = CONFIG.White
		if shown then shown:Destroy(); shown = nil end
		return
	end
	title.Text = g.Name
	title.TextColor3 = g.TitleColor or CONFIG.Green
	recipeHeading.TextColor3 = g.TitleColor or CONFIG.Green -- the item's accent colour
	preview.BackgroundColor3 = Color3.new(0, 0, 0); preview.BackgroundTransparency = g.PreviewBlack and 0 or 1
	stripText.Text = string.format("%d/%d  %s  x%.2f LUCK", index, #Gear.List, string.upper(Gear.SlotName[g.Slot]), g.Luck)
		.. ((g.Stack and Gear.Count(data.owned, g.Name) > 0) and ("  OWNED x" .. Gear.Count(data.owned, g.Name)) or "")
	for _, c in ipairs(rows:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	for i, r in ipairs(g.Recipe) do
		local have = Gear.Have(r, data.inv, data.owned)
		local row = new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1 }, rows)
		text(row, { Size = UDim2.new(0.65, 0, 1, 0), TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, Text = r[1] })
		text(row, { Size = UDim2.new(0.35, 0, 1, 0), Position = UDim2.fromScale(0.65, 0), TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right,
			Text = string.format("(%d/%d)", math.min(have, 999), r[2]), TextColor3 = (have >= r[2]) and CONFIG.Green or CONFIG.White })
	end
	local owned = data.owned[g.Name]
	local canCraft = Gear.CanCraft(g, data.inv, data.owned)
	if owned and g.Stack and canCraft then
		openLabel.Text = "Craft another"
	else
		openLabel.Text = owned and (isWorn(g.Name) and "Unequip" or "Equip") or "Open Recipe"
	end
	openLabel.TextColor3 = (owned or canCraft) and CONFIG.White or CONFIG.Dim
	autoLabel.TextColor3 = autoOn and CONFIG.Green or CONFIG.White
	pinBtn:FindFirstChildWhichIsA("Frame").BackgroundColor3 = (pinned == g.Name) and CONFIG.Green or CONFIG.White
	showModel(g.Name)
end

local function reload()
	local ok, res = pcall(function() return GetShop:InvokeServer() end)
	if ok and res then data = res; data.inv = data.inv or {}; data.owned = data.owned or {}; data.equipped = data.equipped or {} end
end

---------------------------------------------------------------- pinned recipe tracker (small, top centre)
local tracker = frame(gui, { Name = "PinnedRecipe", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(210, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0.35, Visible = false })
local trackerList = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, tracker)
new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, trackerList)
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, trackerList)
local function renderTracker()
	for _, c in ipairs(trackerList:GetChildren()) do if c:IsA("TextLabel") then c:Destroy() end end
	local g = pinned and Gear.ByName[pinned]
	tracker.Visible = g ~= nil and (not data.owned[pinned] or g.Stack)
	if not g then return end
	text(trackerList, { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 14), TextSize = 14, TextColor3 = CONFIG.Green, Text = g.Name, TextXAlignment = Enum.TextXAlignment.Left })
	for i, r in ipairs(g.Recipe) do
		local have = Gear.Have(r, data.inv, data.owned)
		text(trackerList, { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 14), TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.format("%s (%d/%d)", r[1], math.min(have, 999), r[2]), TextColor3 = (have >= r[2]) and CONFIG.Green or CONFIG.White })
	end
end

---------------------------------------------------------------- actions
local function say(msg) statusLabel.Text = msg or "" end

local function openRecipe()
	local g = current()
	if not g then say("Select a recipe first"); return end
	if CONFIG.OnOpenRecipe then return CONFIG.OnOpenRecipe(g.Name, data) end
	if data.owned[g.Name] and not (g.Stack and Gear.CanCraft(g, data.inv, data.owned)) then
		EquipGear:InvokeServer(g.Name) -- toggles it in its slot
		reload(); render()
		say(isWorn(g.Name) and ("Equipped " .. g.Name) or "Unequipped")
		return
	end
	if not Gear.CanCraft(g, data.inv, data.owned) then say("Not enough ingredients yet"); return end
	local ok, msg = Craft:InvokeServer(g.Name)
	say(msg)
	reload(); render(); renderTracker()
end

nextBtn.Activated:Connect(function()
	index = (index or 0) % #Gear.List + 1
	say(""); render()
end)
openBtn.Activated:Connect(openRecipe)
autoBtn.Activated:Connect(function()
	autoOn = not autoOn
	if CONFIG.OnAuto then CONFIG.OnAuto(autoOn) end
	say(autoOn and "Auto: crafts this gear when you have enough" or "Auto off")
	render()
end)
pinBtn.Activated:Connect(function()
	local g = current()
	if not g then return end
	pinned = (pinned ~= g.Name) and g.Name or nil
	if CONFIG.OnPin then CONFIG.OnPin(pinned) end
	render(); renderTracker()
end)
closeBtn.Activated:Connect(function() panel.Visible = false end)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	local list = player.PlayerGui:FindFirstChild("PlayerListUI")
	if list then list.Enabled = not panel.Visible end
end)

---------------------------------------------------------------- the workshop list (like the reference): tabs, search, gear cards
local ROMAN = { "I", "II", "III", "IV", "V" }
local listPanel = frame(gui, { Name = "List", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0), Size = UDim2.fromOffset(LIST_W, CONFIG.Height),
	BackgroundTransparency = CONFIG.BackgroundTransparency, Visible = false })
local listScale = new("UIScale", {}, listPanel)
scale:GetPropertyChangedSignal("Scale"):Connect(function() listScale.Scale = scale.Scale end)
local header = frame(listPanel, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 30), BackgroundTransparency = 1 })
text(header, { Size = UDim2.fromScale(1, 1), TextSize = 17, TextColor3 = Color3.fromRGB(255, 232, 90), Text = "Max's Workshop" })
local listClose = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1,
	Text = "X", FontFace = CONFIG.Font, TextSize = 14, TextColor3 = CONFIG.White, ZIndex = 9 }, header)
local listTab = "Gear"
local tabButtons = {}
for i, name in ipairs({ "Gear", "Item" }) do
	local b, l = pixelButton(listPanel, name, { Name = name, Position = UDim2.new((i - 1) / 2, i == 1 and 6 or 3, 0, 42), Size = UDim2.new(1 / 2, -9, 0, 28), ZIndex = 2 })
	l.TextSize = 14
	tabButtons[name] = { b = b, l = l }
end
local searchBox = new("TextBox", { Position = UDim2.fromOffset(12, 78), Size = UDim2.new(1, -24, 0, 24), BackgroundColor3 = Color3.fromRGB(10, 11, 14), BackgroundTransparency = 0.3,
	BorderSizePixel = 0, Text = "", PlaceholderText = "Search...", FontFace = CONFIG.Font, TextSize = 11, TextColor3 = CONFIG.White, PlaceholderColor3 = CONFIG.Dim,
	TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false }, listPanel)
new("UIPadding", { PaddingLeft = UDim.new(0, 26) }, searchBox)
new("UIStroke", { Color = CONFIG.Border, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, searchBox)
do -- magnifying glass
	local ring = new("Frame", { Position = UDim2.fromOffset(-19, 5), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1 }, searchBox)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, ring); new("UIStroke", { Color = CONFIG.White, Thickness = 2 }, ring)
	new("Frame", { Position = UDim2.fromOffset(-11, 14), Size = UDim2.fromOffset(6, 2), Rotation = 45, BackgroundColor3 = CONFIG.White, BorderSizePixel = 0 }, searchBox)
end
local cards = new("ScrollingFrame", { Position = UDim2.fromOffset(8, 110), Size = UDim2.new(1, -16, 1, -118), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = CONFIG.White, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, listPanel)
new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, cards)
new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 4) }, cards)
local emptyNote = text(cards, { Size = UDim2.new(1, 0, 0, 40), TextSize = 12, TextColor3 = CONFIG.Dim, Text = "Nothing here yet", Visible = false })

local function slotWord(g) return ({ Head = "Head", Back = "Back", Right = "Right", Left = "Left" })[g.Slot] or g.Slot end
local function renderList()
	for _, c in ipairs(cards:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
	for name, t in pairs(tabButtons) do t.l.TextColor3 = (name == listTab) and CONFIG.White or CONFIG.Dim end
	local q = string.lower(searchBox.Text or "")
	local n = 0
	if listTab == "Gear" then
		for i, g in ipairs(Gear.List) do
			if q == "" or string.find(string.lower(g.Name), q, 1, true) then
				n += 1
				local card = new("TextButton", { Name = g.Name, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 104), BackgroundColor3 = Color3.fromRGB(10, 11, 14),
					BackgroundTransparency = (i == index) and 0.05 or 0.35, BorderSizePixel = 0, Text = "", AutoButtonColor = false }, cards)
				new("UIStroke", { Color = (i == index) and CONFIG.Green or CONFIG.Border, Transparency = (i == index) and 0.2 or 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
				for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
					local ap = Vector2.new(c[1], c[2])
					new("Frame", { AnchorPoint = ap, Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(9, 2), BackgroundColor3 = CONFIG.White, BorderSizePixel = 0, ZIndex = 4 }, card)
					new("Frame", { AnchorPoint = ap, Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(2, 9), BackgroundColor3 = CONFIG.White, BorderSizePixel = 0, ZIndex = 4 }, card)
				end
				text(card, { Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(52, 20), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
					Text = "[T-" .. (ROMAN[g.Tier or 1] or tostring(g.Tier)) .. "]", ZIndex = 3 })
				local nm = text(card, { Position = UDim2.fromOffset(56, 6), Size = UDim2.new(1, -140, 0, 24), TextSize = 16, Text = g.Name, TextColor3 = g.Color, TextScaled = false, ZIndex = 3 })
				new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 10 }, nm); nm.TextScaled = true
				text(card, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(84, 20), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right,
					Text = "[ " .. slotWord(g) .. " ]", ZIndex = 3 })
				new("Frame", { Position = UDim2.new(0, 10, 0, 34), Size = UDim2.new(1, -20, 0, 1), BackgroundColor3 = CONFIG.Border, BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 3 }, card)
				text(card, { Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 1, -50), TextSize = 16, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
					TextYAlignment = Enum.TextYAlignment.Top, Text = g.Desc or "", FontFace = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold), ZIndex = 3 })
				card.MouseEnter:Connect(function() if i ~= index then card.BackgroundTransparency = 0.15 end end)
				card.MouseLeave:Connect(function() if i ~= index then card.BackgroundTransparency = 0.35 end end)
				card.Activated:Connect(function() index = i; say(""); render(); renderList() end)
			end
		end
	end
	emptyNote.Visible = (n == 0)
	emptyNote.Text = (listTab == "Gear") and "No gear matches" or "Nothing here yet"
end
for name, t in pairs(tabButtons) do t.b.Activated:Connect(function() listTab = name; renderList() end) end
searchBox:GetPropertyChangedSignal("Text"):Connect(renderList)
listClose.Activated:Connect(function() panel.Visible = false end)
-- the list opens and closes with the crafting panel, and follows the chevron
panel:GetPropertyChangedSignal("Visible"):Connect(function() listPanel.Visible = panel.Visible; if panel.Visible then renderList() end end)
nextBtn.Activated:Connect(function() renderList() end)

-- after every roll: update counts, the pinned tracker, and auto-craft
player:GetAttributeChangedSignal("Rolls"):Connect(function()
	if not (autoOn or pinned or panel.Visible) then return end
	task.wait(0.4)
	reload()
	if autoOn then
		local g = current()
		if g and (not data.owned[g.Name] or g.Stack) and Gear.CanCraft(g, data.inv, data.owned) then
			local ok, msg = Craft:InvokeServer(g.Name)
			say(msg); reload()
		end
	end
	if panel.Visible then render() end
	renderTracker()
end)

local function open()
	if not autoOn then index = nil end -- start on "[ Select a Recipe ]"
	reload()
	say("")
	render(); renderTracker()
	local v = workspace.CurrentCamera.ViewportSize
	local target = math.clamp(math.min(v.Y / (CONFIG.Height + 120), v.X / (CONFIG.Width + LIST_W + 260)), 0.6, 1.4)
	panel.Visible = true
	scale.Scale = target * 0.9
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Scale = target }):Play()
end
---------------------------------------------------------------- talking to Max: the dialogue before the shop
-- A wide dark box along the bottom: Max's portrait, his name, typed-out text ("Click to skip."), and the choices
-- [ Open ] (the workshop), "Who are you?" (he answers; "..." goes back) and [ Leave ]. The camera turns to
-- Max while you talk and shop, and the roll bar hides; everything comes back when you leave or close the shop.
local DIALOGUE = {
	Name = "Max",
	Greeting = "Welcome to my workshop! What do you need?",
	-- "Who are you?": Max tells his story, one line per "..." click
	WhoAreYou = {
		"Me? Just a normal shop keeper... or so the sign says.",
		"Truth is, I rolled a Giant once. Hit my head on this very roof. Twice.",
		"So I rolled back down to Average and started building gear instead.",
		"Bring me your spare heights and I'll turn them into something lucky.",
		"And if my gauntlet ever lands on 7-7-7... you didn't hear it from me.",
	},
	-- "The ruins on Mars?": Max on the wrecked workshop on Mars, and the old man in it who says he's Max too
	Ruins = {
		"You flew to Mars and found a wrecked workshop up there? One that looks just like mine?",
		"And there's an old man with a beard living in it... who says HIS name is Max?",
		"Thing is... you say he knows my gauntlet trick. NOBODY knows my gauntlet trick.",
		"...Nah. Just a coincidence. Probably.",
	},
	CharDelay = 0.025, -- seconds per letter
}
local SAR = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local RED = Color3.fromRGB(255, 70, 80)
local dlg = new("Frame", { Name = "Dialogue", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(820, 270),
	BackgroundTransparency = 1, Visible = false }, gui)
local dlgScale = new("UIScale", {}, dlg)
local box = frame(dlg, { Name = "Box", Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 0.35 })
local portrait = frame(box, { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(176, 176), BackgroundColor3 = Color3.fromRGB(26, 28, 36), BackgroundTransparency = 0.15 })
local pvp = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(165, 165, 170),
	LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.4, -1, -0.8) }, portrait)
local pcam = new("Camera", { FieldOfView = 30 }, pvp)
pvp.CurrentCamera = pcam
text(box, { Position = UDim2.fromOffset(204, 12), Size = UDim2.new(1, -220, 0, 34), TextSize = 36, Text = DIALOGUE.Name, FontFace = SAR, TextXAlignment = Enum.TextXAlignment.Left })
new("Frame", { Position = UDim2.fromOffset(204, 50), Size = UDim2.new(1, -230, 0, 1), BackgroundColor3 = CONFIG.White, BackgroundTransparency = 0.55, BorderSizePixel = 0 }, box)
local lineLabel = text(box, { Position = UDim2.fromOffset(204, 62), Size = UDim2.new(1, -222, 0, 96), TextSize = 27, Text = "", FontFace = SAR, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
local skipLabel = text(box, { Position = UDim2.fromOffset(204, 168), Size = UDim2.fromOffset(220, 18), TextSize = 15, Text = "Click to skip.", FontFace = SAR,
	TextColor3 = CONFIG.Dim, TextXAlignment = Enum.TextXAlignment.Left })
local skipBtn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 1 }, box)

local choices = new("Frame", { Position = UDim2.fromOffset(0, 214), Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1 }, dlg)
local function choice(label, color, x, w)
	local b, l = pixelButton(choices, label, { Position = UDim2.new(x, x > 0 and 4 or 0, 0, 0), Size = UDim2.new(w, -6, 1, 0), ZIndex = 2 })
	l.FontFace = SAR; l.TextSize = 36; l.TextColor3 = color
	b:FindFirstChildOfClass("UIStroke").Color = color
	return b
end
local openChoice = choice("[ Open ]", CONFIG.Green, 0, 0.22)
local whoChoice = choice("Who are you?", CONFIG.White, 0.22, 0.28)
local ruinsChoice = choice("Ruins on Mars?", Color3.fromRGB(255, 220, 104), 0.5, 0.28)
local leaveChoice = choice("[ Leave ]", RED, 0.78, 0.22)
for _, b in ipairs({ openChoice, whoChoice, ruinsChoice, leaveChoice }) do -- (four in a row: a bit smaller text)
	local l = b:FindFirstChildWhichIsA("TextLabel", true); if l then l.TextSize = 28 end
end
local moreChoice = choice("...", CONFIG.White, 0, 1)
moreChoice.Visible = false

-- portrait: a copy of Max, framed on his head and shoulders
local function buildPortrait()
	for _, c in ipairs(pvp:GetChildren()) do if c:IsA("Model") then c:Destroy() end end
	local max = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("MaxShopkeeper")
	if not max then return end
	local was = max.Archivable; max.Archivable = true
	local ok, c = pcall(function() return max:Clone() end)
	max.Archivable = was
	if not ok or not c then return end
	for _, d in ipairs(c:GetDescendants()) do if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") then d:Destroy() end end
	c.Parent = pvp
	local head = c:FindFirstChild("Head")
	if head then
		local f = head.CFrame
		local k = head.Size.Y / 1.25 -- Max's size (his head is 1.25 studs at full size)
		pcam.CFrame = CFrame.lookAt(f.Position + f.LookVector * 8 * k + Vector3.new(0, 0.2 * k, 0), f.Position - Vector3.new(0, 0.9 * k, 0))
	end
end

-- typed-out text (click the box to skip)
local typing
local function speak(str)
	local my = { skip = false }
	typing = my
	lineLabel.Text = ""
	skipLabel.Visible = true
	task.spawn(function()
		for i = 1, #str do
			if typing ~= my then return end
			if my.skip then break end
			lineLabel.Text = string.sub(str, 1, i)
			task.wait(DIALOGUE.CharDelay)
		end
		if typing == my then lineLabel.Text = str; typing = nil; skipLabel.Visible = false end
	end)
end
skipBtn.Activated:Connect(function() if typing then typing.skip = true end end)

-- the camera turns to Max; the roll bar hides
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
local focused = false
local function focusMax()
	local max = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("MaxShopkeeper")
	local head = max and max:FindFirstChild("Head")
	local char = player.Character
	local myHead = char and char:FindFirstChild("Head")
	if not head or not myHead then return end
	local s = 1; pcall(function() s = char:GetScale() end)
	local d = head.Position - myHead.Position
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) end
	flat = flat.Unit
	local right = flat:Cross(Vector3.yAxis)
	local cam = workspace.CurrentCamera
	local from = myHead.Position - flat * 5 * s + Vector3.new(0, 1.5 * s, 0) + right * 1.5 * s -- behind your shoulder, looking at Max
	cam.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { CFrame = CFrame.lookAt(from, head.Position) }):Play()
	focused = true
end
local function endFocus()
	if not focused then return end
	focused = false
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end
end

local function showMain()
	openChoice.Visible, whoChoice.Visible, leaveChoice.Visible, ruinsChoice.Visible = true, true, true, true
	moreChoice.Visible = false
	speak(DIALOGUE.Greeting)
end
local function startDialogue()
	if dlg.Visible or panel.Visible then return end
	local v = workspace.CurrentCamera.ViewportSize
	dlgScale.Scale = math.clamp(math.min(v.X / 1150, v.Y / 680), 0.45, 1)
	buildPortrait()
	hideHud(true)
	focusMax()
	dlg.Visible = true
	showMain()
end
local function endDialogue()
	typing = nil
	dlg.Visible = false
end
local story, storyLines = 0, DIALOGUE.WhoAreYou
local function tell(lines)
	openChoice.Visible, whoChoice.Visible, leaveChoice.Visible, ruinsChoice.Visible = false, false, false, false
	moreChoice.Visible = true
	story, storyLines = 1, lines
	speak(lines[1])
end
whoChoice.Activated:Connect(function() tell(DIALOGUE.WhoAreYou) end)
ruinsChoice.Activated:Connect(function() tell(DIALOGUE.Ruins) end)
moreChoice.Activated:Connect(function()
	if typing then typing.skip = true; return end -- first click finishes the line
	story += 1
	if story <= #storyLines then speak(storyLines[story]) else showMain() end
end)
leaveChoice.Activated:Connect(function() endDialogue(); endFocus(); hideHud(false) end)
openChoice.Activated:Connect(function() endDialogue(); open() end)
-- closing the shop ends the visit
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	if not panel.Visible and not dlg.Visible then endFocus(); hideHud(false) end
end)
player.CharacterRemoving:Connect(function() if dlg.Visible then endDialogue() end; panel.Visible = false; endFocus(); hideHud(false) end)
OpenShop.OnClientEvent:Connect(startDialogue)

-- no rolling while you use the workshop (RollClient reads "ShopOpen"); opening it switches auto roll off
local function shopState()
	local open = dlg.Visible or panel.Visible
	if open and not player:GetAttribute("ShopOpen") and player:GetAttribute("AutoRolling") then
		player:SetAttribute("StopAutoRoll", (player:GetAttribute("StopAutoRoll") or 0) + 1)
	end
	player:SetAttribute("ShopOpen", open or nil)
end
dlg:GetPropertyChangedSignal("Visible"):Connect(shopState)
panel:GetPropertyChangedSignal("Visible"):Connect(shopState)
