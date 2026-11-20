-- Qan's fishing animation (on each player's own screen; Qan is made of anchored parts, so this moves them locally).
-- His right arm and rod sway gently, every few seconds he gives the line a little tug, and now and then he reels in
-- and casts again (rod back over the shoulder, then whipped forward; the bobber flies back out over the edge).
local RunService = game:GetService("RunService")

local lobby = workspace:WaitForChild("Lobby")
local qan = lobby:WaitForChild("Qan")
local torso = qan:WaitForChild("Torso")
local arm = qan:WaitForChild("Right Arm")
local leftArm = qan:WaitForChild("Left Arm")
local rod = qan:WaitForChild("FishingRod")
local bob = qan:WaitForChild("Bobber")
local bobTop = qan:WaitForChild("BobberTop")

local T = torso.CFrame
local rad, sin = math.rad, math.sin
local REST_ARM = 65   -- shoulder angle (degrees forward) at rest
local REST_ROD = 35   -- rod angle above level at rest

local function aim(part, shoulder, target, rightHint)
	-- point an arm (2 long, hanging from its top at the shoulder) at a target
	local down = (target - shoulder).Unit
	local up = -down
	local rightV = (rightHint - up * rightHint:Dot(up)).Unit
	part.CFrame = CFrame.fromMatrix(shoulder + down * 1, rightV, up)
end
-- both hands hold the rod in front of the body: the right hand on the grip, the left a little further up the rod
local function pose(armExtra, rodExtra)
	local elev = REST_ROD + armExtra * 0.8 + rodExtra
	local dir = (T.LookVector * math.cos(rad(elev)) + Vector3.yAxis * sin(rad(elev))).Unit
	local grip = (T * CFrame.new(0.1, armExtra * 0.015, -1.0)).Position -- (lifts a little when he tugs / casts)
	rod:PivotTo(CFrame.fromMatrix(grip - dir * 0.7, T.RightVector, dir))
	aim(arm, (T * CFrame.new(1.5, 1, 0)).Position, grip, T.RightVector)
	aim(leftArm, (T * CFrame.new(-1.5, 1, 0)).Position, grip + dir * 0.4, T.RightVector)
end

local tip = rod:FindFirstChild("Tip", true)
pose(0, 0)
local restTarget = tip.WorldPosition + T.LookVector * 3 + Vector3.new(0, -9, 0)

local function placeBobber(p)
	bob.CFrame = CFrame.new(p)
	bobTop.CFrame = CFrame.new(p + Vector3.new(0, 0.22, 0))
end

local nextTug = os.clock() + 4
local nextCast = os.clock() + 18
local action, actionStart = nil, 0

RunService.RenderStepped:Connect(function()
	if not (qan.Parent and arm.Parent and rod.Parent and bob.Parent) then return end
	local now = os.clock()
	if not action then
		if now >= nextCast then action, actionStart = "cast", now
		elseif now >= nextTug then action, actionStart = "tug", now end
	end
	local armExtra = sin(now * 1.3) * 2.5 -- gentle sway
	local rodExtra = sin(now * 2.1) * 1.5
	local bobDrop = sin(now * 2.6) * 0.12
	local bobPos
	local t = now - actionStart
	if action == "tug" then
		-- a quick lift of the rod; the bobber dips
		local k = (t < 0.15) and (t / 0.15) or math.max(0, 1 - (t - 0.15) / 0.45)
		armExtra += 10 * k
		bobDrop -= 0.5 * k
		if t > 0.6 then action = nil; nextTug = now + math.random(5, 9) end
	elseif action == "cast" then
		-- reel in (0-0.8s), rod back over the shoulder (0.8-1.2s), whip forward (1.2-1.4s), the bobber flies out (1.2-1.9s)
		if t < 0.8 then
			armExtra += 25 * (t / 0.8)
			bobPos = restTarget:Lerp(tip.WorldPosition, t / 0.8)
		elseif t < 1.2 then
			armExtra += 25 + 45 * ((t - 0.8) / 0.4)
			bobPos = tip.WorldPosition
		elseif t < 1.4 then
			armExtra += 70 - 85 * ((t - 1.2) / 0.2)
		else
			armExtra += -15 * math.max(0, 1 - (t - 1.4) / 0.5)
		end
		if t >= 1.2 and t < 1.9 then
			local a = (t - 1.2) / 0.7
			pose(armExtra, rodExtra)
			bobPos = tip.WorldPosition:Lerp(restTarget, a) + Vector3.new(0, sin(a * math.pi) * 3, 0)
		end
		if t > 1.9 then action = nil; nextCast = now + math.random(16, 26); nextTug = now + 4 end
	end
	pose(armExtra, rodExtra)
	placeBobber(bobPos or (restTarget + Vector3.new(0, bobDrop, 0)))
end)
