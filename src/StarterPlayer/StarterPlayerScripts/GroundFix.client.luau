-- Keeps resized characters standing ON the floor.
-- Roblox's HipHeight = distance from the floor to the bottom of the HumanoidRootPart. After a big
-- resize the value it ends up with can be too small, so giants sink into the ground (and even more
-- while walking). Right after every size change we measure the real distance from the bottom of the
-- root part to the bottom of the feet, set HipHeight to exactly that, and lift the character onto the
-- floor. Runs on the client because the client owns its own character's physics.
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local function floorBelow(char, hrp, size)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	params.RespectCanCollide = true
	params.CollisionGroup = hrp.CollisionGroup -- giants ignore decorations, so the floor check should too
	return workspace:Raycast(hrp.Position + Vector3.new(0, size.Y, 0), Vector3.new(0, -size.Y * 3, 0), params)
end

local function lowestFoot(char)
	local lowest = math.huge
	for _, p in ipairs(char:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			-- the true bottom of a (possibly rotated) part
			local cf, s = p.CFrame, p.Size / 2
			local ext = math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z
			lowest = math.min(lowest, p.Position.Y - ext)
		end
	end
	return lowest
end

local function fix(char, hum, hrp)
	if hrp.Anchored then return end
	-- 1) correct standing height for this body
	local feet = lowestFoot(char)
	local hrpBottom = hrp.Position.Y - hrp.Size.Y / 2
	local hip = hrpBottom - feet
	if hip > 0.1 then hum.HipHeight = hip end
	-- 2) put the feet on the floor
	local _, size = char:GetBoundingBox()
	local hit = floorBelow(char, hrp, size)
	if hit then
		local gap = hit.Position.Y - feet
		if math.abs(gap) > 0.3 then
			char:PivotTo(char:GetPivot() + Vector3.new(0, gap + 0.05, 0))
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

local function watch(char)
	local hum = char:WaitForChild("Humanoid")
	local hrp = char:WaitForChild("HumanoidRootPart")
	local lastScale = 0
	local baseHip = nil
	local standHip = nil -- the HipHeight that makes the feet rest on the floor while standing
	local walkDrop = 0 -- how far the body is lowered while walking
	local samples = {} -- recent { time, gap } while walking
	local still = 0

	-- The walk animation bends the knees, so BOTH feet leave the floor a little. On a normal avatar that's
	-- a fraction of a stud, but on a giant it's many studs: it looks like walking on air. While walking we
	-- lower the body by the smallest foot gap of the last step cycle, so the planted foot touches the floor.
	local beat = game:GetService("RunService").Heartbeat:Connect(function(dt)
		if not standHip or hrp.Anchored or hum.Health <= 0 then return end
		if math.abs(hum.HipHeight - (standHip - walkDrop)) > 0.5 then
			standHip = hum.HipHeight; walkDrop = 0; table.clear(samples) -- someone else changed the height
		end
		local now = os.clock()
		local target = 0
		local v = hrp.AssemblyLinearVelocity
		local walking = hum.MoveDirection.Magnitude > 0.05 or Vector3.new(v.X, 0, v.Z).Magnitude > 2
		if walking and hum:GetState() == Enum.HumanoidStateType.Running then
			local reach = standHip + hrp.Size.Y
			local hit = floorBelow(char, hrp, Vector3.new(0, reach, 0))
			if hit then
				table.insert(samples, { now, lowestFoot(char) - hit.Position.Y + walkDrop })
			end
			while samples[1] and now - samples[1][1] > 0.9 do table.remove(samples, 1) end
			if #samples > 0 and now - samples[1][1] > 0.6 then
				local m = math.huge
				for _, sm in ipairs(samples) do m = math.min(m, sm[2]) end
				if m > 0.15 then target = math.min(m, standHip * 0.3) end
			else
				target = walkDrop
			end
		else
			table.clear(samples)
		end
		local rate = target < walkDrop and 10 or 5
		walkDrop += (target - walkDrop) * math.min(1, dt * rate)
		if walkDrop < 0.01 then walkDrop = 0 end
		hum.HipHeight = standHip - walkDrop
	end)
	char.AncestryChanged:Connect(function(_, parent) if not parent then beat:Disconnect() end end)

	task.spawn(function()
		while char.Parent and hum.Parent do
			local ok, s = pcall(function() return char:GetScale() end)
			if ok and math.abs(s - lastScale) > 0.01 then
				lastScale = s
				standHip = nil; walkDrop = 0; table.clear(samples)
				-- give the new size (and the server's HipHeight) a moment to arrive, then fix twice
				task.wait(0.2); fix(char, hum, hrp)
				task.wait(0.4); fix(char, hum, hrp)
				baseHip = hum.HipHeight
				standHip = baseHip
				still = 0
			end
			-- after you've stopped walking for a moment, nudge the standing height so the feet rest
			-- exactly on the floor (never while moving: a lifted foot would look like floating)
			if hum.MoveDirection.Magnitude < 0.05 and hrp.AssemblyLinearVelocity.Magnitude < 1
				and hum.FloorMaterial ~= Enum.Material.Air and not hrp.Anchored then
				still += 0.3
				if still >= 0.9 and baseHip and standHip and walkDrop == 0 then
					local _, size = char:GetBoundingBox()
					local hit = floorBelow(char, hrp, size)
					if hit then
						local gap = hit.Position.Y - lowestFoot(char)
						if math.abs(gap) > 0.3 then
							standHip = math.clamp(standHip + gap, baseHip * 0.85, baseHip * 1.4)
							hum.HipHeight = standHip
						end
					end
				end
			else
				still = 0
			end
			task.wait(0.3)
		end
	end)
end

if player.Character then task.spawn(watch, player.Character) end
player.CharacterAdded:Connect(watch)
