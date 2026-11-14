-- Rocket trips between Roll for an Height and the Moon.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cutscene = ReplicatedStorage:WaitForChild("MoonTravel"):WaitForChild("Cutscene")
local lobbyRocket = workspace:WaitForChild("Lobby"):WaitForChild("Rocket")
local moon = workspace:WaitForChild("Moon")
local moonRocket = moon:WaitForChild("ReturnRocket")
local moonArrival = moon:WaitForChild("Arrival")

local FLIGHT_TIME = 5.5
local busy = {}

local function lobbyArrivalCFrame()
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	local p = spawn and spawn.Position or Vector3.new(0, 101, 15)
	return CFrame.new(p + Vector3.new(0, 4, 0))
end

local function travel(player, rocket, destCF, toMoon)
	if busy[player] then return end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then return end
	busy[player] = true
	hum.Sit = false
	hrp.Anchored = true
	char:PivotTo(rocket.PrimaryPart.CFrame) -- tuck the player inside the rocket
	Cutscene:FireClient(player, rocket, toMoon)
	task.wait(FLIGHT_TIME)
	pcall(function() player:RequestStreamAroundAsync(destCF.Position, 15) end)
	if char.Parent and hrp.Parent then
		char:PivotTo(destCF)
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.Anchored = false
	end
	player:SetAttribute("OnMoon", toMoon)
	task.wait(1)
	busy[player] = nil
end

lobbyRocket:WaitForChild("PromptPart"):WaitForChild("LaunchPrompt").Triggered:Connect(function(player)
	travel(player, lobbyRocket, moonArrival.CFrame + Vector3.new(0, 4, 0), true)
end)
moonRocket:WaitForChild("PromptPart"):WaitForChild("ReturnPrompt").Triggered:Connect(function(player)
	travel(player, moonRocket, lobbyArrivalCFrame(), false)
end)

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("OnMoon", false)
	player.CharacterAdded:Connect(function()
		-- respawning always puts you back in the lobby
		player:SetAttribute("OnMoon", false)
	end)
end)
Players.PlayerRemoving:Connect(function(player) busy[player] = nil end)
