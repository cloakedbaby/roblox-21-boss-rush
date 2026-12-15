--!strict

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZoneConfig = require(Shared:WaitForChild("Config"):WaitForChild("ZoneConfig") :: any)

local localPlayer = Players.LocalPlayer

local TAGS = {
	"Treadmill",
	"RevealColumn",
	"GunShop",
	"BaseUpgradePad",
	"SpeedSign",
}

local ANIM_CULL_DIST = 110
local BIOME_CHECK_INTERVAL = 0.25

local COLOR_DARK_METAL = Color3.fromRGB(38, 42, 52)
local COLOR_TREADMILL_NEON = Color3.fromRGB(70, 225, 255)
local COLOR_REVEAL_PURPLE = Color3.fromRGB(170, 85, 255)
local COLOR_GUNSHOP_NEON = Color3.fromRGB(70, 195, 255)
local COLOR_BASE_UPGRADE_NEON = Color3.fromRGB(80, 245, 220)
local COLOR_SPEED_MET = Color3.fromRGB(85, 235, 130)
local COLOR_SPEED_LOW = Color3.fromRGB(255, 85, 85)

type AnimatedTreadmill = {
	baseCFrame: CFrame,
	topY: number,
	alongX: boolean,
	travelLength: number,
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

type SpeedSignVisual = {
	zoneNumber: number,
	recommendedSpeed: number,
	statusLabel: TextLabel,
	stroke: UIStroke,
	accentParts: { BasePart },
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
local speedSignVisuals: { [Instance]: SpeedSignVisual } = {}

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
): (BillboardGui, TextLabel, TextLabel?, UIStroke)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DecorBillboard"
	billboard.Adornee = adornee
	billboard.Size = UDim2.fromScale(widthStuds or 7.2, if subText then 2.3 else 1.65)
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

	return billboard, titleLabel, subLabel, stroke
end

local function getPlayerSpeed(): number
	local s = localPlayer:GetAttribute("Speed")
	return if typeof(s) == "number" then s else 0
end

local function updateSpeedSignVisual(visual: SpeedSignVisual, playerSpeed: number)
	local met = playerSpeed >= visual.recommendedSpeed
	local color = if met then COLOR_SPEED_MET else COLOR_SPEED_LOW
	visual.statusLabel.Text = if met
		then `✓ Rec. Speed {visual.recommendedSpeed}`
		else `⚠ {visual.recommendedSpeed} Speed — Train on Treadmill!`
	visual.statusLabel.TextColor3 = color
	visual.stroke.Color = color
	for _, part in visual.accentParts do
		part.Color = color
	end
end

local function updateAllSpeedSigns()
	local playerSpeed = getPlayerSpeed()
	for _, visual in speedSignVisuals do
		updateSpeedSignVisual(visual, playerSpeed)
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
		makeDecorPart(
			"RailLeft",
			Vector3.new(railLength, 0.36, 0.32),
			cf * CFrame.new(0, topY + 0.18, -railOffset),
			COLOR_DARK_METAL,
			Enum.Material.Metal,
			visuals
		)
		makeDecorPart(
			"RailRight",
			Vector3.new(railLength, 0.36, 0.32),
			cf * CFrame.new(0, topY + 0.18, railOffset),
			COLOR_DARK_METAL,
			Enum.Material.Metal,
			visuals
		)
	else
		makeDecorPart(
			"RailLeft",
			Vector3.new(0.32, 0.36, railLength),
			cf * CFrame.new(-railOffset, topY + 0.18, 0),
			COLOR_DARK_METAL,
			Enum.Material.Metal,
			visuals
		)
		makeDecorPart(
			"RailRight",
			Vector3.new(0.32, 0.36, railLength),
			cf * CFrame.new(railOffset, topY + 0.18, 0),
			COLOR_DARK_METAL,
			Enum.Material.Metal,
			visuals
		)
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
		stripes = stripes,
	}

	createBillboard(
		visuals,
		anchor,
		Vector3.new(0, topY + 3.6, 0),
		"SPEED TREADMILL",
		COLOR_TREADMILL_NEON,
		nil,
		nil,
		6.5
	)
end

local function buildSpeedSignDecor(target: Instance, visuals: Model, cf: CFrame, size: Vector3, anchor: BasePart)
	local zoneAttr = target:GetAttribute("ZoneNumber")
	local zoneNumber = if typeof(zoneAttr) == "number" then zoneAttr else 1
	local zoneData = ZoneConfig[zoneNumber]
	local recSpeed = if zoneData then zoneData.RecommendedSpeed else 0
	local zoneName = if zoneData then zoneData.Name else ("Zone " .. tostring(zoneNumber))

	local topY = size.Y * 0.5
	local strip = makeDecorPart(
		"SignNeonStrip",
		Vector3.new(math.max(size.X, 4), 0.22, 0.25),
		cf * CFrame.new(0, topY + 0.12, 0),
		COLOR_SPEED_MET,
		Enum.Material.Neon,
		visuals
	)

	local _, _, subLabel, stroke = createBillboard(
		visuals,
		anchor,
		Vector3.new(0, topY + 3.4, 0),
		`ZONE {zoneNumber} — {zoneName}`,
		Color3.fromRGB(240, 244, 250),
		`Rec. Speed {recSpeed}`,
		COLOR_SPEED_MET,
		9.5
	)

	if subLabel then
		local visual: SpeedSignVisual = {
			zoneNumber = zoneNumber,
			recommendedSpeed = recSpeed,
			statusLabel = subLabel,
			stroke = stroke,
			accentParts = { strip },
		}
		speedSignVisuals[target] = visual
		updateSpeedSignVisual(visual, getPlayerSpeed())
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

	makeDecorPart(
		"TrimFront",
		Vector3.new(size.X, trimHeight, 0.22),
		cf * CFrame.new(0, topY + 0.08, -halfZ),
		COLOR_GUNSHOP_NEON,
		Enum.Material.Neon,
		visuals
	)
	makeDecorPart(
		"TrimBack",
		Vector3.new(size.X, trimHeight, 0.22),
		cf * CFrame.new(0, topY + 0.08, halfZ),
		COLOR_GUNSHOP_NEON,
		Enum.Material.Neon,
		visuals
	)
	makeDecorPart(
		"TrimLeft",
		Vector3.new(0.22, trimHeight, size.Z),
		cf * CFrame.new(-halfX, topY + 0.08, 0),
		COLOR_GUNSHOP_NEON,
		Enum.Material.Neon,
		visuals
	)
	makeDecorPart(
		"TrimRight",
		Vector3.new(0.22, trimHeight, size.Z),
		cf * CFrame.new(halfX, topY + 0.08, 0),
		COLOR_GUNSHOP_NEON,
		Enum.Material.Neon,
		visuals
	)

	createBillboard(visuals, anchor, Vector3.new(0, topY + 4.8, 0), "GUN SHOP", COLOR_GUNSHOP_NEON, nil, nil, 8.0)
end

local function buildBaseUpgradePadDecor(_target: Instance, visuals: Model, cf: CFrame, size: Vector3, anchor: BasePart)
	local topY = size.Y * 0.5
	local halfX = size.X * 0.5
	local halfZ = size.Z * 0.5
	local trimHeight = 0.16

	makeDecorPart(
		"TrimFront",
		Vector3.new(size.X, trimHeight, 0.24),
		cf * CFrame.new(0, topY + 0.08, -halfZ),
		COLOR_BASE_UPGRADE_NEON,
		Enum.Material.Neon,
		visuals
	)
	makeDecorPart(
		"TrimBack",
		Vector3.new(size.X, trimHeight, 0.24),
		cf * CFrame.new(0, topY + 0.08, halfZ),
		COLOR_BASE_UPGRADE_NEON,
		Enum.Material.Neon,
		visuals
	)
	makeDecorPart(
		"TrimLeft",
		Vector3.new(0.24, trimHeight, size.Z),
		cf * CFrame.new(-halfX, topY + 0.08, 0),
		COLOR_BASE_UPGRADE_NEON,
		Enum.Material.Neon,
		visuals
	)
	makeDecorPart(
		"TrimRight",
		Vector3.new(0.24, trimHeight, size.Z),
		cf * CFrame.new(halfX, topY + 0.08, 0),
		COLOR_BASE_UPGRADE_NEON,
		Enum.Material.Neon,
		visuals
	)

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
	speedSignVisuals[target] = nil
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

	local anchor = makeDecorPart(
		"BillboardAnchor",
		Vector3.new(0.2, 0.2, 0.2),
		cf,
		COLOR_DARK_METAL,
		Enum.Material.SmoothPlastic,
		visuals
	)
	anchor.Transparency = 1

	if tag == "Treadmill" then
		buildTreadmillDecor(target, visuals, cf, size, anchor)
	elseif tag == "RevealColumn" then
		buildRevealColumnDecor(target, visuals, cf, size, anchor)
	elseif tag == "GunShop" then
		buildGunShopDecor(target, visuals, cf, size, anchor)
	elseif tag == "BaseUpgradePad" then
		buildBaseUpgradePadDecor(target, visuals, cf, size, anchor)
	elseif tag == "SpeedSign" then
		buildSpeedSignDecor(target, visuals, cf, size, anchor)
	end

	local ancestryConn = target.AncestryChanged:Connect(function()
		if not target:IsDescendantOf(workspace) then
			cleanupTarget(target)
		end
	end)

	decoratedTargets[target] = {
		tag = tag,
		visualsModel = visuals,
		ancestryConn = ancestryConn,
		attrConn = nil,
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

localPlayer:GetAttributeChangedSignal("Speed"):Connect(updateAllSpeedSigns)

-- Discrete zone-transition biome tinting (never per-frame)
local currentBiomeZone = -1
local lastBiomeCheck = 0
local SAFE_LINE_Z = -65
local ZONE_LENGTH = 80
local BIOME_TWEEN_INFO = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function getBiomePreset(zone: number): (Color3, Color3, number)
	if zone <= 0 then
		return Color3.fromRGB(165, 210, 255), Color3.fromRGB(255, 255, 255), 0.22
	elseif zone == 3 or zone == 10 then
		return Color3.fromRGB(255, 165, 115), Color3.fromRGB(255, 230, 215), 0.28
	elseif zone == 7 or zone == 14 then
		return Color3.fromRGB(180, 230, 255), Color3.fromRGB(225, 245, 255), 0.28
	elseif zone == 21 then
		return Color3.fromRGB(115, 85, 155), Color3.fromRGB(205, 190, 230), 0.38
	end
	local zData = ZoneConfig[zone]
	local tint = if zData and zData.BodyColor then zData.BodyColor else Color3.fromRGB(165, 210, 255)
	local blended = Color3.fromRGB(165, 210, 255):Lerp(tint, 0.25)
	return blended, Color3.fromRGB(255, 255, 255):Lerp(tint, 0.08), 0.24
end

local function updateBiomeIfChanged(rootPos: Vector3)
	local zone = 0
	if rootPos.Z < SAFE_LINE_Z then
		zone = math.clamp(math.floor((SAFE_LINE_Z - rootPos.Z) / ZONE_LENGTH) + 1, 1, 21)
	end
	if zone == currentBiomeZone then
		return
	end
	currentBiomeZone = zone

	local atmoColor, ccTint, atmoDensity = getBiomePreset(zone)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		TweenService:Create(atmosphere, BIOME_TWEEN_INFO, {
			Color = atmoColor,
			Density = atmoDensity,
		}):Play()
	end
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then
		TweenService:Create(cc, BIOME_TWEEN_INFO, {
			TintColor = ccTint,
		}):Play()
	end
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local camera = workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else Vector3.zero

	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if root and now - lastBiomeCheck >= BIOME_CHECK_INTERVAL then
		lastBiomeCheck = now
		updateBiomeIfChanged(root.Position)
	end

	for _, tm in animatedTreadmills do
		if (tm.baseCFrame.Position - camPos).Magnitude <= ANIM_CULL_DIST then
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
	end

	for _, orb in animatedOrbs do
		if (orb.baseCFrame.Position - camPos).Magnitude <= ANIM_CULL_DIST then
			local bobY = math.sin(now * orb.bobSpeed) * orb.bobAmp
			local rotY = now * orb.spinSpeed
			local nextCF = orb.baseCFrame * CFrame.new(0, bobY, 0) * CFrame.Angles(0, rotY, 0)
			orb.part.CFrame = nextCF
			if orb.extraPart and orb.extraOffset then
				orb.extraPart.CFrame = nextCF * orb.extraOffset
			end
		end
	end
end)
