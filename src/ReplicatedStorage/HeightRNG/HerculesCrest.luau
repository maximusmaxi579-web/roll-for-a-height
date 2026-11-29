--[[ The Hercules lion crest, built from UI pieces (no image to upload):
  a thick gold outer ring, a band of small hollow squares standing in for a Greek-key border, a thin inner ring, and the
  golden lion from Blender (ReplicatedStorage.CutsceneModels.SpiritLion) shown in profile as a gold silhouette.
  Used by the Hercules reveal cutscene (on screen and behind him) and by his lasting aura (ServerScriptService.HeightAuras).

  local Crest = require(game.ReplicatedStorage.HeightRNG.HerculesCrest)
  local group = Crest.build(parentGui, { px = 400, color = Crest.GOLD })   -- returns a CanvasGroup (fade it with GroupTransparency)

  To use finished art instead, upload a crest image and set Crest.IMAGE = "rbxassetid://<your id>" (it then replaces
  the built crest everywhere). ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Crest = {}
Crest.GOLD = Color3.fromRGB(255, 211, 106) -- #FFD36A
Crest.IMAGE = nil -- an uploaded crest image ("rbxassetid://...") to use instead of the built one

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

-- opts: px (how many pixels across it's drawn, so line widths scale), color, lion (false = no lion), image
function Crest.build(parent, opts)
	opts = opts or {}
	local px = opts.px or 400
	local gold = opts.color or Crest.GOLD
	local root = new("CanvasGroup", { Name = "LionCrest", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = opts.size or UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupColor3 = Color3.new(1, 1, 1) }, parent)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, root)
	local image = opts.image or Crest.IMAGE
	if image then
		new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = image, ImageColor3 = Color3.new(1, 1, 1) }, root)
		return root
	end
	local function line(n) return math.max(1, n * px / 400) end
	local function ring(scale, thick)
		local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(scale, scale),
			BackgroundTransparency = 1 }, root)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
		new("UIStroke", { Color = gold, Thickness = line(thick), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
		return f
	end
	ring(0.97, 7)
	ring(0.79, 3)
	-- the Greek-key band: small hollow squares round the circle, each with a little hook
	local N = 30
	for i = 1, N do
		local a = (i - 0.5) / N * math.pi * 2
		local r = 0.44
		local sq = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r),
			Size = UDim2.fromScale(0.05, 0.05), Rotation = math.deg(a), BackgroundTransparency = 1 }, root)
		new("UIStroke", { Color = gold, Thickness = line(2.5), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, sq)
		new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.35, 0.35),
			BackgroundColor3 = gold, BorderSizePixel = 0 }, sq)
	end
	-- the lion, in profile, as a gold silhouette
	local models = ReplicatedStorage:FindFirstChild("CutsceneModels")
	local src = opts.lion ~= false and models and models:FindFirstChild("SpiritLion")
	if src and src:IsA("BasePart") then
		local vp = new("ViewportFrame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.66, 0.66),
			BackgroundTransparency = 1, Ambient = gold, LightColor = gold, LightDirection = Vector3.new(-1, -1, -0.5), ImageColor3 = gold }, root)
		local lion = src:Clone()
		lion.Anchored = true; lion.CFrame = CFrame.new(); lion.Color = gold
		pcall(function() lion.TextureID = "" end)
		lion.Parent = vp
		local cam = new("Camera", { FieldOfView = 26 }, vp)
		local d = math.max(lion.Size.Y, lion.Size.Z) * 2.4
		cam.CFrame = CFrame.lookAt(Vector3.new(d, 0, 0), Vector3.zero) -- side on: the lion faces left in the crest
		vp.CurrentCamera = cam
	end
	return root
end

return Crest
