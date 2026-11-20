-- Basketball moves for the Giant height (the dribbling ball made by HeightAuras):
--   C = crossover, V = shot (a hoop pops up in front of you and you score).
-- The client asks, this script checks the move is allowed, then tells every player to play it so everyone sees it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local remote = folder:FindFirstChild("BallMove") or Instance.new("RemoteEvent")
remote.Name = "BallMove"
remote.Parent = folder

local COOLDOWN = { crossover = 0.6, shot = 3.4 }
local CROSSOVER_TIME = 0.42 -- matches the client animation
local last = {}

local function ballOf(player)
	local char = player.Character
	local aura = char and char:FindFirstChild("HeightAura")
	return aura and aura:FindFirstChild("Basketball")
end

remote.OnServerEvent:Connect(function(player, move)
	if move ~= "crossover" and move ~= "shot" then return end
	if player:GetAttribute("Height") ~= "Giant" then return end
	local ball = ballOf(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not ball or not root then return end
	local now = os.clock()
	last[player] = last[player] or {}
	if now - (last[player][move] or 0) < COOLDOWN[move] then return end
	last[player][move] = now

	if move == "crossover" then
		remote:FireAllClients(player, "crossover")
		-- the ball ends up in the other hand (players who join later see it there too)
		task.delay(CROSSOVER_TIME, function()
			if ball.Parent then ball:SetAttribute("X", -(ball:GetAttribute("X") or 0)) end
		end)
	else
		remote:FireAllClients(player, "shot", root.CFrame)
	end
end)

Players.PlayerRemoving:Connect(function(player) last[player] = nil end)
