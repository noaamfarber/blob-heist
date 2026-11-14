-- PromoSetup: only included in promo.project.json (never in the real game).
-- Fills the map with blobs so the store icon and thumbnails look lively.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService:WaitForChild("Server")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local BlobModel = require(ReplicatedStorage.Shared:WaitForChild("BlobModel"))
local DataService = require(Server:WaitForChild("DataService"))
local BaseService = require(Server:WaitForChild("BaseService"))
local EventService = require(Server:WaitForChild("EventService"))

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local started = os.clock()
while (not DataService.get(player) or not BaseService.getBase(player)) and os.clock() - started < 30 do
	task.wait(0.2)
end
task.wait(2)

-- The player's own base: all 10 pads full of rare and mutated blobs
DataService.setCash(player, 5000000)
local myBase = BaseService.getBase(player)
for padIndex = myBase.unlocked + 1, Config.PadsPerBase do
	BaseService.tryUnlockPad(player, padIndex)
end
for _, blobKey in { "Voidling", "Prism King@Rainbow", "Starling@Diamond", "Magmo@Gold", "Zapjelly", "Frostbite@Diamond", "Bubbler@Rainbow", "Mossy@Gold", "Squish", "Gloop@Rainbow" } do
	BaseService.tryBuy(player, blobKey)
end
local data = DataService.get(player)
data.tutorial = 0
player:SetAttribute("Tutorial", 0) -- no tutorial arrow in the pictures

-- Other bases: display-only blobs so the whole map looks busy
local displaySets = {
	{ "Magmo", "Zapjelly@Gold", "Bubbler", "Mossy", "Starling", "Gloop", "Squish@Diamond" },
	{ "Prism King", "Frostbite", "Squish@Diamond", "Gloop", "Puddle@Gold", "Bubbler" },
	{ "Starling@Gold", "Mossy", "Zapjelly", "Puddle", "Frostbite@Rainbow", "Magmo" },
	{ "Bubbler@Diamond", "Gloop@Gold", "Magmo", "Squish", "Zapjelly", "Mossy@Rainbow", "Puddle" },
}
for index, base in BaseService.getAllBases() do
	if base ~= myBase then
		local set = displaySets[index % #displaySets + 1]
		local income = 0
		for padIndex, blobKey in set do
			local pad = base.pads[padIndex]
			local blob = Config.parseBlobKey(blobKey)
			local model = BlobModel.build(blobKey)
			BlobModel.setInfo(model, "+" .. Config.formatCash(Config.getBlobIncome(blobKey)) .. "/s")
			model:PivotTo(pad.part.CFrame * CFrame.new(0, 0.25 + blob.size * 0.41, 0))
			model:SetAttribute("Phase", math.random() * 10)
			CollectionService:AddTag(model, "PadBlob")
			model.Parent = base.blobFolder
			income += Config.getBlobIncome(blobKey)
		end
		base.signTitle.Text = "Blob Base"
		base.signIncome.Text = "+" .. Config.formatCash(income) .. "/s"
	end
end

EventService.start("GoldenHour") -- more mutated blobs on the conveyor
task.wait(8) -- let some blobs roll onto the conveyor
workspace:SetAttribute("PromoReady", true)
print("[Promo] setup done")
