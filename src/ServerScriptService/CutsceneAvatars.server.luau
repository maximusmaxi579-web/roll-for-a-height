--[[ CutsceneAvatars - the real Roblox avatars for the Gurren Lagann cutscene (GurrenReveal).

  Kamina's role = the GAME OWNER's avatar (game.CreatorId; for a group-owned game, the group's owner).
  Simon's role  = the avatar of the PLAYER watching the cutscene.

  The client asks ReplicatedStorage.HeightRNG.GetCutsceneAvatars:InvokeServer(); the server builds each avatar once
  (Players:CreateHumanoidModelFromDescription, which only works on the server), sizes it to the cutscene's characters
  (owner = Darkestman's height, player = Simon's), anchors it, turns every hat/hair Accessory into a "rider" part
  (Ride + RideCF, the format LagannPilot.Pose understands) and keeps it in ReplicatedStorage.CutsceneAvatars.
  Returns { owner = Model, player = Model } (either can be nil if the avatar couldn't load; the cutscene then uses
  the built-in Darkestman / Simon models). Nothing touches anyone's real character. ]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GroupService = game:GetService("GroupService")

local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local store = ReplicatedStorage:FindFirstChild("CutsceneAvatars") or Instance.new("Folder")
store.Name = "CutsceneAvatars"; store.Parent = ReplicatedStorage
local rf = folder:FindFirstChild("GetCutsceneAvatars") or Instance.new("RemoteFunction")
rf.Name = "GetCutsceneAvatars"; rf.Parent = folder

-- body height: bottom of the feet to the top of the head (hats and hair don't count)
local function bodyHeight(model)
	local head, lf, rf2 = model:FindFirstChild("Head"), model:FindFirstChild("LeftFoot"), model:FindFirstChild("RightFoot")
	if not (head and lf and rf2) then local _, s = model:GetBoundingBox(); return s.Y end
	local top = head.Position.Y + head.Size.Y / 2
	local bottom = math.min(lf.Position.Y - lf.Size.Y / 2, rf2.Position.Y - rf2.Size.Y / 2)
	return top - bottom
end
local TARGET = {}
local function target(name)
	if TARGET[name] then return TARGET[name] end
	local m = ReplicatedStorage:FindFirstChild(name)
	TARGET[name] = m and bodyHeight(m) or 5
	return TARGET[name]
end

local function ownerId()
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, info = pcall(function() return GroupService:GetGroupInfoAsync(game.CreatorId) end)
		return ok and info and info.Owner and info.Owner.Id or nil
	end
	return game.CreatorId
end

local building = {}
local function build(userId, key, matchModel)
	local existing = store:FindFirstChild(key)
	if existing then return existing end
	if building[key] then
		local t0 = os.clock()
		while building[key] and os.clock() - t0 < 15 do task.wait(0.1) end
		return store:FindFirstChild(key)
	end
	building[key] = true
	local model
	pcall(function()
		local desc = Players:GetHumanoidDescriptionFromUserId(userId)
		model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if model then
		model.Name = key
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
		end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
		model:PivotTo(CFrame.new(0, 600, 0))
		-- the cutscene is framed for its own characters' sizes
		local k = target(matchModel) / bodyHeight(model)
		model:ScaleTo(model:GetScale() * k)
		-- hats, hair, faces-accessories: riders on the body part they're attached to (so they follow the poses)
		for _, acc in ipairs(model:GetChildren()) do
			if acc:IsA("Accessory") then
				local h = acc:FindFirstChild("Handle")
				local bodyPart
				if h then
					for _, j in ipairs(h:GetChildren()) do
						if j:IsA("Weld") then bodyPart = (j.Part0 == h) and j.Part1 or j.Part0
						elseif j:IsA("RigidConstraint") and j.Attachment0 and j.Attachment1 then
							bodyPart = (j.Attachment0.Parent == h) and j.Attachment1.Parent or j.Attachment0.Parent
						end
					end
				end
				-- where it sits: the handle's attachment lined up with the body part's attachment of the same name
				-- (this is how Roblox wears accessories; the welds may not have been solved yet)
				local handleCF
				if h then
					for _, att in ipairs(h:GetChildren()) do
						if att:IsA("Attachment") then
							local bodyAtt = model:FindFirstChild(att.Name, true)
							if bodyAtt and bodyAtt:IsA("Attachment") and bodyAtt.Parent ~= h and bodyAtt.Parent:IsA("BasePart") then
								bodyPart = bodyAtt.Parent
								handleCF = bodyAtt.WorldCFrame * att.CFrame:Inverse()
								break
							end
						end
					end
				end
				if h and bodyPart and bodyPart:IsDescendantOf(model) then
					handleCF = handleCF or h.CFrame
					h.CFrame = handleCF
					h:SetAttribute("Ride", bodyPart.Name)
					h:SetAttribute("RideCF", bodyPart.CFrame:ToObjectSpace(handleCF))
					for _, j in ipairs(h:GetChildren()) do if j:IsA("JointInstance") or j:IsA("Constraint") then j:Destroy() end end
				else
					acc:Destroy()
				end
			end
		end
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false end
		end
		model.Parent = store
	end
	building[key] = nil
	return model
end

rf.OnServerInvoke = function(player)
	local id = ownerId()
	local owner = id and build(id, "Owner_" .. id, "DarkestmanModel")
	local mine = build(player.UserId, "Player_" .. player.UserId, "LagannPilot")
	return { owner = owner, player = mine }
end
Players.PlayerRemoving:Connect(function(p)
	local m = store:FindFirstChild("Player_" .. p.UserId)
	if m and p.UserId ~= ownerId() then m:Destroy() end
end)
