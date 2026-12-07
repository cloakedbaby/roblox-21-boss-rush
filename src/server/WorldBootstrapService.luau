--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZoneConfig = require(Shared:WaitForChild("Config"):WaitForChild("ZoneConfig"))
local TreadmillConfig = require(Shared:WaitForChild("Config"):WaitForChild("TreadmillConfig"))

local MAX_ZONES = 21
local STARTER_HALF_X = 60
local STARTER_HALF_Z = 55
local ZONE_WIDTH = 80
local ZONE_LENGTH = 80
local WALL_HEIGHT = 16
local WALL_THICKNESS = 2

local WorldBootstrapService = {}
local hasBootstrapped = false

local function createPart(
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	canCollide: boolean?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = if canCollide == nil then true else canCollide
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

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

local function detectExistingFloorTopY(generatedWorld: Folder): (boolean, number)
	local existingFloor = workspace:FindFirstChild("StarterBaseFloor", true) or workspace:FindFirstChild("Baseplate")
	if existingFloor and existingFloor:IsA("BasePart") then
		return true, existingFloor.Position.Y + (existingFloor.Size.Y * 0.5)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { generatedWorld }
	local hit = workspace:Raycast(Vector3.new(0, 50, 0), Vector3.new(0, -100, 0), rayParams)
	if hit and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide then
		return true, hit.Position.Y
	end

	return false, 1.0
end

local function buildStarterBase(generatedWorld: Folder): (boolean, number)
	local starterBase = getOrCreateFolder(generatedWorld, "StarterBase")
	local hasExistingFloor, groundTopY = detectExistingFloorTopY(generatedWorld)
	local createdStarterFloor = not hasExistingFloor

	if createdStarterFloor then
		createPart(
			"StarterBaseFloor",
			Vector3.new(STARTER_HALF_X * 2, 2, STARTER_HALF_Z * 2),
			Vector3.new(0, 0, 0),
			Color3.fromRGB(46, 52, 64),
			Enum.Material.SmoothPlastic,
			starterBase
		)
		groundTopY = 1.0

		local wallColor = Color3.fromRGB(34, 38, 48)
		createPart(
			"StarterWall_Left",
			Vector3.new(WALL_THICKNESS, WALL_HEIGHT, STARTER_HALF_Z * 2),
			Vector3.new(-(STARTER_HALF_X + 1), groundTopY + (WALL_HEIGHT * 0.5), 0),
			wallColor,
			Enum.Material.Slate,
			starterBase
		)
		createPart(
			"StarterWall_Right",
			Vector3.new(WALL_THICKNESS, WALL_HEIGHT, STARTER_HALF_Z * 2),
			Vector3.new(STARTER_HALF_X + 1, groundTopY + (WALL_HEIGHT * 0.5), 0),
			wallColor,
			Enum.Material.Slate,
			starterBase
		)
		createPart(
			"StarterWall_Back",
			Vector3.new((STARTER_HALF_X * 2) + 4, WALL_HEIGHT, WALL_THICKNESS),
			Vector3.new(0, groundTopY + (WALL_HEIGHT * 0.5), STARTER_HALF_Z + 1),
			wallColor,
			Enum.Material.Slate,
			starterBase
		)
		-- Front wing walls flanking the 80-stud Zone 1 opening
		createPart(
			"StarterWall_FrontLeft",
			Vector3.new(20, WALL_HEIGHT, WALL_THICKNESS),
			Vector3.new(-50, groundTopY + (WALL_HEIGHT * 0.5), -(STARTER_HALF_Z + 1)),
			wallColor,
			Enum.Material.Slate,
			starterBase
		)
		createPart(
			"StarterWall_FrontRight",
			Vector3.new(20, WALL_HEIGHT, WALL_THICKNESS),
			Vector3.new(50, groundTopY + (WALL_HEIGHT * 0.5), -(STARTER_HALF_Z + 1)),
			wallColor,
			Enum.Material.Slate,
			starterBase
		)
	end

	if workspace:FindFirstChildWhichIsA("SpawnLocation", true) == nil then
		local spawnLoc = Instance.new("SpawnLocation")
		spawnLoc.Name = "StarterSpawnLocation"
		spawnLoc.Size = Vector3.new(12, 1, 12)
		spawnLoc.Position = Vector3.new(0, groundTopY + 0.5, 22)
		spawnLoc.Color = Color3.fromRGB(64, 74, 92)
		spawnLoc.Material = Enum.Material.SmoothPlastic
		spawnLoc.Anchored = true
		spawnLoc.CanCollide = true
		spawnLoc.Neutral = true
		spawnLoc.Duration = 0
		spawnLoc.Parent = starterBase
	end

	if #CollectionService:GetTagged(TreadmillConfig.TagName) == 0 then
		local treadmillX = { -40, -28, -16 }
		for tier = 1, 3 do
			local pad = createPart(
				string.format("Treadmill_Tier%d", tier),
				Vector3.new(8, 0.5, 14),
				Vector3.new(treadmillX[tier], groundTopY + 0.25, -4),
				Color3.fromRGB(40, 44, 54),
				Enum.Material.Slate,
				starterBase
			)
			pad:SetAttribute("Tier", tier)
			CollectionService:AddTag(pad, TreadmillConfig.TagName)
		end
	end

	if #CollectionService:GetTagged("EggStation") == 0 then
		local eggEntries = {
			{ id = "StarterEgg", z = 24 },
			{ id = "LavaEgg", z = 8 },
			{ id = "FrostEgg", z = -8 },
			{ id = "CosmicEgg", z = -24 },
		}
		for _, entry in ipairs(eggEntries) do
			local station = createPart(
				"EggStation_" .. entry.id,
				Vector3.new(6, 0.8, 6),
				Vector3.new(32, groundTopY + 0.4, entry.z),
				Color3.fromRGB(52, 58, 72),
				Enum.Material.SmoothPlastic,
				starterBase
			)
			station:SetAttribute("EggId", entry.id)
			CollectionService:AddTag(station, "EggStation")
		end
	end

	if #CollectionService:GetTagged("GunShop") == 0 then
		local gunShopBooth = createPart(
			"GunShopBooth",
			Vector3.new(10, 0.8, 8),
			Vector3.new(-28, groundTopY + 0.4, 22),
			Color3.fromRGB(40, 46, 58),
			Enum.Material.Metal,
			starterBase
		)
		CollectionService:AddTag(gunShopBooth, "GunShop")
	end

	if #CollectionService:GetTagged("BaseUpgradePad") == 0 then
		local upgradePad = createPart(
			"BaseUpgradePad",
			Vector3.new(8, 0.8, 8),
			Vector3.new(14, groundTopY + 0.4, 22),
			Color3.fromRGB(40, 62, 74),
			Enum.Material.SmoothPlastic,
			starterBase
		)
		CollectionService:AddTag(upgradePad, "BaseUpgradePad")
	end

	return createdStarterFloor, groundTopY
end

local function getZoneFromInstance(inst: Instance, defaultZone: number?): number?
	local z = inst:GetAttribute("ZoneNumber")
	if type(z) ~= "number" then
		z = inst:GetAttribute("Zone")
	end
	if type(z) == "number" then
		return z
	end
	return defaultZone
end

local function findZone21SpawnPart(): BasePart?
	for _, spawnInst in ipairs(CollectionService:GetTagged("BossSpawn")) do
		if spawnInst:IsA("BasePart") and getZoneFromInstance(spawnInst) == MAX_ZONES then
			return spawnInst
		end
	end
	return nil
end

local function buildZones(generatedWorld: Folder, createdStarterFloor: boolean, groundTopY: number)
	local existingBossZones: { [number]: boolean } = {}
	for _, spawnInst in ipairs(CollectionService:GetTagged("BossSpawn")) do
		local zoneNum = getZoneFromInstance(spawnInst, 1)
		if zoneNum then
			existingBossZones[zoneNum] = true
		end
	end

	local existingGateZones: { [number]: boolean } = {}
	for _, gateInst in ipairs(CollectionService:GetTagged("ZoneGate")) do
		local zoneNum = getZoneFromInstance(gateInst)
		if zoneNum then
			existingGateZones[zoneNum] = true
		end
	end

	local shouldBuildRevealColumn = (#CollectionService:GetTagged("RevealColumn") == 0)

	local zonesFolder: Folder? = nil
	local arenaTopY = if createdStarterFloor then groundTopY else groundTopY + 0.05
	local baseFloorColor = Color3.fromRGB(42, 46, 58)
	local wallColor = Color3.fromRGB(34, 38, 48)

	for zone = 1, MAX_ZONES do
		local needsBossZone = not existingBossZones[zone]
		local needsGate = zone >= 2 and not existingGateZones[zone]
		local needsReveal = zone == MAX_ZONES and shouldBuildRevealColumn

		if not needsBossZone and not needsGate and not needsReveal then
			continue
		end

		local zoneData = ZoneConfig[zone]
		local zoneName = if zoneData then zoneData.Name else string.format("Zone%d", zone)
		local accentColor = if zoneData and zoneData.BodyColor
			then zoneData.BodyColor
			else Color3.fromRGB(160, 160, 180)
		local floorColor = baseFloorColor:Lerp(accentColor, 0.22)

		local zStart = -STARTER_HALF_Z - ((zone - 1) * ZONE_LENGTH)
		local zEnd = zStart - ZONE_LENGTH
		local zCenter = zStart - (ZONE_LENGTH * 0.5)

		local zoneFolder: Folder? = nil
		if needsBossZone or needsGate or (needsReveal and needsBossZone) then
			local parentZones = zonesFolder or getOrCreateFolder(generatedWorld, "Zones")
			zonesFolder = parentZones
			zoneFolder = getOrCreateFolder(parentZones, string.format("Zone_%02d_%s", zone, zoneName))
		end

		if needsBossZone and zoneFolder then
			createPart(
				string.format("Zone%d_Floor", zone),
				Vector3.new(ZONE_WIDTH, 2, ZONE_LENGTH),
				Vector3.new(0, arenaTopY - 1, zCenter),
				floorColor,
				Enum.Material.SmoothPlastic,
				zoneFolder
			)

			createPart(
				string.format("Zone%d_WallLeft", zone),
				Vector3.new(WALL_THICKNESS, WALL_HEIGHT, ZONE_LENGTH),
				Vector3.new(-(ZONE_WIDTH * 0.5 + 1), arenaTopY + (WALL_HEIGHT * 0.5), zCenter),
				wallColor,
				Enum.Material.Slate,
				zoneFolder
			)
			createPart(
				string.format("Zone%d_WallRight", zone),
				Vector3.new(WALL_THICKNESS, WALL_HEIGHT, ZONE_LENGTH),
				Vector3.new((ZONE_WIDTH * 0.5 + 1), arenaTopY + (WALL_HEIGHT * 0.5), zCenter),
				wallColor,
				Enum.Material.Slate,
				zoneFolder
			)

			if zone == MAX_ZONES then
				createPart(
					"Zone21_WallBack",
					Vector3.new(ZONE_WIDTH + (WALL_THICKNESS * 2), WALL_HEIGHT, WALL_THICKNESS),
					Vector3.new(0, arenaTopY + (WALL_HEIGHT * 0.5), zEnd - 1),
					wallColor,
					Enum.Material.Slate,
					zoneFolder
				)
			end

			local bossSpawn = createPart(
				string.format("BossSpawn_%d", zone),
				Vector3.new(8, 0.5, 8),
				Vector3.new(0, arenaTopY + 0.25, zCenter - 10),
				accentColor,
				Enum.Material.SmoothPlastic,
				zoneFolder,
				false
			)
			bossSpawn.Transparency = 0.7
			bossSpawn.CanQuery = false
			bossSpawn.CanTouch = false
			bossSpawn:SetAttribute("ZoneNumber", zone)
			bossSpawn:SetAttribute("Zone", zone)
			CollectionService:AddTag(bossSpawn, "BossSpawn")
		end

		if needsGate and zoneFolder then
			local gate = createPart(
				string.format("ZoneGate_%d", zone),
				Vector3.new(ZONE_WIDTH - 2, 10, 1.5),
				Vector3.new(0, arenaTopY + 5, zStart),
				accentColor,
				Enum.Material.ForceField,
				zoneFolder,
				false
			)
			gate.Transparency = 0.72
			gate.CanQuery = false
			gate.CanTouch = true
			gate:SetAttribute("ZoneNumber", zone)
			gate:SetAttribute("Zone", zone)
			CollectionService:AddTag(gate, "ZoneGate")
		end

		if needsReveal then
			local spawn21 = if existingBossZones[MAX_ZONES] then findZone21SpawnPart() else nil
			local revealPos = if spawn21
				then spawn21.Position + Vector3.new(18, 0.15, 14)
				else Vector3.new(24, arenaTopY + 0.4, zStart - 16)
			local revealParent: Instance = if spawn21 then generatedWorld else (zoneFolder or generatedWorld)
			local revealColumn = createPart(
				"RevealColumn",
				Vector3.new(5, 0.8, 5),
				revealPos,
				Color3.fromRGB(48, 34, 72),
				Enum.Material.Slate,
				revealParent
			)
			CollectionService:AddTag(revealColumn, "RevealColumn")
		end
	end
end

function WorldBootstrapService.Init()
	if hasBootstrapped then
		return
	end
	hasBootstrapped = true

	local generatedWorld = getOrCreateFolder(workspace, "GeneratedWorld")
	local createdStarterFloor, groundTopY = buildStarterBase(generatedWorld)
	buildZones(generatedWorld, createdStarterFloor, groundTopY)
end

return WorldBootstrapService
