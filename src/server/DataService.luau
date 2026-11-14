-- DataService: loads and saves player progress, and keeps leaderstats and attributes in sync.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Net)

local DataService = {}

export type PlayerData = {
	cash: number,
	blobs: { string }, -- blob keys, in pad order
	padsUnlocked: number,
	rebirths: number,
	steals: number,
	index: { [string]: boolean }, -- every blob key this player has ever owned
	codes: { [string]: boolean }, -- promo codes already used
	dailyLast: number, -- os.time() of the last daily reward
	dailyStreak: number,
	lastOnline: number, -- os.time() of the last save
	lastIncome: number, -- income per second at the last save (for offline earnings)
	tutorial: number, -- 1-3 = tutorial step, 0 = finished
}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStores unavailable, progress will NOT save:", result)
	end
end

local profiles: { [Player]: PlayerData } = {}
local failedLoads: { [Player]: boolean } = {}

local function defaultData(): PlayerData
	return {
		cash = Config.StartingCash,
		blobs = {},
		padsUnlocked = Config.StartingPads,
		rebirths = 0,
		steals = 0,
		index = {},
		codes = {},
		dailyLast = 0,
		dailyStreak = 0,
		lastOnline = 0,
		lastIncome = 0,
		tutorial = 1,
	}
end

local function readNumber(value: any, fallback: number): number
	local number = tonumber(value)
	if number == nil or number ~= number then -- missing or NaN
		return fallback
	end
	return number
end

-- Turns whatever was saved into clean, valid data (also upgrades older saves).
local function sanitize(saved: any): PlayerData
	local data = defaultData()
	if type(saved) ~= "table" then
		return data
	end
	data.cash = math.max(0, readNumber(saved.cash, data.cash))
	data.rebirths = math.max(0, math.floor(readNumber(saved.rebirths, 0)))
	data.steals = math.max(0, math.floor(readNumber(saved.steals, 0)))
	data.padsUnlocked = math.clamp(math.floor(readNumber(saved.padsUnlocked, Config.StartingPads)), Config.StartingPads, Config.PadsPerBase)
	data.dailyLast = readNumber(saved.dailyLast, 0)
	data.dailyStreak = math.max(0, math.floor(readNumber(saved.dailyStreak, 0)))
	data.lastOnline = readNumber(saved.lastOnline, 0)
	data.lastIncome = math.max(0, readNumber(saved.lastIncome, 0))
	data.tutorial = math.clamp(math.floor(readNumber(saved.tutorial, 1)), 0, 3)
	if type(saved.blobs) == "table" then
		for _, blobKey in saved.blobs do
			if Config.isValidBlobKey(blobKey) then
				table.insert(data.blobs, blobKey)
			end
		end
	end
	if type(saved.index) == "table" then
		for blobKey, found in saved.index do
			if found == true and Config.isValidBlobKey(blobKey) then
				data.index[blobKey] = true
			end
		end
	end
	if type(saved.codes) == "table" then
		for code, used in saved.codes do
			if type(code) == "string" and used == true then
				data.codes[code] = true
			end
		end
	end
	return data
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function setLeaderstat(player: Player, name: string, value: any)
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild(name)
	if stat then
		(stat :: any).Value = value
	end
end

-- Loads the player's data. Returns nil if the player left while loading.
function DataService.load(player: Player): PlayerData?
	local saved = nil
	if store then
		local ok, result = pcall(function()
			return store:GetAsync(keyFor(player))
		end)
		if ok then
			saved = result
		else
			-- Never save over data we failed to read, or we could wipe someone's progress.
			failedLoads[player] = true
			warn("[DataService] Failed to load data for " .. player.Name .. ":", result)
		end
	else
		failedLoads[player] = true
	end

	if not player.Parent then
		failedLoads[player] = nil
		return nil
	end

	local data = sanitize(saved)
	profiles[player] = data

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local cash = Instance.new("StringValue")
	cash.Name = "Cash"
	cash.Parent = leaderstats
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Parent = leaderstats
	local steals = Instance.new("IntValue")
	steals.Name = "Steals"
	steals.Parent = leaderstats
	leaderstats.Parent = player

	DataService.syncStats(player)

	if failedLoads[player] then
		Net.notify(player, "Saving is off right now (publish the game to turn it on). Progress won't be saved.", Net.Colors.Bad)
	end
	return data
end

function DataService.get(player: Player): PlayerData?
	return profiles[player]
end

-- Pushes every stat to leaderstats and player attributes (the client UI reads attributes).
function DataService.syncStats(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	player:SetAttribute("Cash", data.cash)
	player:SetAttribute("Rebirths", data.rebirths)
	player:SetAttribute("Steals", data.steals)
	player:SetAttribute("PadsUnlocked", data.padsUnlocked)
	player:SetAttribute("Tutorial", data.tutorial)
	setLeaderstat(player, "Cash", Config.formatCash(data.cash))
	setLeaderstat(player, "Rebirths", data.rebirths)
	setLeaderstat(player, "Steals", data.steals)
	DataService.syncIndex(player)
end

function DataService.syncIndex(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	local keys = {}
	for blobKey in data.index do
		table.insert(keys, blobKey)
	end
	player:SetAttribute("Index", table.concat(keys, ","))
end

function DataService.addCash(player: Player, amount: number): boolean
	local data = profiles[player]
	if not data then
		return false
	end
	data.cash = math.max(0, data.cash + amount)
	player:SetAttribute("Cash", data.cash)
	setLeaderstat(player, "Cash", Config.formatCash(data.cash))
	return true
end

function DataService.setCash(player: Player, amount: number)
	local data = profiles[player]
	if data then
		DataService.addCash(player, amount - data.cash)
	end
end

-- Takes cash only if the player can afford it. Returns true on success.
function DataService.trySpend(player: Player, amount: number): boolean
	local data = profiles[player]
	if not data or data.cash < amount then
		return false
	end
	DataService.addCash(player, -amount)
	return true
end

function DataService.setBlobs(player: Player, blobs: { string })
	local data = profiles[player]
	if data then
		data.blobs = blobs
	end
end

function DataService.save(player: Player): boolean
	local data = profiles[player]
	local dataStore = store
	if not data or not dataStore or failedLoads[player] then
		return false
	end
	data.lastOnline = os.time()
	local payload = deepCopy(data)
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			dataStore:SetAsync(keyFor(player), payload, { player.UserId })
		end)
		if ok then
			return true
		end
		warn(("[DataService] Save attempt %d failed for %s: %s"):format(attempt, player.Name, tostring(err)))
		if attempt < 3 then
			task.wait(2)
		end
	end
	return false
end

function DataService.unload(player: Player)
	profiles[player] = nil
	failedLoads[player] = nil
end

function DataService.start()
	-- Autosave
	task.spawn(function()
		while true do
			task.wait(Config.AutosaveInterval)
			for player in profiles do
				task.spawn(DataService.save, player)
			end
		end
	end)

	-- Save everyone when the server shuts down
	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			if profiles[player] then
				pending += 1
				task.spawn(function()
					DataService.save(player)
					pending -= 1
				end)
			end
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.1)
		end
	end)
end

return DataService
