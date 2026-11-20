-- Calm background music. A shuffled playlist of relaxing tracks (free, licensed Roblox audio from the
-- DistroKid Official catalogue) plays quietly in the lobby, with a dreamier space track on the Moon.
-- It starts after the loading screen, fades out while a rare-height cutscene plays (those have their own
-- sounds) and fades back in after. Settings > Music turns it on/off (LocalPlayer attribute "MusicOn").
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local VOLUME = 0.22
local FADE = 1.5

local LOBBY = {
	100533074982195, -- Soft Dream Horizon
	116819744763635, -- Velvet Sky Harmony
	116132967223849, -- Whispering Shores
	115907387271753, -- Winds of Stillness
	127020790013403, -- Calm Healing Vibes
}
local MOON = {
	106345640140355, -- Soothing Cosmic Drift
	130211851880263, -- The Space Between Moments
}

local group = Instance.new("SoundGroup")
group.Name = "Music"
group.Volume = 1
group.Parent = SoundService

local music = Instance.new("Sound")
music.Name = "BackgroundMusic"
music.SoundGroup = group
music.Volume = 0
music.Looped = false
music.Parent = SoundService

if player:GetAttribute("MusicOn") == nil then player:SetAttribute("MusicOn", true) end

local function shuffled(list)
	local t = table.clone(list)
	for i = #t, 2, -1 do
		local j = math.random(i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

local queue, queueFor, lastId = {}, nil, nil
local function nextTrack(list)
	if queueFor ~= list or #queue == 0 then
		queue = shuffled(list); queueFor = list
		if #queue > 1 and queue[#queue] == lastId then queue[1], queue[#queue] = queue[#queue], queue[1] end
	end
	lastId = table.remove(queue)
	return lastId
end

local function onMoon() return player:GetAttribute("OnMoon") == true end

local function inCutscene()
	local rollUI = player.PlayerGui:FindFirstChild("HeightRollUI")
	local cut = rollUI and rollUI:FindFirstChild("Cutscene")
	return cut ~= nil and cut.Visible
end

local function wanted()
	return player:GetAttribute("MusicOn") ~= false and player:GetAttribute("LoadingScreenDone") == true and not inCutscene()
end

local fadeTween
local function fadeTo(v, t)
	if fadeTween then fadeTween:Cancel() end
	fadeTween = TweenService:Create(music, TweenInfo.new(t or FADE), { Volume = v })
	fadeTween:Play()
	return fadeTween
end

local currentList
local function play(list)
	currentList = list
	music.SoundId = "rbxassetid://" .. nextTrack(list)
	music.TimePosition = 0
	music.Volume = 0
	music:Play()
	if wanted() then fadeTo(VOLUME) end
end

-- swap to the other playlist (with a fade) when you go to / come back from the Moon
local function switchList()
	local list = onMoon() and MOON or LOBBY
	if list == currentList then return end
	if music.IsPlaying and music.Volume > 0.01 then
		local tw = fadeTo(0, 1)
		tw.Completed:Wait()
	end
	play(list)
end

local function refresh()
	if wanted() then
		if not music.IsPlaying then music:Resume() end
		fadeTo(VOLUME)
	else
		fadeTo(0, 0.6)
	end
end

music.Ended:Connect(function()
	task.wait(2) -- a short breath between tracks
	play(onMoon() and MOON or LOBBY)
end)

player:GetAttributeChangedSignal("MusicOn"):Connect(refresh)
player:GetAttributeChangedSignal("OnMoon"):Connect(function() task.spawn(switchList) end)
task.spawn(function()
	local rollUI = player:WaitForChild("PlayerGui"):WaitForChild("HeightRollUI")
	rollUI:WaitForChild("Cutscene"):GetPropertyChangedSignal("Visible"):Connect(refresh)
end)

-- start once the loading screen is gone
local waited = 0
while not player:GetAttribute("LoadingScreenDone") and waited < 45 do waited += task.wait(0.2) end
player:SetAttribute("LoadingScreenDone", true)
play(onMoon() and MOON or LOBBY)
