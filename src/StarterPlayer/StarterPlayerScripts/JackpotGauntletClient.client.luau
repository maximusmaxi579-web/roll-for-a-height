-- Jackpot Gauntlet animation, on every player's screen. The server (HeightRNGServer, spinGauntlet) decides each
-- spin and sets attributes on the worn gauntlet (tag "JackpotGauntlet"): SpinId (+1 per spin), Result ("7,BAR,$"),
-- Jackpot (true on 7-7-7). Here: the three reels flick through symbols and stop one by one on the result while the
-- lights chase round the display; a 7-7-7 makes the lights flash and shows "777  x7 LUCK!" above the gauntlet, and
-- tells its owner that the next roll has x7 luck.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local player = Players.LocalPlayer

local SYMBOLS = {
	["7"] = { "7", Color3.fromRGB(225, 30, 45) },
	BAR = { "BAR", Color3.fromRGB(30, 30, 36) },
	["$"] = { "$", Color3.fromRGB(40, 170, 70) },
	STAR = { "\u{2605}", Color3.fromRGB(240, 175, 20) },
	GEM = { "\u{25C6}", Color3.fromRGB(60, 120, 240) },
}
local KEYS = { "7", "BAR", "$", "STAR", "GEM" }
local YELLOW, WHITE = Color3.fromRGB(255, 220, 40), Color3.new(1, 1, 1)

local function show(label, key)
	local s = SYMBOLS[key] or SYMBOLS["7"]
	label.Text = s[1]; label.TextColor3 = s[2]
end

local function reelLabels(g)
	local labels = {}
	for i = 1, 3 do
		local r = g:FindFirstChild("Reel" .. i)
		local gui = r and r:FindFirstChild("SymbolGui")
		labels[i] = gui and gui:FindFirstChild("Symbol")
	end
	return labels
end

local function lights(g)
	local list = {}
	for _, p in ipairs(g:GetChildren()) do if p.Name == "Light" and p:IsA("BasePart") then table.insert(list, p) end end
	return list
end

local busy = setmetatable({}, { __mode = "k" })
local function spin(g)
	if busy[g] then return end
	busy[g] = true
	local labels = reelLabels(g)
	local bulbs = lights(g)
	local result = string.split(g:GetAttribute("Result") or "7,7,7", ",")
	local jackpot = g:GetAttribute("Jackpot") == true
	local stopAt = { 0.7, 1.0, 1.3 } -- reels stop one by one
	local t0 = os.clock()
	local stopped = { false, false, false }
	local tick = 0
	while g.Parent and not (stopped[1] and stopped[2] and stopped[3]) do
		local t = os.clock() - t0
		tick += 1
		for i = 1, 3 do
			local l = labels[i]
			if l and not stopped[i] then
				if t >= stopAt[i] then
					stopped[i] = true
					show(l, result[i])
				else
					show(l, KEYS[math.random(1, #KEYS)])
				end
			end
		end
		-- chasing lights
		for k, b in ipairs(bulbs) do b.Color = ((k + tick) % 3 == 0) and WHITE or YELLOW end
		task.wait(0.06)
	end
	for _, b in ipairs(bulbs) do b.Color = YELLOW end
	if jackpot and g.Parent then
		-- flash + "777 x7 LUCK!" above the gauntlet
		local root = g.PrimaryPart or g:FindFirstChildWhichIsA("BasePart")
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(220, 50); bb.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0); bb.AlwaysOnTop = true; bb.LightInfluence = 0
		bb.Adornee = root; bb.Parent = g
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextScaled = true
		t.Text = "777  x7 LUCK!"; t.TextColor3 = YELLOW; t.FontFace = Font.new("rbxasset://fonts/families/PressStart2P.json"); t.Parent = bb
		local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.fromRGB(120, 30, 0); st.Parent = t
		for n = 1, 16 do
			for _, b in ipairs(bulbs) do b.Color = (n % 2 == 0) and WHITE or YELLOW end
			bb.StudsOffsetWorldSpace = Vector3.new(0, 2.5 + n * 0.06, 0)
			task.wait(0.12)
		end
		for _, b in ipairs(bulbs) do b.Color = YELLOW end
		bb:Destroy()
		if g:GetAttribute("Owner") == player.UserId then
			pcall(function()
				StarterGui:SetCore("SendNotification", { Title = "JACKPOT! 777", Text = "Your next roll has x7 luck!", Duration = 5 })
			end)
		end
	end
	busy[g] = nil
end

local function watch(g)
	g:GetAttributeChangedSignal("SpinId"):Connect(function() task.spawn(spin, g) end)
end
CollectionService:GetInstanceAddedSignal("JackpotGauntlet"):Connect(watch)
for _, g in ipairs(CollectionService:GetTagged("JackpotGauntlet")) do watch(g) end
