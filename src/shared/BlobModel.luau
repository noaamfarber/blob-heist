-- BlobModel: builds a cute blob out of plain parts (no uploaded assets needed).

local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent.Config)

local BlobModel = {}

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 120)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 90, 255)),
})

local function newPart(model: Model, name: string, shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Anchored = false
	part.CFrame = cframe
	part.Parent = model
	return part
end

local function weld(root: BasePart, part: BasePart)
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = root
	constraint.Part1 = part
	constraint.Parent = part
end

-- y and height are fractions of the name tag's height
local function textLabel(parent: Instance, name: string, y: number, height: number, color: Color3, font: Enum.Font): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0, y)
	label.Size = UDim2.fromScale(1, height)
	label.Font = font
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Parent = parent
	return label
end

local function addSparkles(body: BasePart, colors: ColorSequence)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "MutationSparkles"
	emitter.Color = colors
	emitter.LightEmission = 1
	emitter.Rate = 6
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = NumberRange.new(1, 3)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = body
end

-- Builds a blob from a blob key ("Gloop" or "Gloop@Gold"). The PrimaryPart ("Body") is
-- anchored and everything else is welded to it. The blob's face points along its LookVector.
function BlobModel.build(blobKey: string): Model
	local blob, mutation = Config.parseBlobKey(blobKey)
	assert(blob, "Unknown blob: " .. tostring(blobKey))
	local rarity = Config.RarityByName[blob.rarity]
	local rank = Config.RarityRank[blob.rarity]
	local s = blob.size
	local halfHeight = s * 0.41

	local model = Instance.new("Model")
	model.Name = Config.getBlobDisplayName(blobKey)
	model:SetAttribute("BlobKey", blobKey)

	local color = blob.color
	local material = blob.material or Enum.Material.SmoothPlastic
	local transparency, reflectance = 0, 0
	if mutation and mutation.name == "Gold" then
		color = Color3.fromRGB(255, 196, 45)
		material = Enum.Material.Metal
		reflectance = 0.15
	elseif mutation and mutation.name == "Diamond" then
		color = Color3.fromRGB(150, 235, 255)
		material = Enum.Material.Glass
		transparency = 0.1
		reflectance = 0.25
	elseif mutation and mutation.name == "Rainbow" then
		color = Color3.fromRGB(255, 120, 230)
		material = Enum.Material.Neon
	end

	-- Squishy body: a block with a sphere mesh = a slightly flattened ball
	local body = newPart(model, "Body", Enum.PartType.Block, Vector3.new(s, halfHeight * 2, s), color, material, CFrame.new())
	body.Anchored = true
	body.Transparency = transparency
	body.Reflectance = reflectance
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = body
	model.PrimaryPart = body

	-- Eyes
	for _, side in { -1, 1 } do
		local eye = newPart(model, "Eye", Enum.PartType.Ball, Vector3.one * (s * 0.28), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, CFrame.new(side * s * 0.2, s * 0.1, -s * 0.42))
		weld(body, eye)
		local pupil = newPart(model, "Pupil", Enum.PartType.Ball, Vector3.one * (s * 0.14), Color3.fromRGB(20, 20, 30), Enum.Material.SmoothPlastic, CFrame.new(side * s * 0.2, s * 0.1, -s * 0.53))
		weld(body, pupil)
	end

	-- Extras for rarer blobs
	if rank >= 4 then -- Epic and up get a glowing halo
		local halo = newPart(model, "Halo", Enum.PartType.Cylinder, Vector3.new(0.2, s * 0.6, s * 0.6), rarity.color, Enum.Material.Neon, CFrame.new(0, halfHeight + 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)))
		weld(body, halo)
		local light = Instance.new("PointLight")
		light.Color = rarity.color
		light.Range = 10
		light.Brightness = 2
		light.Parent = body
	end
	if rank >= 5 then -- Legendary and up sparkle
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = rarity.color
		sparkles.Parent = body
	end

	-- Mutation effects
	if mutation then
		if mutation.name == "Rainbow" then
			addSparkles(body, RAINBOW)
			CollectionService:AddTag(model, "RainbowBlob") -- clients cycle its color
		else
			addSparkles(body, ColorSequence.new(mutation.color))
		end
	end

	-- Name tag
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Size = UDim2.new(7, 0, 2.3, 0) -- sized in studs (pads are 8 apart), so neighbors' tags never overlap
	gui.StudsOffset = Vector3.new(0, halfHeight + 2.3, 0) -- above the halo of rare blobs
	gui.MaxDistance = 75
	gui.LightInfluence = 0
	gui.Parent = body

	local rarityText = string.upper(blob.rarity)
	if mutation then
		rarityText ..= "  x" .. mutation.multiplier
	end
	textLabel(gui, "Title", 0, 0.36, if mutation then mutation.color else Color3.new(1, 1, 1), Enum.Font.FredokaOne).Text = model.Name
	textLabel(gui, "Rarity", 0.37, 0.27, rarity.color, Enum.Font.GothamBold).Text = rarityText
	textLabel(gui, "Info", 0.66, 0.32, Color3.fromRGB(120, 240, 130), Enum.Font.GothamBold).Text = ""

	return model
end

function BlobModel.setInfo(model: Model, text: string)
	local body = model.PrimaryPart
	local tag = body and body:FindFirstChild("Tag")
	local label = tag and tag:FindFirstChild("Info") :: TextLabel?
	if label then
		label.Text = text
	end
end

return BlobModel
