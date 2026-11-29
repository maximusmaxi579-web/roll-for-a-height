-- Game passes: who owns what. Sets player attributes the client reads (AutoRollPass / QuickRollPass = true when owned).
-- Pass IDs live in ReplicatedStorage.HeightRNG.Passes. Buying in-game unlocks it straight away (no rejoin needed).
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local Passes = require(game:GetService("ReplicatedStorage"):WaitForChild("HeightRNG"):WaitForChild("Passes"))
local KEYS = { "AutoRoll", "QuickRoll" }

local function check(player)
	for _, key in ipairs(KEYS) do
		local id = Passes[key]
		if id and id ~= 0 then
			for _ = 1, 3 do
				local ok, owned = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
				if ok then
					if owned then player:SetAttribute(key .. "Pass", true) end
					break
				end
				task.wait(2)
			end
		end
	end
end
Players.PlayerAdded:Connect(check)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(check, p) end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then return end
	for _, key in ipairs(KEYS) do
		if passId == Passes[key] then player:SetAttribute(key .. "Pass", true) end
	end
end)
