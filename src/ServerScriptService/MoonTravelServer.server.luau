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

-- you have to be at least 30 ft tall to fly to Mars (the old Moon area, turned into Mars) (the trip back is always allowed)
local Heights = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("Heights"))
local REQUIRED_INCHES = 30 * 12
local TripDenied = ReplicatedStorage.MoonTravel:FindFirstChild("TripDenied") or Instance.new("RemoteEvent")
TripDenied.Name = "TripDenied"
TripDenied.Parent = ReplicatedStorage.MoonTravel
local function tallEnough(player)
	local h = Heights.ByName[player:GetAttribute("Height") or "Average"] or Heights.List[1]
	return math.floor(69 * h.Scale + 0.5) >= REQUIRED_INCHES, h
end

-- where you land: a point on the ground (your feet go here, whatever your size)
local function lobbyArrivalGround()
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	if not spawn then return Vector3.new(0, 100.5, 15) end
	return spawn.Position + Vector3.new(0, spawn.Size.Y / 2, 0)
end
local function moonArrivalGround()
	return moonArrival.Position + Vector3.new(0, moonArrival.Size.Y / 2, 0)
end

local function travel(player, rocket, groundPos, toMoon)
	if busy[player] then return end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then return end
	if toMoon then
		local ok, h = tallEnough(player)
		if not ok then
			TripDenied:FireClient(player, "You need to be 30 ft or taller to fly to Mars! (You are " .. Heights.Format(h.Scale) .. ")")
			return
		end
	end
	busy[player] = true
	hum.Sit = false
	-- how far the root sits above your feet (big heights are much taller)
	local rootAboveFeet = hum.HipHeight + hrp.Size.Y / 2
	local height = char:GetExtentsSize().Y
	hrp.Anchored = true
	-- wait out of sight under the launch pad (a giant tucked "inside" the rocket would stick out of it)
	char:PivotTo(rocket.PrimaryPart.CFrame - Vector3.new(0, height + 40, 0))
	Cutscene:FireClient(player, rocket, toMoon)
	task.wait(FLIGHT_TIME)
	pcall(function() player:RequestStreamAroundAsync(groundPos, 15) end)
	if char.Parent and hrp.Parent then
		-- feet on the surface, so nobody is dropped into the ground and falls through it
		char:PivotTo(char:GetPivot().Rotation + Vector3.new(groundPos.X, groundPos.Y + rootAboveFeet + 0.5, groundPos.Z) + (char:GetPivot().Position - hrp.Position))
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.Anchored = false
	end
	player:SetAttribute("OnMoon", toMoon)
	task.wait(1)
	busy[player] = nil
end

lobbyRocket:WaitForChild("PromptPart"):WaitForChild("LaunchPrompt").Triggered:Connect(function(player)
	travel(player, lobbyRocket, moonArrivalGround(), true)
end)
moonRocket:WaitForChild("PromptPart"):WaitForChild("ReturnPrompt").Triggered:Connect(function(player)
	travel(player, moonRocket, lobbyArrivalGround(), false)
end)

-- very tall players get an on-screen button instead of the prompt (RocketPromptClient); same trip, distance checked here
local RequestTrip = ReplicatedStorage.MoonTravel:FindFirstChild("RequestTrip") or Instance.new("RemoteEvent")
RequestTrip.Name = "RequestTrip"
RequestTrip.Parent = ReplicatedStorage.MoonTravel
RequestTrip.OnServerEvent:Connect(function(player, toMoon)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or type(toMoon) ~= "boolean" then return end
	if (player:GetAttribute("OnMoon") == true) == toMoon then return end
	local rocket = toMoon and lobbyRocket or moonRocket
	-- you must be right next to the rocket (same rule as the button: pad + a few studs, allowing for your width)
	local ext = char:GetExtentsSize()
	local axis = rocket:GetPivot().Position
	local flat = Vector3.new(hrp.Position.X - axis.X, 0, hrp.Position.Z - axis.Z).Magnitude
	if flat > 34 + math.max(ext.X, ext.Z) / 2 then return end
	if toMoon then
		travel(player, lobbyRocket, moonArrivalGround(), true)
	else
		travel(player, moonRocket, lobbyArrivalGround(), false)
	end
end)

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("OnMoon", false)
	player.CharacterAdded:Connect(function()
		-- respawning always puts you back in the lobby
		player:SetAttribute("OnMoon", false)
	end)
end)
Players.PlayerRemoving:Connect(function(player) busy[player] = nil end)
