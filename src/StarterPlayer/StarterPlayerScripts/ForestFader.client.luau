-- Trees are walk-through, so a big character standing in the forest had its legs buried inside the
-- pines (it looked like the legs were underground). On every client, trees around any character that is
-- taller than a normal player fade to see-through, so legs and feet always show. Normal-sized players
-- walking among the trees are left alone.
local Players = game:GetService("Players")

local MIN_HEIGHT = 12   -- characters taller than this (studs) clear the trees around them
local FADE = 0.92       -- how see-through faded trees are (several overlap, so it has to be high)
local INTERVAL = 0.2

local faded = {} -- tree model -> true

local function forest()
	local lobby = workspace:FindFirstChild("Lobby")
	local island = lobby and lobby:FindFirstChild("FloatingIsland")
	return island and island:FindFirstChild("Forest")
end

local function setFade(model, on)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then p.LocalTransparencyModifier = on and FADE or 0 end
	end
end

local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Include

while true do
	local f = forest()
	local want = {}
	if f then
		params.FilterDescendantsInstances = { f }
		for _, plr in ipairs(Players:GetPlayers()) do
			local char = plr.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health > 0 then
				-- height from the hip height + root, so auras and accessories don't count
				local height = (hum.HipHeight + root.Size.Y) * 1.6
				if height > MIN_HEIGHT then
					local feet = root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y / 2, 0)
					local reach = math.max(8, height * 0.35)
					local box = CFrame.new(feet + Vector3.new(0, height * 0.4, 0))
					local function grab(cf, size)
						for _, part in ipairs(workspace:GetPartBoundsInBox(cf, size, params)) do
							local tree = part.Parent
							if tree and tree:IsA("Model") and tree ~= f then want[tree] = true end
						end
					end
					grab(box, Vector3.new(reach * 2, height * 0.8, reach * 2))
					-- your own character: also clear the trees between the camera and your legs
					if plr == Players.LocalPlayer then
						local camPos = workspace.CurrentCamera.CFrame.Position
						local legs = feet + Vector3.new(0, height * 0.25, 0)
						local span = legs - camPos
						if span.Magnitude > 1 then
							local w = math.max(6, height * 0.3)
							grab(CFrame.lookAt(camPos + span / 2, legs), Vector3.new(w, w, span.Magnitude))
						end
					end
				end
			end
		end
	end
	for tree in pairs(want) do
		if not faded[tree] then setFade(tree, true); faded[tree] = true end
	end
	for tree in pairs(faded) do
		if not want[tree] then
			if tree.Parent then setFade(tree, false) end
			faded[tree] = nil
		end
	end
	task.wait(INTERVAL)
end
