--[[ VORTEX aura (server part). The Vortex height's aura, and reusable for anything else:
     local Vortex = require(game.ServerScriptService.VortexAura)
     Vortex.Equip(character)      -- adds the aura (returns its Model); calling it again is safe
     Vortex.Unequip(character)    -- removes it
  The server only decides who wears it: it adds an invisible "VortexCore" at the chest (welded, so it follows
  walking, running and jumping) with a soft blue light, and tags the model "VortexAura". Every client
  (StarterPlayerScripts.VortexClient) draws and animates the pillars, chains, lanterns and whirlpool locally, so
  nothing moving is replicated. Nothing here touches the outfit, the Humanoid or movement: the part is unanchored,
  massless, non-collidable, non-touchable and ignored by raycasts. Removing the model (Unequip, a new height,
  death, respawn, leaving) removes the whole aura on every client.
  Settings: ReplicatedStorage.HeightRNG.VortexConfig. ]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("VortexConfig"))

local TAG, NAME = "VortexAura", "VortexAura"
local Vortex = {}

function Vortex.Equip(character, parent)
	local root = character:FindFirstChild("HumanoidRootPart")
	local hum = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head")
	if not (root and hum and head) then return nil end
	Vortex.Unequip(character)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or root
	-- the feet: the bottom of the lowest body part (HipHeight under-reads on very big characters)
	local floorY = math.huge
	for _, bp in ipairs(character:GetChildren()) do
		if bp:IsA("BasePart") and bp ~= root then floorY = math.min(floorY, root.CFrame:PointToObjectSpace(bp.Position).Y - bp.Size.Y / 2) end
	end
	if floorY == math.huge then floorY = -(root.Size.Y / 2 + hum.HipHeight) end
	local bodyH = (root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2) - floorY

	local m = Instance.new("Model"); m.Name = NAME
	-- always sent to every client, so far-away players still see the towers even when the character streams out
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local core = Instance.new("Part")
	core.Name = "VortexCore"; core.Size = Vector3.one * math.max(0.05, bodyH * 0.05); core.Transparency = 1
	core.CFrame = root.CFrame * CFrame.new(0, floorY + bodyH * 0.6, 0)
	core.Anchored = false; core.CanCollide = false; core.CanQuery = false; core.CanTouch = false; core.Massless = true; core.CastShadow = false
	core.CollisionGroup = root.CollisionGroup
	core.Parent = m
	local w = Instance.new("WeldConstraint"); w.Part0 = torso; w.Part1 = core; w.Parent = core
	local light = Instance.new("PointLight")
	light.Color = CFG.Colors.Light; light.Brightness = 0.6; light.Range = math.min(bodyH * 0.8, 50); light.Shadows = false
	light.Parent = core

	m:SetAttribute("AuraH", bodyH)
	m:SetAttribute("CoreHeight", 0.6) -- where the core sits (0 = feet, 1 = top of the head)
	m.Parent = parent or character
	CollectionService:AddTag(m, TAG)
	return m
end

function Vortex.Unequip(character)
	local found = {}
	for _, d in ipairs(character:GetDescendants()) do
		if d.Name == NAME and CollectionService:HasTag(d, TAG) then table.insert(found, d) end
	end
	for _, d in ipairs(found) do d:Destroy() end
end

return Vortex
