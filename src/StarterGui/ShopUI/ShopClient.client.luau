-- Gear Shop window: craft back-gear from heights in your storage, then equip it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local gui = script.Parent
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local Gear = require(folder:WaitForChild("Gear"))
local GetShop, Craft, EquipGear, OpenShop = folder.GetShop, folder.Craft, folder.EquipGear, folder.OpenShop

local BTN = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local TXT = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Regular)
local TXTB = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Bold)
local FRED = Font.new("rbxasset://fonts/families/FredokaOne.json")

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corners(frame, color)
	local L, T = 14, 2
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ap = Vector2.new(c[1], c[2])
		local off = Vector2.new(c[1] == 0 and -2 or 2, c[2] == 0 and -2 or 2)
		new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(L, T), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 5 }, frame)
		new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(T, L), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 5 }, frame)
	end
end
local function button(text, size, pos, accent, parent)
	local b = new("TextButton", { Size = size, Position = pos, BackgroundColor3 = Color3.fromRGB(12, 14, 20), BorderSizePixel = 0,
		Text = text, FontFace = BTN, TextSize = 20, TextColor3 = accent, AutoButtonColor = true }, parent)
	new("UIStroke", { Color = accent, Transparency = 0.5, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	corners(b, accent)
	return b
end

-- window
local panel = new("Frame", { Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 430),
	BackgroundColor3 = Color3.fromRGB(10, 12, 16), BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false }, gui)
new("UIStroke", { Color = Color3.fromRGB(95, 98, 105), Transparency = 0.3 }, panel)
corners(panel, Color3.fromRGB(240, 190, 60))
local scale = new("UIScale", {}, panel)
new("TextLabel", { Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 8), BackgroundTransparency = 1, Text = "GEAR WORKSHOP",
	FontFace = FRED, TextSize = 36, TextColor3 = Color3.fromRGB(255, 225, 120) }, panel)
new("TextLabel", { Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 52), BackgroundTransparency = 1,
	Text = "Craft gear from heights in your storage. Gear boosts your luck!", FontFace = TXT, TextSize = 16, TextColor3 = Color3.fromRGB(180, 185, 195) }, panel)
local close = button("X", UDim2.fromOffset(36, 36), UDim2.new(1, -48, 0, 12), Color3.fromRGB(240, 85, 95), panel)

-- left: gear list
local list = new("ScrollingFrame", { Size = UDim2.fromOffset(230, 330), Position = UDim2.fromOffset(18, 84), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, panel)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

-- right: details
local info = new("Frame", { Size = UDim2.fromOffset(420, 330), Position = UDim2.fromOffset(262, 84), BackgroundColor3 = Color3.fromRGB(18, 20, 28), BorderSizePixel = 0 }, panel)
new("UIStroke", { Color = Color3.fromRGB(60, 64, 76), Transparency = 0.2 }, info)
local gName = new("TextLabel", { Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(14, 8), BackgroundTransparency = 1, Text = "",
	FontFace = FRED, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1) }, info)
local gDesc = new("TextLabel", { Size = UDim2.new(1, -28, 0, 40), Position = UDim2.fromOffset(14, 48), BackgroundTransparency = 1, Text = "",
	FontFace = TXT, TextSize = 17, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(200, 205, 215) }, info)
local gLuck = new("TextLabel", { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(14, 92), BackgroundTransparency = 1, Text = "",
	FontFace = BTN, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(120, 255, 140) }, info)
new("TextLabel", { Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(14, 128), BackgroundTransparency = 1, Text = "RECIPE",
	FontFace = BTN, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(160, 165, 175) }, info)
local recipe = new("Frame", { Size = UDim2.new(1, -28, 0, 90), Position = UDim2.fromOffset(14, 152), BackgroundTransparency = 1 }, info)
new("UIListLayout", { Padding = UDim.new(0, 4) }, recipe)
local craftBtn = button("Craft", UDim2.fromOffset(180, 46), UDim2.new(0, 14, 1, -62), Color3.fromRGB(255, 205, 80), info)
local equipBtn = button("Equip", UDim2.fromOffset(180, 46), UDim2.new(1, -194, 1, -62), Color3.fromRGB(110, 160, 255), info)
local status = new("TextLabel", { Size = UDim2.new(1, -28, 0, 20), Position = UDim2.new(0, 14, 1, -88), BackgroundTransparency = 1, Text = "",
	FontFace = TXTB, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 225, 120) }, info)

local data = { inv = {}, owned = {}, equipped = {} }
local function isWorn(name) local g = Gear.ByName[name]; return g and data.equipped[g.Slot] == name end
local selected = Gear.List[1].Name
local cards = {}

local function refreshCards()
	for name, card in pairs(cards) do
		local g = Gear.ByName[name]
		local tag = card:FindFirstChild("Tag")
		if isWorn(name) then tag.Text = "EQUIPPED (" .. Gear.SlotName[g.Slot] .. ")"; tag.TextColor3 = Color3.fromRGB(120, 255, 140)
		elseif data.owned[name] then tag.Text = "OWNED - " .. Gear.SlotName[g.Slot]; tag.TextColor3 = Color3.fromRGB(110, 160, 255)
		elseif Gear.CanCraft(g, data.inv) then tag.Text = "CAN CRAFT"; tag.TextColor3 = Color3.fromRGB(255, 205, 80)
		else tag.Text = Gear.SlotName[g.Slot] .. "  -  x" .. string.format("%.2f", g.Luck) .. " luck"; tag.TextColor3 = Color3.fromRGB(150, 155, 165) end
		card.UIStroke.Transparency = (name == selected) and 0 or 0.7
	end
end

local function showGear(name)
	selected = name
	local g = Gear.ByName[name]
	gName.Text = g.Name; gName.TextColor3 = g.Color
	gDesc.Text = g.Desc
	gLuck.Text = string.format("LUCK  x%.2f   |   SLOT: %s", g.Luck, string.upper(Gear.SlotName[g.Slot]))
	for _, c in ipairs(recipe:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	for _, r in ipairs(g.Recipe) do
		local h = Heights.ByName[r[1]]
		local have = data.inv[r[1]] or 0
		local row = new("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 }, recipe)
		new("TextLabel", { Size = UDim2.new(0.6, 0, 1, 0), BackgroundTransparency = 1, Text = h.Name .. "  (" .. Heights.FormatChance(h.Chance) .. ")",
			FontFace = TXTB, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = h.Color }, row)
		new("TextLabel", { Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.fromScale(0.6, 0), BackgroundTransparency = 1, Text = have .. " / " .. r[2],
			FontFace = BTN, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = (have >= r[2]) and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 100, 100) }, row)
	end
	local owned = data.owned[name]
	craftBtn.Visible = not owned
	craftBtn.Text = Gear.CanCraft(g, data.inv) and "Craft" or "Need more"
	craftBtn.TextTransparency = Gear.CanCraft(g, data.inv) and 0 or 0.5
	equipBtn.Visible = owned and true or false
	equipBtn.Text = isWorn(name) and "Unequip" or "Equip"
	refreshCards()
end

for i, g in ipairs(Gear.List) do
	local card = new("TextButton", { Name = g.Name, LayoutOrder = i, Size = UDim2.new(1, -8, 0, 58), BackgroundColor3 = Color3.fromRGB(18, 20, 28),
		BorderSizePixel = 0, Text = "", AutoButtonColor = true }, list)
	new("UIStroke", { Color = g.Color, Thickness = 2, Transparency = 0.7, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	new("Frame", { Size = UDim2.fromOffset(8, 58), BackgroundColor3 = g.Color, BorderSizePixel = 0 }, card)
	new("TextLabel", { Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(18, 4), BackgroundTransparency = 1, Text = g.Name,
		FontFace = FRED, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1) }, card)
	new("TextLabel", { Name = "Tag", Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(18, 32), BackgroundTransparency = 1, Text = "",
		FontFace = BTN, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1) }, card)
	cards[g.Name] = card
	card.Activated:Connect(function() status.Text = ""; showGear(g.Name) end)
end

local function reload()
	local ok, res = pcall(function() return GetShop:InvokeServer() end)
	if ok and res then data = res; data.inv = data.inv or {}; data.owned = data.owned or {}; data.equipped = data.equipped or {} end
	showGear(selected)
end

local function open()
	reload()
	status.Text = ""
	panel.Visible = true
	local v = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(v.X / 780, v.Y / 520), 0.55, 1)
	local target = scale.Scale
	scale.Scale = target * 0.85
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = target }):Play()
end

close.Activated:Connect(function() panel.Visible = false end)
craftBtn.Activated:Connect(function()
	local g = Gear.ByName[selected]
	if not Gear.CanCraft(g, data.inv) then status.Text = "You need more heights for this. Keep rolling!"; return end
	local ok, msg = Craft:InvokeServer(selected)
	status.Text = msg or ""
	reload()
end)
equipBtn.Activated:Connect(function()
	EquipGear:InvokeServer(selected) -- toggles it in its slot
	reload()
	status.Text = isWorn(selected) and ("Equipped " .. selected .. "!") or "Unequipped."
end)
OpenShop.OnClientEvent:Connect(open)
