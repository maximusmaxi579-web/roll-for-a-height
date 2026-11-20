-- Craftable gear. Each piece is worn in one slot: Head, Back, Right (hand) or Left (hand).
-- You can wear one piece per slot; the luck of everything you wear multiplies together.
-- Recipe = heights from your storage and how many of each.
local Gear = {}

Gear.Slots = { "Head", "Back", "Right", "Left" }
Gear.SlotLetter = { Head = "H", Back = "B", Right = "R", Left = "L" }
Gear.SlotName = { Head = "Head", Back = "Back", Right = "Right hand", Left = "Left hand" }

Gear.List = {
	-- back
	-- Luck Backpack: x1.25 luck. (Its Recipe is still a placeholder: the requested ingredients - Rare x3, Divinus x2,
	-- Crystallized x1 - aren't heights in this game.)
	{ Name = "Luck Backpack", Slot = "Back", Luck = 1.25, Color = Color3.fromRGB(80, 255, 120), Stack = true, -- (can be crafted again and again: 5 make a Frozen Backpack)
	  Desc = "A sturdy little pack stuffed with luck.", Recipe = { { "Tall", 3 }, { "Lanky", 2 }, { "Big", 1 } },
	  TitleColor = Color3.fromRGB(80, 255, 120) },
	-- Frozen Backpack: made from 5 Luck Backpacks (a gear ingredient: Gear = true)
	{ Name = "Frozen Backpack", Slot = "Back", Luck = 1.40, Color = Color3.fromRGB(140, 220, 255),
	  Desc = "Five Luck Backpacks frozen into one. Ice-cold luck.", Recipe = { { "Luck Backpack", 5, Gear = true } },
	  TitleColor = Color3.fromRGB(140, 220, 255) },
	-- right hand
	{ Name = "Jackpot Gauntlet", Slot = "Right", Luck = 2.75, Color = Color3.fromRGB(255, 200, 60),
	  Desc = "Spins on every roll. Hit 7-7-7 for x7 luck on your next roll!", Recipe = { { "Average", 777 }, { "Tall", 77 }, { "Mega", 7 } },
	  TitleColor = Color3.fromRGB(255, 200, 60) },
}

Gear.ByName = {}
for i, g in ipairs(Gear.List) do g.Index = i; Gear.ByName[g.Name] = g end

-- how many of a gear you own (owned[name] is true for one, or a number for stackable gear like the Luck Backpack)
function Gear.Count(owned, name)
	local v = owned and owned[name]
	if v == true then return 1 end
	return tonumber(v) or 0
end

-- how many of a recipe ingredient you have: heights from your storage, or gear you own (r.Gear)
function Gear.Have(r, inv, owned)
	if r.Gear then return Gear.Count(owned, r[1]) end
	return (inv and inv[r[1]]) or 0
end

function Gear.CanCraft(gear, inv, owned)
	for _, r in ipairs(gear.Recipe) do
		if Gear.Have(r, inv, owned) < r[2] then return false end
	end
	return true
end

-- total luck from a {slot = gearName} table
function Gear.TotalLuck(equipped)
	local luck = 1
	for _, name in pairs(equipped or {}) do
		local g = Gear.ByName[name]
		if g then luck *= g.Luck end
	end
	return luck
end

return Gear
