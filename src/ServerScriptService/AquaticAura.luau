--[[ "Aquatic" aura (server part). Lanky's aura, and reusable for anything else:
     local Aquatic = require(game.ServerScriptService.AquaticAura)
     Aquatic.Equip(character)      -- adds the aura (returns its Model)
     Aquatic.Unequip(character)    -- removes it
  The server only adds an invisible "AquaticCore" at the chest (welded, so it follows walking, running and jumping)
  with a soft blue light, and tags the model "AquaticAura"; every client (StarterPlayerScripts.AquaticClient) draws
  the vortex, pool, ripples, starburst and water stream round it. Nothing here touches the outfit, the Humanoid or
  movement: the part is unanchored, massless and non-collidable. Removing the model (Unequip, a new height, death,
  respawn, leaving) removes the whole aura on every client.
  Settings: ReplicatedStorage.HeightRNG.AquaticConfig. ]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("AquaticConfig"))

local TAG, NAME = "AquaticAura", "AquaticAura"
local Aquatic = {}

function Aquatic.Equip(character, parent)
	local root = character:FindFirstChild("HumanoidRootPart")
	local hum = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head")
	if not (root and hum and head) then return nil end
	Aquatic.Unequip(character)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or root
	-- the feet: the bottom of the lowest body part (HipHeight under-reads on very big characters)
	local floorY = math.huge
	for _, bp in ipairs(character:GetChildren()) do
		if bp:IsA("BasePart") and bp ~= root then floorY = math.min(floorY, root.CFrame:PointToObjectSpace(bp.Position).Y - bp.Size.Y / 2) end
	end
	if floorY == math.huge then floorY = -(root.Size.Y / 2 + hum.HipHeight) end
	local bodyH = (root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2) - floorY

	local m = Instance.new("Model"); m.Name = NAME
	local core = Instance.new("Part")
	core.Name = "AquaticCore"; core.Size = Vector3.one * math.max(0.05, bodyH * 0.05); core.Transparency = 1
	core.CFrame = root.CFrame * CFrame.new(0, floorY + bodyH * CFG.ChestHeight, 0)
	core.Anchored = false; core.CanCollide = false; core.CanQuery = false; core.CanTouch = false; core.Massless = true; core.CastShadow = false
	core.CollisionGroup = root.CollisionGroup
	core.Parent = m
	local w = Instance.new("WeldConstraint"); w.Part0 = torso; w.Part1 = core; w.Parent = core
	local light = Instance.new("PointLight")
	light.Color = CFG.Colors.Light; light.Brightness = 0.6; light.Range = math.min(bodyH * 0.8, 40); light.Shadows = false
	light.Parent = core

	m:SetAttribute("AuraH", bodyH)
	m.Parent = parent or character
	CollectionService:AddTag(m, TAG)
	return m
end

function Aquatic.Unequip(character)
	local found = {}
	for _, d in ipairs(character:GetDescendants()) do
		if d.Name == NAME and CollectionService:HasTag(d, TAG) then table.insert(found, d) end
	end
	for _, d in ipairs(found) do d:Destroy() end
end

return Aquatic
