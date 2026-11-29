-- Coin counter (left side, under the HUD buttons): a slim dark box with a thin muted-gold outline, bright corner
-- brackets, a small gold coin and your balance ("17,400"). Display only: the server owns the balance (the Coins
-- player attribute, set by HeightRNGServer). A short flash and a floating "+100" when you gain coins.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local gui = script.Parent

local CONFIG = {
	Position = UDim2.new(1, -16, 1, -24), -- bottom-right corner
	AnchorPoint = Vector2.new(1, 1),
	Size = Vector2.new(170, 30),
	Font = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold),
	Background = Color3.fromHex("07080A"),
	Outline = Color3.fromHex("8C7A3A"),   -- muted gold
	Bright = Color3.fromHex("FFF39A"),    -- corners and coin highlights
	Text = Color3.fromHex("F5E780"),
	Coin = Color3.fromHex("E8B730"),
	CoinDark = Color3.fromHex("9A6A10"),
}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local box = new("Frame", { Name = "Coins", AnchorPoint = CONFIG.AnchorPoint, Position = CONFIG.Position, Size = UDim2.fromOffset(CONFIG.Size.X, CONFIG.Size.Y),
	BackgroundColor3 = CONFIG.Background, BackgroundTransparency = 0.2, BorderSizePixel = 0 }, gui)
new("UIStroke", { Color = CONFIG.Outline, Thickness = 1, Transparency = 0.1 }, box)
for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do -- bright bracket corners
	local ap = Vector2.new(c[1], c[2])
	local off = Vector2.new(c[1] == 0 and -2 or 2, c[2] == 0 and -2 or 2)
	new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(7, 2), BackgroundColor3 = CONFIG.Bright, BorderSizePixel = 0, ZIndex = 3 }, box)
	new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(2, 7), BackgroundColor3 = CONFIG.Bright, BorderSizePixel = 0, ZIndex = 3 }, box)
end
-- the coin: gold disc, double ring, an embossed "C"
local coin = new("Frame", { Name = "CoinIcon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = CONFIG.Coin, BorderSizePixel = 0 }, box)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, coin)
new("UIStroke", { Color = CONFIG.Bright, Thickness = 1.5 }, coin)
local inner = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1 }, coin)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, inner)
new("UIStroke", { Color = CONFIG.CoinDark, Thickness = 1 }, inner)
new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "C", FontFace = CONFIG.Font, TextSize = 12, TextColor3 = CONFIG.CoinDark }, coin)
local coinScale = new("UIScale", {}, coin)
-- the amount
local amount = new("TextLabel", { Name = "Amount", Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -40, 1, 0), BackgroundTransparency = 1, Text = "0",
	FontFace = CONFIG.Font, TextSize = 19, TextColor3 = CONFIG.Text, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false }, box)
new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 10 }, amount)
amount.TextScaled = true -- big balances shrink instead of overflowing

local function commas(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then out = out:sub(2) end
	return out
end

local shown = player:GetAttribute("Coins") or 0
local function label(n) return player:GetAttribute("InfiniteCoins") and "∞" or commas(n) end
amount.Text = label(shown)
player:GetAttributeChangedSignal("InfiniteCoins"):Connect(function() amount.Text = label(player:GetAttribute("Coins") or 0) end)
player:GetAttributeChangedSignal("Coins"):Connect(function()
	local now = player:GetAttribute("Coins") or 0
	local gained = now - shown
	shown = now
	amount.Text = label(now)
	if gained > 0 and not player:GetAttribute("InfiniteCoins") then
		-- a short flash, the coin pops, and "+N" floats up
		amount.TextColor3 = Color3.new(1, 1, 1)
		TweenService:Create(amount, TweenInfo.new(0.6), { TextColor3 = CONFIG.Text }):Play()
		coinScale.Scale = 1.35
		TweenService:Create(coinScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local plus = new("TextLabel", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 36, 0, -2), Size = UDim2.fromOffset(120, 20), BackgroundTransparency = 1,
			Text = "+" .. commas(gained), FontFace = CONFIG.Font, TextSize = 18, TextColor3 = CONFIG.Bright, TextXAlignment = Enum.TextXAlignment.Left }, box)
		TweenService:Create(plus, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0, 36, 0, -26), TextTransparency = 1 }):Play()
		task.delay(1.2, function() plus:Destroy() end)
	end
end)

-- shown with the rest of the HUD (hidden during cutscenes / menus that hide the roll bar)
local rollUI = player:WaitForChild("PlayerGui"):WaitForChild("HeightRollUI")
local cut = rollUI:WaitForChild("Cutscene")
local function update() box.Visible = rollUI.Enabled and not cut.Visible end
rollUI:GetPropertyChangedSignal("Enabled"):Connect(update)
cut:GetPropertyChangedSignal("Visible"):Connect(update)
update()
