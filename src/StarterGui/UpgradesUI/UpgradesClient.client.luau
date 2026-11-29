-- Finn's Upgrades shop window (opens when you talk to Finn: OpenUpgrades RemoteEvent). Same look as Max's Workshop:
-- a nearly black see-through panel with a thin grey border, bright corner brackets, retro pixel font, green accents.
--   [ RODS ]  every rod: stats, its price in coins, and BUY / EQUIP / EQUIPPED
--   [ SELL ]  your Fish and Old Boots: how many you have, the price, SELL 1 / SELL ALL
-- Server side: ReplicatedStorage.HeightRNG.Upgrades (HeightRNGServer). Rods and prices: HeightRNG.Rods.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local gui = script.Parent
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Rods = require(folder:WaitForChild("Rods"))
local Items = require(folder:WaitForChild("Items"))
local Upgrades = folder:WaitForChild("Upgrades")
local OpenUpgrades = folder:WaitForChild("OpenUpgrades")

local C = {
	Green = Color3.fromRGB(80, 255, 120), White = Color3.new(1, 1, 1), Dim = Color3.fromRGB(150, 154, 162),
	Red = Color3.fromRGB(255, 95, 95), Gold = Color3.fromRGB(255, 210, 80),
	Background = Color3.fromRGB(4, 5, 8), Border = Color3.fromRGB(175, 178, 186),
	Font = Font.fromEnum(Enum.Font.Arcade),
}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function brackets(f, len)
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ap = Vector2.new(c[1], c[2])
		local off = Vector2.new(c[1] == 0 and -1 or 1, c[2] == 0 and -1 or 1)
		new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(len, 2), BackgroundColor3 = C.White, BorderSizePixel = 0, ZIndex = 8 }, f)
		new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(2, len), BackgroundColor3 = C.White, BorderSizePixel = 0, ZIndex = 8 }, f)
	end
end
local function box(parent, props)
	local f = new("Frame", props, parent)
	f.BackgroundColor3 = props.BackgroundColor3 or C.Background
	f.BackgroundTransparency = props.BackgroundTransparency or 1
	f.BorderSizePixel = 0
	new("UIStroke", { Color = C.Border, Transparency = 0.45, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	brackets(f, 9)
	return f
end
local function text(parent, props)
	local t = new("TextLabel", props, parent)
	t.BackgroundTransparency = 1
	t.FontFace = props.FontFace or C.Font
	t.TextColor3 = props.TextColor3 or C.White
	return t
end
local function button(parent, label, props)
	local b = new("TextButton", props, parent)
	b.AutoButtonColor = false; b.Text = ""
	b.BackgroundColor3 = Color3.fromRGB(14, 16, 20); b.BackgroundTransparency = 0.25; b.BorderSizePixel = 0
	local stroke = new("UIStroke", { Color = C.Border, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	brackets(b, 6)
	local t = text(b, { Name = "Label", Size = UDim2.fromScale(1, 1), Text = label, TextSize = 13, ZIndex = 3 })
	local function tw(v) TweenService:Create(b, TweenInfo.new(0.08), { BackgroundTransparency = v }):Play() end
	b.MouseEnter:Connect(function() tw(0.05) end)
	b.MouseLeave:Connect(function() tw(0.25) end)
	b.MouseButton1Down:Connect(function() tw(0.55) end)
	b.MouseButton1Up:Connect(function() tw(0.05) end)
	return b, t, stroke
end

---------------------------------------------------------------- the panel
local panel = box(gui, { Name = "Panel", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 72, 0.5, 0), Size = UDim2.fromOffset(340, 500), -- (just past the side buttons on the left edge)
	BackgroundTransparency = 0.3, Visible = false })
local scale = new("UIScale", {}, panel)
local function fit()
	local cam = workspace.CurrentCamera
	if cam then scale.Scale = math.clamp((cam.ViewportSize.Y - 40) / 500, 0.55, 1) end
end
fit()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(fit)
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end

text(panel, { Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 26), Text = "Finn's Upgrades", TextSize = 20, TextColor3 = C.Green })
local closeBtn = new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1,
	Text = "X", FontFace = C.Font, TextSize = 14, TextColor3 = C.Dim, ZIndex = 9 }, panel)
local coinsLabel = text(panel, { Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 18), Text = "", TextSize = 13, TextColor3 = C.Gold })

-- tabs
local tabRods, tabRodsLabel, tabRodsStroke = button(panel, "RODS", { Position = UDim2.fromOffset(14, 64), Size = UDim2.new(0.5, -18, 0, 28) })
local tabSell, tabSellLabel, tabSellStroke = button(panel, "SELL", { Position = UDim2.new(0.5, 4, 0, 64), Size = UDim2.new(0.5, -18, 0, 28) })

-- the list area
local list = new("ScrollingFrame", { Position = UDim2.fromOffset(12, 102), Size = UDim2.new(1, -24, 1, -140), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = C.Dim, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, panel)
new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, list)
new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 4) }, list)
local status = text(panel, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.new(1, -20, 0, 22), Text = "", TextSize = 12, TextColor3 = C.Dim, TextWrapped = true })

---------------------------------------------------------------- state
local data = nil
local tab = "Rods"
local busy = false
local function say(msg, color)
	status.Text = msg or ""
	status.TextColor3 = color or C.Dim
end

local render -- (below)
-- ask the server; returns ok, the new shop data (or an error message), a message
local function call(action, name, count)
	if busy then return false, "One moment..." end
	busy = true
	local ok, a, b, c = pcall(function() return Upgrades:InvokeServer(action, name, count) end)
	busy = false
	if not ok then return false, "Couldn't reach the shop. Try again." end
	if a then data = b end
	return a, b, c
end

-- one row of text inside a card
local function line(parent, y, str, color, size)
	return text(parent, { Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, size or 14), Text = str, TextSize = size or 12,
		TextColor3 = color or C.White, TextXAlignment = Enum.TextXAlignment.Left })
end

local function rodCard(r, order)
	local owned = r.Starter or (data.rods and data.rods[r.Name])
	local equipped = data.rod == r.Name
	local h = 30 + 3 * 15 + (owned and 0 or 18) + 40
	local card = box(list, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, h), BackgroundTransparency = 0.55, BackgroundColor3 = Color3.fromRGB(10, 12, 16) })
	new("Frame", { Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = r.Color, BorderSizePixel = 0 }, card)
	line(card, 8, r.Name, r.Color, 16)
	local y = 30
	for _, s in ipairs(Rods.Stats(r)) do line(card, y, "- " .. s, C.Dim); y += 15 end
	local canBuy = true
	if not owned then
		local coins = data.coins or 0
		canBuy = data.infCoins or coins >= r.Cost
		local priceText = "Price: " .. r.Cost .. " coins" .. (data.infCoins and "  (free: infinite coins)" or string.format("  (you have %d)", coins))
		line(card, y + 2, priceText, canBuy and C.Green or C.Red); y += 18
	end
	local label = equipped and "EQUIPPED" or (owned and "EQUIP" or "BUY")
	local b, t = button(card, label, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -8), Size = UDim2.fromOffset(110, 26) })
	if equipped then t.TextColor3 = C.Green
	elseif not owned and not canBuy then t.TextColor3 = C.Dim end
	b.Activated:Connect(function()
		if equipped then return end
		if owned then
			local ok, res, msg = call("equip", r.Name)
			if ok then say(msg or "", C.Green) else say(res or "Couldn't equip it", C.Red) end
		else
			if not canBuy then say("You need " .. (r.Cost - (data.coins or 0)) .. " more coins for the " .. r.Name .. ".", C.Red); return end
			local ok, res, msg = call("buy", r.Name)
			if ok then say(msg or ("Bought the " .. r.Name .. "!"), C.Green) else say(res or "Couldn't buy it", C.Red) end
		end
		render()
	end)
end

local function sellCard(name, price, order)
	local it = Items.ByName[name]
	local have = (data.items and data.items[name]) or 0
	local card = box(list, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 86), BackgroundTransparency = 0.55, BackgroundColor3 = Color3.fromRGB(10, 12, 16) })
	new("Frame", { Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = it and it.Color or C.Dim, BorderSizePixel = 0 }, card)
	line(card, 8, name, it and it.Color or C.White, 16)
	line(card, 30, string.format("You have %d   |   %d coins each", have, price), C.Dim)
	local function sell(n)
		if have < 1 then say("You don't have any " .. name .. ".", C.Red); return end
		local ok, res, msg = call("sell", name, n)
		if ok then say(msg, C.Gold) else say(res or "Couldn't sell", C.Red) end
		render()
	end
	local b1 = button(card, "SELL 1", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -8), Size = UDim2.new(0.5, -15, 0, 26) })
	local b2, t2 = button(card, have > 0 and ("SELL ALL  +" .. have * price) or "SELL ALL", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -8), Size = UDim2.new(0.5, -15, 0, 26) })
	if have < 1 then t2.TextColor3 = C.Dim end
	b1.Activated:Connect(function() sell(1) end)
	b2.Activated:Connect(function() sell(have) end)
end

render = function()
	for _, c in ipairs(list:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	if not data then return end
	coinsLabel.Text = string.format("Coins: %s   |   Rod: %s", data.infCoins and "∞" or tostring(data.coins or 0), tostring(data.rod))
	tabRodsLabel.TextColor3 = tab == "Rods" and C.Green or C.Dim
	tabSellLabel.TextColor3 = tab == "Sell" and C.Green or C.Dim
	tabRodsStroke.Color = tab == "Rods" and C.Green or C.Border
	tabSellStroke.Color = tab == "Sell" and C.Green or C.Border
	if tab == "Rods" then
		for i, r in ipairs(Rods.List) do rodCard(r, i) end
	else
		local order = 0
		for _, it in ipairs(Items.List) do
			local price = Rods.SellPrice[it.Name]
			if price then order += 1; sellCard(it.Name, price, order) end
		end
		local total = 0
		for name, price in pairs(Rods.SellPrice) do total += ((data.items and data.items[name]) or 0) * price end
		text(list, { LayoutOrder = 99, Size = UDim2.new(1, 0, 0, 30), TextSize = 12, TextColor3 = C.Dim, TextWrapped = true,
			Text = total > 0 and ("Everything you have here is worth " .. total .. " coins.") or "Catch Fish and Old Boots by fishing, then sell them here." })
	end
end

local function refresh()
	call("get")
	render()
end

---------------------------------------------------------------- open / close
local function open()
	say("")
	panel.Visible = true
	player:SetAttribute("ShopOpen", true) -- (no rolling while a shop is open, like the Workshop)
	refresh()
end
local function close()
	panel.Visible = false
	player:SetAttribute("ShopOpen", nil)
end
OpenUpgrades.OnClientEvent:Connect(open)
closeBtn.Activated:Connect(close)
tabRods.Activated:Connect(function() tab = "Rods"; say(""); render() end)
tabSell.Activated:Connect(function() tab = "Sell"; say(""); render() end)
-- walking away from Finn closes it
task.spawn(function()
	local shop = workspace:WaitForChild("Lobby"):WaitForChild("UpgradesShop", 30)
	local finn = shop and shop:FindFirstChild("Finn")
	while true do
		task.wait(0.5)
		local froot = finn and finn:FindFirstChild("HumanoidRootPart")
		if panel.Visible and froot then
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and (hrp.Position - froot.Position).Magnitude > 24 then close() end
		end
	end
end)
-- coins can change while it's open (e.g. from Qan's quest)
player:GetAttributeChangedSignal("Coins"):Connect(function()
	if panel.Visible and data then data.coins = player:GetAttribute("Coins") or data.coins; render() end
end)

-- hide the roll HUD (current-height box, bottom-left) while the window is open, like the Workshop does
local hudHidden = false
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	local rollUI = player.PlayerGui:FindFirstChild("HeightRollUI")
	if not rollUI then return end
	if panel.Visible and rollUI.Enabled then
		rollUI.Enabled = false; hudHidden = true
	elseif not panel.Visible and hudHidden then
		rollUI.Enabled = true; hudHidden = false
	end
end)
