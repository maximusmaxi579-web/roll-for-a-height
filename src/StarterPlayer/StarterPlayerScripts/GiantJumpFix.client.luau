-- Smooth jumps for big characters.
-- The standard jump/fall animations slide the body's root joint (LowerTorso "Root") a little sideways,
-- forwards and down. Animations scale with the character, so on a giant that slide becomes a huge lurch
-- (about 12 studs to the side on a Skyscraper), which looked like jumping sideways. Here the root's slide is
-- cancelled every frame for characters at 2x scale and up, while all the turning of the arms, legs and head
-- (the smooth part of the animation) is kept. Runs for every character you can see, not just your own.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MIN_SCALE = 2
local tracked = {} -- character -> root joint (AnimationConstraint or Motor6D)

local function rootJointOf(char)
	local lt = char:FindFirstChild("LowerTorso")
	local j = lt and lt:FindFirstChild("Root")
	if not j then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		j = hrp and hrp:FindFirstChild("RootJoint") -- R6
	end
	return j
end

local function refresh(char)
	local ok, s = pcall(function() return char:GetScale() end)
	if ok and s >= MIN_SCALE then
		tracked[char] = rootJointOf(char)
	else
		tracked[char] = nil
	end
end

local function watch(char)
	refresh(char)
	-- the height (scale) changes without a respawn, so re-check whenever the body is resized
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then hum:GetPropertyChangedSignal("HipHeight"):Connect(function() refresh(char) end) end
	char.AncestryChanged:Connect(function(_, parent) if not parent then tracked[char] = nil end end)
end

local function onPlayer(plr)
	if plr.Character then task.spawn(watch, plr.Character) end
	plr.CharacterAdded:Connect(watch)
end
for _, plr in ipairs(Players:GetPlayers()) do onPlayer(plr) end
Players.PlayerAdded:Connect(onPlayer)

RunService.PreSimulation:Connect(function()
	for char, joint in pairs(tracked) do
		if joint and joint.Parent then
			local tr = joint.Transform
			if tr.Position.Magnitude > 0.001 then joint.Transform = tr.Rotation end
		elseif char.Parent then
			tracked[char] = rootJointOf(char)
		end
	end
end)
