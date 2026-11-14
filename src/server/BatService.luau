-- BatService: everyone gets a bat. Bonking a thief makes them drop the blob they're carrying.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Net)

local BatService = {}

-- Hooks wired by the main script
BatService.getPowerMultiplier = function(_player: Player): number
	return 1
end
BatService.onHit = nil :: ((attacker: Player, victim: Player) -> ())?

local lastSwing: { [Player]: number } = {}

local function newSound(parent: Instance, soundInfo): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = soundInfo.id
	sound.Volume = soundInfo.volume
	sound.PlaybackSpeed = soundInfo.speed
	sound.RollOffMaxDistance = 80
	sound.Parent = parent
	return sound
end

local function batPart(tool: Tool, name: string, shape: Enum.PartType, size: Vector3, color: Color3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Wood
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CFrame = cframe
	part.Parent = tool
	return part
end

local function buildBat(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Bat"
	tool.ToolTip = "Bonk thieves to make them drop your blobs!"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, -0.3, 0)

	local handle = batPart(tool, "Handle", Enum.PartType.Block, Vector3.new(0.4, 1.6, 0.4), Color3.fromRGB(60, 40, 30), CFrame.new())
	local barrel = batPart(tool, "Barrel", Enum.PartType.Cylinder, Vector3.new(2.6, 0.8, 0.8), Color3.fromRGB(215, 160, 95), CFrame.new(0, 2, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local knob = batPart(tool, "Knob", Enum.PartType.Ball, Vector3.new(0.6, 0.6, 0.6), Color3.fromRGB(60, 40, 30), CFrame.new(0, -0.85, 0))
	for _, part in { barrel, knob } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
	end

	newSound(handle, Config.Sounds.Swing).Name = "SwingSound"
	return tool
end

local function hit(attacker: Player, victim: Player, victimRoot: BasePart, direction: Vector3, power: number)
	local velocity = direction * Config.BatPower * power + Vector3.new(0, Config.BatLift * power, 0)
	Net.effect(victim, "Knockback", velocity, Config.KnockdownTime)
	Net.effectAll("Bonk", victimRoot.Position)
	local sound = newSound(victimRoot, Config.Sounds.Hit)
	sound:Play()
	Debris:AddItem(sound, 2)
	if BatService.onHit then
		BatService.onHit(attacker, victim)
	end
end

local function swing(player: Player, tool: Tool)
	local character = tool.Parent
	if not character or Players:GetPlayerFromCharacter(character) ~= player then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root then
		return
	end

	local now = os.clock()
	if now - (lastSwing[player] or 0) < Config.BatCooldown then
		return
	end
	lastSwing[player] = now

	-- The default character animation script plays a slash when it sees this value
	local animation = Instance.new("StringValue")
	animation.Name = "toolanim"
	animation.Value = "Slash"
	animation.Parent = tool
	Debris:AddItem(animation, 1)

	local handle = tool:FindFirstChild("Handle")
	local swingSound = handle and handle:FindFirstChild("SwingSound") :: Sound?
	if swingSound then
		swingSound:Play()
	end

	local power = BatService.getPowerMultiplier(player)
	local range = Config.BatRange * power
	local look = root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	flatLook = if flatLook.Magnitude > 0.01 then flatLook.Unit else Vector3.new(0, 0, -1)

	for _, other in Players:GetPlayers() do
		if other ~= player then
			local otherCharacter = other.Character
			local otherHumanoid = otherCharacter and otherCharacter:FindFirstChildOfClass("Humanoid")
			local otherRoot = otherCharacter and otherCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
			if otherHumanoid and otherHumanoid.Health > 0 and otherRoot then
				local offset = otherRoot.Position - root.Position
				if offset.Magnitude <= range then
					local flat = Vector3.new(offset.X, 0, offset.Z)
					local direction = if flat.Magnitude > 0.01 then flat.Unit else flatLook
					-- Must be roughly in front of you (or right next to you)
					if direction:Dot(flatLook) > 0.25 or flat.Magnitude < 3 then
						hit(player, other, otherRoot, direction, power)
					end
				end
			end
		end
	end
end

-- Gives the player a bat if they don't have one (called every time they spawn).
function BatService.giveBat(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local character = player.Character
	if not backpack then
		return
	end
	if backpack:FindFirstChild("Bat") or (character and character:FindFirstChild("Bat")) then
		return
	end
	local tool = buildBat()
	tool.Activated:Connect(function()
		swing(player, tool)
	end)
	tool.Parent = backpack
end

function BatService.onPlayerRemoving(player: Player)
	lastSwing[player] = nil
end

return BatService
