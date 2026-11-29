-- Arc Gurren Lagann on your screen: press E (or the FLY / LAND button) to switch to the flight form and fly.
-- ServerScriptService.ArcGurrenServer swaps the forms for everyone and sets the character's "ArcForm" attribute;
-- this script flies your character while it says "Flight", and plays the transform flash on every Arc suit.
-- Flying: move as normal (WASD / stick) to fly where the camera looks, Space to rise, Left Ctrl or Q to drop.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local PPS = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local folder = game:GetService("ReplicatedStorage"):WaitForChild("HeightRNG")
local ev = folder:WaitForChild("ArcTransform")
local player = Players.LocalPlayer

local SPEED = 120 -- studs per second at full stick
local CLIMB = 70 -- studs per second with Space / Ctrl
local TURN = 10 -- how quickly the craft turns towards where it's going (higher = snappier)

local function suitOf(char)
	for _, m in ipairs(CollectionService:GetTagged("ArcGurren")) do
		local ref = m:FindFirstChild("RigCharacter")
		if ref and ref.Value == char and m:IsDescendantOf(workspace) then return m end
	end
end

---------------------------------------------------------------- the FLY / LAND button
local gui = Instance.new("ScreenGui")
gui.Name = "ArcGurrenUI"; gui.ResetOnSpawn = false; gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local btn = Instance.new("TextButton")
btn.Name = "Transform"; btn.AnchorPoint = Vector2.new(1, 1)
btn.Position = UDim2.new(1, -20, 1, -150); btn.Size = UDim2.fromOffset(150, 46)
btn.BackgroundColor3 = Color3.fromRGB(16, 24, 30); btn.BackgroundTransparency = 0.15
btn.AutoButtonColor = false; btn.Font = Enum.Font.GothamBlack; btn.TextSize = 18
btn.TextColor3 = Color3.new(1, 1, 1); btn.Text = "FLY  [E]"; btn.Parent = gui
Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke"); stroke.Color = Color3.new(1, 1, 1); stroke.Thickness = 2
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; stroke.Parent = btn
btn.MouseEnter:Connect(function() btn.BackgroundTransparency = 0 end)
btn.MouseLeave:Connect(function() btn.BackgroundTransparency = 0.15 end)

local function request()
	local char = player.Character
	if char and suitOf(char) then ev:FireServer() end
end
btn.Activated:Connect(request)

-- E is also the key for prompts (Qan, Finn, Simon...): when one is showing, E goes to the prompt instead
local shown = {} -- prompts on screen right now
PPS.PromptShown:Connect(function(p)
	shown[p] = true
	p.PromptHidden:Once(function() shown[p] = nil end)
	p.Destroying:Once(function() shown[p] = nil end)
end)
local function promptShowing()
	for p in pairs(shown) do
		if p.Enabled and p:IsDescendantOf(workspace) then return true end
		shown[p] = nil
	end
	return false
end
UIS.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= Enum.KeyCode.E then return end
	if promptShowing() then return end
	request()
end)

---------------------------------------------------------------- the transform flash (every Arc suit, every player)
local function flash(suit)
	local ref = suit:FindFirstChild("RigCharacter")
	local root = ref and ref.Value and ref.Value:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local h = suit:GetAttribute("RigHeight") or 40
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball; ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(210, 255, 235); ball.Anchored = true; ball.CanCollide = false
	ball.CanQuery = false; ball.CanTouch = false; ball.CastShadow = false
	ball.Size = Vector3.one * h * 0.3; ball.CFrame = root.CFrame; ball.Transparency = 0.2
	ball.Parent = workspace
	local ring = ball:Clone(); ring.Shape = Enum.PartType.Cylinder; ring.Color = Color3.fromRGB(255, 60, 80)
	ring.Size = Vector3.new(0.4, h * 0.4, h * 0.4); ring.CFrame = root.CFrame * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = workspace
	local info = TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
	TweenService:Create(ball, info, { Size = Vector3.one * h * 1.4, Transparency = 1 }):Play()
	TweenService:Create(ring, info, { Size = Vector3.new(0.4, h * 2.2, h * 2.2), Transparency = 1 }):Play()
	task.delay(0.6, function() ball:Destroy(); ring:Destroy() end)
end
local watched = {}
local function watch(suit)
	if watched[suit] then return end
	watched[suit] = suit:GetAttributeChangedSignal("ArcForm"):Connect(function() flash(suit) end)
end
for _, m in ipairs(CollectionService:GetTagged("ArcGurren")) do watch(m) end
CollectionService:GetInstanceAddedSignal("ArcGurren"):Connect(watch)
CollectionService:GetInstanceRemovedSignal("ArcGurren"):Connect(function(m)
	if watched[m] then watched[m]:Disconnect(); watched[m] = nil end
end)

---------------------------------------------------------------- flying your own character
local fly -- { att, lv, ao, hum, root, vel }
local function stopFlying()
	if not fly then return end
	local f = fly; fly = nil
	f.lv:Destroy(); f.ao:Destroy(); f.att:Destroy()
	if f.hum.Parent then
		f.hum.PlatformStand = false
		local look = f.root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.05 then flat = Vector3.new(0, 0, -1) end
		f.root.CFrame = CFrame.lookAt(f.root.Position, f.root.Position + flat)
		f.root.AssemblyLinearVelocity = Vector3.zero
		f.hum:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end
local function startFlying(char)
	if fly then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) or hum.Health <= 0 then return end
	local att = Instance.new("Attachment"); att.Name = "ArcFlyAtt"; att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att; lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.MaxForce = math.huge; lv.VectorVelocity = Vector3.new(0, CLIMB, 0); lv.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment; ao.Attachment0 = att
	ao.MaxTorque = math.huge; ao.Responsiveness = 25; ao.RigidityEnabled = true -- (without it the joints of a big avatar shake it sideways)
	ao.Name = "ArcFlyAlign"; lv.Name = "ArcFlyVelocity"; ao.CFrame = root.CFrame.Rotation; ao.Parent = root
	hum.PlatformStand = true
	fly = { att = att, lv = lv, ao = ao, hum = hum, root = root, vel = Vector3.new(0, CLIMB, 0), lift = 0.6, look = root.CFrame.LookVector }
end

RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local suit = char and suitOf(char)
	gui.Enabled = suit ~= nil
	local flying = suit and char:GetAttribute("ArcForm") == "Flight"
	btn.Text = flying and "LAND  [E]" or "FLY  [E]"
	if flying then startFlying(char) else stopFlying() end
	if not fly then return end
	local hum, root = fly.hum, fly.root
	if hum.Health <= 0 or not root:IsDescendantOf(workspace) then stopFlying(); return end
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local flatF = Vector3.new(look.X, 0, look.Z); flatF = flatF.Magnitude > 1e-3 and flatF.Unit or Vector3.new(0, 0, -1)
	local flatR = Vector3.new(-flatF.Z, 0, flatF.X)
	local md = hum.MoveDirection
	local f, r = md:Dot(flatF), md:Dot(flatR)
	local dir = look * f + cam.CFrame.RightVector * r
	local up = 0
	if UIS:IsKeyDown(Enum.KeyCode.Space) or hum.Jump then up += 1 end
	if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.Q) then up -= 1 end
	local want = dir * SPEED + Vector3.yAxis * up * CLIMB
	if fly.lift > 0 then fly.lift -= dt; want += Vector3.yAxis * CLIMB end -- (a short lift-off)
	local a = 1 - math.exp(-dt * 4)
	fly.vel = fly.vel:Lerp(want, a)
	fly.lv.VectorVelocity = fly.vel
	-- nose where it's going (pitch included); level and facing the camera when hovering
	local horiz = Vector3.new(fly.vel.X, 0, fly.vel.Z)
	local target
	if horiz.Magnitude > 8 then
		target = fly.vel.Unit
	else
		target = flatF
	end
	fly.look = fly.look:Lerp(target, 1 - math.exp(-dt * TURN))
	if fly.look.Magnitude < 1e-3 then fly.look = flatF end
	local side = fly.look:Cross(Vector3.yAxis)
	local bank = side.Magnitude > 1e-3 and math.clamp(-r * 0.6, -0.6, 0.6) or 0
	fly.ao.CFrame = CFrame.lookAt(Vector3.zero, fly.look.Unit) * CFrame.Angles(0, 0, bank)
end)
