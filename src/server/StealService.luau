-- StealService: grabbing blobs from other bases, carrying them home, and getting caught.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local BlobModel = require(ReplicatedStorage.Shared.BlobModel)
local BaseService = require(script.Parent.BaseService)
local Net = require(script.Parent.Net)

local StealService = {}

-- Hook wired by the main script (the Fast Thief gamepass changes this)
StealService.getCarrySpeed = function(_player: Player): number
	return Config.CarryWalkSpeed
end

type Theft = {
	victimBase: any,
	thiefBase: any,
	padIndex: number,
	blobKey: string,
	model: Model,
	highlight: Highlight,
}

local active: { [Player]: Theft } = {}
local carriedFolder: Instance = workspace

local function getAliveRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid and root and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

-- Tells the victim's client who is robbing them (it shows an alarm).
local function updateAlarm(victimBase)
	local victim = victimBase.owner
	if not victim then
		return
	end
	local thiefName = nil
	for thief, theft in active do
		if theft.victimBase == victimBase then
			thiefName = thief.DisplayName
			break
		end
	end
	victim:SetAttribute("RobbedBy", thiefName)
end

-- outcome: "success" | "caught" | "bonked" | "dropped" | "cancelled"
local function finish(thief: Player, outcome: string, by: Player?)
	local theft = active[thief]
	if not theft then
		return
	end
	active[thief] = nil

	theft.model:Destroy()
	theft.highlight:Destroy()
	thief:SetAttribute("Carrying", nil)
	local _, humanoid = getAliveRoot(thief)
	if humanoid then
		humanoid.WalkSpeed = Config.NormalWalkSpeed
	end

	local victim = theft.victimBase.owner
	local blobName = Config.getBlobDisplayName(theft.blobKey)

	if outcome == "success" then
		if BaseService.completeTheft(theft.victimBase, theft.padIndex, theft.thiefBase) then
			Net.notify(thief, "You stole " .. blobName .. "!", Net.Colors.Good, "Buy")
			if victim then
				Net.notify(victim, thief.DisplayName .. " stole your " .. blobName .. "!", Net.Colors.Bad, "Bad")
			end
		else
			-- The thief's pads filled up while they were carrying it
			BaseService.returnFromTheft(theft.victimBase, theft.padIndex)
			Net.notify(thief, "Your pads are full! The blob ran back home.", Net.Colors.Bad, "Bad")
		end
	else
		BaseService.returnFromTheft(theft.victimBase, theft.padIndex)
		if outcome == "caught" then
			Net.notify(thief, "You got caught! " .. blobName .. " went back home.", Net.Colors.Bad, "Bad")
			if victim then
				Net.notify(victim, "You caught " .. thief.DisplayName .. "! " .. blobName .. " is safe.", Net.Colors.Good, "Buy")
			end
		elseif outcome == "bonked" then
			Net.notify(thief, "BONK! You dropped " .. blobName .. "!", Net.Colors.Bad, "Bad")
			if victim then
				Net.notify(victim, blobName .. " was knocked loose and went back home!", Net.Colors.Good, "Buy")
			end
			if by and by ~= victim then
				Net.notify(by, "You knocked " .. blobName .. " out of " .. thief.DisplayName .. "'s hands!", Net.Colors.Good, "Buy")
			end
		elseif outcome == "dropped" then
			Net.notify(thief, "You dropped " .. blobName .. "!", Net.Colors.Bad, "Bad")
			if victim then
				Net.notify(victim, blobName .. " made it back home!", Net.Colors.Good, "Buy")
			end
		end
	end

	updateAlarm(theft.victimBase)
end

function StealService.tryStart(thief: Player, victimBase, padIndex: number)
	if active[thief] then
		Net.notify(thief, "You're already carrying a blob!", Net.Colors.Bad, "Bad")
		return
	end
	local thiefBase = BaseService.getBase(thief)
	if not thiefBase or thiefBase == victimBase or not victimBase.owner then
		return
	end
	if victimBase.locked then
		Net.notify(thief, "That base is locked!", Net.Colors.Bad, "Bad")
		return
	end
	if not BaseService.findFreePad(thiefBase) then
		Net.notify(thief, "Your pads are full! Sell a blob or unlock a pad before stealing.", Net.Colors.Bad, "Bad")
		return
	end
	local root, humanoid = getAliveRoot(thief)
	local pad = victimBase.pads[padIndex]
	if not root or not humanoid or not pad then
		return
	end
	if (root.Position - pad.part.Position).Magnitude > 15 then
		return -- too far away (anti-exploit)
	end

	local blobKey = BaseService.removeForTheft(victimBase, padIndex)
	if not blobKey then
		return
	end
	local blob = Config.parseBlobKey(blobKey)

	-- Build a copy of the blob and hold it above the thief's head
	local model = BlobModel.build(blobKey)
	BlobModel.setInfo(model, "STOLEN!")
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = false
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.Massless = true
		end
	end
	model:PivotTo(root.CFrame * CFrame.new(0, 3 + blob.size * 0.41, 0))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = model.PrimaryPart
	weld.Parent = model.PrimaryPart
	model.Parent = carriedFolder

	-- Everyone can see thieves through walls
	local highlight = Instance.new("Highlight")
	highlight.Name = "ThiefHighlight"
	highlight.FillColor = Color3.fromRGB(255, 50, 50)
	highlight.FillTransparency = 0.75
	highlight.OutlineColor = Color3.fromRGB(255, 70, 70)
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = thief.Character

	humanoid.WalkSpeed = StealService.getCarrySpeed(thief)
	thief:SetAttribute("Carrying", blobKey)
	active[thief] = {
		victimBase = victimBase,
		thiefBase = thiefBase,
		padIndex = padIndex,
		blobKey = blobKey,
		model = model,
		highlight = highlight,
	}
	updateAlarm(victimBase)

	Net.notify(thief, "Run back to your base!", Net.Colors.Hype, "Hype")
	Net.notify(victimBase.owner, thief.DisplayName .. " is stealing your " .. Config.getBlobDisplayName(blobKey) .. "! Bonk them!", Net.Colors.Bad, "Alarm")
end

function StealService.isCarrying(player: Player): boolean
	return active[player] ~= nil
end

-- Someone hit the thief with a bat: they drop the blob.
function StealService.knockLoose(thief: Player, by: Player?)
	if active[thief] then
		finish(thief, "bonked", by)
	end
end

-- The thief left the game.
function StealService.cancelThief(player: Player)
	finish(player, "cancelled")
end

-- Ends every theft from this base (the owner left or rebirthed).
function StealService.cancelFromBase(base, message: string)
	for thief, theft in active do
		if theft.victimBase == base then
			finish(thief, "cancelled")
			Net.notify(thief, message, Net.Colors.Bad, "Bad")
		end
	end
end

function StealService.start(mapFolder: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "CarriedBlobs"
	folder.Parent = mapFolder
	carriedFolder = folder

	RunService.Heartbeat:Connect(function()
		for thief, theft in active do
			local root = getAliveRoot(thief)
			if not root or theft.model.PrimaryPart == nil then
				finish(thief, "dropped")
			elseif BaseService.isInside(theft.thiefBase, root.Position) then
				finish(thief, "success")
			else
				local victim = theft.victimBase.owner
				local victimRoot = victim and getAliveRoot(victim)
				if victimRoot and (victimRoot.Position - root.Position).Magnitude <= Config.TagDistance then
					finish(thief, "caught")
				end
			end
		end
	end)
end

return StealService
