-- ProgressService: income multipliers, rebirths, the Index (collection book), friend boosts,
-- the tutorial and the tags above players' heads.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local BaseService = require(script.Parent.BaseService)
local DataService = require(script.Parent.DataService)
local EventService = require(script.Parent.EventService)
local Net = require(script.Parent.Net)
local StealService = require(script.Parent.StealService)

local ProgressService = {}

-- Hook wired by the main script
ProgressService.hasPass = function(_player: Player, _key: string): boolean
	return false
end

local friendsOf: { [Player]: { [Player]: boolean } } = {}
local indexCount: { [Player]: number } = {}

local function countIndex(data): number
	local count = 0
	for _ in data.index do
		count += 1
	end
	return count
end

local function setTutorial(player: Player, step: number)
	local data = DataService.get(player)
	if data then
		data.tutorial = step
		player:SetAttribute("Tutorial", step)
	end
end

--------------------------------------------------------------------------------
-- Multipliers
--------------------------------------------------------------------------------

-- Boosts that last forever (rebirths, passes, Index). Used for offline earnings too.
function ProgressService.getPermanentMultiplier(player: Player): number
	local data = DataService.get(player)
	if not data then
		return 1
	end
	local multiplier = Config.getRebirthMultiplier(data.rebirths)
	if ProgressService.hasPass(player, "DoubleCash") then
		multiplier *= 2
	end
	if ProgressService.hasPass(player, "VIP") then
		multiplier *= 1 + Config.VipIncomeBonus
	end
	multiplier *= 1 + (indexCount[player] or 0) * Config.IndexBonusPerEntry
	return multiplier
end

function ProgressService.getFriendBoost(player: Player): number
	local count = 0
	local friends = friendsOf[player]
	if friends then
		for other in friends do
			if other.Parent then
				count += 1
			end
		end
	end
	return math.min(count * Config.FriendBoostPerFriend, Config.MaxFriendBoost)
end

-- Everything combined, including friends and events.
function ProgressService.getIncomeMultiplier(player: Player): number
	return ProgressService.getPermanentMultiplier(player)
		* (1 + ProgressService.getFriendBoost(player))
		* EventService.getCashMultiplier()
end

--------------------------------------------------------------------------------
-- Index
--------------------------------------------------------------------------------

function ProgressService.discover(player: Player, blobKey: string, silent: boolean?)
	local data = DataService.get(player)
	if not data or data.index[blobKey] or not Config.isValidBlobKey(blobKey) then
		return
	end
	data.index[blobKey] = true
	indexCount[player] = (indexCount[player] or 0) + 1
	DataService.syncIndex(player)
	if not silent then
		local bonus = math.floor(Config.IndexBonusPerEntry * 100 + 0.5)
		Net.notify(player, ("NEW Index entry: %s! (+%d%% income)"):format(Config.getBlobDisplayName(blobKey), bonus), Net.Colors.Hype, "Hype")
	end
end

--------------------------------------------------------------------------------
-- Hooks from other systems
--------------------------------------------------------------------------------

function ProgressService.onBlobAdded(player: Player, blobKey: string, how: string)
	ProgressService.discover(player, blobKey)
	local data = DataService.get(player)
	if not data then
		return
	end
	if how == "steal" then
		data.steals += 1
		DataService.syncStats(player)
	end
	if data.tutorial == 1 then
		setTutorial(player, 2)
	end
end

function ProgressService.onLocked(player: Player)
	local data = DataService.get(player)
	if data and data.tutorial == 2 then
		setTutorial(player, 3)
		task.delay(12, function()
			local current = DataService.get(player)
			if current and current.tutorial == 3 then
				setTutorial(player, 0)
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- Rebirth
--------------------------------------------------------------------------------

function ProgressService.tryRebirth(player: Player): (boolean, string?)
	local data = DataService.get(player)
	local base = BaseService.getBase(player)
	if not data or not base then
		return false, "Not ready yet, try again in a moment."
	end
	if StealService.isCarrying(player) then
		return false, "You can't rebirth while carrying a blob!"
	end
	local cost = Config.getRebirthCost(data.rebirths)
	if data.cash < cost then
		return false, "You need " .. Config.formatCash(cost) .. " to rebirth."
	end

	StealService.cancelFromBase(base, "That player rebirthed, so their blob vanished!")
	BaseService.clearBlobs(player)
	data.rebirths += 1
	DataService.setCash(player, Config.StartingCash)
	DataService.syncStats(player)
	ProgressService.updateOverhead(player)

	Net.effect(player, "Celebrate", "REBIRTH " .. data.rebirths .. "!")
	Net.notifyAll(player.DisplayName .. " just rebirthed! (Rebirth " .. data.rebirths .. ")", Net.Colors.Hype)
	task.spawn(DataService.save, player)
	return true, "Rebirth complete! Your rebirth bonus is now " .. Config.formatMultiplier(Config.getRebirthMultiplier(data.rebirths))
end

--------------------------------------------------------------------------------
-- Tag above the player's head (VIP / rebirths)
--------------------------------------------------------------------------------

function ProgressService.updateOverhead(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local data = DataService.get(player)
	local isVip = ProgressService.hasPass(player, "VIP")
	local parts = {}
	if isVip then
		table.insert(parts, "VIP")
	end
	if data and data.rebirths > 0 then
		table.insert(parts, "Rebirth " .. data.rebirths)
	end

	local gui = head:FindFirstChild("OverheadTag") :: BillboardGui?
	if #parts == 0 then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		local newGui = Instance.new("BillboardGui")
		newGui.Name = "OverheadTag"
		newGui.Size = UDim2.fromOffset(200, 26)
		newGui.StudsOffset = Vector3.new(0, 3.2, 0)
		newGui.MaxDistance = 60
		newGui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextStrokeTransparency = 0.3
		label.Parent = newGui
		newGui.Parent = head
		gui = newGui
	end
	local label = (gui :: BillboardGui):FindFirstChild("Label") :: TextLabel
	label.Text = table.concat(parts, "  |  ")
	label.TextColor3 = if isVip then Color3.fromRGB(255, 210, 60) else Color3.fromRGB(200, 140, 255)
end

--------------------------------------------------------------------------------
-- Players joining / leaving
--------------------------------------------------------------------------------

local function linkFriends(a: Player, b: Player)
	if not a.Parent or not b.Parent then
		return
	end
	friendsOf[a] = friendsOf[a] or {}
	friendsOf[b] = friendsOf[b] or {}
	friendsOf[a][b] = true
	friendsOf[b][a] = true
	for _, player in { a, b } do
		player:SetAttribute("FriendBoost", ProgressService.getFriendBoost(player))
		local bonus = math.floor(Config.FriendBoostPerFriend * 100 + 0.5)
		Net.notify(player, ("Playing with a friend: +%d%% income!"):format(bonus), Net.Colors.Good, "Hype")
	end
end

function ProgressService.onPlayerAdded(player: Player)
	friendsOf[player] = friendsOf[player] or {}
	local data = DataService.get(player)
	if data then
		-- Older saves: make sure every blob you own is in your Index
		for _, blobKey in data.blobs do
			ProgressService.discover(player, blobKey, true)
		end
		indexCount[player] = countIndex(data)
		if data.tutorial == 3 then
			setTutorial(player, 0)
		end
	end

	-- Friend boost (checking friends is a web call, so do it in the background)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(function()
				local ok, isFriend = pcall(player.IsFriendsWith, player, other.UserId)
				if ok and isFriend then
					linkFriends(player, other)
				end
			end)
		end
	end
end

function ProgressService.onPlayerRemoving(player: Player)
	local friends = friendsOf[player]
	friendsOf[player] = nil
	indexCount[player] = nil
	if friends then
		for other in friends do
			local theirFriends = friendsOf[other]
			if theirFriends then
				theirFriends[player] = nil
				other:SetAttribute("FriendBoost", ProgressService.getFriendBoost(other))
			end
		end
	end
end

return ProgressService
