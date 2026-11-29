-- Simon's drill hunt, on your screen: hides the drill parts you've already picked up (other players still see theirs),
-- shows Simon's lines in a speech panel, and a little "Drill part found! 3/5" toast. Server: ServerScriptService.LagannQuest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local DialogueRE = folder:WaitForChild("LagannDialogue")
local HttpService = game:GetService("HttpService")
local templates = ReplicatedStorage:WaitForChild("LagannDrillPartTemplates")
local DrillPickupRE = folder:WaitForChild("DrillPickup")
-- your drill parts exist only on your screen, at your own spots (the server picks them: the "DrillSpots" attribute)
local partsFolder = Instance.new("Folder")
partsFolder.Name = "MyDrillParts"
partsFolder.Parent = workspace

---------------------------------------------------------------- the drill parts: shown once you've started Simon's quest
-- (talked to him, or already found some), each at your own random spot; one disappears once you've picked it up
local function spots()
	local ok, t = pcall(function() return HttpService:JSONDecode(player:GetAttribute("DrillSpots") or "{}") end)
	return ok and t or {}
end
local function refresh()
	local have = {}
	for id in string.gmatch(player:GetAttribute("LagannParts") or "", "[^,]+") do have[id] = true end
	local started = player:GetAttribute("LagannStarted") == true or next(have) ~= nil
	local want = {}
	if started and not player:GetAttribute("LagannUnlocked") then
		for id, p in pairs(spots()) do if not have[id] then want[id] = Vector3.new(p[1], p[2], p[3]) end end
	end
	for _, m in ipairs(partsFolder:GetChildren()) do
		local id = tostring(m:GetAttribute("PartId"))
		if not want[id] then m:Destroy() else want[id] = nil end -- (already placed)
	end
	for id, pos in pairs(want) do
		local tmpl
		for _, t in ipairs(templates:GetChildren()) do if tostring(t:GetAttribute("PartId")) == id then tmpl = t end end
		if tmpl then
			local m = tmpl:Clone()
			local cf, size = m:GetBoundingBox()
			local lift = m:GetPivot().Position.Y - (cf.Position.Y - size.Y / 2) -- (its bottom sits on the ground)
			m:PivotTo(CFrame.new(pos + Vector3.new(0, lift + 0.05, 0)) * m:GetPivot().Rotation)
			local prompt = m:FindFirstChild("PickUp", true)
			if prompt then prompt.Triggered:Connect(function() DrillPickupRE:FireServer(id) end) end
			m.Parent = partsFolder
		end
	end
end
player:GetAttributeChangedSignal("LagannParts"):Connect(refresh)
player:GetAttributeChangedSignal("LagannStarted"):Connect(refresh)
player:GetAttributeChangedSignal("LagannUnlocked"):Connect(refresh)
player:GetAttributeChangedSignal("DrillSpots"):Connect(refresh)
refresh()

---------------------------------------------------------------- talking to Simon (styled like Max's dialogue)
-- A wide dark box along the bottom: Simon's portrait, his name, the quest step and progress, typed-out text
-- ("Click to skip."), and the choices [ Quest ] (or [ Claim ] when you're done), "Who are you?" and [ Leave ].
-- Longer answers play line by line with a "..." button. The camera turns to Simon and the roll bar hides.
local TweenService2 = game:GetService("TweenService")
local SimonRF = folder:WaitForChild("SimonAction")
local C = {
	Green = Color3.fromRGB(80, 255, 120), White = Color3.new(1, 1, 1), Dim = Color3.fromRGB(150, 154, 162), Red = Color3.fromRGB(255, 70, 80),
	Gold = Color3.fromRGB(255, 205, 80), Background = Color3.fromRGB(4, 5, 8), Border = Color3.fromRGB(175, 178, 186),
}
local SAR = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local CHAR_DELAY = 0.025

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function brackets(f, len)
	for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ap = Vector2.new(c[1], c[2])
		local off = Vector2.new(c[1] == 0 and -1 or 1, c[2] == 0 and -1 or 1)
		new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(len, 2), BackgroundColor3 = C.White, BorderSizePixel = 0, ZIndex = 8 }, f)
		new("Frame", { AnchorPoint = ap, Position = UDim2.new(c[1], off.X, c[2], off.Y), Size = UDim2.fromOffset(2, len), BackgroundColor3 = C.White, BorderSizePixel = 0, ZIndex = 8 }, f)
	end
end
local function frame(parent, props)
	local f = new("Frame", props, parent)
	f.BackgroundColor3 = props.BackgroundColor3 or C.Background
	f.BackgroundTransparency = props.BackgroundTransparency or 1
	f.BorderSizePixel = 0
	new("UIStroke", { Color = C.Border, Transparency = 0.45, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	brackets(f, 9)
	return f
end
local function label(parent, props)
	local t = new("TextLabel", props, parent)
	t.BackgroundTransparency = 1
	t.FontFace = props.FontFace or SAR
	t.TextColor3 = props.TextColor3 or C.White
	return t
end
local function choice(parent, str, color, x, w)
	local b = new("TextButton", { Position = UDim2.new(x, x > 0 and 4 or 0, 0, 0), Size = UDim2.new(w, -6, 1, 0), ZIndex = 2, AutoButtonColor = false, Text = "",
		BackgroundColor3 = Color3.fromRGB(14, 16, 20), BackgroundTransparency = 0.25, BorderSizePixel = 0 }, parent)
	local stroke = new("UIStroke", { Color = color, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	brackets(b, 6)
	local t = label(b, { Name = "Label", Size = UDim2.fromScale(1, 1), Text = str, TextSize = 36, TextColor3 = color, ZIndex = 3 })
	local function tw(v) TweenService2:Create(b, TweenInfo.new(0.08), { BackgroundTransparency = v }):Play() end
	b.MouseEnter:Connect(function() tw(0.05) end)
	b.MouseLeave:Connect(function() tw(0.25) end)
	b.MouseButton1Down:Connect(function() tw(0.55) end)
	b.MouseButton1Up:Connect(function() tw(0.05) end)
	return b, t, stroke
end

local gui = Instance.new("ScreenGui")
gui.Name = "SimonDialogue"; gui.ResetOnSpawn = false; gui.DisplayOrder = 40; gui.IgnoreGuiInset = false; gui.Parent = player:WaitForChild("PlayerGui")
local dlg = new("Frame", { Name = "Dialogue", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(820, 270),
	BackgroundTransparency = 1, Visible = false }, gui)
local dlgScale = new("UIScale", {}, dlg)
local box = frame(dlg, { Name = "Box", Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 0.35 })
local portrait = frame(box, { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(176, 176), BackgroundColor3 = Color3.fromRGB(26, 28, 36), BackgroundTransparency = 0.15 })
local pvp = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(165, 165, 170),
	LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.4, -1, -0.8) }, portrait)
local pcam = new("Camera", { FieldOfView = 30 }, pvp)
pvp.CurrentCamera = pcam
label(box, { Position = UDim2.fromOffset(204, 12), Size = UDim2.new(0.4, 0, 0, 34), TextSize = 36, Text = "Simon", TextXAlignment = Enum.TextXAlignment.Left })
local stepLabel = label(box, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 12), Size = UDim2.new(0.5, -40, 0, 16), TextSize = 15,
	TextColor3 = C.Gold, Text = "", TextXAlignment = Enum.TextXAlignment.Right })
local progress = label(box, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 30), Size = UDim2.new(0.5, -40, 0, 16), TextSize = 15,
	TextColor3 = C.Green, Text = "", TextXAlignment = Enum.TextXAlignment.Right })
new("Frame", { Position = UDim2.fromOffset(204, 50), Size = UDim2.new(1, -230, 0, 1), BackgroundColor3 = C.White, BackgroundTransparency = 0.55, BorderSizePixel = 0 }, box)
local lineLabel = label(box, { Position = UDim2.fromOffset(204, 62), Size = UDim2.new(1, -222, 0, 96), TextSize = 27, Text = "", TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
new("UITextSizeConstraint", { MaxTextSize = 27, MinTextSize = 16 }, lineLabel)
lineLabel.TextScaled = true
local skipLabel = label(box, { Position = UDim2.fromOffset(204, 168), Size = UDim2.fromOffset(220, 18), TextSize = 15, Text = "Click to skip.",
	TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left })
local skipBtn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 1 }, box)

local choices = new("Frame", { Position = UDim2.fromOffset(0, 214), Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1 }, dlg)
local questChoice, questLabel, questStroke = choice(choices, "[ Quest ]", C.Green, 0, 0.3)
local whoChoice = choice(choices, "Who are you?", C.White, 0.35, 0.3)
local leaveChoice = choice(choices, "[ Leave ]", C.Red, 0.7, 0.3)
local moreChoice = choice(choices, "...", C.White, 0, 1)
moreChoice.Visible = false

-- portrait: a copy of Simon, framed on his head and shoulders
local function simonModel()
	local cave0 = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("SimonCave")
	return cave0 and cave0:FindFirstChild("Simon")
end
local function buildPortrait()
	for _, c in ipairs(pvp:GetChildren()) do if c:IsA("Model") then c:Destroy() end end
	local simon = simonModel()
	if not simon then return end
	local was = simon.Archivable; simon.Archivable = true
	local ok, c = pcall(function() return simon:Clone() end)
	simon.Archivable = was
	if not ok or not c then return end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("Sound") then d:Destroy() end
	end
	c.Parent = pvp
	local head = c:FindFirstChild("Head")
	if head then
		local f = head.CFrame
		local k = head.Size.Y / 1.2
		pcam.CFrame = CFrame.lookAt(f.Position + f.LookVector * 7.5 * k + Vector3.new(0, 0.3 * k, 0), f.Position - Vector3.new(0, 0.6 * k, 0))
	end
end

-- typed-out text (click the box to skip)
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
			task.wait(CHAR_DELAY)
		end
		if typing == my then lineLabel.Text = str; typing = nil; skipLabel.Visible = false end
	end)
end
skipBtn.Activated:Connect(function() if typing then typing.skip = true end end)

-- the camera turns to Simon; the roll bar hides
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
local function focusSimon()
	local simon = simonModel()
	local head = simon and simon:FindFirstChild("Head")
	local char = player.Character
	local myHead = char and char:FindFirstChild("Head")
	if not head or not myHead then return end
	local sc = 1; pcall(function() sc = char:GetScale() end)
	local d = head.Position - myHead.Position
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) end
	flat = flat.Unit
	local right = flat:Cross(Vector3.yAxis)
	local cam = workspace.CurrentCamera
	local from = myHead.Position - flat * 5 * sc + Vector3.new(0, 1.5 * sc, 0) + right * 1.5 * sc
	cam.CameraType = Enum.CameraType.Scriptable
	TweenService2:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { CFrame = CFrame.lookAt(from, head.Position) }):Play()
	focused = true
end
local function endFocus()
	if not focused then return end
	focused = false
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end
end

local menuData
local function applyMenu(m)
	if not m then return end
	menuData = m
	questLabel.Text = m.quest or "[ Quest ]"
	local col = m.claim and C.Gold or C.Green
	questLabel.TextColor3 = col; questStroke.Color = col
	stepLabel.Text = m.step or ""
	progress.Text = m.progress or ""
end
local function showMain()
	questChoice.Visible, whoChoice.Visible, leaveChoice.Visible = true, true, true
	moreChoice.Visible = false
	speak(menuData and menuData.greet or "Hey there.")
end
local queue, qi = {}, 0
local function playLines(lines)
	queue, qi = lines or {}, 1
	if #queue == 0 then showMain() return end
	questChoice.Visible, whoChoice.Visible, leaveChoice.Visible = false, false, false
	moreChoice.Visible = true
	speak(queue[1])
end
moreChoice.Activated:Connect(function()
	if typing then typing.skip = true; return end -- first click finishes the line
	qi += 1
	if qi <= #queue then speak(queue[qi]) else showMain() end
end)
local function ask(action)
	local ok, res = pcall(function() return SimonRF:InvokeServer(action) end)
	return ok and res or nil
end
local function closeDialogue()
	typing = nil
	if dlg.Visible then dlg.Visible = false end
	endFocus(); hideHud(false)
end
local function openDialogue()
	if dlg.Visible then return end
	local v = workspace.CurrentCamera.ViewportSize
	dlgScale.Scale = math.clamp(math.min(v.X / 1150, v.Y / 680), 0.45, 1)
	buildPortrait()
	hideHud(true)
	focusSimon()
	applyMenu({ quest = "[ Quest ]", greet = "...", step = "", progress = "" })
	dlg.Visible = true
	questChoice.Visible, whoChoice.Visible, leaveChoice.Visible, moreChoice.Visible = true, true, true, false
	lineLabel.Text = ""
	local res = ask("menu")
	if res then applyMenu(res.menu) end
	showMain()
end
local asking = false
questChoice.Activated:Connect(function()
	if asking then return end
	asking = true
	local res = ask("quest")
	asking = false
	if not res then speak("Huh? Come a bit closer.") return end
	applyMenu(res.menu)
	playLines(res.lines)
end)
whoChoice.Activated:Connect(function()
	local res = ask("who")
	if res then applyMenu(res.menu); playLines(res.lines) end
end)
leaveChoice.Activated:Connect(closeDialogue)
player.CharacterRemoving:Connect(closeDialogue)

-- no rolling while you talk (RollClient reads "ShopOpen", like Max's workshop)
dlg:GetPropertyChangedSignal("Visible"):Connect(function()
	if dlg.Visible and player:GetAttribute("AutoRolling") then
		player:SetAttribute("StopAutoRoll", (player:GetAttribute("StopAutoRoll") or 0) + 1)
	end
	player:SetAttribute("ShopOpen", dlg.Visible or nil)
end)
-- walking away from Simon ends the talk
task.spawn(function()
	while true do
		task.wait(0.5)
		if dlg.Visible then
			local simon = simonModel()
			local sroot = simon and simon:FindFirstChild("HumanoidRootPart")
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not (sroot and hrp) or (hrp.Position - sroot.Position).Magnitude > 18 then closeDialogue() end
		end
	end
end)

---------------------------------------------------------------- the "Drill part found!" toast
local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 0); toast.Position = UDim2.new(0.5, 0, 0, 90); toast.Size = UDim2.fromOffset(360, 44)
toast.BackgroundColor3 = Color3.fromRGB(18, 40, 26); toast.BackgroundTransparency = 1; toast.TextTransparency = 1
toast.Font = Enum.Font.GothamBold; toast.TextSize = 20; toast.TextColor3 = Color3.fromRGB(150, 255, 160); toast.Parent = gui
Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 10)
local function showToast(msg)
	toast.Text = msg
	toast.BackgroundTransparency = 0.15; toast.TextTransparency = 0
	task.delay(2.6, function()
		TweenService:Create(toast, TweenInfo.new(0.5), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
	end)
end
local function ding()
	local s = Instance.new("Sound"); s.SoundId = "rbxasset://sounds/electronicpingshort.wav"; s.Volume = 0.6; s.Parent = gui
	s:Play(); game:GetService("Debris"):AddItem(s, 3)
end

DialogueRE.OnClientEvent:Connect(function(kind, a, b)
	if kind == "open" then
		task.spawn(openDialogue)
	elseif kind == "needAtomic" then
		showToast("Equip ATOMIC to pick up Simon's drill parts!")
	elseif kind == "found" then
		ding()
		if a >= b then showToast("All " .. b .. " drill parts found! Talk to Simon.")
		else showToast("Drill part found!  " .. a .. "/" .. b) end
	end
end)

---------------------------------------------------------------- the guiding arrow
-- Once you've talked to Simon, a green arrow floats in front of you pointing at the nearest drill part you still need
-- (with how far away it is). With all 5 found it points back to Simon's cave. It goes away once Lagann is unlocked,
-- and hides during cutscenes (whenever the camera isn't the normal one).
-- Rolling Atomic: a WHITE arrow points at Simon (in Simon's Hole) until you next talk to him.
-- Quest 2 done (rolls + fish): an orange arrow points back to Simon to claim Gurren Lagann.
local RunService = game:GetService("RunService")
local cave = workspace.Lobby:WaitForChild("SimonCave")
local GREEN = Color3.fromRGB(110, 255, 140)

local arrow = Instance.new("Model"); arrow.Name = "LagannArrow"
local function bit(size, color)
	local p = Instance.new("Part")
	p.Size = size; p.Color = color; p.Material = Enum.Material.Neon
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = arrow
	return p
end
local shaft = bit(Vector3.new(0.35, 0.18, 2.2), GREEN)
local headL = bit(Vector3.new(0.35, 0.18, 1.3), GREEN)
local headR = bit(Vector3.new(0.35, 0.18, 1.3), GREEN)
local light = Instance.new("PointLight"); light.Color = GREEN; light.Range = 6; light.Brightness = 1; light.Parent = shaft
local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(150, 34); bb.StudsOffset = Vector3.new(0, 1.1, 0); bb.AlwaysOnTop = true; bb.Parent = shaft
local label = Instance.new("TextLabel"); label.Size = UDim2.fromScale(1, 1); label.BackgroundTransparency = 1; label.Font = Enum.Font.GothamBold
label.TextScaled = true; label.TextColor3 = Color3.fromRGB(190, 255, 200); label.Parent = bb
local ls = Instance.new("UIStroke"); ls.Thickness = 1.5; ls.Color = Color3.fromRGB(10, 40, 20); ls.Parent = label

local function have()
	local h = {}
	for id in string.gmatch(player:GetAttribute("LagannParts") or "", "[^,]+") do h[id] = true end
	return h
end
local function partPos(m)
	local core = m:FindFirstChild("Core", true)
	if core and core:IsA("BasePart") then return core.Position end
	return m:GetPivot().Position
end
-- Simon is down the stairs at the back of his mine: lead into the cave first, then to the stairs, then to him
local function routeToSimon(from)
	local simon = cave:FindFirstChild("Simon")
	local spot = simon and simon:FindFirstChild("HumanoidRootPart") or cave:FindFirstChild("SimonSpot")
	local sp = spot and spot.Position
	local mine = cave:FindFirstChild("SimonMine")
	local door, mouth = mine and mine:GetAttribute("Door"), mine and mine:GetAttribute("Mouth")
	if sp and door and mouth and from and from.Y > door.Y - 4 then
		if (from - door).Magnitude > 32 and (from - mouth).Magnitude > 6 then return mouth end
		return door
	end
	return sp
end
local function target(from)
	local got, best, bestD = have(), nil, math.huge
	for _, m in ipairs(partsFolder:GetChildren()) do
		if not got[tostring(m:GetAttribute("PartId"))] then
			local p = partPos(m)
			local d = (p - from).Magnitude
			if d < bestD then best, bestD = p, d end
		end
	end
	if best then return best, "Drill part" end
	return routeToSimon(from), "Simon"
end

local ORANGE = Color3.fromRGB(255, 150, 50)
local WHITE = Color3.fromRGB(255, 255, 255)
-- the white and orange arrows point straight at Simon himself (down in Simon's Hole)
local function simonPos(from)
	local simon = cave:FindFirstChild("Simon")
	local r = simon and simon:FindFirstChild("HumanoidRootPart")
	if r then return r.Position end
	local spot = cave:FindFirstChild("SimonSpot")
	return spot and spot.Position or routeToSimon(from)
end
local function paint(color)
	if shaft.Color == color then return end
	for _, p in ipairs({ shaft, headL, headR }) do p.Color = color end
	light.Color = color
end

local shown = false
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	local normalCam = cam.CameraType == Enum.CameraType.Custom
	-- rolled Atomic: a white arrow to Simon's hole until you next talk to him
	local atomic = root and normalCam and player:GetAttribute("AtomicArrow")
	-- quest 2 done (rolls + fish): point back to Simon to claim Gurren Lagann
	local gurrenDone = root and normalCam and player:GetAttribute("GurrenStarted") and not player:GetAttribute("GurrenUnlocked")
		and (player:GetAttribute("GurrenRolls") or 0) >= (player:GetAttribute("GurrenRollGoal") or 250)
		and (player:GetAttribute("GurrenFish") or 0) >= (player:GetAttribute("GurrenFishGoal") or 25)
	-- quest 3 done (rolls + fish): the same orange arrow, to claim Arc Gurren Lagann
	gurrenDone = gurrenDone or (root and normalCam and player:GetAttribute("ArcStarted") and not player:GetAttribute("ArcUnlocked")
		and (player:GetAttribute("ArcRolls") or 0) >= (player:GetAttribute("ArcRollGoal") or 750)
		and (player:GetAttribute("ArcFish") or 0) >= (player:GetAttribute("ArcFishGoal") or 50))
	local active = root and not player:GetAttribute("LagannUnlocked")
		and (player:GetAttribute("LagannStarted") or (player:GetAttribute("LagannParts") or "") ~= "")
		and normalCam
		and player:GetAttribute("Height") == "Atomic" -- (quest 1 only works while Atomic is equipped)
	local pos, what
	if atomic then
		pos, what = simonPos(root.Position), "Simon"
		paint(WHITE)
	elseif gurrenDone then
		pos, what = simonPos(root.Position), "Simon"
		paint(ORANGE)
	elseif active then
		pos, what = target(root.Position)
		paint(GREEN)
	end
	if not pos then
		if shown then arrow.Parent = nil; shown = false end
		return
	end
	local k = math.clamp(char:GetScale(), 0.6, 4)
	local flat = Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z)
	local dist = flat.Magnitude
	if dist < 1 then flat = root.CFrame.LookVector * Vector3.new(1, 0, 1); dist = 0 end
	local dir = flat.Unit
	local bob = math.sin(os.clock() * 4) * 0.25 * k
	local centre = root.Position + dir * (3.2 * k) + Vector3.new(0, 1.6 * k + bob, 0)
	local cf = CFrame.lookAt(centre, centre + dir)
	shaft.Size = Vector3.new(0.35, 0.18, 2.2) * k
	headL.Size = Vector3.new(0.35, 0.18, 1.3) * k; headR.Size = headL.Size
	shaft.CFrame = cf
	local tip = cf * CFrame.new(0, 0, -1.25 * k)
	headL.CFrame = tip * CFrame.Angles(0, math.rad(40), 0) * CFrame.new(0, 0, 0.55 * k)
	headR.CFrame = tip * CFrame.Angles(0, math.rad(-40), 0) * CFrame.new(0, 0, 0.55 * k)
	label.Text = what .. "  " .. math.floor(dist + 0.5) .. " studs"
	if not shown then arrow.Parent = workspace; shown = true end
end)

---------------------------------------------------------------- Simon's idle: every so often he adjusts his goggles
-- (on this screen only; the server sets his stance on the joints, see LagannQuest's POSE)
task.spawn(function()
	local r = math.rad
	local STANCE_LS = CFrame.Angles(r(5), 0, r(-12)) -- LeftShoulder / LeftElbow stance offsets in LagannQuest's POSE
	local STANCE_LE = CFrame.Angles(r(18), 0, 0)
	local REACH_LS = CFrame.Angles(r(120), r(-60), 0) -- hand up to the goggles on his forehead
	local REACH_LE = CFrame.Angles(r(80), 0, 0)
	local cycle = 0
	while true do
		local simon = cave:FindFirstChild("Simon")
		if not (simon and simon:GetAttribute("PoseReady")) then
			task.wait(2)
		else
			-- each joint is a Motor6D (pose = C0) or an AnimationConstraint (pose = its Attachment0's CFrame)
			local function joint(name)
				local j = simon:FindFirstChild(name, true)
				if j and j:IsA("Motor6D") then return j, "C0" end
				if j and j:IsA("AnimationConstraint") and j.Attachment0 then return j.Attachment0, "CFrame" end
				return nil
			end
			local ls, P = joint("LeftShoulder")
			local le = joint("LeftElbow")
			local nk = joint("Neck")
			if not (ls and le and nk) then task.wait(5) continue end
			local b1, b2, b3 = ls[P], le[P], nk[P]
			local function to(obj, ti, cf) TweenService:Create(obj, ti, { [P] = cf }):Play() end
			-- breathing: a slow sway of the chest and the drill arm (joints the goggle adjust doesn't use)
			local wj, rj = joint("Waist"), joint("RightShoulder")
			local wb, rb = wj and wj[P], rj and rj[P]
			local t0 = os.clock()
			local breath = game:GetService("RunService").RenderStepped:Connect(function()
				if not simon.Parent then return end
				local t = os.clock() - t0
				local s1 = math.sin(t * 1.7)
				if wj then wj[P] = wb * CFrame.Angles(r(1.6) * s1, 0, 0) end
				if rj then rj[P] = rb * CFrame.Angles(r(2.5) * math.sin(t * 1.7 + 0.6), 0, r(1) * s1) end
			end)
			simon.AncestryChanged:Connect(function() if not simon.Parent then breath:Disconnect() end end)
			local up1 = b1 * STANCE_LS:Inverse() * REACH_LS
			local up2 = b2 * STANCE_LE:Inverse() * REACH_LE
			while simon.Parent and ls.Parent do
				task.wait(math.random(60, 110) / 10)
				if not simon.Parent then break end
				cycle += 1
				-- only bother when someone (you) is close enough to see it
				local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if hrp and (hrp.Position - simon:GetPivot().Position).Magnitude < 90 then
					if cycle % 3 == 0 or not simon:GetAttribute("GoggleIdle") then
						-- look up hopefully a bit higher, then settle
						to(nk, TweenInfo.new(0.8, Enum.EasingStyle.Sine), b3 * CFrame.Angles(r(10), r(8), 0))
						task.wait(1.8)
						to(nk, TweenInfo.new(0.8, Enum.EasingStyle.Sine), b3)
					else
						local ti = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
						to(ls, ti, up1)
						to(le, ti, up2)
						to(nk, ti, b3 * CFrame.Angles(r(-12), 0, 0))
						task.wait(0.5)
						-- a little tug on the strap: wiggle twice
						for _, z in ipairs({ 6, -4, 5, 0 }) do
							to(ls, TweenInfo.new(0.12), up1 * CFrame.Angles(0, 0, r(z)))
							task.wait(0.13)
						end
						task.wait(0.25)
						local back = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
						to(ls, back, b1)
						to(le, back, b2)
						to(nk, back, b3)
					end
				end
			end
		end
	end
end)
