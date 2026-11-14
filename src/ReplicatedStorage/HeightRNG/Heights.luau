-- Height rarities. Chance is "1 in N". Scale is applied with Character:ScaleTo().
-- Edit this list to add/remove heights; keep it sorted from most common to rarest.
local Heights = {}

Heights.List = {
	{ Name = "Average",    Chance = 2,      Scale = 1.00, Color = Color3.fromRGB(255, 255, 255) },
	{ Name = "Tall",       Chance = 4,      Scale = 1.13, Color = Color3.fromRGB(190, 225, 170) },
	{ Name = "Lanky",      Chance = 6,      Scale = 1.25, Color = Color3.fromRGB(150, 205, 255) },
	{ Name = "Big",        Chance = 16,     Scale = 1.44, Color = Color3.fromRGB(110, 235, 110) },
	{ Name = "Huge",       Chance = 32,     Scale = 1.63, Color = Color3.fromRGB(80, 220, 210) },
	{ Name = "Towering",   Chance = 100,    Scale = 1.94, Color = Color3.fromRGB(255, 225, 90) },
	{ Name = "Giant",      Chance = 250,    Scale = 2.25, Color = Color3.fromRGB(255, 150, 50) },
	{ Name = "Mega",       Chance = 777,    Scale = 2.75, Color = Color3.fromRGB(255, 120, 180) },
	{ Name = "Titan",      Chance = 1500,   Scale = 3.25, Color = Color3.fromRGB(255, 70, 70) },
	{ Name = "Behemoth",   Chance = 5000,   Scale = 3.88, Color = Color3.fromRGB(180, 110, 255), Font = "Creepster" },
	{ Name = "Colossal",   Chance = 10000,  Scale = 4.75, Color = Color3.fromRGB(255, 215, 80), Font = "LuckiestGuy" },
	{ Name = "Goliath",    Chance = 10000,  Scale = 3.478, Color = Color3.fromRGB(205, 125, 60), Font = "Fondamento" },
	{ Name = "Hercules",   Chance = 50000,  Scale = 8.696, Color = Color3.fromRGB(255, 190, 50), Font = "GrenzeGotisch" },
	{ Name = "Skyscraper", Chance = 100000,  Scale = 6.00, Color = Color3.fromRGB(120, 230, 255), Rainbow = true, Font = "Michroma" },
}

Heights.ByName = {}
for i, h in ipairs(Heights.List) do
	h.Index = i
	Heights.ByName[h.Name] = h
end

Heights.RollCooldown = 1.0      -- seconds between rolls
Heights.LuckyEvery = 10         -- every Nth roll is a lucky roll
Heights.LuckyMultiplier = 2     -- luck on lucky rolls
Heights.CutsceneAt = 250        -- 1 in N or rarer gets a cutscene
Heights.AnnounceAt = 1000       -- 1 in N or rarer is announced to the server

-- Roll from rarest to most common; first hit wins.
function Heights.Roll(luck, rng)
	luck = luck or 1
	rng = rng or Random.new()
	for i = #Heights.List, 2, -1 do
		local h = Heights.List[i]
		if rng:NextNumber() < (luck / h.Chance) then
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
function Heights.FontFor(h)
	if h and h.Font then
		return Font.new("rbxasset://fonts/families/" .. h.Font .. ".json", Enum.FontWeight.Bold)
	end
	return nil
end

function Heights.FormatChance(n)
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then out = out:sub(2) end
	return "1 in " .. out
end

return Heights
