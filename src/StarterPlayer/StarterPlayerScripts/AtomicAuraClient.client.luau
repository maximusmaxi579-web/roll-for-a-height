-- The permanent Atomic aura, drawn on every player's screen: four elliptical orbital rings spinning at their
-- own speeds round a pulsing white nucleus (ReplicatedStorage.HeightRNG.AtomicRings - the same atom that forms
-- in the Atomic cutscene). ServerScriptService.HeightAuras gives an Atomic player an invisible "AtomicCore" part
-- at the chest (with white sparkle particles) and tags their HeightAura model "AtomicAura"; this script draws the
-- atom round that core. One RenderStepped for all of them; nothing is drawn for auras far from the camera.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AtomicRings = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("AtomicRings"))

local MAX_DIST = 400
local folder = Instance.new("Folder")
folder.Name = "AtomicAuraFX"
folder.Parent = workspace.CurrentCamera

local auras = {} -- HeightAura model -> { core, atom }

local function add(model)
	if auras[model] then return end
	local core = model:WaitForChild("AtomicCore", 5)
	if not core or not model.Parent then return end
	local H = model:GetAttribute("AtomicH") or 1
	auras[model] = { core = core, atom = AtomicRings.new(folder, H) }
end

local function remove(model)
	local st = auras[model]
	if st then st.atom:destroy(); auras[model] = nil end
end

RunService.RenderStepped:Connect(function(dt)
	local camPos = workspace.CurrentCamera.CFrame.Position
	for model, st in pairs(auras) do
		if not model.Parent or not st.core.Parent then
			remove(model)
		elseif (st.core.Position - camPos).Magnitude < MAX_DIST then
			st.atom:update(st.core.CFrame, dt)
		end
	end
end)

CollectionService:GetInstanceAddedSignal("AtomicAura"):Connect(function(m) task.spawn(add, m) end)
CollectionService:GetInstanceRemovedSignal("AtomicAura"):Connect(remove)
for _, m in ipairs(CollectionService:GetTagged("AtomicAura")) do task.spawn(add, m) end
