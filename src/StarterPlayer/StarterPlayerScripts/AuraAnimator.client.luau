-- Animates height-aura accessories made by ServerScriptService.HeightAuras.
-- Runs on each client so the motion is smooth for everyone (only the weld offsets change locally).
--   AuraBounce : dribbling basketball (Giant)
--   AuraOrbit  : clouds circling your head (Skyscraper)
--   AuraBlink  : blinking antenna light (Skyscraper)
--   AuraSpin   : the 3D aura models (Giant and up) spinning and gently floating around the body
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

RunService.RenderStepped:Connect(function()
	local t = os.clock()

	for _, ball in ipairs(CollectionService:GetTagged("AuraBounce")) do
		local w = ball:FindFirstChild("BounceWeld")
		local floor, top = ball:GetAttribute("Floor"), ball:GetAttribute("Top")
		if w and floor and top and not ball:GetAttribute("MoveBusy") then -- BasketballMoves takes over during a crossover/shot
			local period = ball:GetAttribute("Period") or 0.55
			-- |cos| = smooth turn at the hand, sharp bounce off the floor
			local y = floor + (top - floor) * math.abs(math.cos(math.pi * t / period))
			w.C0 = CFrame.new(ball:GetAttribute("X"), y, ball:GetAttribute("Z")) * CFrame.Angles(-t * 4, 0, 0)
		end
	end

	for _, cloud in ipairs(CollectionService:GetTagged("AuraOrbit")) do
		local w = cloud:FindFirstChild("OrbitWeld")
		local r = cloud:GetAttribute("Radius")
		if w and r then
			local a = (cloud:GetAttribute("Phase") or 0) + t * (cloud:GetAttribute("Speed") or 0.6)
			local bob = math.sin(t * 1.3 + a) * r * 0.05
			w.C0 = CFrame.Angles(0, a, 0) * CFrame.new(r, (cloud:GetAttribute("Y") or 0) + bob, 0)
		end
	end

	for _, part in ipairs(CollectionService:GetTagged("AuraSpin")) do
		local w = part:FindFirstChild("AuraWeld")
		local center, rel = part:GetAttribute("AuraCenter"), part:GetAttribute("AuraRel")
		if w and center and rel then
			local bob = math.sin(t * 1.6) * (part:GetAttribute("AuraBob") or 0)
			w.C0 = center * CFrame.new(0, bob, 0) * CFrame.Angles(0, t * (part:GetAttribute("AuraSpin") or 0), 0) * rel
		end
	end

	local on = (t % 1.2) < 0.6
	for _, light in ipairs(CollectionService:GetTagged("AuraBlink")) do
		light.Transparency = on and 0 or 0.7
		local pl = light:FindFirstChildOfClass("PointLight")
		if pl then pl.Enabled = on end
	end
end)
