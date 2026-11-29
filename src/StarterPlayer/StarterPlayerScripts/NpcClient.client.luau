-- On your screen:
--  * Finn (Lobby.UpgradesShop.Finn) waves at you when you come close (his arm is moved here; he's an anchored statue).
--  * Talk prompts in the lobby (Finn, Qan, Simon, Max...) reach you at any height: a giant's body is far above the
--    prompt, so each prompt's range grows with your height (its normal range is kept in the BaseReach attribute).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local lobby = workspace:WaitForChild("Lobby")

---------------------------------------------------------------- prompts reach you at any height
local function myHeight()
	local char = player.Character
	if not char then return 5 end
	local ok, _, size = pcall(function() return char:GetBoundingBox() end)
	return ok and size and size.Y or 5
end
local function fit(p, h)
	if not p:IsA("ProximityPrompt") then return end
	local base = p:GetAttribute("BaseReach")
	if not base then base = p.MaxActivationDistance; p:SetAttribute("BaseReach", base) end
	p.MaxActivationDistance = base + math.max(0, h - 6) * 0.8
end
task.spawn(function()
	while true do
		local h = myHeight()
		for _, d in ipairs(lobby:GetDescendants()) do fit(d, h) end
		local mars = workspace:FindFirstChild("Moon") -- (Mars)
		if mars then for _, d in ipairs(mars:GetDescendants()) do fit(d, h) end end
		task.wait(1)
	end
end)

---------------------------------------------------------------- Finn's wave
local WAVE_RANGE = 16 -- studs (plus your height for big players)
local COOLDOWN = 8
local function finnParts()
	local shop = lobby:FindFirstChild("UpgradesShop")
	local finn = shop and shop:FindFirstChild("Finn")
	if not finn then return nil end
	local t = {
		finn = finn, torso = finn:FindFirstChild("UpperTorso"), upper = finn:FindFirstChild("RightUpperArm"),
		lower = finn:FindFirstChild("RightLowerArm"), hand = finn:FindFirstChild("RightHand"),
	}
	if not (t.torso and t.upper and t.lower and t.hand) then return nil end -- (not streamed in yet)
	local sa = t.torso:FindFirstChild("RightShoulderRigAttachment")
	local ea = t.upper:FindFirstChild("RightElbowRigAttachment")
	if not (sa and ea) then return nil end
	t.sa, t.ea = sa, ea
	return t
end
local rest -- the arm's resting CFrames
local lastWave = -100
local function wave(F)
	lastWave = os.clock()
	rest = rest or { upper = F.upper.CFrame, lower = F.lower.CFrame, hand = F.hand.CFrame }
	local Ps = F.torso.CFrame * F.sa.CFrame -- shoulder pivot
	local lowerRel = rest.upper:Inverse() * rest.lower
	local handRel = rest.lower:Inverse() * rest.hand
	local elbowRel = rest.upper:Inverse() * (rest.upper * F.ea.CFrame)
	local t0 = os.clock()
	local DUR = 2.2
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t >= DUR or not F.upper.Parent then
			conn:Disconnect()
			if F.upper.Parent then F.upper.CFrame, F.lower.CFrame, F.hand.CFrame = rest.upper, rest.lower, rest.hand end
			return
		end
		-- raise (0.35 s), wave (side to side), lower (0.35 s)
		local up = math.clamp(t / 0.35, 0, 1) * math.clamp((DUR - t) / 0.35, 0, 1)
		up = up * up * (3 - 2 * up)
		local raise = CFrame.Angles(0, 0, math.rad(150) * up)
		local swing = CFrame.Angles(0, 0, math.sin(t * 9) * 0.45 * up)
		local upper = Ps * raise * Ps:Inverse() * rest.upper
		local Pe = upper * elbowRel
		local lower = Pe * swing * Pe:Inverse() * (upper * lowerRel)
		F.upper.CFrame, F.lower.CFrame, F.hand.CFrame = upper, lower, lower * handRel
	end)
end
task.spawn(function()
	while true do
		task.wait(0.3)
		pcall(function()
			local F = finnParts()
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if F and root and os.clock() - lastWave > COOLDOWN then
				local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(F.torso.Position.X, 0, F.torso.Position.Z)).Magnitude
				if d <= WAVE_RANGE + math.max(0, myHeight() - 6) then wave(F) end
			elseif not F then
				rest = nil -- (Finn streamed out: measure again next time)
			end
		end)
	end
end)
