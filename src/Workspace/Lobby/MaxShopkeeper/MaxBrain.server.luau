-- Max the shopkeeper: looks at the nearest player, waves and says hi when someone walks up,
-- and gently breathes / glances around when nobody is near.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local max = script.Parent
local torso = max:WaitForChild("Torso")
local head = max:WaitForChild("Head")
local rightArm = max:WaitForChild("Right Arm")
local K = torso.Size.Y / 2 -- rig scale (torso is 2 studs tall at scale 1)

local root = max:GetPivot() * CFrame.new(0, -3 * K, 0) -- feet, facing out of the shop
local base = {}
for _, p in ipairs(max:GetDescendants()) do
	if p:IsA("BasePart") then base[p] = root:ToObjectSpace(p.CFrame) end
end
local HEAD_PARTS = { Head = true, CapCrown = true, CapBand = true, CapBrim = true, CapLogo = true }
local NECK = Vector3.new(0, 4 * K, 0)
local SHOULDER = Vector3.new(1.5 * K, 3.8 * K, 0) -- just inside the top of the right arm

-- speech bubble
local bubble = Instance.new("BillboardGui")
bubble.Name = "Speech"; bubble.Size = UDim2.fromOffset(240, 60); bubble.StudsOffset = Vector3.new(0, 3.9 * K, 0)
bubble.MaxDistance = 60; bubble.Enabled = false; bubble.Adornee = head; bubble.Parent = head
local frame = Instance.new("Frame"); frame.Size = UDim2.fromScale(1, 1); frame.BackgroundColor3 = Color3.new(1, 1, 1); frame.Parent = bubble
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 14)
local stroke = Instance.new("UIStroke"); stroke.Thickness = 3; stroke.Color = Color3.fromRGB(30, 30, 30); stroke.Parent = frame
local text = Instance.new("TextLabel"); text.Size = UDim2.new(1, -16, 1, -10); text.Position = UDim2.fromOffset(8, 5)
text.BackgroundTransparency = 1; text.TextScaled = true; text.Font = Enum.Font.FredokaOne; text.TextColor3 = Color3.fromRGB(30, 30, 30); text.Parent = frame

local LINES = {
	"Welcome to Max's Workshop!",
	"Got spare heights? I'll craft you some gear!",
	"Ooh, nice height! Need some luck?",
	"The Jackpot Gauntlet is my favourite. 777!",
	"Hi! Press E at the counter to shop.",
}

local GREET_RANGE, LOOK_RANGE = 22, 40
local greeted = {} -- [player] = true while they stay close
local waveUntil, bubbleUntil = 0, 0

local function nearestPlayer()
	local best, bestD
	for _, pl in ipairs(Players:GetPlayers()) do
		local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
		if r then
			local d = (r.Position - root.Position).Magnitude
			if d < LOOK_RANGE and (not bestD or d < bestD) then best, bestD = r, d end
			-- greet each player once each time they walk up
			if d < GREET_RANGE and not greeted[pl] then
				greeted[pl] = true
				waveUntil = os.clock() + 2.4
				bubbleUntil = os.clock() + 4
				text.Text = LINES[math.random(1, #LINES)]
			elseif d > GREET_RANGE + 8 then
				greeted[pl] = nil
			end
		end
	end
	return best
end
Players.PlayerRemoving:Connect(function(pl) greeted[pl] = nil end)

local yaw = 0
local t = 0
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	t += dt
	acc += dt
	if acc < 1 / 30 then return end -- 30 updates a second is plenty
	acc = 0
	local now = os.clock()
	local target = nearestPlayer()
	-- head yaw: towards the nearest player, otherwise a slow look-around
	local want
	if target then
		local rel = root:PointToObjectSpace(target.Position)
		want = math.clamp(math.atan2(-rel.X, -rel.Z), -0.9, 0.9)
	else
		want = math.sin(t * 0.5) * 0.6
	end
	yaw += (want - yaw) * 0.15
	local breathe = math.sin(t * 2) * 0.04 * K
	local headCF = CFrame.new(NECK) * CFrame.Angles(0, yaw, 0) * CFrame.new(-NECK)
	-- right arm: wave (raised, swinging side to side) or hang still
	local armCF = CFrame.new()
	if now < waveUntil then
		local swing = math.sin(t * 12) * 0.35
		armCF = CFrame.new(SHOULDER) * CFrame.Angles(0, 0, 2.7 + swing) * CFrame.new(-SHOULDER)
	end
	bubble.Enabled = false -- (speech bubble removed; he still waves and looks at you)
	for p, rel in pairs(base) do
		if p.Parent then
			local cf = rel
			if HEAD_PARTS[p.Name] then cf = headCF * cf
			elseif p == rightArm then cf = armCF * cf end
			if p ~= torso and not string.find(p.Name, "Leg") then cf = CFrame.new(0, breathe, 0) * cf end
			p.CFrame = root * cf
		end
	end
end)
