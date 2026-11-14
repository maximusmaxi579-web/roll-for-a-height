-- Global "MOST ROLLED" leaderboard (OrderedDataStore). Falls back to this server's players when DataStores are unavailable (e.g. Studio).
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local REFRESH = 60
local board = workspace:WaitForChild("Lobby"):WaitForChild("MostRolledBoard")
local gui = board:WaitForChild("Screen"):WaitForChild("BoardGui")
local rowsFrame = gui:WaitForChild("Rows")
local refreshLabel = gui:WaitForChild("Refresh")

local ods
pcall(function() ods = DataStoreService:GetOrderedDataStore("MostRolled_v1") end)

local nameCache = {}
local function nameOf(userId)
	if nameCache[userId] then return nameCache[userId] end
	local p = Players:GetPlayerByUserId(userId)
	if p then nameCache[userId] = p.Name return p.Name end
	local ok, n = pcall(function() return Players:GetNameFromUserIdAsync(userId) end)
	nameCache[userId] = ok and n or ("User" .. userId)
	return nameCache[userId]
end

local function short(n)
	n = tonumber(n) or 0
	local units = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	for _, u in ipairs(units) do
		if n >= u[1] then
			local v = n / u[1]
			return (v >= 100 and string.format("%d", v) or string.format("%.1f", v):gsub("%.0$", "")) .. u[2]
		end
	end
	return tostring(math.floor(n))
end

local function save(player)
	local rolls = player:GetAttribute("Rolls")
	if ods and rolls and rolls > 0 then
		pcall(function() ods:SetAsync(tostring(player.UserId), rolls) end)
	end
end

local function fetch()
	-- global top 10
	if ods then
		local ok, page = pcall(function() return ods:GetSortedAsync(false, 10):GetCurrentPage() end)
		if ok and page then
			local list = {}
			for _, e in ipairs(page) do table.insert(list, { id = tonumber(e.key), value = e.value }) end
			return list
		end
	end
	-- fallback: players in this server
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		table.insert(list, { id = p.UserId, value = p:GetAttribute("Rolls") or 0 })
	end
	table.sort(list, function(a, b) return a.value > b.value end)
	return list
end

local function render(list)
	for i = 1, 10 do
		local row = rowsFrame:FindFirstChild("Row" .. i)
		local e = list[i]
		if row then
			row.Name_.Text = e and nameOf(e.id) or "---"
			row.Value.Text = e and short(e.value) or ""
		end
	end
end

-- the "Name" label is called Name, which clashes with Instance.Name, so give it an alias
for i = 1, 10 do
	local row = rowsFrame:FindFirstChild("Row" .. i)
	local n = row and row:FindFirstChild("Name")
	if n then n.Name = "Name_" end
end

Players.PlayerRemoving:Connect(save)
Players.PlayerAdded:Connect(function()
	task.delay(4, function() render(fetch()) end) -- show newcomers without waiting for the next refresh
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
