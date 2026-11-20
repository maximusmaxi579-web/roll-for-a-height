-- Basketball moves for the Giant height, using the dribbling ball from HeightAuras.
--   C = crossover: the ball slams down in front of you and switches hands.
--   V = shot: a hoop rises out of the ground in front of you, you shoot, swish, the ball bounces back to you.
-- On phones/tablets there are buttons for both. The server relays every move to all players,
-- and each client animates the ball itself, so everyone sees it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local remote = folder:WaitForChild("BallMove")

local V3, CF = Vector3.new, CFrame.new
local up = Vector3.yAxis
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)) })

local function ballOf(char)
	local aura = char and char:FindFirstChild("HeightAura")
	return aura and aura:FindFirstChild("Basketball")
end

local function animate(dur, fn)
	local t0 = os.clock()
	while true do
		local a = math.clamp((os.clock() - t0) / dur, 0, 1)
		fn(a)
		if a >= 1 then break end
		RunService.RenderStepped:Wait()
	end
end
local function easeOut(a) return 1 - (1 - a) ^ 2 end
local function smooth(a) return a * a * (3 - 2 * a) end

-- put the ball at a position relative to the character's root part (the ball keeps rolling)
local function placeBall(ball, rootPos)
	local w = ball:FindFirstChild("BounceWeld")
	if w then w.C0 = CF(rootPos) * CFrame.Angles(-os.clock() * 8, 0, 0) end
end
local function placeBallWorld(ball, root, worldPos)
	placeBall(ball, root.CFrame:PointToObjectSpace(worldPos))
end

-- a word that pops up over the player's head
local function pop(char, text, color)
	local head = char:FindFirstChild("Head")
	if not head then return end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(300, 80); bb.AlwaysOnTop = true; bb.LightInfluence = 0
	bb.StudsOffsetWorldSpace = V3(0, head.Size.Y * 2.6, 0)
	bb.Adornee = head
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextScaled = true; t.Text = text
	t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.TextColor3 = color; t.Parent = bb
	local st = Instance.new("UIStroke"); st.Thickness = 3; st.Color = Color3.fromRGB(30, 20, 15); st.Parent = t
	local scale = Instance.new("UIScale"); scale.Scale = 0.4; scale.Parent = t
	bb.Parent = head
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(0.7, function()
		TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(st, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		TweenService:Create(bb, TweenInfo.new(0.35), { StudsOffsetWorldSpace = bb.StudsOffsetWorldSpace + V3(0, head.Size.Y, 0) }):Play()
		task.delay(0.4, function() bb:Destroy() end)
	end)
end

---------------------------------------------------------------- arms
-- the shoulder joint on one side (works for R15 and R6 rigs)
local function shoulderOf(char, right)
	if right then
		local ua = char:FindFirstChild("RightUpperArm")
		local torso = char:FindFirstChild("Torso")
		return (ua and ua:FindFirstChild("RightShoulder")) or (torso and torso:FindFirstChild("Right Shoulder"))
	end
	local ua = char:FindFirstChild("LeftUpperArm")
	local torso = char:FindFirstChild("Torso")
	return (ua and ua:FindFirstChild("LeftShoulder")) or (torso and torso:FindFirstChild("Left Shoulder"))
end
-- posed arms: joint -> { fwd, out, right }. fwd swings the arm forward/up (radians, 0 = hanging down),
-- out swings it sideways away from the body (negative = across the body). Each frame, after the
-- Animator has posed the character, we overwrite that joint's Transform. Works for Motor6D and
-- AnimationConstraint joints (C0 is read-only on the latter, Transform isn't).
local posed = {}
RunService.PreSimulation:Connect(function()
	for joint, p in posed do
		if not joint.Parent then posed[joint] = nil; continue end
		local frame = (joint:IsA("Motor6D") and joint.C0) or (joint.Attachment0 and joint.Attachment0.CFrame) or CFrame.identity
		local r = frame.Rotation
		local rot = CFrame.Angles(0, 0, p[3] and p[2] or -p[2]) * CFrame.Angles(p[1], 0, 0)
		joint.Transform = r:Inverse() * rot * r
	end
end)
local owner = setmetatable({}, { __mode = "k" }) -- joint -> the move currently posing it
local function poseArm(joint, right, fwd, out)
	if fwd ~= 0 or out ~= 0 then posed[joint] = { fwd, out, right }
	else posed[joint] = nil; joint.Transform = CFrame.identity end
end
-- ease an arm from its current pose back down to hanging, unless another move takes it over
local function releaseArm(joint, right, dur)
	local token = {}
	owner[joint] = token
	local p = posed[joint]
	if not p then return end
	local f0, o0 = p[1], p[2]
	task.spawn(function()
		animate(dur, function(a)
			if owner[joint] ~= token then return end
			local k = 1 - smooth(a)
			poseArm(joint, right, f0 * k, o0 * k)
		end)
		if owner[joint] == token then poseArm(joint, right, 0, 0) end
	end)
end
local function claimArm(joint) owner[joint] = {} end

-- the shot: arm goes up over the head (0 = down, 1 = up)
local ARM_UP = math.pi * 0.88
local function setArm(joint, a) poseArm(joint, true, ARM_UP * a, 0) end

---------------------------------------------------------------- crossover
local function crossover(char)
	local ball = ballOf(char)
	if not ball or ball:GetAttribute("MoveBusy") then return end
	local w = ball:FindFirstChild("BounceWeld")
	local x, z = ball:GetAttribute("X"), ball:GetAttribute("Z")
	local floor, top = ball:GetAttribute("Floor"), ball:GetAttribute("Top")
	if not (w and x and z and floor and top) then return end
	ball:SetAttribute("MoveBusy", true)
	local start = w.C0.Position
	local low = V3(0, floor, z - math.abs(x) * 0.5) -- slammed down hard, right in front of you
	local finish = V3(-x, top, z)
	pop(char, "CROSSOVER!", Color3.fromRGB(255, 210, 70))
	-- hands: the ball hand pushes it down and across in front of you, the other hand reaches out and catches it
	local fromRight = x >= 0
	local push = shoulderOf(char, fromRight)
	local catch = shoulderOf(char, not fromRight)
	if push then claimArm(push) end
	if catch then claimArm(catch) end
	animate(0.42, function(a)
		local p
		if a < 0.45 then
			local u = a / 0.45
			p = start:Lerp(low, u * u)
			if push then poseArm(push, fromRight, 0.9 * smooth(u), -0.7 * smooth(u)) end
		else
			local u = (a - 0.45) / 0.55
			p = low:Lerp(finish, easeOut(u))
			if push then poseArm(push, fromRight, 0.9 * (1 - smooth(u)), -0.7 * (1 - smooth(u))) end
			if catch then poseArm(catch, not fromRight, 0.8 * easeOut(u), 0.35 * easeOut(u)) end
		end
		placeBall(ball, p)
	end)
	if push then poseArm(push, fromRight, 0, 0) end
	if catch then releaseArm(catch, not fromRight, 0.25) end
	ball:SetAttribute("X", -x) -- the server sets the same value for everyone
	ball:SetAttribute("MoveBusy", nil)
end

---------------------------------------------------------------- shot
-- a hoop standing at baseCF (on the floor, its front facing the shooter). u = size of one "hoop unit".
local function buildHoop(baseCF, u)
	local m = Instance.new("Model"); m.Name = "ShotHoop"
	local function part(size, cf, color, mat, shape)
		local p = Instance.new("Part")
		if shape then p.Shape = shape end
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local STEEL = Color3.fromRGB(90, 92, 100)
	part(V3(3, 0.6, 3) * u, baseCF * CF(0, 0.3 * u, 1 * u), Color3.fromRGB(70, 70, 76))
	part(V3(0.5, 10, 0.5) * u, baseCF * CF(0, 5 * u, 1 * u), STEEL, Enum.Material.Metal)
	part(V3(0.4, 0.4, 2) * u, baseCF * CF(0, 9.8 * u, 0), STEEL, Enum.Material.Metal)
	part(V3(6, 3.6, 0.25) * u, baseCF * CF(0, 10.4 * u, -1 * u), Color3.new(1, 1, 1))
	for _, d in ipairs({ { 2, 0.15, 0, 0.6 }, { 2, 0.15, 0, -0.5 }, { 0.15, 1.1, -0.95, 0.05 }, { 0.15, 1.1, 0.95, 0.05 } }) do
		part(V3(d[1], d[2], 0.1) * u, baseCF * CF(d[3] * u, (10.1 + d[4]) * u, -1.15 * u), Color3.fromRGB(220, 50, 50))
	end
	-- rim + net hang from a hinge at the backboard so they can shake
	local hinge = baseCF * CF(0, 9.4 * u, -1.15 * u)
	local rim = {}
	local function rimPart(size, cf, color, mat)
		local p = part(size, cf, color, mat)
		table.insert(rim, { part = p, rel = hinge:ToObjectSpace(cf) })
	end
	for k = 0, 11 do
		local ang = k / 12 * math.pi * 2
		rimPart(V3(0.5, 0.15, 0.15) * u, baseCF * CF(math.cos(ang) * 0.9 * u, 9.4 * u, -2.2 * u + math.sin(ang) * 0.9 * u) * CFrame.Angles(0, -ang + math.pi / 2, 0),
			Color3.fromRGB(240, 120, 30), Enum.Material.Metal)
		rimPart(V3(0.06, 1.3, 0.06) * u, baseCF * CF(math.cos(ang) * 0.75 * u, 8.75 * u, -2.2 * u + math.sin(ang) * 0.75 * u) * CFrame.Angles(math.sin(ang) * 0.25, 0, -math.cos(ang) * 0.25),
			Color3.new(1, 1, 1))
	end
	m.WorldPivot = baseCF
	return m, (baseCF * CF(0, 9.4 * u, -2.2 * u)).Position, rim, hinge
end
local function setRim(rim, hinge, angle)
	for _, r in ipairs(rim) do r.part.CFrame = hinge * CFrame.Angles(angle, 0, 0) * r.rel end
end

local function shot(char, rootCF)
	local ball = ballOf(char)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not ball or not root or ball:GetAttribute("MoveBusy") then return end
	local w = ball:FindFirstChild("BounceWeld")
	if not w then return end
	ball:SetAttribute("MoveBusy", true)
	local d = ball.Size.X

	-- size and place the hoop for this player: the rim sits at about 80% of their height
	local bcf, bsz = char:GetBoundingBox()
	local H = bsz.Y
	local floorY = bcf.Y - bsz.Y / 2
	local look = (rootCF.LookVector * V3(1, 0, 1)).Unit
	local u = H * 0.8 / 9.4
	local basePos = V3(rootCF.X, floorY, rootCF.Z) + look * (H * 0.75 + 2.2 * u)
	local baseCF = CFrame.lookAt(basePos, basePos - look)
	local hoop, rimPos, rim, hinge = buildHoop(baseCF, u)
	local fx = Instance.new("Part")
	fx.Anchored = true; fx.CanCollide = false; fx.CanQuery = false; fx.CanTouch = false; fx.Transparency = 1
	fx.Size = V3(1, 1, 1); fx.CFrame = CF(rimPos); fx.Parent = hoop
	hoop:PivotTo(baseCF - up * 12 * u) -- starts underground, then rises
	hoop.Parent = workspace
	local confetti = Instance.new("ParticleEmitter")
	confetti.Texture = SPARK; confetti.Color = RAINBOW; confetti.LightEmission = 0.6; confetti.Rate = 0
	confetti.Size = NumberSequence.new(0.5 * u, 0.15 * u); confetti.Lifetime = NumberRange.new(0.8, 1.5)
	confetti.Speed = NumberRange.new(6 * u, 14 * u); confetti.SpreadAngle = Vector2.new(180, 180)
	confetti.Acceleration = V3(0, -18 * u, 0); confetti.Drag = 2; confetti.Parent = fx

	-- a glowing trail behind the ball while it flies
	local a0 = Instance.new("Attachment"); a0.Position = V3(0, d * 0.4, 0); a0.Parent = ball
	local a1 = Instance.new("Attachment"); a1.Position = V3(0, -d * 0.4, 0); a1.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 200, 100), Color3.fromRGB(255, 100, 30))
	trail.Transparency = NumberSequence.new(0.2, 1); trail.Lifetime = 0.35; trail.LightEmission = 1; trail.FaceCamera = true
	trail.Parent = ball

	-- the arm on the ball's side goes up with it, holds through the shot, then comes back down
	local arm = shoulderOf(char, (ball:GetAttribute("X") or 1) >= 0)
	if arm then claimArm(arm) end

	-- 1. the hoop rises out of the ground while you lift the ball over your head
	local start = root.CFrame * w.C0.Position
	local release = V3(root.Position.X, floorY + H * 1.05, root.Position.Z) + look * H * 0.12
	animate(0.35, function(a)
		hoop:PivotTo(baseCF - up * 12 * u * (1 - easeOut(a)))
		placeBallWorld(ball, root, start:Lerp(release, smooth(a)))
		if arm then setArm(arm, smooth(a)) end
	end)
	if arm then
		task.delay(0.75 + 0.25, function()
			animate(0.3, function(a) setArm(arm, 1 - smooth(a)) end)
		end)
	end
	-- 2. the shot: a high arc that drops right into the rim
	local over = rimPos + up * 1.6 * u
	local apex = math.max(release.Y, over.Y) + H * 0.35
	local mid = (release.Y + over.Y) / 2
	animate(0.75, function(a)
		local p = release:Lerp(over, a)
		-- straight line from release to the rim, plus a bump that peaks at the apex halfway
		placeBallWorld(ball, root, V3(p.X, p.Y + 4 * a * (1 - a) * (apex - mid), p.Z))
	end)
	-- 3. swish: through the rim and the net
	local netBottom = rimPos - up * 2.6 * u
	pop(char, "SWISH!", Color3.fromRGB(255, 160, 50))
	confetti:Emit(70)
	task.spawn(function()
		animate(0.9, function(a) setRim(rim, hinge, -0.12 * math.sin(a * math.pi * 5) * (1 - a)) end)
		setRim(rim, hinge, 0)
	end)
	animate(0.22, function(a) placeBallWorld(ball, root, over:Lerp(netBottom, a)) end)
	-- 4. it drops to the floor and bounces back toward you
	local floorPos = V3(netBottom.X, floorY + d / 2, netBottom.Z)
	animate(0.22, function(a) placeBallWorld(ball, root, netBottom:Lerp(floorPos, a * a)) end)
	local bounceFrom = floorPos
	animate(0.55, function(a)
		local target = root.CFrame * V3(ball:GetAttribute("X") or 0, ball:GetAttribute("Top") or 0, ball:GetAttribute("Z") or 0)
		local p = bounceFrom:Lerp(target, smooth(a))
		placeBallWorld(ball, root, p + up * math.sin(a * math.pi) * H * 0.18)
	end)
	trail.Enabled = false
	ball:SetAttribute("MoveBusy", nil)
	task.delay(0.4, function() trail:Destroy(); a0:Destroy(); a1:Destroy() end)

	-- 5. the hoop sinks back into the ground
	task.wait(0.4)
	animate(0.45, function(a) hoop:PivotTo(baseCF - up * 12 * u * (a * a)) end)
	hoop:Destroy()
end

remote.OnClientEvent:Connect(function(who, move, rootCF)
	local char = who and who.Character
	if not char then return end
	if move == "crossover" then task.spawn(crossover, char)
	elseif move == "shot" and typeof(rootCF) == "CFrame" then task.spawn(shot, char, rootCF) end
end)

---------------------------------------------------------------- controls: C / V, plus buttons (shown while you're Giant)
local gui = Instance.new("ScreenGui")
gui.Name = "BallMovesUI"; gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local holder = Instance.new("Frame")
holder.AnchorPoint = Vector2.new(1, 0.5); holder.Position = UDim2.new(1, -16, 0.5, 0); holder.Size = UDim2.fromOffset(28, 60)
holder.BackgroundTransparency = 1; holder.Visible = false; holder.Parent = gui
local layout = Instance.new("UIListLayout"); layout.Padding = UDim.new(0, 4); layout.Parent = holder
local function makeButton(text, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(28, 28); b.BackgroundColor3 = Color3.fromRGB(255, 255, 255); b.BackgroundTransparency = 0.15
	b.Text = text; b.TextColor3 = color; b.TextSize = 11; b.AutoButtonColor = true
	b.FontFace = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
	local st = Instance.new("UIStroke"); st.Color = color; st.Transparency = 0.4; st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = b
	b.Parent = holder
	return b
end
local crossBtn = makeButton("[C]", Color3.fromRGB(0, 0, 0))
local shootBtn = makeButton("[V]", Color3.fromRGB(0, 0, 0))

local function canPlay()
	return player:GetAttribute("Height") == "Giant" and ballOf(player.Character) ~= nil
end
local function request(move)
	if canPlay() then remote:FireServer(move) end
end
crossBtn.Activated:Connect(function() request("crossover") end)
shootBtn.Activated:Connect(function() request("shot") end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end -- typing in chat etc.
	if input.KeyCode == Enum.KeyCode.C then request("crossover")
	elseif input.KeyCode == Enum.KeyCode.V then request("shot") end
end)

-- only show the buttons while you're Giant and have the ball (hidden during cutscenes)
task.spawn(function()
	local rollUI = player.PlayerGui:WaitForChild("HeightRollUI", 30)
	while true do
		local cut = rollUI and rollUI:FindFirstChild("Cutscene")
		holder.Visible = canPlay() and (not rollUI or rollUI.Enabled) and not (cut and cut.Visible)
		task.wait(0.3)
	end
end)
