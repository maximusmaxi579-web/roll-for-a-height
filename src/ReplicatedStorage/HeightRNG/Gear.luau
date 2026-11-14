-- Craftable gear. Each piece is worn in one slot: Head, Back, Right (hand) or Left (hand).
-- You can wear one piece per slot; the luck of everything you wear multiplies together.
-- Recipe = heights from your storage and how many of each.
local Gear = {}

Gear.Slots = { "Head", "Back", "Right", "Left" }
Gear.SlotLetter = { Head = "H", Back = "B", Right = "R", Left = "L" }
Gear.SlotName = { Head = "Head", Back = "Back", Right = "Right hand", Left = "Left hand" }

Gear.List = {
	-- right hand
	{ Name = "Lucky Dice",      Slot = "Right", Luck = 1.05, Color = Color3.fromRGB(245, 245, 245),
	  Desc = "A big blocky die. Roll it before you roll!", Recipe = { { "Tall", 2 } } },
	-- head
	{ Name = "Golden Crown",    Slot = "Head", Luck = 1.30, Color = Color3.fromRGB(255, 205, 60),
	  Desc = "Royalty rolls better.", Recipe = { { "Huge", 1 }, { "Towering", 1 } } },
	-- back
	{ Name = "Casino Box",      Slot = "Back", Luck = 1.10, Color = Color3.fromRGB(220, 40, 50),
	  Desc = "A lucky slot machine strapped to your back. Jackpot!", Recipe = { { "Tall", 3 }, { "Lanky", 2 } } },
	{ Name = "Jetpack",         Slot = "Back", Luck = 1.15, Color = Color3.fromRGB(170, 175, 185),
	  Desc = "Twin rocket tanks. Looks fast, rolls lucky.", Recipe = { { "Lanky", 3 }, { "Big", 1 } } },
}

Gear.ByName = {}
for i, g in ipairs(Gear.List) do g.Index = i; Gear.ByName[g.Name] = g end

function Gear.CanCraft(gear, inv)
	for _, r in ipairs(gear.Recipe) do
		if (inv[r[1]] or 0) < r[2] then return false end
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
