--[[ Aura reveal: a short 4-second reveal that plays right before the cutscene of Giant and every rarer height.
  It's tinted with the height's name colour.
  0.0 s  the screen is completely black, and stays black for about a second
  1.0 s  a soft, deep glow in the height's colour creeps in round the edges, leaving a dark oval in the middle
  ~2.7 s the glow grows brighter and spreads inward, then bursts into a bright flash of that colour
  then   the flash fades smoothly away to show your character, standing still, framed from the front
  4.0 s  your camera and controls come back, and the height's own cutscene starts
  Only your screen; nobody else's camera is touched. Settings are in CONFIG below.
  Used by HeightRollUI.RollClient: require(script.AuraReveal).play(h, helpers) ]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local CONFIG = {
	MinChance = 250, -- every height this rare or rarer (1 in 250+) plays it, right before its own cutscene
	Heights = {}, -- extra heights that play it too
	Commons = false, -- also the common heights (the ones without a cutscene of their own)
	Skip = { Tall = true, Lanky = true, Big = true, Huge = true, Towering = true }, -- common heights that don't play it
	SkipOnQuickRoll = true, -- with Quick Roll on, the common heights skip it
	UseNameColour = true, -- tint the glow and flash with the height's name colour (false = the blue and cyan below)
	Times = {
		Black = 1.0, -- seconds of pure black at the start
		Flash = 2.7, -- the moment of the cyan flash
		Total = 4.0, -- the whole reveal
	},
	Colors = { -- used when UseNameColour is false
		Deep = Color3.fromRGB(8, 26, 105), -- the soft deep-blue edge glow
		Bright = Color3.fromRGB(30, 120, 255), -- the glow as it builds
		Cyan = Color3.fromRGB(150, 245, 255), -- the flash
	},
	CameraFov = 50,
	CameraDistance = 1.5, -- in body heights, in front of the character
	ReducedMotionFlash = 0.45, -- with Reduced motion on, the flash only reaches this much (0 = full, 1 = none)
	Sounds = true, -- a low rumble as the glow builds, a whoosh into the flash and a soft hit on it
}

local AuraReveal = {}
AuraReveal.CONFIG = CONFIG

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local function ease(u) u = math.clamp(u, 0, 1); return u * u * (3 - 2 * u) end

local Heights = require(game:GetService("ReplicatedStorage"):WaitForChild("HeightRNG"):WaitForChild("Heights"))
function AuraReveal.shouldPlay(h, quickRoll)
	if not h then return false end
	if CONFIG.Heights[h.Name] then return true end
	if h.Chance >= (CONFIG.MinChance or 250) then return true end
	if CONFIG.Skip[h.Name] then return false end
	if CONFIG.Commons and h.Chance < (Heights.CutsceneAt or 250) then return not (quickRoll and CONFIG.SkipOnQuickRoll) end
	return false
end

-- the glow, its brightest point and the flash, from the height's name colour
local function coloursFor(h)
	if not (CONFIG.UseNameColour and h and h.Color) then return CONFIG.Colors.Deep, CONFIG.Colors.Bright, CONFIG.Colors.Cyan end
	local c = h.Color
	return Color3.new(c.R * 0.3, c.G * 0.3, c.B * 0.3), c, c:Lerp(Color3.new(1, 1, 1), 0.55)
end

function AuraReveal.play(h, X)
	local player = Players.LocalPlayer
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not (hrp and hum and camera) then return false end
	local reduced = player:GetAttribute("ReducedMotion") == true
	local T = CONFIG.Times
	local DEEP, BRIGHT, FLASH = coloursFor(h)

	-- the screen: black base, a blue edge glow, a soft dark oval in the middle (nested ovals, darkest in the centre),
	-- and the cyan flash on top
	local gui = new("ScreenGui", { Name = "AuraReveal", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 450,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 1 }, gui)
	local glow = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = DEEP, BackgroundTransparency = 1,
		BorderSizePixel = 0, ZIndex = 2 }, gui)
	local hole = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1, ZIndex = 3 }, gui)
	local rings = {}
	local N = 8
	for i = 1, N do
		local u = (i - 1) / (N - 1) -- 0 = outermost, 1 = innermost
		local s = 1.25 - 0.75 * u
		local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(s * 0.78, s * 0.95),
			BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3 + i }, hole)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
		rings[i] = { frame = f, base = 0.92 - 0.92 * u ^ 0.7 } -- outer rings faint, inner ones solid
	end
	local cyan = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = FLASH, BackgroundTransparency = 1,
		BorderSizePixel = 0, ZIndex = 20 }, gui)

	-- hold the character and frame it from the front (set up under the black, so you never see the cut)
	local wasAnchored = hrp.Anchored
	hrp.Anchored = true -- (your character stays put while you watch; nobody else is affected)
	local oldType, oldSubject, oldFov = camera.CameraType, camera.CameraSubject, camera.FieldOfView
	local oldCF, oldFocus = camera.CFrame, camera.Focus -- (put back exactly, so the game camera carries on from where it was)
	local barWas, curWas = X and X.bar and X.bar.Visible, X and X.cur and X.cur.Visible
	if X and X.bar then X.bar.Visible = false end
	if X and X.cur then X.cur.Visible = false end
	local H = 5
	pcall(function()
		local cf, size = char:GetBoundingBox()
		H = size.Y
	end)
	local function shot()
		local look = hrp.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
		flat = flat.Unit
		local centre = hrp.Position + Vector3.new(0, H * 0.08, 0)
		return CFrame.lookAt(centre + flat * H * CONFIG.CameraDistance + Vector3.new(0, H * 0.12, 0), centre)
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = CONFIG.CameraFov
	camera.CFrame = shot()

	local sounds = {}
	local function snd(name, vol, pitch)
		if CONFIG.Sounds and X and X.sfx then
			local s = X.sfx(name, vol, pitch)
			if s then table.insert(sounds, s) end
		end
	end

	local finished = false
	local died = hum.Died:Connect(function() finished = true end)
	local t0 = os.clock()
	local playedRumble, playedWhoosh, playedHit = false, false, false
	while not finished do
		local t = os.clock() - t0
		if t >= T.Total or not char.Parent then break end
		camera.CFrame = shot() -- (stationary: it only follows if the character is nudged)
		if t < T.Black then
			-- pure black
		elseif t < T.Flash then
			local u = (t - T.Black) / (T.Flash - T.Black) -- 0 .. 1 while the glow builds
			local e = ease(u)
			glow.BackgroundColor3 = DEEP:Lerp(BRIGHT, e ^ 2)
			glow.BackgroundTransparency = 1 - (0.25 + 0.7 * e) * math.min(1, u * 2) -- soft at first, then strong (over the black)
			-- the dark oval shrinks as the glow spreads inward, and fades out in the last moment
			local shrink = 1 - 0.55 * e
			hole.Size = UDim2.fromScale(shrink, shrink)
			local fade = math.clamp((u - 0.82) / 0.18, 0, 1)
			for _, r in ipairs(rings) do r.frame.BackgroundTransparency = r.base + (1 - r.base) * fade end
			-- the flash rises in the last ~0.15 s
			local f = math.clamp((t - (T.Flash - 0.15)) / 0.15, 0, 1)
			cyan.BackgroundTransparency = 1 - f * (reduced and (1 - CONFIG.ReducedMotionFlash) or 1)
			if not playedRumble then playedRumble = true; snd("rumble", 0.35, 0.8) end
			if not playedWhoosh and t >= T.Flash - 0.45 then playedWhoosh = true; snd("whoosh", 0.55, 0.85) end
		else
			-- the flash: everything behind it is cleared, then it fades smoothly to show the character
			if not playedHit then
				playedHit = true; snd("hit", 0.4, 0.7)
				black.Visible = false; glow.Visible = false; hole.Visible = false
			end
			local u = (t - T.Flash) / (T.Total - T.Flash)
			local peak = reduced and CONFIG.ReducedMotionFlash or 0
			cyan.BackgroundTransparency = peak + (1 - peak) * (1 - (1 - u) ^ 2.2)
		end
		RunService.RenderStepped:Wait()
	end

	-- put everything back
	died:Disconnect()
	gui:Destroy()
	camera.CFrame = oldCF; camera.Focus = oldFocus
	camera.CameraType = oldType
	camera.CameraSubject = oldSubject or hum
	camera.FieldOfView = oldFov
	if hrp.Parent then hrp.Anchored = wasAnchored end
	if X and X.bar then X.bar.Visible = barWas end
	if X and X.cur then X.cur.Visible = curWas end
	for _, s in ipairs(sounds) do if s.Parent then TweenService:Create(s, TweenInfo.new(0.4), { Volume = 0 }):Play() end end
	return true
end

return AuraReveal
