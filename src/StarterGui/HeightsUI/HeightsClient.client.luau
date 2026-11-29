-- Height Storage (StarterGui.HeightsUI) - laid out like the reference "Aura Storage" window:
--   header "Height Storage" + X
--   left (30%): the selected height (name in its colour, "1 in N", up/down arrows to step through the list, a
--               favourite star); [ Information ] (rolled at, luck, time discovered); Equip / Remove / Lock
--   right (70%): tabs Regular / Special (with counts), search bar with sort A-Z, favourites-only and reverse
--               buttons, and a grid of cards - one card per stored copy, so duplicates show separately
-- Regular = heights more common than 1 in 1,000; Special = 1 in 1,000 and rarer.
-- Data: ReplicatedStorage.HeightRNG.GetStorage (every stored copy with its record) and StorageAction (equip /
-- remove / lock / fav, all checked on the server). There's no storage limit, so there's no Storage Upgrade.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local gui = script.Parent
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local GetStorage, StorageAction = folder:WaitForChild("GetStorage"), folder:WaitForChild("StorageAction")

---------------------------------------------------------------- look (change here)
local CONFIG = {
	Title = "Height Storage",
	SpecialFrom = 1000, -- "1 in N" from which a height goes in the Special tab
	TitleFont = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold),
	LabelFont = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.SemiBold),
	TextFont = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Regular),
	Text = Color3.fromHex("F5F3FF"),
	Outline = Color3.fromHex("B8B8C3"),
	Panel = Color3.fromHex("08070F"),
	TabOn = Color3.fromHex("C9BCFF"),
	Equip = Color3.fromHex("83FF72"),
	Remove = Color3.fromHex("FF83AE"),
	Lock = Color3.fromHex("83BFFF"),
	Star = Color3.fromHex("39A7E8"),
	Placeholder = Color3.fromHex("777580"),
	Dim = Color3.fromRGB(120, 118, 132),
	Batch = 120, -- cards drawn at a time (more are added as you scroll down)
}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function brackets(f, color, L, out)
	out = out or 2
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ap = Vector2.new(c[1], c[2])
		local off = Vector2.new(c[1] == 0 and -out or out, c[2] == 0 and -out or out)
		new("Frame", { Name = "Bracket", AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(L, 2), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 8 }, f)
		new("Frame", { Name = "Bracket", AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(2, L), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 8 }, f)
	end
end
local function box(parent, props)
	local f = new("Frame", props, parent)
	f.BackgroundColor3 = props.BackgroundColor3 or CONFIG.Panel
	f.BackgroundTransparency = props.BackgroundTransparency or 1
	f.BorderSizePixel = 0
	new("UIStroke", { Color = CONFIG.Outline, Transparency = 0.45, Thickness = 1 }, f)
	brackets(f, Color3.new(1, 1, 1), 10)
	return f
end
local function label(parent, props)
	local t = new("TextLabel", props, parent)
	t.BackgroundTransparency = 1
	t.TextColor3 = props.TextColor3 or CONFIG.Text
	t.FontFace = props.FontFace or CONFIG.LabelFont
	return t
end
-- a full-width action button: coloured text and border, dark tint of the same colour
local function actionButton(parent, text, color, y)
	local b = new("TextButton", { Position = UDim2.new(0, 12, 0, y), Size = UDim2.new(1, -24, 0, 30), BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.82),
		BackgroundTransparency = 0.1, BorderSizePixel = 0, Text = text, FontFace = CONFIG.LabelFont, TextSize = 18, TextColor3 = color, AutoButtonColor = true }, parent)
	new("UIStroke", { Color = color, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	brackets(b, color, 7, 1)
	return b
end

---------------------------------------------------------------- HUD button (left side, same white tile as the others)
local INK = Color3.fromRGB(15, 15, 18)
local hud = new("TextButton", { Name = "HeightsButton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 71), Size = UDim2.fromOffset(46, 46),
	BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Text = "", AutoButtonColor = true }, gui)
new("UIScale", { Scale = 0.8 }, hud)
new("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hud)
brackets(hud, INK, 8)
do -- a measuring ruler with tick marks
	local ruler = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.fromOffset(12, 25), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, hud)
	new("UIStroke", { Color = INK, Thickness = 1.5 }, ruler)
	for k = 0, 5 do
		new("Frame", { Position = UDim2.fromOffset(0, 2 + k * 4), Size = UDim2.fromOffset((k % 2 == 0) and 7 or 4, 1.5), BackgroundColor3 = INK, BorderSizePixel = 0 }, ruler)
	end
end
new("TextLabel", { Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -13), BackgroundTransparency = 1, Text = "Heights", TextSize = 9, FontFace = CONFIG.TitleFont, TextColor3 = INK }, hud)
---------------------------------------------------------------- the window
local panel = new("Frame", { Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 40, 0.5, 0), Size = UDim2.fromOffset(960, 530),
	BackgroundColor3 = CONFIG.Panel, BackgroundTransparency = 0.22, BorderSizePixel = 0, Visible = false }, gui)
local uiscale = new("UIScale", {}, panel)
new("UIStroke", { Color = CONFIG.Outline, Transparency = 0.35, Thickness = 1 }, panel)
brackets(panel, Color3.new(1, 1, 1), 14)
label(panel, { Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 40), Text = CONFIG.Title, FontFace = CONFIG.TitleFont, TextSize = 32 })
local closeBtn = new("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(36, 36), BackgroundTransparency = 1,
	Text = "X", FontFace = CONFIG.TitleFont, TextSize = 30, TextColor3 = CONFIG.Text }, panel)

-- left: selected height
local LEFT_W = 274
local sel = box(panel, { Name = "Selected", Position = UDim2.fromOffset(12, 50), Size = UDim2.fromOffset(LEFT_W, 92) })
for _, y in ipairs({ 9, 82 }) do -- the thin lines either side of the arrows
	new("Frame", { Position = UDim2.fromOffset(10, y), Size = UDim2.new(0.5, -28, 0, 1), BackgroundColor3 = CONFIG.Text, BackgroundTransparency = 0.5, BorderSizePixel = 0 }, sel)
	new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, y), Size = UDim2.new(0.5, -28, 0, 1), BackgroundColor3 = CONFIG.Text, BackgroundTransparency = 0.5, BorderSizePixel = 0 }, sel)
end
local upBtn = new("TextButton", { Name = "Up", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(30, 18), BackgroundTransparency = 1,
	Text = "\u{25B2}", TextSize = 14, FontFace = CONFIG.TextFont, TextColor3 = CONFIG.Text }, sel)
local downBtn = new("TextButton", { Name = "Down", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(30, 18), BackgroundTransparency = 1,
	Text = "\u{25BC}", TextSize = 14, FontFace = CONFIG.TextFont, TextColor3 = CONFIG.Text }, sel)
local selName = label(sel, { Position = UDim2.fromOffset(10, 20), Size = UDim2.new(1, -20, 0, 36), Text = "", TextSize = 30, FontFace = CONFIG.TextFont })
local selChance = label(sel, { Position = UDim2.fromOffset(10, 56), Size = UDim2.new(1, -20, 0, 18), Text = "", TextSize = 15, FontFace = CONFIG.TextFont })
local favBtn = new("TextButton", { Name = "Favourite", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 14), Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1,
	Text = "\u{2606}", TextSize = 22, FontFace = CONFIG.TextFont, TextColor3 = CONFIG.Star }, sel)

-- left: information
local info = box(panel, { Name = "Information", Position = UDim2.fromOffset(12, 152), Size = UDim2.fromOffset(LEFT_W, 150) })
label(info, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 24), Text = "[ Information ]", TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, FontFace = CONFIG.TitleFont })
new("Frame", { Position = UDim2.fromOffset(10, 36), Size = UDim2.new(1, -20, 0, 1), BackgroundColor3 = CONFIG.Text, BackgroundTransparency = 0.6, BorderSizePixel = 0 }, info)
local infoRolled = label(info, { Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 0, 22), Text = "", TextSize = 17, FontFace = CONFIG.TextFont, TextXAlignment = Enum.TextXAlignment.Left })
local infoLuck = label(info, { Position = UDim2.fromOffset(10, 68), Size = UDim2.new(1, -20, 0, 22), Text = "", TextSize = 17, FontFace = CONFIG.TextFont, TextXAlignment = Enum.TextXAlignment.Left })
local infoTime = label(info, { Position = UDim2.fromOffset(10, 92), Size = UDim2.new(1, -20, 0, 40), Text = "", TextSize = 14, FontFace = CONFIG.TextFont, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })

-- left: actions
local acts = box(panel, { Name = "Actions", Position = UDim2.fromOffset(12, 312), Size = UDim2.fromOffset(LEFT_W, 206) })
local equipBtn = actionButton(acts, "Equip", CONFIG.Equip, 16)
local removeBtn = actionButton(acts, "Remove", CONFIG.Remove, 55)
local lockBtn = actionButton(acts, "Lock", CONFIG.Lock, 94)
equipBtn.Name, removeBtn.Name, lockBtn.Name = "EquipButton", "RemoveButton", "LockButton" -- ("Remove" alone clashes with Instance:Remove)
local statusLabel = label(acts, { Position = UDim2.fromOffset(12, 134), Size = UDim2.new(1, -24, 0, 22), Text = "", TextSize = 15, FontFace = CONFIG.LabelFont, TextColor3 = CONFIG.Dim })
local countLabel = label(acts, { Position = UDim2.new(0, 12, 1, -34), Size = UDim2.new(0.42, -12, 0, 22), Text = "", TextSize = 15, FontFace = CONFIG.LabelFont, TextColor3 = CONFIG.Dim,
	TextXAlignment = Enum.TextXAlignment.Left })
-- more storage space for coins (server: BuyStorage; the price goes up each time)
local BuyStorage = folder:WaitForChild("BuyStorage")
local buyBtn = new("TextButton", { Name = "BuySpace", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 1, -38), Size = UDim2.new(0.58, -12, 0, 28),
	BackgroundColor3 = Color3.fromRGB(14, 16, 20), BackgroundTransparency = 0.25, BorderSizePixel = 0, AutoButtonColor = true,
	Text = "+50 space", FontFace = CONFIG.LabelFont, TextSize = 14, TextColor3 = Color3.fromRGB(255, 220, 104) }, acts)
new("UIStroke", { Color = Color3.fromRGB(255, 220, 104), Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, buyBtn)
local function showBuy()
	local cost = player:GetAttribute("StorageCost")
	buyBtn.Text = cost and string.format("+50 space  \u{00B7}  %d coins", cost) or "+50 space"
end
player:GetAttributeChangedSignal("StorageCost"):Connect(showBuy)
player:GetAttributeChangedSignal("StorageCap"):Connect(function() -- (bought space: the count updates straight away)
	local used, cap = player:GetAttribute("StorageUsed"), player:GetAttribute("StorageCap")
	if used and cap then countLabel.Text = string.format("%d / %d stored", used, cap) end
end)
showBuy()
local buying = false
buyBtn.Activated:Connect(function()
	if buying then return end
	buying = true
	local ok, done, msg = pcall(function() return BuyStorage:InvokeServer() end)
	buyBtn.Text = (ok and msg) and tostring(msg) or "Try again"
	task.delay(1.6, function() buying = false; showBuy() end)
end)

-- right: tabs
local RIGHT_X = 12 + LEFT_W + 12
local RIGHT_W = 960 - RIGHT_X - 12
local function tabButton(text, x)
	local b = new("TextButton", { Position = UDim2.fromOffset(x, 50), Size = UDim2.fromOffset(RIGHT_W / 2 - 4, 26), BackgroundColor3 = CONFIG.Panel, BackgroundTransparency = 0.3,
		BorderSizePixel = 0, Text = text, FontFace = CONFIG.LabelFont, TextSize = 16, TextColor3 = CONFIG.Text, AutoButtonColor = true }, panel)
	new("UIStroke", { Color = CONFIG.Outline, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	brackets(b, Color3.new(1, 1, 1), 7, 1)
	return b
end
local tabRegular = tabButton("Regular", RIGHT_X)
local tabSpecial = tabButton("Special", RIGHT_X + RIGHT_W / 2 + 4)
tabRegular.Name, tabSpecial.Name = "TabRegular", "TabSpecial"

-- right: search + sort controls
local searchBar = new("Frame", { Name = "SearchBar", Position = UDim2.fromOffset(RIGHT_X, 82), Size = UDim2.fromOffset(RIGHT_W, 26), BackgroundColor3 = CONFIG.Panel,
	BackgroundTransparency = 0.3, BorderSizePixel = 0 }, panel)
new("UIStroke", { Color = CONFIG.Outline, Transparency = 0.45 }, searchBar)
brackets(searchBar, Color3.new(1, 1, 1), 7, 1)
do -- magnifying glass
	local ring = new("Frame", { Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(11, 11), BackgroundTransparency = 1 }, searchBar)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
	new("UIStroke", { Color = CONFIG.Text, Thickness = 2 }, ring)
	new("Frame", { Position = UDim2.fromOffset(19, 17), Size = UDim2.fromOffset(6, 2), Rotation = 45, BackgroundColor3 = CONFIG.Text, BorderSizePixel = 0 }, searchBar)
end
local search = new("TextBox", { Name = "Search", Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -120, 1, 0), BackgroundTransparency = 1, Text = "", PlaceholderText = "Search...",
	FontFace = CONFIG.TextFont, TextSize = 16, TextColor3 = CONFIG.Text, PlaceholderColor3 = CONFIG.Placeholder, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false }, searchBar)
local function tool(name, text, x, color)
	return new("TextButton", { Name = name, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0), Size = UDim2.fromOffset(24, 22), BackgroundTransparency = 1,
		Text = text, RichText = true, FontFace = CONFIG.TitleFont, TextSize = 17, TextColor3 = color }, searchBar)
end
local sortAZ = tool("SortAZ", "<u>A</u>", -62, CONFIG.Text)
local favOnly = tool("FavOnly", "\u{2605}", -36, CONFIG.Star)
local reverse = tool("Reverse", "\u{21C6}", -8, CONFIG.Text)

-- right: the grid
local gridBox = box(panel, { Name = "GridBox", Position = UDim2.fromOffset(RIGHT_X, 116), Size = UDim2.fromOffset(RIGHT_W, 402) })
local grid = new("ScrollingFrame", { Name = "Grid", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 5, ScrollBarImageColor3 = CONFIG.Outline, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, gridBox)
new("UIGridLayout", { CellSize = UDim2.fromOffset(66, 66), CellPadding = UDim2.fromOffset(13, 13), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
new("UIPadding", { PaddingTop = UDim.new(0, 14), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 14) }, grid)
local emptyNote = label(gridBox, { Position = UDim2.fromOffset(20, 20), Size = UDim2.new(1, -40, 0, 40), Text = "", TextSize = 17, FontFace = CONFIG.TextFont, TextColor3 = CONFIG.Placeholder,
	TextWrapped = true, Visible = false })

-- remove confirmation
local confirm = new("Frame", { Name = "Confirm", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 150),
	BackgroundColor3 = CONFIG.Panel, BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false, ZIndex = 20 }, panel)
new("UIStroke", { Color = CONFIG.Remove, Transparency = 0.3 }, confirm)
brackets(confirm, CONFIG.Remove, 10)
local confirmText = label(confirm, { Position = UDim2.fromOffset(16, 14), Size = UDim2.new(1, -32, 0, 70), Text = "", TextSize = 19, TextWrapped = true, ZIndex = 21, RichText = true })
local confirmYes = new("TextButton", { Name = "Yes", Position = UDim2.new(0, 16, 1, -46), Size = UDim2.new(0.5, -22, 0, 32), BackgroundColor3 = CONFIG.Remove:Lerp(Color3.new(0, 0, 0), 0.8),
	BorderSizePixel = 0, Text = "Remove", FontFace = CONFIG.LabelFont, TextSize = 18, TextColor3 = CONFIG.Remove, ZIndex = 21 }, confirm)
new("UIStroke", { Color = CONFIG.Remove, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, confirmYes)
local confirmNo = new("TextButton", { Name = "No", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 1, -46), Size = UDim2.new(0.5, -22, 0, 32), BackgroundColor3 = Color3.fromRGB(20, 20, 26),
	BorderSizePixel = 0, Text = "Cancel", FontFace = CONFIG.LabelFont, TextSize = 18, TextColor3 = CONFIG.Text, ZIndex = 21 }, confirm)
new("UIStroke", { Color = CONFIG.Outline, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, confirmNo)
---------------------------------------------------------------- data
local data = { copies = {}, equipped = "Average", rolls = 0 }
local tab = "Regular"
local alphabetical, reversed, favouritesOnly = false, false, false
local list = {}        -- what the grid shows: { h = height, c = copy record }
local selectedId       -- the selected copy's id
local cards = {}       -- [id] = card
local drawn = 0
local busy = false

local function isSpecial(h) return h.Chance >= CONFIG.SpecialFrom end
local function selectedEntry()
	for i, e in ipairs(list) do if e.c.id == selectedId then return e, i end end
	return nil
end

local function buildList()
	local q = string.lower(search.Text or "")
	list = {}
	local counts = { Regular = 0, Special = 0 }
	for name, copies in pairs(data.copies or {}) do
		local h = Heights.ByName[name]
		if h then
			local which = isSpecial(h) and "Special" or "Regular"
			counts[which] += #copies
			if which == tab and (q == "" or string.find(string.lower(h.Name), q, 1, true)) then
				for _, c in ipairs(copies) do
					if not favouritesOnly or c.f then table.insert(list, { h = h, c = c }) end
				end
			end
		end
	end
	table.sort(list, function(a, b)
		local before
		if alphabetical then
			if a.h.Name ~= b.h.Name then before = a.h.Name < b.h.Name else before = a.c.id > b.c.id end
		else -- rarest first, then newest first
			if a.h.Index ~= b.h.Index then before = a.h.Index > b.h.Index else before = a.c.id > b.c.id end
		end
		if reversed then return not before end
		return before
	end)
	tabRegular.Text = string.format("Regular [ %d ]", counts.Regular)
	tabSpecial.Text = string.format("Special [ %d ]", counts.Special)
	local cap = player:GetAttribute("StorageCap")
	countLabel.Text = cap and string.format("%d / %d stored", counts.Regular + counts.Special, cap)
		or string.format("%d stored in total", counts.Regular + counts.Special)
end

---------------------------------------------------------------- cards
local function styleCard(card, e)
	local on = e.c.id == selectedId
	card.BackgroundTransparency = on and 0.35 or 0.62
	card.BackgroundColor3 = on and Color3.fromRGB(150, 150, 166) or Color3.fromRGB(120, 120, 132)
	card.UIStroke.Transparency = on and 0.05 or 1
	card.Lock.Visible = e.c.k == true
	card.Star.Visible = e.c.f == true
	card.Equipped.Visible = (data.equipped == e.h.Name)
end

local showSelected -- (below)
local function makeCard(e, order)
	local card = new("TextButton", { Name = "Card", LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(120, 120, 132), BackgroundTransparency = 0.62, BorderSizePixel = 0,
		Text = "", AutoButtonColor = false }, grid)
	new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	brackets(card, Color3.new(1, 1, 1), 8, 1)
	local name = new("TextLabel", { Name = "HeightName", Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3), BackgroundTransparency = 1, Text = e.h.Name, TextScaled = true }, card)
	new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 8 }, name)
	Heights.Style(name, e.h)
	-- markers: favourite star (top left), equipped dot (top right), padlock (bottom right)
	new("TextLabel", { Name = "Star", Position = UDim2.fromOffset(3, 1), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Text = "\u{2605}", TextSize = 13,
		FontFace = CONFIG.TextFont, TextColor3 = CONFIG.Star, Visible = false, ZIndex = 3 }, card)
	local dot = new("Frame", { Name = "Equipped", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = CONFIG.Equip,
		BorderSizePixel = 0, Visible = false, ZIndex = 3 }, card)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	local lock = new("Frame", { Name = "Lock", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -4), Size = UDim2.fromOffset(10, 12), BackgroundTransparency = 1, Visible = false, ZIndex = 3 }, card)
	local shackle = new("Frame", { Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 1, ZIndex = 3 }, lock)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, shackle)
	new("UIStroke", { Color = CONFIG.Lock, Thickness = 1.5 }, shackle)
	new("Frame", { Position = UDim2.fromOffset(0, 5), Size = UDim2.fromOffset(10, 7), BackgroundColor3 = CONFIG.Lock, BorderSizePixel = 0, ZIndex = 4 }, lock)
	card.Activated:Connect(function()
		selectedId = e.c.id
		for id, c in pairs(cards) do if c.e then styleCard(c.card, c.e) end end
		showSelected()
	end)
	cards[e.c.id] = { card = card, e = e }
	styleCard(card, e)
end

local function drawMore()
	local upto = math.min(#list, drawn + CONFIG.Batch)
	for i = drawn + 1, upto do makeCard(list[i], i) end
	drawn = upto
end

local function redraw()
	for _, c in pairs(cards) do c.card:Destroy() end
	table.clear(cards)
	drawn = 0
	drawMore()
	emptyNote.Visible = #list == 0
	emptyNote.Text = favouritesOnly and "No favourites here yet. Select a height and press the star to favourite it."
		or (tab == "Special" and "No special heights yet. Roll a 1 in 1,000 or rarer!" or "Nothing stored yet. Every roll you keep is stored here.")
end
-- draw more cards as you scroll near the bottom
grid:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
	if drawn < #list and grid.CanvasPosition.Y + grid.AbsoluteSize.Y >= grid.AbsoluteCanvasSize.Y - 160 then drawMore() end
end)
---------------------------------------------------------------- the left side
local function setEnabled(b, on)
	b.AutoButtonColor = on
	b.TextTransparency = on and 0 or 0.55
	b.BackgroundTransparency = on and 0.1 or 0.5
end

local function luckText(l)
	if not l then return "unknown" end
	if l == math.floor(l) then return tostring(l) end
	return string.format("%.2f", l):gsub("0$", "")
end

showSelected = function()
	local e = selectedEntry()
	local stroke = selName:FindFirstChild("HeightStroke"); if stroke then stroke:Destroy() end
	local grad = selName:FindFirstChild("HeightGradient"); if grad then grad:Destroy() end
	if not e then
		selName.Text = "None"; selName.TextColor3 = CONFIG.Dim; selName.FontFace = CONFIG.TextFont
		selChance.Text = "Select a height"; selChance.TextColor3 = CONFIG.Dim
		infoRolled.Text = "Rolled at: -"; infoLuck.Text = "With luck of -"; infoTime.Text = "Time Discovered: -"
		favBtn.Visible = false
		for _, b in ipairs({ equipBtn, removeBtn, lockBtn }) do setEnabled(b, false) end
		equipBtn.Text = "Equip"; lockBtn.Text = "Lock"
		return
	end
	local h, c = e.h, e.c
	selName.Text = h.Name
	Heights.Style(selName, h)
	selChance.Text = Heights.FormatChance(h.Chance); selChance.TextColor3 = h.Color
	infoRolled.Text = c.r and ("Rolled at: " .. c.r .. " Rolls") or "Rolled at: before records"
	infoLuck.Text = "With luck of " .. luckText(c.l)
	infoTime.Text = c.t and ("Time Discovered: " .. DateTime.fromUnixTimestamp(c.t):FormatLocalTime("LLL", "en-us")) or "Time Discovered: before records"
	favBtn.Visible = true
	favBtn.Text = c.f and "\u{2605}" or "\u{2606}"
	local equipped = data.equipped == h.Name
	equipBtn.Text = equipped and "Equipped" or "Equip"
	setEnabled(equipBtn, not equipped)
	setEnabled(removeBtn, not c.k)
	setEnabled(lockBtn, true)
	lockBtn.Text = c.k and "Unlock" or "Lock"
end

local function setTab(t)
	tab = t
	for name, b in pairs({ Regular = tabRegular, Special = tabSpecial }) do
		local on = name == t
		b.TextColor3 = on and CONFIG.TabOn or CONFIG.Text
		b.BackgroundColor3 = on and Color3.fromRGB(46, 38, 82) or CONFIG.Panel
		b.BackgroundTransparency = on and 0.35 or 0.3
	end
end

local function render(keepScroll)
	local scroll = grid.CanvasPosition
	buildList()
	if not selectedEntry() then selectedId = list[1] and list[1].c.id or nil end
	redraw()
	if keepScroll then
		while drawn < #list and grid.AbsoluteCanvasSize.Y < scroll.Y + grid.AbsoluteSize.Y do drawMore(); task.wait() end
		grid.CanvasPosition = scroll
	end
	showSelected()
	sortAZ.TextColor3 = alphabetical and CONFIG.TabOn or CONFIG.Text
	favOnly.TextTransparency = favouritesOnly and 0 or 0.45
	reverse.TextColor3 = reversed and CONFIG.TabOn or CONFIG.Text
end

local function refresh(keepScroll)
	local ok, res = pcall(function() return GetStorage:InvokeServer() end)
	if ok and res then data = res; data.copies = data.copies or {} end
	render(keepScroll)
end

local function say(msg, color)
	statusLabel.Text = msg or ""
	statusLabel.TextColor3 = color or CONFIG.Dim
end

local function act(action)
	local e = selectedEntry()
	if not e or busy then return end
	busy = true
	local ok, okAct, msg = pcall(function() return StorageAction:InvokeServer(action, e.h.Name, e.c.id) end)
	busy = false
	if ok then say(msg, okAct and CONFIG.Text or CONFIG.Remove) end
	if ok and okAct then
		if action == "remove" then
			local _, i = selectedEntry()
			local nxt = list[(i or 0) + 1] or list[(i or 0) - 1]
			selectedId = nxt and nxt.c.id or nil
		end
		refresh(true)
	end
end

---------------------------------------------------------------- controls
equipBtn.Activated:Connect(function() if equipBtn.AutoButtonColor then act("equip") end end)
lockBtn.Activated:Connect(function() if lockBtn.AutoButtonColor then act("lock") end end)
favBtn.Activated:Connect(function() act("fav") end)
removeBtn.Activated:Connect(function()
	local e = selectedEntry()
	if not e then return end
	if e.c.k then say("Unlock it first", CONFIG.Remove); return end
	confirmText.Text = string.format("Remove this <font color=\"#%s\">%s</font>?\nIt can't be undone.", e.h.Color:ToHex(), e.h.Name)
	confirm.Visible = true
end)
confirmYes.Activated:Connect(function() confirm.Visible = false; act("remove") end)
confirmNo.Activated:Connect(function() confirm.Visible = false end)

local function step(dir)
	if #list == 0 then return end
	local _, i = selectedEntry()
	i = math.clamp((i or 0) + dir, 1, #list)
	while i > drawn do drawMore() end
	selectedId = list[i].c.id
	for _, c in pairs(cards) do styleCard(c.card, c.e) end
	showSelected()
	-- keep the selected card in view
	local card = cards[selectedId] and cards[selectedId].card
	if card then
		local top = card.AbsolutePosition.Y - grid.AbsolutePosition.Y + grid.CanvasPosition.Y
		if top < grid.CanvasPosition.Y then grid.CanvasPosition = Vector2.new(0, top - 14)
		elseif top + card.AbsoluteSize.Y > grid.CanvasPosition.Y + grid.AbsoluteSize.Y then
			grid.CanvasPosition = Vector2.new(0, top + card.AbsoluteSize.Y - grid.AbsoluteSize.Y + 14)
		end
	end
end
upBtn.Activated:Connect(function() step(-1) end)
downBtn.Activated:Connect(function() step(1) end)

tabRegular.Activated:Connect(function() setTab("Regular"); selectedId = nil; grid.CanvasPosition = Vector2.zero; render() end)
tabSpecial.Activated:Connect(function() setTab("Special"); selectedId = nil; grid.CanvasPosition = Vector2.zero; render() end)
sortAZ.Activated:Connect(function() alphabetical = not alphabetical; render() end)
favOnly.Activated:Connect(function() favouritesOnly = not favouritesOnly; render() end)
reverse.Activated:Connect(function() reversed = not reversed; render() end)
search:GetPropertyChangedSignal("Text"):Connect(function() grid.CanvasPosition = Vector2.zero; render() end)

---------------------------------------------------------------- open / close
local function open()
	setTab(tab)
	say("")
	confirm.Visible = false
	panel.Visible = true
	local v = workspace.CurrentCamera.ViewportSize
	local target = math.clamp(math.min((v.X - 180) / 980, v.Y / 600), 0.45, 1) -- fit beside the HUD buttons
	uiscale.Scale = target * 0.85
	TweenService:Create(uiscale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = target }):Play()
	refresh()
end
hud.Activated:Connect(function() if panel.Visible then panel.Visible = false else open() end end)
closeBtn.Activated:Connect(function() panel.Visible = false end)
-- stay up to date while open (new rolls, equipping elsewhere)
player:GetAttributeChangedSignal("Rolls"):Connect(function() if panel.Visible then task.wait(0.3); refresh(true) end end)
player:GetAttributeChangedSignal("Height"):Connect(function() if panel.Visible then refresh(true) end end)

-- hide the button during cutscenes / the intro
local rollUI = player:WaitForChild("PlayerGui"):WaitForChild("HeightRollUI")
local cut = rollUI:WaitForChild("Cutscene")
local function updateHud()
	hud.Visible = rollUI.Enabled and not cut.Visible
	if not hud.Visible then panel.Visible = false end
end
rollUI:GetPropertyChangedSignal("Enabled"):Connect(updateHud)
cut:GetPropertyChangedSignal("Visible"):Connect(updateHud)
updateHud()
setTab("Regular")
