-- Builds the display figures for the main menu's 3D backgrounds: one figure per showcase scene in
-- ReplicatedStorage.MainMenuConfig, wearing that height's real aura (ServerScriptService.HeightAuras).
-- They're built far away, then stored in ReplicatedStorage.MainMenuShowcase; each player's menu copies them into
-- the world on their own screen only, and removes them when they press Play (nobody else ever sees them).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("MainMenuConfig"))
local Heights = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("Heights"))
local Auras = require(script.Parent:WaitForChild("HeightAuras"))

local out = Instance.new("Folder")
out.Name = "MainMenuShowcaseBuilding" -- renamed to MainMenuShowcase when every figure is ready
out.Parent = ReplicatedStorage

local desc = Instance.new("HumanoidDescription") -- a plain blocky figure (like the reference)
for _, k in ipairs({ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }) do
	desc[k] = Color3.fromRGB(205, 205, 210)
end
for i, scene in ipairs(Config.Scenes) do
	if scene.Height then
		local h = Heights.ByName[scene.Height]
		if not h then warn("[MainMenu] scene " .. i .. ": no height called " .. tostring(scene.Height)); continue end
		local ok, fig = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15) end)
		if not ok or not fig then warn("[MainMenu] couldn't make figure " .. i .. ": " .. tostring(fig)); continue end
		fig.Name = "Scene" .. i
		local head = fig:FindFirstChild("Head") -- (no face)
		if head then
			for _, d in ipairs(head:GetChildren()) do if d:IsA("Decal") or d:IsA("FaceControls") then d:Destroy() end end
			if head:IsA("MeshPart") then pcall(function() head.TextureID = "" end) end -- (this head has its face in its texture)
		end
		local hum = fig:FindFirstChildOfClass("Humanoid")
		if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; hum.PlatformStand = true end
		for _, d in ipairs(fig:GetDescendants()) do
			if d:IsA("BasePart") then d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end
		end
		fig.HumanoidRootPart.Anchored = true
		fig:PivotTo(CFrame.new(-7000 - i * 400, 2000, 7000)) -- out of the way while the aura is built
		-- scale it before it goes into the world: then every arm, leg and the head lands at its scaled joint straight away
		-- (scaled in the world, this far from any player, they'd stay squashed against the body)
		if scene.Size and scene.Size ~= 1 then fig:ScaleTo(scene.Size) end
		for _, p in ipairs(fig:GetChildren()) do if p:IsA("BasePart") then p.Anchored = true end end -- (hold the pose)
		fig.Parent = workspace
		Auras.Apply(fig, h, {})
		task.wait(1) -- (the aura is built a couple of frames after Apply)
		-- the classic Roblox head (the default one is a smooth, rounded head that makes the faceless figure look like a blob),
		-- to scale with the body: the same size and spot as the figure's own head
		local oldHead = fig:FindFirstChild("Head")
		if oldHead and oldHead:IsA("MeshPart") then
			-- (otherwise the Humanoid rescales any new part called "Head" to the figure's scale a second time)
			local humanoid = fig:FindFirstChildOfClass("Humanoid")
			if humanoid then humanoid.AutomaticScalingEnabled = false end
			local u = oldHead.Size.Y / 1.25 -- (the classic head mesh at scale 1.25 is 1.25 x a 2x1x1 head part's height)
			local head = Instance.new("Part")
			head.Name = "Head"; head.Size = Vector3.new(2, 1, 1) * u; head.Color = oldHead.Color
			head.CFrame = oldHead.CFrame
			head.Material = Enum.Material.SmoothPlastic; head.TopSurface = Enum.SurfaceType.Smooth; head.BottomSurface = Enum.SurfaceType.Smooth
			head.CanCollide = false; head.CanQuery = false; head.CanTouch = false; head.Anchored = true
			local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Head; mesh.Scale = Vector3.new(1.25, 1.25, 1.25); mesh.Parent = head
			for _, c in ipairs(oldHead:GetChildren()) do
				if c:IsA("Attachment") or c:IsA("Model") or c:IsA("BasePart") then c.Parent = head end
			end
			oldHead:Destroy()
			head.Parent = fig
		end
		fig:SetAttribute("Height", h.Name)
		fig.Parent = out
	end
end
out.Name = "MainMenuShowcase"
