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
	{ Name = "Fish", Category = "Catch", Weight = 35, Rarity = "Common", Color = Color3.fromRGB(90, 165, 235),
	  Desc = "A fresh catch from under the island. Smells fishy." },
	{ Name = "Old Boot", Category = "Catch", Weight = 20, Rarity = "Common", Color = Color3.fromRGB(150, 105, 70),
	  Desc = "Somebody lost this off the edge. Still soggy." },
	-- fish species (models in ReplicatedStorage.FishingModels, sell prices in HeightRNG.Rods.SellPrice)
	{ Name = "Salmon", Category = "Catch", Weight = 25, Rarity = "Common", Color = Color3.fromRGB(236, 140, 118),
	  Desc = "Pink, strong and always swimming upstream." },
	{ Name = "Clownfish", Category = "Catch", Weight = 18, Rarity = "Common", Color = Color3.fromRGB(255, 125, 30),
	  Desc = "Small, stripy and very proud of it." },
	{ Name = "Tuna", Category = "Catch", Weight = 12, Rarity = "Rare", Color = Color3.fromRGB(70, 100, 160),
	  Desc = "A big, fast fish from the deep sky below the island." },
	{ Name = "Pufferfish", Category = "Catch", Weight = 9, Rarity = "Rare", Color = Color3.fromRGB(232, 205, 120),
	  Desc = "Puffs up when it's scared. Don't poke it." },
	{ Name = "Swordfish", Category = "Catch", Weight = 4, Rarity = "Epic", Color = Color3.fromRGB(80, 110, 170),
	  Desc = "It came up fighting, nose first." },
	{ Name = "Golden Koi", Category = "Catch", Weight = 2, Rarity = "Epic", Color = Color3.fromRGB(255, 200, 50),
	  Desc = "A shining legend of the sky waters. Very lucky." },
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

-- a random catch, by weight; luck (from your rod) multiplies the weight of everything that isn't Common
function Items.Catch(rng, luck)
	luck = luck or 1
	local function w(it) return it.Rarity == "Common" and it.Weight or it.Weight * luck end
	local sum = 0
	for _, it in ipairs(Items.List) do sum += w(it) end
	local r = (rng and rng:NextNumber() or math.random()) * sum
	for _, it in ipairs(Items.List) do
		r -= w(it)
		if r <= 0 then return it end
	end
	return Items.List[1]
end

function Items.ChanceText(it)
	return string.format("%d%%", math.floor(it.Weight / total * 100 + 0.5))
end

return Items
