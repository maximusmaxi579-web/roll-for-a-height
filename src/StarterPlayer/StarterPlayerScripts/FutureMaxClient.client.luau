-- Old Max, in the abandoned workshop on Mars (Workspace.Moon.AbandonedWorkshop.FutureMax): Max from a thousand years
-- in the future. Walk up and press Talk: a dialogue box like Max's (portrait, name, typed-out lines, "Click to skip.") with
-- "Who are you?", "What happened here?" and [ Leave ]. The camera turns to him and the roll bar hides while you talk.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local player = Players.LocalPlayer

local DIALOGUE = {
	Name = "Max",
	Greeting = "Careful where you step, kid. This old place could come down any minute.",
	WhoAreYou = {
		"Me? I'm Max.",
		"Not the Max back on the sky islands, though. I'm Max from a thousand years in the future.",
		"I rolled one height too many, and the roll threw me all the way back here... to Mars, of all places.",
		"So I moved into what's left of my old workshop. Well... what will be left of it.",
		"Don't tell the young me back home. He'd never believe it. I didn't either.",
	},
	WhatHappened = {
		"A thousand years is a long time for wood and nails.",
		"This was the finest workshop on the island once. Mine.",
		"Somewhere along the way, the whole thing ended up here on Mars. Don't ask me how.",
		"Keep rolling, kid. One day you'll understand what a height can really do.",
	},
	CharDelay = 0.025,
}

local WHITE, DIM, GOLD, RED = Color3.new(1, 1, 1), Color3.fromRGB(150, 154, 162), Color3.fromRGB(255, 220, 104), Color3.fromRGB(255, 70, 80)
local SAR = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local gui = new("ScreenGui", { Name = "FutureMaxDialogue", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 20 }, player:WaitForChild("PlayerGui"))
local dlg = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(820, 270), BackgroundTransparency = 1, Visible = false }, gui)
local dlgScale = new("UIScale", {}, dlg)
local box = new("Frame", { Size = UDim2.new(1, 0, 0, 200), BackgroundColor3 = Color3.fromRGB(8, 10, 14), BackgroundTransparency = 0.25, BorderSizePixel = 0 }, dlg)
new("UIStroke", { Color = WHITE, Transparency = 0.55, Thickness = 1.5 }, box)
local portrait = new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(176, 176), BackgroundColor3 = Color3.fromRGB(26, 28, 36), BackgroundTransparency = 0.15, BorderSizePixel = 0 }, box)
local pvp = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(165, 165, 170), LightColor = WHITE, LightDirection = Vector3.new(-0.4, -1, -0.8) }, portrait)
local pcam = new("Camera", { FieldOfView = 30 }, pvp)
pvp.CurrentCamera = pcam
new("TextLabel", { Position = UDim2.fromOffset(204, 12), Size = UDim2.new(1, -220, 0, 34), BackgroundTransparency = 1, Text = DIALOGUE.Name, FontFace = SAR, TextSize = 36,
	TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left }, box)
new("Frame", { Position = UDim2.fromOffset(204, 50), Size = UDim2.new(1, -230, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.55, BorderSizePixel = 0 }, box)
local lineLabel = new("TextLabel", { Position = UDim2.fromOffset(204, 62), Size = UDim2.new(1, -222, 0, 96), BackgroundTransparency = 1, Text = "", FontFace = SAR, TextSize = 27,
	TextColor3 = WHITE, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, box)
local skipLabel = new("TextLabel", { Position = UDim2.fromOffset(204, 168), Size = UDim2.fromOffset(220, 18), BackgroundTransparency = 1, Text = "Click to skip.", FontFace = SAR,
	TextSize = 15, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left }, box)
local skipBtn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, box)
local row = new("Frame", { Position = UDim2.fromOffset(0, 214), Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1 }, dlg)
local function choice(label, color, x, w)
	local b = new("TextButton", { Position = UDim2.new(x, x > 0 and 4 or 0, 0, 0), Size = UDim2.new(w, -6, 1, 0), BackgroundColor3 = Color3.fromRGB(14, 16, 20),
		BackgroundTransparency = 0.25, BorderSizePixel = 0, Text = label, FontFace = SAR, TextSize = 32, TextColor3 = color, AutoButtonColor = true }, row)
	new("UIStroke", { Color = color, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	return b
end
local whoChoice = choice("Who are you?", WHITE, 0, 0.34)
local whatChoice = choice("What happened here?", GOLD, 0.34, 0.4)
local leaveChoice = choice("[ Leave ]", RED, 0.74, 0.26)
local moreChoice = choice("...", WHITE, 0, 1)
moreChoice.Visible = false

local function mark()
	local mars = workspace:FindFirstChild("Moon") -- (the Moon area is Mars now)
	local ruin = mars and mars:FindFirstChild("AbandonedWorkshop")
	return ruin and ruin:FindFirstChild("FutureMax")
end
local function buildPortrait()
	for _, c in ipairs(pvp:GetChildren()) do if c:IsA("Model") then c:Destroy() end end
	local m = mark()
	if not m then return end
	local was = m.Archivable; m.Archivable = true
	local ok, c = pcall(function() return m:Clone() end)
	m.Archivable = was
	if not ok or not c then return end
	for _, d in ipairs(c:GetDescendants()) do if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") then d:Destroy() end end
	c.Parent = pvp
	local head = c:FindFirstChild("Head")
	if head then
		local f = head.CFrame
		local k = head.Size.Y / 1.25
		pcam.CFrame = CFrame.lookAt(f.Position + f.LookVector * 8 * k + Vector3.new(0, 0.2 * k, 0), f.Position - Vector3.new(0, 0.9 * k, 0))
	end
end

local typing
local function speak(str)
	local my = { skip = false }
	typing = my
	lineLabel.Text = ""
	skipLabel.Visible = true
	task.spawn(function()
		for i = 1, #str do
			if typing ~= my then return end
			if my.skip then break end
			lineLabel.Text = string.sub(str, 1, i)
			task.wait(DIALOGUE.CharDelay)
		end
		if typing == my then lineLabel.Text = str; typing = nil; skipLabel.Visible = false end
	end)
end
skipBtn.Activated:Connect(function() if typing then typing.skip = true end end)

local hudWas
local function hideHud(on)
	local rollUI = player.PlayerGui:FindFirstChild("HeightRollUI")
	if not rollUI then return end
	if on then
		if hudWas == nil then hudWas = rollUI.Enabled end
		rollUI.Enabled = false
	elseif hudWas ~= nil then
		rollUI.Enabled = hudWas; hudWas = nil
	end
end
local focused = false
local function focus()
	local m = mark()
	local head = m and m:FindFirstChild("Head")
	local char = player.Character
	local myHead = char and char:FindFirstChild("Head")
	if not head or not myHead then return end
	local s = 1; pcall(function() s = char:GetScale() end)
	local d = head.Position - myHead.Position
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) end
	flat = flat.Unit
	local right = flat:Cross(Vector3.yAxis)
	local cam = workspace.CurrentCamera
	local from = myHead.Position - flat * 5 * s + Vector3.new(0, 1.5 * s, 0) + right * 1.5 * s
	cam.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { CFrame = CFrame.lookAt(from, head.Position) }):Play()
	focused = true
end
local function unfocus()
	if not focused then return end
	focused = false
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end
end

local story, storyI
local function showMain()
	whoChoice.Visible, whatChoice.Visible, leaveChoice.Visible = true, true, true
	moreChoice.Visible = false
	speak(DIALOGUE.Greeting)
end
local function tell(lines)
	whoChoice.Visible, whatChoice.Visible, leaveChoice.Visible = false, false, false
	moreChoice.Visible = true
	story, storyI = lines, 1
	speak(lines[1])
end
local function stop()
	typing = nil
	dlg.Visible = false
	unfocus()
	hideHud(false)
	player:SetAttribute("ShopOpen", nil)
end
whoChoice.Activated:Connect(function() tell(DIALOGUE.WhoAreYou) end)
whatChoice.Activated:Connect(function() tell(DIALOGUE.WhatHappened) end)
moreChoice.Activated:Connect(function()
	if typing then typing.skip = true; return end
	storyI += 1
	if story and storyI <= #story then speak(story[storyI]) else showMain() end
end)
leaveChoice.Activated:Connect(stop)
player.CharacterRemoving:Connect(function() if dlg.Visible then stop() end end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local m = mark()
	if not m or not prompt:IsDescendantOf(m) or dlg.Visible then return end
	local v = workspace.CurrentCamera.ViewportSize
	dlgScale.Scale = math.clamp(math.min(v.X / 1150, v.Y / 680), 0.45, 1)
	if player:GetAttribute("AutoRolling") then player:SetAttribute("StopAutoRoll", (player:GetAttribute("StopAutoRoll") or 0) + 1) end
	player:SetAttribute("ShopOpen", true) -- (no rolling while you talk, like Max's workshop)
	buildPortrait()
	hideHud(true)
	focus()
	dlg.Visible = true
	showMain()
end)
-- walking away ends the talk
task.spawn(function()
	while true do
		task.wait(0.5)
		if dlg.Visible then
			local m = mark()
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local t = m and m:FindFirstChild("Torso")
			-- (flat distance, plus your size: a giant's body centre is far above the ground, so a straight-line check
			-- closed the box straight away for big heights)
			local far = true
			if root and t then
				local flat = Vector3.new(root.Position.X - t.Position.X, 0, root.Position.Z - t.Position.Z).Magnitude
				local size = 5
				pcall(function() local _, sz = player.Character:GetBoundingBox(); size = math.max(sz.X, sz.Z, sz.Y * 0.5) end)
				far = flat > 30 + size
			end
			if far then stop() end
		end
	end
end)
