--[[ Zeus aura (server part). The Zeus height's aura, and reusable for anything else:
     local Zeus = require(game.ServerScriptService.ZeusAura)
     Zeus.Equip(character)      -- adds the aura (returns its Model)
     Zeus.Unequip(character)    -- removes it
  The server only adds an invisible "ZeusCore" at the chest (welded, so it follows walking, running and jumping)
  with a warm gold light, and tags the model "ZeusAura"; every client (StarterPlayerScripts.ZeusClient) draws the
  lightning, the glow and sparks at the feet, the golden ring and the surges round it. Nothing here touches the
  outfit, the Humanoid or movement: the part is unanchored, massless and non-collidable. Removing the model
  (Unequip, a new height, death, respawn, leaving) removes the whole aura on every client.
  Settings: ReplicatedStorage.HeightRNG.ZeusConfig. ]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("ZeusConfig"))

local TAG, NAME = "ZeusAura", "ZeusAura"
local Zeus = {}

function Zeus.Equip(character, parent)
	local root = character:FindFirstChild("HumanoidRootPart")
	local hum = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head")
	if not (root and hum and head) then return nil end
	Zeus.Unequip(character)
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
	core.Name = "ZeusCore"; core.Size = Vector3.one * math.max(0.05, bodyH * 0.05); core.Transparency = 1
	core.CFrame = root.CFrame * CFrame.new(0, floorY + bodyH * CFG.ChestHeight, 0)
	core.Anchored = false; core.CanCollide = false; core.CanQuery = false; core.CanTouch = false; core.Massless = true; core.CastShadow = false
	core.CollisionGroup = root.CollisionGroup
	core.Parent = m
	local w = Instance.new("WeldConstraint"); w.Part0 = torso; w.Part1 = core; w.Parent = core
	-- a modest light: bright enough to warm the ground, not enough to wash the avatar out
	local light = Instance.new("PointLight")
	light.Name = "ZeusLight"; light.Color = CFG.Colors.Light; light.Brightness = 0.8 * CFG.GlowStrength
	light.Range = math.min(bodyH * 0.9, 50); light.Shadows = false
	light.Parent = core

	m:SetAttribute("AuraH", bodyH)
	m.Parent = parent or character
	CollectionService:AddTag(m, TAG)
	return m
end

function Zeus.Unequip(character)
	local found = {}
	for _, d in ipairs(character:GetDescendants()) do
		if d.Name == NAME and CollectionService:HasTag(d, TAG) then table.insert(found, d) end
	end
	for _, d in ipairs(found) do d:Destroy() end
end

return Zeus
