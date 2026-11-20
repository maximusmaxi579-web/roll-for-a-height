-- Global "TALLEST PERSON" leaderboard: ranks players by their equipped height (rarest = tallest).
-- Falls back to this server's players when DataStores are unavailable (e.g. Studio).
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Heights = require(ReplicatedStorage:WaitForChild("HeightRNG"):WaitForChild("Heights"))

local REFRESH = 60
local board = workspace:WaitForChild("Lobby"):WaitForChild("TallestBoard")
local gui = board:WaitForChild("Screen"):WaitForChild("BoardGui")
local rowsFrame = gui:WaitForChild("Rows")
local refreshLabel = gui:WaitForChild("Refresh")

local ods
pcall(function() ods = DataStoreService:GetOrderedDataStore("Tallest_v2") end)

local nameCache = {}
local function nameOf(userId)
	if nameCache[userId] then return nameCache[userId] end
	local p = Players:GetPlayerByUserId(userId)
	if p then nameCache[userId] = p.Name return p.Name end
	local ok, n = pcall(function() return Players:GetNameFromUserIdAsync(userId) end)
	nameCache[userId] = ok and n or ("User" .. userId)
	return nameCache[userId]
end

-- ranked by real height (scale x 1000), not by rarity
local function heightIndex(player)
	local h = Heights.ByName[player:GetAttribute("Height") or ""] or Heights.List[1]
	return math.floor(h.Scale * 1000 + 0.5)
end
-- older saves stored the list position; this is the list as it was then (new heights such as Zeus were added later)
local LEGACY_ORDER = { "Average", "Tall", "Lanky", "Big", "Huge", "Towering", "Giant", "Mega", "Titan", "Behemoth",
	"Colossal", "Goliath", "Hercules", "Skyscraper", "Atomic" }
local function heightFromValue(v)
	v = tonumber(v) or 0
	if v < 100 then return Heights.ByName[LEGACY_ORDER[math.clamp(math.floor(v), 1, #LEGACY_ORDER)]] or Heights.List[1] end
	local best, bestDiff = nil, math.huge
	for _, h in ipairs(Heights.List) do
		local d = math.abs(h.Scale * 1000 - v)
		if d < bestDiff then best, bestDiff = h, d end
	end
	return best
end

local function save(player)
	if ods then
		local idx = heightIndex(player)
		pcall(function() ods:SetAsync(tostring(player.UserId), idx) end)
	end
end

local function fetch()
	if ods then
		local ok, page = pcall(function() return ods:GetSortedAsync(false, 10):GetCurrentPage() end)
		if ok and page then
			local list = {}
			for _, e in ipairs(page) do table.insert(list, { id = tonumber(e.key), value = e.value }) end
			return list
		end
	end
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do table.insert(list, { id = p.UserId, value = heightIndex(p) }) end
	table.sort(list, function(a, b) return a.value > b.value end)
	return list
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)) })

local function render(list)
	for i = 1, 10 do
		local row = rowsFrame:FindFirstChild("Row" .. i)
		local e = list[i]
		if row then
			row.Name_.Text = e and nameOf(e.id) or "---"
			local h = e and heightFromValue(e.value)
			row.Value.Text = h and Heights.Format(h.Scale) or ""
			row.Value.TextColor3 = h and (h.Rainbow and Color3.new(1, 1, 1) or h.Color) or Color3.new(1, 1, 1)
			local g = row.Value:FindFirstChild("Rainbow")
			if h and h.Rainbow and not g then
				g = Instance.new("UIGradient"); g.Name = "Rainbow"; g.Color = RAINBOW; g.Parent = row.Value
			elseif not (h and h.Rainbow) and g then
				g:Destroy()
			end
		end
	end
end

Players.PlayerRemoving:Connect(save)
Players.PlayerAdded:Connect(function(player)
	task.delay(4, function() render(fetch()) end)
	-- re-save and refresh soon after someone changes height
	local pending = false
	player:GetAttributeChangedSignal("Height"):Connect(function()
		if pending then return end
		pending = true
		task.delay(2, function()
			pending = false
			save(player)
			render(fetch())
		end)
	end)
end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do save(p) end
end)

while true do
	for _, p in ipairs(Players:GetPlayers()) do save(p) end
	render(fetch())
	for left = REFRESH, 1, -1 do
		refreshLabel.Text = "Refresh in " .. left .. "s"
		task.wait(1)
	end
end
