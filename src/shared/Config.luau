-- Config: every number that tunes the game lives here.
-- Change values here instead of digging through the scripts.

local Config = {}

Config.GameName = "Blob Heist"
Config.DataStoreName = "BlobHeist_v1"

--------------------------------------------------------------------------------
-- Economy
--------------------------------------------------------------------------------
Config.StartingCash = 100
Config.SellRefund = 0.5 -- selling gives back 50% of what a blob is worth

--------------------------------------------------------------------------------
-- Bases (the map is built for 8 bases with 10 pads each)
--------------------------------------------------------------------------------
Config.MaxBases = 8
Config.PadsPerBase = 10
Config.StartingPads = 4
Config.PadUnlockCosts = { -- pads unlock in order
	[5] = 250,
	[6] = 1000,
	[7] = 4000,
	[8] = 15000,
	[9] = 50000,
	[10] = 150000,
}

--------------------------------------------------------------------------------
-- Stealing
--------------------------------------------------------------------------------
Config.NormalWalkSpeed = 16
Config.CarryWalkSpeed = 11 -- thieves are slow while carrying a blob
Config.FastCarryWalkSpeed = 15 -- with the "Fast Thief" gamepass
Config.StealHoldTime = 1.2 -- seconds you hold E to grab a blob
Config.TagDistance = 6 -- the owner touching the thief = caught!

--------------------------------------------------------------------------------
-- Bat
--------------------------------------------------------------------------------
Config.BatCooldown = 0.8
Config.BatRange = 9
Config.BatPower = 70 -- sideways knockback speed
Config.BatLift = 35 -- upwards knockback speed
Config.SuperBatMultiplier = 1.5 -- "Super Bat" gamepass: more range and power
Config.KnockdownTime = 1.2

--------------------------------------------------------------------------------
-- Base lock
--------------------------------------------------------------------------------
Config.LockDuration = 45 -- seconds the shield stays up
Config.LockCooldown = 90 -- seconds from pressing lock until you can lock again

--------------------------------------------------------------------------------
-- Conveyor
--------------------------------------------------------------------------------
Config.ConveyorLength = 220
Config.ConveyorSpeed = 7 -- studs per second (players walk at 16)
Config.SpawnInterval = 2.2 -- seconds between new blobs
Config.ProductLuckMultiplier = 2 -- the "Server Luck" product

--------------------------------------------------------------------------------
-- Rarities. Weight = how often it rolls (out of the total of all weights).
--------------------------------------------------------------------------------
Config.Rarities = {
	{ name = "Common", weight = 600, color = Color3.fromRGB(210, 210, 210) },
	{ name = "Uncommon", weight = 250, color = Color3.fromRGB(90, 220, 110) },
	{ name = "Rare", weight = 100, color = Color3.fromRGB(70, 150, 255) },
	{ name = "Epic", weight = 38, color = Color3.fromRGB(185, 90, 255) },
	{ name = "Legendary", weight = 10, color = Color3.fromRGB(255, 190, 40) },
	{ name = "Mythic", weight = 2, color = Color3.fromRGB(255, 60, 130) },
}

-- The blobs! price = cost on the conveyor, income = cash per second on a pad.
Config.Blobs = {
	{ id = "Gloop", rarity = "Common", price = 25, income = 1, size = 2.4, color = Color3.fromRGB(120, 200, 255) },
	{ id = "Puddle", rarity = "Common", price = 40, income = 2, size = 2.4, color = Color3.fromRGB(90, 120, 255) },
	{ id = "Squish", rarity = "Common", price = 60, income = 3, size = 2.4, color = Color3.fromRGB(255, 150, 200) },
	{ id = "Bubbler", rarity = "Uncommon", price = 150, income = 6, size = 2.8, color = Color3.fromRGB(80, 230, 220) },
	{ id = "Mossy", rarity = "Uncommon", price = 220, income = 9, size = 2.8, color = Color3.fromRGB(110, 190, 70) },
	{ id = "Zapjelly", rarity = "Rare", price = 600, income = 20, size = 3.2, color = Color3.fromRGB(255, 240, 80), material = Enum.Material.Neon },
	{ id = "Frostbite", rarity = "Rare", price = 900, income = 28, size = 3.2, color = Color3.fromRGB(190, 235, 255), material = Enum.Material.Glass },
	{ id = "Magmo", rarity = "Epic", price = 2500, income = 70, size = 3.6, color = Color3.fromRGB(255, 110, 30), material = Enum.Material.Neon },
	{ id = "Starling", rarity = "Epic", price = 4000, income = 100, size = 3.6, color = Color3.fromRGB(150, 90, 255) },
	{ id = "Prism King", rarity = "Legendary", price = 15000, income = 350, size = 4.2, color = Color3.fromRGB(255, 255, 255), material = Enum.Material.Glass },
	{ id = "Voidling", rarity = "Mythic", price = 75000, income = 1500, size = 4.6, color = Color3.fromRGB(60, 10, 90), material = Enum.Material.Neon },
}

--------------------------------------------------------------------------------
-- Mutations: rare special versions of any blob. They cost and earn more.
--------------------------------------------------------------------------------
Config.Mutations = {
	{ name = "Gold", chance = 0.05, multiplier = 2, color = Color3.fromRGB(255, 200, 50) },
	{ name = "Diamond", chance = 0.015, multiplier = 3, color = Color3.fromRGB(120, 230, 255) },
	{ name = "Rainbow", chance = 0.004, multiplier = 5, color = Color3.fromRGB(255, 120, 230) },
}

--------------------------------------------------------------------------------
-- Rebirth
--------------------------------------------------------------------------------
Config.RebirthBaseCost = 75000
Config.RebirthCostGrowth = 3 -- each rebirth costs 3x more than the last one
Config.RebirthIncomeBonus = 0.5 -- +50% income per rebirth, forever

--------------------------------------------------------------------------------
-- Income boosts
--------------------------------------------------------------------------------
Config.VipIncomeBonus = 0.2 -- VIP gamepass: +20%
Config.FriendBoostPerFriend = 0.1 -- +10% per friend in the server...
Config.MaxFriendBoost = 0.5 -- ...up to +50%
Config.IndexBonusPerEntry = 0.01 -- +1% for every Index entry you discover

--------------------------------------------------------------------------------
-- Rewards
--------------------------------------------------------------------------------
Config.GiftInterval = 8 * 60 -- a free gift every 8 minutes of playing
Config.GiftMinCash = 250
Config.GiftIncomeSeconds = 90 -- a gift is worth 90 seconds of your income
Config.DailyRewards = { 500, 1000, 2500, 5000, 10000, 20000, 50000 } -- day 1..7 (x your rebirths + 1)
Config.DailyCooldownHours = 20
Config.DailyStreakResetHours = 48
Config.OfflineEarningsRate = 0.25 -- blobs earn 25% while you're offline...
Config.OfflineMaxHours = 3 -- ...for up to 3 hours

-- Promo codes players can type in the Codes menu. Value = cash reward.
Config.Codes = {
	RELEASE = 1000,
	BLOBS = 2500,
	HEIST = 5000,
}

--------------------------------------------------------------------------------
-- Events: a random server-wide event every few minutes
--------------------------------------------------------------------------------
Config.FirstEventDelay = 120
Config.EventInterval = 300
Config.EventLuckMultiplier = 3
Config.EventMutationBoost = 5
Config.EventCashMultiplier = 2
Config.RushSpeedMultiplier = 1.8
Config.RushSpawnMultiplier = 0.45

Config.Events = {
	{ id = "LuckSurge", name = "LUCK SURGE", description = "Rare blobs are 3x more common!", duration = 90, color = Color3.fromRGB(90, 230, 130) },
	{ id = "GoldenHour", name = "GOLDEN HOUR", description = "Mutations are 5x more likely!", duration = 90, color = Color3.fromRGB(255, 205, 60) },
	{ id = "CashFrenzy", name = "CASH FRENZY", description = "Everyone earns 2x cash!", duration = 90, color = Color3.fromRGB(110, 235, 120) },
	{ id = "BlobRush", name = "BLOB RUSH", description = "The conveyor goes into overdrive!", duration = 60, color = Color3.fromRGB(255, 120, 60) },
}

Config.AutosaveInterval = 60

--------------------------------------------------------------------------------
-- Monetization: create these on the Roblox Creator Dashboard, then paste the IDs.
-- Anything with id = 0 shows as "SOON" in the shop and can't be bought.
--------------------------------------------------------------------------------
Config.GamePasses = {
	DoubleCash = { id = 0, label = "2x Cash", description = "Double all your income, forever" },
	VIP = { id = 0, label = "VIP", description = "+20% income and a VIP tag" },
	FastCarry = { id = 0, label = "Fast Thief", description = "Run faster while carrying blobs" },
	SuperBat = { id = 0, label = "Super Bat", description = "Bigger bonks: more range and knockback" },
}
Config.GamePassOrder = { "DoubleCash", "VIP", "FastCarry", "SuperBat" }

Config.Products = {
	{ key = "SmallCash", id = 0, label = "Cash Pack", description = "+$1,000 cash", cash = 1000 },
	{ key = "BigCash", id = 0, label = "Cash Vault", description = "+$25,000 cash", cash = 25000 },
	{ key = "InstantLock", id = 0, label = "Instant Lock", description = "Recharge your base lock right now" },
	{ key = "ServerLuck", id = 0, label = "Server Luck", description = "2x luck for EVERYONE for 15 minutes", seconds = 15 * 60 },
}

--------------------------------------------------------------------------------
-- Sounds (these ship with Roblox itself, so they always work)
--------------------------------------------------------------------------------
Config.Sounds = {
	Click = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.5, speed = 1 },
	Buy = { id = "rbxasset://sounds/impact_water.mp3", volume = 0.45, speed = 1.6 },
	Cash = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.45, speed = 1.6 },
	Alarm = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.9, speed = 2.4 },
	Bad = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 0.6, speed = 0.8 },
	Hype = { id = "rbxasset://sounds/action_jump.mp3", volume = 0.5, speed = 1.2 },
	Ouch = { id = "rbxasset://sounds/ouch.ogg", volume = 0.7, speed = 1 },
	Rebirth = { id = "rbxasset://sounds/impact_explosion_03.mp3", volume = 0.35, speed = 1 },
	Swing = { id = "rbxasset://sounds/action_jump.mp3", volume = 0.6, speed = 1.4 },
	Hit = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 1, speed = 1.1 },
}

--------------------------------------------------------------------------------
-- Lookup tables and helpers (built automatically, don't edit)
--------------------------------------------------------------------------------
Config.RarityByName = {}
Config.RarityRank = {}
for rank, rarity in Config.Rarities do
	Config.RarityByName[rarity.name] = rarity
	Config.RarityRank[rarity.name] = rank
end

Config.BlobById = {}
Config.BlobsByRarity = {}
for _, blob in Config.Blobs do
	Config.BlobById[blob.id] = blob
	Config.BlobsByRarity[blob.rarity] = Config.BlobsByRarity[blob.rarity] or {}
	table.insert(Config.BlobsByRarity[blob.rarity], blob)
end

Config.MutationByName = {}
for _, mutation in Config.Mutations do
	Config.MutationByName[mutation.name] = mutation
end

Config.EventById = {}
for _, event in Config.Events do
	Config.EventById[event.id] = event
end

-- Every blob, plus every mutated version of every blob
Config.IndexTotal = #Config.Blobs * (#Config.Mutations + 1)

-- A "blob key" is a blob id plus an optional mutation, like "Gloop" or "Gloop@Gold".
function Config.makeBlobKey(blobId: string, mutationName: string?): string
	if mutationName then
		return blobId .. "@" .. mutationName
	end
	return blobId
end

-- Returns (blob, mutation) for a key, or nil if the key isn't valid.
function Config.parseBlobKey(blobKey: any)
	if type(blobKey) ~= "string" then
		return nil, nil
	end
	local blobId, mutationName = string.match(blobKey, "^(.-)@(.+)$")
	if not blobId then
		blobId = blobKey
	end
	local blob = Config.BlobById[blobId]
	if not blob then
		return nil, nil
	end
	if mutationName then
		local mutation = Config.MutationByName[mutationName]
		if not mutation then
			return nil, nil
		end
		return blob, mutation
	end
	return blob, nil
end

function Config.isValidBlobKey(blobKey: any): boolean
	return (Config.parseBlobKey(blobKey)) ~= nil
end

function Config.getBlobIncome(blobKey: string): number
	local blob, mutation = Config.parseBlobKey(blobKey)
	if not blob then
		return 0
	end
	return blob.income * (if mutation then mutation.multiplier else 1)
end

function Config.getBlobPrice(blobKey: string): number
	local blob, mutation = Config.parseBlobKey(blobKey)
	if not blob then
		return 0
	end
	return blob.price * (if mutation then mutation.multiplier else 1)
end

function Config.getBlobDisplayName(blobKey: string): string
	local blob, mutation = Config.parseBlobKey(blobKey)
	if not blob then
		return tostring(blobKey)
	end
	if mutation then
		return mutation.name .. " " .. blob.id
	end
	return blob.id
end

function Config.getRebirthCost(rebirths: number): number
	return math.floor(Config.RebirthBaseCost * Config.RebirthCostGrowth ^ rebirths)
end

function Config.getRebirthMultiplier(rebirths: number): number
	return 1 + rebirths * Config.RebirthIncomeBonus
end

-- 1234 -> "$1.2K", 1000000 -> "$1M"
local SUFFIXES = { "", "K", "M", "B", "T", "Qd", "Qn" }
function Config.formatCash(amount: number): string
	amount = math.floor(amount)
	local value = amount
	local index = 1
	while math.abs(value) >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	if index == 1 then
		return "$" .. tostring(amount)
	end
	local text = string.format("$%.1f%s", value, SUFFIXES[index])
	return (text:gsub("%.0(%a)", "%1"))
end

-- 1.5 -> "x1.5", 2 -> "x2"
function Config.formatMultiplier(multiplier: number): string
	local text = string.format("%.2f", multiplier)
	return "x" .. (text:gsub("%.?0+$", ""))
end

-- 75 -> "1:15"
function Config.formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return Config
