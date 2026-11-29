-- Arc Gurren Lagann: press E (StarterPlayerScripts.ArcGurrenClient) to switch between the armored form and the flight form.
-- The suit itself is built by LagannRobot.ArcFit (worn through HeightAuras); this swaps which form shows, for everyone.
-- The character's "ArcForm" attribute ("Armored" / "Flight") tells the wearer's client to fly.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local folder = RS:WaitForChild("HeightRNG")
local LagannRobot = require(folder:WaitForChild("LagannRobot"))
local ev = folder:WaitForChild("ArcTransform")

local COOLDOWN = 1.2 -- seconds between transforms
local last = {}

local function suitOf(char)
	for _, m in ipairs(CollectionService:GetTagged("ArcGurren")) do
		local ref = m:FindFirstChild("RigCharacter")
		if ref and ref.Value == char and m:IsDescendantOf(workspace) then return m end
	end
end

ev.OnServerEvent:Connect(function(player, want)
	local char = player.Character
	local suit = char and suitOf(char)
	if not suit then return end
	local now = os.clock()
	if last[player] and now - last[player] < COOLDOWN then return end
	last[player] = now
	local form = suit:GetAttribute("ArcForm") == "Flight" and "Armored" or "Flight"
	if want == "Armored" or want == "Flight" then form = want end
	LagannRobot.ArcSetForm(suit, form)
	char:SetAttribute("ArcForm", form)
end)

-- a new suit (respawn, re-equip) always starts armored
CollectionService:GetInstanceAddedSignal("ArcGurren"):Connect(function(m)
	local ref = m:WaitForChild("RigCharacter", 5)
	local char = ref and ref.Value
	if char then char:SetAttribute("ArcForm", "Armored") end
end)
CollectionService:GetInstanceRemovedSignal("ArcGurren"):Connect(function(m)
	local ref = m:FindFirstChild("RigCharacter")
	local char = ref and ref.Value
	if char and not suitOf(char) then char:SetAttribute("ArcForm", nil) end
end)
Players.PlayerRemoving:Connect(function(p) last[p] = nil end)
