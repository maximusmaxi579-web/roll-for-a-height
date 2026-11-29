--[[ Zeus's golden ring, built from UI pieces (no image to upload): a thick gold outer ring, a Greek-key band (small
  hollow squares, each with a hook), a thin inner ring, and twelve luminous four-point marks evenly round it.
  Used by the Zeus reveal cutscene (big, behind him) and by his lasting aura (small, behind the upper body).

  local Ring = require(game.ReplicatedStorage.HeightRNG.ZeusRing)
  local r = Ring.build(surfaceGuiOrFrame, { px = 600 })
  r.group.GroupTransparency = 0.5      -- fade the whole ring (it's a CanvasGroup)
  r.setMark(i, brightness)             -- light mark i (1..12, clockwise from the top), 0 = off .. 1 = full
  Ring.IMAGE = "rbxassetid://<id>" swaps in finished art (marks then can't be lit one by one). ]]
local Ring = {}
Ring.GOLD = Color3.fromRGB(255, 214, 117) -- #FFD675
Ring.WHITE = Color3.fromRGB(239, 251, 255) -- #EFFBFF
Ring.IMAGE = nil

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

function Ring.build(parent, opts)
	opts = opts or {}
	local px = opts.px or 400
	local gold = opts.color or Ring.GOLD
	local group = new("CanvasGroup", { Name = "ZeusRing", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, parent)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, group)
	local R = { group = group, marks = {} }
	if opts.image or Ring.IMAGE then
		new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = opts.image or Ring.IMAGE }, group)
		function R.setMark() end
		return R
	end
	local function line(n) return math.max(1, n * px / 400) end
	local function ring(scale, thick, transp)
		local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(scale, scale), BackgroundTransparency = 1 }, group)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
		new("UIStroke", { Color = gold, Thickness = line(thick), Transparency = transp or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	end
	ring(0.9, 8); ring(0.74, 3); ring(0.94, 1.5, 0.4)
	-- the Greek-key band between the two rings
	local N = 36
	for i = 1, N do
		local a = (i - 0.5) / N * math.pi * 2
		local r = 0.41
		local sq = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r),
			Size = UDim2.fromScale(0.042, 0.042), Rotation = math.deg(a), BackgroundTransparency = 1 }, group)
		new("UIStroke", { Color = gold, Thickness = line(2.5), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, sq)
		new("Frame", { Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.15, 0.6), BackgroundColor3 = gold, BorderSizePixel = 0 }, sq) -- the hook
	end
	-- twelve luminous four-point marks on the outer ring (clockwise from the top)
	for i = 1, 12 do
		local a = -math.pi / 2 + (i - 1) / 12 * math.pi * 2
		local r = 0.45
		local m = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r),
			Size = UDim2.fromScale(0.11, 0.11), BackgroundTransparency = 1, Rotation = math.deg(a) + 90 }, group)
		local long = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.16, 1), BackgroundColor3 = Ring.WHITE,
			BorderSizePixel = 0, BackgroundTransparency = 1 }, m)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, long)
		local short = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.12), BackgroundColor3 = Ring.WHITE,
			BorderSizePixel = 0, BackgroundTransparency = 1 }, m)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, short)
		local glow = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.45, 0.45), BackgroundColor3 = gold,
			BorderSizePixel = 0, BackgroundTransparency = 1 }, m)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, glow)
		R.marks[i] = { long = long, short = short, glow = glow, angle = a }
	end
	function R.setMark(i, b)
		local mk = R.marks[i]
		if not mk then return end
		b = math.clamp(b, 0, 1)
		mk.long.BackgroundTransparency = 1 - b; mk.short.BackgroundTransparency = 1 - b; mk.glow.BackgroundTransparency = 1 - b * 0.45
	end
	for i = 1, 12 do R.setMark(i, opts.marksOn == false and 0 or 1) end
	return R
end

return Ring
