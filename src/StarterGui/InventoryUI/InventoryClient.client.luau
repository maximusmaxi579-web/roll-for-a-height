-- Inventory: your stored heights and crafted gear. Gear is worn in slots: Head, Back, Right hand, Left hand.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local gui = script.Parent
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local Gear = require(folder:WaitForChild("Gear"))
local GetInventory, EquipGear, EquipStored, DeleteHeight = folder.GetInventory, folder.EquipGear, folder.EquipStored, folder.DeleteHeight

local BTN = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local TXT = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Regular)
local TXTB = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Bold)
local FRED = Font.new("rbxasset://fonts/families/FredokaOne.json")
local DARK = Color3.fromRGB(10, 12, 16)
local GREY = Color3.fromRGB(200, 200, 205)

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
	f.BackgroundColor3 = props.BackgroundColor3 or DARK
	f.BorderSizePixel = 0
	new("UIStroke", { Color = Color3.fromRGB(95, 98, 105), Transparency = 0.4 }, f)
	corners(f, GREY)
	return f
end
local function button(text, size, pos, accent, parent)
	local b = new("TextButton", { Size = size, Position = pos, BackgroundColor3 = Color3.fromRGB(14, 16, 22), BorderSizePixel = 0,
		Text = text, FontFace = BTN, TextSize = 18, TextColor3 = accent, AutoButtonColor = true }, parent)
	new("UIStroke", { Color = accent, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	corners(b, accent, 10)
	return b
end

---------------------------------------------------------------- HUD button (left side)
local open -- forward declaration
local hud = new("TextButton", { Name = "InventoryButton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0),
	Size = UDim2.fromOffset(74, 74), BackgroundColor3 = DARK, BackgroundTransparency = 0.15, BorderSizePixel = 0, Text = "", AutoButtonColor = true }, gui)
new("UIStroke", { Color = Color3.fromRGB(95, 98, 105), Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hud)
corners(hud, GREY, 12)
new("TextLabel", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 6), BackgroundTransparency = 1, Text = "\u{1F392}", TextSize = 32, FontFace = TXT, TextColor3 = Color3.new(1, 1, 1) }, hud)
new("TextLabel", { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -22), BackgroundTransparency = 1, Text = "Inventory", TextSize = 13, FontFace = BTN, TextColor3 = Color3.new(1, 1, 1) }, hud)

---------------------------------------------------------------- window
local panel = box({ Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(960, 530),
	BackgroundTransparency = 0.08, Visible = false }, gui)
local uiscale = new("UIScale", {}, panel)
new("TextLabel", { Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 4), BackgroundTransparency = 1, Text = "Inventory",
	FontFace = BTN, TextSize = 30, TextColor3 = Color3.new(1, 1, 1) }, panel)
local luckLabel = new("TextLabel", { Size = UDim2.fromOffset(260, 24), Position = UDim2.fromOffset(16, 14), BackgroundTransparency = 1, Text = "",
	FontFace = BTN, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(120, 255, 140) }, panel)
local closeBtn = new("TextButton", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -50, 0, 6), BackgroundTransparency = 1, Text = "X",
	FontFace = BTN, TextSize = 30, TextColor3 = Color3.new(1, 1, 1) }, panel)

-- left: avatar with slots
local avatarBox = box({ Size = UDim2.fromOffset(280, 290), Position = UDim2.fromOffset(12, 56), BackgroundTransparency = 1 }, panel)
local fig = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(210, 262), BackgroundTransparency = 1 }, avatarBox)
local function limb(x, y, w, h)
	local f = new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromRGB(110, 110, 114), BorderSizePixel = 0 }, fig)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, f)
	return f
end
local headF = limb(70, 0, 70, 62); headF.BackgroundColor3 = Color3.fromRGB(140, 140, 144)
limb(55, 66, 100, 100); limb(2, 68, 50, 96); limb(158, 68, 50, 96); limb(56, 170, 48, 92); limb(106, 170, 48, 92)
for _, x in ipairs({ 25, 41 }) do new("Frame", { Position = UDim2.fromOffset(x, 18), Size = UDim2.fromOffset(5, 10), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, headF) end
local mouthClip = new("Frame", { Position = UDim2.fromOffset(21, 36), Size = UDim2.fromOffset(28, 13), BackgroundTransparency = 1, ClipsDescendants = true }, headF)
local smile = new("Frame", { Position = UDim2.fromOffset(1, -15), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1 }, mouthClip)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, smile); new("UIStroke", { Thickness = 2.5, Color = Color3.new(0, 0, 0) }, smile)

local slotFrames = {}
local slotPos = { Head = { 105, -2 }, Back = { 105, 112 }, Right = { 27, 112 }, Left = { 183, 112 } } -- R = your right hand (viewer's left)
for slot, p in pairs(slotPos) do
	local f = new("TextButton", { Name = slot, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(p[1], p[2]), Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = Color3.fromRGB(70, 70, 74), BackgroundTransparency = 0.25, BorderSizePixel = 0, Text = "", AutoButtonColor = true, ZIndex = 3 }, fig)
	corners(f, Color3.new(1, 1, 1), 12)
	new("TextLabel", { Name = "Letter", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = Gear.SlotLetter[slot], FontFace = BTN, TextSize = 34,
		TextColor3 = Color3.fromRGB(170, 170, 175), ZIndex = 4 }, f)
	new("TextLabel", { Name = "Item", Size = UDim2.new(1, -6, 0, 30), Position = UDim2.new(0, 3, 1, -32), BackgroundTransparency = 1, Text = "", FontFace = FRED,
		TextScaled = true, TextColor3 = Color3.new(1, 1, 1), ZIndex = 5 }, f)
	slotFrames[slot] = f
end

-- left bottom: details
local detail = box({ Size = UDim2.fromOffset(280, 160), Position = UDim2.fromOffset(12, 356), BackgroundTransparency = 1 }, panel)
local dTitle = new("TextLabel", { Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 6), BackgroundTransparency = 1, Text = "Empty.",
	FontFace = TXTB, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1) }, detail)
local dText = new("TextLabel", { Size = UDim2.new(1, -20, 0, 62), Position = UDim2.fromOffset(10, 34), BackgroundTransparency = 1, Text = "Select an item.",
	FontFace = TXT, TextSize = 16, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(190, 195, 205) }, detail)
local actions = new("Frame", { Size = UDim2.new(1, -20, 0, 40), Position = UDim2.new(0, 10, 1, -50), BackgroundTransparency = 1 }, detail)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, actions)

-- right: tabs, search, grid
local tabGears = button("Gears", UDim2.fromOffset(318, 32), UDim2.fromOffset(306, 56), GREY, panel)
local tabHeights = button("Heights", UDim2.fromOffset(318, 32), UDim2.fromOffset(632, 56), GREY, panel)
local search = new("TextBox", { Size = UDim2.fromOffset(644, 30), Position = UDim2.fromOffset(306, 96), BackgroundColor3 = Color3.fromRGB(14, 16, 22),
	BorderSizePixel = 0, Text = "", PlaceholderText = "\u{1F50D} Search...", FontFace = TXT, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.new(1, 1, 1), PlaceholderColor3 = Color3.fromRGB(140, 145, 155), ClearTextOnFocus = false }, panel)
new("UIPadding", { PaddingLeft = UDim.new(0, 10) }, search)
corners(search, GREY, 10)
local gridBox = box({ Size = UDim2.fromOffset(644, 380), Position = UDim2.fromOffset(306, 136), BackgroundTransparency = 1 }, panel)
local grid = new("ScrollingFrame", { Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 5, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, gridBox)
new("UIGridLayout", { CellSize = UDim2.fromOffset(118, 118), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
local emptyNote = new("TextLabel", { Size = UDim2.new(1, -40, 0, 60), Position = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Text = "",
	FontFace = TXT, TextSize = 18, TextWrapped = true, TextColor3 = Color3.fromRGB(160, 165, 175), Visible = false }, gridBox)

---------------------------------------------------------------- data + rendering
local data = { inv = {}, owned = {}, worn = {}, height = "Average", luck = 1 }
local tab = "Gears"
local selected -- {kind="gear"/"height", name=...}

local function setTab(t)
	tab = t
	tabGears.TextColor3 = (t == "Gears") and Color3.new(1, 1, 1) or Color3.fromRGB(130, 135, 145)
	tabHeights.TextColor3 = (t == "Heights") and Color3.new(1, 1, 1) or Color3.fromRGB(130, 135, 145)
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
		data = res; data.inv = data.inv or {}; data.owned = data.owned or {}; data.worn = data.worn or {}
	end
	renderAll()
end

local function showDetail()
	clearActions()
	if not selected then dTitle.Text = "Empty."; dTitle.TextColor3 = Color3.new(1, 1, 1); dText.Text = "Select an item."; return end
	if selected.kind == "gear" then
		local g = Gear.ByName[selected.name]
		local worn = data.worn[g.Slot] == g.Name
		dTitle.Text = g.Name; dTitle.TextColor3 = g.Color
		dText.Text = string.format("%s\nSlot: %s   |   Luck x%.2f", g.Desc, Gear.SlotName[g.Slot], g.Luck)
		action(worn and "Unequip" or "Equip", worn and Color3.fromRGB(240, 85, 95) or Color3.fromRGB(110, 160, 255), function()
			EquipGear:InvokeServer(g.Name); refresh()
		end)
	else
		local h = Heights.ByName[selected.name]
		local count = data.inv[h.Name] or 0
		local cur = Heights.ByName[data.height] or Heights.List[1]
		dTitle.Text = h.Name .. "  x" .. count; dTitle.TextColor3 = h.Rainbow and Color3.new(1, 1, 1) or h.Color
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

local function tile(order, title, sub, color, badge, onClick, isSel)
	local t = new("TextButton", { LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(18, 20, 28), BorderSizePixel = 0, Text = "", AutoButtonColor = true }, grid)
	new("UIStroke", { Color = color, Thickness = isSel and 3 or 1.5, Transparency = isSel and 0 or 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, t)
	new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = color, BorderSizePixel = 0 }, t)
	new("TextLabel", { Size = UDim2.new(1, -12, 0, 48), Position = UDim2.fromOffset(6, 22), BackgroundTransparency = 1, Text = title, FontFace = FRED,
		TextScaled = true, TextColor3 = Color3.new(1, 1, 1) }, t)
	new("TextLabel", { Size = UDim2.new(1, -12, 0, 20), Position = UDim2.new(0, 6, 1, -30), BackgroundTransparency = 1, Text = sub, FontFace = BTN,
		TextSize = 15, TextColor3 = Color3.fromRGB(180, 185, 195) }, t)
	if badge then
		local b = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 10), Size = UDim2.fromOffset(46, 18), BackgroundColor3 = badge[2],
			BorderSizePixel = 0, Text = badge[1], FontFace = BTN, TextSize = 13, TextColor3 = Color3.new(0, 0, 0) }, t)
		new("UICorner", { CornerRadius = UDim.new(0, 4) }, b)
	end
	t.Activated:Connect(onClick)
end

renderAll = function()
	luckLabel.Text = string.format("Gear luck  x%.2f", data.luck or 1)
	-- slots
	for slot, f in pairs(slotFrames) do
		local name = data.worn[slot]
		local g = name and Gear.ByName[name]
		f.Item.Text = g and g.Name or ""
		f.Letter.TextTransparency = g and 0.75 or 0
		f.BackgroundColor3 = g and g.Color:Lerp(Color3.new(0, 0, 0), 0.45) or Color3.fromRGB(70, 70, 74)
	end
	-- grid
	for _, c in ipairs(grid:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
	local q = string.lower(search.Text or "")
	local n = 0
	if tab == "Gears" then
		for i, g in ipairs(Gear.List) do
			if data.owned[g.Name] and (q == "" or string.find(string.lower(g.Name), q, 1, true)) then
				n += 1
				local worn = data.worn[g.Slot] == g.Name
				tile(i, g.Name, Gear.SlotName[g.Slot] .. "  x" .. string.format("%.2f", g.Luck), g.Color,
					worn and { "WORN", Color3.fromRGB(120, 255, 140) } or { Gear.SlotLetter[g.Slot], Color3.fromRGB(200, 200, 205) },
					function() selected = { kind = "gear", name = g.Name }; renderAll() end,
					selected and selected.kind == "gear" and selected.name == g.Name)
			end
		end
		emptyNote.Text = "No gear yet. Craft some at the Gear Workshop!"
	else
		for i = #Heights.List, 1, -1 do
			local h = Heights.List[i]
			local count = data.inv[h.Name] or 0
			if count > 0 and (q == "" or string.find(string.lower(h.Name), q, 1, true)) then
				n += 1
				tile(#Heights.List - i, h.Name, Heights.FormatChance(h.Chance), h.Rainbow and Color3.fromRGB(255, 255, 255) or h.Color,
					{ "x" .. count, Color3.fromRGB(255, 215, 90) },
					function() selected = { kind = "height", name = h.Name }; renderAll() end,
					selected and selected.kind == "height" and selected.name == h.Name)
			end
		end
		emptyNote.Text = "No stored heights. Every roll you keep is stored here."
	end
	emptyNote.Visible = (n == 0)
	-- drop a selection that no longer exists
	if selected then
		if selected.kind == "gear" and not data.owned[selected.name] then selected = nil end
		if selected and selected.kind == "height" and (data.inv[selected.name] or 0) == 0 and selected.name ~= data.height then selected = nil end
	end
	showDetail()
end

for slot, f in pairs(slotFrames) do
	f.Activated:Connect(function()
		local name = data.worn[slot]
		if name then selected = { kind = "gear", name = name }; setTab("Gears"); renderAll() end
	end)
end
tabGears.Activated:Connect(function() setTab("Gears"); renderAll() end)
tabHeights.Activated:Connect(function() setTab("Heights"); renderAll() end)
search:GetPropertyChangedSignal("Text"):Connect(function() renderAll() end)

open = function()
	setTab(tab)
	panel.Visible = true
	local v = workspace.CurrentCamera.ViewportSize
	local target = math.clamp(math.min(v.X / 1020, v.Y / 600), 0.5, 1)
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
setTab("Gears")
