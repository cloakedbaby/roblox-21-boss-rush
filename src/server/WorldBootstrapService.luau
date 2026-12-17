--!strict

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZoneConfig = require(Shared:WaitForChild("Config"):WaitForChild("ZoneConfig"))
local BaseUpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("BaseUpgradeConfig"))

local MAX_ZONES = 21
local SAFE_LINE_Z = -65
local ZONE_WIDTH = 80
local ZONE_LENGTH = 80
local PLOT_COUNT = 7
local PLOT_SIZE = 44
local GROUND_TOP_Y = 1.0

local WorldBootstrapService = {}
local hasBootstrapped = false

local function getOrCreateFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function createPart(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	canCollide: boolean?,
	studsTop: boolean?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = if canCollide == nil then true else canCollide
	part.TopSurface = if studsTop then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function createSignBoard(
	name: string,
	cf: CFrame,
	size: Vector3,
	boardColor: Color3,
	text: string,
	textColor: Color3,
	parent: Instance
): Part
	local sign = createPart(name, size, cf, boardColor, Enum.Material.WoodPlanks, parent, true, true)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = sign

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = textColor
	label.TextStrokeTransparency = 0.25
	label.TextStrokeColor3 = Color3.fromRGB(20, 20, 25)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Parent = gui

	return sign
end

local function setupDaylightLighting()
	pcall(function()
		Lighting.LightingStyle = Enum.LightingStyle.Soft
	end)
	Lighting.ClockTime = 13.5
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(95, 105, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(125, 140, 160)
	Lighting.GlobalShadows = true

	for _, child in ipairs(Lighting:GetChildren()) do
		if
			child:IsA("Atmosphere")
			or child:IsA("BloomEffect")
			or child:IsA("ColorCorrectionEffect")
			or child:IsA("Sky")
		then
			child:Destroy()
		end
	end

	local sky = Instance.new("Sky")
	sky.Name = "DaytimeSky"
	sky.SunAngularSize = 18
	sky.Parent = Lighting

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "DayAtmosphere"
	atmosphere.Density = 0.22
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(185, 220, 255)
	atmosphere.Decay = Color3.fromRGB(120, 175, 235)
	atmosphere.Glare = 0.15
	atmosphere.Haze = 1.2
	atmosphere.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "DayBloom"
	bloom.Threshold = 0.95
	bloom.Intensity = 0.45
	bloom.Size = 20
	bloom.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "DayColorCorrection"
	cc.Saturation = 0.12
	cc.Contrast = 0.05
	cc.Parent = Lighting
end

local function buildStudGrassTerrain(generatedWorld: Folder)
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate:Destroy()
	end

	local terrainFolder = getOrCreateFolder(generatedWorld, "GrassWorld")
	local grassA = Color3.fromRGB(95, 190, 78)
	local grassB = Color3.fromRGB(84, 176, 68)

	-- Courtyard ground (-180..180 X, -65..110 Z)
	createPart(
		"CourtyardGrass",
		Vector3.new(360, 2, 180),
		CFrame.new(0, GROUND_TOP_Y - 1, 25),
		grassA,
		Enum.Material.Grass,
		terrainFolder,
		true,
		true
	)

	-- Track flanking grass in <= 900-stud chunks along -Z
	local trackTotalLen = MAX_ZONES * ZONE_LENGTH + 120
	local chunkLen = 840
	local zCursor = SAFE_LINE_Z
	local chunkIdx = 0
	while zCursor > SAFE_LINE_Z - trackTotalLen do
		chunkIdx += 1
		local len = math.min(chunkLen, (zCursor - (SAFE_LINE_Z - trackTotalLen)))
		if len <= 0 then
			break
		end
		local centerZ = zCursor - (len * 0.5)
		local color = if chunkIdx % 2 == 0 then grassA else grassB

		createPart(
			string.format("TrackGrass_Left_%d", chunkIdx),
			Vector3.new(140, 2, len),
			CFrame.new(-(ZONE_WIDTH * 0.5 + 70), GROUND_TOP_Y - 1, centerZ),
			color,
			Enum.Material.Grass,
			terrainFolder,
			true,
			true
		)
		createPart(
			string.format("TrackGrass_Right_%d", chunkIdx),
			Vector3.new(140, 2, len),
			CFrame.new(ZONE_WIDTH * 0.5 + 70, GROUND_TOP_Y - 1, centerZ),
			color,
			Enum.Material.Grass,
			terrainFolder,
			true,
			true
		)
		zCursor -= len
	end

	-- Subtle checkerboard lawn tiles in courtyard center
	local lawnFolder = getOrCreateFolder(terrainFolder, "CourtyardTiles")
	for gx = -2, 2 do
		for gz = -2, 1 do
			local isAlt = (gx + gz) % 2 == 0
			createPart(
				string.format("LawnTile_%d_%d", gx, gz),
				Vector3.new(18, 0.15, 18),
				CFrame.new(gx * 18, GROUND_TOP_Y + 0.02, gz * 18 - 10),
				if isAlt then Color3.fromRGB(108, 205, 88) else Color3.fromRGB(92, 185, 75),
				Enum.Material.Plastic,
				lawnFolder,
				false,
				true
			)
		end
	end
end

local function buildPlot(basesFolder: Folder, plotIndex: number, plotCFrame: CFrame)
	local plotFolder = getOrCreateFolder(basesFolder, string.format("Plot_%d", plotIndex))
	local baseTier1 = BaseUpgradeConfig.GetLevel(1)
	local half = PLOT_SIZE * 0.5

	-- Plot floor
	createPart(
		"PlotFloor",
		Vector3.new(PLOT_SIZE, 0.4, PLOT_SIZE),
		plotCFrame * CFrame.new(0, 0.2, 0),
		Color3.fromRGB(222, 206, 170),
		Enum.Material.SmoothPlastic,
		plotFolder,
		true,
		true
	)

	-- Personal SpawnLocation (Neutral = false)
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "PlotSpawn"
	spawnLoc.Neutral = false
	spawnLoc.AllowTeamChangeOnTouch = false
	spawnLoc.Duration = 0
	spawnLoc.Anchored = true
	spawnLoc.CanCollide = false
	spawnLoc.Transparency = 0.35
	spawnLoc.Size = Vector3.new(6, 0.3, 6)
	spawnLoc.Color = Color3.fromRGB(95, 205, 255)
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.CFrame = plotCFrame * CFrame.new(0, 0.55, 8)
	spawnLoc:SetAttribute("PlotIndex", plotIndex)
	spawnLoc.Parent = plotFolder

	-- Wooden fence enclosure (tagged "BaseFence")
	local fenceColor = baseTier1.FenceColor
	local fenceSpecs = {
		{ name = "FenceBack", size = Vector3.new(PLOT_SIZE, 3.2, 1.2), offset = Vector3.new(0, 1.8, half - 0.6) },
		{ name = "FenceLeft", size = Vector3.new(1.2, 3.2, PLOT_SIZE), offset = Vector3.new(-half + 0.6, 1.8, 0) },
		{ name = "FenceRight", size = Vector3.new(1.2, 3.2, PLOT_SIZE), offset = Vector3.new(half - 0.6, 1.8, 0) },
		{ name = "FenceFrontL", size = Vector3.new(14, 3.2, 1.2), offset = Vector3.new(-15, 1.8, -half + 0.6) },
		{ name = "FenceFrontR", size = Vector3.new(14, 3.2, 1.2), offset = Vector3.new(15, 1.8, -half + 0.6) },
	}
	for _, spec in ipairs(fenceSpecs) do
		local fence = createPart(
			spec.name,
			spec.size,
			plotCFrame * CFrame.new(spec.offset),
			fenceColor,
			Enum.Material.WoodPlanks,
			plotFolder,
			true,
			true
		)
		fence:SetAttribute("PlotIndex", plotIndex)
		CollectionService:AddTag(fence, "BaseFence")
	end

	-- Owner Sign above front opening
	local ownerSign = createSignBoard(
		"PlotOwnerSign",
		plotCFrame * CFrame.new(0, 5.2, -half + 0.6),
		Vector3.new(14, 2.8, 0.6),
		Color3.fromRGB(70, 52, 36),
		string.format("Plot %d (Open)", plotIndex),
		Color3.fromRGB(255, 240, 180),
		plotFolder
	)
	ownerSign:SetAttribute("PlotIndex", plotIndex)

	-- Personal Treadmill + stopper rail + Upgrade Sign
	local treadmill = createPart(
		"Treadmill",
		Vector3.new(7, 0.7, 13),
		plotCFrame * CFrame.new(-14, 0.75, 4),
		Color3.fromRGB(58, 64, 78),
		Enum.Material.Metal,
		plotFolder,
		true,
		false
	)
	treadmill:SetAttribute("PlotIndex", plotIndex)
	CollectionService:AddTag(treadmill, "Treadmill")

	createPart(
		"TreadmillStopper",
		Vector3.new(7.4, 2.2, 0.7),
		plotCFrame * CFrame.new(-14, 1.5, -2.5),
		Color3.fromRGB(245, 145, 45),
		Enum.Material.SmoothPlastic,
		plotFolder,
		true,
		true
	)

	local treadmillSign = createSignBoard(
		"TreadmillUpgradeSign",
		plotCFrame * CFrame.new(-14, 4.2, -3.5),
		Vector3.new(6.5, 3, 0.6),
		Color3.fromRGB(45, 95, 165),
		"TREADMILL\nLv.1",
		Color3.fromRGB(255, 255, 255),
		plotFolder
	)
	treadmillSign:SetAttribute("PlotIndex", plotIndex)
	CollectionService:AddTag(treadmillSign, "TreadmillUpgradeSign")

	-- Base Upgrade Pad
	local upgradePad = createPart(
		"BaseUpgradePad",
		Vector3.new(6, 0.5, 6),
		plotCFrame * CFrame.new(14, 0.65, -8),
		Color3.fromRGB(235, 185, 55),
		Enum.Material.Neon,
		plotFolder,
		false,
		false
	)
	upgradePad:SetAttribute("PlotIndex", plotIndex)
	CollectionService:AddTag(upgradePad, "BaseUpgradePad")

	-- Cash Collect Pad
	local cashPad = createPart(
		"CashCollectPad",
		Vector3.new(6, 0.5, 6),
		plotCFrame * CFrame.new(-14, 0.65, -12),
		Color3.fromRGB(70, 225, 110),
		Enum.Material.Neon,
		plotFolder,
		false,
		false
	)
	cashPad:SetAttribute("PlotIndex", plotIndex)
	CollectionService:AddTag(cashPad, "CashCollectPad")

	-- 6 Egg Incubator Pads
	for slot = 1, 6 do
		local col = (slot - 1) % 3
		local row = math.floor((slot - 1) / 3)
		local incPad = createPart(
			string.format("EggIncubatorPad_%d", slot),
			Vector3.new(3.6, 0.5, 3.6),
			plotCFrame * CFrame.new((col - 1) * 4.5, 0.65, -14 + (row * 4.5)),
			Color3.fromRGB(165, 115, 255),
			Enum.Material.SmoothPlastic,
			plotFolder,
			false,
			true
		)
		incPad:SetAttribute("PlotIndex", plotIndex)
		incPad:SetAttribute("EggSlot", slot)
		CollectionService:AddTag(incPad, "EggIncubatorPad")
	end

	-- 30 Animal Pedestal Anchors (6x5 grid in back-right of plot)
	for slot = 1, 30 do
		local col = (slot - 1) % 6
		local row = math.floor((slot - 1) / 6)
		local ped = createPart(
			string.format("AnimalPedestal_%d", slot),
			Vector3.new(2.8, 0.35, 2.8),
			plotCFrame * CFrame.new(-3 + (col * 3.8), 0.58, 0 + (row * 3.8)),
			Color3.fromRGB(195, 185, 165),
			Enum.Material.SmoothPlastic,
			plotFolder,
			false,
			true
		)
		ped:SetAttribute("PlotIndex", plotIndex)
		ped:SetAttribute("PedestalSlot", slot)
		CollectionService:AddTag(ped, "AnimalPedestal")
	end
end

local function buildCourtyardAndPlots(generatedWorld: Folder)
	local basesFolder = getOrCreateFolder(generatedWorld, "PlayerBases")

	-- U-courtyard facing Zone 1 (-Z)
	local plotSpecs: { { cf: CFrame } } = {
		{ cf = CFrame.new(-110, GROUND_TOP_Y, -20) * CFrame.Angles(0, -math.pi * 0.5, 0) }, -- Plot 1 (Left front)
		{ cf = CFrame.new(-110, GROUND_TOP_Y, 30) * CFrame.Angles(0, -math.pi * 0.5, 0) }, -- Plot 2 (Left back)
		{ cf = CFrame.new(-52, GROUND_TOP_Y, 62) }, -- Plot 3 (Back left)
		{ cf = CFrame.new(0, GROUND_TOP_Y, 62) }, -- Plot 4 (Back center)
		{ cf = CFrame.new(52, GROUND_TOP_Y, 62) }, -- Plot 5 (Back right)
		{ cf = CFrame.new(110, GROUND_TOP_Y, 30) * CFrame.Angles(0, math.pi * 0.5, 0) }, -- Plot 6 (Right back)
		{ cf = CFrame.new(110, GROUND_TOP_Y, -20) * CFrame.Angles(0, math.pi * 0.5, 0) }, -- Plot 7 (Right front)
	}

	for i = 1, PLOT_COUNT do
		buildPlot(basesFolder, i, plotSpecs[i].cf)
	end

	-- Central GunShop booth
	local hubFolder = getOrCreateFolder(generatedWorld, "CourtyardHub")
	local gunShopBase = createPart(
		"GunShop",
		Vector3.new(10, 4, 8),
		CFrame.new(26, GROUND_TOP_Y + 2, -26),
		Color3.fromRGB(65, 95, 155),
		Enum.Material.SmoothPlastic,
		hubFolder,
		true,
		true
	)
	CollectionService:AddTag(gunShopBase, "GunShop")

	createSignBoard(
		"GunShopSign",
		CFrame.new(26, GROUND_TOP_Y + 6.5, -26),
		Vector3.new(10, 3, 0.8),
		Color3.fromRGB(35, 45, 70),
		"GUN SHOP",
		Color3.fromRGB(255, 220, 90),
		hubFolder
	)

	-- Safe Line Archway at SAFE_LINE_Z = -65
	local archColor = Color3.fromRGB(245, 195, 65)
	createPart(
		"SafeLinePillar_Left",
		Vector3.new(4, 16, 4),
		CFrame.new(-(ZONE_WIDTH * 0.5), GROUND_TOP_Y + 8, SAFE_LINE_Z),
		archColor,
		Enum.Material.SmoothPlastic,
		hubFolder,
		true,
		true
	)
	createPart(
		"SafeLinePillar_Right",
		Vector3.new(4, 16, 4),
		CFrame.new(ZONE_WIDTH * 0.5, GROUND_TOP_Y + 8, SAFE_LINE_Z),
		archColor,
		Enum.Material.SmoothPlastic,
		hubFolder,
		true,
		true
	)
	createSignBoard(
		"SafeLineBanner",
		CFrame.new(0, GROUND_TOP_Y + 15.5, SAFE_LINE_Z),
		Vector3.new(ZONE_WIDTH + 4, 4, 2),
		Color3.fromRGB(45, 55, 75),
		"SAFE LINE -> ENTER BOSS ZONES",
		Color3.fromRGB(255, 225, 95),
		hubFolder
	)
end

local function buildZoneTrack(generatedWorld: Folder)
	local zonesFolder = getOrCreateFolder(generatedWorld, "Zones")
	local trackColorA = Color3.fromRGB(215, 200, 165)
	local trackColorB = Color3.fromRGB(200, 185, 150)

	local existingBossSpawnZones: { [number]: boolean } = {}
	for _, inst in ipairs(CollectionService:GetTagged("BossSpawn")) do
		local zAttr = inst:GetAttribute("ZoneNumber")
		if type(zAttr) ~= "number" then
			zAttr = inst:GetAttribute("Zone")
		end
		local zNum = if type(zAttr) == "number" then zAttr else 1
		existingBossSpawnZones[zNum] = true
	end

	for zone = 1, MAX_ZONES do
		local zoneData = ZoneConfig[zone]
		local zoneZStart = SAFE_LINE_Z - ((zone - 1) * ZONE_LENGTH)
		local zoneZCenter = zoneZStart - (ZONE_LENGTH * 0.5)
		local zoneFolder = getOrCreateFolder(zonesFolder, string.format("Zone_%02d", zone))

		local floorColor = if zone == 21
			then Color3.fromRGB(45, 38, 62)
			elseif zone % 2 == 0 then trackColorA
			else trackColorB

		createPart(
			"ZoneFloor",
			Vector3.new(ZONE_WIDTH, 2, ZONE_LENGTH),
			CFrame.new(0, GROUND_TOP_Y - 1, zoneZCenter),
			floorColor,
			Enum.Material.SmoothPlastic,
			zoneFolder,
			true,
			true
		)

		-- Orange wooden stud SpeedSign at zone entrance
		local recSpeed = if zoneData then zoneData.RecommendedSpeed else 0
		local zoneName = if zoneData then zoneData.Name else string.format("Zone %d", zone)
		local speedSign = createSignBoard(
			string.format("SpeedSign_%d", zone),
			CFrame.new(-(ZONE_WIDTH * 0.5) + 5, GROUND_TOP_Y + 3.5, zoneZStart - 4),
			Vector3.new(9, 4.5, 0.8),
			Color3.fromRGB(235, 130, 42),
			string.format("ZONE %d: %s\nRec. Speed: %d", zone, zoneName, recSpeed),
			Color3.fromRGB(255, 255, 255),
			zoneFolder
		)
		speedSign:SetAttribute("ZoneNumber", zone)
		CollectionService:AddTag(speedSign, "SpeedSign")

		-- BossSpawn at zone center (skip if Studio already placed one for this zone)
		if not existingBossSpawnZones[zone] then
			local bossSpawn = createPart(
				string.format("BossSpawn_%d", zone),
				Vector3.new(8, 0.4, 8),
				CFrame.new(0, GROUND_TOP_Y + 0.2, zoneZCenter),
				Color3.fromRGB(190, 65, 65),
				Enum.Material.SmoothPlastic,
				zoneFolder,
				false,
				true
			)
			bossSpawn.Transparency = 0.35
			bossSpawn:SetAttribute("ZoneNumber", zone)
			CollectionService:AddTag(bossSpawn, "BossSpawn")
		end

		if zone == 21 then
			local revealCol = createPart(
				"RevealColumn",
				Vector3.new(4.5, 10, 4.5),
				CFrame.new(ZONE_WIDTH * 0.5 - 10, GROUND_TOP_Y + 5, zoneZStart - 14),
				Color3.fromRGB(95, 225, 255),
				Enum.Material.Neon,
				zoneFolder,
				true,
				false
			)
			CollectionService:AddTag(revealCol, "RevealColumn")

			createSignBoard(
				"Zone21WarningSign",
				CFrame.new(0, GROUND_TOP_Y + 5, zoneZStart - 6),
				Vector3.new(22, 4, 0.8),
				Color3.fromRGB(165, 35, 45),
				"⚠ The Invisible Beast lurks here! Use the Reveal Column!",
				Color3.fromRGB(255, 240, 120),
				zoneFolder
			)
		end
	end
end

function WorldBootstrapService.Init()
	if hasBootstrapped then
		return
	end
	hasBootstrapped = true

	-- Remove any neutral SpawnLocation so players spawn on assigned PlotSpawn
	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("SpawnLocation") and desc.Neutral then
			desc:Destroy()
		end
	end

	setupDaylightLighting()

	local generatedWorld = getOrCreateFolder(workspace, "GeneratedWorld")
	buildStudGrassTerrain(generatedWorld)
	buildCourtyardAndPlots(generatedWorld)
	buildZoneTrack(generatedWorld)
end

return WorldBootstrapService
