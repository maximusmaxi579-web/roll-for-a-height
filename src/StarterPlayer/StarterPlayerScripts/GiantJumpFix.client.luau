-- Big heights have very long legs (HipHeight 20+ studs). Roblox's humanoid looks for the floor that far below the
-- body, so on the way down from a jump it "lands" while still way up in the air and yanks the character to the
-- ground at 100+ studs/sec. That looks like a jerk / teleport.
-- Fix: while a big character is clearly airborne, stop it from switching to Landed/Running until its feet are
-- actually about to touch the floor. Only affects your own character (the client controls its own physics).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local GROUND_STATES = { Enum.HumanoidStateType.Landed, Enum.HumanoidStateType.Running }
local BIG_HIP = 4 -- only characters with legs longer than this (about Huge and up) need the fix

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false

local blocked = false
local function setBlocked(hum, b)
	if b == blocked then return end
	blocked = b
	for _, s in ipairs(GROUND_STATES) do hum:SetStateEnabled(s, not b) end
end

player.CharacterAdded:Connect(function() blocked = false end)

RunService.Heartbeat:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then return end
	if hum.HipHeight < BIG_HIP then setBlocked(hum, false) return end

	local st = hum:GetState()
	if st ~= Enum.HumanoidStateType.Freefall and st ~= Enum.HumanoidStateType.Jumping then
		setBlocked(hum, false)
		return
	end

	-- how far are the feet from the floor?
	local legs = hum.HipHeight + root.Size.Y / 2
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -(legs * 3 + 50), 0), params)
	local gap = hit and (root.Position.Y - hit.Position.Y - legs) or math.huge
	-- let the landing happen a little early when falling fast, so we never sink into the floor
	local vy = root.AssemblyLinearVelocity.Y
	local margin = math.max(0.75, -vy * dt * 1.25) -- about one frame of falling
	setBlocked(hum, gap > margin)
end)
