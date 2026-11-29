-- Simon's Hole: the cave sits inside the mountain mesh (which can't be cut: its mesh isn't watertight), so the way in
-- is a door. Outside: a stone door frame in the mountain face with the "SIMON'S HOLE" sign and an Enter prompt.
-- Inside: a wooden door across the cave mouth with a Leave prompt. (Workspace.Lobby.SimonCave.Entrance)
-- ATOMIC ONLY: the door only lets you in with Atomic equipped (the player's "Height" attribute), and anyone in the cave
-- or the mine without Atomic equipped (they switched height inside) is put back outside.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local cave = workspace:WaitForChild("Lobby"):WaitForChild("SimonCave")
local ent = cave:WaitForChild("Entrance")
local Notify = ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("Notify")

local REQUIRED = "Atomic"
-- the cave + mine, in the cave's own frame (local X across, Y up, -Z into the mountain), measured from the inner door
local inside = ent:GetAttribute("InsideCF")
local frame = CFrame.lookAt(inside.Position, inside.Position + inside.LookVector)
-- (cave room, the stairs going down, the mine hall; tight, so people on the mountain above don't count)
local BOXES = {
	{ Vector3.new(-12, -3, -6), Vector3.new(12, 11, 32) },   -- the cave
	{ Vector3.new(-7, -36, 25), Vector3.new(7, 10, 82) },    -- the stairs
	{ Vector3.new(-18, -36, 74), Vector3.new(18, -8, 145) }, -- the mine hall, where Simon is
}

local function allowed(player) return player:GetAttribute("Height") == REQUIRED end

local function move(player, feetCF)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) or hum.Health <= 0 then return end
	if hum.Sit then hum.Sit = false end
	char:PivotTo(feetCF * CFrame.new(0, hum.HipHeight + root.Size.Y / 2, 0))
end

local function isInside(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	local p = frame:PointToObjectSpace(root.Position)
	p = Vector3.new(p.X, p.Y, -p.Z) -- (distance into the mountain as +)
	for _, b in ipairs(BOXES) do
		local lo, hi = b[1], b[2]
		if p.X > lo.X and p.X < hi.X and p.Y > lo.Y and p.Y < hi.Y and p.Z > lo.Z and p.Z < hi.Z then return true end
	end
	return false
end

ent:WaitForChild("DoorDark"):WaitForChild("Enter").Triggered:Connect(function(player)
	if not allowed(player) then
		Notify:FireClient(player, "Simon's Hole is for ATOMIC only. Equip Atomic to go in!")
		return
	end
	move(player, ent:GetAttribute("InsideCF"))
end)
ent:WaitForChild("InnerDoor"):WaitForChild("Leave").Triggered:Connect(function(player)
	move(player, ent:GetAttribute("OutsideCF"))
end)

-- switched away from Atomic while inside? back out you go
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in ipairs(Players:GetPlayers()) do
			if not allowed(player) and isInside(player) then
				move(player, ent:GetAttribute("OutsideCF"))
				Notify:FireClient(player, "You need ATOMIC equipped to stay in Simon's Hole.")
			end
		end
	end
end)
