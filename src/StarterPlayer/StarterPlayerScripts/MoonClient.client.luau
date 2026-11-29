-- Launch cutscene + Mars environment (the old Moon area: dusty orange sky, Mars gravity). Folder/attribute names still say Moon.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local Cutscene = ReplicatedStorage:WaitForChild("MoonTravel"):WaitForChild("Cutscene")
local camera = workspace.CurrentCamera

-- overlay UI
local gui = Instance.new("ScreenGui"); gui.Name = "RocketOverlay"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 50
local black = Instance.new("Frame"); black.Size = UDim2.fromScale(1, 1); black.BackgroundColor3 = Color3.new(0, 0, 0); black.BackgroundTransparency = 1; black.BorderSizePixel = 0; black.Parent = gui
local countLabel = Instance.new("TextLabel"); countLabel.AnchorPoint = Vector2.new(0.5, 0.5); countLabel.Position = UDim2.fromScale(0.5, 0.4)
countLabel.Size = UDim2.fromOffset(300, 140); countLabel.BackgroundTransparency = 1; countLabel.TextScaled = true; countLabel.Text = ""
countLabel.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); countLabel.TextColor3 = Color3.new(1, 1, 1); countLabel.TextTransparency = 1; countLabel.ZIndex = 2; countLabel.Parent = gui
local stroke = Instance.new("UIStroke"); stroke.Thickness = 4; stroke.Color = Color3.fromRGB(60, 30, 20); stroke.Transparency = 1; stroke.Parent = countLabel
gui.Parent = player:WaitForChild("PlayerGui")

local function tween(o, t, props) local tw = TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad), props); tw:Play(); return tw end

-- remember lobby lighting so it can be restored
local saved = {
	ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient, Exposure = Lighting.ExposureCompensation, Gravity = workspace.Gravity,
}
local atm = Lighting:FindFirstChildOfClass("Atmosphere")
local atmSaved = atm and { Density = atm.Density, Haze = atm.Haze, Glare = atm.Glare, Color = atm.Color, Decay = atm.Decay, Offset = atm.Offset }
local sky = Lighting:FindFirstChildOfClass("Sky")
local starsSaved = sky and sky.StarCount
local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")

local function setMoonEnvironment(on)
	if on then
		-- Mars: a dusty butterscotch sky, warm light, about 0.38x Earth gravity
		Lighting.ClockTime = 15
		Lighting.Brightness = 2.2
		Lighting.Ambient = Color3.fromRGB(150, 100, 80)
		Lighting.OutdoorAmbient = Color3.fromRGB(175, 115, 90)
		Lighting.ExposureCompensation = 0.1
		if atm then atm.Density = 0.6; atm.Haze = 3; atm.Glare = 0.5; atm.Offset = 0.15; atm.Color = Color3.fromRGB(225, 150, 105); atm.Decay = Color3.fromRGB(160, 85, 55) end
		if sky then sky.StarCount = 0 end
		if rays then rays.Enabled = false end
		workspace.Gravity = 74
	else
		Lighting.ClockTime = saved.ClockTime
		Lighting.Brightness = saved.Brightness
		Lighting.Ambient = saved.Ambient
		Lighting.OutdoorAmbient = saved.OutdoorAmbient
		Lighting.ExposureCompensation = saved.Exposure
		if atm then for k, v in pairs(atmSaved) do atm[k] = v end end
		if sky then sky.StarCount = starsSaved end
		if rays then rays.Enabled = true end
		workspace.Gravity = saved.Gravity
	end
end

local playing = false
local function playLaunch(rocket, toMoon)
	if playing or not rocket then return end
	playing = true
	local rollUI = player.PlayerGui:FindFirstChild("HeightRollUI")
	if rollUI then rollUI.Enabled = false end

	-- capture rocket parts
	local parts, orig = {}, {}
	for _, p in ipairs(rocket:GetDescendants()) do
		if p:IsA("BasePart") then table.insert(parts, p); orig[p] = p.CFrame end
	end
	local cf, size = rocket:GetBoundingBox()
	local h = size.Y
	local baseY = cf.Y - h / 2
	local center = cf.Position
	local exhaust = rocket:FindFirstChild("Exhaust")

	-- camera off to the side of the rocket
	camera.CameraType = Enum.CameraType.Scriptable
	local camPos = Vector3.new(center.X, baseY, center.Z) + Vector3.new(-h * 0.95, h * 0.25, h * 0.55)
	camera.CFrame = CFrame.lookAt(camPos, center)

	-- countdown
	for _, n in ipairs({ "3", "2", "1" }) do
		countLabel.Text = n
		countLabel.TextTransparency = 0; stroke.Transparency = 0
		countLabel.Size = UDim2.fromOffset(380, 180)
		tween(countLabel, 0.5, { Size = UDim2.fromOffset(300, 140) })
		if n == "1" and exhaust then
			for _, e in ipairs(exhaust:GetChildren()) do
				if e:IsA("ParticleEmitter") or e:IsA("PointLight") then e.Enabled = true end
			end
		end
		task.wait(0.6)
	end
	countLabel.Text = "LIFTOFF!"
	tween(countLabel, 0.8, { TextTransparency = 1 }); tween(stroke, 0.8, { Transparency = 1 })

	-- liftoff
	local t0 = os.clock()
	local accel = h * 2.2
	local fading = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local rise = 0.5 * accel * t * t
		local wobble = math.sin(t * 30) * 0.05 * math.min(t, 1)
		for _, p in ipairs(parts) do
			if p.Parent then p.CFrame = orig[p] + Vector3.new(wobble, rise, 0) end
		end
		local shake = math.max(0, 1 - t / 3) * 0.6
		local look = center + Vector3.new(0, rise, 0)
		camera.CFrame = CFrame.lookAt(camPos, look) * CFrame.new(math.random(-10, 10) / 10 * shake, math.random(-10, 10) / 10 * shake, 0)
		if t > 2.2 and not fading then
			fading = true
			tween(black, 0.6, { BackgroundTransparency = 0 })
		end
	end)
	task.wait(3.1)
	conn:Disconnect()

	-- wait for the server to move us
	local waited = 0
	while player:GetAttribute("OnMoon") ~= toMoon and waited < 6 do
		waited += task.wait(0.1)
	end

	-- reset rocket locally
	for _, p in ipairs(parts) do if p.Parent then p.CFrame = orig[p] end end
	if exhaust then
		for _, e in ipairs(exhaust:GetChildren()) do
			if e:IsA("ParticleEmitter") or e:IsA("PointLight") then e.Enabled = false end
		end
	end

	setMoonEnvironment(toMoon)
	camera.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then camera.CameraSubject = hum end
	task.wait(0.2)
	tween(black, 0.8, { BackgroundTransparency = 1 })
	countLabel.Text = toMoon and "Welcome to Mars!" or "Welcome back to Sky Islands!"
	countLabel.Size = UDim2.fromOffset(700, 80)
	countLabel.TextTransparency = 0; stroke.Transparency = 0
	task.delay(2, function()
		tween(countLabel, 0.8, { TextTransparency = 1 }); tween(stroke, 0.8, { Transparency = 1 })
	end)
	if rollUI then rollUI.Enabled = true end
	playing = false
end

Cutscene.OnClientEvent:Connect(playLaunch)

-- keep environment right if we respawn (respawning always goes to the lobby)
player:GetAttributeChangedSignal("OnMoon"):Connect(function()
	if not playing then setMoonEnvironment(player:GetAttribute("OnMoon") == true) end
end)
