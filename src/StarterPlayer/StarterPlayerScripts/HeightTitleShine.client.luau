-- Sweeps the narrow shine across styled height titles (HeightRNGServer's HeightTag for heights with a Title style,
-- e.g. Behemoth and Zeus): every few seconds a thin bright band slides across the letters.
-- Each shine UIGradient is tagged "HeightTitleShine" and carries its own Interval and Duration attributes.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local offsets = setmetatable({}, { __mode = "k" }) -- so titles don't all shine at the same moment

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for _, g in ipairs(CollectionService:GetTagged("HeightTitleShine")) do
		local interval, duration = g:GetAttribute("Interval") or 5, g:GetAttribute("Duration") or 0.9
		local off = offsets[g]
		if not off then off = math.random() * interval; offsets[g] = off end
		local c = (t + off) % interval
		g.Offset = Vector2.new(c < duration and (-1.2 + 2.4 * c / duration) or -2, 0)
	end
end)
