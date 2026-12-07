--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EggConfig = require(Shared:WaitForChild("Config"):WaitForChild("EggConfig") :: any)

local localPlayer = Players.LocalPlayer

local TAGS = {
	"Treadmill",
	"EggStation",
	"ZoneGate",
	"RevealColumn",
	"GunShop",
	"BaseUpgradePad",
}

local COLOR_DARK_METAL = Color3.fromRGB(38, 42, 52)
local COLOR_STONE = Color3.fromRGB(92, 98, 110)
local COLOR_TREADMILL_NEON = Color3.fromRGB(70, 225, 255)
local COLOR_EGG_SHELL = Color3.fromRGB(246, 240, 224)
local COLOR_EGG_NEON = Color3.fromRGB(95, 240, 175)
local COLOR_GATE_OPEN = Color3.fromRGB(80, 235, 130)
local COLOR_GATE_LOCKED = Color3.fromRGB(255, 165, 60)
local COLOR_REVEAL_PURPLE = Color3.fromRGB(170, 85, 255)
local COLOR_GUNSHOP_NEON = Color3.fromRGB(70, 195, 255)
local COLOR_BASE_UPGRADE_NEON = Color3.fromRGB(80, 245, 220)

local EGG_ACCENT_COLORS: { [string]: Color3 } = {
	StarterEgg = Color3.fromRGB(95, 240, 175),
	LavaEgg = Color3.fromRGB(255, 128, 48),
	FrostEgg = Color3.fromRGB(115, 215, 255),
	CosmicEgg = Color3.fromRGB(180, 95, 255),
}

type AnimatedTreadmill = {
	baseCFrame: CFrame,
	topY: number,
	alongX: boolean,
	travelLength: number,
	stripeWidth: number,
	stripes: { BasePart },
}

type AnimatedOrb = {
	part: BasePart,
	baseCFrame: CFrame,
	bobAmp: number,
	bobSpeed: number,
	spinSpeed: number,
	extraPart: BasePart?,
	extraOffset: CFrame?,
}

type ZoneGateVisual = {
	zoneNumber: number,
	statusLabel: TextLabel,
	glowParts: { BasePart },
}

type TargetEntry = {
	tag: string,
	visualsModel: Model,
	ancestryConn: RBXScriptConnection,
	attrConn: RBXScriptConnection?,
}

local decoratedTargets: { [Instance]: TargetEntry } = {}
local pendingAncestryConns: { [Instance]: RBXScriptConnection } = {}
local animatedTreadmills: { [Instance]: AnimatedTreadmill } = {}
local animatedOrbs: { [Instance]: AnimatedOrb } = {}
local zoneGateVisuals: { [Instance]: ZoneGateVisual } = {}
local leaderstatsConns: { RBXScriptConnection } = {}

local function makeDecorPart(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	if shape then
		part.Shape = shape
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function getTargetBounds(target: Instance): (CFrame?, Vector3?)
	if target:IsA("BasePart") then
		return target.CFrame, target.Size
	elseif target:IsA("Model") then
		local cf, size = target:GetBoundingBox()
		if size.Magnitude > 0 then
			return cf, size
		end
		if target.PrimaryPart then
			return target.PrimaryPart.CFrame, target.PrimaryPart.Size
		end
	end
	return nil, nil
end

local function createBillboard(
	parent: Instance,
	adornee: BasePart,
	studsOffset: Vector3,
	titleText: string,
	titleColor: Color3,
	subText: string?,
	subColor: Color3?,
	widthStuds: number?
): (BillboardGui, TextLabel, TextLabel?)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DecorBillboard"
	billboard.Adornee = adornee
	billboard.Size = UDim2.new(widthStuds or 7.2, 0, if subText then 2.3 else 1.65, 0)
	billboard.StudsOffset = studsOffset
	billboard.MaxDistance = 85
	billboard.AlwaysOnTop = false
	billboard.LightInfluence = 0
	billboard.Parent = parent

	local bg = Instance.new("Frame")
	bg.Name = "Card"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	bg.BackgroundTransparency = 0.22
	bg.BorderSizePixel = 0
	bg.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.16, 0)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.4
	stroke.Color = titleColor
	stroke.Transparency = 0.3
	stroke.Parent = bg

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.PaddingTop = UDim.new(0.10, 0)
	padding.PaddingBottom = UDim.new(0.10, 0)
	padding.Parent = bg

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.BackgroundTransparency = 1
	titleLabel.Position = UDim2.fromScale(0, 0)
	titleLabel.Size = if subText then UDim2.fromScale(1, 0.56) else UDim2.fromScale(1, 1)
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextColor3 = titleColor
	titleLabel.TextScaled = true
	titleLabel.Text = titleText
	titleLabel.Parent = bg

	local titleConstraint = Instance.new("UITextSizeConstraint")
	titleConstraint.MaxTextSize = 26
	titleConstraint.Parent = titleLabel

	local subLabel: TextLabel? = nil
	if subText then
		local lbl = Instance.new("TextLabel")
		lbl.Name = "Subtitle"
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromScale(0, 0.58)
		lbl.Size = UDim2.fromScale(1, 0.42)
		lbl.Font = Enum.Font.GothamBold
		lbl.TextColor3 = subColor or Color3.fromRGB(220, 226, 236)
		lbl.TextScaled = true
		lbl.Text = subText
		lbl.Parent = bg

		local subConstraint = Instance.new("UITextSizeConstraint")
		subConstraint.MaxTextSize = 26
		subConstraint.Parent = lbl

		subLabel = lbl
	end

	return billboard, titleLabel, subLabel
end

local function getUnlockedZone(): number
	local ls = localPlayer:FindFirstChild("leaderstats")
	if ls then
		local uz = ls:FindFirstChild("UnlockedZone")
		if uz and (uz:IsA("IntValue") or uz:IsA("NumberValue")) then
			return uz.Value
		end
	end
	return 1
end

local function updateZoneGateVisual(visual: ZoneGateVisual, unlockedZone: number)
	local isOpen = unlockedZone >= visual.zoneNumber
	local color = if isOpen then COLOR_GATE_OPEN else COLOR_GATE_LOCKED
	visual.statusLabel.Text = if isOpen then "OPEN" else "LOCKED"
	visual.statusLabel.TextColor3 = color
	for _, part in visual.glowParts do
		part.Color = color
	end
end

local function updateAllZoneGates()
	local unlockedZone = getUnlockedZone()
	for _, visual in zoneGateVisuals do
		updateZoneGateVisual(visual, unlockedZone)
	end
end

local function buildTreadmillDecor(target: Instance, visuals: Model, cf: CFrame, size: Vector3, anchor: BasePart)
	local topY = size.Y * 0.5
	local alongX = size.X > size.Z
	local beltLength = if alongX then size.X else size.Z
	local beltWidth = if alongX then size.Z else size.X

	local railLength = math.max(beltLength, 2)
	local railOffset = math.max(beltWidth * 0.5 - 0.18, 0.5)

	if alongX then
		makeDecorPart("RailLeft", Vector3.new(railLength, 0.36, 0.32), cf * CFrame.new(0, topY + 0.18, -railOffset), COLOR_DARK_METAL, Enum.Material.Metal, visuals)
		makeDecorPart("RailRight", Vector3.new(railLength, 0.36, 0.32), cf * CFrame.new(0, topY + 0.18, railOffset), COLOR_DARK_METAL, Enum.Material.Metal, visuals)
	else
		makeDecorPart("RailLeft", Vector3.new(0.32, 0.36, railLength), cf * CFrame.new(-railOffset, topY + 0.18, 0), COLOR_DARK_METAL, Enum.Material.Metal, visuals)
		makeDecorPart("RailRight", Vector3.new(0.32, 0.36, railLength), cf * CFrame.new(railOffset, topY + 0.18, 0), COLOR_DARK_METAL, Enum.Material.Metal, visuals)
	end

	local stripeWidth = math.max(beltWidth - 0.85, 1.2)
	local stripeSize = if alongX then Vector3.new(0.32, 0.06, stripeWidth) else Vector3.new(stripeWidth, 0.06, 0.32)
	local stripes: { BasePart } = {}
	for i = 1, 4 do
		local stripe = makeDecorPart(
			"BeltStripe" .. tostring(i),
			stripeSize,
			cf * CFrame.new(0, topY + 0.05, 0),
			COLOR_TREADMILL_NEON,
			Enum.Material.Neon,
			visuals
		)
		table.insert(stripes, stripe)
	end

	animatedTreadmills[target] = {
		baseCFrame = cf,
		topY = topY + 0.05,
		alongX = alongX,
		travelLength = math.max(beltLength - 1.0, 2),
		stripeWidth = stripeWidth,
		stripes = stripes,
	}

	local tierAttr = target:GetAttribute("Tier")
	local tierNum = if typeof(tierAttr) == "number" then tierAttr else 1
	createBillboard(
		visuals,
		anchor,
		Vector3.new(0, topY + 3.6, 0),
		string.format("TREADMILL (Tier %d)", tierNum),
		COLOR_TREADMILL_NEON,
		nil,
		nil,
		6.5
	)
end

local function buildEggStationDecor(target: Instance, visuals: Model, cf: CFrame, size: Vector3, anchor: BasePart)
	local topY = size.Y * 0.5
	local ringRadius = math.max(math.min(size.X, size.Z) * 0.65, 3.6)

	local eggIdAttr = target:GetAttribute("EggId")
	local eggId = if typeof(eggIdAttr) == "string" and eggIdAttr ~= "" then eggIdAttr else "StarterEgg"
	local eggData = EggConfig[eggId] or EggConfig.StarterEgg
	local displayName = if eggData and typeof(eggData.DisplayName) == "string" then eggData.DisplayName else "Backyard Egg"
	local costCoins = if eggData and typeof(eggData.CostCoins) == "number" then eggData.CostCoins else 100
	local accentColor = EGG_ACCENT_COLORS[eggId] or COLOR_EGG_NEON

	-- Stone pedestal ring
	makeDecorPart(
		"PedestalRing",
		Vector3.new(0.45, ringRadius, ringRadius),
		cf * CFrame.new(0, topY + 0.22, 0) * CFrame.Angles(0, 0, math.rad(90)),
		COLOR_STONE,
		Enum.Material.Slate,
		visuals,
		Enum.PartType.Cylinder
	)
	makeDecorPart(
		"PedestalNeonRing",
		Vector3.new(0.15, ringRadius * 0.82, ringRadius * 0.82),
		cf * CFrame.new(0, topY + 0.48, 0) * CFrame.Angles(0, 0, math.rad(90)),
		accentColor,
		Enum.Material.Neon,
		visuals,
		Enum.PartType.Cylinder
	)

	-- Floating ovoid Egg (MeshType.Sphere scaled 2.2, 2.8, 2.2)
	local eggBaseCF = cf * CFrame.new(0, topY + 3.0, 0)
	local egg = makeDecorPart("Egg", Vector3.new(1, 1, 1), eggBaseCF, COLOR_EGG_SHELL, Enum.Material.SmoothPlastic, visuals)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(2.2, 2.8, 2.2)
	mesh.Parent = egg

	local eggAccent = makeDecorPart(
		"EggNeonBand",
		Vector3.new(0.24, 2.4, 2.4),
		eggBaseCF * CFrame.Angles(0, 0, math.rad(90)),
		accentColor,
		Enum.Material.Neon,
		visuals,
		Enum.PartType.Cylinder
	)

	animatedOrbs[target] = {
		part = egg,
		baseCFrame = eggBaseCF,
		bobAmp = 0.35,
		bobSpeed = 2.4,
		spinSpeed = 1.2,
		extraPart = eggAccent,
		extraOffset = CFrame.Angles(0, 0, math.rad(90)),
	}

	createBillboard(
		visuals,
		anchor,
		Vector3.new(0, topY + 6.4, 0),
		displayName,
		accentColor,
		string.format("%d Coins", costCoins),
		Color3.fromRGB(255, 220, 100),
		7.0
	)
end

local function buildZoneGateDecor(target: Instance, visuals: Model, cf: CFrame, size: Vector3, anchor: BasePart)
	local topY = size.Y * 0.5
	local alongX = size.X >= size.Z
	local halfSpan = (if alongX then size.X else size.Z) * 0.5 + 0.5
	local pillarHeight = 9.5
	local pillarCenterY = -size.Y * 0.5 + pillarHeight * 0.5

	local leftOffset = if alongX then CFrame.new(-halfSpan, pillarCenterY, 0) else CFrame.new(0, pillarCenterY, -halfSpan)
	local rightOffset = if alongX then CFrame.new(halfSpan, pillarCenterY, 0) else CFrame.new(0, pillarCenterY, halfSpan)

	makeDecorPart("LeftPillar", Vector3.new(1.1, pillarHeight, 1.1), cf * leftOffset, COLOR_DARK_METAL, Enum.Material.Metal, visuals)
	makeDecorPart("RightPillar", Vector3.new(1.1, pillarHeight, 1.1), cf * rightOffset, COLOR_DARK_METAL, Enum.Material.Metal, visuals)

	local glowShift = halfSpan - 0.58
	local glowLeftOffset = if alongX then CFrame.new(-glowShift, pillarCenterY, 0) else CFrame.new(0, pillarCenterY, -glowShift)
	local glowRightOffset = if alongX then CFrame.new(glowShift, pillarCenterY, 0) else CFrame.new(0, pillarCenterY, glowShift)
	local glowSize = if alongX then Vector3.new(0.22, pillarHeight - 0.6, 0.45) else Vector3.new(0.45, pillarHeight - 0.6, 0.22)

	local leftGlow = makeDecorPart("LeftGlow", glowSize, cf * glowLeftOffset, COLOR_GATE_LOCKED, Enum.Material.Neon, visuals)
	local rightGlow = makeDecorPart("RightGlow", glowSize, cf * glowRightOffset, COLOR_GATE_LOCKED, Enum.Material.Neon, visuals)

	local zoneAttr = target:GetAttribute("ZoneNumber") or target:GetAttribute("Zone")
	local zoneNumber = if typeof(zoneAttr) == "number" then zoneAttr else 2

	local _, _, subLabel = createBillboard(
		visuals,
		anchor,
		Vector3.new(0, topY + 6.5, 0),
		string.format("ZONE %d GATE", zoneNumber),
		Color3.fromRGB(235, 240, 250),
		"LOCKED",
		COLOR_GATE_LOCKED,
		8.0
	)

	if subLabel then
		local visual: ZoneGateVisual = {
			zoneNumber = zoneNumber,
			statusLabel = subLabel,
			glowParts = { leftGlow, rightGlow },
		}
		zoneGateVisuals[target] = visual
		updateZoneGateVisual(visual, getUnlockedZone())
	end
end

local function buildRevealColumnDecor(target: Instance, visuals: Model, cf: CFrame, size: Vector3, anchor: BasePart)
	local topY = size.Y * 0.5
	local ringRadius = math.max(math.min(size.X, size.Z) * 0.9, 3.8)

	makeDecorPart(
		"RuneRingBase",
		Vector3.new(0.35, ringRadius + 0.5, ringRadius + 0.5),
		cf * CFrame.new(0, topY + 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
		COLOR_DARK_METAL,
		Enum.Material.Slate,
		visuals,
		Enum.PartType.Cylinder
	)
	makeDecorPart(
		"RuneRing",
		Vector3.new(0.18, ringRadius, ringRadius),
		cf * CFrame.new(0, topY + 0.34, 0) * CFrame.Angles(0, 0, math.rad(90)),
		COLOR_REVEAL_PURPLE,
		Enum.Material.Neon,
		visuals,
		Enum.PartType.Cylinder
	)

	local orbBaseCF = cf * CFrame.new(0, topY + 2.8, 0)
	local orb = makeDecorPart(
		"Orb",
		Vector3.new(2.1, 2.1, 2.1),
		orbBaseCF,
		COLOR_REVEAL_PURPLE,
		Enum.Material.Neon,
		visuals,
		Enum.PartType.Ball
	)

	local halo = makeDecorPart(
		"OrbHalo",
		Vector3.new(0.15, 3.1, 3.1),
		orbBaseCF * CFrame.Angles(math.rad(25), 0, math.rad(72)),
		Color3.fromRGB(215, 160, 255),
		Enum.Material.Neon,
		visuals,
		Enum.PartType.Cylinder
	)

	animatedOrbs[target] = {
		part = orb,
		baseCFrame = orbBaseCF,
		bobAmp = 0.4,
		bobSpeed = 2.8,
		spinSpeed = 1.8,
		extraPart = halo,
		extraOffset = CFrame.Angles(math.rad(25), 0, math.rad(72)),
	}

	createBillboard(
		visuals,
		anchor,
		Vector3.new(0, topY + 5.8, 0),
		"REVEAL COLUMN (123 R$)",
		COLOR_REVEAL_PURPLE,
		nil,
		nil,
		9.0
	)
end

local function buildGunShopDecor(_target: Instance, visuals: Model, cf: CFrame, size: Vector3, anchor: BasePart)
	local topY = size.Y * 0.5
	local halfX = size.X * 0.5
	local halfZ = size.Z * 0.5
	local trimHeight = 0.16

	-- Neon base trim around pad perimeter
	makeDecorPart("TrimFront", Vector3.new(size.X, trimHeight, 0.22), cf * CFrame.new(0, topY + 0.08, -halfZ), COLOR_GUNSHOP_NEON, Enum.Material.Neon, visuals)
	makeDecorPart("TrimBack", Vector3.new(size.X, trimHeight, 0.22), cf * CFrame.new(0, topY + 0.08, halfZ), COLOR_GUNSHOP_NEON, Enum.Material.Neon, visuals)
	makeDecorPart("TrimLeft", Vector3.new(0.22, trimHeight, size.Z), cf * CFrame.new(-halfX, topY + 0.08, 0), COLOR_GUNSHOP_NEON, Enum.Material.Neon, visuals)
	makeDecorPart("TrimRight", Vector3.new(0.22, trimHeight, size.Z), cf * CFrame.new(halfX, topY + 0.08, 0), COLOR_GUNSHOP_NEON, Enum.Material.Neon, visuals)

	-- Angled display bar
	local displayWidth = math.max(size.X * 0.72, 3.5)
	local displayCF = cf * CFrame.new(0, topY + 1.4, halfZ * 0.45) * CFrame.Angles(math.rad(-22), 0, 0)
	makeDecorPart("DisplayBar", Vector3.new(displayWidth, 0.35, 1.4), displayCF, COLOR_DARK_METAL, Enum.Material.Metal, visuals)
	makeDecorPart("DisplayAccent", Vector3.new(displayWidth * 0.85, 0.18, 0.25), displayCF * CFrame.new(0, 0.25, 0), COLOR_GUNSHOP_NEON, Enum.Material.Neon, visuals)

	createBillboard(
		visuals,
		anchor,
		Vector3.new(0, topY + 4.8, 0),
		"GUN SHOP",
		COLOR_GUNSHOP_NEON,
		nil,
		nil,
		8.0
	)
end

local function buildBaseUpgradePadDecor(_target: Instance, visuals: Model, cf: CFrame, size: Vector3, anchor: BasePart)
	local topY = size.Y * 0.5
	local halfX = size.X * 0.5
	local halfZ = size.Z * 0.5
	local trimHeight = 0.16

	makeDecorPart("TrimFront", Vector3.new(size.X, trimHeight, 0.24), cf * CFrame.new(0, topY + 0.08, -halfZ), COLOR_BASE_UPGRADE_NEON, Enum.Material.Neon, visuals)
	makeDecorPart("TrimBack", Vector3.new(size.X, trimHeight, 0.24), cf * CFrame.new(0, topY + 0.08, halfZ), COLOR_BASE_UPGRADE_NEON, Enum.Material.Neon, visuals)
	makeDecorPart("TrimLeft", Vector3.new(0.24, trimHeight, size.Z), cf * CFrame.new(-halfX, topY + 0.08, 0), COLOR_BASE_UPGRADE_NEON, Enum.Material.Neon, visuals)
	makeDecorPart("TrimRight", Vector3.new(0.24, trimHeight, size.Z), cf * CFrame.new(halfX, topY + 0.08, 0), COLOR_BASE_UPGRADE_NEON, Enum.Material.Neon, visuals)

	local ringSize = math.max(math.min(size.X, size.Z) * 0.6, 3.0)
	makeDecorPart(
		"UpgradeInnerRing",
		Vector3.new(0.12, ringSize, ringSize),
		cf * CFrame.new(0, topY + 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)),
		COLOR_BASE_UPGRADE_NEON,
		Enum.Material.Neon,
		visuals,
		Enum.PartType.Cylinder
	)

	local postOffsetX = math.max(halfX - 0.35, 1.0)
	local postOffsetZ = math.max(halfZ - 0.35, 1.0)
	local cornerOffsets = {
		CFrame.new(-postOffsetX, topY + 0.45, -postOffsetZ),
		CFrame.new(postOffsetX, topY + 0.45, -postOffsetZ),
		CFrame.new(-postOffsetX, topY + 0.45, postOffsetZ),
		CFrame.new(postOffsetX, topY + 0.45, postOffsetZ),
	}
	for i, offset in cornerOffsets do
		makeDecorPart("CornerPost" .. tostring(i), Vector3.new(0.32, 0.9, 0.32), cf * offset, COLOR_DARK_METAL, Enum.Material.Metal, visuals)
		makeDecorPart("CornerCap" .. tostring(i), Vector3.new(0.36, 0.16, 0.36), cf * offset * CFrame.new(0, 0.5, 0), COLOR_BASE_UPGRADE_NEON, Enum.Material.Neon, visuals)
	end

	createBillboard(
		visuals,
		anchor,
		Vector3.new(0, topY + 4.8, 0),
		"BASE UPGRADE",
		COLOR_BASE_UPGRADE_NEON,
		nil,
		nil,
		8.0
	)
end

local function cleanupTarget(target: Instance)
	local pending = pendingAncestryConns[target]
	if pending then
		pending:Disconnect()
		pendingAncestryConns[target] = nil
	end
	local entry = decoratedTargets[target]
	if entry then
		entry.ancestryConn:Disconnect()
		if entry.attrConn then
			entry.attrConn:Disconnect()
		end
		if entry.visualsModel.Parent then
			entry.visualsModel:Destroy()
		end
		decoratedTargets[target] = nil
	end
	animatedTreadmills[target] = nil
	animatedOrbs[target] = nil
	zoneGateVisuals[target] = nil
end

local function decorateTarget(target: Instance, tag: string)
	if not (target:IsA("BasePart") or target:IsA("Model")) then
		return
	end
	if target:GetAttribute("SkipDecor") == true then
		return
	end
	if not target:IsDescendantOf(workspace) then
		if not pendingAncestryConns[target] then
			pendingAncestryConns[target] = target.AncestryChanged:Connect(function()
				if target:IsDescendantOf(workspace) then
					local conn = pendingAncestryConns[target]
					if conn then
						conn:Disconnect()
						pendingAncestryConns[target] = nil
					end
					if CollectionService:HasTag(target, tag) then
						decorateTarget(target, tag)
					end
				end
			end)
		end
		return
	end
	local pending = pendingAncestryConns[target]
	if pending then
		pending:Disconnect()
		pendingAncestryConns[target] = nil
	end
	if decoratedTargets[target] or target:FindFirstChild("DecorVisuals") then
		return
	end

	local cf, size = getTargetBounds(target)
	if not cf or not size then
		return
	end

	local visuals = Instance.new("Model")
	visuals.Name = "DecorVisuals"
	visuals.Parent = target

	local anchor = makeDecorPart("BillboardAnchor", Vector3.new(0.2, 0.2, 0.2), cf, COLOR_DARK_METAL, Enum.Material.SmoothPlastic, visuals)
	anchor.Transparency = 1

	if tag == "Treadmill" then
		buildTreadmillDecor(target, visuals, cf, size, anchor)
	elseif tag == "EggStation" then
		buildEggStationDecor(target, visuals, cf, size, anchor)
	elseif tag == "ZoneGate" then
		buildZoneGateDecor(target, visuals, cf, size, anchor)
	elseif tag == "RevealColumn" then
		buildRevealColumnDecor(target, visuals, cf, size, anchor)
	elseif tag == "GunShop" then
		buildGunShopDecor(target, visuals, cf, size, anchor)
	elseif tag == "BaseUpgradePad" then
		buildBaseUpgradePadDecor(target, visuals, cf, size, anchor)
	end

	local ancestryConn = target.AncestryChanged:Connect(function()
		if not target:IsDescendantOf(workspace) then
			cleanupTarget(target)
		end
	end)

	local attrConn: RBXScriptConnection? = nil
	if tag == "EggStation" then
		attrConn = target:GetAttributeChangedSignal("EggId"):Connect(function()
			if decoratedTargets[target] and CollectionService:HasTag(target, "EggStation") then
				cleanupTarget(target)
				decorateTarget(target, "EggStation")
			end
		end)
	end

	decoratedTargets[target] = {
		tag = tag,
		visualsModel = visuals,
		ancestryConn = ancestryConn,
		attrConn = attrConn,
	}
end

for _, tag in TAGS do
	for _, instance in CollectionService:GetTagged(tag) do
		decorateTarget(instance, tag)
	end

	CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance: Instance)
		decorateTarget(instance, tag)
	end)

	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance: Instance)
		local entry = decoratedTargets[instance]
		if entry and entry.tag == tag then
			cleanupTarget(instance)
		end
	end)
end

local function bindLeaderstats(ls: Instance)
	for _, conn in leaderstatsConns do
		conn:Disconnect()
	end
	table.clear(leaderstatsConns)

	local function hookStat(child: Instance)
		if child.Name == "UnlockedZone" and (child:IsA("IntValue") or child:IsA("NumberValue")) then
			table.insert(leaderstatsConns, child.Changed:Connect(updateAllZoneGates))
			updateAllZoneGates()
		end
	end

	for _, child in ls:GetChildren() do
		hookStat(child)
	end
	table.insert(leaderstatsConns, ls.ChildAdded:Connect(hookStat))
end

local existingLeaderstats = localPlayer:FindFirstChild("leaderstats")
if existingLeaderstats then
	bindLeaderstats(existingLeaderstats)
end

localPlayer.ChildAdded:Connect(function(child: Instance)
	if child.Name == "leaderstats" then
		bindLeaderstats(child)
	end
end)

RunService.RenderStepped:Connect(function()
	local now = os.clock()

	for _, tm in animatedTreadmills do
		for i, stripe in tm.stripes do
			local phase = ((now * 0.9 + (i - 1) / 4) % 1) - 0.5
			local offset = phase * tm.travelLength
			if tm.alongX then
				stripe.CFrame = tm.baseCFrame * CFrame.new(offset, tm.topY, 0)
			else
				stripe.CFrame = tm.baseCFrame * CFrame.new(0, tm.topY, offset)
			end
		end
	end

	for _, orb in animatedOrbs do
		local bobY = math.sin(now * orb.bobSpeed) * orb.bobAmp
		local rotY = now * orb.spinSpeed
		local nextCF = orb.baseCFrame * CFrame.new(0, bobY, 0) * CFrame.Angles(0, rotY, 0)
		orb.part.CFrame = nextCF
		if orb.extraPart and orb.extraOffset then
			orb.extraPart.CFrame = nextCF * orb.extraOffset
		end
	end
end)
