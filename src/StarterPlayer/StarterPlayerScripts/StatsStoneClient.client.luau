-- The stats stone next to the leaderboards (Workspace.Lobby.StatsStone). Everyone sees their OWN stats on it:
-- this script fills the stone's SurfaceGui on your screen only.
--   Your stats:   Rolls, Luck (gear x jackpot), Play Time (all visits), Rarest RNG (best "1 in N" found),
--                 Collected Stat (all the "1 in N" of every height you've found, added up)
--   Server stats: Session Time (how long this server has been running)
-- Data comes from LocalPlayer attributes set by HeightRNGServer: Rolls, Luck, PlayTimeBase, JoinedAt, Rarest, Collected.
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local stone = workspace:WaitForChild("Lobby"):WaitForChild("StatsStone", 30)
if not stone then return end
local gui = stone:WaitForChild("Slab"):WaitForChild("Stats")

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local YELLOW = Color3.fromRGB(255, 226, 92)
local WHITE = Color3.new(1, 1, 1)

for _, c in ipairs(gui:GetChildren()) do c:Destroy() end
local list = Instance.new("Frame")
list.Size = UDim2.fromScale(1, 1); list.BackgroundTransparency = 1; list.Parent = gui
local layout = Instance.new("UIListLayout")
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center; layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 2); layout.Parent = list
local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 26); pad.Parent = list

local order = 0
local function label(text, size, height)
	order += 1
	local t = Instance.new("TextLabel")
	t.LayoutOrder = order; t.Size = UDim2.new(1, -40, 0, height or size + 6); t.BackgroundTransparency = 1
	t.FontFace = FONT; t.TextSize = size; t.TextColor3 = YELLOW; t.Text = text
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.fromRGB(20, 18, 10); st.Parent = t
	t.Parent = list
	return t
end
local function line()
	order += 1
	local f = Instance.new("Frame")
	f.LayoutOrder = order; f.Size = UDim2.new(0.82, 0, 0, 3); f.BackgroundColor3 = WHITE; f.BorderSizePixel = 0
	local g = Instance.new("UIGradient") -- fades out at both ends, like a chalk line
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = f
	f.Parent = list
end
local function gap(h)
	order += 1
	local f = Instance.new("Frame"); f.LayoutOrder = order; f.Size = UDim2.new(1, 0, 0, h); f.BackgroundTransparency = 1; f.Parent = list
end

label("Your stats", 46, 54)
line()
local rolls = label("", 34)
local luck = label("", 34)
local play = label("", 34)
local rarest = label("", 34)
local collected = label("", 34)
gap(26)
label("Server stats", 46, 54)
line()
local session = label("", 34)

local function commas(n)
	local s = tostring(math.floor(tonumber(n) or 0))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then out = out:sub(2) end
	return out
end
local function duration(sec)
	sec = math.max(0, math.floor(sec))
	return string.format("%02dd %02dh %02dm %02ds", sec // 86400, (sec % 86400) // 3600, (sec % 3600) // 60, sec % 60)
end
local function luckText(l)
	l = tonumber(l) or 1
	if l == math.floor(l) then return tostring(l) end
	return (string.format("%.2f", l):gsub("0+$", ""))
end

while true do
	local base = player:GetAttribute("PlayTimeBase") or 0
	local joined = player:GetAttribute("JoinedAt") or workspace:GetServerTimeNow()
	rolls.Text = "Rolls : " .. commas(player:GetAttribute("Rolls") or 0)
	luck.Text = "Luck : " .. luckText(player:GetAttribute("Luck") or 1)
	play.Text = "Play Time : " .. duration(base + workspace:GetServerTimeNow() - joined)
	rarest.Text = "Rarest RNG : " .. commas(player:GetAttribute("Rarest") or 2)
	collected.Text = "Collected Stat : " .. commas(player:GetAttribute("Collected") or 2)
	session.Text = "Session Time : " .. duration(workspace.DistributedGameTime)
	task.wait(1)
end
