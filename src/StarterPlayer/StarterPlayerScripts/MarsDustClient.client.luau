-- Mars dust: red dirt kicks up at the feet of anyone walking or running on Mars (players with the OnMoon attribute -
-- the old Moon area is Mars now), in whatever direction they go. Bigger players kick up bigger clouds. On every screen.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DUST = ColorSequence.new(Color3.fromRGB(190, 105, 65), Color3.fromRGB(140, 70, 45))
local emitters = {} -- [character] = { emitter, root, hum, size }

local function attach(char)
	local root = char:WaitForChild("HumanoidRootPart", 5)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return end
	local att = Instance.new("Attachment"); att.Name = "MarsDust"
	att.Position = Vector3.new(0, -(root.Size.Y / 2 + hum.HipHeight) + 0.2, 0) -- (at the feet)
	att.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = DUST
	e.LightEmission = 0; e.LightInfluence = 1
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-40, 40)
	e.Rate = 0
	e.Parent = att
	emitters[char] = { e = e, att = att, root = root, hum = hum }
end
local function detach(char)
	local d = emitters[char]
	if d then d.att:Destroy(); emitters[char] = nil end
end
local function watch(p)
	local function check()
		local char = p.Character
		if not char then return end
		if p:GetAttribute("OnMoon") == true then
			if not emitters[char] then task.spawn(attach, char) end
		else
			detach(char)
		end
	end
	p:GetAttributeChangedSignal("OnMoon"):Connect(check)
	p.CharacterAdded:Connect(function() task.wait(0.5); check() end)
	p.CharacterRemoving:Connect(detach)
	check()
end
for _, p in ipairs(Players:GetPlayers()) do watch(p) end
Players.PlayerAdded:Connect(watch)

RunService.Heartbeat:Connect(function()
	for char, d in pairs(emitters) do
		if not char.Parent then emitters[char] = nil continue end
		local v = d.root.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		local onGround = d.hum.FloorMaterial ~= Enum.Material.Air
		local s = 1
		pcall(function() s = char:GetScale() end)
		if onGround and flat.Magnitude > 2 then
			d.e.Rate = math.min(40, 10 + flat.Magnitude * 1.2)
			-- the dust flies back and up, away from the way you're going (whichever way that is)
			d.e.EmissionDirection = Enum.NormalId.Top
			local back = -flat.Unit
			d.att.WorldCFrame = CFrame.lookAt(d.att.WorldPosition, d.att.WorldPosition + back) * CFrame.Angles(-math.rad(60), 0, 0)
			d.e.Speed = NumberRange.new(2 * s, 5 * s)
			d.e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * s), NumberSequenceKeypoint.new(1, 2.2 * s) })
			d.e.Acceleration = Vector3.new(0, 1.5 * s, 0)
		else
			d.e.Rate = 0
		end
	end
end)
