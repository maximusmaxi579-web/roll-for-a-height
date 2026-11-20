-- Rocket button for very tall players.
-- Normal-sized players use the rocket's own ProximityPrompt. Giants stand so far from the door
-- that the prompt is unreliable and hidden behind their body, so instead they get a big
-- on-screen "Fly to the Moon" / "Return" button (or E) whenever they are near a rocket.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local RequestTrip = ReplicatedStorage:WaitForChild("MoonTravel"):WaitForChild("RequestTrip")
-- the Lobby and the Moon are far apart, so with streaming only one rocket is loaded at a time:
-- look them up every check instead of waiting for both
local function find(path)
	local o = workspace
	for _, n in ipairs(path) do o = o and o:FindFirstChild(n) end
	return o
end
local LOBBY_PART = { "Lobby", "Rocket", "PromptPart" }
local MOON_PART = { "Moon", "ReturnRocket", "PromptPart" }

local TALL = 12 -- character height (studs) from which the big button takes over
local NEXT_TO = 30 -- how close (studs from the rocket's middle, plus half your width) you must stand
local BTN = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local INK = Color3.fromRGB(15, 15, 18)

local gui = Instance.new("ScreenGui")
gui.Name = "RocketButtonUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 30; gui.IgnoreGuiInset = true
-- looks like the island's other "E" prompts (the Fish button): a dark rounded box, a white "E" key, a small grey
-- line saying what it's for, and the action in white
local button = Instance.new("TextButton")
button.Name = "TripButton"; button.AnchorPoint = Vector2.new(0.5, 1); button.Position = UDim2.new(0.5, 0, 1, -110)
button.Size = UDim2.fromOffset(190, 44); button.BackgroundColor3 = Color3.fromRGB(20, 22, 28); button.BackgroundTransparency = 0.25; button.BorderSizePixel = 0
button.Text = ""; button.AutoButtonColor = true; button.Visible = false; button.Parent = gui
local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 8); corner.Parent = button
local key = Instance.new("TextLabel")
key.AnchorPoint = Vector2.new(0, 0.5); key.Position = UDim2.new(0, 8, 0.5, 0); key.Size = UDim2.fromOffset(30, 30)
key.BackgroundColor3 = Color3.new(1, 1, 1); key.BackgroundTransparency = 0.05; key.Text = "E"; key.TextColor3 = Color3.fromRGB(20, 22, 28); key.FontFace = BTN; key.TextSize = 18; key.Parent = button
local keyCorner = Instance.new("UICorner"); keyCorner.CornerRadius = UDim.new(0, 6); keyCorner.Parent = key
local objectLabel = Instance.new("TextLabel")
objectLabel.Name = "Object"; objectLabel.Position = UDim2.fromOffset(46, 4); objectLabel.Size = UDim2.new(1, -52, 0, 16); objectLabel.BackgroundTransparency = 1
objectLabel.Text = "Rocket"; objectLabel.TextColor3 = Color3.fromRGB(170, 176, 190); objectLabel.FontFace = BTN; objectLabel.TextSize = 13
objectLabel.TextXAlignment = Enum.TextXAlignment.Left; objectLabel.Parent = button
local label = Instance.new("TextLabel")
label.Position = UDim2.fromOffset(46, 18); label.Size = UDim2.new(1, -52, 0, 22); label.BackgroundTransparency = 1
label.Text = "Fly to the Moon"; label.TextColor3 = Color3.new(1, 1, 1); label.FontFace = BTN; label.TextSize = 20
label.TextXAlignment = Enum.TextXAlignment.Left; label.Parent = button
-- "too short" notice when the rocket refuses you (the server checks the 30 ft rule)
local notice = Instance.new("TextLabel")
notice.Name = "TripNotice"; notice.AnchorPoint = Vector2.new(0.5, 1); notice.Position = UDim2.new(0.5, 0, 1, -160)
notice.Size = UDim2.fromOffset(420, 40); notice.BackgroundColor3 = Color3.fromRGB(25, 20, 24); notice.BackgroundTransparency = 0.15
notice.TextColor3 = Color3.fromRGB(255, 225, 120); notice.FontFace = BTN; notice.TextSize = 16; notice.TextWrapped = true
notice.Visible = false; notice.Parent = gui
local noticeCorner = Instance.new("UICorner"); noticeCorner.CornerRadius = UDim.new(0, 8); noticeCorner.Parent = notice
local noticeStroke = Instance.new("UIStroke"); noticeStroke.Color = Color3.fromRGB(255, 200, 60); noticeStroke.Thickness = 1.5; noticeStroke.Parent = notice
local noticeToken = 0
ReplicatedStorage.MoonTravel:WaitForChild("TripDenied").OnClientEvent:Connect(function(msg)
	noticeToken += 1
	local mine = noticeToken
	notice.Text = msg; notice.Visible = true
	task.delay(3.5, function() if noticeToken == mine then notice.Visible = false end end)
end)
gui.Parent = player:WaitForChild("PlayerGui")

local rollUI = player.PlayerGui:WaitForChild("HeightRollUI")
local cut = rollUI:WaitForChild("Cutscene")

-- the same big button also opens the gear shop for tall players (its own prompt is out of their reach)
local RequestShop = ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("RequestShop")
local SHOP = { "Lobby", "GearShop" }
local SHOP_NEAR = 16 -- studs from the shop's middle, plus half your width (you must be right at the counter)

local action = "trip" -- what the button does right now: "trip" or "shop"
local toMoonNext = true
local cooldown = 0
local function activate()
	if not button.Visible or os.clock() < cooldown then return end
	cooldown = os.clock() + (action == "shop" and 1 or 3)
	button.Visible = false
	if action == "shop" then RequestShop:FireServer() else RequestTrip:FireServer(toMoonNext) end
end
button.Activated:Connect(activate)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.E then activate() end
end)

while true do
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local height = 5
	if char and char.Parent then
		local ok, size = pcall(function() return char:GetExtentsSize() end)
		if ok then height = size.Y end
	end
	local tall = height > TALL
	-- giants use the big button, so the small prompt is switched off on their screen only
	for _, path in ipairs({ LOBBY_PART, MOON_PART }) do
		local part = find(path)
		local prompt = part and part:FindFirstChildOfClass("ProximityPrompt")
		if prompt then prompt.Enabled = not tall end
	end
	local shop = find(SHOP)
	local shopPrompt = shop and shop:FindFirstChild("ShopPrompt", true)
	if shopPrompt then shopPrompt.Enabled = not tall end

	local show = false
	if tall and hrp and rollUI.Enabled and not cut.Visible and os.clock() >= cooldown then
		local onMoon = player:GetAttribute("OnMoon") == true
		local part = find(onMoon and MOON_PART or LOBBY_PART)
		local rocket = part and part.Parent
		-- right next to the rocket: within the launch pad (+ a few studs), measured flat from the rocket, allowing for your width
		local near = false
		if rocket and rocket:IsA("Model") then
			local axis = rocket:GetPivot().Position
			local flat = Vector3.new(hrp.Position.X - axis.X, 0, hrp.Position.Z - axis.Z).Magnitude
			local ok, ext = pcall(function() return char:GetExtentsSize() end)
			local halfWidth = ok and math.max(ext.X, ext.Z) / 2 or 2
			near = flat <= NEXT_TO + halfWidth
		end
		if near then
			show = true
			action = "trip"
			toMoonNext = not onMoon
			label.Text = onMoon and "Return to Sky Islands" or "Fly to the Moon"
			objectLabel.Text = "Rocket"
			button.Size = UDim2.fromOffset(onMoon and 236 or 190, 44)
		elseif not onMoon and shop then
			local c = shop:GetPivot().Position
			local flat = Vector3.new(hrp.Position.X - c.X, 0, hrp.Position.Z - c.Z).Magnitude
			local ok, ext = pcall(function() return char:GetExtentsSize() end)
			local halfWidth = ok and math.max(ext.X, ext.Z) / 2 or 2
			if flat <= SHOP_NEAR + halfWidth then
				show = true
				action = "shop"
				label.Text = "Open Workshop"
				objectLabel.Text = "Max"
				button.Size = UDim2.fromOffset(190, 44)
			end
		end
	end
	button.Visible = show
	task.wait(0.2)
end
