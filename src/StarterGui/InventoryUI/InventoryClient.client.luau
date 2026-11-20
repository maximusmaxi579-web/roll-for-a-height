-- Two windows from one script (dark, see-through panels with white text and corner brackets):
--   Mode "Inventory" (StarterGui.InventoryUI): crafted gear worn in slots (Head, Back, Right hand, Left hand),
--                    tabs Gears / Items.
--   Mode "Heights"   (StarterGui.HeightsUI, a copy of this script with the attribute Mode = "Heights"): your
--                    stored heights - Equip, Delete 1, Delete All.
local MODE = script:GetAttribute("Mode") or "Inventory"
local IS_HEIGHTS = MODE == "Heights"
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local gui = script.Parent
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local Gear = require(folder:WaitForChild("Gear"))
local GetInventory, EquipGear, EquipStored, DeleteHeight = folder.GetInventory, folder.EquipGear, folder.EquipStored, folder.DeleteHeight
local Items = require(folder:WaitForChild("Items"))
local UseItem = folder:WaitForChild("UseItem")
local itemModels = ReplicatedStorage:WaitForChild("FishingModels")

local BTN = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local TXT = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Regular)
local TXTB = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Bold)
local FRED = Font.new("rbxasset://fonts/families/FredokaOne.json")
local DARK = Color3.fromRGB(10, 12, 16)
local GREY = Color3.fromRGB(45, 45, 50)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corners(frame, color, L)
	L = L or 14
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ap = Vector2.new(c[1], c[2])
		local off = Vector2.new(c[1] == 0 and -2 or 2, c[2] == 0 and -2 or 2)
		new("Frame", { Name = "Corner", AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(L, 2), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 6 }, frame)
		new("Frame", { Name = "Corner", AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(2, L), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 6 }, frame)
	end
end
local function box(props, parent)
	local f = new("Frame", props, parent)
	f.BackgroundColor3 = props.BackgroundColor3 or Color3.fromRGB(8, 9, 12)
	f.BorderSizePixel = 0
	new("UIStroke", { Color = Color3.fromRGB(200, 204, 214), Transparency = 0.55 }, f)
	corners(f, Color3.new(1, 1, 1))
	return f
end
local function button(text, size, pos, accent, parent)
	local b = new("TextButton", { Size = size, Position = pos, BackgroundColor3 = Color3.fromRGB(12, 13, 18), BackgroundTransparency = 0.25, BorderSizePixel = 0,
		Text = text, FontFace = BTN, TextSize = 18, TextColor3 = accent, AutoButtonColor = true }, parent)
	new("UIStroke", { Color = accent, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	corners(b, accent, 10)
	return b
end

---------------------------------------------------------------- HUD button (left side)
local open -- forward declaration
-- small white box, black border and lettering, with an outlined backpack icon drawn from shapes
local INK = Color3.fromRGB(15, 15, 18)
local hud = new("TextButton", { Name = IS_HEIGHTS and "HeightsButton" or "InventoryButton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, IS_HEIGHTS and 71 or -70),
	Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, BorderSizePixel = 0, Text = "", AutoButtonColor = true }, gui)
new("UIScale", { Scale = 0.8 }, hud) -- a bit smaller on screen (icon and label shrink with it)
new("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hud)
corners(hud, INK, 8)
local icon = new("Frame", { Name = "BackpackIcon", Visible = not IS_HEIGHTS, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.fromOffset(20, 24), BackgroundTransparency = 1 }, hud)
local bpZ = 1
local function bpPiece(x, y, w, h, r) -- white shape with a black outline; later pieces draw on top
	bpZ += 1
	local f = new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = bpZ }, icon)
	new("UICorner", { CornerRadius = UDim.new(0, r) }, f)
	new("UIStroke", { Color = INK, Thickness = 1.5 }, f)
end
bpPiece(0, 13, 4, 7, 1)    -- left side pocket
bpPiece(16, 13, 4, 7, 1)   -- right side pocket
bpPiece(3, 0, 3, 4, 1)     -- left strap tab
bpPiece(14, 0, 3, 4, 1)    -- right strap tab
bpPiece(7, 0, 6, 4, 2)     -- top handle
bpPiece(2, 2, 16, 22, 5)   -- body
bpPiece(2, 2, 16, 9, 5)    -- flap
bpPiece(8, 8, 4, 5, 1)     -- clasp
bpPiece(5, 15, 10, 6, 2)   -- front pocket
new("TextLabel", { Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -13), BackgroundTransparency = 1, Text = MODE, TextSize = 9, FontFace = BTN, TextColor3 = INK }, hud)
if IS_HEIGHTS then -- a measuring ruler with tick marks
	local ruler = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.fromOffset(12, 25), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, hud)
	new("UIStroke", { Color = INK, Thickness = 1.5 }, ruler)
	for k = 0, 5 do
		new("Frame", { Position = UDim2.fromOffset(0, 2 + k * 4), Size = UDim2.fromOffset((k % 2 == 0) and 7 or 4, 1.5), BackgroundColor3 = INK, BorderSizePixel = 0 }, ruler)
	end
end

---------------------------------------------------------------- window
local panel = box({ Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 40, 0.5, 0), Size = UDim2.fromOffset(960, 530), -- (shifted right, clear of the HUD buttons)
	BackgroundTransparency = 0.15, Visible = false }, gui)
local uiscale = new("UIScale", {}, panel)
new("TextLabel", { Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 4), BackgroundTransparency = 1, Text = MODE,
	FontFace = BTN, TextSize = 30, TextColor3 = Color3.new(1, 1, 1) }, panel)
local luckLabel = new("TextLabel", { Size = UDim2.fromOffset(260, 24), Position = UDim2.fromOffset(16, 14), BackgroundTransparency = 1, Text = "",
	FontFace = BTN, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(110, 230, 140), Visible = not IS_HEIGHTS }, panel)
local closeBtn = new("TextButton", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -50, 0, 6), BackgroundTransparency = 1, Text = "X",
	FontFace = BTN, TextSize = 30, TextColor3 = Color3.new(1, 1, 1) }, panel)

-- left: avatar with slots
local avatarBox = box({ Size = UDim2.fromOffset(280, 290), Position = UDim2.fromOffset(12, 56), BackgroundTransparency = 1 }, panel)
local fig = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(210, 262), BackgroundTransparency = 1 }, avatarBox)
-- the plain slate-blue mannequin (like the one in Collections): rounded head, no face, blocky torso, arms and legs
local function limb(x, y, w, h, shade, r)
	local k = shade / 100
	local f = new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromRGB(70 * k, 84 * k, 116 * k), BorderSizePixel = 0 }, fig)
	new("UICorner", { CornerRadius = UDim.new(0, r) }, f)
	return f
end
limb(0, 66, 50, 104, 88, 4); limb(160, 66, 50, 104, 88, 4)  -- arms
limb(50, 172, 55, 90, 92, 2); limb(105, 172, 55, 90, 92, 2) -- legs
limb(104, 176, 2, 86, 80, 0)                                -- seam between the legs
local headF = limb(76, 0, 58, 76, 104, 24)                  -- head (bottom tucks under the torso)
limb(50, 64, 110, 114, 100, 4)                              -- torso

local slotFrames = {}
local slotPos = { Head = { 105, -2 }, Back = { 105, 112 }, Right = { 25, 112 }, Left = { 185, 112 } } -- R = your right hand (viewer's left)
for slot, p in pairs(slotPos) do
	local f = new("TextButton", { Name = slot, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(p[1], p[2]), Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = Color3.fromRGB(78, 78, 78), BackgroundTransparency = 0.15, BorderSizePixel = 0, Text = "", AutoButtonColor = true, ZIndex = 3, Visible = not IS_HEIGHTS }, fig)
	corners(f, Color3.new(1, 1, 1), 12)
	new("TextLabel", { Name = "Letter", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = Gear.SlotLetter[slot], FontFace = BTN, TextSize = 34,
		TextColor3 = Color3.fromRGB(125, 125, 128), Visible = slot ~= "Head", ZIndex = 4 }, f) -- the head slot leaves the face showing
	new("TextLabel", { Name = "Item", Size = UDim2.new(1, -6, 0, 30), Position = UDim2.new(0, 3, 1, -32), BackgroundTransparency = 1, Text = "", FontFace = FRED,
		TextScaled = true, TextColor3 = Color3.new(1, 1, 1), ZIndex = 5 }, f)
	slotFrames[slot] = f
end

-- left bottom: details
local detail = box({ Size = UDim2.fromOffset(280, 160), Position = UDim2.fromOffset(12, 356), BackgroundTransparency = 1 }, panel)
local dTitle = new("TextLabel", { Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 6), BackgroundTransparency = 1, Text = "Empty.",
	FontFace = TXTB, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1) }, detail)
local dText = new("TextLabel", { Size = UDim2.new(1, -20, 0, 62), Position = UDim2.fromOffset(10, 34), BackgroundTransparency = 1, Text = "Select an item.",
	FontFace = TXT, TextSize = 16, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(200, 204, 214) }, detail)
local actions = new("Frame", { Size = UDim2.new(1, -20, 0, 40), Position = UDim2.new(0, 10, 1, -50), BackgroundTransparency = 1 }, detail)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, actions)

-- right: tabs, search, grid
local TOP = IS_HEIGHTS and 56 or 96 -- (Heights has no tabs, so the search bar and grid sit higher)
local tabGears = button("Gears", UDim2.fromOffset(318, 32), UDim2.fromOffset(306, 56), Color3.new(1, 1, 1), panel)
local tabItems = button("Items", UDim2.fromOffset(318, 32), UDim2.fromOffset(632, 56), Color3.new(1, 1, 1), panel)
tabGears.Visible = not IS_HEIGHTS; tabItems.Visible = not IS_HEIGHTS
local search = new("TextBox", { Size = UDim2.fromOffset(644, 30), Position = UDim2.fromOffset(306, TOP), BackgroundColor3 = Color3.fromRGB(12, 13, 18), BackgroundTransparency = 0.25,
	BorderSizePixel = 0, Text = "", PlaceholderText = "\u{1F50D} Search...", FontFace = TXT, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.new(1, 1, 1), PlaceholderColor3 = Color3.fromRGB(150, 154, 164), ClearTextOnFocus = false }, panel)
new("UIPadding", { PaddingLeft = UDim.new(0, 10) }, search)
corners(search, Color3.new(1, 1, 1), 10)
local gridBox = box({ Size = UDim2.fromOffset(644, 420 - TOP), Position = UDim2.fromOffset(306, TOP + 40), BackgroundTransparency = 1 }, panel)
local grid = new("ScrollingFrame", { Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 5, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, gridBox)
new("UIGridLayout", { CellSize = UDim2.fromOffset(118, 118), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
local emptyNote = new("TextLabel", { Size = UDim2.new(1, -40, 0, 60), Position = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Text = "",
	FontFace = TXT, TextSize = 18, TextWrapped = true, TextColor3 = Color3.fromRGB(110, 114, 122), Visible = false }, gridBox)

---------------------------------------------------------------- data + rendering
local data = { inv = {}, owned = {}, worn = {}, height = "Average", luck = 1, items = {} }
local tab = IS_HEIGHTS and "Heights" or "Gears"
local selected -- {kind="gear"/"height", name=...}

local function setTab(t)
	tab = t
	tabGears.TextColor3 = (t == "Gears") and Color3.new(1, 1, 1) or Color3.fromRGB(120, 124, 134)
	tabItems.TextColor3 = (t == "Items") and Color3.new(1, 1, 1) or Color3.fromRGB(120, 124, 134)
end

local renderAll
local function clearActions() for _, c in ipairs(actions:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end end
local function action(text, accent, fn)
	local b = button(text, UDim2.fromOffset(80, 36), UDim2.new(), accent, actions)
	b.TextSize = 16
	b.Activated:Connect(fn)
	return b
end

local function refresh()
	local ok, res = pcall(function() return GetInventory:InvokeServer() end)
	if ok and res then
		data = res; data.inv = data.inv or {}; data.owned = data.owned or {}; data.worn = data.worn or {}; data.items = data.items or {}
	end
	renderAll()
end

local dTitleFont = dTitle.FontFace
local function showDetail()
	clearActions()
	-- plain title (gear / nothing selected): undo the height styling
	dTitle.FontFace = dTitleFont
	local hs = dTitle:FindFirstChild("HeightStroke"); if hs then hs:Destroy() end
	if not selected then dTitle.Text = "Empty."; dTitle.TextColor3 = Color3.new(1, 1, 1); dText.Text = "Select an item."; return end
	if selected.kind == "gear" then
		local g = Gear.ByName[selected.name]
		local worn = data.worn[g.Slot] == g.Name
		dTitle.Text = g.Name; dTitle.TextColor3 = g.Color
		dText.Text = string.format("%s\nSlot: %s   |   Luck x%.2f", g.Desc, Gear.SlotName[g.Slot], g.Luck)
		action(worn and "Unequip" or "Equip", worn and Color3.fromRGB(240, 85, 95) or Color3.fromRGB(110, 160, 255), function()
			EquipGear:InvokeServer(g.Name); refresh()
		end)
	elseif selected.kind == "item" then
		-- a fishing catch: potions can be used
		local it = Items.ByName[selected.name]
		local count = data.items[it.Name] or 0
		dTitle.Text = it.Name .. "  x" .. count; dTitle.TextColor3 = it.Color
		dText.Text = it.Desc .. "\n" .. it.Rarity .. "  |  caught by fishing with Qan"
		if it.Use and count > 0 then
			action("Use", Color3.fromRGB(110, 230, 140), function()
				local ok, msg = UseItem:InvokeServer(it.Name)
				refresh()
				if msg then dText.Text = msg end
			end)
		end
	else
		local h = Heights.ByName[selected.name]
		local count = data.inv[h.Name] or 0
		local cur = Heights.ByName[data.height] or Heights.List[1]
		dTitle.Text = h.Name .. "  x" .. count
		Heights.Style(dTitle, h)
		dText.Text = string.format("%s   |   %s\n%s", Heights.FormatChance(h.Chance), Heights.Format(h.Scale),
			(h.Name == cur.Name and "This is your current height.") or (h.Scale > cur.Scale and "Taller than you - you can equip it!") or "Smaller than you - equip it anyway, or use it for crafting.")
		if h.Name ~= cur.Name and count > 0 then
			action("Equip", Color3.fromRGB(110, 160, 255), function() EquipStored:InvokeServer(h.Name); refresh() end)
		end
		if count > 0 then
			action("Delete 1", Color3.fromRGB(240, 85, 95), function() DeleteHeight:InvokeServer(h.Name, false); refresh() end)
			action("Delete All", Color3.fromRGB(200, 50, 60), function() DeleteHeight:InvokeServer(h.Name, true); refresh() end)
		end
	end
end

local function tile(order, title, sub, color, badge, onClick, isSel, h)
	local t = new("TextButton", { LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(14, 16, 22), BackgroundTransparency = 0.15, BorderSizePixel = 0, Text = "", AutoButtonColor = true }, grid)
	new("UIStroke", { Color = color, Thickness = isSel and 3 or 1.5, Transparency = isSel and 0 or 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, t)
	new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = color, BorderSizePixel = 0 }, t)
	local titleLabel = new("TextLabel", { Size = UDim2.new(1, -12, 0, 48), Position = UDim2.fromOffset(6, 22), BackgroundTransparency = 1, Text = title, FontFace = FRED,
		TextScaled = true, TextColor3 = Color3.new(1, 1, 1) }, t)
	-- heights: same colour, font and outline as the HUD (Heights.Style)
	if h then Heights.Style(titleLabel, h) end
	new("TextLabel", { Size = UDim2.new(1, -12, 0, 20), Position = UDim2.new(0, 6, 1, -30), BackgroundTransparency = 1, Text = sub, FontFace = BTN,
		TextSize = 15, TextColor3 = Color3.fromRGB(175, 180, 192) }, t)
	if badge then
		local b = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 10), Size = UDim2.fromOffset(46, 18), BackgroundColor3 = badge[2],
			BorderSizePixel = 0, Text = badge[1], FontFace = BTN, TextSize = 13, TextColor3 = Color3.new(0, 0, 0) }, t)
		new("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
	end
	t.Activated:Connect(onClick)
	return t
end

---------------------------------------------------------------- Gears / Items: text cards grouped under category headings
-- (like the reference: a centred heading with thin lines fading out to both sides, then a row of square cards with
-- the name in its rarity colour, the amount bottom-right and bright corner brackets)
local CARD = {
	Font = BTN,                       -- the card / heading font (change here)
	Size = 90,                        -- card size (pixels)
	Gap = 12,
	Background = Color3.fromHex("06080B"),
	Text = Color3.fromHex("E9E9ED"),
	SlotHeading = Color3.fromRGB(160, 196, 255), -- Gears tab headings (one per slot)
}
local sections = new("ScrollingFrame", { Name = "Sections", Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 5, ScrollBarImageColor3 = CARD.Text, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, gridBox)
new("UIListLayout", { Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder }, sections)
new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14) }, sections)

local function sectionHeading(title, color, order)
	local f = new("Frame", { Name = "Heading", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 }, sections)
	local t = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1, Text = title, FontFace = CARD.Font, TextSize = 22, TextColor3 = color }, f)
	new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, t)
	-- thin lines out to both sides, fading towards the edges
	for _, side in ipairs({ -1, 1 }) do
		local line = new("Frame", { AnchorPoint = Vector2.new(side < 0 and 1 or 0, 0.5), Position = UDim2.new(0.5, side * 60, 0.5, 0), Size = UDim2.new(0.5, -70, 0, 2),
			BackgroundColor3 = color, BorderSizePixel = 0 }, f)
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, side < 0 and 1 or 0), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, side < 0 and 0 or 1) }) }, line)
		-- keep the lines clear of the title, whatever its width
		t:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			local half = t.AbsoluteSize.X / 2
			line.Position = UDim2.new(0.5, side * half, 0.5, 0)
			line.Size = UDim2.new(0.5, -half, 0, 2)
		end)
	end
end

local function sectionCards(order)
	local holder = new("Frame", { Name = "Cards", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, sections)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(CARD.Size, CARD.Size), CellPadding = UDim2.fromOffset(CARD.Gap, CARD.Gap), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
	new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4) }, holder)
	return holder
end

-- the 3D models gear cards show (ReplicatedStorage.GearModels: "Luck Backpack" -> LuckBackpack, ...)
local gearModels = ReplicatedStorage:FindFirstChild("GearModels")
local function gearModel(name) return gearModels and gearModels:FindFirstChild((name:gsub("%s", ""))) end

-- a still picture of a model filling a card (lit like the picture in Max's Workshop)
local function cardPicture(c, model, inset, bottom)
	inset, bottom = inset or 6, bottom or 24
	local vp = new("ViewportFrame", { Name = "Picture", Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -2 * inset, 1, -2 * inset - bottom), BackgroundTransparency = 1, ZIndex = 4,
		Ambient = Color3.fromRGB(150, 150, 160), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.5, -1, -0.7) }, c)
	local cam = new("Camera", { FieldOfView = 30 }, vp)
	vp.CurrentCamera = cam
	local m = model:Clone()
	m.Parent = vp
	local cf, size = m:GetBoundingBox()
	m:PivotTo(CFrame.new(cf.Position) * CFrame.Angles(0, math.rad(-25), 0) * CFrame.new(cf.Position):Inverse() * m:GetPivot()) -- turned a little
	cf, size = m:GetBoundingBox()
	local r = size.Magnitude
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, r * 0.3, -r * 1.75), cf.Position) -- from the front (-Z), a bit above
end

-- e = { name, text (name colour), border (accent), qty ("x3" / "Worn"), selected, click, model (optional: shows its picture) }
local function itemCard(holder, order, e)
	local c = new("TextButton", { Name = e.name, LayoutOrder = order, BackgroundColor3 = CARD.Background, BackgroundTransparency = e.selected and 0.05 or 0.35,
		BorderSizePixel = 0, Text = "", AutoButtonColor = false }, holder)
	new("UIStroke", { Color = e.selected and e.border or CARD.Text, Thickness = e.selected and 2 or 1, Transparency = e.selected and 0 or 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, c)
	corners(c, e.border, 16)
	if e.model then
		-- just the picture (no name), "Worn" in the top corner
		cardPicture(c, e.model, 6, 4)
		new("TextLabel", { Name = "Qty", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(60, 14), BackgroundTransparency = 1,
			Text = e.qty or "", FontFace = CARD.Font, TextSize = 13, TextColor3 = CARD.Text, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2 }, c)
	else
		new("TextLabel", { Name = "ItemName", Position = UDim2.fromOffset(6, 10), Size = UDim2.new(1, -12, 1, -36), BackgroundTransparency = 1, Text = e.name, TextWrapped = true,
			FontFace = CARD.Font, TextSize = 18, TextColor3 = e.text }, c)
		new("TextLabel", { Name = "Qty", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -7, 1, -5), Size = UDim2.fromOffset(60, 18), BackgroundTransparency = 1,
			Text = e.qty or "", FontFace = CARD.Font, TextSize = 17, TextColor3 = CARD.Text, TextXAlignment = Enum.TextXAlignment.Right }, c)
	end
	-- hover / press
	local rest = e.selected and 0.05 or 0.35
	c.MouseEnter:Connect(function() c.BackgroundTransparency = math.min(rest, 0.2) end)
	c.MouseLeave:Connect(function() c.BackgroundTransparency = rest end)
	c.MouseButton1Down:Connect(function() c.BackgroundTransparency = 0 end)
	c.MouseButton1Up:Connect(function() c.BackgroundTransparency = math.min(rest, 0.2) end)
	c.Activated:Connect(e.click)
end

renderAll = function()
	luckLabel.Text = string.format("Gear luck  x%.2f", data.luck or 1)
	-- slots
	for slot, f in pairs(slotFrames) do
		local name = data.worn[slot]
		local g = name and Gear.ByName[name]
		f.Item.Text = g and g.Name or ""
		f.Letter.TextTransparency = g and 0.75 or 0
		-- worn gear with a model: its picture fills the slot (the name is on its card)
		local old = f:FindFirstChild("Picture"); if old then old:Destroy() end
		local model = g and gearModel(g.Name)
		if model then
			cardPicture(f, model, 2, 0)
			f.Letter.TextTransparency = 1
			f.Item.Text = ""
		end
		f.BackgroundColor3 = g and g.Color:Lerp(Color3.new(1, 1, 1), 0.45) or Color3.fromRGB(78, 78, 78)
		f.BackgroundTransparency = (slot == "Head" and not g) and 1 or 0.15
	end
	-- grid
	for _, c in ipairs(grid:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
	local q = string.lower(search.Text or "")
	local n = 0
	for _, c in ipairs(sections:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	sections.Visible = (tab == "Gears" or tab == "Items")
	grid.Visible = not sections.Visible
	local function match(name) return q == "" or string.find(string.lower(name), q, 1, true) ~= nil end
	local groups = {}
	local function group(title, color)
		for _, gr in ipairs(groups) do if gr.title == title then return gr end end
		local gr = { title = title, color = color, entries = {} }
		table.insert(groups, gr)
		return gr
	end
	if tab == "Gears" then
		for _, slot in ipairs(Gear.Slots) do
			for _, g in ipairs(Gear.List) do
				if g.Slot == slot and data.owned[g.Name] and match(g.Name) then
					local worn = data.worn[g.Slot] == g.Name
					table.insert(group(Gear.SlotName[slot], CARD.SlotHeading).entries, { name = g.Name, text = g.Color, border = g.Color, model = gearModel(g.Name),
						qty = (Gear.Count(data.owned, g.Name) > 1 and ("x" .. Gear.Count(data.owned, g.Name) .. (worn and " Worn" or ""))) or (worn and "Worn" or ""),
						selected = selected and selected.kind == "gear" and selected.name == g.Name,
						click = function() selected = { kind = "gear", name = g.Name }; renderAll() end })
				end
			end
		end
		emptyNote.Text = (q ~= "" and "No gear matches your search.") or "No gear yet. Craft some at Max's Workshop!"
	elseif tab == "Items" then
		for _, cat in ipairs(Items.Categories) do
			for _, it in ipairs(Items.List) do
				local count = data.items[it.Name] or 0
				if it.Category == cat.Name and count > 0 and match(it.Name) then
					table.insert(group(cat.Name, cat.Color).entries, { name = it.Name, text = it.Color, border = Items.RarityBorder[it.Rarity] or CARD.Text,
						qty = "x" .. count, selected = selected and selected.kind == "item" and selected.name == it.Name,
						click = function() selected = { kind = "item", name = it.Name }; renderAll() end })
				end
			end
		end
		emptyNote.Text = (q ~= "" and "No items match your search.") or "No items yet. Go fishing with Qan at the waterfall!"
	end
	for gi, gr in ipairs(groups) do
		sectionHeading(gr.title, gr.color, gi * 2 - 1)
		local holder = sectionCards(gi * 2)
		for k, e in ipairs(gr.entries) do n += 1; itemCard(holder, k, e) end
	end
	if tab ~= "Gears" and tab ~= "Items" then
		for i = #Heights.List, 1, -1 do
			local h = Heights.List[i]
			local count = data.inv[h.Name] or 0
			if count > 0 and (q == "" or string.find(string.lower(h.Name), q, 1, true)) then
				n += 1
				tile(#Heights.List - i, h.Name, Heights.FormatChance(h.Chance), h.Rainbow and Color3.fromRGB(255, 255, 255) or h.Color,
					{ "x" .. count, Color3.fromRGB(255, 215, 90) },
					function() selected = { kind = "height", name = h.Name }; renderAll() end,
					selected and selected.kind == "height" and selected.name == h.Name, h)
			end
		end
		emptyNote.Text = "No stored heights. Every roll you keep is stored here."
	end
	emptyNote.Visible = (n == 0)
	-- drop a selection that no longer exists
	if selected then
		if selected.kind == "gear" and not data.owned[selected.name] then selected = nil end
		if selected and selected.kind == "height" and (data.inv[selected.name] or 0) == 0 and selected.name ~= data.height then selected = nil end
		if selected and selected.kind == "item" and (data.items[selected.name] or 0) == 0 then selected = nil end
	end
	showDetail()
end

for slot, f in pairs(slotFrames) do
	f.Activated:Connect(function()
		local name = data.worn[slot]
		if name and not IS_HEIGHTS then selected = { kind = "gear", name = name }; setTab("Gears"); renderAll() end
	end)
end
tabGears.Activated:Connect(function() setTab("Gears"); refresh() end)
tabItems.Activated:Connect(function() setTab("Items"); refresh() end)
search:GetPropertyChangedSignal("Text"):Connect(function() renderAll() end)

open = function()
	setTab(tab)
	panel.Visible = true
	local v = workspace.CurrentCamera.ViewportSize
	local target = math.clamp(math.min((v.X - 180) / 980, v.Y / 600), 0.45, 1) -- fit beside the HUD buttons
	uiscale.Scale = target * 0.85
	TweenService:Create(uiscale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = target }):Play()
	refresh()
end
hud.Activated:Connect(function() if panel.Visible then panel.Visible = false else open() end end)
closeBtn.Activated:Connect(function() panel.Visible = false end)
-- keep it fresh while open (new rolls land in storage)
player:GetAttributeChangedSignal("Rolls"):Connect(function() if panel.Visible then task.wait(0.3); refresh() end end)
player:GetAttributeChangedSignal("Height"):Connect(function() if panel.Visible then refresh() end end)

-- hide the button during cutscenes / the intro
local rollUI = player:WaitForChild("PlayerGui"):WaitForChild("HeightRollUI")
local cut = rollUI:WaitForChild("Cutscene")
local function updateHud() hud.Visible = rollUI.Enabled and not cut.Visible end
rollUI:GetPropertyChangedSignal("Enabled"):Connect(updateHud)
cut:GetPropertyChangedSignal("Visible"):Connect(updateHud)
updateHud()
setTab(IS_HEIGHTS and "Heights" or "Gears")
