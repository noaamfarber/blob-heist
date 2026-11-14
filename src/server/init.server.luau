-- Blob Heist: server entry point. Builds the map, starts every system, handles players joining/leaving.

local Players = game:GetService("Players")

local Net = require(script.Net) -- creates the remotes first, so clients can find them
local Map = require(script.Map)
local DataService = require(script.DataService)
local BaseService = require(script.BaseService)
local ConveyorService = require(script.ConveyorService)
local StealService = require(script.StealService)
local BatService = require(script.BatService)
local EventService = require(script.EventService)
local ProgressService = require(script.ProgressService)
local RewardService = require(script.RewardService)
local MonetizationService = require(script.MonetizationService)

-- Wire the systems together
BaseService.onSteal = StealService.tryStart
BaseService.onBlobAdded = ProgressService.onBlobAdded
BaseService.onLocked = ProgressService.onLocked
BaseService.getIncomeMultiplier = ProgressService.getIncomeMultiplier
BaseService.getPermanentMultiplier = ProgressService.getPermanentMultiplier
StealService.getCarrySpeed = MonetizationService.getCarrySpeed
BatService.getPowerMultiplier = MonetizationService.getBatMultiplier
BatService.onHit = function(attacker, victim)
	StealService.knockLoose(victim, attacker)
end
ConveyorService.getEventLuck = EventService.getLuck
ConveyorService.getEventMutationBoost = EventService.getMutationBoost
ProgressService.hasPass = MonetizationService.hasPass
MonetizationService.onPassesChanged = ProgressService.updateOverhead

-- Things the client can ask for
Net.onRequest("Rebirth", ProgressService.tryRebirth)
Net.onRequest("ClaimGift", RewardService.claimGift)
Net.onRequest("RedeemCode", RewardService.redeemCode)

-- Start everything
local world = Map.build()
DataService.start()
BaseService.init(world.bases)
ConveyorService.start(world.conveyor, world.map)
StealService.start(world.map)
MonetizationService.start()
EventService.startSchedule()

local function onPlayerAdded(player: Player)
	local data = DataService.load(player)
	if not data or not player.Parent then
		DataService.unload(player)
		return -- left while loading
	end

	local base = BaseService.assign(player)
	if not base then
		DataService.unload(player)
		player:Kick("This server is full. Please join another one!")
		return
	end

	-- Every time the character spawns: move it into the base and hand out a bat
	local function onCharacterAdded(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not root then
			return
		end
		if not character.Parent then
			character.AncestryChanged:Wait()
		end
		task.wait(0.1) -- let Roblox finish its own spawn positioning first
		if character.Parent and BaseService.getBase(player) == base then
			character:PivotTo(BaseService.getSpawnCFrame(base))
		end
		BatService.giveBat(player)
		ProgressService.updateOverhead(player)
	end
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end

	ProgressService.onPlayerAdded(player)
	MonetizationService.onPlayerAdded(player) -- checks gamepasses (web call, may take a moment)
	if not player.Parent then
		return
	end
	RewardService.onPlayerReady(player)
	DataService.syncStats(player)

	Net.notify(player, "Welcome to Blob Heist! Buy blobs on the conveyor, then protect them!", Net.Colors.Hype)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	-- Order matters: end thefts first, then clear the base, then save.
	StealService.cancelThief(player)
	local base = BaseService.getBase(player)
	if base then
		StealService.cancelFromBase(base, "The owner left the game and took their blob with them!")
	end
	BaseService.release(player)
	ProgressService.onPlayerRemoving(player)
	RewardService.onPlayerRemoving(player)
	BatService.onPlayerRemoving(player)
	MonetizationService.onPlayerRemoving(player)
	DataService.save(player)
	DataService.unload(player)
end)
