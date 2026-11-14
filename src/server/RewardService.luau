-- RewardService: offline earnings, daily login streaks, free playtime gifts and promo codes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local Net = require(script.Parent.Net)

local RewardService = {}

local giftReadyAt: { [Player]: number } = {}

local function setGiftTimer(player: Player, readyAt: number)
	giftReadyAt[player] = readyAt
	player:SetAttribute("GiftReadyAt", readyAt)
end

-- Called once the player's data and base are ready.
function RewardService.onPlayerReady(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local now = os.time()

	-- Offline earnings
	if data.lastOnline > 0 and data.lastIncome > 0 then
		local away = math.min(now - data.lastOnline, Config.OfflineMaxHours * 3600)
		if away >= 60 then
			local earned = math.floor(data.lastIncome * away * Config.OfflineEarningsRate)
			if earned > 0 then
				DataService.addCash(player, earned)
				Net.effect(player, "Popup", "Welcome back!", "Your blobs earned " .. Config.formatCash(earned) .. " while you were away.")
			end
		end
	end

	-- Daily login streak
	local hoursSince = (now - data.dailyLast) / 3600
	if data.dailyLast == 0 or hoursSince >= Config.DailyCooldownHours then
		if data.dailyLast ~= 0 and hoursSince >= Config.DailyStreakResetHours then
			data.dailyStreak = 0
		end
		data.dailyStreak += 1
		data.dailyLast = now
		local day = math.min(data.dailyStreak, #Config.DailyRewards)
		local reward = Config.DailyRewards[day] * (1 + data.rebirths)
		DataService.addCash(player, reward)
		Net.effect(player, "Popup", "Day " .. data.dailyStreak .. " login reward!", "+" .. Config.formatCash(reward) .. " cash. Come back tomorrow for an even bigger reward!")
	end

	setGiftTimer(player, workspace:GetServerTimeNow() + Config.GiftInterval)
end

function RewardService.claimGift(player: Player): (boolean, string?)
	local readyAt = giftReadyAt[player]
	if not readyAt or not DataService.get(player) then
		return false, "Not ready yet."
	end
	local now = workspace:GetServerTimeNow()
	if now < readyAt then
		return false, "Your gift isn't ready yet!"
	end
	local income = player:GetAttribute("Income") or 0
	local reward = math.max(Config.GiftMinCash, math.floor(income * Config.GiftIncomeSeconds))
	DataService.addCash(player, reward)
	setGiftTimer(player, now + Config.GiftInterval)
	Net.notify(player, "Free gift: +" .. Config.formatCash(reward) .. "!", Net.Colors.Hype, "Cash")
	return true, "+" .. Config.formatCash(reward)
end

function RewardService.redeemCode(player: Player, code: any): (boolean, string?)
	local data = DataService.get(player)
	if not data then
		return false, "Not ready yet, try again in a moment."
	end
	if type(code) ~= "string" or #code > 40 then
		return false, "That code doesn't exist."
	end
	code = string.upper((code:gsub("%s", "")))
	local reward = Config.Codes[code]
	if not reward then
		return false, "That code doesn't exist."
	end
	if data.codes[code] then
		return false, "You already used that code!"
	end
	data.codes[code] = true
	DataService.addCash(player, reward)
	Net.notify(player, "Code redeemed: +" .. Config.formatCash(reward) .. "!", Net.Colors.Good, "Cash")
	return true, "Redeemed! +" .. Config.formatCash(reward)
end

-- For testing: makes the gift claimable right now.
function RewardService.forceGiftReady(player: Player)
	setGiftTimer(player, workspace:GetServerTimeNow() - 1)
end

function RewardService.onPlayerRemoving(player: Player)
	giftReadyAt[player] = nil
end

return RewardService
