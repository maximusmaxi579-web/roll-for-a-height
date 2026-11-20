--[[ Admin chat commands for heights.
  /height <name> [player|me|all]   give a height (any height, bigger or smaller)
  /roll <name> [player|me|all]     the next roll lands on that height (with the real roll + cutscene)
  /jackpot [player|me|all]         play the Casino Box jackpot celebration (green aura + dance)
  /reset [player|me|all]           back to Average
  /heights                         list every height
  /cutscene <name>                 play a height's roll cutscene for yourself
  /give <height> [count] [player]  add heights to someone's storage (for crafting)
Player names can be partial ("max" matches "maxim123"). Height names can be partial too ("sky" = Skyscraper).
Only the game owner, the owner of the group that owns the game, the IDs below, and anyone in Studio can use them. ]]

local ADMIN_USER_IDS = {
	-- 123456789,   -- add extra admins' UserIds here
}

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local folder = ReplicatedStorage:WaitForChild("HeightRNG")
local Heights = require(folder:WaitForChild("Heights"))
local Notify = folder:WaitForChild("Notify")
local PlayCutscene = folder:WaitForChild("PlayCutscene")
local adminSet = script.Parent:WaitForChild("HeightRNGServer"):WaitForChild("AdminSetHeight")

local function isAdmin(player)
	if RunService:IsStudio() then return true end
	if table.find(ADMIN_USER_IDS, player.UserId) then return true end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	else
		local ok, rank = pcall(function() return player:GetRankInGroup(game.CreatorId) end)
		return ok and rank == 255
	end
end

local function findHeight(text)
	if not text or text == "" then return nil end
	text = text:lower()
	for _, h in ipairs(Heights.List) do if h.Name:lower() == text then return h end end
	for _, h in ipairs(Heights.List) do if h.Name:lower():sub(1, #text) == text then return h end end
	return nil
end

local function findTargets(caller, text)
	if not text or text == "" or text:lower() == "me" then return { caller } end
	text = text:lower()
	if text == "all" then return Players:GetPlayers() end
	if text == "others" then
		local t = {}
		for _, p in ipairs(Players:GetPlayers()) do if p ~= caller then table.insert(t, p) end end
		return t
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Name:lower():sub(1, #text) == text or p.DisplayName:lower():sub(1, #text) == text then return { p } end
	end
	return {}
end

local function say(player, msg) Notify:FireClient(player, msg) end

local function names(list)
	local t = {}
	for _, p in ipairs(list) do table.insert(t, p.DisplayName) end
	return table.concat(t, ", ")
end

local handlers = {}

handlers.height = function(player, args)
	local h = findHeight(args[1])
	if not h then say(player, "Unknown height. Type /heights to see them all.") return end
	local targets = findTargets(player, args[2])
	if #targets == 0 then say(player, "No player matches '" .. tostring(args[2]) .. "'.") return end
	for _, p in ipairs(targets) do adminSet:Invoke(p, h.Name) end
	say(player, string.format("Gave %s to %s.", h.Name, names(targets)))
end

handlers.roll = function(player, args)
	local h = findHeight(args[1])
	if not h then say(player, "Unknown height. Type /heights to see them all.") return end
	local targets = findTargets(player, args[2])
	if #targets == 0 then say(player, "No player matches '" .. tostring(args[2]) .. "'.") return end
	local force = script.Parent:WaitForChild("HeightRNGServer"):WaitForChild("AdminForceRoll")
	for _, p in ipairs(targets) do force:Invoke(p, h.Name) end
	say(player, string.format("Next roll for %s will be %s. Press Roll!", names(targets), h.Name))
end

handlers.jackpot = function(player, args)
	local targets = findTargets(player, args[1])
	if #targets == 0 then say(player, "No player matches '" .. tostring(args[1]) .. "'.") return end
	local fn = script.Parent:WaitForChild("HeightRNGServer"):WaitForChild("AdminJackpot")
	for _, p in ipairs(targets) do fn:Invoke(p) end
	say(player, "JACKPOT for " .. names(targets) .. "!")
end

handlers.reset = function(player, args)
	local targets = findTargets(player, args[1])
	if #targets == 0 then say(player, "No player matches '" .. tostring(args[1]) .. "'.") return end
	for _, p in ipairs(targets) do adminSet:Invoke(p, Heights.List[1].Name) end
	say(player, "Reset " .. names(targets) .. " to " .. Heights.List[1].Name .. ".")
end

handlers.heights = function(player)
	local lines = {}
	for _, h in ipairs(Heights.List) do
		table.insert(lines, string.format("%s (%s, %s)", h.Name, Heights.FormatChance(h.Chance), Heights.Format(h.Scale)))
	end
	say(player, "Heights: " .. table.concat(lines, " | "))
end

handlers.give = function(player, args)
	-- /give <height> [count] [player|me|all]   adds heights to storage (for crafting gear)
	local h = findHeight(args[1])
	if not h then say(player, "Unknown height. Type /heights to see them all.") return end
	local count = tonumber(args[2]) or 1
	local targets = findTargets(player, args[3])
	local giver = script.Parent:WaitForChild("HeightRNGServer"):WaitForChild("AdminGiveHeights")
	for _, p in ipairs(targets) do giver:Invoke(p, h.Name, count) end
	say(player, string.format("Gave %dx %s to %s's storage.", count, h.Name, names(targets)))
end

handlers.cutscene = function(player, args)
	local h = findHeight(args[1])
	if not h then say(player, "Unknown height. Type /heights to see them all.") return end
	PlayCutscene:FireClient(player, h.Name)
end

local function run(player, text)
	if not isAdmin(player) then return end
	local words = {}
	for w in text:gmatch("%S+") do table.insert(words, w) end
	local cmd = table.remove(words, 1)
	cmd = cmd and cmd:lower():gsub("^/", "")
	local fn = handlers[cmd]
	if fn then fn(player, words) end
end

-- register the slash commands with the chat
for name in pairs(handlers) do
	local c = Instance.new("TextChatCommand")
	c.Name = "HeightCmd_" .. name
	c.PrimaryAlias = "/" .. name
	c.Triggered:Connect(function(source, text)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player then run(player, text) end
	end)
	c.Parent = TextChatService
end
