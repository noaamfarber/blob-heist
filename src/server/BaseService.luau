-- BaseService: owns the player bases, the blobs on their pads, pad unlocks, income, selling and locking.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local BlobModel = require(ReplicatedStorage.Shared.BlobModel)
local DataService = require(script.Parent.DataService)
local Map = require(script.Parent.Map)
local Net = require(script.Parent.Net)

local BaseService = {}

-- Hooks wired up by the main script (so modules don't require each other in a loop)
BaseService.onSteal = nil :: ((Player, any, number) -> ())?
BaseService.onBlobAdded = nil :: ((Player, string, string) -> ())? -- (player, blobKey, "buy" | "steal")
BaseService.onLocked = nil :: ((Player) -> ())?
BaseService.getIncomeMultiplier = function(_player: Player): number
	return 1
end
BaseService.getPermanentMultiplier = function(_player: Player): number
	return 1
end

export type Pad = {
	part: BasePart,
	gui: BillboardGui,
	label: TextLabel,
	unlockPrompt: ProximityPrompt,
	blobKey: string?, -- the blob that belongs on this pad (still set while a thief carries it)
	model: Model?, -- the blob model sitting on the pad
	inTransit: boolean, -- true while a thief is carrying this blob
}

export type Base = {
	model: Model,
	cf: CFrame,
	color: Color3,
	owner: Player?,
	pads: { Pad },
	unlocked: number,
	locked: boolean,
	lockEndsAt: number,
	lockReadyAt: number,
	shield: BasePart,
	signTitle: TextLabel,
	signIncome: TextLabel,
	lockLabel: TextLabel,
	blobFolder: Folder,
}

local LOCKED_PAD_COLOR = Color3.fromRGB(75, 75, 88)

local bases: { Base } = {}
local byPlayer: { [Player]: Base } = {}
local lastShieldPush: { [Player]: number } = {}

local function fireHook(hook: any, ...: any)
	if hook then
		local ok, err = pcall(hook, ...)
		if not ok then
			warn("[BaseService] Hook failed:", err)
		end
	end
end

local function findFreePad(base: Base): number?
	for index = 1, base.unlocked do
		local pad = base.pads[index]
		if pad and pad.blobKey == nil then
			return index
		end
	end
	return nil
end
BaseService.findFreePad = findFreePad

-- Copies the blobs on the pads into the owner's save data.
local function syncData(base: Base)
	if not base.owner then
		return
	end
	local list = {}
	for _, pad in base.pads do
		if pad.blobKey then
			table.insert(list, pad.blobKey)
		end
	end
	DataService.setBlobs(base.owner, list)
end

local function makePrompt(parent: Instance, kind: string, base: Base, actionText: string, objectText: string, hold: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	-- The client reads these to decide which prompts each player should see.
	prompt:SetAttribute("Kind", kind)
	prompt:SetAttribute("BaseName", base.model.Name)
	CollectionService:AddTag(prompt, "GamePrompt")
	prompt.Parent = parent
	return prompt
end

local function setLocked(base: Base, locked: boolean)
	base.locked = locked
	base.model:SetAttribute("Locked", locked)
	base.shield.Transparency = if locked then 0.55 else 1
end

-- Updates how every pad looks: unlocked, the next one you can buy, or locked.
local function refreshPads(base: Base)
	for index, pad in base.pads do
		local unlocked = base.owner == nil or index <= base.unlocked
		local isNext = base.owner ~= nil and index == base.unlocked + 1
		pad.part.Color = if unlocked then base.color else LOCKED_PAD_COLOR
		pad.part.Transparency = if unlocked then 0.35 else 0.6
		pad.unlockPrompt:SetAttribute("Unlockable", isNext)
		-- Only the next pad you can buy gets a label (gray pads are clearly locked anyway)
		if isNext then
			local cost = Config.PadUnlockCosts[index] or 0
			pad.unlockPrompt.ObjectText = "Costs " .. Config.formatCash(cost)
			pad.label.Text = "UNLOCK " .. Config.formatCash(cost)
			pad.label.TextColor3 = Color3.fromRGB(255, 220, 90)
			pad.gui.Enabled = true
		else
			pad.gui.Enabled = false
		end
	end
end

local function placeBlob(base: Base, padIndex: number, blobKey: string)
	local pad = base.pads[padIndex]
	local blob = Config.parseBlobKey(blobKey)
	local model = BlobModel.build(blobKey)
	BlobModel.setInfo(model, "+" .. Config.formatCash(Config.getBlobIncome(blobKey)) .. "/s")
	model:PivotTo(pad.part.CFrame * CFrame.new(0, 0.25 + blob.size * 0.41, 0))
	model:SetAttribute("Phase", math.random() * 10)

	local body = model.PrimaryPart :: BasePart
	local displayName = Config.getBlobDisplayName(blobKey)
	local sellPrice = math.floor(Config.getBlobPrice(blobKey) * Config.SellRefund)

	local sellPrompt = makePrompt(body, "Sell", base, "Sell", displayName .. " for " .. Config.formatCash(sellPrice), 0.6)
	sellPrompt.Triggered:Connect(function(player)
		if player == base.owner and pad.model == model then
			BaseService.sellPad(player, padIndex)
		end
	end)

	local stealPrompt = makePrompt(body, "Steal", base, "Steal", displayName, Config.StealHoldTime)
	stealPrompt.Triggered:Connect(function(player)
		if pad.model == model and BaseService.onSteal then
			BaseService.onSteal(player, base, padIndex)
		end
	end)

	CollectionService:AddTag(model, "PadBlob") -- clients make it bounce
	model.Parent = base.blobFolder
	pad.blobKey = blobKey
	pad.model = model
	pad.inTransit = false
end

--------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------

function BaseService.getBase(player: Player): Base?
	return byPlayer[player]
end

function BaseService.getAllBases(): { Base }
	return bases
end

function BaseService.getSpawnCFrame(base: Base): CFrame
	return base.cf * CFrame.new(0, 4, -12)
end

function BaseService.isInside(base: Base, position: Vector3): boolean
	local localPos = base.cf:PointToObjectSpace(position)
	return math.abs(localPos.X) <= Map.BASE_HALF and math.abs(localPos.Z) <= Map.BASE_HALF and localPos.Y < 25
end

function BaseService.assign(player: Player): Base?
	local data = DataService.get(player)
	if not data then
		return nil
	end
	for _, base in bases do
		if base.owner == nil then
			base.owner = player
			byPlayer[player] = base
			-- Make sure there's a pad for every saved blob
			base.unlocked = math.clamp(math.max(data.padsUnlocked, #data.blobs), Config.StartingPads, Config.PadsPerBase)
			data.padsUnlocked = base.unlocked
			base.model:SetAttribute("OwnerUserId", player.UserId)
			base.signTitle.Text = player.DisplayName .. "'s Base"
			base.signIncome.Text = "+$0/s"
			player:SetAttribute("BaseName", base.model.Name)

			for index, blobKey in data.blobs do
				if index > base.unlocked then
					break
				end
				placeBlob(base, index, blobKey)
			end
			syncData(base)
			refreshPads(base)
			return base
		end
	end
	return nil
end

-- Frees the base. Does NOT touch save data (call DataService.save separately).
function BaseService.release(player: Player)
	local base = byPlayer[player]
	byPlayer[player] = nil
	lastShieldPush[player] = nil
	if not base then
		return
	end
	for _, pad in base.pads do
		if pad.model then
			pad.model:Destroy()
		end
		pad.model = nil
		pad.blobKey = nil
		pad.inTransit = false
	end
	base.owner = nil
	base.unlocked = 0
	setLocked(base, false)
	base.lockReadyAt = 0
	base.model:SetAttribute("OwnerUserId", 0)
	base.signTitle.Text = "Empty Base"
	base.signIncome.Text = ""
	base.lockLabel.Text = ""
	refreshPads(base)
end

function BaseService.tryBuy(player: Player, blobKey: string): boolean
	local base = byPlayer[player]
	if not base or not Config.isValidBlobKey(blobKey) then
		return false
	end
	local displayName = Config.getBlobDisplayName(blobKey)
	local padIndex = findFreePad(base)
	if not padIndex then
		if base.unlocked < Config.PadsPerBase then
			Net.notify(player, "Your pads are full! Unlock a new pad or sell a blob.", Net.Colors.Bad, "Bad")
		else
			Net.notify(player, "Your base is full! Sell a blob to make room.", Net.Colors.Bad, "Bad")
		end
		return false
	end
	local price = Config.getBlobPrice(blobKey)
	if not DataService.trySpend(player, price) then
		Net.notify(player, "Not enough cash! " .. displayName .. " costs " .. Config.formatCash(price), Net.Colors.Bad, "Bad")
		return false
	end
	placeBlob(base, padIndex, blobKey)
	syncData(base)

	local blob, mutation = Config.parseBlobKey(blobKey)
	local color = if mutation then mutation.color else Config.RarityByName[blob.rarity].color
	Net.notify(player, "You got " .. displayName .. "!", color, "Buy")
	fireHook(BaseService.onBlobAdded, player, blobKey, "buy")
	return true
end

function BaseService.sellPad(player: Player, padIndex: number): boolean
	local base = byPlayer[player]
	local pad = base and base.pads[padIndex]
	if not base or not pad or not pad.blobKey or pad.inTransit or not pad.model then
		return false
	end
	local blobKey = pad.blobKey
	local sellPrice = math.floor(Config.getBlobPrice(blobKey) * Config.SellRefund)
	pad.model:Destroy()
	pad.model = nil
	pad.blobKey = nil
	DataService.addCash(player, sellPrice)
	syncData(base)
	Net.notify(player, "Sold " .. Config.getBlobDisplayName(blobKey) .. " for " .. Config.formatCash(sellPrice), Net.Colors.Good, "Cash")
	return true
end

function BaseService.tryUnlockPad(player: Player, padIndex: number): boolean
	local base = byPlayer[player]
	local data = DataService.get(player)
	if not base or not data then
		return false
	end
	if padIndex ~= base.unlocked + 1 or padIndex > Config.PadsPerBase then
		return false
	end
	local cost = Config.PadUnlockCosts[padIndex] or 0
	if not DataService.trySpend(player, cost) then
		Net.notify(player, "Not enough cash! This pad costs " .. Config.formatCash(cost), Net.Colors.Bad, "Bad")
		return false
	end
	base.unlocked = padIndex
	data.padsUnlocked = padIndex
	DataService.syncStats(player)
	refreshPads(base)
	Net.notify(player, ("Pad unlocked! You can hold %d blobs now."):format(padIndex), Net.Colors.Good, "Buy")
	return true
end

function BaseService.tryLock(player: Player): boolean
	local base = byPlayer[player]
	if not base then
		return false
	end
	local now = os.clock()
	if base.locked then
		Net.notify(player, "Your base is already locked!")
		return false
	end
	if now < base.lockReadyAt then
		Net.notify(player, ("Lock is recharging... %ds"):format(math.ceil(base.lockReadyAt - now)), Net.Colors.Bad, "Bad")
		return false
	end
	base.lockEndsAt = now + Config.LockDuration
	base.lockReadyAt = now + Config.LockCooldown
	setLocked(base, true)
	Net.notify(player, ("Base locked for %d seconds!"):format(Config.LockDuration), Net.Colors.Good, "Buy")
	fireHook(BaseService.onLocked, player)
	return true
end

function BaseService.resetLockCooldown(player: Player)
	local base = byPlayer[player]
	if base then
		base.lockReadyAt = 0
		Net.notify(player, "Your lock is recharged!", Net.Colors.Good, "Buy")
	end
end

-- Removes every blob from the player's base (used by rebirth).
function BaseService.clearBlobs(player: Player)
	local base = byPlayer[player]
	if not base then
		return
	end
	for _, pad in base.pads do
		if pad.model then
			pad.model:Destroy()
		end
		pad.model = nil
		pad.blobKey = nil
		pad.inTransit = false
	end
	syncData(base)
end

-- Theft step 1: the blob leaves its pad (the pad stays reserved until the theft ends).
function BaseService.removeForTheft(base: Base, padIndex: number): string?
	local pad = base.pads[padIndex]
	if not pad or not pad.blobKey or pad.inTransit then
		return nil
	end
	pad.inTransit = true
	if pad.model then
		pad.model:Destroy()
		pad.model = nil
	end
	return pad.blobKey
end

-- Theft failed: put the blob back on its pad.
function BaseService.returnFromTheft(base: Base, padIndex: number)
	local pad = base.pads[padIndex]
	if not pad or not pad.inTransit then
		return
	end
	if base.owner and pad.blobKey then
		placeBlob(base, padIndex, pad.blobKey)
	else
		pad.blobKey = nil
		pad.inTransit = false
	end
end

-- Theft worked: move the blob into the thief's base. Returns false if the thief's base is full.
function BaseService.completeTheft(fromBase: Base, padIndex: number, toBase: Base): boolean
	local pad = fromBase.pads[padIndex]
	local thief = toBase.owner
	if not pad or not pad.inTransit or not pad.blobKey or not thief then
		return false
	end
	local toIndex = findFreePad(toBase)
	if not toIndex then
		return false
	end
	local blobKey = pad.blobKey
	pad.blobKey = nil
	pad.inTransit = false
	syncData(fromBase)
	placeBlob(toBase, toIndex, blobKey)
	syncData(toBase)
	fireHook(BaseService.onBlobAdded, thief, blobKey, "steal")
	return true
end

--------------------------------------------------------------------------------
-- Setup
--------------------------------------------------------------------------------

local function setupBase(entry: { model: Model, cf: CFrame, color: Color3 })
	local model = entry.model
	local sign = model:FindFirstChild("Sign") :: any
	local lockButton = model:FindFirstChild("LockButton") :: BasePart
	local base: Base = {
		model = model,
		cf = entry.cf,
		color = entry.color,
		owner = nil,
		pads = {},
		unlocked = 0,
		locked = false,
		lockEndsAt = 0,
		lockReadyAt = 0,
		shield = model:FindFirstChild("Shield") :: BasePart,
		signTitle = sign.SurfaceGui.Title,
		signIncome = sign.SurfaceGui.Income,
		lockLabel = (lockButton :: any).LockGui.TextLabel,
		blobFolder = model:FindFirstChild("Blobs") :: Folder,
	}

	local padsFolder = model:FindFirstChild("Pads") :: Folder
	for i = 1, Config.PadsPerBase do
		local padPart = padsFolder:FindFirstChild("Pad" .. i) :: BasePart
		local gui = padPart:FindFirstChild("PadGui") :: BillboardGui
		local unlockPrompt = makePrompt(padPart, "Unlock", base, "Unlock Pad", "", 0.5)
		unlockPrompt:SetAttribute("Unlockable", false)
		unlockPrompt.Triggered:Connect(function(player)
			if player == base.owner then
				BaseService.tryUnlockPad(player, i)
			end
		end)
		base.pads[i] = {
			part = padPart,
			gui = gui,
			label = gui:FindFirstChild("TextLabel") :: TextLabel,
			unlockPrompt = unlockPrompt,
			blobKey = nil,
			model = nil,
			inTransit = false,
		}
	end

	-- Lock button
	local lockPrompt = makePrompt(lockButton, "Lock", base, "Lock Base", "Shield", 0)
	lockPrompt.Triggered:Connect(function(player)
		if player == base.owner then
			BaseService.tryLock(player)
		end
	end)

	-- A locked shield throws intruders back out
	base.shield.Touched:Connect(function(hit)
		if not base.locked then
			return
		end
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player or player == base.owner then
			return
		end
		local now = os.clock()
		if lastShieldPush[player] and now - lastShieldPush[player] < 0.5 then
			return
		end
		lastShieldPush[player] = now
		character:PivotTo(base.cf * CFrame.new(0, 4, -(Map.BASE_HALF + 8)))
		Net.notify(player, "That base is locked!", Net.Colors.Bad, "Bad")
	end)

	refreshPads(base)
	table.insert(bases, base)
end

local function payIncome(base: Base)
	local owner = base.owner
	if not owner or not owner.Parent then
		return
	end
	local raw = 0
	for _, pad in base.pads do
		if pad.blobKey and not pad.inTransit then
			raw += Config.getBlobIncome(pad.blobKey)
		end
	end
	local multiplier = BaseService.getIncomeMultiplier(owner)
	local income = raw * multiplier
	owner:SetAttribute("Income", income)
	owner:SetAttribute("Multiplier", multiplier)
	local data = DataService.get(owner)
	if data then
		data.lastIncome = raw * BaseService.getPermanentMultiplier(owner)
	end
	if income > 0 then
		DataService.addCash(owner, income)
	end
	local text = "+" .. Config.formatCash(income) .. "/s"
	if base.signIncome.Text ~= text then
		base.signIncome.Text = text
	end
end

local function updateLock(base: Base, now: number)
	if base.locked and now >= base.lockEndsAt then
		setLocked(base, false)
		if base.owner then
			Net.notify(base.owner, "Your base is UNLOCKED. Watch out for thieves!", Net.Colors.Bad, "Bad")
		end
	end
	local text
	if not base.owner then
		text = ""
	elseif base.locked then
		text = ("LOCKED %ds"):format(math.ceil(base.lockEndsAt - now))
	elseif now < base.lockReadyAt then
		text = ("Recharging %ds"):format(math.ceil(base.lockReadyAt - now))
	else
		text = "LOCK READY"
	end
	if base.lockLabel.Text ~= text then
		base.lockLabel.Text = text
	end
end

function BaseService.init(entries: { { model: Model, cf: CFrame, color: Color3 } })
	for _, entry in entries do
		setupBase(entry)
	end

	-- Income: every second, every blob pays its owner
	task.spawn(function()
		while true do
			task.wait(1)
			for _, base in bases do
				local ok, err = pcall(payIncome, base)
				if not ok then
					warn("[BaseService] Income error:", err)
				end
			end
		end
	end)

	-- Lock timers and button labels
	task.spawn(function()
		while true do
			local now = os.clock()
			for _, base in bases do
				local ok, err = pcall(updateLock, base, now)
				if not ok then
					warn("[BaseService] Lock error:", err)
				end
			end
			task.wait(0.25)
		end
	end)
end

return BaseService
