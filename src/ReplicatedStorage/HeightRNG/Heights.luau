-- Height rarities. Chance is "1 in N". Scale is applied with Character:ScaleTo().
-- Edit this list to add/remove heights; keep it sorted from most common to rarest.
local Heights = {}

-- heights with a styled title (gradient letters, outline, glow, shine) take it from their aura's config
local Arcane = require(script.Parent:WaitForChild("ArcaneDarkConfig"))
local Aquatic = require(script.Parent:WaitForChild("AquaticConfig"))
local Zeus = require(script.Parent:WaitForChild("ZeusConfig"))

Heights.List = {
	{ Name = "Average",    Chance = 2,      Scale = 1.00, Color = Color3.fromRGB(255, 255, 255) },
	{ Name = "Tall",       Chance = 4,      Scale = 1.13, Color = Color3.fromRGB(190, 225, 170) },
	{ Name = "Lanky",      Chance = 6,      Scale = 1.25, Color = Color3.fromRGB(150, 205, 255), Title = Aquatic.Title }, -- "Lanky" in water blues
	{ Name = "Big",        Chance = 16,     Scale = 1.44, Color = Color3.fromRGB(110, 235, 110) },
	{ Name = "Huge",       Chance = 32,     Scale = 1.63, Color = Color3.fromRGB(80, 220, 210) },
	{ Name = "Towering",   Chance = 100,    Scale = 1.94, Color = Color3.fromRGB(255, 225, 90) },
	{ Name = "Mega",       Chance = 777,    Scale = 2.75, Color = Color3.fromRGB(255, 120, 180) },
	-- futuristic italic title: pale pink-white, coral towards the bottom, strong red glow
	{ Name = "Titan",      Chance = 1500,   Scale = 3.25, Color = Color3.fromRGB(255, 229, 234), Font = "TitilliumWeb", FontStyle = "Italic",
	  Glow = Color3.fromRGB(255, 38, 63), Gradient = ColorSequence.new(Color3.fromRGB(255, 246, 248), Color3.fromRGB(255, 120, 132)) },
	{ Name = "Behemoth",   Chance = 5000,   Scale = 3.88, Color = Color3.fromRGB(180, 110, 255), Title = Arcane.Title }, -- engraved violet lettering
	-- LIMITED: rollable only until Limited.Ends (UTC); anyone who rolled it keeps it after that
	{ Name = "Giant",      Chance = 5555,   Scale = 2.25, Color = Color3.fromRGB(255, 150, 50),
	  Limited = { Ends = DateTime.fromUniversalTime(2026, 12, 5, 0, 0, 0).UnixTimestamp } },
	{ Name = "Colossal",   Chance = 10000,  Scale = 4.75, Color = Color3.fromRGB(255, 215, 80), Font = "LuckiestGuy" },
	{ Name = "Goliath",    Chance = 10000,  Scale = 6.087, Color = Color3.fromRGB(205, 125, 60), Font = "Fondamento" },
	{ Name = "Hercules",   Chance = 50000,  Scale = 8.696, Color = Color3.fromRGB(255, 190, 50), Font = "GrenzeGotisch" },
	-- QUEST: only in your rolls once you've finished Simon's drill hunt (ServerScriptService.LagannQuest); 7 ft, a drill-mech suit
	{ Name = "Lagann",     Chance = 50000,  Scale = 84 / 69, Color = Color3.fromRGB(235, 64, 52), Font = "Bangers", Glow = Color3.fromRGB(120, 255, 140),
	  Quest = "Simon's drill hunt" },
	{ Name = "Skyscraper", Chance = 100000,  Scale = 13.044, Color = Color3.fromRGB(215, 255, 255), Font = "PermanentMarker", Glow = Color3.fromRGB(0, 225, 255) },
	-- the king of the gods: 79 ft tall, golden lightning; ivory-gold-amber italic serif title
	{ Name = "Zeus",       Chance = 1000000, Scale = 948 / 69, Color = Color3.fromRGB(255, 196, 50), Title = Zeus.Title },
	-- the smallest of all: shrunk down to 1 ft 1 in (13 inches); blue letters with a red glow, like its atom
	{ Name = "Atomic",     Chance = 2500000, Scale = 13 / 69, Color = Color3.fromRGB(110, 175, 255), Font = "Michroma", Glow = Color3.fromRGB(255, 45, 55),
	  Tagline = "The Smallest of All" }, -- (the small line under the name on its tag)
	-- QUEST: part 2 of Simon's questline (roll 250 times + catch 25 fish) adds it to your rolls; a 30 ft drill mech.
		{ Name = "Gurren Lagann", Chance = 5000000, Scale = 360 / 69, Color = Color3.fromRGB(255, 70, 45), Font = "Bangers", Glow = Color3.fromRGB(255, 205, 60),
	  Quest = "Simon's questline", Tagline = "Drill to the Sky" },
	-- QUEST: part 3 of Simon's questline (after Gurren Lagann: roll 750 times + catch 50 fish) adds it to your rolls.
	-- A 50 ft two-form mech (your Blender "Armored and Flight Forms"): press E to turn into its flight form and fly.
	-- The rarest height of all.
	{ Name = "Arc Gurren Lagann", Chance = 50000000, Scale = 600 / 69, Color = Color3.fromRGB(150, 215, 190), Font = "Bangers",
	  Glow = Color3.fromRGB(255, 50, 70), Quest = "Simon's questline", Tagline = "Armored. Airborne." },
}

Heights.ByName = {}
for i, h in ipairs(Heights.List) do
	h.Index = i
	Heights.ByName[h.Name] = h
	-- a Title style also sets the name's font, its top-to-bottom gradient and its outline everywhere
	local T = h.Title
	if T then
		h.Font = h.Font or T.Font
		h.FontWeight = h.FontWeight or T.FontWeight
		h.FontStyle = h.FontStyle or T.FontStyle
		h.Gradient = h.Gradient or ColorSequence.new({
			ColorSequenceKeypoint.new(0, T.Top), ColorSequenceKeypoint.new(0.5, T.Middle), ColorSequenceKeypoint.new(1, T.Bottom) })
		h.Outline = h.Outline or T.Outline
	end
end

Heights.RollCooldown = 1.0      -- seconds between rolls
Heights.LuckyEvery = 10         -- every Nth roll is a lucky roll
Heights.LuckyMultiplier = 2     -- luck on lucky rolls
Heights.CutsceneAt = 250        -- 1 in N or rarer gets a cutscene
Heights.AnnounceAt = 1000       -- 1 in N or rarer is announced to the server

-- Limited-time heights (Limited = { Ends = unix time }) can only be rolled until they end; owners keep them.
function Heights.Now()
	local ok, t = pcall(function() return workspace:GetServerTimeNow() end)
	return ok and t or os.time()
end
function Heights.IsRollable(h, now)
	return not (h.Limited and h.Limited.Ends and (now or Heights.Now()) >= h.Limited.Ends)
end
function Heights.LimitedText(h, now) -- "LIMITED · ends in 13d 4h" (nil for normal heights)
	if not h or not h.Limited then return nil end
	local left = math.floor((h.Limited.Ends or 0) - (now or Heights.Now()))
	if left <= 0 then return "LIMITED \u{00B7} no longer rollable" end
	local d, hr, m = left // 86400, (left % 86400) // 3600, (left % 3600) // 60
	return "LIMITED \u{00B7} ends in " .. (d > 0 and (d .. "d " .. hr .. "h") or (hr .. "h " .. m .. "m"))
end

-- Roll from rarest to most common; first hit wins.
function Heights.Roll(luck, rng, unlocked) -- unlocked = { [heightName] = true } for quest heights
	luck = luck or 1
	rng = rng or Random.new()
	for i = #Heights.List, 2, -1 do
		local h = Heights.List[i]
		if Heights.IsRollable(h) and (not h.Quest or (unlocked and unlocked[h.Name])) and rng:NextNumber() < (luck / h.Chance) then
			return h
		end
	end
	return Heights.List[1]
end

-- A scale 1 character is shown as 5 ft 9 in.
function Heights.Format(scale)
	local inches = math.floor(69 * scale + 0.5)
	return string.format("%d ft %d in", inches // 12, inches % 12)
end

-- Special fonts for the rarest heights (nil = use the normal font)
-- Glow = an outline colour used instead of the dark outline (Skyscraper: icy letters with a cyan glow)
function Heights.FontFor(h)
	if h and h.Font then
		return Font.new("rbxasset://fonts/families/" .. h.Font .. ".json", h.FontWeight and Enum.FontWeight[h.FontWeight] or Enum.FontWeight.Bold,
			h.FontStyle == "Italic" and Enum.FontStyle.Italic or Enum.FontStyle.Normal)
	end
	return nil
end

-- The look of a height's name everywhere (HUD, inventory, collections, player list): its colour, its own font
-- (or the HUD's Source Sans), a soft dark outline, or a bright glow outline for heights with a Glow colour.
-- onLight = true on light/white backgrounds: the outline is made solid so pale names stay readable.
Heights.DefaultFont = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Regular)
function Heights.Style(label, h, onLight)
	label.FontFace = Heights.FontFor(h) or Heights.DefaultFont
	label.TextColor3 = h.Color
	local st = label:FindFirstChild("HeightStroke") or Instance.new("UIStroke")
	st.Name = "HeightStroke"
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	if h.Glow then
		st.Color = h.Glow; st.Thickness = 2.5; st.Transparency = 0
	elseif h.Outline then -- a solid coloured outline (titled heights: Lanky's navy, Behemoth's purple, Zeus's bronze)
		st.Color = h.Outline; st.Thickness = 2; st.Transparency = 0
	else
		st.Color = Color3.new(0, 0, 0); st.Thickness = 1.5; st.Transparency = onLight and 0 or 0.45
	end
	st.Parent = label
	-- a top-to-bottom colour gradient on the letters (e.g. Titan: bright pink-white to coral)
	local gr = label:FindFirstChild("HeightGradient")
	if h.Gradient then
		gr = gr or Instance.new("UIGradient")
		gr.Name = "HeightGradient"; gr.Rotation = 90; gr.Color = h.Gradient; gr.Parent = label
		label.TextColor3 = Color3.new(1, 1, 1)
	elseif gr then
		gr:Destroy()
	end
end

-- Rarity tier shown in Collections: Atomic and Zeus are MYTHIC, Hercules / Goliath / Skyscraper are
-- LEGENDARY, and the rest are COMMON, RARE or EPIC by their odds.
Heights.Tiers = { Atomic = "MYTHIC", Zeus = "MYTHIC", Hercules = "LEGENDARY", Goliath = "LEGENDARY", Skyscraper = "LEGENDARY" }
function Heights.TierOf(h)
	if h.Limited then return "LIMITED" end
	if h.Quest then return "QUEST" end
	if Heights.Tiers[h.Name] then return Heights.Tiers[h.Name] end
	if h.Chance <= 6 then return "COMMON" elseif h.Chance <= 250 then return "RARE" end
	return "EPIC"
end

function Heights.FormatChance(n)
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then out = out:sub(2) end
	return "1 in " .. out
end

return Heights
