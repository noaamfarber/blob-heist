-- ConveyorService: spawns random blobs (sometimes mutated!) that ride the conveyor.
-- The server moves them 10 times a second; clients animate them smoothly in between.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local BlobModel = require(ReplicatedStorage.Shared.BlobModel)
local BaseService = require(script.Parent.BaseService)
local Net = require(script.Parent.Net)

local ConveyorService = {}

-- Hooks wired by the main script (events change these)
ConveyorService.getEventLuck = function(): number
	return 1
end
ConveyorService.getEventMutationBoost = function(): number
	return 1
end

type Item = {
	model: Model,
	body: BasePart,
	blobKey: string,
	x0: number, -- position at time t0
	t0: number,
	y: number,
	gone: boolean,
}

local items: { Item } = {}
local rng = Random.new()
local productLuckEndsAt = 0 -- server time when the "Server Luck" product wears off
local speed = Config.ConveyorSpeed
local spawnInterval = Config.SpawnInterval
local info: { startX: number, endX: number, topY: number, z: number }
local folder: Folder

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function positionAt(item: Item, t: number): number
	return item.x0 + speed * (t - item.t0)
end

local function getLuck(): number
	local luck = ConveyorService.getEventLuck()
	if serverNow() < productLuckEndsAt then
		luck *= Config.ProductLuckMultiplier
	end
	return luck
end

local function rollRarity(): string
	local luck = getLuck()
	local weights = {}
	local total = 0
	for i, rarity in Config.Rarities do
		local weight = rarity.weight
		if i > 1 then
			weight *= luck -- luck boosts everything except Common
		end
		weights[i] = weight
		total += weight
	end
	local roll = rng:NextNumber() * total
	for i, rarity in Config.Rarities do
		roll -= weights[i]
		if roll <= 0 then
			return rarity.name
		end
	end
	return Config.Rarities[1].name
end

local function rollMutation(): string?
	local boost = ConveyorService.getEventMutationBoost()
	for i = #Config.Mutations, 1, -1 do -- rarest first
		local mutation = Config.Mutations[i]
		if rng:NextNumber() < mutation.chance * boost then
			return mutation.name
		end
	end
	return nil
end

local function spawnBlob()
	local pool = Config.BlobsByRarity[rollRarity()] or Config.BlobsByRarity[Config.Rarities[1].name]
	local blob = pool[rng:NextInteger(1, #pool)]
	local blobKey = Config.makeBlobKey(blob.id, rollMutation())
	local _, mutation = Config.parseBlobKey(blobKey)
	local price = Config.getBlobPrice(blobKey)

	local model = BlobModel.build(blobKey)
	BlobModel.setInfo(model, Config.formatCash(price) .. "  |  +" .. Config.formatCash(Config.getBlobIncome(blobKey)) .. "/s")

	local item: Item = {
		model = model,
		body = model.PrimaryPart :: BasePart,
		blobKey = blobKey,
		x0 = info.startX,
		t0 = serverNow(),
		y = info.topY + blob.size * 0.41 + 0.25,
		gone = false,
	}
	model:SetAttribute("X0", item.x0)
	model:SetAttribute("T0", item.t0)
	model:SetAttribute("Y", item.y)
	model:SetAttribute("Z", info.z)
	model:SetAttribute("Phase", rng:NextNumber() * 10)
	CollectionService:AddTag(model, "ConveyorBlob")

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Buy"
	prompt.ObjectText = model.Name .. " (" .. Config.formatCash(price) .. ")"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Kind", "Buy")
	CollectionService:AddTag(prompt, "GamePrompt")
	prompt.Parent = item.body
	prompt.Triggered:Connect(function(player)
		if item.gone then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (root.Position - item.body.Position).Magnitude > 18 then
			return -- too far away (anti-exploit)
		end
		-- tryBuy never yields, so two players can't buy the same blob
		if BaseService.tryBuy(player, blobKey) then
			item.gone = true
			model:Destroy()
		end
	end)

	local position = Vector3.new(item.x0, item.y, info.z)
	item.body.CFrame = CFrame.lookAt(position, position + Vector3.xAxis)
	model.Parent = folder
	table.insert(items, item)

	-- Hype for the rare ones
	local rank = Config.RarityRank[blob.rarity]
	if rank >= 5 or (mutation and mutation.multiplier >= 3) then
		local color = if mutation then mutation.color else Config.RarityByName[blob.rarity].color
		Net.notifyAll(("A %s %s just appeared on the conveyor!"):format(string.upper(blob.rarity), model.Name), color, "Hype")
	end
end

-- Blob Rush event: speed everything up (or back down).
function ConveyorService.setRush(active: boolean)
	local t = serverNow()
	-- Re-anchor every blob's position so nothing jumps when the speed changes
	for _, item in items do
		if not item.gone then
			item.x0 = positionAt(item, t)
			item.t0 = t
			item.model:SetAttribute("X0", item.x0)
			item.model:SetAttribute("T0", item.t0)
		end
	end
	speed = Config.ConveyorSpeed * (if active then Config.RushSpeedMultiplier else 1)
	spawnInterval = Config.SpawnInterval * (if active then Config.RushSpawnMultiplier else 1)
	workspace:SetAttribute("ConveyorSpeed", speed)
end

-- "Server Luck" product
function ConveyorService.boostLuck(seconds: number)
	productLuckEndsAt = math.max(productLuckEndsAt, serverNow()) + seconds
	workspace:SetAttribute("LuckEndsAt", productLuckEndsAt)
end

function ConveyorService.getItemCount(): number
	return #items
end

function ConveyorService.start(conveyorInfo, mapFolder: Instance)
	info = conveyorInfo
	folder = Instance.new("Folder")
	folder.Name = "ConveyorBlobs"
	folder.Parent = mapFolder

	workspace:SetAttribute("ConveyorStartX", info.startX)
	workspace:SetAttribute("ConveyorEndX", info.endX)
	workspace:SetAttribute("ConveyorTopY", info.topY)
	workspace:SetAttribute("ConveyorSpeed", speed)

	-- Move blobs along (10x per second is plenty, clients smooth it out)
	task.spawn(function()
		while true do
			local t = serverNow()
			for i = #items, 1, -1 do
				local item = items[i]
				if item.gone then
					table.remove(items, i)
					continue
				end
				local x = positionAt(item, t)
				if x >= info.endX then
					item.gone = true
					item.model:Destroy()
					table.remove(items, i)
					continue
				end
				local position = Vector3.new(x, item.y, info.z)
				item.body.CFrame = CFrame.lookAt(position, position + Vector3.xAxis)
			end
			task.wait(0.1)
		end
	end)

	-- Spawn new blobs
	task.spawn(function()
		while true do
			local ok, err = pcall(spawnBlob)
			if not ok then
				warn("[ConveyorService] Spawn failed:", err)
			end
			task.wait(spawnInterval)
		end
	end)
end

return ConveyorService
