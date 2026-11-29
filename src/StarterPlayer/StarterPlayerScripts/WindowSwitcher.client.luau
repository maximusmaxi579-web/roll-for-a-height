-- Switching windows: when you open a window, any other open window disappears straight away, and the one you just
-- opened rises up into place slowly and smoothly while it fades in.
-- Windows: Inventory, Heights, Settings (their Panel frames). Collections, the Fishing window and Max's shop also close
-- the others when they open, but aren't animated here (they have their own camera / rod handling).
-- The rise uses a CanvasGroup around the window (so everything in it fades together); afterwards the window is put
-- back exactly where it was.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local WINDOWS = {
	{ gui = "InventoryUI", frame = "Panel", animate = true },
	{ gui = "HeightsUI", frame = "Panel", animate = true },
	{ gui = "SettingsUI", frame = "Panel", animate = true },
	{ gui = "CollectionsUI", frame = "Collections", keep = true },
	{ gui = "FishingUI", frame = "Panel", keep = true },
	{ gui = "FishingUI", frame = "QanDialogue", keep = true },
	{ gui = "ShopUI", frame = "Dialogue", keep = true },
	{ gui = "ShopUI", frame = "Panel", keep = true },
	{ gui = "UpgradesUI", frame = "Panel", keep = true },
}
local RISE = 60    -- pixels it rises
local TIME = 0.55  -- seconds (quick at first, then settles gently)

local panels = {} -- { frame, animate, keep }
local rising = {}

local function riseIn(panel)
	if rising[panel] then return end
	rising[panel] = true
	local gui = panel.Parent
	local pos = panel.Position
	local group = Instance.new("CanvasGroup")
	group.Name = "OpeningWindow"; group.BackgroundTransparency = 1; group.Size = UDim2.fromScale(1, 1)
	group.ZIndex = panel.ZIndex; group.GroupTransparency = 1; group.Parent = gui
	panel.Parent = group
	panel.Position = pos + UDim2.fromOffset(0, RISE)
	TweenService:Create(group, TweenInfo.new(TIME * 0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
	local up = TweenService:Create(panel, TweenInfo.new(TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = pos })
	up:Play()
	up.Completed:Wait()
	panel.Position = pos
	panel.Parent = gui
	group:Destroy()
	rising[panel] = nil
end

local function opened(entry)
	for i = #panels, 1, -1 do
		local other = panels[i]
		if not other.frame:IsDescendantOf(pg) then
			table.remove(panels, i) -- (its window was rebuilt on respawn)
		elseif other ~= entry and other.frame.Visible and not other.keep then
			other.frame.Visible = false -- the old one just disappears
		end
	end
	if entry.animate then task.spawn(riseIn, entry.frame) end
end

local function register(gui)
	for _, w in ipairs(WINDOWS) do
		if gui.Name == w.gui then
			task.spawn(function()
				local frame = gui:WaitForChild(w.frame, 10)
				if not frame then return end
				local entry = { frame = frame, animate = w.animate, keep = w.keep }
				table.insert(panels, entry)
				frame:GetPropertyChangedSignal("Visible"):Connect(function()
					if frame.Visible and not rising[frame] then opened(entry) end
				end)
			end)
		end
	end
end
pg.ChildAdded:Connect(register)
for _, g in ipairs(pg:GetChildren()) do register(g) end
