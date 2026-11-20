-- Custom player list (top-right), replacing Roblox's default one. You are pinned at the top; below are everyone
-- in the server, sorted by most rolls. Each row shows an emblem and the name in the colour (and font/glow) of the
-- player's equipped height, plus their roll count (2.61K, 95.6M...). Rare heights get a tinted row, the rarest
-- a shimmering one. The arrow button collapses it. Reads the server's player attributes "Height" and "Rolls".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Heights = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("Heights"))

local player = Players.LocalPlayer
local gui = script.Parent

-- hide Roblox's own player list (retry: SetCore can fail for a moment at start)
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end) then break end
		task.wait(0.5)
	end
end)

local HEAD = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local WIDTH, ROW, GAP = 320, 38, 4
local BG = Color3.fromRGB(10, 14, 22)
local LINE = Color3.fromRGB(150, 175, 200)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

-- 2610 -> "2.61K", 95600000 -> "95.6M"
local function short(n)
	n = tonumber(n) or 0
	local units = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	for _, u in ipairs(units) do
		if n >= u[1] then
			local v = n / u[1]
			local s = v >= 100 and string.format("%.0f", v) or v >= 10 and string.format("%.1f", v) or string.format("%.2f", v)
			return s .. u[2]
		end
	end
	return tostring(math.floor(n))
end

---------------------------------------------------------------- frame
local root = new("Frame", { Name = "PlayerList", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.fromOffset(WIDTH, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, gui)
local scale = new("UIScale", {}, root)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, GAP) }, root)

local function framed(parent, h, order)
	local f = new("Frame", { Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = BG, BackgroundTransparency = 0.3, BorderSizePixel = 0, LayoutOrder = order }, parent)
	new("UIStroke", { Color = LINE, Transparency = 0.55, Thickness = 1 }, f)
	return f
end

-- header: collapse arrow, "Player", "Rolls"
local header = framed(root, 28, 0)
local toggle = new("TextButton", { Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromRGB(35, 42, 55),
	BorderSizePixel = 0, Text = "", AutoButtonColor = true }, header)
new("UIStroke", { Color = LINE, Transparency = 0.4 }, toggle)
local arrow = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "▶", TextSize = 11, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, Rotation = 90 }, toggle)
new("TextLabel", { Size = UDim2.new(0.6, 0, 1, 0), Position = UDim2.fromOffset(30, 0), BackgroundTransparency = 1, Text = "Player", FontFace = HEAD, TextSize = 16,
	TextColor3 = Color3.fromRGB(225, 232, 240), TextXAlignment = Enum.TextXAlignment.Center }, header)
new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(0, 80, 1, 0), Position = UDim2.new(1, -10, 0, 0), BackgroundTransparency = 1, Text = "Rolls",
	FontFace = HEAD, TextSize = 16, TextColor3 = Color3.fromRGB(225, 232, 240) }, header)

-- your own row, then a list of everyone else
local mine = new("Frame", { Name = "You", Size = UDim2.new(1, 0, 0, ROW), BackgroundTransparency = 1, LayoutOrder = 1 }, root)
local others = new("Frame", { Name = "Others", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2 }, root)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, GAP) }, others)
new("UIPadding", { PaddingTop = UDim.new(0, 6) }, others) -- a small gap under your own row, like the reference
---------------------------------------------------------------- rows
local rows = {} -- player -> { frame, ... }
local shimmers = {}

local function heightOf(p)
	return Heights.ByName[p:GetAttribute("Height") or ""] or Heights.List[1]
end

local function buildRow(p, parent)
	local f = new("Frame", { Name = p.Name, Size = UDim2.new(1, 0, 0, ROW), BackgroundColor3 = BG, BackgroundTransparency = 0.3, BorderSizePixel = 0 }, parent)
	local stroke = new("UIStroke", { Color = LINE, Transparency = 0.55, Thickness = 1 }, f)
	local grad = new("UIGradient", { Enabled = false }, f)
	-- emblem: a dark square with a coloured gem in it
	local icon = new("Frame", { Size = UDim2.fromOffset(ROW - 6, ROW - 6), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromRGB(18, 22, 32), BorderSizePixel = 0 }, f)
	local iconStroke = new("UIStroke", { Thickness = 1.5 }, icon)
	local gem = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), Rotation = 45, BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1) }, icon)
	local gemGrad = new("UIGradient", { Rotation = 90 }, gem)
	local gemCore = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.4, 0.4), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25 }, gem)
	local name = new("TextLabel", { Size = UDim2.new(1, -(ROW + 96), 1, 0), Position = UDim2.fromOffset(ROW + 6, 0), BackgroundTransparency = 1, Text = p.DisplayName,
		TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, FontFace = HEAD }, f)
	local nameStroke = new("UIStroke", { Thickness = 1.2 }, name)
	local rolls = new("TextLabel", { AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(0, 80, 1, 0), Position = UDim2.new(1, -10, 0, 0), BackgroundTransparency = 1,
		Text = "0", FontFace = HEAD, TextSize = 19, TextColor3 = Color3.new(1, 1, 1) }, f)
	new("UIStroke", { Thickness = 1, Transparency = 0.3 }, rolls)
	return { frame = f, stroke = stroke, grad = grad, iconStroke = iconStroke, gem = gem, gemGrad = gemGrad, gemCore = gemCore, name = name, nameStroke = nameStroke, rolls = rolls }
end

local function paint(p, r)
	local h = heightOf(p)
	local c = h.Color
	r.rolls.Text = short(p:GetAttribute("Rolls"))
	-- same colour, font and outline as the HUD
	Heights.Style(r.name, h)
	r.nameStroke.Enabled = false
	r.iconStroke.Color = c
	r.gemGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), c)
	r.gemCore.BackgroundColor3 = h.Glow or c:Lerp(Color3.new(1, 1, 1), 0.6)
	-- rare heights get a tinted row; the rarest also shimmer
	local rare = h.Chance >= 1500
	local legendary = h.Chance >= 100000
	if rare then
		r.frame.BackgroundColor3 = c:Lerp(BG, 0.35)
		r.frame.BackgroundTransparency = 0.2
		r.grad.Enabled = true
		r.grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.5, Color3.new(0.55, 0.55, 0.55)),
			ColorSequenceKeypoint.new(1, Color3.new(0.25, 0.25, 0.25)),
		})
		r.stroke.Color = h.Glow or c
		r.stroke.Transparency = 0.15
		r.stroke.Thickness = legendary and 2 or 1.5
	else
		r.frame.BackgroundColor3 = BG
		r.frame.BackgroundTransparency = 0.3
		r.grad.Enabled = false
		r.stroke.Color = LINE
		r.stroke.Transparency = 0.55
		r.stroke.Thickness = 1
	end
	shimmers[r] = legendary or nil
	r.chance = h.Chance
end

local function sortOthers()
	local list = {}
	for p, r in pairs(rows) do if p ~= player then table.insert(list, { p = p, r = r }) end end
	table.sort(list, function(a, b)
		local ra, rb = a.p:GetAttribute("Rolls") or 0, b.p:GetAttribute("Rolls") or 0
		if ra ~= rb then return ra > rb end
		return a.p.Name < b.p.Name
	end)
	for i, e in ipairs(list) do e.r.frame.LayoutOrder = i end
end

local function add(p)
	if rows[p] then return end
	local r = buildRow(p, p == player and mine or others)
	rows[p] = r
	paint(p, r)
	local function changed() paint(p, r); sortOthers() end
	r.conns = {
		p:GetAttributeChangedSignal("Height"):Connect(changed),
		p:GetAttributeChangedSignal("Rolls"):Connect(changed),
	}
	sortOthers()
end

local function remove(p)
	local r = rows[p]
	if not r then return end
	for _, c in ipairs(r.conns) do c:Disconnect() end
	shimmers[r] = nil
	r.frame:Destroy()
	rows[p] = nil
	sortOthers()
end

for _, p in ipairs(Players:GetPlayers()) do add(p) end
Players.PlayerAdded:Connect(add)
Players.PlayerRemoving:Connect(remove)

-- the shimmer: a slow light sweep across the rarest rows
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for r in pairs(shimmers) do
		r.grad.Offset = Vector2.new(math.sin(t * 1.2) * 0.6, 0)
	end
end)

---------------------------------------------------------------- collapse / size / hide in cutscenes
local open = true
toggle.Activated:Connect(function()
	open = not open
	mine.Visible = open
	others.Visible = open
	TweenService:Create(arrow, TweenInfo.new(0.15), { Rotation = open and 90 or 0 }):Play()
end)

local function rescale()
	local v = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(v.X / 1300, v.Y / 700), 0.6, 1)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
rescale()

task.spawn(function()
	local rollUI = player:WaitForChild("PlayerGui"):WaitForChild("HeightRollUI")
	local cut = rollUI:WaitForChild("Cutscene")
	local function update() root.Visible = rollUI.Enabled and not cut.Visible end
	rollUI:GetPropertyChangedSignal("Enabled"):Connect(update)
	cut:GetPropertyChangedSignal("Visible"):Connect(update)
	update()
end)
