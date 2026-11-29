-- Can you fish here? Next to the edge of the island, or next to water (the lagoon, the river).
-- FishingEdge.find(feet, extraRange, ignore) looks down at 16 points on a circle round your feet, RANGE studs out
-- (plus extraRange, e.g. half the size of a tall character). Where there's water, or no ground just below your feet's
-- level (the edge), you can fish that way. Returns the flat direction to cast in and what's there ("water" / "edge"),
-- or nil when there's nothing to fish in nearby.
-- Used by FishingServer (to allow casting) and FishingClient (to show the Fish button and aim the cast).
local FishingEdge = {}

FishingEdge.RANGE = 2.5 -- how close your feet must be to the water / the drop: about 2 steps, the SAME at every height
FishingEdge.DROP = 60   -- only a real drop off the island counts as an edge (not a platform, a cliff or a roof)
local POINTS = 16
-- the water you can fish in (the river can't be fished): { centre (x, z), radius }
FishingEdge.WATERS = {
	{ Vector3.new(85, 0, 95), 34 }, -- the lagoon
}
FishingEdge.ANY_WATER = true -- any water counts (the lagoon, the river...); false = only the WATERS listed above
local function fishableWater(p)
	if FishingEdge.ANY_WATER then return true end
	for _, w in ipairs(FishingEdge.WATERS) do
		if (Vector3.new(p.X, 0, p.Z) - w[1]).Magnitude <= w[2] then return true end
	end
	return false
end

function FishingEdge.find(feet, extraRange, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore or {}
	params.IgnoreWater = true
	local wet = RaycastParams.new()
	wet.FilterType = Enum.RaycastFilterType.Exclude
	wet.FilterDescendantsInstances = ignore or {}
	wet.IgnoreWater = false
	-- you must be standing on something yourself (not swimming)
	if not workspace:Raycast(feet + Vector3.new(0, 3, 0), Vector3.new(0, -3 - FishingEdge.DROP, 0), params) then return nil end
	local r = FishingEdge.RANGE + (extraRange or 0)
	local water, edge = Vector3.zero, Vector3.zero
	for i = 1, POINTS do
		local a = (i / POINTS) * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = feet + dir * r
		local w = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -4 - FishingEdge.DROP, 0), wet)
		if w and w.Material == Enum.Material.Water then
			if fishableWater(p) then water += dir end -- (other water, like the river, doesn't count)
		elseif not workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -4 - FishingEdge.DROP, 0), params) then
			edge += dir
		end
	end
	if water.Magnitude > 0.01 then return water.Unit, "water" end
	if edge.Magnitude > 0.01 then return edge.Unit, "edge" end
	return nil
end

-- the water surface below a point (for the bobber to float on), or nil
function FishingEdge.waterSurface(pos, ignore)
	local wet = RaycastParams.new()
	wet.FilterType = Enum.RaycastFilterType.Exclude
	wet.FilterDescendantsInstances = ignore or {}
	wet.IgnoreWater = false
	local hit = workspace:Raycast(pos + Vector3.new(0, 40, 0), Vector3.new(0, -90, 0), wet)
	if hit and hit.Material == Enum.Material.Water and fishableWater(pos) then return hit.Position.Y end
	return nil
end

return FishingEdge
