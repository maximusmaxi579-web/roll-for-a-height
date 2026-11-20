--[[ ARCANE : DARK aura (server part). Behemoth's aura, and reusable for anything else:
     local ArcaneDark = require(game.ServerScriptService.ArcaneDarkAura)
     ArcaneDark.Equip(character)      -- adds the aura (returns its Model)
     ArcaneDark.Unequip(character)    -- removes it
  The server only adds what every player should see through replication: an invisible "ArcaneCore" at the chest
  (welded, so it follows walking, running and jumping) with a soft violet light, and an invisible "ArcaneGround"
  disc at the feet with the purple mist and rising sparks. The model is tagged "ArcaneDarkAura"; every client
  (StarterPlayerScripts.ArcaneDarkClient) draws the seal, crystals, ribbons, pulse and title around it.
  Nothing here touches the outfit, the Humanoid or movement: every part is unanchored, massless and non-collidable.
  Removing the model (Unequip, a new height, death, respawn, leaving) removes the whole aura on every client.
  Settings: ReplicatedStorage.HeightRNG.ArcaneDarkConfig. ]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("ArcaneDarkConfig"))

local TAG = "ArcaneDarkAura"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local ArcaneDark = {}

local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

local function part(m, name, size, cf)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.CFrame = cf; p.Transparency = 1
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
	p.Parent = m
	return p
end

local function weld(a, b)
	local w = Instance.new("WeldConstraint"); w.Part0 = a; w.Part1 = b; w.Parent = b
end

-- character: a character model; parent: where to put the aura (default the character itself)
function ArcaneDark.Equip(character, parent)
	local root = character:FindFirstChild("HumanoidRootPart")
	local hum = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head")
	if not (root and hum and head) then return nil end
	ArcaneDark.Unequip(character)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or root
	-- the feet: the bottom of the lowest body part (HipHeight under-reads on very big characters)
	local floorY = math.huge
	for _, bp in ipairs(character:GetChildren()) do
		if bp:IsA("BasePart") and bp ~= root then floorY = math.min(floorY, root.CFrame:PointToObjectSpace(bp.Position).Y - bp.Size.Y / 2) end
	end
	if floorY == math.huge then floorY = -(root.Size.Y / 2 + hum.HipHeight) end
	local bodyH = (root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2) - floorY
	local col, G = CFG.Colors, CFG.Ground
	local dens = CFG.ParticleDensity

	local m = Instance.new("Model"); m.Name = "ArcaneDarkAura"

	local core = part(m, "ArcaneCore", Vector3.one * math.max(0.05, bodyH * 0.05), root.CFrame * CFrame.new(0, floorY + bodyH * CFG.ChestHeight, 0))
	weld(torso, core)
	local light = Instance.new("PointLight")
	light.Color = col.Light; light.Brightness = 0.7; light.Range = math.min(bodyH * 0.9, 40); light.Shadows = false
	light.Parent = core

	if G.Enabled then
		local D = bodyH * 0.8
		local ground = part(m, "ArcaneGround", Vector3.new(D, 0.05, D), root.CFrame * CFrame.new(0, floorY + 0.05, 0))
		weld(root, ground)
		-- low purple mist curling round the feet
		local mist = Instance.new("ParticleEmitter")
		mist.Name = "Mist"; mist.Texture = SMOKE
		mist.Color = ColorSequence.new(col.Mist, col.Void)
		mist.LightEmission = 0.45; mist.LightInfluence = 0
		mist.Size = NumberSequence.new({ kp(0, bodyH * 0.05), kp(1, bodyH * 0.16) })
		mist.Transparency = NumberSequence.new({ kp(0, 1), kp(0.3, 0.55), kp(0.75, 0.75), kp(1, 1) })
		mist.Rate = G.MistRate * dens
		mist.Lifetime = NumberRange.new(2, 3)
		mist.Speed = NumberRange.new(bodyH * 0.02, bodyH * 0.05)
		mist.Acceleration = Vector3.new(0, bodyH * 0.012, 0)
		mist.Drag = 0.6
		mist.Rotation = NumberRange.new(0, 360); mist.RotSpeed = NumberRange.new(-45, 45)
		mist.SpreadAngle = Vector2.new(60, 60)
		mist.Shape = Enum.ParticleEmitterShape.Disc; mist.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		mist.EmissionDirection = Enum.NormalId.Top
		mist.Parent = ground
		-- a few sparks drifting upward
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "Sparks"; sparks.Texture = SPARK
		sparks.Color = ColorSequence.new(col.Glint, col.Violet)
		sparks.LightEmission = 1; sparks.LightInfluence = 0
		sparks.Size = NumberSequence.new({ kp(0, 0), kp(0.2, bodyH * 0.014), kp(1, 0) })
		sparks.Transparency = NumberSequence.new({ kp(0, 0.1), kp(0.8, 0.3), kp(1, 1) })
		sparks.Rate = G.SparkRate * dens
		sparks.Lifetime = NumberRange.new(1.5, 2.5)
		sparks.Speed = NumberRange.new(bodyH * 0.05, bodyH * 0.12)
		sparks.Acceleration = Vector3.new(0, bodyH * 0.04, 0)
		sparks.Drag = 0.6
		sparks.SpreadAngle = Vector2.new(25, 25)
		sparks.Shape = Enum.ParticleEmitterShape.Disc; sparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		sparks.EmissionDirection = Enum.NormalId.Top
		sparks.Parent = ground
	end

	m:SetAttribute("ArcaneH", bodyH)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.CollisionGroup = root.CollisionGroup end
	end
	m.Parent = parent or character
	CollectionService:AddTag(m, TAG)
	return m
end

function ArcaneDark.Unequip(character)
	local found = {}
	for _, d in ipairs(character:GetDescendants()) do
		if d.Name == "ArcaneDarkAura" and CollectionService:HasTag(d, TAG) then table.insert(found, d) end
	end
	for _, d in ipairs(found) do d:Destroy() end
end

function ArcaneDark.IsEquipped(character)
	for _, d in ipairs(character:GetDescendants()) do
		if d.Name == "ArcaneDarkAura" and CollectionService:HasTag(d, TAG) then return true end
	end
	return false
end

return ArcaneDark
