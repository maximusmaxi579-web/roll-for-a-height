-- Fishing rods (bought at Finn's Upgrades shop with coins) and what catches sell for.
--   Wait  = how long you wait for a bite (x the normal time; smaller = faster bites)
--   React = extra seconds you get to press Reel after the bite
--   Luck  = how much more often the rare catches (the potions) come up (x their normal chance)
--   Cost  = coins
local Rods = {}

-- The five voxel rods (made in Blender: Blender\FishingRods; models in ReplicatedStorage.FishingModels, "Model").
-- Weathered Wood -> Brasswood -> Forged Iron -> Gilded Gold -> Glacier.
Rods.List = {
	{ Name = "Weathered Wood", Model = "Rod_WeatheredWood", Starter = true, Color = Color3.fromRGB(150, 105, 60), Wait = 1, React = 0, Luck = 1,
	  Desc = "Qan's old handmade spare. It gets the job done." },
	{ Name = "Brasswood", Model = "Rod_Brasswood", Color = Color3.fromRGB(214, 168, 90), Wait = 0.85, React = 0.2, Luck = 1.5,
	  Desc = "Honey wood and brass fittings. A proper upgrade.", Cost = 250 },
	{ Name = "Forged Iron", Model = "Rod_ForgedIron", Color = Color3.fromRGB(170, 176, 188), Wait = 0.78, React = 0.3, Luck = 2,
	  Desc = "Heavy, riveted and impossible to snap.", Cost = 500 },
	{ Name = "Gilded Gold", Model = "Rod_GildedGold", Color = Color3.fromRGB(255, 200, 60), Wait = 0.7, React = 0.4, Luck = 2.5,
	  Desc = "Shiny enough to tempt the rare ones.", Cost = 1000 },
	{ Name = "Glacier", Model = "Rod_Glacier", Color = Color3.fromRGB(110, 200, 255), Wait = 0.55, React = 0.6, Luck = 4,
	  Desc = "Carved from sky ice. The rare catches can't resist it.", Cost = 3000 },
}

-- the old rods' names, so saves from before the voxel rods still work (each became the rod at the same price)
Rods.Renamed = { ["Wooden Rod"] = "Weathered Wood", ["Sturdy Rod"] = "Brasswood", ["Golden Rod"] = "Gilded Gold", ["Abyss Rod"] = "Glacier" }

-- coins you get for selling a catch at the shop
Rods.SellPrice = { ["Fish"] = 10, ["Old Boot"] = 4, ["Salmon"] = 15, ["Clownfish"] = 12, ["Tuna"] = 35, ["Pufferfish"] = 40, ["Swordfish"] = 90, ["Golden Koi"] = 150 }

Rods.ByName = {}
for i, r in ipairs(Rods.List) do r.Index = i; Rods.ByName[r.Name] = r end
for old, new in pairs(Rods.Renamed) do Rods.ByName[old] = Rods.ByName[new] end
Rods.Starter = Rods.List[1]

-- the rod with this name, or the starter rod
function Rods.Get(name)
	return Rods.ByName[name or ""] or Rods.Starter
end

-- short stat lines for the shop
function Rods.Stats(r)
	local lines = {}
	table.insert(lines, r.Wait < 1 and string.format("Bites %d%% faster", math.floor((1 - r.Wait) * 100 + 0.5)) or "Normal bite speed")
	table.insert(lines, r.React > 0 and string.format("+%.1fs to reel", r.React) or "Normal reel time")
	table.insert(lines, r.Luck > 1 and string.format("x%.1f rare catches", r.Luck) or "Normal catches")
	return lines
end

-- move a save's rods onto the new names (owned = { [name] = true }); returns the current rod's new name
function Rods.Migrate(owned, current)
	for old, new in pairs(Rods.Renamed) do
		if owned and owned[old] then owned[old] = nil; owned[new] = true end
	end
	return current and Rods.Renamed[current] or current
end

return Rods
