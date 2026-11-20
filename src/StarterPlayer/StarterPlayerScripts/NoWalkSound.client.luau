-- Removes the walking (footstep) sound. Roblox's built-in RbxCharacterSounds script puts a looped "Running"
-- sound in every character's HumanoidRootPart on each player's screen; this keeps that sound silent for every
-- character (yours and everyone else's). Jump/land/fall sounds are left as they are.
local Players = game:GetService("Players")

local function silence(sound)
	if sound:IsA("Sound") and sound.Name == "Running" then
		sound.Volume = 0
		sound:GetPropertyChangedSignal("Volume"):Connect(function()
			if sound.Volume ~= 0 then sound.Volume = 0 end
		end)
	end
end

local function onCharacter(char)
	for _, d in ipairs(char:GetDescendants()) do silence(d) end
	char.DescendantAdded:Connect(silence)
end

local function onPlayer(p)
	if p.Character then onCharacter(p.Character) end
	p.CharacterAdded:Connect(onCharacter)
end

for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerAdded:Connect(onPlayer)
