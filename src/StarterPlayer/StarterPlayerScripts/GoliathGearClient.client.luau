-- Moves the Goliath height's spear and shield (built by ServerScriptService.HeightAuras, ITEMS.Goliath) on every screen.
-- Their grip joints are tagged "GoliathGrip". Both are held steady the way the Goliath model holds them, whatever the
-- arms are doing, and:
--   standing  the spear and shield rise and fall a little as you breathe
--   walking   the spear leans forward and sways in step with your strides, the shield bobs and rocks
--   in the air the spear is raised back and the shield lifted up
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local grips = {} -- [Motor6D] = { char, phase, walk, air }
local function add(motor) grips[motor] = { phase = 0, walk = 0, air = 0 } end
CollectionService:GetInstanceAddedSignal("GoliathGrip"):Connect(add)
for _, m in ipairs(CollectionService:GetTagged("GoliathGrip")) do add(m) end

local hiddenHair = {} -- [Handle] = true
local HEAD_SPOTS = { HatAttachment = true, HairAttachment = true, FaceFrontAttachment = true, FaceCenterAttachment = true }
local function hideHair(char)
	for _, acc in ipairs(char:GetChildren()) do
		local handle = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			local att = handle:FindFirstChildOfClass("Attachment")
			if att and HEAD_SPOTS[att.Name] then handle.LocalTransparencyModifier = 1; hiddenHair[handle] = true end
		end
	end
end
CollectionService:GetInstanceRemovedSignal("GoliathGrip"):Connect(function(motor)
	grips[motor] = nil
	-- no Goliath kit left on that character: show its hair again
	for handle in pairs(hiddenHair) do
		local char = handle.Parent and handle.Parent.Parent
		local still = false
		for _, st in pairs(grips) do if st.char == char then still = true end end
		if not still then
			if handle.Parent then handle.LocalTransparencyModifier = 0 end
			hiddenHair[handle] = nil
		end
	end
end)

local function charOf(inst)
	local x = inst.Parent
	while x and x ~= workspace do
		if x:IsA("Model") and x:FindFirstChildOfClass("Humanoid") then return x end
		x = x.Parent
	end
	return nil
end

-- hold it steady: the grip turned so the gear points the same way relative to the body (plus pitch / roll),
-- wherever the hand is. Done right after the animations move the arms, and again just before the frame is drawn.
local function apply(motor, st)
	local hrp, hand = st.hrp, motor.Part0
	if not (hrp and hand and st.base and st.rest and hrp.Parent) then return end
	local want = hrp.CFrame.Rotation * CFrame.Angles(st.pitch or 0, 0, st.roll or 0) * st.rest
	motor.C0 = CFrame.new(st.base.Position) * (hand.CFrame.Rotation:Inverse() * want)
end
RunService.RenderStepped:Connect(function()
	for motor, st in pairs(grips) do if motor.Parent then apply(motor, st) end end
end)

local lastHairCheck = 0
RunService.PreSimulation:Connect(function(dt)
	local t = os.clock()
	local checkHair = t - lastHairCheck > 0.5
	if checkHair then lastHairCheck = t end
	for motor, st in pairs(grips) do
		if not motor.Parent then grips[motor] = nil; continue end
		st.char = st.char or charOf(motor)
		local char = st.char
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hand = motor.Part0
		local base, rest = motor:GetAttribute("BaseC0"), motor:GetAttribute("RestRel")
		if not (hum and hrp and hand and base and rest) then continue end
		local bodyH = motor:GetAttribute("BodyH") or 5
		local v = hrp.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z).Magnitude
		local moving = (hum.MoveDirection.Magnitude > 0.1 and flat > 0.5) and 1 or 0
		local airborne = (hum.FloorMaterial == Enum.Material.Air) and 1 or 0
		local a = math.min(1, dt * 6) -- (eases between standing / walking / in the air)
		st.walk += (moving - st.walk) * a
		st.air += (airborne - st.air) * a
		st.phase += dt * flat / math.max(bodyH * 0.45, 0.5) * math.pi -- half a sway per stride
		local still = 1 - st.walk
		local pitch, roll
		if motor:GetAttribute("Kind") == "Spear" then
			pitch = math.sin(t * 1.3) * 0.025 * still              -- breathing
				+ st.walk * (-0.12 + math.sin(st.phase) * 0.08)    -- leans forward, sways in step
				+ st.air * 0.3                                     -- raised back in the air
			roll = st.walk * math.sin(st.phase * 0.5) * 0.04
		else -- the shield
			pitch = math.sin(t * 1.3 + 1) * 0.02 * still
				+ st.walk * (-0.1 + math.sin(st.phase * 2) * 0.06) -- bobs with every step
				- st.air * 0.25                                    -- lifted up in the air
			roll = st.walk * math.sin(st.phase) * 0.08               -- rocks from side to side
		end
		st.hrp, st.base, st.rest, st.pitch, st.roll = hrp, base, rest, pitch, roll
		apply(motor, st)
	end
end)
