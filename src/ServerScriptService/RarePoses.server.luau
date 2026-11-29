-- Special idle poses for the rarest heights: stand still for a moment and your character strikes its pose (a looping
-- animation); move, jump, sit or fish and it fades straight back to normal.
-- The animations were made with Studio's animation generator (the clips are in ServerStorage.RBX_ASSISTANT_ANIMGEN).
-- They're played here on the server, so everyone sees them. Add a height = animation id to POSES for more.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local POSES = {
	-- Hercules = "rbxassetid://126107509863825", -- (removed: Hercules stands normally)
	-- Skyscraper = "rbxassetid://125577511330799", -- (removed: Skyscraper stands normally)
}
-- Zeus: only when an uploaded animation is set in ZeusConfig.Pose (otherwise ZeusClient poses him on every screen)
do
	local ok, Z = pcall(function() return require(game:GetService("ReplicatedStorage"):WaitForChild("HeightRNG"):WaitForChild("ZeusConfig")) end)
	if ok and Z.Pose and Z.Pose.Enabled and Z.Pose.AnimationId then POSES.Zeus = Z.Pose.AnimationId end
end
local STILL_DELAY = 0.8 -- seconds of standing still before the pose starts
local FADE_IN, FADE_OUT = 0.5, 0.25

local posed = {} -- [character] = { track, still = seconds, playing }

local function clearPose(char)
	local st = posed[char]
	if not st then return end
	if st.track then st.track:Stop(FADE_OUT); st.track:Destroy() end
	posed[char] = nil
end

local function setupPose(char, heightName)
	clearPose(char)
	local id = POSES[heightName]
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and (hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 5))
	if not id or not animator then return end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
	if not ok or not track then warn("[RarePoses] couldn't load the " .. heightName .. " pose: " .. tostring(track)); return end
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action
	posed[char] = { track = track, still = 0, playing = false }
end

local function watch(player)
	local function refresh()
		local char = player.Character
		if not char then return end
		local name = player:GetAttribute("Height")
		if POSES[name] then
			if not (posed[char] and posed[char].height == name) then
				setupPose(char, name)
				if posed[char] then posed[char].height = name end
			end
		else
			clearPose(char)
		end
	end
	player:GetAttributeChangedSignal("Height"):Connect(refresh)
	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("Humanoid", 10)
		refresh()
	end)
	player.CharacterRemoving:Connect(clearPose)
	if player.Character then task.spawn(refresh) end
end
for _, p in ipairs(Players:GetPlayers()) do watch(p) end
Players.PlayerAdded:Connect(watch)

-- a few times a second: standing still for a moment -> start the pose; moving, jumping, sitting or fishing -> stop it
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.1 then return end
	local step = acc
	acc = 0
	for char, st in pairs(posed) do
		if not char.Parent then posed[char] = nil; continue end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum then continue end
		local v = hrp.AssemblyLinearVelocity
		local scale = 1
		pcall(function() scale = char:GetScale() end)
		local moving = Vector3.new(v.X, 0, v.Z).Magnitude > 1.5 * math.max(scale, 1) ^ 0.5
			or hum.FloorMaterial == Enum.Material.Air
			or hum.Sit
			or char:FindFirstChild("Fishing Rod") ~= nil -- (both hands are on the rod)
		st.still = moving and 0 or st.still + step
		local want = st.still >= STILL_DELAY
		if want and not st.playing then
			st.playing = true
			st.track:Play(FADE_IN)
		elseif not want and st.playing then
			st.playing = false
			st.track:Stop(FADE_OUT)
		end
	end
end)
