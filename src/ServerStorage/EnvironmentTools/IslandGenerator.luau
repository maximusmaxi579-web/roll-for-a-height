-- IslandGenerator (ModuleScript, edit-time tool - it does not run in game).
-- Builds the Sky Islands floating voxel island into workspace.Lobby.FloatingIsland:
--   MainTerrain (grass blocks), IslandUnderside (dirt + stone, hanging rocks), Mountains (two snowy peaks),
--   River (Terrain water + bed), Waterfall, Forest (voxel pines), EnvironmentalDetails (rocks, bushes, ferns).
-- The rocket, the leaderboards, the gear shop and the spawn are left where they are: the ground stays flat
-- at y = 100 around them (KEEP zones) and no trees or river go there.
-- Run a stage from the command bar:  loadstring(game.ServerStorage.EnvironmentTools.IslandGenerator.Source)().island()
-- Stages: backup, island, mountains, river, waterfall, forest, details, lighting (run in that order).
local M = {}

local TOP, G = 100, 5 -- ground height, grass block size
local CX, CZ, RX, RZ = 45, -40, 290, 225 -- island centre and radii (an irregular oval)
local V3, CF = Vector3.new, CFrame.new
local rgb = Color3.fromRGB
local SMOOTH, PLASTIC = Enum.Material.SmoothPlastic, Enum.Material.Plastic

local GRASS = { rgb(76, 140, 58), rgb(62, 122, 48), rgb(92, 130, 52), rgb(84, 150, 64), rgb(70, 112, 50), rgb(102, 160, 72) }
local DIRT = { rgb(102, 68, 42), rgb(88, 58, 36), rgb(116, 72, 46), rgb(94, 70, 52) }
local STONE = { rgb(72, 74, 80), rgb(58, 60, 66), rgb(90, 94, 100), rgb(110, 114, 120), rgb(48, 50, 56) }
local PINE = { rgb(34, 78, 44), rgb(28, 66, 38), rgb(46, 94, 52), rgb(58, 98, 50), rgb(40, 86, 46) }
local BARK = { rgb(92, 62, 40), rgb(78, 52, 34), rgb(104, 70, 44) }
local SNOW, SNOW_SHADE = rgb(244, 247, 252), rgb(212, 226, 242)
local BED = { rgb(96, 92, 80), rgb(84, 82, 74), rgb(110, 104, 88) }

-- flat, tree-free zones: { x, z, radius } spawn, leaderboards, gear shop + shopkeeper, launch pad, pad stairs
M.KEEP = { { 0, 15, 26 }, { -23, 46, 28 }, { -12, -74, 32 }, { 210, -10, 52 }, { 166, -10, 16 } }
M.MOUNTAINS = {
	-- The live mountains are the Blender meshes (Blender/Mountains, 1.2x scale) at these spots; mountains() builds
	-- block versions instead, which are kept in ServerStorage.LobbyBackup.SlabMountains.
	{ name = "MainPeak", x = 95, z = -158, r = 84, h = 245, seed = 3,
		peaks = { { 0, 0, 1, 1 }, { -26, 16, 0.6, 0.55 }, { 30, 8, 0.55, 0.45 } } },
	{ name = "SecondPeak", x = -50, z = -178, r = 72, h = 150, seed = 8,
		peaks = { { 0, 0, 1, 1 }, { -30, 10, 0.7, 0.8 }, { 26, -12, 0.6, 0.72 }, { 8, 22, 0.5, 0.6 } } },
}
M.RIVER_START = -140

---------------------------------------------------------------- helpers
local function root()
	local lobby = workspace:FindFirstChild("Lobby")
	local f = lobby:FindFirstChild("FloatingIsland")
	if not f then f = Instance.new("Model"); f.Name = "FloatingIsland"; f.Parent = lobby end
	return f
end
local function sub(name, fresh)
	local f = root()
	local s = f:FindFirstChild(name)
	if s and fresh then s:Destroy(); s = nil end
	if not s then s = Instance.new("Model"); s.Name = name; s.Parent = f end
	return s
end

local made = 0
local function part(parent, size, cf, color, mat, studs, collide)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size; p.CFrame = cf; p.Color = color
	p.Material = mat or SMOOTH
	p.TopSurface = studs and Enum.SurfaceType.Studs or Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if collide == false then p.CanCollide = false; p.CanTouch = false end
	p.Parent = parent
	made += 1
	if made % 400 == 0 then task.wait() end
	return p
end
local function pick(r, t) return t[r:NextInteger(1, #t)] end

-- 0 at the centre, 1 at the (wobbly) rim
function M.edgeN(x, z)
	local dx, dz = (x - CX) / RX, (z - CZ) / RZ
	local th = math.atan2(dz, dx)
	local wob = 1 + 0.06 * math.sin(3 * th + 1.3) + 0.045 * math.sin(5 * th + 0.4) + 0.025 * math.sin(11 * th + 2)
	return math.sqrt(dx * dx + dz * dz) / wob
end
function M.riverX(z) return 50 + 16 * math.sin((z + 150) / 55) end
function M.riverW(z) return 8 + 14 * math.clamp((z - M.RIVER_START) / 240, 0, 1) end
-- < 1 inside the river channel
function M.riverDist(x, z)
	if z < M.RIVER_START then return 99 end
	return math.abs(x - M.riverX(z)) / (M.riverW(z) / 2)
end
function M.keepFactor(x, z)
	local k = 1
	for _, kz in ipairs(M.KEEP) do
		local d = math.sqrt((x - kz[1]) ^ 2 + (z - kz[2]) ^ 2)
		k = math.min(k, math.clamp((d - kz[3]) / 14, 0, 1))
	end
	return k
end
function M.inMountain(x, z, scale)
	for _, m in ipairs(M.MOUNTAINS) do
		if math.sqrt((x - m.x) ^ 2 + (z - m.z) ^ 2) < m.r * (scale or 0.85) then return true end
	end
	return false
end
local function mountainRise(x, z)
	local h = 0
	for _, m in ipairs(M.MOUNTAINS) do
		local d = math.sqrt((x - m.x) ^ 2 + (z - m.z) ^ 2)
		h = math.max(h, math.clamp(1 - (d - m.r * 0.8) / 45, 0, 1) * 7)
	end
	return h
end
-- ground height (studs above TOP) at a grid cell centre; -5 = river bed
function M.heightAt(x, z)
	local rd = M.riverDist(x, z)
	if rd < 1 then return -5 end
	local h = math.noise(x / 62, z / 62, 1.7) * 2.4 + math.noise(x / 21, z / 21, 4.2) * 1.1 + mountainRise(x, z)
	h *= M.keepFactor(x, z)
	if rd < 2.2 then h *= math.clamp((rd - 1) / 1.2, 0, 1) end -- banks slope down to the water
	return math.clamp(math.floor(h + 0.5), -1, 9)
end
function M.cellCentre(v) return math.floor(v / G) * G + G / 2 end
function M.groundY(x, z) return TOP + M.heightAt(M.cellCentre(x), M.cellCentre(z)) end
---------------------------------------------------------------- stage: backup (old lobby land -> ServerStorage)
M.OLD = { "MiniIslands", "LandFill", "TowerIsland", "MainIsland", "Foliage", "HangingVines", "GrassLip", "GrassTiles",
	"Trees", "Houses", "Village", "RockSpire", "Waterfall", "Plaza", "FloatingRocks", "Birds" }
function M.backup()
	local ss = game:GetService("ServerStorage")
	local b = ss:FindFirstChild("LobbyBackup") or Instance.new("Folder")
	b.Name = "LobbyBackup"; b.Parent = ss
	local moved = {}
	for _, n in ipairs(M.OLD) do
		local o = workspace.Lobby:FindFirstChild(n)
		if o then o.Parent = b; table.insert(moved, n); task.wait() end
	end
	return moved
end

---------------------------------------------------------------- stage: island top + underside
function M.island()
	local top, under = sub("MainTerrain", true), sub("IslandUnderside", true)
	local r = Random.new(11)
	for i = math.floor((CX - RX * 1.12) / G), math.ceil((CX + RX * 1.12) / G) do
		for j = math.floor((CZ - RZ * 1.12) / G), math.ceil((CZ + RZ * 1.12) / G) do
			local cx, cz = i * G + G / 2, j * G + G / 2
			local n = M.edgeN(cx, cz)
			if n < 1 then
				local h = M.heightAt(cx, cz)
				local topY = TOP + h
				if h <= -5 then
					part(top, V3(G, 4, G), CF(cx, topY - 2, cz), pick(r, BED), PLASTIC, true) -- river bed 91..95
				elseif n > 0.9 then
					-- rim: a grass cap and a ragged dirt column you can see from the side
					part(top, V3(G, 2, G), CF(cx, topY - 1, cz), pick(r, GRASS), PLASTIC, true)
					local depth = 6 + r:NextInteger(0, 10)
					part(top, V3(G, depth, G), CF(cx, topY - 2 - depth / 2, cz), pick(r, DIRT))
				else
					local hgt = topY - 92
					part(top, V3(G, hgt, G), CF(cx, 92 + hgt / 2, cz), pick(r, GRASS), PLASTIC, true)
				end
			end
		end
	end
	-- underside: dirt then stone, thickest in the middle, stepped and uneven, with rocks hanging below
	local U = 10
	for i = math.floor((CX - RX * 1.1) / U), math.ceil((CX + RX * 1.1) / U) do
		for j = math.floor((CZ - RZ * 1.1) / U), math.ceil((CZ + RZ * 1.1) / U) do
			local cx, cz = i * U + U / 2, j * U + U / 2
			local n = M.edgeN(cx, cz)
			if n < 0.97 then
				local T = 10 + 60 * (1 - n ^ 1.7) * (0.8 + 0.4 * (math.noise(cx / 40, cz / 40, 9) + 0.5))
				local dd = math.min(T, 9 + r:NextInteger(0, 7))
				part(under, V3(U, dd, U), CF(cx, 92 - dd / 2, cz), pick(r, DIRT))
				if T > dd then
					local st = T - dd
					part(under, V3(U, st, U), CF(cx, 92 - dd - st / 2, cz), pick(r, STONE))
				end
				if r:NextNumber() < 0.16 then
					local hl, w = r:NextNumber(5, 22), r:NextInteger(3, 7)
					part(under, V3(w, hl, w), CF(cx + r:NextNumber(-3, 3), 92 - T - hl / 2 + 1, cz + r:NextNumber(-3, 3)), pick(r, STONE))
				end
				if n > 0.82 and r:NextNumber() < 0.25 then -- chunks jutting out of the side
					local s = r:NextInteger(4, 8)
					local out = V3(cx - CX, 0, cz - CZ).Unit * r:NextNumber(3, 7)
					part(under, V3(s, s, s), CF(V3(cx, 92 - r:NextNumber(4, 18), cz) + out), pick(r, r:NextNumber() < 0.5 and DIRT or STONE))
				end
			end
		end
	end
	return made
end

---------------------------------------------------------------- stage: mountains
local function mountain(model, m)
	local r = Random.new(m.seed)
	local LAYER = 7
	for _, pk in ipairs(m.peaks) do
		local px, pz = m.x + pk[1], m.z + pk[2]
		local R, H = m.r * pk[3], m.h * pk[4]
		local snowline = TOP + H * 0.5
		local nL = math.floor(H / LAYER)
		for L = 0, nL do
			local t = L / nL
			local rad = R * (1 - t) ^ 1.25 + 2
			local y = TOP - 4 + L * LAYER + LAYER / 2
			for _ = 1, math.clamp(math.floor(rad / 10) + 2, 2, 7) do
				local a, off = r:NextNumber(0, 2 * math.pi), r:NextNumber(0, rad * 0.45)
				local bx, bz = px + math.cos(a) * off, pz + math.sin(a) * off
				local sx, sz = rad * r:NextNumber(0.75, 1.25), rad * r:NextNumber(0.55, 1.05)
				local yaw = ({ 0, 0, math.pi / 2, math.pi / 4, 0.25 })[r:NextInteger(1, 5)]
				local snowy = y > snowline + math.noise(bx / 30, bz / 30, m.seed) * 22
				local col = snowy and (r:NextNumber() < 0.7 and SNOW or SNOW_SHADE) or pick(r, STONE)
				local hgt = LAYER + r:NextNumber(0, 3)
				part(model, V3(sx, hgt, sz), CF(bx, y, bz) * CFrame.Angles(0, yaw, 0), col)
				-- snow dusting on rock just under the snow line: an irregular boundary, not a cap
				if not snowy and y > snowline - 30 and r:NextNumber() < 0.55 then
					part(model, V3(sx * 0.85, 1.2, sz * 0.85), CF(bx, y + hgt / 2 + 0.5, bz) * CFrame.Angles(0, yaw, 0), SNOW)
				end
			end
		end
		part(model, V3(4, 14, 4), CF(px, TOP - 4 + nL * LAYER + 10, pz), SNOW) -- summit
	end
end
function M.mountains()
	local f = sub("Mountains", true)
	for _, m in ipairs(M.MOUNTAINS) do
		local model = Instance.new("Model"); model.Name = m.name; model.Parent = f
		mountain(model, m)
	end
	return made
end

---------------------------------------------------------------- stage: river (Terrain water so it moves and you can swim)
function M.river()
	local terrain = workspace.Terrain
	terrain.WaterColor = rgb(34, 98, 100)
	terrain.WaterTransparency = 0.45
	terrain.WaterReflectance = 0.6
	terrain.WaterWaveSize = 0.08
	terrain.WaterWaveSpeed = 7
	local cells = 0
	for i = math.floor((CX - RX) / G), math.ceil((CX + RX) / G) do
		for j = math.floor((CZ - RZ) / G), math.ceil((CZ + RZ * 1.1) / G) do
			local cx, cz = i * G + G / 2, j * G + G / 2
			if M.edgeN(cx, cz) < 1 and M.riverDist(cx, cz) < 1 then
				terrain:FillBlock(CF(cx, 97, cz), V3(G, 4, G), Enum.Material.Water)
				cells += 1
				if cells % 100 == 0 then task.wait() end
			end
		end
	end
	return cells
end
---------------------------------------------------------------- stage: waterfall
M.FALL_TEX = "rbxassetid://0" -- set by the build (streak texture)
function M.lip()
	-- where the river centre line meets the front rim
	local z = 0
	while M.edgeN(M.riverX(z), z) < 0.985 and z < 400 do z += 0.5 end
	return M.riverX(z), z, M.riverW(z)
end
function M.waterfall(tex)
	local f = sub("Waterfall", true)
	local x, z, w = M.lip()
	local r = Random.new(5)
	local WATER = rgb(150, 210, 222)
	-- foam along the lip
	for k = -2, 2 do
		part(f, V3(w / 5 + 1, 1.4, 3), CF(x + k * w / 5, 99.2, z - 0.5) * CFrame.Angles(0, r:NextNumber(-0.1, 0.1), 0), rgb(240, 250, 252), SMOOTH, false, false)
	end
	-- the main fall: segments that curve slightly outward and fade as they drop
	local SEG = 26
	for k = 0, 9 do
		local topY = 99 - k * SEG
		local seg = part(f, V3(w * (1 - k * 0.02), SEG + 0.5, 1.6), CF(x, topY - SEG / 2, z + 1.5 + math.sqrt(k) * 2.2), WATER, Enum.Material.Glass, false, false)
		seg.Name = "FallSheet"; seg.Transparency = math.min(0.9, 0.25 + k * 0.07); seg.CastShadow = false
		if tex then
			for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
				local t = Instance.new("Texture"); t.Name = "FallTex"; t.Texture = tex; t.Face = face
				t.StudsPerTileU = 8; t.StudsPerTileV = 24; t.Transparency = 0.15 + k * 0.06; t.Parent = seg
			end
		end
	end
	-- two thin side streams
	for _, side in ipairs({ -1, 1 }) do
		local sx = x + side * (w / 2 + 3.5)
		for k = 0, 3 do
			local s = part(f, V3(2.2, SEG + 0.5, 1), CF(sx, 97 - k * SEG - SEG / 2, z + 1 + k * 0.8), WATER, Enum.Material.Glass, false, false)
			s.Name = "FallSheet"; s.Transparency = 0.35 + k * 0.15; s.CastShadow = false
			if tex then
				local t = Instance.new("Texture"); t.Name = "FallTex"; t.Texture = tex; t.Face = Enum.NormalId.Front
				t.StudsPerTileU = 4; t.StudsPerTileV = 20; t.Transparency = 0.3; t.Parent = s
			end
		end
	end
	-- mist at the lip, spray down the fall, cloud of mist far below
	local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local function mist(pos, size, o)
		local p = part(f, size, CF(pos), WATER, SMOOTH, false, false)
		p.Name = "MistEmitter"; p.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Texture = o.tex or SMOKE; e.Color = ColorSequence.new(rgb(235, 248, 252)); e.LightEmission = 0.2
		e.Size = NumberSequence.new(o.size[1], o.size[2]); e.Transparency = NumberSequence.new(o.alpha or 0.6, 1)
		e.Rate = o.rate; e.Lifetime = NumberRange.new(o.life[1], o.life[2]); e.Speed = NumberRange.new(o.speed[1], o.speed[2])
		e.Acceleration = o.accel or Vector3.zero; e.SpreadAngle = Vector2.new(25, 25); e.EmissionDirection = o.dir or Enum.NormalId.Top
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-15, 15); e.Shape = Enum.ParticleEmitterShape.Box
		e.Parent = p
	end
	mist(V3(x, 100, z + 2), V3(w, 1, 3), { size = { 5, 12 }, rate = 5, life = { 2, 3 }, speed = { 1, 3 }, alpha = 0.55 })
	mist(V3(x, 99 - SEG * 5, z + 6), V3(w, SEG * 9, 2), { size = { 1.2, 0.4 }, rate = 22, life = { 1, 1.8 }, speed = { 4, 9 },
		dir = Enum.NormalId.Bottom, accel = V3(0, -20, 0), alpha = 0.35, tex = "rbxasset://textures/particles/sparkles_main.dds" })
	mist(V3(x, 99 - SEG * 10, z + 12), V3(w * 1.5, 4, 10), { size = { 14, 30 }, rate = 4, life = { 3, 5 }, speed = { 1, 3 }, alpha = 0.6 })
	return x, z, w
end

---------------------------------------------------------------- stage: forest
local function pine(model, x, y, z, H, r)
	local tree = Instance.new("Model"); tree.Name = "Pine"
	local w = math.max(1.2, H * 0.07)
	part(tree, V3(w, H * 0.3, w), CF(x, y + H * 0.15, z), pick(r, BARK))
	local tiers = r:NextInteger(4, 6)
	local base = H * r:NextNumber(0.36, 0.46)
	local y0, span = y + H * 0.18, H * 0.72
	local tint = pick(r, PINE)
	for i = 0, tiers - 1 do
		local t = i / tiers
		local s = base * (1 - t * 0.8)
		local th = span / tiers * 1.1
		local yaw = (i % 2 == 0 and 0 or math.pi / 4) + r:NextNumber(-0.15, 0.15)
		part(tree, V3(s, th, s), CF(x + r:NextNumber(-0.4, 0.4) * w, y0 + t * span + th / 2, z + r:NextNumber(-0.4, 0.4) * w) * CFrame.Angles(0, yaw, 0),
			tint:Lerp(pick(r, PINE), 0.4), SMOOTH, false, false)
	end
	part(tree, V3(w * 0.9, H * 0.12, w * 0.9), CF(x, y0 + span + H * 0.06, z), tint, SMOOTH, false, false)
	tree.Parent = model
end
function M.forest()
	local f = sub("Forest", true)
	local r = Random.new(77)
	local trees = 0
	for gx = CX - RX, CX + RX, 12 do
		for gz = CZ - RZ, CZ + RZ, 12 do
			local px, pz = gx + r:NextNumber(-4.5, 4.5), gz + r:NextNumber(-4.5, 4.5)
			if M.edgeN(px, pz) < 0.93 and M.riverDist(px, pz) > 2 and M.keepFactor(px, pz) >= 1 and not M.inMountain(px, pz, 0.9) then
				local dens, big = 0.2, false
				if px < -30 or px > 120 then dens, big = 0.8, true end
				if pz < -120 then dens, big = math.max(dens, 0.65), true end
				if px > 5 and px < 100 and pz > -120 then dens = 0.1 end -- keep the river and mountain view open
				if r:NextNumber() < dens then
					local H = big and r:NextNumber(18, 38) or r:NextNumber(12, 24)
					pine(f, px, M.groundY(px, pz), pz, H, r)
					trees += 1
				end
			end
		end
	end
	-- giants walk through trees (the "Decor" collision group) instead of climbing onto the trunks
	for _, p in ipairs(f:GetDescendants()) do if p:IsA("BasePart") then p.CollisionGroup = "Decor" end end
	return trees
end
---------------------------------------------------------------- stage: rocks, bushes, ferns
function M.details()
	local f = sub("EnvironmentalDetails", true)
	local r = Random.new(23)
	local MOSS = rgb(92, 112, 78)
	local function rock(x, z, s, mossy)
		local y = M.groundY(x, z)
		part(f, V3(s, s * r:NextNumber(0.6, 1), s * r:NextNumber(0.8, 1.2)), CF(x, y + s * 0.3, z) * CFrame.Angles(0, r:NextNumber(0, 1.5), 0),
			mossy and MOSS or pick(r, STONE))
	end
	-- rocks along both river banks
	local _, lipZ = M.lip()
	for z = M.RIVER_START, lipZ - 4, 6 do
		for _, side in ipairs({ -1, 1 }) do
			if r:NextNumber() < 0.45 then
				local x = M.riverX(z) + side * (M.riverW(z) / 2 + r:NextNumber(1, 4))
				if M.keepFactor(x, z) >= 1 then rock(x, z, r:NextNumber(2, 5), r:NextNumber() < 0.4) end
			end
		end
	end
	-- big boulders at the mountain feet
	for _, m in ipairs(M.MOUNTAINS) do
		for _ = 1, 8 do
			local a = r:NextNumber(0, 2 * math.pi)
			local x, z = m.x + math.cos(a) * m.r * 1.05, m.z + math.sin(a) * m.r * 1.05
			if M.edgeN(x, z) < 0.92 and M.riverDist(x, z) > 2 then rock(x, z, r:NextNumber(6, 12), r:NextNumber() < 0.3) end
		end
	end
	-- bushes, ferns and stones scattered through the forest
	local placed = 0
	while placed < 340 do
		local x, z = CX + r:NextNumber(-RX, RX), CZ + r:NextNumber(-RZ, RZ)
		if M.edgeN(x, z) < 0.92 and M.riverDist(x, z) > 1.8 and M.keepFactor(x, z) >= 1 and not M.inMountain(x, z, 1) then
			local y = M.groundY(x, z)
			local kind = r:NextNumber()
			if kind < 0.45 then
				local s = r:NextNumber(2, 4)
				part(f, V3(s, s * 0.8, s), CF(x, y + s * 0.4, z) * CFrame.Angles(0, r:NextNumber(0, 1.5), 0), pick(r, PINE):Lerp(pick(r, GRASS), 0.5), SMOOTH, false, false)
			elseif kind < 0.8 then
				for k = 1, 3 do
					part(f, V3(0.4, r:NextNumber(1.2, 2.2), 2), CF(x, y + 0.9, z) * CFrame.Angles(0, k * 1.05 + r:NextNumber(-0.2, 0.2), r:NextNumber(-0.3, 0.3)),
						pick(r, GRASS), SMOOTH, false, false)
				end
			else
				rock(x, z, r:NextNumber(1, 2.2), r:NextNumber() < 0.5)
			end
			placed += 1
		end
	end
	for _, p in ipairs(f:GetDescendants()) do if p:IsA("BasePart") then p.CollisionGroup = "Decor" end end
	return made
end

---------------------------------------------------------------- stage: sky + light
function M.lighting()
	local L = game:GetService("Lighting")
	L.GlobalShadows = true
	local atm = L:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", L)
	atm.Density = 0.25; atm.Offset = 0.2; atm.Color = rgb(199, 222, 242); atm.Decay = rgb(106, 150, 190); atm.Glare = 0.15; atm.Haze = 0.8
	local rays = L:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect", L)
	rays.Intensity = 0.06; rays.Spread = 0.5
	local bloom = L:FindFirstChild("Bloom") or Instance.new("BloomEffect", L)
	bloom.Intensity = 0.4; bloom.Size = 24; bloom.Threshold = 1.8
	local cc = L:FindFirstChild("ColorCorrection") or Instance.new("ColorCorrectionEffect", L)
	cc.Brightness = 0.02; cc.Contrast = 0.1; cc.Saturation = 0.12; cc.TintColor = rgb(255, 252, 246)
end

return M
