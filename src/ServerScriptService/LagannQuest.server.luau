--[[ Simon's drill hunt - the questline that unlocks the LAGANN height.
  Simon (an NPC in his cave by the mountain, Workspace.Lobby.SimonCave) lost 5 parts of his drill around the island
  (at random spots, different for everyone: templates in ReplicatedStorage.LagannDrillPartTemplates). Find all 5 (walk up and press the "Pick up" prompt), go back and talk to him, and
  Lagann (1 in 50,000) is added to YOUR rolls from then on. Progress is saved (HeightRNGServer keeps it in your save and
  exposes it through its LagannQuestBridge). Each player only sees the parts they still need
  (StarterPlayerScripts.LagannQuestClient hides the rest on their screen), and the client shows Simon's lines. ]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local bridge = ServerScriptService:WaitForChild("HeightRNGServer"):WaitForChild("LagannQuestBridge")
local lobby = workspace:WaitForChild("Lobby")
local cave = lobby:WaitForChild("SimonCave")
local partsFolder = ReplicatedStorage:WaitForChild("LagannDrillPartTemplates") -- (templates: each player's screen places them)
local TOTAL = #partsFolder:GetChildren()
local LAGANN = Heights.ByName.Lagann
local HttpService = game:GetService("HttpService")

---------------------------------------------------------------- drill parts at random spots, different for everyone
-- Once per server, open ground spots on the island are found with raycasts (the same spots every server, since the
-- seed is fixed and the map doesn't change). Each player gets TOTAL of them, picked with their UserId as the seed:
-- different for everyone, but the same for you every visit (so your saved progress still matches). The spots go to
-- the player in the "DrillSpots" attribute (JSON); LagannQuestClient places the parts there on their screen only.
local SPOT_AREA = { minX = -190, maxX = 190, minZ = -120, maxZ = 165, groundMin = 98, groundMax = 107 }
local SPOT_SPACING = 30 -- studs between candidate spots
local CANDIDATES = {}
local function findCandidates()
	local spawnLoc = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local spawnPos = spawnLoc and spawnLoc.Position or Vector3.new(0, 100, 15)
	local caveCF, caveSize = cave:GetBoundingBox()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ignore, p.Character) end end
	params.FilterDescendantsInstances = ignore
	local rng = Random.new(20261129)
	for _ = 1, 4000 do
		if #CANDIDATES >= 45 then break end
		local x, z = rng:NextNumber(SPOT_AREA.minX, SPOT_AREA.maxX), rng:NextNumber(SPOT_AREA.minZ, SPOT_AREA.maxZ)
		local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -400, 0), params)
		if hit and hit.Position.Y >= SPOT_AREA.groundMin and hit.Position.Y <= SPOT_AREA.groundMax and hit.Normal.Y > 0.85 then
			local inst = hit.Instance
			local ok = hit.Material ~= Enum.Material.Water
				and not (inst:IsA("BasePart") and inst.Transparency > 0.6)
				and not inst.Name:lower():find("water") and not inst.Name:lower():find("lagoon")
				and (hit.Position - spawnPos).Magnitude > 30
			if ok then -- not inside the cave's box, open sky above (not inside a stall or a house)
				local lp = caveCF:PointToObjectSpace(hit.Position)
				if math.abs(lp.X) < caveSize.X / 2 + 8 and math.abs(lp.Z) < caveSize.Z / 2 + 8 then ok = false end
			end
			if ok and workspace:Raycast(hit.Position + Vector3.new(0, 1, 0), Vector3.new(0, 80, 0), params) then ok = false end
			if ok then
				for _, c in ipairs(CANDIDATES) do if (c.pos - hit.Position).Magnitude < SPOT_SPACING then ok = false break end end
			end
			if ok then table.insert(CANDIDATES, { pos = hit.Position }) end
		end
	end
	-- a hint for each spot: the nearest of the original part spots' descriptions, or the side of the island
	local landmarks = {}
	for _, m in ipairs(partsFolder:GetChildren()) do
		local p = m:GetAttribute("OriginalPos")
		if p then table.insert(landmarks, { pos = p, where = m:GetAttribute("Where") }) end
	end
	for _, c in ipairs(CANDIDATES) do
		local best, bestD = nil, 70
		for _, l in ipairs(landmarks) do
			local d = (l.pos - c.pos).Magnitude
			if d < bestD and l.where then best, bestD = l.where, d end
		end
		if not best then
			local d = c.pos - spawnPos
			local ns = (d.Z < -40 and "north") or (d.Z > 40 and "south") or ""
			local ew = (d.X > 40 and "east") or (d.X < -40 and "west") or ""
			best = "on the " .. ((ns .. ew) ~= "" and (ns .. (ns ~= "" and ew ~= "" and "-" or "") .. ew) or "middle") .. " side of the island"
		end
		c.where = best
	end
	-- (fallback: the original five spots, if the island scan found too few)
	if #CANDIDATES < TOTAL then
		for _, l in ipairs(landmarks) do table.insert(CANDIDATES, { pos = l.pos, where = l.where }) end
	end
end
findCandidates()

local playerSpots = {} -- [player] = { ["1"] = { pos, where }, ... }
local function spotsFor(player)
	if playerSpots[player] then return playerSpots[player] end
	local rng = Random.new(player.UserId > 0 and player.UserId or 1)
	local order = {}
	for k = 1, #CANDIDATES do order[k] = k end
	for k = #order, 2, -1 do local j = rng:NextInteger(1, k); order[k], order[j] = order[j], order[k] end
	local chosen = {}
	for pass = 1, 2 do -- (spread them out: first try to keep them 60 studs apart)
		for _, k in ipairs(order) do
			if #chosen >= TOTAL then break end
			local c = CANDIDATES[k]
			local fine = not table.find(chosen, c)
			if fine and pass == 1 then for _, o in ipairs(chosen) do if (o.pos - c.pos).Magnitude < 60 then fine = false break end end end
			if fine then table.insert(chosen, c) end
		end
	end
	local spots, ids = {}, {}
	for _, m in ipairs(partsFolder:GetChildren()) do table.insert(ids, tostring(m:GetAttribute("PartId"))) end
	table.sort(ids)
	local json = {}
	for k, id in ipairs(ids) do
		local c = chosen[k]
		if c then
			spots[id] = c
			json[id] = { c.pos.X, c.pos.Y, c.pos.Z }
		end
	end
	playerSpots[player] = spots
	player:SetAttribute("DrillSpots", HttpService:JSONEncode(json))
	return spots
end
Players.PlayerAdded:Connect(spotsFor)
for _, p in ipairs(Players:GetPlayers()) do spotsFor(p) end
Players.PlayerRemoving:Connect(function(p) playerSpots[p] = nil end)

local DialogueRE = folder:FindFirstChild("LagannDialogue") or Instance.new("RemoteEvent")
DialogueRE.Name = "LagannDialogue"
DialogueRE.Parent = folder

local function status(player)
	for _ = 1, 30 do
		local s = bridge:Invoke(player, "status")
		if s then return s end
		task.wait(0.5) -- (the save is still loading)
	end
	return nil
end

---------------------------------------------------------------- Simon: a kid digger built from his catalog items
-- (hair, goggles on the forehead, shirt and pants), light tan skin, kid-sized, bright blue eyes,
-- a small drill raised to the sky and a digging pouch. He stands at the back of his mine, down the stairs behind the cave
-- (Workspace.Lobby.SimonCave.SimonMine). StarterPlayerScripts.LagannQuestClient plays his idle (he adjusts his goggles).
-- He's a plain grey NPC with just his "Simon The Digger" hair, the classic head and face (no clothes).
-- (His catalog look, if you want it back: HairAccessory = "70952652651268", HatAccessory = "122083731229435",
--  Shirt = 97531261456005, Pants = 109434207436576, SKIN = 234,192,152 and SIMON_PROPS = true for his drill and pouch.)
local SIMON_ITEMS = {
	HairAccessory = "127264194929479", -- "Simon The Digger" hair
}
local SKIN = Color3.fromRGB(163, 162, 165) -- grey (Medium stone grey), like Qan
local SIMON_PROPS = false -- his drill and digging pouch
local KID_SCALE = 0.85

local function weldPart(parent, body, size, cf, color, mat, shape)
	local p = Instance.new("Part")
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	if shape then p.Shape = shape end
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	local w = Instance.new("WeldConstraint"); w.Part0 = body; w.Part1 = p; w.Parent = p
	return p
end

-- his face: the classic Roblox look. The default head is the new dynamic head, which a classic face decal doesn't fit,
-- so it's hidden and a classic head (the original Roblox head mesh) with the classic "Smile" face (Roblox's Smile,
-- item 144075659, image 144080495) is welded in its place. Accessories stay on the real head.
local function paintFace(head, npc)
	for _, d in ipairs(head:GetChildren()) do if d:IsA("Decal") or d:IsA("FaceControls") then d:Destroy() end end
	head.Transparency = 1
	local ch = Instance.new("Part"); ch.Name = "ClassicHead"; ch.Size = head.Size; ch.CFrame = head.CFrame; ch.Color = SKIN
	ch.CanCollide = false; ch.CanQuery = false; ch.CanTouch = false; ch.Massless = true; ch.Anchored = false
	local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Head; sm.Scale = Vector3.one * (head.Size.Y / 1.18); sm.Parent = ch
	local f = Instance.new("Decal"); f.Name = "face"; f.Face = Enum.NormalId.Front; f.Texture = "rbxassetid://144080495"; f.Parent = ch
	ch.Parent = npc
	local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = ch; w.Parent = ch
end

-- his stance: chest out, one foot forward, drill raised, looking up (the idle animation plays on top)
local r = math.rad
local POSE = SIMON_PROPS and {
	Neck = CFrame.Angles(r(16), 0, 0),
	Waist = CFrame.Angles(r(-3), r(-8), 0),
	RightShoulder = CFrame.Angles(r(60), 0, r(10)),
	RightElbow = CFrame.Angles(r(40), 0, 0),
	LeftShoulder = CFrame.Angles(r(5), 0, r(-12)),
	LeftElbow = CFrame.Angles(r(18), 0, 0),
	RightHip = CFrame.Angles(r(14), 0, r(4)),
	RightKnee = CFrame.Angles(r(-10), 0, 0),
	LeftHip = CFrame.Angles(r(-8), 0, r(-6)),
	LeftKnee = CFrame.Angles(r(-6), 0, 0),
} or { -- (plain look: arms crossed over his chest, chin a little down, feet apart - like the reference)
	RightShoulder = CFrame.Angles(r(60), r(70), r(-40)),
	RightElbow = CFrame.Angles(r(70), 0, 0),
	LeftShoulder = CFrame.Angles(r(55), r(-80), r(40)),
	LeftElbow = CFrame.Angles(r(80), 0, 0),
	Neck = CFrame.Angles(r(-6), 0, 0),
	RightHip = CFrame.Angles(0, 0, r(5)),
	LeftHip = CFrame.Angles(0, 0, r(-5)),
}

local function buildSimon()
	local spot = cave:WaitForChild("SimonSpot")
	local d = Instance.new("HumanoidDescription")
	d.HeadColor, d.TorsoColor, d.LeftArmColor, d.RightArmColor, d.LeftLegColor, d.RightLegColor = SKIN, SKIN, SKIN, SKIN, SKIN, SKIN
	for k, v in pairs(SIMON_ITEMS) do d[k] = v end
	d.HeightScale, d.WidthScale, d.DepthScale, d.HeadScale = KID_SCALE, KID_SCALE, KID_SCALE, 1
	local ok, npc = pcall(function() return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15) end)
	if not ok or not npc then
		warn("[LagannQuest] couldn't load Simon's items (" .. tostring(npc) .. "), using a plain kid")
		d = Instance.new("HumanoidDescription")
		d.HeadColor, d.TorsoColor, d.LeftArmColor, d.RightArmColor, d.LeftLegColor, d.RightLegColor = SKIN, Color3.fromRGB(40, 70, 160), SKIN, SKIN, Color3.fromRGB(72, 58, 48), Color3.fromRGB(72, 58, 48)
		ok, npc = pcall(function() return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15) end)
		if not ok or not npc then return nil end
	end
	npc.Name = "Simon"
	local hum = npc:FindFirstChildOfClass("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local root = npc.HumanoidRootPart
	root.Anchored = true
	local hip = (hum.HipHeight or 2) + root.Size.Y / 2
	npc:PivotTo(spot.CFrame * CFrame.new(0, hip, 0))
	local head = npc.Head
	npc.Parent = cave
	-- the stance. The Humanoid rebuilds R15 joints from their rig attachments (C0 = Part0's "<joint>RigAttachment"),
	-- so the stance goes on those attachments; every client sees it.
	task.wait()
	for name, off in pairs(POSE) do
		local m = npc:FindFirstChild(name, true)
		if m and m:IsA("Motor6D") and m.Part0 then
			local att = m.Part0:FindFirstChild(name .. "RigAttachment")
			if att then att.CFrame = att.CFrame * off end
			m.C0 = (att and att.CFrame) or (m.C0 * off)
		elseif m and m:IsA("AnimationConstraint") and m.Attachment0 then -- (newer rigs use AnimationConstraints)
			m.Attachment0.CFrame = m.Attachment0.CFrame * off
		end
	end
	task.wait(); task.wait() -- (let the joints move the limbs before welding things to them)
	paintFace(head, npc)
	------ his glasses (the Goggles item) pushed up onto his forehead, so his face shows
	for _, acc in ipairs(npc:GetChildren()) do
		local h = acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hat and acc:FindFirstChild("Handle")
		if h then
			local desired = head.CFrame * CFrame.Angles(r(24), 0, 0) * CFrame.new(0, 0.36, -0.02) * head.CFrame:ToObjectSpace(h.CFrame)
			for _, j in ipairs(h:GetChildren()) do
				if j:IsA("RigidConstraint") and j.Attachment0 and j.Attachment1 then
					local a0, a1 = j.Attachment0, j.Attachment1
					if a0.Parent == h then a0.CFrame = desired:Inverse() * a1.Parent.CFrame * a1.CFrame
					else a1.CFrame = desired:Inverse() * a0.Parent.CFrame * a0.CFrame end
				elseif j:IsA("Weld") and j.Part0 and j.Part1 then
					if j.Part0 == h then j.C0 = desired:Inverse() * j.Part1.CFrame * j.C1
					else j.C1 = desired:Inverse() * j.Part0.CFrame * j.C0 end
				end
			end
		end
	end
	------ the digging pouch on his left hip, on a strap
	local lt = SIMON_PROPS and npc:FindFirstChild("LowerTorso")
	if lt then
		local l = lt.Size
		local pouch = weldPart(npc, lt, Vector3.new(0.42, 0.5, 0.36), lt.CFrame * CFrame.new(-l.X * 0.58, -l.Y * 0.1, -l.Z * 0.12), Color3.fromRGB(122, 82, 48), Enum.Material.Leather)
		weldPart(npc, lt, Vector3.new(0.46, 0.2, 0.4), pouch.CFrame * CFrame.new(0, 0.2, 0), Color3.fromRGB(92, 60, 36), Enum.Material.Leather) -- flap
		weldPart(npc, lt, Vector3.new(0.08, 0.08, 0.04), pouch.CFrame * CFrame.new(0, 0.1, -0.2), Color3.fromRGB(230, 190, 80), Enum.Material.Metal) -- button
		weldPart(npc, lt, Vector3.new(l.X * 1.08, 0.12, l.Z * 1.08), lt.CFrame * CFrame.new(0, l.Y * 0.32, 0), Color3.fromRGB(70, 46, 30), Enum.Material.Leather) -- belt
	end
	------ his small drill, raised to the sky (the Blender drill if it's in ReplicatedStorage as "LagannDrill")
	local rh = SIMON_PROPS and npc:FindFirstChild("RightHand")
	if rh then
		local drill = ReplicatedStorage:FindFirstChild("LagannDrill")
		if drill and drill:IsA("Model") then
			local d2 = drill:Clone()
			d2:ScaleTo(d2:GetScale() * (1.3 / math.max(d2:GetExtentsSize().Y, 0.01)))
			d2:PivotTo(rh.CFrame * CFrame.new(0, -rh.Size.Y * 0.2, -0.55) * CFrame.Angles(-math.pi / 2, 0, 0))
			for _, p in ipairs(d2:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.Massless = true
					local w = Instance.new("WeldConstraint"); w.Part0 = rh; w.Part1 = p; w.Parent = p
				end
			end
			d2.Parent = npc
		else
			for i = 0, 5 do
				local w = rh.Size.X * 1.1 * (1 - i / 6)
				weldPart(npc, rh, Vector3.new(0.2, w, w), rh.CFrame * CFrame.new(0, -rh.Size.Y * 0.2, -rh.Size.Z * 0.4 - i * 0.18) * CFrame.Angles(0, math.pi / 2, 0),
					i % 2 == 0 and Color3.fromRGB(160, 160, 170) or Color3.fromRGB(110, 230, 130), i % 2 == 0 and Enum.Material.Metal or Enum.Material.Neon, Enum.PartType.Cylinder)
			end
		end
		local glow = Instance.new("PointLight"); glow.Color = Color3.fromRGB(120, 255, 140); glow.Range = 6; glow.Brightness = 1.2; glow.Parent = rh
	end
	for _, p in ipairs(npc:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = p == root end end
	-- his name over his head
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(160, 44); bb.StudsOffset = Vector3.new(0, 2.6, 0); bb.MaxDistance = 60; bb.Parent = head
	local n = Instance.new("TextLabel"); n.Size = UDim2.fromScale(1, 0.62); n.BackgroundTransparency = 1; n.Text = "Simon"; n.TextScaled = true
	n.FontFace = Font.fromEnum(Enum.Font.Bangers); n.TextColor3 = Color3.fromRGB(130, 255, 150); n.Parent = bb
	local s1 = Instance.new("UIStroke"); s1.Thickness = 2; s1.Color = Color3.fromRGB(10, 40, 20); s1.Parent = n
	local sub = Instance.new("TextLabel"); sub.Size = UDim2.fromScale(1, 0.36); sub.Position = UDim2.fromScale(0, 0.64); sub.BackgroundTransparency = 1
	sub.Text = "The Digger"; sub.TextScaled = true; sub.Font = Enum.Font.SourceSansSemibold; sub.TextColor3 = Color3.fromRGB(230, 230, 230); sub.Parent = bb
	-- the talk prompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Talk"; prompt.ActionText = "Talk"; prompt.ObjectText = "Simon"; prompt.MaxActivationDistance = 10; prompt.RequiresLineOfSight = false
	prompt.Parent = root
	npc:SetAttribute("PoseReady", true)
	npc:SetAttribute("GoggleIdle", SIMON_PROPS) -- (LagannQuestClient only plays the goggle adjust when he has them)
	-- (no idle animation: on this rig an animation overwrites the whole stance. LagannQuestClient plays his idle instead:
	-- breathing, adjusting his goggles, looking up.)
	for _, j in ipairs(npc:GetDescendants()) do
		if j:IsA("AnimationConstraint") or j:IsA("Motor6D") then j.Transform = CFrame.identity end
	end
	return npc, prompt
end

local npc, talkPrompt = buildSimon()

---------------------------------------------------------------- what Simon says
local function nextHint(player)
	local have = {}
	for id in string.gmatch(player:GetAttribute("LagannParts") or "", "[^,]+") do have[id] = true end
	local spots = spotsFor(player)
	local ids = {}
	for id in pairs(spots) do table.insert(ids, id) end
	table.sort(ids)
	for _, id in ipairs(ids) do
		if not have[id] then return spots[id].where end
	end
	return nil
end

-- Talking to Simon opens his dialogue (StarterPlayerScripts.LagannQuestClient, styled like Max's): his portrait, a line,
-- and the choices [ Quest ] / [ Claim ], "Who are you?" and [ Leave ]. The client asks SimonAction what he says.
-- The questline:
--   1. LAGANN         find the 5 drill parts
--   2. GURREN LAGANN  roll 250 times and catch 25 fish (counted from when you accept)
--   3. ARC GURREN LAGANN  roll 750 times and catch 50 fish (counted from when you accept)
local SimonRF = folder:FindFirstChild("SimonAction") or Instance.new("RemoteFunction")
SimonRF.Name = "SimonAction"; SimonRF.Parent = folder

local function chanceText(name, default)
	local h = Heights.ByName[name]
	local n = h and h.Chance or default
	local str = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (str:gsub("^,", ""))
end
-- quest 1 (Lagann) can only be done while ATOMIC is your equipped height (HeightRNGServer sets the "Height" attribute)
local QUEST1_HEIGHT = "Atomic"
local function isAtomic(player) return player:GetAttribute("Height") == QUEST1_HEIGHT end
local function gurrenReady(s) return s.gStarted and s.gRolls >= s.gRollGoal and s.gFish >= s.gFishGoal end
local function arcReady(s) return s.aStarted and s.aRolls >= s.aRollGoal and s.aFish >= s.aFishGoal end

-- what the quest button says, and the line under his name, for where you are in the questline
local function menu(s, atomic)
	local step, label, greet, claim
	if not s.unlocked then
		step = "Quest 1 of 3: Lagann"
		if not atomic then label, greet = "[ Quest ]", "Only an ATOMIC height can handle my drill parts. Equip Atomic, then we'll talk!"
		elseif s.found >= TOTAL then label, claim, greet = "[ Claim ]", true, "You found them all? Let me see that drill!"
		elseif s.found > 0 then label, greet = "[ Quest ]", "Back already? How's the hunt for my drill parts going?"
		else label, greet = "[ Quest ]", "Hey! Watch your step, this whole cave is my dig. What do you need?" end
	elseif not s.gurren then
		step = "Quest 2 of 3: Gurren Lagann"
		if gurrenReady(s) then label, claim, greet = "[ Claim ]", true, "That's the look of someone who's done some serious rolling. Ready?"
		elseif s.gStarted then label, greet = "[ Quest ]", "Keep rolling and keep fishing, partner. The sky's waiting."
		else label, greet = "[ Quest ]", "Lagann suits you! But I've got one more job, if you're up for it." end
	elseif not s.arc then
		step = "Quest 3 of 3: Arc Gurren Lagann"
		if arcReady(s) then label, claim, greet = "[ Claim ]", true, "You did it all? Then it's time. Let's take this to the sky!"
		elseif s.aStarted then label, greet = "[ Quest ]", "Still rolling, still fishing? Good. Big things need big patience."
		else label, greet = "[ Quest ]", "Gurren Lagann's yours. But my drill hit something even bigger down there..." end
	else
		step = "Questline complete"
		label, greet = "[ Quest ]", "Lagann, Gurren Lagann AND Arc Gurren Lagann. You've dug deeper than anyone."
	end
	return { name = "Simon", greet = greet, quest = label, claim = claim == true, step = step,
		progress = (not s.unlocked and not atomic) and "Needs ATOMIC equipped"
			or (not s.unlocked) and ("Drill parts: " .. s.found .. "/" .. TOTAL)
			or (s.gStarted and not s.gurren) and string.format("Rolls %d/%d  |  Fish %d/%d", s.gRolls, s.gRollGoal, s.gFish, s.gFishGoal)
			or (s.gurren and s.aStarted and not s.arc) and string.format("Rolls %d/%d  |  Fish %d/%d", s.aRolls, s.aRollGoal, s.aFish, s.aFishGoal)
			or (s.arc and "ARC GURREN LAGANN UNLOCKED") or (s.gurren and "GURREN LAGANN UNLOCKED" or "LAGANN UNLOCKED") }
end

local WHO = {
	"Me? I'm Simon. I dig. That's pretty much it.",
	"My bro always said: believe in the you that believes in yourself.",
	"So I kept digging, and one day my drill hit something huge under this island.",
	"Help me out and I'll show you what it was. Just don't tell the shopkeepers.",
}

local busy = {}
SimonRF.OnServerInvoke = function(player, action)
	if busy[player] then return nil end
	-- only right next to Simon
	local root = npc and npc:FindFirstChild("HumanoidRootPart")
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and hrp) or (root.Position - hrp.Position).Magnitude > 24 then return nil end
	busy[player] = true
	local ok, res = pcall(function()
		local s = status(player)
		if not s then return nil end
		if player:GetAttribute("AtomicArrow") then bridge:Invoke(player, "atomicSeen") end
		if action == "who" then return { lines = WHO, menu = menu(s, isAtomic(player)) } end
		if action ~= "quest" then return { menu = menu(s, isAtomic(player)) } end
		local lines
		if not s.unlocked and not isAtomic(player) then
			lines = { "Whoa, hold on! My drill parts only react to an ATOMIC height.",
				"Roll Atomic (or equip it from your inventory), then come back and talk to me." }
		elseif not s.unlocked then
			if not player:GetAttribute("LagannStarted") then bridge:Invoke(player, "start") end -- (saved: the drill parts show up for you)
			if s.found >= TOTAL then
				s = bridge:Invoke(player, "unlock")
				lines = { "You found all " .. TOTAL .. " drill parts! My drill's whole again. Thanks, partner.",
					"LAGANN is in your rolls from now on (1 in " .. chanceText("Lagann", 50000) .. "). Go get it!",
					"Come back and talk to me when you're ready for the next job." }
			elseif s.found == 0 then
				lines = { "QUEST 1: LAGANN. I lost " .. TOTAL .. " parts of my drill all over this island.",
					"Find them and I'll put LAGANN in your rolls - a height built for diggers!",
					"Look for something glowing green. Try " .. (nextHint(player) or "around the island") .. ". Follow the green arrow." }
			else
				local hint = nextHint(player)
				lines = { "You've found " .. s.found .. " of " .. TOTAL .. " drill parts. Nice work!", hint and ("Still missing one " .. hint .. ".") or "Keep looking!" }
			end
		elseif not s.gurren then
			if gurrenReady(s) then
				s = bridge:Invoke(player, "unlockGurren")
				lines = { s.gRollGoal .. " rolls and " .. s.gFishGoal .. " fish. You've got the spirit of a real driller!",
					"Lagann was never meant to fight alone. Time to show you what my drill hit under the island.",
					"GURREN LAGANN is in your rolls from now on (1 in " .. chanceText("Gurren Lagann", 5000000) .. "). Drill to the sky!" }
			elseif s.gStarted then
				lines = { string.format("Rolls: %d of %d. Fish: %d of %d.", s.gRolls, s.gRollGoal, s.gFish, s.gFishGoal),
					(s.gRolls < s.gRollGoal and "Keep rolling" or "Rolling's done") .. ", and " .. (s.gFish < s.gFishGoal and "catch some more fish at Qan's." or "you've caught enough fish!") }
			else
				s = bridge:Invoke(player, "startGurren")
				lines = { "QUEST 2: GURREN LAGANN. A real driller needs guts AND patience.",
					"Roll " .. s.gRollGoal .. " times and catch " .. s.gFishGoal .. " fish. I'm counting from now!",
					"Do that, and I'll show you what's buried under this island." }
			end
		elseif not s.arc then
			if arcReady(s) then
				s = bridge:Invoke(player, "unlockArc")
				lines = { s.aRollGoal .. " rolls and " .. s.aFishGoal .. " fish. Nobody's ever stuck with it this long!",
					"What my drill hit wasn't just a mech. It's a fortress that turns into a ship.",
					"ARC GURREN LAGANN is in your rolls from now on (1 in " .. chanceText("Arc Gurren Lagann", 50000000) .. "). Press E to fly it!" }
			elseif s.aStarted then
				lines = { string.format("Rolls: %d of %d. Fish: %d of %d.", s.aRolls, s.aRollGoal, s.aFish, s.aFishGoal),
					(s.aRolls < s.aRollGoal and "Keep rolling" or "Rolling's done") .. ", and " .. (s.aFish < s.aFishGoal and "catch some more fish at Qan's." or "you've caught enough fish!") }
			else
				s = bridge:Invoke(player, "startArc")
				lines = { "QUEST 3: ARC GURREN LAGANN. This is the big one.",
					"Roll " .. s.aRollGoal .. " times and catch " .. s.aFishGoal .. " fish. I'm counting from now!",
					"Finish it, and you'll have a mech that can fly." }
			end
		else
			lines = { "You finished my whole questline. Lagann, Gurren Lagann AND Arc Gurren Lagann!", "Keep rolling - there's always something deeper to dig for." }
		end
		return { lines = lines, menu = menu(s, isAtomic(player)) }
	end)
	busy[player] = nil
	if not ok then warn("[Simon] " .. tostring(res)) return nil end
	return res
end
Players.PlayerRemoving:Connect(function(p) busy[p] = nil end)

if talkPrompt then
	talkPrompt.Triggered:Connect(function(player)
		DialogueRE:FireClient(player, "open")
	end)
end

---------------------------------------------------------------- picking up the drill parts
-- Each player's parts exist only on their screen (LagannQuestClient), so its "Pick up" prompt fires DrillPickup with
-- the part's id; the server checks you're standing at YOUR spot for that id before counting it.
local PickupRE = folder:FindFirstChild("DrillPickup") or Instance.new("RemoteEvent")
PickupRE.Name = "DrillPickup"; PickupRE.Parent = folder
local PICKUP_RANGE = 16
PickupRE.OnServerEvent:Connect(function(player, id)
	id = tostring(id)
	local spot = spotsFor(player)[id]
	if not spot then return end
	if not player:GetAttribute("LagannStarted") and (player:GetAttribute("LagannParts") or "") == "" then return end -- (talk to Simon first)
	if not isAtomic(player) then DialogueRE:FireClient(player, "needAtomic") return end -- (quest 1 is Atomic only)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp or (hrp.Position - spot.pos).Magnitude > PICKUP_RANGE then return end
	for have in string.gmatch(player:GetAttribute("LagannParts") or "", "[^,]+") do
		if have == id then return end -- (already have this one)
	end
	local s = bridge:Invoke(player, "collect", id)
	if s then DialogueRE:FireClient(player, "found", s.found, TOTAL, s.unlocked) end
end)

-- everyone's progress, shown on their own screen (which parts are left) as soon as their save has loaded
local function onPlayer(player) task.spawn(status, player) end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
