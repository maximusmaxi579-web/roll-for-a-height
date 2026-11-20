-- Items you can catch by fishing with Qan (and keep in Inventory > Items).
-- Weight = how often it's caught compared to the others (bigger = more common).
-- Use = what happens when you use it from the inventory:
--   "Luck"   - your rolls get x Mult luck for Duration seconds
--   "Double" - every roll rolls twice for Duration seconds (you keep both heights; the better one is shown)
-- Using a potion while it's already active adds its time on top.
-- The 3D models live in ReplicatedStorage.FishingModels (same names).
local Items = {}

Items.List = {
	{ Name = "Lucky Potion", Category = "Potion", Weight = 15, Rarity = "Rare", Color = Color3.fromRGB(80, 235, 110),
	  Desc = "x2 luck on every roll for 3 minutes.", Use = "Luck", Mult = 2, Duration = 180 },
	{ Name = "2x Roll Potion", Category = "Potion", Weight = 10, Rarity = "Epic", Color = Color3.fromRGB(95, 150, 255),
	  Desc = "Every roll rolls twice for 3 minutes - you keep both heights.", Use = "Double", Duration = 180 },
	{ Name = "Fish", Category = "Catch", Weight = 50, Rarity = "Common", Color = Color3.fromRGB(90, 165, 235),
	  Desc = "A fresh catch from under the island. Smells fishy." },
	{ Name = "Old Boot", Category = "Catch", Weight = 25, Rarity = "Common", Color = Color3.fromRGB(150, 105, 70),
	  Desc = "Somebody lost this off the edge. Still soggy." },
}

-- Inventory > Items groups cards under these headings, in this order (add a category here, then use it above)
Items.Categories = {
	{ Name = "Potion", Color = Color3.fromHex("A2E5A0") },
	{ Name = "Catch", Color = Color3.fromHex("EBD28B") },
}

-- rarity: the colour of the name on its card (and in the catch pop-up), and the card's border accent
Items.RarityColor = {
	Common = Color3.fromHex("E9E9ED"),
	Rare = Color3.fromHex("65D9FF"),
	Epic = Color3.fromHex("FFF16B"),
}
Items.RarityBorder = {
	Common = Color3.fromHex("E9E9ED"),
	Rare = Color3.fromHex("E9E9ED"),
	Epic = Color3.fromHex("ECAF35"),
}

Items.ByName = {}
local total = 0
for i, it in ipairs(Items.List) do
	it.Index = i
	Items.ByName[it.Name] = it
	total += it.Weight
end

-- a random catch, by weight
function Items.Catch(rng)
	local r = (rng and rng:NextNumber() or math.random()) * total
	for _, it in ipairs(Items.List) do
		r -= it.Weight
		if r <= 0 then return it end
	end
	return Items.List[1]
end

function Items.ChanceText(it)
	return string.format("%d%%", math.floor(it.Weight / total * 100 + 0.5))
end

return Items
