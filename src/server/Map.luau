-- Map: builds the whole world from code (lighting, ground, conveyor, decorations, 8 bases).
-- Every base faces the conveyor. In a base's local space, -Z is the front (the open side).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Map = {}

Map.BASE_HALF = 22 -- bases are 44 x 44 studs
local WALL_HEIGHT = 10
local OPENING_HALF = 8 -- the doorway is 16 studs wide
local BASE_COLORS = {
	Color3.fromRGB(255, 105, 105),
	Color3.fromRGB(105, 165, 255),
	Color3.fromRGB(110, 215, 115),
	Color3.fromRGB(255, 200, 85),
	Color3.fromRGB(195, 120, 255),
	Color3.fromRGB(85, 215, 215),
	Color3.fromRGB(255, 145, 205),
	Color3.fromRGB(255, 150, 70),
}

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

local function textLabel(parent: Instance, props: { [string]: any }): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "TextLabel"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	for key, value in props do
		(label :: any)[key] = value
	end
	label.Parent = parent
	return label
end

local function setupLighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(60, 60, 75)
	Lighting.OutdoorAmbient = Color3.fromRGB(125, 125, 140)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true

	local function ensure(className: string, name: string): any
		local existing = Lighting:FindFirstChild(name)
		if existing then
			return existing
		end
		local instance = Instance.new(className)
		instance.Name = name
		instance.Parent = Lighting
		return instance
	end

	local atmosphere = ensure("Atmosphere", "BlobAtmosphere")
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.25
	atmosphere.Color = Color3.fromRGB(199, 215, 255)
	atmosphere.Decay = Color3.fromRGB(110, 120, 150)
	atmosphere.Glare = 0.15
	atmosphere.Haze = 1.4

	local bloom = ensure("BloomEffect", "BlobBloom")
	bloom.Intensity = 0.3
	bloom.Size = 24
	bloom.Threshold = 2 -- only neon parts glow, not every bright wall

	local colorCorrection = ensure("ColorCorrectionEffect", "BlobColor")
	colorCorrection.Brightness = 0
	colorCorrection.Contrast = 0.1
	colorCorrection.Saturation = 0.15

	local sunRays = ensure("SunRaysEffect", "BlobSunRays")
	sunRays.Intensity = 0.05
	sunRays.Spread = 0.7

	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Parent = terrain
	end
end

local function tree(parent: Instance, position: Vector3, rng: Random)
	local height = rng:NextNumber(7, 11)
	part(parent, {
		Name = "Trunk",
		Size = Vector3.new(1.6, height, 1.6),
		CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)),
		Color = Color3.fromRGB(105, 70, 45),
		Material = Enum.Material.Wood,
	})
	local leafColor = Color3.fromRGB(70, 160 + rng:NextInteger(-20, 20), 75)
	for _ = 1, 3 do
		local size = rng:NextNumber(6, 9)
		part(parent, {
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(position + Vector3.new(rng:NextNumber(-2, 2), height + rng:NextNumber(-1, 2), rng:NextNumber(-2, 2))),
			Color = leafColor,
			Material = Enum.Material.Grass,
		})
	end
end

local function lamp(parent: Instance, position: Vector3)
	part(parent, {
		Name = "LampPole",
		Size = Vector3.new(0.6, 10, 0.6),
		CFrame = CFrame.new(position + Vector3.new(0, 5, 0)),
		Color = Color3.fromRGB(45, 45, 55),
		Material = Enum.Material.Metal,
	})
	local bulb = part(parent, {
		Name = "LampBulb",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.6, 1.6, 1.6),
		CFrame = CFrame.new(position + Vector3.new(0, 10.5, 0)),
		Color = Color3.fromRGB(255, 230, 170),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 160)
	light.Range = 20
	light.Brightness = 1.3
	light.Parent = bulb
end

-- A big "BLOB HEIST" sign arching over the middle of the conveyor
local function arch(parent: Instance)
	local pillarHeight = 16
	for _, z in { -8, 8 } do
		part(parent, {
			Name = "ArchPillar",
			Size = Vector3.new(2, pillarHeight, 2),
			CFrame = CFrame.new(0, pillarHeight / 2, z),
			Color = Color3.fromRGB(60, 60, 95),
		})
	end
	part(parent, {
		Name = "ArchBeam",
		Size = Vector3.new(2, 2, 18),
		CFrame = CFrame.new(0, pillarHeight + 1, 0),
		Color = Color3.fromRGB(60, 60, 95),
	})
	local sign = part(parent, {
		Name = "ArchSign",
		Size = Vector3.new(28, 6, 1),
		CFrame = CFrame.new(0, pillarHeight + 5, 0),
		Color = Color3.fromRGB(35, 35, 60),
	})
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local surface = Instance.new("SurfaceGui")
		surface.Face = face
		surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surface.PixelsPerStud = 40
		surface.LightInfluence = 0
		surface.Parent = sign
		textLabel(surface, { Text = "BLOB HEIST", TextColor3 = Color3.fromRGB(255, 210, 60) })
	end
end

local function buildBase(index: number, cf: CFrame, parent: Instance): (Model, Color3)
	local half = Map.BASE_HALF
	local color = BASE_COLORS[(index - 1) % #BASE_COLORS + 1]

	local model = Instance.new("Model")
	model.Name = "Base" .. index
	model:SetAttribute("OwnerUserId", 0)
	model:SetAttribute("Locked", false)

	-- Floor (top surface at y = 1)
	local floor = part(model, {
		Name = "Floor",
		Size = Vector3.new(half * 2, 1, half * 2),
		CFrame = cf * CFrame.new(0, 0.5, 0),
		Color = color:Lerp(Color3.new(1, 1, 1), 0.4),
	})
	model.PrimaryPart = floor

	-- Walls with a doorway at the front
	local wallY = 1 + WALL_HEIGHT / 2
	local segment = half - OPENING_HALF
	part(model, { Name = "BackWall", Size = Vector3.new(half * 2, WALL_HEIGHT, 1), CFrame = cf * CFrame.new(0, wallY, half - 0.5), Color = color })
	part(model, { Name = "LeftWall", Size = Vector3.new(1, WALL_HEIGHT, half * 2), CFrame = cf * CFrame.new(-(half - 0.5), wallY, 0), Color = color })
	part(model, { Name = "RightWall", Size = Vector3.new(1, WALL_HEIGHT, half * 2), CFrame = cf * CFrame.new(half - 0.5, wallY, 0), Color = color })
	part(model, { Name = "FrontWallL", Size = Vector3.new(segment, WALL_HEIGHT, 1), CFrame = cf * CFrame.new(-(OPENING_HALF + segment / 2), wallY, -(half - 0.5)), Color = color })
	part(model, { Name = "FrontWallR", Size = Vector3.new(segment, WALL_HEIGHT, 1), CFrame = cf * CFrame.new(OPENING_HALF + segment / 2, wallY, -(half - 0.5)), Color = color })

	-- Wall trim
	part(model, {
		Name = "Trim",
		Size = Vector3.new(half * 2 + 0.4, 0.6, 1.4),
		CFrame = cf * CFrame.new(0, 1 + WALL_HEIGHT, half - 0.5),
		Color = color:Lerp(Color3.new(1, 1, 1), 0.4),
		Material = Enum.Material.Neon,
	})

	-- Shield across the doorway (invisible until the base is locked)
	part(model, {
		Name = "Shield",
		Size = Vector3.new(OPENING_HALF * 2, WALL_HEIGHT, 1),
		CFrame = cf * CFrame.new(0, wallY, -(half - 0.5)),
		Color = Color3.fromRGB(255, 60, 60),
		Material = Enum.Material.Neon,
		Transparency = 1,
		CanCollide = false,
	})

	-- Pads: 2 rows of 5 in the back half of the base
	local pads = Instance.new("Folder")
	pads.Name = "Pads"
	pads.Parent = model
	for i = 1, Config.PadsPerBase do
		local column = (i - 1) % 5
		local row = (i - 1) // 5
		local pad = part(pads, {
			Name = "Pad" .. i,
			Size = Vector3.new(6, 0.4, 6),
			CFrame = cf * CFrame.new(-16 + column * 8, 1.2, 6 + row * 9),
			Color = color,
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
		})
		local padGui = Instance.new("BillboardGui")
		padGui.Name = "PadGui"
		padGui.Size = UDim2.new(5.5, 0, 1.3, 0) -- sized in studs, so neighbors never overlap
		padGui.StudsOffset = Vector3.new(0, 1.2, 0)
		padGui.MaxDistance = 45
		padGui.LightInfluence = 0
		padGui.Enabled = false
		padGui.Parent = pad
		textLabel(padGui, { Text = "" })
	end

	-- Lock button near the doorway (inside)
	local button = part(model, {
		Name = "LockButton",
		Size = Vector3.new(3, 1.5, 3),
		CFrame = cf * CFrame.new(half - 5, 1.75, -(half - 5)),
		Color = Color3.fromRGB(255, 70, 70),
		Material = Enum.Material.Neon,
	})
	local lockGui = Instance.new("BillboardGui")
	lockGui.Name = "LockGui"
	lockGui.Size = UDim2.fromOffset(170, 40)
	lockGui.StudsOffset = Vector3.new(0, 2.6, 0)
	lockGui.MaxDistance = 80
	lockGui.LightInfluence = 0
	lockGui.Parent = button
	textLabel(lockGui, { Text = "" })

	-- Owner sign above the back wall, facing the conveyor
	local sign = part(model, {
		Name = "Sign",
		Size = Vector3.new(26, 6, 1),
		CFrame = cf * CFrame.new(0, 1 + WALL_HEIGHT + 3.3, half - 0.5),
		Color = color,
	})
	local surface = Instance.new("SurfaceGui")
	surface.Name = "SurfaceGui"
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 40
	surface.LightInfluence = 0
	surface.Parent = sign
	textLabel(surface, { Name = "Title", Text = "Empty Base", Size = UDim2.fromScale(1, 0.6) })
	textLabel(surface, { Name = "Income", Text = "", Position = UDim2.fromScale(0, 0.58), Size = UDim2.fromScale(1, 0.4), TextColor3 = Color3.fromRGB(140, 255, 150) })

	local blobs = Instance.new("Folder")
	blobs.Name = "Blobs"
	blobs.Parent = model

	model.Parent = parent
	return model, color
end

export type BaseEntry = { model: Model, cf: CFrame, color: Color3 }

function Map.build()
	local existing = workspace:FindFirstChild("Map")
	if existing then
		existing:Destroy()
	end

	setupLighting()

	local map = Instance.new("Folder")
	map.Name = "Map"

	-- Ground (top at y = 0.05 so it doesn't z-fight with a default Baseplate)
	part(map, {
		Name = "Ground",
		Size = Vector3.new(320, 1, 200),
		CFrame = CFrame.new(0, -0.45, 0),
		Color = Color3.fromRGB(95, 175, 95),
		Material = Enum.Material.Grass,
	})

	-- Stone plaza along the conveyor
	local length = Config.ConveyorLength
	part(map, {
		Name = "Plaza",
		Size = Vector3.new(length + 30, 0.2, 40),
		CFrame = CFrame.new(0, 0.1, 0),
		Color = Color3.fromRGB(190, 190, 200),
		Material = Enum.Material.Slate,
	})

	-- Conveyor belt along the X axis (top at y = 1.05)
	part(map, {
		Name = "Conveyor",
		Size = Vector3.new(length, 1, 10),
		CFrame = CFrame.new(0, 0.55, 0),
		Color = Color3.fromRGB(45, 45, 55),
		Material = Enum.Material.DiamondPlate,
	})
	for _, side in { -1, 1 } do
		part(map, {
			Name = "Rail",
			Size = Vector3.new(length, 1.6, 0.6),
			CFrame = CFrame.new(0, 0.8, side * 5.3),
			Color = Color3.fromRGB(255, 185, 40),
		})
		part(map, {
			Name = "RailGlow",
			Size = Vector3.new(length, 0.2, 0.3),
			CFrame = CFrame.new(0, 1.7, side * 5.3),
			Color = Color3.fromRGB(255, 215, 90),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
	end
	for _, info in { { x = -length / 2 - 3, name = "Spawner" }, { x = length / 2 + 3, name = "Exit" } } do
		part(map, { Name = info.name, Size = Vector3.new(6, 10, 14), CFrame = CFrame.new(info.x, 5, 0), Color = Color3.fromRGB(70, 70, 95) })
		part(map, {
			Name = info.name .. "Glow",
			Size = Vector3.new(6.4, 1, 14.4),
			CFrame = CFrame.new(info.x, 8, 0),
			Color = Color3.fromRGB(120, 220, 255),
			Material = Enum.Material.Neon,
		})
	end

	-- Decorations
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = map
	arch(decor)
	for x = -100, 100, 40 do
		for _, z in { -10, 10 } do
			lamp(decor, Vector3.new(x, 0, z))
		end
	end
	local rng = Random.new(7) -- fixed seed, so the trees are in the same spots every time
	for x = -150, 150, 22 do
		for _, z in { -90, 90 } do
			tree(decor, Vector3.new(x + rng:NextNumber(-4, 4), 0, z + rng:NextNumber(-4, 4)), rng)
		end
	end
	for z = -66, 66, 22 do
		if math.abs(z) > 12 then
			for _, x in { -142, 142 } do
				tree(decor, Vector3.new(x + rng:NextNumber(-3, 3), 0, z), rng)
			end
		end
	end

	-- Invisible walls so nobody walks off the edge
	for _, wall in {
		{ size = Vector3.new(2, 60, 200), position = Vector3.new(-161, 30, 0) },
		{ size = Vector3.new(2, 60, 200), position = Vector3.new(161, 30, 0) },
		{ size = Vector3.new(320, 60, 2), position = Vector3.new(0, 30, -101) },
		{ size = Vector3.new(320, 60, 2), position = Vector3.new(0, 30, 101) },
	} do
		part(map, { Name = "Boundary", Size = wall.size, CFrame = CFrame.new(wall.position), Transparency = 1 })
	end

	-- Bases: 4 on each side of the conveyor, all facing it
	local basesFolder = Instance.new("Folder")
	basesFolder.Name = "Bases"
	basesFolder.Parent = map

	local entries: { BaseEntry } = {}
	local index = 0
	for _, z in { 50, -50 } do
		for _, x in { -96, -32, 32, 96 } do
			index += 1
			if index > Config.MaxBases then
				break
			end
			local cf = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, 0))
			-- Path from the plaza to the base doorway
			part(map, {
				Name = "Path",
				Size = Vector3.new(16, 0.2, 9),
				CFrame = cf * CFrame.new(0, 0.12, -(Map.BASE_HALF + 2.5)), -- a hair above the plaza (no flicker)
				Color = Color3.fromRGB(175, 175, 185),
				Material = Enum.Material.Slate,
			})
			local model, color = buildBase(index, cf, basesFolder)
			table.insert(entries, { model = model, cf = cf, color = color })
		end
	end

	map.Parent = workspace

	return {
		map = map,
		bases = entries,
		conveyor = {
			startX = -length / 2,
			endX = length / 2,
			topY = 1.05,
			z = 0,
		},
	}
end

return Map
