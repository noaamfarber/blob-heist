-- SelfTest: only included in selftest.project.json (never in the real game).
-- Runs the main game systems against the real player in a Studio play test and prints PASS/FAIL.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService:WaitForChild("Server")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(Server:WaitForChild("DataService"))
local BaseService = require(Server:WaitForChild("BaseService"))
local EventService = require(Server:WaitForChild("EventService"))
local ProgressService = require(Server:WaitForChild("ProgressService"))
local RewardService = require(Server:WaitForChild("RewardService"))

local passed, failed = 0, 0

local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
		print("[SelfTest] PASS " .. name)
	else
		failed += 1
		warn("[SelfTest] FAIL " .. name .. (if detail ~= nil then " -- got: " .. tostring(detail) else ""))
	end
end

local function step(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		failed += 1
		warn("[SelfTest] ERROR in " .. name .. ": " .. tostring(err))
	end
end

print("[SelfTest] waiting for a player...")
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local started = os.clock()
while (not DataService.get(player) or not BaseService.getBase(player) or player:GetAttribute("GiftReadyAt") == nil) and os.clock() - started < 30 do
	task.wait(0.2)
end
task.wait(3)
print("[SelfTest] starting with " .. player.Name)

step("config helpers", function()
	local blob, mutation = Config.parseBlobKey("Gloop@Gold")
	check("parse mutated key", blob and blob.id == "Gloop" and mutation and mutation.name == "Gold")
	local plain, noMutation = Config.parseBlobKey("Magmo")
	check("parse plain key", plain ~= nil and noMutation == nil)
	check("reject bad keys", Config.parseBlobKey("Nope") == nil and Config.parseBlobKey("Gloop@Nope") == nil and Config.parseBlobKey(5) == nil)
	check("mutated income", Config.getBlobIncome("Gloop@Gold") == 2, Config.getBlobIncome("Gloop@Gold"))
	check("mutated price", Config.getBlobPrice("Gloop@Rainbow") == 125, Config.getBlobPrice("Gloop@Rainbow"))
	check("display name", Config.getBlobDisplayName("Gloop@Diamond") == "Diamond Gloop", Config.getBlobDisplayName("Gloop@Diamond"))
	check("formatCash", Config.formatCash(1234) == "$1.2K" and Config.formatCash(1000) == "$1K" and Config.formatCash(999) == "$999" and Config.formatCash(2500000) == "$2.5M", Config.formatCash(1234))
	check("formatMultiplier", Config.formatMultiplier(1.5) == "x1.5" and Config.formatMultiplier(2) == "x2" and Config.formatMultiplier(10) == "x10", Config.formatMultiplier(10))
	check("formatTime", Config.formatTime(75) == "1:15" and Config.formatTime(5) == "0:05", Config.formatTime(75))
	check("rebirth cost", Config.getRebirthCost(0) == 75000 and Config.getRebirthCost(1) == 225000)
	check("index total", Config.IndexTotal == 44, Config.IndexTotal)
end)

step("join state", function()
	local data = DataService.get(player)
	check("data loaded", data ~= nil)
	check("daily reward given", data.dailyStreak >= 1 and data.cash >= Config.StartingCash, data.cash)
	check("leaderstats exist", player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Cash") and player.leaderstats:FindFirstChild("Rebirths") and player.leaderstats:FindFirstChild("Steals"))
	check("base attribute", player:GetAttribute("BaseName") ~= nil, player:GetAttribute("BaseName"))
	check("tutorial starts at 1", player:GetAttribute("Tutorial") == 1, player:GetAttribute("Tutorial"))
	local character = player.Character
	check("player has a bat", player.Backpack:FindFirstChild("Bat") or (character and character:FindFirstChild("Bat")))
	local base = BaseService.getBase(player)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	check("spawned inside own base", root and BaseService.isInside(base, root.Position), root and root.Position)
end)

step("buying", function()
	DataService.setCash(player, 10000000)
	local base = BaseService.getBase(player)
	check("starts with 4 pads", base.unlocked == Config.StartingPads, base.unlocked)
	check("buy Gloop", BaseService.tryBuy(player, "Gloop"))
	check("pad 1 filled", base.pads[1].blobKey == "Gloop" and base.pads[1].model ~= nil)
	check("buy Rainbow Magmo", BaseService.tryBuy(player, "Magmo@Rainbow"))
	check("index has Rainbow Magmo", DataService.get(player).index["Magmo@Rainbow"] == true)
	check("tutorial moved to step 2", DataService.get(player).tutorial == 2, DataService.get(player).tutorial)
	BaseService.tryBuy(player, "Puddle")
	BaseService.tryBuy(player, "Squish")
	check("full pads reject buying", not BaseService.tryBuy(player, "Gloop"))
	check("save list has 4 blobs", #DataService.get(player).blobs == 4, #DataService.get(player).blobs)
	check("bad key rejected", not BaseService.tryBuy(player, "Nope@Gold"))
end)

step("pad unlocks", function()
	check("can't skip pads", not BaseService.tryUnlockPad(player, 7))
	check("unlock pad 5", BaseService.tryUnlockPad(player, 5))
	check("unlock saved", DataService.get(player).padsUnlocked == 5)
	check("buy after unlock", BaseService.tryBuy(player, "Bubbler"))
end)

step("income", function()
	local before = DataService.get(player).cash
	task.wait(2.2)
	local after = DataService.get(player).cash
	check("income is paid", after > before, after - before)
	-- raw income: Gloop 1 + Rainbow Magmo 350 + Puddle 2 + Squish 3 + Bubbler 6 = 362
	check("income attribute", (player:GetAttribute("Income") or 0) >= 362, player:GetAttribute("Income"))
	check("multiplier includes index bonus", (player:GetAttribute("Multiplier") or 0) > 1, player:GetAttribute("Multiplier"))
end)

step("selling", function()
	local before = DataService.get(player).cash
	check("sell pad 1", BaseService.sellPad(player, 1))
	check("got sell money", DataService.get(player).cash >= before + 12, DataService.get(player).cash - before)
	check("pad 1 empty", BaseService.getBase(player).pads[1].blobKey == nil)
end)

step("theft return path", function()
	local base = BaseService.getBase(player)
	local key = BaseService.removeForTheft(base, 2)
	check("blob leaves pad", key == "Magmo@Rainbow", key)
	check("pad in transit", base.pads[2].inTransit and base.pads[2].model == nil)
	check("still counted in save", table.find(DataService.get(player).blobs, "Magmo@Rainbow") ~= nil)
	BaseService.returnFromTheft(base, 2)
	check("blob returned", not base.pads[2].inTransit and base.pads[2].model ~= nil and base.pads[2].blobKey == "Magmo@Rainbow")
end)

step("lock", function()
	check("lock base", BaseService.tryLock(player))
	local base = BaseService.getBase(player)
	check("locked attribute", base.model:GetAttribute("Locked") == true)
	check("tutorial moved to step 3", DataService.get(player).tutorial == 3, DataService.get(player).tutorial)
	check("can't double lock", not BaseService.tryLock(player))
	BaseService.resetLockCooldown(player)
end)

step("events", function()
	check("start Golden Hour", EventService.start("GoldenHour"))
	check("event attribute", workspace:GetAttribute("EventId") == "GoldenHour")
	check("mutation boost active", EventService.getMutationBoost() == Config.EventMutationBoost)
	EventService.start("BlobRush")
	check("rush speeds up conveyor", (workspace:GetAttribute("ConveyorSpeed") or 0) > Config.ConveyorSpeed, workspace:GetAttribute("ConveyorSpeed"))
	EventService.start("CashFrenzy")
	check("rush ended when next event started", workspace:GetAttribute("ConveyorSpeed") == Config.ConveyorSpeed)
	check("cash frenzy multiplier", EventService.getCashMultiplier() == Config.EventCashMultiplier)
	EventService.stop()
	check("event cleared", workspace:GetAttribute("EventId") == nil and EventService.getCashMultiplier() == 1)
end)

step("codes", function()
	local ok1 = RewardService.redeemCode(player, " release ")
	local ok2 = RewardService.redeemCode(player, "RELEASE")
	local ok3 = RewardService.redeemCode(player, "notacode")
	local ok4 = RewardService.redeemCode(player, 12345)
	check("redeem code", ok1 == true)
	check("no double redeem", ok2 == false)
	check("unknown code rejected", ok3 == false)
	check("non-string rejected", ok4 == false)
end)

step("gift", function()
	check("gift not ready yet", (RewardService.claimGift(player)) == false)
	RewardService.forceGiftReady(player)
	check("claim gift", (RewardService.claimGift(player)) == true)
	check("gift timer restarted", (RewardService.claimGift(player)) == false)
end)

step("rebirth", function()
	DataService.setCash(player, 10)
	check("rebirth blocked when poor", not (ProgressService.tryRebirth(player)))
	DataService.setCash(player, Config.getRebirthCost(0) + 10)
	local ok, message = ProgressService.tryRebirth(player)
	check("rebirth works", ok, message)
	local data = DataService.get(player)
	check("rebirth counted", data.rebirths == 1, data.rebirths)
	check("cash reset", data.cash < 1000, data.cash)
	check("blobs cleared", #data.blobs == 0, #data.blobs)
	check("pads kept", data.padsUnlocked == 5, data.padsUnlocked)
	check("rebirth boosts income", ProgressService.getPermanentMultiplier(player) >= 1.5, ProgressService.getPermanentMultiplier(player))
	check("leaderstats rebirths", player.leaderstats.Rebirths.Value == 1)
end)

step("theft complete path", function()
	-- Test-only trick: pretend the player also owns an empty base, then "steal" into it
	local myBase = BaseService.getBase(player)
	local otherBase
	for _, base in BaseService.getAllBases() do
		if base.owner == nil then
			otherBase = base
			break
		end
	end
	check("found an empty base", otherBase ~= nil)
	DataService.setCash(player, 1000000)
	check("buy blob to steal", BaseService.tryBuy(player, "Mossy@Gold"))
	otherBase.owner = player
	otherBase.unlocked = Config.StartingPads
	local stealsBefore = DataService.get(player).steals
	local key = BaseService.removeForTheft(myBase, 1)
	check("theft completes", BaseService.completeTheft(myBase, 1, otherBase))
	check("blob moved to thief base", otherBase.pads[1].blobKey == key and otherBase.pads[1].model ~= nil, otherBase.pads[1].blobKey)
	check("victim pad cleared", myBase.pads[1].blobKey == nil and not myBase.pads[1].inTransit)
	check("steal counted", DataService.get(player).steals == stealsBefore + 1, DataService.get(player).steals)
	check("theft fails when nothing in transit", not BaseService.completeTheft(myBase, 1, otherBase))

	-- Clean up the pretend base and re-sync the real one
	for _, pad in otherBase.pads do
		if pad.model then
			pad.model:Destroy()
		end
		pad.model = nil
		pad.blobKey = nil
		pad.inTransit = false
	end
	otherBase.owner = nil
	otherBase.unlocked = 0
	BaseService.clearBlobs(player)
	check("cleanup", #DataService.get(player).blobs == 0)
end)

step("conveyor", function()
	local folder = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("ConveyorBlobs")
	local count = folder and #folder:GetChildren() or 0
	check("blobs on the conveyor", count > 0, count)
	local first = folder and folder:GetChildren()[1]
	check("conveyor blob attributes", first and first:GetAttribute("X0") ~= nil and first:GetAttribute("T0") ~= nil)
end)

step("data is saveable", function()
	local ok, result = pcall(HttpService.JSONEncode, HttpService, DataService.get(player))
	check("data converts to JSON", ok, result)
end)

print(("[SelfTest] DONE  passed=%d  failed=%d"):format(passed, failed))

-- Fill the base with a showcase of blobs for the screenshots
DataService.setCash(player, 50000000)
for _, blobKey in { "Voidling", "Prism King@Rainbow", "Starling@Diamond", "Magmo", "Zapjelly@Gold", "Frostbite" } do
	if not BaseService.findFreePad(BaseService.getBase(player)) then
		BaseService.tryUnlockPad(player, BaseService.getBase(player).unlocked + 1)
	end
	BaseService.tryBuy(player, blobKey)
end
EventService.start("GoldenHour")
