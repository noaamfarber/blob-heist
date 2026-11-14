-- World: client-side visuals in the 3D world: moving conveyor stripes, bouncing blobs,
-- rainbow colors, the guide arrow, getting bonked and "BONK!" pop-ups.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientNet = require(script.Parent.ClientNet)
local Sounds = require(script.Parent.Sounds)

local player = Players.LocalPlayer

local World = {}

local effectsFolder: Folder

local function waitForAttribute(instance: Instance, name: string): any
	local value = instance:GetAttribute(name)
	while value == nil do
		instance:GetAttributeChangedSignal(name):Wait()
		value = instance:GetAttribute(name)
	end
	return value
end

local function effectPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

--------------------------------------------------------------------------------
-- Conveyor stripes that slide along with the belt
--------------------------------------------------------------------------------
local function setupStripes()
	local startX = waitForAttribute(workspace, "ConveyorStartX")
	local endX = waitForAttribute(workspace, "ConveyorEndX")
	local topY = waitForAttribute(workspace, "ConveyorTopY")
	local spacing = 8
	local stripes = {}
	for i = 1, math.floor((endX - startX) / spacing) do
		local stripe = effectPart("BeltStripe")
		stripe.Material = Enum.Material.Neon
		stripe.Color = Color3.fromRGB(255, 205, 60)
		stripe.Transparency = 0.55
		stripe.Size = Vector3.new(0.5, 0.06, 8.6)
		stripe.Parent = effectsFolder
		stripes[i] = stripe
	end
	RunService.RenderStepped:Connect(function()
		local speed = workspace:GetAttribute("ConveyorSpeed") or Config.ConveyorSpeed
		local offset = (workspace:GetServerTimeNow() * speed) % spacing
		for i, stripe in stripes do
			stripe.CFrame = CFrame.new(startX + offset + (i - 1) * spacing, topY + 0.03, 0)
		end
	end)
end

--------------------------------------------------------------------------------
-- Blob animations
--------------------------------------------------------------------------------
local function setupBlobAnimations()
	local conveyorBlobs: { [Instance]: boolean } = {}
	local padBlobs: { [Instance]: any } = {} -- true until we know its resting CFrame
	local rainbowBlobs: { [Instance]: number } = {}

	local function track(tag: string, set: { [Instance]: any }, makeValue: () -> any)
		for _, instance in CollectionService:GetTagged(tag) do
			set[instance] = makeValue()
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
			set[instance] = makeValue()
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
			set[instance] = nil
		end)
	end
	track("ConveyorBlob", conveyorBlobs, function()
		return true
	end)
	track("PadBlob", padBlobs, function()
		return true
	end)
	track("RainbowBlob", rainbowBlobs, function()
		return math.random()
	end)

	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local serverNow = workspace:GetServerTimeNow()
		local speed = workspace:GetAttribute("ConveyorSpeed") or Config.ConveyorSpeed

		-- Smooth conveyor movement (the server only updates 10x per second)
		for model in conveyorBlobs do
			local body = (model :: Model).PrimaryPart
			local x0 = model:GetAttribute("X0")
			local t0 = model:GetAttribute("T0")
			if body and x0 and t0 then
				local phase = model:GetAttribute("Phase") or 0
				local hop = math.abs(math.sin(t * 5 + phase)) * 0.4
				local position = Vector3.new(x0 + speed * (serverNow - t0), (model:GetAttribute("Y") or 0) + hop, model:GetAttribute("Z") or 0)
				body.CFrame = CFrame.lookAt(position, position + Vector3.xAxis)
			end
		end

		-- Blobs on pads bob and wiggle
		for model, rest in padBlobs do
			local body = (model :: Model).PrimaryPart
			if body then
				if rest == true then
					rest = body.CFrame
					padBlobs[model] = rest
				end
				local phase = model:GetAttribute("Phase") or 0
				local bob = math.abs(math.sin(t * 3 + phase)) * 0.25
				body.CFrame = rest * CFrame.new(0, bob, 0) * CFrame.Angles(0, math.sin(t * 1.5 + phase) * 0.2, 0)
			end
		end

		-- Rainbow blobs cycle through every color
		for model, offset in rainbowBlobs do
			local body = (model :: Model).PrimaryPart
			if body then
				body.Color = Color3.fromHSV((t * 0.25 + offset) % 1, 0.65, 1)
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- Guide beam: points to where you should go (tutorial, or home while carrying)
--------------------------------------------------------------------------------
local function setupGuideBeam()
	local target = effectPart("GuideTarget")
	target.Transparency = 1
	target.Size = Vector3.new(0.2, 0.2, 0.2)
	target.Parent = effectsFolder
	local targetAttachment = Instance.new("Attachment")
	targetAttachment.Parent = target

	local beam = Instance.new("Beam")
	beam.Attachment1 = targetAttachment
	beam.FaceCamera = true
	beam.Width0 = 0.7
	beam.Width1 = 0.7
	beam.LightEmission = 1
	beam.Segments = 1
	beam.Transparency = NumberSequence.new(0.25)
	beam.Enabled = false
	beam.Parent = target

	local function attach(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if root then
			local attachment = Instance.new("Attachment")
			attachment.Name = "GuideAttachment"
			attachment.Parent = root
			beam.Attachment0 = attachment
		end
	end
	if player.Character then
		task.spawn(attach, player.Character)
	end
	player.CharacterAdded:Connect(attach)

	local basesFolder = workspace:WaitForChild("Map"):WaitForChild("Bases")

	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local baseName = player:GetAttribute("BaseName")
		local base = baseName and basesFolder:FindFirstChild(baseName)
		local goal: Vector3? = nil
		local color = Color3.fromRGB(255, 220, 80)

		if player:GetAttribute("Carrying") then
			local floor = base and base:FindFirstChild("Floor") :: BasePart?
			if floor then
				goal = floor.Position + Vector3.new(0, 2, 0)
				color = Color3.fromRGB(110, 255, 140)
			end
		else
			local step = player:GetAttribute("Tutorial")
			if step == 1 and root then
				local startX = workspace:GetAttribute("ConveyorStartX")
				local endX = workspace:GetAttribute("ConveyorEndX")
				local topY = workspace:GetAttribute("ConveyorTopY") or 1
				if startX and endX then
					goal = Vector3.new(math.clamp(root.Position.X, startX + 10, endX - 10), topY + 2, 0)
				end
			elseif step == 2 then
				local button = base and base:FindFirstChild("LockButton") :: BasePart?
				if button then
					goal = button.Position + Vector3.new(0, 1.5, 0)
					color = Color3.fromRGB(255, 90, 90)
				end
			end
		end

		local attachment = beam.Attachment0
		if goal and root and attachment and attachment.Parent == root then
			target.CFrame = CFrame.new(goal)
			beam.Color = ColorSequence.new(color)
			beam.Enabled = true
		else
			beam.Enabled = false
		end
	end)
end

--------------------------------------------------------------------------------
-- Getting bonked
--------------------------------------------------------------------------------
local knockToken = 0
local function knockback(velocity: Vector3, duration: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	knockToken += 1
	local token = knockToken
	humanoid.PlatformStand = true
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), math.random(-3, 3), math.random(-6, 6))
	Sounds.play("Ouch")
	task.delay(duration, function()
		if token == knockToken and humanoid.Parent and humanoid.Health > 0 then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

local function bonk(position: Vector3)
	local anchor = effectPart("Bonk")
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(position + Vector3.new(0, 2.5, 0))
	anchor.Parent = effectsFolder

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(150, 54)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = "BONK!"
	label.TextColor3 = Color3.fromRGB(255, 220, 60)
	label.TextStrokeTransparency = 0
	label.Rotation = math.random(-15, 15)
	label.Parent = gui

	TweenService:Create(gui, TweenInfo.new(0.8), { StudsOffset = Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 0.9)
end

function World.start()
	effectsFolder = Instance.new("Folder")
	effectsFolder.Name = "ClientEffects"
	effectsFolder.Parent = workspace

	ClientNet.on("Knockback", knockback)
	ClientNet.on("Bonk", bonk)
	setupBlobAnimations()
	task.spawn(setupStripes)
	task.spawn(setupGuideBeam)
end

return World
