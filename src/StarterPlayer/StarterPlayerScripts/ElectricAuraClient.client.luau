-- Skyscraper's electric aura, client side: pixel lightning that flickers around random body parts,
-- and the blue glow pulsing. The particles themselves are made by ServerScriptService.HeightAuras,
-- which tags the HeightAura model "ElectricAura" (attribute ElectricScale = character scale).
-- One Heartbeat connection for every aura; lightning parts come from a small reused pool.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local WHITE = Color3.fromRGB(201, 255, 255)
local CYAN = Color3.fromRGB(0, 239, 255)
local BLUE = Color3.fromRGB(8, 123, 255)
local MAX_DIST = 600 -- skip auras further than this from the camera
local SEGMENTS = 6

local folder = Instance.new("Folder")
folder.Name = "ElectricAuraFX"
folder.Parent = workspace.CurrentCamera

local rng = Random.new()
local auras = {} -- model -> state

local function newSeg()
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Material = Enum.Material.Neon; p.Transparency = 1
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function addAura(model)
	if auras[model] then return end
	local char = model.Parent
	if not char then return end
	local parts = {}
	for _, bp in ipairs(char:GetChildren()) do
		if bp:IsA("BasePart") and bp.Name ~= "HumanoidRootPart" and bp.Transparency < 1 then table.insert(parts, bp) end
	end
	local bolts = {}
	for b = 1, 3 do
		local segs = {}
		for i = 1, SEGMENTS do segs[i] = newSeg() end
		bolts[b] = { segs = segs, hideAt = 0 }
	end
	auras[model] = {
		char = char, parts = parts, bolts = bolts, nextBolt = 0, seed = rng:NextNumber(0, 100),
		scale = model:GetAttribute("ElectricScale") or 1,
		glow = model:FindFirstChild("ElectricGlow", true),
	}
end

local function removeAura(model)
	local st = auras[model]
	if not st then return end
	for _, b in ipairs(st.bolts) do for _, p in ipairs(b.segs) do p:Destroy() end end
	auras[model] = nil
end

-- a jagged, square-sectioned bolt hugging one body part
local function strike(st, bolt, now)
	local bp = st.parts[rng:NextInteger(1, #st.parts)]
	if not bp or not bp.Parent then return end
	local half = bp.Size / 2
	local function onSurface()
		local v = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
		local axis = rng:NextInteger(1, 3)
		local push = rng:NextNumber(1.05, 1.5) * (rng:NextNumber() < 0.5 and -1 or 1)
		v = Vector3.new(axis == 1 and push or v.X, axis == 2 and push or v.Y, axis == 3 and push or v.Z)
		return bp.CFrame:PointToWorldSpace(v * half)
	end
	local a, b = onSurface(), onSurface()
	local u = 0.1 * st.scale
	local width = u * rng:NextNumber(0.6, 1.0)
	local jitter = (b - a).Magnitude * 0.22 + u * 1.2
	local prev = a
	local color = rng:NextNumber() < 0.35 and WHITE or (rng:NextNumber() < 0.6 and CYAN or BLUE)
	for i = 1, SEGMENTS do
		local nextP = i == SEGMENTS and b or a:Lerp(b, i / SEGMENTS) + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * jitter
		local seg = bolt.segs[i]
		local len = (nextP - prev).Magnitude
		seg.Size = Vector3.new(width, width, len + width)
		seg.CFrame = CFrame.lookAt((prev + nextP) / 2, nextP)
		seg.Color = color
		seg.Transparency = 0
		prev = nextP
	end
	bolt.hideAt = now + rng:NextNumber(0.05, 0.12)
end

local function hide(bolt)
	for _, p in ipairs(bolt.segs) do p.Transparency = 1 end
	bolt.hideAt = 0
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local camPos = workspace.CurrentCamera.CFrame.Position
	for model, st in pairs(auras) do
		if not model.Parent or not st.char.Parent then
			removeAura(model)
		else
			local root = st.char:FindFirstChild("HumanoidRootPart")
			local near = root and (root.Position - camPos).Magnitude < MAX_DIST + 20 * st.scale
			for _, bolt in ipairs(st.bolts) do
				if bolt.hideAt > 0 and (now >= bolt.hideAt or not near) then hide(bolt) end
			end
			if near then
				-- lightning: random intervals, a free bolt jumps to a new body part
				if now >= st.nextBolt then
					for _, bolt in ipairs(st.bolts) do
						if bolt.hideAt == 0 then strike(st, bolt, now); break end
					end
					st.nextBolt = now + rng:NextNumber(0.06, 0.28)
				end
				-- glow: slow breathing plus a little flicker so it never looks mechanical
				if st.glow and st.glow.Parent then
					local t = now + st.seed
					st.glow.Brightness = 2.2 * (0.75 + 0.25 * math.sin(t * 2.6) + 0.12 * math.sin(t * 7.3) + rng:NextNumber(-0.06, 0.06))
				end
			end
		end
	end
end)

CollectionService:GetInstanceAddedSignal("ElectricAura"):Connect(addAura)
CollectionService:GetInstanceRemovedSignal("ElectricAura"):Connect(removeAura)
for _, m in ipairs(CollectionService:GetTagged("ElectricAura")) do addAura(m) end
