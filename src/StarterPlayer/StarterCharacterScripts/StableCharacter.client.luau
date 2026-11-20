-- Keeps every character steady, whatever its height:
--  * no tripping over / ragdolling (big characters used to tip and roll over on bumps)
--  * jumping without pressing a direction goes straight up (no drifting off to the side)
local RunService = game:GetService("RunService")
local char = script.Parent
local hum = char:WaitForChild("Humanoid")
local root = char:WaitForChild("HumanoidRootPart")

hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

local AIR = { [Enum.HumanoidStateType.Jumping] = true, [Enum.HumanoidStateType.Freefall] = true }
local conn = RunService.Heartbeat:Connect(function()
	if root.Anchored or not AIR[hum:GetState()] then return end
	if hum.MoveDirection.Magnitude < 0.05 then
		local v = root.AssemblyLinearVelocity
		if math.abs(v.X) > 0.01 or math.abs(v.Z) > 0.01 then
			root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
		end
	end
end)
hum.Died:Connect(function() conn:Disconnect() end)
char.AncestryChanged:Connect(function(_, parent) if not parent then conn:Disconnect() end end)
