-- Fishing with Qan (Workspace.Lobby.Qan, at the island edge by the waterfall).
-- Talk to him (E) -> he talks to you (and gives you his quest); you can also fish from ANY edge of the island:
-- within a few steps of a drop (ReplicatedStorage.HeightRNG.FishingEdge) a Fish button shows up.
-- Fish: you get a fishing rod in your hand and cast; after a random wait a fish bites ("!") and you have
-- REACT seconds to press Reel. Too early or too late and it gets away. A catch is a random item from
-- ReplicatedStorage.HeightRNG.Items (by weight) and goes into Inventory > Items (via HeightRNGServer.GiveItem).
-- The timing is checked here, so the client can't fake a catch.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Items = require(folder:WaitForChild("Items"))
local FishCast, FishReel, FishStop, OpenFishing = folder:WaitForChild("FishCast"), folder:WaitForChild("FishReel"), folder:WaitForChild("FishStop"), folder:WaitForChild("OpenFishing")
local giveItem = script.Parent:WaitForChild("HeightRNGServer"):WaitForChild("GiveItem")
local fishCaught = script.Parent:WaitForChild("HeightRNGServer"):WaitForChild("FishCaught")
local FishingEdge = require(folder:WaitForChild("FishingEdge"))
local Rods = require(folder:WaitForChild("Rods"))
local models = ReplicatedStorage:WaitForChild("FishingModels")

local qan = workspace:WaitForChild("Lobby"):WaitForChild("Qan")
local prompt = qan:WaitForChild("Torso"):WaitForChild("TalkPrompt")

local NEAR = 15              -- how close to Qan you must be to fish (studs, plus half your size; was 30)
local WAIT_MIN, WAIT_MAX = 2.5, 6 -- seconds until a bite
local REACT = 1.6            -- seconds you have to press Reel after the bite
local LAG = 0.5              -- extra allowance for network lag
local rng = Random.new()
local fishing = {}           -- [player] = { bite = os.clock() of the bite }

-- you can fish next to Qan, or within a few steps of any edge of the island
local function near(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return false end
	local ok, ext = pcall(function() return char:GetExtentsSize() end)
	local half = ok and math.max(ext.X, ext.Z) / 2 or 2
	local d = Vector3.new(hrp.Position.X - qan.Torso.Position.X, 0, hrp.Position.Z - qan.Torso.Position.Z).Magnitude
	if d <= NEAR + half then return true end
	local feet = hrp.Position - Vector3.new(0, hrp.Size.Y / 2 + hum.HipHeight, 0)
	-- (a little extra allowance over the client's check, for movement between the two)
	return FishingEdge.find(feet, 1, { char }) ~= nil -- (2 steps from your feet at any height, +1 stud of slack for lag)
end

-- the rod as a Tool held in the right hand: the voxel model of the rod you have equipped (Rods.List "Model", in
-- ReplicatedStorage.FishingModels, pivot at the butt, rod along +Y, a "Tip" attachment for the line), with an invisible
-- Handle on the grip. (Falls back to the old FishingRod model.)
local function makeRod(scale, rodInfo)
	local tool = Instance.new("Tool")
	tool.Name = "Fishing Rod"; tool.CanBeDropped = false; tool.RequiresHandle = true; tool.ManualActivationOnly = true
	local voxel = rodInfo and rodInfo.Model and models:FindFirstChild(rodInfo.Model)
	local rod = (voxel or models.FishingRod):Clone()
	-- the same size in your hand whatever your height (tall characters get a big rod)
	if scale and math.abs(scale - 1) > 0.01 then rod:ScaleTo(rod:GetScale() * scale) end
	local handle = Instance.new("Part")
	handle.Name = "Handle"; handle.Size = Vector3.one * 0.3 * (scale or 1); handle.Transparency = 1
	handle.CanCollide = false; handle.CanQuery = false; handle.CanTouch = false; handle.Massless = true
	handle.CFrame = rod:GetPivot() * CFrame.new(0, (voxel and 0.75 or 0.55) * (scale or 1), 0) -- on the grip, rod along the handle's +Y
	handle.Parent = tool
	for _, p in ipairs(rod:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
			local w = Instance.new("WeldConstraint"); w.Part0 = handle; w.Part1 = p; w.Parent = p
		end
	end
	rod.Parent = tool
	-- a coloured band near the grip shows which rod it is
	if rodInfo and not rodInfo.Starter and not voxel then -- (the voxel rods each look different already)
		local band = Instance.new("Part")
		band.Name = "RodBand"; band.Shape = Enum.PartType.Cylinder; band.Material = Enum.Material.Neon; band.Color = rodInfo.Color
		band.Size = Vector3.new(0.35 * (scale or 1), 0.2 * (scale or 1), 0.2 * (scale or 1))
		band.CFrame = handle.CFrame * CFrame.new(0, 0.35 * (scale or 1), 0) * CFrame.Angles(0, 0, math.pi / 2)
		band.CanCollide = false; band.CanQuery = false; band.CanTouch = false; band.Massless = true
		local w = Instance.new("WeldConstraint"); w.Part0 = handle; w.Part1 = band; w.Parent = band
		band.Parent = tool
		tool.Name = "Fishing Rod"
	end
	-- the hand holds the grip; the rod points forward and up
	tool.Grip = CFrame.Angles(math.rad(55), 0, 0)
	return tool
end

-- both hands on the rod, held in front of the body (made here on the server, so everyone sees it):
--  * the right hand is moved in front of the chest by an IKControl, turned so the rod still points forward and up
--  * the left hand holds the bottom of the rod, just below the right hand (a second IKControl)
local ROD_ANGLE = 35 -- degrees above level
local function bothHands(char, tool, scale)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local handle = tool:FindFirstChild("Handle")
	if not hum or not hrp or not handle then return end
	for _, n in ipairs({ "LeftHandOnRod", "RightHandOnRod" }) do local o = hum:FindFirstChild(n); if o then o:Destroy() end end
	local old = hrp:FindFirstChild("RodHoldPoint"); if old then old:Destroy() end
	local r15 = char:FindFirstChild("RightHand") ~= nil
	local rightHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local leftHand = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
	local rightGrip = rightHand and rightHand:FindFirstChild("RightGripAttachment")
	local leftGrip = leftHand and leftHand:FindFirstChild("LeftGripAttachment")
	if not rightGrip or not leftGrip then return end
	-- where the right hand goes: in front of the chest, turned so the rod (the handle's +Y) points forward and up
	local e = math.rad(ROD_ANGLE)
	local dir = Vector3.new(0, math.sin(e), -math.cos(e))
	local handleRot = CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, dir)
	local hold = Instance.new("Attachment")
	hold.Name = "RodHoldPoint"
	hold.CFrame = CFrame.new(0.6 * scale, 0.4 * scale, -1.5 * scale) * handleRot * tool.Grip.Rotation -- (hand = handle * Grip)
	hold.Parent = hrp
	local ikR = Instance.new("IKControl")
	ikR.Name = "RightHandOnRod"; ikR.Type = Enum.IKControlType.Transform
	ikR.ChainRoot = r15 and char:FindFirstChild("RightUpperArm") or rightHand
	ikR.EndEffector = rightGrip; ikR.Target = hold; ikR.Weight = 1; ikR.SmoothTime = 0.08
	ikR.Parent = hum
	-- the left hand: on the bottom of the rod, below the right hand
	local target = Instance.new("Attachment")
	target.Name = "LeftHandTarget"
	target.Position = Vector3.new(0, -0.55 * scale, 0)
	target.Parent = handle
	local ikL = Instance.new("IKControl")
	ikL.Name = "LeftHandOnRod"; ikL.Type = Enum.IKControlType.Position
	ikL.ChainRoot = r15 and char:FindFirstChild("LeftUpperArm") or leftHand
	ikL.EndEffector = leftGrip; ikL.Target = target; ikL.Weight = 1; ikL.SmoothTime = 0.08
	ikL.Parent = hum
end

local function giveRod(player)
	local char = player.Character
	if not char then return end
	if char:FindFirstChild("Fishing Rod") then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then hum:UnequipTools() end
	local scale = 1
	pcall(function() scale = char:GetScale() end)
	local tool = makeRod(scale, Rods.Get(player:GetAttribute("Rod")))
	tool.Parent = char
	task.defer(bothHands, char, tool, scale)
end

local function takeRod(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	for _, n in ipairs({ "LeftHandOnRod", "RightHandOnRod" }) do
		local ik = hum and hum:FindFirstChild(n)
		if ik then ik:Destroy() end
	end
	local hold = char and char:FindFirstChild("HumanoidRootPart") and char.HumanoidRootPart:FindFirstChild("RodHoldPoint")
	if hold then hold:Destroy() end
	local t = char and char:FindFirstChild("Fishing Rod")
	if t then t:Destroy() end
	local bp = player:FindFirstChild("Backpack")
	local t2 = bp and bp:FindFirstChild("Fishing Rod")
	if t2 then t2:Destroy() end
end

prompt.Triggered:Connect(function(player)
	OpenFishing:FireClient(player, "talk") -- talking to Qan (the client shows his dialogue)
end)

FishCast.OnServerInvoke = function(player)
	if not near(player) then return false, "Get closer to the edge to fish." end
	local rollingUntil = player:GetAttribute("RollingUntil")
	if rollingUntil and workspace:GetServerTimeNow() < rollingUntil then return false, "Wait for your roll to finish!" end
	giveRod(player)
	local r = Rods.Get(player:GetAttribute("Rod"))
	local wait = rng:NextNumber(WAIT_MIN, WAIT_MAX) * r.Wait
	local react = REACT + r.React
	fishing[player] = { bite = os.clock() + wait, react = react, luck = r.Luck }
	return true, wait, react
end

FishReel.OnServerInvoke = function(player)
	local f = fishing[player]
	fishing[player] = nil
	if not f then return false, "Cast your line first." end
	local now = os.clock()
	if now < f.bite - 0.15 then return false, "Too early! It got away..." end
	if now > f.bite + (f.react or REACT) + LAG then return false, "Too slow! It got away..." end
	if not near(player) then return false, "You walked away from the edge." end
	local it = Items.Catch(rng, f.luck)
	giveItem:Invoke(player, it.Name)
	fishCaught:Invoke(player, it.Name) -- Qan's quest (some only count certain fish)
	return true, it.Name
end

FishStop.OnServerEvent:Connect(function(player)
	fishing[player] = nil
	takeRod(player)
end)

Players.PlayerRemoving:Connect(function(player) fishing[player] = nil end)
