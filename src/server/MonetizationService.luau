-- MonetizationService: gamepasses and developer products.
-- Set the IDs in Config.GamePasses / Config.Products. Anything with id = 0 is ignored.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local BaseService = require(script.Parent.BaseService)
local ConveyorService = require(script.Parent.ConveyorService)
local DataService = require(script.Parent.DataService)
local Net = require(script.Parent.Net)

local MonetizationService = {}

-- Hook wired by the main script (VIP changes the tag above your head)
MonetizationService.onPassesChanged = nil :: ((Player) -> ())?

local ownedPasses: { [Player]: { [string]: boolean } } = {}
local productsById: { [number]: any } = {}
-- Purchases already granted on this server. Roblox can re-send a receipt, so this stops
-- a player from getting the same purchase twice.
local grantedPurchases: { [string]: boolean } = {}

local function publishPasses(player: Player)
	local owned = ownedPasses[player] or {}
	local keys = {}
	for key in owned do
		table.insert(keys, key)
	end
	player:SetAttribute("Passes", table.concat(keys, ","))
	if MonetizationService.onPassesChanged then
		MonetizationService.onPassesChanged(player)
	end
end

function MonetizationService.hasPass(player: Player, key: string): boolean
	local owned = ownedPasses[player]
	return owned ~= nil and owned[key] == true
end

function MonetizationService.getCarrySpeed(player: Player): number
	return if MonetizationService.hasPass(player, "FastCarry") then Config.FastCarryWalkSpeed else Config.CarryWalkSpeed
end

function MonetizationService.getBatMultiplier(player: Player): number
	return if MonetizationService.hasPass(player, "SuperBat") then Config.SuperBatMultiplier else 1
end

local function grantProduct(player: Player, product)
	if product.cash then
		assert(DataService.addCash(player, product.cash), "player data not loaded")
		Net.notify(player, "Thanks for your support! +" .. Config.formatCash(product.cash), Net.Colors.Good, "Cash")
	elseif product.key == "InstantLock" then
		assert(BaseService.getBase(player), "player has no base")
		BaseService.resetLockCooldown(player)
	elseif product.key == "ServerLuck" then
		ConveyorService.boostLuck(product.seconds or 900)
		Net.notifyAll(player.DisplayName .. " activated 2x LUCK for the whole server!", Net.Colors.Hype, "Hype")
	else
		error("No handler for product " .. tostring(product.key))
	end
end

local function processReceipt(receipt)
	if grantedPurchases[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local product = productsById[receipt.ProductId]
	if not player or not product or not DataService.get(player) then
		-- Roblox will try again later (for example the next time the player joins)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, err = pcall(grantProduct, player, product)
	if not ok then
		warn("[Monetization] Failed to grant " .. tostring(product.key) .. ":", err)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	grantedPurchases[receipt.PurchaseId] = true
	task.spawn(DataService.save, player) -- save right away so a purchase is never lost
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.onPlayerAdded(player: Player)
	local owned = {}
	ownedPasses[player] = owned
	for key, pass in Config.GamePasses do
		if pass.id > 0 then
			local ok, result = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok and result then
				owned[key] = true
			end
		end
	end
	if not player.Parent then
		ownedPasses[player] = nil -- left while we were checking
		return
	end
	publishPasses(player)
end

function MonetizationService.onPlayerRemoving(player: Player)
	ownedPasses[player] = nil
end

function MonetizationService.start()
	for _, product in Config.Products do
		if product.id > 0 then
			productsById[product.id] = product
		end
	end

	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for key, pass in Config.GamePasses do
			if pass.id > 0 and pass.id == passId then
				ownedPasses[player] = ownedPasses[player] or {}
				ownedPasses[player][key] = true
				Net.notify(player, "Thanks for buying " .. pass.label .. "!", Net.Colors.Good, "Hype")
				publishPasses(player)
			end
		end
	end)
end

return MonetizationService
