--!strict

local AssetRegistry = require(script.Parent.AssetRegistry)
local EggConfig = require(script.Parent.Config.EggConfig)
local ZoneConfig = require(script.Parent.Config.ZoneConfig)

export type BossRigMetrics = {
	hipHeight: number,
	rootToFeet: number,
	headTopOffset: number,
	bodyHalfExtent: number,
}

export type PetVisualSpec = {
	primaryColor: Color3,
	secondaryColor: Color3,
	accentColor: Color3,
	archetype: string,
	rarity: string,
}

export type PetPartOffset = {
	part: BasePart,
	offset: CFrame,
}

type BrickSpec = {
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	useStuds: boolean?,
	canQuery: boolean?,
	isHeadAccent: boolean?,
	isCoreLimb: boolean?,
	isOuterGalaxy: boolean?,
}

type PresetDefinition = {
	coreWidth: number,
	coreHeight: number,
	coreDepth: number,
	particleColor: Color3,
	lightColor: Color3?,
	bricks: { BrickSpec },
}

type BoundEntry = {
	posY: number,
	halfY: number,
	isHeadAccent: boolean,
}

local StudModelFactory = {}

local CORE_LIMB_NAMES: { [string]: boolean } = {
	Torso = true,
	Head = true,
	LeftArm = true,
	RightArm = true,
	LeftLeg = true,
	RightLeg = true,
}

local function applyStudSurfaces(part: BasePart, useStuds: boolean)
	if useStuds then
		part.TopSurface = Enum.SurfaceType.Studs
		part.FrontSurface = Enum.SurfaceType.Studs
		part.BackSurface = Enum.SurfaceType.Studs
		part.LeftSurface = Enum.SurfaceType.Studs
		part.RightSurface = Enum.SurfaceType.Studs
		part.BottomSurface = Enum.SurfaceType.Smooth
	else
		part.TopSurface = Enum.SurfaceType.Smooth
		part.FrontSurface = Enum.SurfaceType.Smooth
		part.BackSurface = Enum.SurfaceType.Smooth
		part.LeftSurface = Enum.SurfaceType.Smooth
		part.RightSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
end

local function computeOrientedHalfY(cf: CFrame, size: Vector3): number
	return 0.5 * (math.abs(cf.XVector.Y) * size.X + math.abs(cf.YVector.Y) * size.Y + math.abs(cf.ZVector.Y) * size.Z)
end

local function darkenColor(color: Color3, factor: number): Color3
	return Color3.new(
		math.clamp(color.R * factor, 0, 1),
		math.clamp(color.G * factor, 0, 1),
		math.clamp(color.B * factor, 0, 1)
	)
end

local function deriveAccentColor(primary: Color3): Color3
	local h, s, v = primary:ToHSV()
	local shiftedHue = (h + 0.45) % 1
	local nextSat = math.clamp(math.max(s, 0.75), 0.75, 1)
	local nextVal = math.clamp(math.max(v, 0.9), 0.9, 1)
	return Color3.fromHSV(shiftedHue, nextSat, nextVal)
end

local function sanitizeScale(rawScale: number?): number
	if type(rawScale) == "number" and rawScale == rawScale and math.abs(rawScale) ~= math.huge then
		return math.clamp(rawScale, 0.5, 3.5)
	end
	return 1.4
end

local function buildChickenPreset(): PresetDefinition
	local bodyWhite = Color3.fromRGB(246, 240, 224)
	local wingCream = Color3.fromRGB(232, 224, 202)
	local combRed = Color3.fromRGB(220, 48, 48)
	local beakOrange = Color3.fromRGB(245, 155, 42)
	local braceletGold = Color3.fromRGB(255, 208, 48)
	local eyeBlack = Color3.fromRGB(20, 22, 28)

	return {
		coreWidth = 2.2,
		coreHeight = 2.0,
		coreDepth = 2.5,
		particleColor = Color3.fromRGB(255, 225, 145),
		lightColor = nil,
		bricks = {
			{
				name = "Torso",
				size = Vector3.new(2.2, 2.0, 2.5),
				offset = CFrame.new(0, 0.0, 0.1),
				color = bodyWhite,
				canQuery = true,
			},
			{
				name = "Head",
				size = Vector3.new(1.35, 1.35, 1.35),
				offset = CFrame.new(0, 1.45, -0.55),
				color = bodyWhite,
				canQuery = true,
			},
			{
				name = "Comb",
				size = Vector3.new(0.35, 0.55, 0.95),
				offset = CFrame.new(0, 2.35, -0.55),
				color = combRed,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "Beak",
				size = Vector3.new(0.55, 0.35, 0.65),
				offset = CFrame.new(0, 1.32, -1.45),
				color = beakOrange,
				canQuery = false,
			},
			{
				name = "Wattle",
				size = Vector3.new(0.32, 0.42, 0.32),
				offset = CFrame.new(0, 0.96, -1.25),
				color = combRed,
				canQuery = false,
			},
			{
				name = "LeftEye",
				size = Vector3.new(0.22, 0.24, 0.14),
				offset = CFrame.new(-0.36, 1.62, -1.22),
				color = eyeBlack,
				material = Enum.Material.SmoothPlastic,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightEye",
				size = Vector3.new(0.22, 0.24, 0.14),
				offset = CFrame.new(0.36, 1.62, -1.22),
				color = eyeBlack,
				material = Enum.Material.SmoothPlastic,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftBrow",
				size = Vector3.new(0.42, 0.14, 0.18),
				offset = CFrame.new(-0.38, 1.82, -1.24) * CFrame.Angles(0, 0, math.rad(-18)),
				color = combRed,
				canQuery = false,
			},
			{
				name = "RightBrow",
				size = Vector3.new(0.42, 0.14, 0.18),
				offset = CFrame.new(0.38, 1.82, -1.24) * CFrame.Angles(0, 0, math.rad(18)),
				color = combRed,
				canQuery = false,
			},
			{
				name = "Tail",
				size = Vector3.new(1.2, 0.95, 0.9),
				offset = CFrame.new(0, 0.85, 1.55) * CFrame.Angles(math.rad(-25), 0, 0),
				color = wingCream,
				canQuery = false,
			},
			{
				name = "LeftWing",
				size = Vector3.new(0.42, 1.35, 1.65),
				offset = CFrame.new(-1.3, 0.05, 0.1) * CFrame.Angles(0, 0, math.rad(10)),
				color = wingCream,
				canQuery = true,
			},
			{
				name = "RightWing",
				size = Vector3.new(0.42, 1.35, 1.65),
				offset = CFrame.new(1.3, 0.05, 0.1) * CFrame.Angles(0, 0, math.rad(-10)),
				color = wingCream,
				canQuery = true,
			},
			{
				name = "LeftLeg",
				size = Vector3.new(0.45, 1.35, 0.45),
				offset = CFrame.new(-0.55, -1.55, 0.05),
				color = beakOrange,
				canQuery = true,
			},
			{
				name = "RightLeg",
				size = Vector3.new(0.45, 1.35, 0.45),
				offset = CFrame.new(0.55, -1.55, 0.05),
				color = beakOrange,
				canQuery = true,
			},
			{
				name = "LeftBracelet",
				size = Vector3.new(0.58, 0.24, 0.58),
				offset = CFrame.new(-0.55, -1.85, 0.05),
				color = braceletGold,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightBracelet",
				size = Vector3.new(0.58, 0.24, 0.58),
				offset = CFrame.new(0.55, -1.85, 0.05),
				color = braceletGold,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftFoot",
				size = Vector3.new(0.75, 0.35, 1.1),
				offset = CFrame.new(-0.55, -2.35, -0.15),
				color = beakOrange,
				canQuery = true,
			},
			{
				name = "RightFoot",
				size = Vector3.new(0.75, 0.35, 1.1),
				offset = CFrame.new(0.55, -2.35, -0.15),
				color = beakOrange,
				canQuery = true,
			},
		},
	}
end

local function buildMagmaDemonPreset(): PresetDefinition
	local obsidian = Color3.fromRGB(48, 28, 32)
	local crimson = Color3.fromRGB(168, 42, 30)
	local magmaGlow = Color3.fromRGB(255, 118, 28)

	return {
		coreWidth = 2.3,
		coreHeight = 2.3,
		coreDepth = 1.4,
		particleColor = magmaGlow,
		lightColor = magmaGlow,
		bricks = {
			{
				name = "Torso",
				size = Vector3.new(2.3, 2.3, 1.4),
				offset = CFrame.new(0, 0.15, 0),
				color = obsidian,
				canQuery = true,
			},
			{
				name = "ChestCore",
				size = Vector3.new(1.05, 1.05, 0.3),
				offset = CFrame.new(0, 0.25, -0.65) * CFrame.Angles(0, 0, math.rad(45)),
				color = magmaGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "Head",
				size = Vector3.new(1.35, 1.3, 1.35),
				offset = CFrame.new(0, 1.9, -0.35),
				color = crimson,
				canQuery = true,
			},
			{
				name = "LeftEye",
				size = Vector3.new(0.26, 0.18, 0.15),
				offset = CFrame.new(-0.34, 1.98, -0.99),
				color = magmaGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightEye",
				size = Vector3.new(0.26, 0.18, 0.15),
				offset = CFrame.new(0.34, 1.98, -0.99),
				color = magmaGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftHorn",
				size = Vector3.new(0.34, 0.95, 0.34),
				offset = CFrame.new(-0.58, 2.8, -0.3) * CFrame.Angles(math.rad(15), 0, math.rad(22)),
				color = magmaGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "RightHorn",
				size = Vector3.new(0.34, 0.95, 0.34),
				offset = CFrame.new(0.58, 2.8, -0.3) * CFrame.Angles(math.rad(15), 0, math.rad(-22)),
				color = magmaGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "LeftShoulder",
				size = Vector3.new(1.05, 0.95, 1.35),
				offset = CFrame.new(-1.6, 0.85, 0) * CFrame.Angles(0, 0, math.rad(12)),
				color = crimson,
				canQuery = true,
			},
			{
				name = "RightShoulder",
				size = Vector3.new(1.05, 0.95, 1.35),
				offset = CFrame.new(1.6, 0.85, 0) * CFrame.Angles(0, 0, math.rad(-12)),
				color = crimson,
				canQuery = true,
			},
			{
				name = "LeftArm",
				size = Vector3.new(0.75, 1.55, 0.85),
				offset = CFrame.new(-1.65, -0.1, -0.05),
				color = obsidian,
				canQuery = true,
			},
			{
				name = "RightArm",
				size = Vector3.new(0.75, 1.55, 0.85),
				offset = CFrame.new(1.65, -0.1, -0.05),
				color = obsidian,
				canQuery = true,
			},
			{
				name = "LeftFist",
				size = Vector3.new(0.88, 0.65, 0.95),
				offset = CFrame.new(-1.65, -1.05, -0.15),
				color = magmaGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = true,
			},
			{
				name = "RightFist",
				size = Vector3.new(0.88, 0.65, 0.95),
				offset = CFrame.new(1.65, -1.05, -0.15),
				color = magmaGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = true,
			},
			{
				name = "LeftLeg",
				size = Vector3.new(0.85, 1.55, 0.9),
				offset = CFrame.new(-0.62, -1.6, 0),
				color = obsidian,
				canQuery = true,
			},
			{
				name = "RightLeg",
				size = Vector3.new(0.85, 1.55, 0.9),
				offset = CFrame.new(0.62, -1.6, 0),
				color = obsidian,
				canQuery = true,
			},
			{
				name = "LeftFoot",
				size = Vector3.new(0.95, 0.45, 1.25),
				offset = CFrame.new(-0.62, -2.55, -0.15),
				color = crimson,
				canQuery = true,
			},
			{
				name = "RightFoot",
				size = Vector3.new(0.95, 0.45, 1.25),
				offset = CFrame.new(0.62, -2.55, -0.15),
				color = crimson,
				canQuery = true,
			},
			{
				name = "Tail",
				size = Vector3.new(0.35, 0.35, 1.7),
				offset = CFrame.new(0, -0.85, 1.25) * CFrame.Angles(math.rad(-25), 0, 0),
				color = crimson,
				canQuery = false,
			},
			{
				name = "LeftWing",
				size = Vector3.new(1.5, 1.85, 0.25),
				offset = CFrame.new(-1.35, 0.85, 0.95) * CFrame.Angles(math.rad(15), math.rad(28), math.rad(18)),
				color = crimson,
				canQuery = true,
			},
			{
				name = "RightWing",
				size = Vector3.new(1.5, 1.85, 0.25),
				offset = CFrame.new(1.35, 0.85, 0.95) * CFrame.Angles(math.rad(15), math.rad(-28), math.rad(-18)),
				color = crimson,
				canQuery = true,
			},
		},
	}
end

local function buildKingKongPreset(): PresetDefinition
	local furDark = Color3.fromRGB(54, 48, 44)
	local furMid = Color3.fromRGB(82, 72, 62)
	local skinTan = Color3.fromRGB(135, 108, 86)
	local eyeRed = Color3.fromRGB(255, 45, 45)
	local mouthRed = Color3.fromRGB(175, 28, 34)
	local fangWhite = Color3.fromRGB(248, 246, 238)
	local crownGold = Color3.fromRGB(255, 208, 48)

	return {
		coreWidth = 2.9,
		coreHeight = 2.4,
		coreDepth = 1.9,
		particleColor = eyeRed,
		lightColor = nil,
		bricks = {
			{
				name = "Torso",
				size = Vector3.new(2.9, 2.4, 1.9),
				offset = CFrame.new(0, 0.2, 0.05),
				color = furDark,
				canQuery = true,
			},
			{
				name = "ChestPlate",
				size = Vector3.new(2.1, 1.45, 0.35),
				offset = CFrame.new(0, 0.3, -0.85),
				color = skinTan,
				canQuery = false,
			},
			{
				name = "BackPlate",
				size = Vector3.new(1.4, 1.8, 0.45),
				offset = CFrame.new(0, 0.3, 1.0),
				color = furMid,
				canQuery = false,
			},
			{
				name = "Head",
				size = Vector3.new(1.55, 1.45, 1.5),
				offset = CFrame.new(0, 1.95, -0.45),
				color = furDark,
				canQuery = true,
			},
			{
				name = "Snout",
				size = Vector3.new(1.05, 0.45, 0.65),
				offset = CFrame.new(0, 1.78, -1.2),
				color = skinTan,
				canQuery = false,
			},
			{
				name = "OpenMouth",
				size = Vector3.new(0.86, 0.36, 0.56),
				offset = CFrame.new(0, 1.46, -1.16),
				color = mouthRed,
				material = Enum.Material.SmoothPlastic,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftFang",
				size = Vector3.new(0.14, 0.2, 0.14),
				offset = CFrame.new(-0.28, 1.56, -1.4),
				color = fangWhite,
				material = Enum.Material.SmoothPlastic,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightFang",
				size = Vector3.new(0.14, 0.2, 0.14),
				offset = CFrame.new(0.28, 1.56, -1.4),
				color = fangWhite,
				material = Enum.Material.SmoothPlastic,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "BrowRidge",
				size = Vector3.new(1.45, 0.32, 0.45),
				offset = CFrame.new(0, 2.25, -1.12),
				color = furMid,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "CrownBase",
				size = Vector3.new(0.95, 0.24, 0.95),
				offset = CFrame.new(0, 2.78, -0.45),
				color = crownGold,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "CrownLeftProng",
				size = Vector3.new(0.22, 0.48, 0.22),
				offset = CFrame.new(-0.34, 3.08, -0.58) * CFrame.Angles(0, 0, math.rad(10)),
				color = crownGold,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "CrownCenterProng",
				size = Vector3.new(0.24, 0.58, 0.24),
				offset = CFrame.new(0, 3.14, -0.62),
				color = crownGold,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "CrownRightProng",
				size = Vector3.new(0.22, 0.48, 0.22),
				offset = CFrame.new(0.34, 3.08, -0.58) * CFrame.Angles(0, 0, math.rad(-10)),
				color = crownGold,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "LeftEye",
				size = Vector3.new(0.24, 0.2, 0.14),
				offset = CFrame.new(-0.38, 2.08, -1.18),
				color = eyeRed,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightEye",
				size = Vector3.new(0.24, 0.2, 0.14),
				offset = CFrame.new(0.38, 2.08, -1.18),
				color = eyeRed,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftShoulder",
				size = Vector3.new(1.2, 1.1, 1.45),
				offset = CFrame.new(-1.95, 0.85, -0.05),
				color = furMid,
				canQuery = true,
			},
			{
				name = "RightShoulder",
				size = Vector3.new(1.2, 1.1, 1.45),
				offset = CFrame.new(1.95, 0.85, -0.05),
				color = furMid,
				canQuery = true,
			},
			{
				name = "LeftArm",
				size = Vector3.new(0.95, 1.85, 1.05),
				offset = CFrame.new(-2.05, -0.35, -0.25),
				color = furDark,
				canQuery = true,
			},
			{
				name = "RightArm",
				size = Vector3.new(0.95, 1.85, 1.05),
				offset = CFrame.new(2.05, -0.35, -0.25),
				color = furDark,
				canQuery = true,
			},
			{
				name = "LeftWristCuff",
				size = Vector3.new(1.12, 0.28, 1.22),
				offset = CFrame.new(-2.05, -1.08, -0.32),
				color = crownGold,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightWristCuff",
				size = Vector3.new(1.12, 0.28, 1.22),
				offset = CFrame.new(2.05, -1.08, -0.32),
				color = crownGold,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftFist",
				size = Vector3.new(1.1, 0.85, 1.15),
				offset = CFrame.new(-2.05, -1.5, -0.4),
				color = skinTan,
				canQuery = true,
			},
			{
				name = "RightFist",
				size = Vector3.new(1.1, 0.85, 1.15),
				offset = CFrame.new(2.05, -1.5, -0.4),
				color = skinTan,
				canQuery = true,
			},
			{
				name = "LeftLeg",
				size = Vector3.new(1.0, 1.55, 1.05),
				offset = CFrame.new(-0.8, -1.55, 0.1),
				color = furDark,
				canQuery = true,
			},
			{
				name = "RightLeg",
				size = Vector3.new(1.0, 1.55, 1.05),
				offset = CFrame.new(0.8, -1.55, 0.1),
				color = furDark,
				canQuery = true,
			},
			{
				name = "LeftFoot",
				size = Vector3.new(1.15, 0.48, 1.45),
				offset = CFrame.new(-0.8, -2.5, -0.1),
				color = skinTan,
				canQuery = true,
			},
			{
				name = "RightFoot",
				size = Vector3.new(1.15, 0.48, 1.45),
				offset = CFrame.new(0.8, -2.5, -0.1),
				color = skinTan,
				canQuery = true,
			},
		},
	}
end

local function buildKaijuPreset(bodyColor: Color3?): PresetDefinition
	local scaleDark = darkenColor(bodyColor or Color3.fromRGB(52, 74, 62), 0.72)
	local scaleMain = bodyColor or Color3.fromRGB(68, 108, 82)
	local atomicCyan = Color3.fromRGB(75, 245, 215)

	return {
		coreWidth = 2.65,
		coreHeight = 2.5,
		coreDepth = 1.85,
		particleColor = atomicCyan,
		lightColor = atomicCyan,
		bricks = {
			{
				name = "Torso",
				size = Vector3.new(2.65, 2.5, 1.85),
				offset = CFrame.new(0, 0.25, 0),
				color = scaleMain,
				canQuery = true,
			},
			{
				name = "ChestCore",
				size = Vector3.new(0.95, 1.25, 0.35),
				offset = CFrame.new(0, 0.35, -0.88),
				color = atomicCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "Head",
				size = Vector3.new(1.45, 1.35, 1.65),
				offset = CFrame.new(0, 2.0, -0.55),
				color = scaleMain,
				canQuery = true,
			},
			{
				name = "Jaw",
				size = Vector3.new(1.2, 0.42, 1.05),
				offset = CFrame.new(0, 1.38, -0.88),
				color = scaleDark,
				canQuery = false,
			},
			{
				name = "LeftEye",
				size = Vector3.new(0.24, 0.2, 0.14),
				offset = CFrame.new(-0.42, 2.15, -1.35),
				color = atomicCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightEye",
				size = Vector3.new(0.24, 0.2, 0.14),
				offset = CFrame.new(0.42, 2.15, -1.35),
				color = atomicCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "DorsalTop",
				size = Vector3.new(0.35, 0.95, 0.65),
				offset = CFrame.new(0, 1.55, 1.05) * CFrame.Angles(math.rad(-20), 0, 0),
				color = atomicCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "DorsalMid",
				size = Vector3.new(0.4, 1.1, 0.7),
				offset = CFrame.new(0, 0.45, 1.15) * CFrame.Angles(math.rad(-25), 0, 0),
				color = atomicCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "Tail",
				size = Vector3.new(0.85, 0.85, 2.35),
				offset = CFrame.new(0, -1.1, 1.65) * CFrame.Angles(math.rad(-20), 0, 0),
				color = scaleDark,
				canQuery = false,
			},
			{
				name = "LeftArm",
				size = Vector3.new(0.82, 1.65, 0.9),
				offset = CFrame.new(-1.8, 0.05, -0.15),
				color = scaleDark,
				canQuery = true,
			},
			{
				name = "RightArm",
				size = Vector3.new(0.82, 1.65, 0.9),
				offset = CFrame.new(1.8, 0.05, -0.15),
				color = scaleDark,
				canQuery = true,
			},
			{
				name = "LeftLeg",
				size = Vector3.new(0.95, 1.6, 1.05),
				offset = CFrame.new(-0.72, -1.6, 0),
				color = scaleDark,
				canQuery = true,
			},
			{
				name = "RightLeg",
				size = Vector3.new(0.95, 1.6, 1.05),
				offset = CFrame.new(0.72, -1.6, 0),
				color = scaleDark,
				canQuery = true,
			},
			{
				name = "LeftFoot",
				size = Vector3.new(1.1, 0.45, 1.35),
				offset = CFrame.new(-0.72, -2.55, -0.15),
				color = scaleMain,
				canQuery = true,
			},
			{
				name = "RightFoot",
				size = Vector3.new(1.1, 0.45, 1.35),
				offset = CFrame.new(0.72, -2.55, -0.15),
				color = scaleMain,
				canQuery = true,
			},
		},
	}
end

local function buildAlienExperimentPreset(bodyColor: Color3?): PresetDefinition
	local hullColor = bodyColor or Color3.fromRGB(115, 215, 135)
	local darkAlloy = Color3.fromRGB(42, 48, 64)
	local plasmaNeon = Color3.fromRGB(95, 255, 215)

	return {
		coreWidth = 2.25,
		coreHeight = 2.3,
		coreDepth = 1.4,
		particleColor = plasmaNeon,
		lightColor = plasmaNeon,
		bricks = {
			{
				name = "Torso",
				size = Vector3.new(2.25, 2.3, 1.4),
				offset = CFrame.new(0, 0.2, 0),
				color = darkAlloy,
				canQuery = true,
			},
			{
				name = "ReactorCore",
				size = Vector3.new(0.9, 0.9, 0.35),
				offset = CFrame.new(0, 0.35, -0.65),
				color = plasmaNeon,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "Head",
				size = Vector3.new(1.55, 1.55, 1.55),
				offset = CFrame.new(0, 2.05, -0.25),
				color = hullColor,
				canQuery = true,
			},
			{
				name = "BrainDome",
				size = Vector3.new(1.2, 0.75, 1.2),
				offset = CFrame.new(0, 2.95, -0.25),
				color = plasmaNeon,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "Visor",
				size = Vector3.new(1.25, 0.38, 0.25),
				offset = CFrame.new(0, 2.1, -0.98),
				color = Color3.fromRGB(255, 75, 145),
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftAntenna",
				size = Vector3.new(0.16, 0.85, 0.16),
				offset = CFrame.new(-0.52, 3.25, -0.25) * CFrame.Angles(0, 0, math.rad(16)),
				color = plasmaNeon,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "RightAntenna",
				size = Vector3.new(0.16, 0.85, 0.16),
				offset = CFrame.new(0.52, 3.25, -0.25) * CFrame.Angles(0, 0, math.rad(-16)),
				color = plasmaNeon,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "LeftArm",
				size = Vector3.new(0.72, 1.75, 0.78),
				offset = CFrame.new(-1.62, -0.05, -0.05),
				color = hullColor,
				canQuery = true,
			},
			{
				name = "RightArm",
				size = Vector3.new(0.72, 1.75, 0.78),
				offset = CFrame.new(1.62, -0.05, -0.05),
				color = hullColor,
				canQuery = true,
			},
			{
				name = "LeftLeg",
				size = Vector3.new(0.78, 1.6, 0.82),
				offset = CFrame.new(-0.62, -1.65, 0),
				color = darkAlloy,
				canQuery = true,
			},
			{
				name = "RightLeg",
				size = Vector3.new(0.78, 1.6, 0.82),
				offset = CFrame.new(0.62, -1.65, 0),
				color = darkAlloy,
				canQuery = true,
			},
			{
				name = "LeftFoot",
				size = Vector3.new(0.92, 0.42, 1.15),
				offset = CFrame.new(-0.62, -2.55, -0.12),
				color = hullColor,
				canQuery = true,
			},
			{
				name = "RightFoot",
				size = Vector3.new(0.92, 0.42, 1.15),
				offset = CFrame.new(0.62, -2.55, -0.12),
				color = hullColor,
				canQuery = true,
			},
		},
	}
end

local function buildIceBigfootPreset(): PresetDefinition
	local snowFur = Color3.fromRGB(218, 240, 255)
	local frostBlue = Color3.fromRGB(110, 185, 235)
	local iceCyan = Color3.fromRGB(95, 245, 255)

	return {
		coreWidth = 2.7,
		coreHeight = 2.4,
		coreDepth = 1.75,
		particleColor = iceCyan,
		lightColor = iceCyan,
		bricks = {
			{
				name = "Torso",
				size = Vector3.new(2.7, 2.4, 1.75),
				offset = CFrame.new(0, 0.2, 0),
				color = snowFur,
				canQuery = true,
			},
			{
				name = "IceCore",
				size = Vector3.new(1.0, 1.0, 0.35),
				offset = CFrame.new(0, 0.35, -0.82) * CFrame.Angles(0, 0, math.rad(45)),
				color = iceCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "Head",
				size = Vector3.new(1.45, 1.4, 1.4),
				offset = CFrame.new(0, 1.95, -0.4),
				color = snowFur,
				canQuery = true,
			},
			{
				name = "BrowRidge",
				size = Vector3.new(1.38, 0.32, 0.4),
				offset = CFrame.new(0, 2.25, -1.04),
				color = frostBlue,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "Jaw",
				size = Vector3.new(1.1, 0.45, 0.55),
				offset = CFrame.new(0, 1.48, -0.95),
				color = frostBlue,
				canQuery = false,
			},
			{
				name = "LeftEye",
				size = Vector3.new(0.26, 0.2, 0.14),
				offset = CFrame.new(-0.36, 2.02, -1.09),
				color = iceCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightEye",
				size = Vector3.new(0.26, 0.2, 0.14),
				offset = CFrame.new(0.36, 2.02, -1.09),
				color = iceCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftShoulder",
				size = Vector3.new(1.15, 1.05, 1.35),
				offset = CFrame.new(-1.82, 0.85, 0),
				color = frostBlue,
				canQuery = true,
			},
			{
				name = "RightShoulder",
				size = Vector3.new(1.15, 1.05, 1.35),
				offset = CFrame.new(1.82, 0.85, 0),
				color = frostBlue,
				canQuery = true,
			},
			{
				name = "LeftSpike",
				size = Vector3.new(0.42, 0.95, 0.42),
				offset = CFrame.new(-1.9, 1.65, 0.1) * CFrame.Angles(0, 0, math.rad(20)),
				color = iceCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightSpike",
				size = Vector3.new(0.42, 0.95, 0.42),
				offset = CFrame.new(1.9, 1.65, 0.1) * CFrame.Angles(0, 0, math.rad(-20)),
				color = iceCyan,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftArm",
				size = Vector3.new(0.88, 1.7, 0.95),
				offset = CFrame.new(-1.9, -0.25, -0.1),
				color = snowFur,
				canQuery = true,
			},
			{
				name = "RightArm",
				size = Vector3.new(0.88, 1.7, 0.95),
				offset = CFrame.new(1.9, -0.25, -0.1),
				color = snowFur,
				canQuery = true,
			},
			{
				name = "LeftFist",
				size = Vector3.new(1.05, 0.72, 1.1),
				offset = CFrame.new(-1.9, -1.3, -0.2),
				color = frostBlue,
				canQuery = true,
			},
			{
				name = "RightFist",
				size = Vector3.new(1.05, 0.72, 1.1),
				offset = CFrame.new(1.9, -1.3, -0.2),
				color = frostBlue,
				canQuery = true,
			},
			{
				name = "LeftLeg",
				size = Vector3.new(0.95, 1.6, 1.0),
				offset = CFrame.new(-0.72, -1.55, 0.05),
				color = snowFur,
				canQuery = true,
			},
			{
				name = "RightLeg",
				size = Vector3.new(0.95, 1.6, 1.0),
				offset = CFrame.new(0.72, -1.55, 0.05),
				color = snowFur,
				canQuery = true,
			},
			{
				name = "LeftFoot",
				size = Vector3.new(1.12, 0.48, 1.4),
				offset = CFrame.new(-0.72, -2.5, -0.15),
				color = frostBlue,
				canQuery = true,
			},
			{
				name = "RightFoot",
				size = Vector3.new(1.12, 0.48, 1.4),
				offset = CFrame.new(0.72, -2.5, -0.15),
				color = frostBlue,
				canQuery = true,
			},
		},
	}
end

local function buildUnseenBeastPreset(): PresetDefinition
	local outerGalaxy = Color3.fromRGB(78, 38, 165)
	local neonViolet = Color3.fromRGB(190, 95, 255)
	local starCoreGlow = Color3.fromRGB(228, 180, 255)

	return {
		coreWidth = 2.4,
		coreHeight = 2.5,
		coreDepth = 1.45,
		particleColor = neonViolet,
		lightColor = neonViolet,
		bricks = {
			{
				name = "Torso",
				size = Vector3.new(2.4, 2.5, 1.45),
				offset = CFrame.new(0, 0.2, 0),
				color = outerGalaxy,
				canQuery = true,
				isCoreLimb = true,
				isOuterGalaxy = true,
			},
			{
				name = "Head",
				size = Vector3.new(1.45, 1.45, 1.45),
				offset = CFrame.new(0, 2.05, -0.35),
				color = outerGalaxy,
				canQuery = true,
				isCoreLimb = true,
				isOuterGalaxy = true,
			},
			{
				name = "LeftShoulder",
				size = Vector3.new(1.1, 1.0, 1.25),
				offset = CFrame.new(-1.75, 1.05, 0),
				color = outerGalaxy,
				canQuery = true,
				isOuterGalaxy = true,
			},
			{
				name = "RightShoulder",
				size = Vector3.new(1.1, 1.0, 1.25),
				offset = CFrame.new(1.75, 1.05, 0),
				color = outerGalaxy,
				canQuery = true,
				isOuterGalaxy = true,
			},
			{
				name = "LeftArm",
				size = Vector3.new(0.8, 2.0, 0.85),
				offset = CFrame.new(-1.85, -0.05, -0.05),
				color = outerGalaxy,
				canQuery = true,
				isCoreLimb = true,
				isOuterGalaxy = true,
			},
			{
				name = "RightArm",
				size = Vector3.new(0.8, 2.0, 0.85),
				offset = CFrame.new(1.85, -0.05, -0.05),
				color = outerGalaxy,
				canQuery = true,
				isCoreLimb = true,
				isOuterGalaxy = true,
			},
			{
				name = "LeftLeg",
				size = Vector3.new(0.85, 1.95, 0.9),
				offset = CFrame.new(-0.68, -1.9, 0),
				color = outerGalaxy,
				canQuery = true,
				isCoreLimb = true,
				isOuterGalaxy = true,
			},
			{
				name = "RightLeg",
				size = Vector3.new(0.85, 1.95, 0.9),
				offset = CFrame.new(0.68, -1.9, 0),
				color = outerGalaxy,
				canQuery = true,
				isCoreLimb = true,
				isOuterGalaxy = true,
			},
			{
				name = "StarCubeCore",
				size = Vector3.new(0.95, 0.95, 0.95),
				offset = CFrame.new(0, 0.35, -0.45) * CFrame.Angles(math.rad(45), math.rad(45), 0),
				color = starCoreGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "StarCubeHead",
				size = Vector3.new(0.55, 0.55, 0.55),
				offset = CFrame.new(0, 2.25, -0.35) * CFrame.Angles(0, math.rad(45), math.rad(45)),
				color = starCoreGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "StarCubeLeft",
				size = Vector3.new(0.45, 0.45, 0.45),
				offset = CFrame.new(-1.85, -0.35, -0.15) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
				color = neonViolet,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "StarCubeRight",
				size = Vector3.new(0.45, 0.45, 0.45),
				offset = CFrame.new(1.85, -0.35, -0.15) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
				color = neonViolet,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "StarCubeBack",
				size = Vector3.new(0.75, 0.75, 0.75),
				offset = CFrame.new(0, 0.4, 0.55) * CFrame.Angles(math.rad(35), math.rad(45), 0),
				color = neonViolet,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftEye",
				size = Vector3.new(0.26, 0.22, 0.16),
				offset = CFrame.new(-0.36, 2.15, -1.06),
				color = starCoreGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightEye",
				size = Vector3.new(0.26, 0.22, 0.16),
				offset = CFrame.new(0.36, 2.15, -1.06),
				color = starCoreGlow,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftHorn",
				size = Vector3.new(0.34, 1.15, 0.34),
				offset = CFrame.new(-0.58, 3.05, -0.3) * CFrame.Angles(math.rad(16), 0, math.rad(20)),
				color = neonViolet,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "RightHorn",
				size = Vector3.new(0.34, 1.15, 0.34),
				offset = CFrame.new(0.58, 3.05, -0.3) * CFrame.Angles(math.rad(16), 0, math.rad(-20)),
				color = neonViolet,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
		},
	}
end

local function buildStudTitanPreset(bodyColor: Color3?): PresetDefinition
	local primary = bodyColor or Color3.fromRGB(190, 75, 75)
	local limbShade = darkenColor(primary, 0.68)
	local accent = deriveAccentColor(primary)

	return {
		coreWidth = 2.35,
		coreHeight = 2.25,
		coreDepth = 1.45,
		particleColor = accent,
		lightColor = accent,
		bricks = {
			{
				name = "Torso",
				size = Vector3.new(2.35, 2.25, 1.45),
				offset = CFrame.new(0, 0.2, 0),
				color = primary,
				canQuery = true,
			},
			{
				name = "ChestCore",
				size = Vector3.new(0.9, 0.9, 0.28),
				offset = CFrame.new(0, 0.32, -0.68) * CFrame.Angles(0, 0, math.rad(45)),
				color = accent,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "Belt",
				size = Vector3.new(2.45, 0.36, 1.55),
				offset = CFrame.new(0, -0.78, 0),
				color = limbShade,
				canQuery = false,
			},
			{
				name = "Head",
				size = Vector3.new(1.38, 1.35, 1.38),
				offset = CFrame.new(0, 1.9, -0.32),
				color = primary,
				canQuery = true,
			},
			{
				name = "Brow",
				size = Vector3.new(1.25, 0.24, 0.25),
				offset = CFrame.new(0, 2.2, -0.95),
				color = limbShade,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "Crest",
				size = Vector3.new(0.42, 0.55, 0.85),
				offset = CFrame.new(0, 2.72, -0.32),
				color = accent,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
				isHeadAccent = true,
			},
			{
				name = "LeftEye",
				size = Vector3.new(0.24, 0.2, 0.14),
				offset = CFrame.new(-0.34, 1.98, -0.99),
				color = accent,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "RightEye",
				size = Vector3.new(0.24, 0.2, 0.14),
				offset = CFrame.new(0.34, 1.98, -0.99),
				color = accent,
				material = Enum.Material.Neon,
				useStuds = false,
				canQuery = false,
			},
			{
				name = "LeftShoulder",
				size = Vector3.new(1.0, 0.9, 1.25),
				offset = CFrame.new(-1.62, 0.88, 0),
				color = limbShade,
				canQuery = true,
			},
			{
				name = "RightShoulder",
				size = Vector3.new(1.0, 0.9, 1.25),
				offset = CFrame.new(1.62, 0.88, 0),
				color = limbShade,
				canQuery = true,
			},
			{
				name = "LeftArm",
				size = Vector3.new(0.78, 1.7, 0.85),
				offset = CFrame.new(-1.68, -0.32, -0.05),
				color = limbShade,
				canQuery = true,
			},
			{
				name = "RightArm",
				size = Vector3.new(0.78, 1.7, 0.85),
				offset = CFrame.new(1.68, -0.32, -0.05),
				color = limbShade,
				canQuery = true,
			},
			{
				name = "LeftLeg",
				size = Vector3.new(0.85, 1.55, 0.9),
				offset = CFrame.new(-0.62, -1.62, 0),
				color = limbShade,
				canQuery = true,
			},
			{
				name = "RightLeg",
				size = Vector3.new(0.85, 1.55, 0.9),
				offset = CFrame.new(0.62, -1.62, 0),
				color = limbShade,
				canQuery = true,
			},
			{
				name = "LeftFoot",
				size = Vector3.new(0.98, 0.45, 1.25),
				offset = CFrame.new(-0.62, -2.55, -0.15),
				color = limbShade,
				canQuery = true,
			},
			{
				name = "RightFoot",
				size = Vector3.new(0.98, 0.45, 1.25),
				offset = CFrame.new(0.62, -2.55, -0.15),
				color = limbShade,
				canQuery = true,
			},
		},
	}
end

local function computePresetBaseHeight(bricks: { BrickSpec }): number
	local minY = math.huge
	local maxY = -math.huge
	for _, spec in bricks do
		local halfY = computeOrientedHalfY(spec.offset, spec.size)
		local posY = spec.offset.Position.Y
		minY = math.min(minY, posY - halfY)
		maxY = math.max(maxY, posY + halfY)
	end
	return math.max(1, maxY - minY)
end

local function formatHp(n: number): string
	if n >= 10000 then
		local formatted = string.format("%.1fK", n / 1000)
		local stripped = string.gsub(formatted, "%.0K$", "K")
		return stripped
	end
	return tostring(math.floor(n + 0.5))
end

function StudModelFactory.BuildBossModel(
	zoneNumber: number,
	zoneData: ZoneConfig.ZoneData
): (Model, Humanoid, BasePart, BossRigMetrics)
	local zoneScale = sanitizeScale(zoneData.Scale)
	local rawPreset = (zoneData :: any).ModelPreset
	local presetName = if type(rawPreset) == "string" then rawPreset else "StudTitan"

	local preset: PresetDefinition
	if presetName == "Chicken" then
		preset = buildChickenPreset()
	elseif presetName == "MagmaDemon" then
		preset = buildMagmaDemonPreset()
	elseif presetName == "KingKong" then
		preset = buildKingKongPreset()
	elseif presetName == "IceBigfoot" then
		preset = buildIceBigfootPreset()
	elseif presetName == "Kaiju" then
		preset = buildKaijuPreset(zoneData.BodyColor)
	elseif presetName == "AlienExperiment" then
		preset = buildAlienExperimentPreset(zoneData.BodyColor)
	elseif presetName == "UnseenBeast" then
		preset = buildUnseenBeastPreset()
	else
		presetName = "StudTitan"
		preset = buildStudTitanPreset(zoneData.BodyColor)
	end

	local targetHeight = 4.6 * (zoneScale ^ 1.5)
	if presetName == "UnseenBeast" then
		targetHeight *= 1.12
	end

	local baseHeight = computePresetBaseHeight(preset.bricks)
	local s = targetHeight / baseHeight
	local isInvisible = zoneData.IsInvisible == true

	local model = Instance.new("Model")
	model.Name = string.format("Zone%d_%s", zoneNumber, zoneData.BossName)

	local root: BasePart = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = false
	root.Massless = false
	root.CanCollide = true
	root.CanQuery = false
	root.CanTouch = false
	root.Transparency = 1
	root.CastShadow = false
	root.CFrame = CFrame.new()
	applyStudSurfaces(root, false)
	root.Parent = model

	local minY = math.huge
	local headPart: BasePart? = nil
	local torsoPart: BasePart? = nil
	local boundsList: { BoundEntry } = {}

	local function addBrick(spec: BrickSpec)
		local part = Instance.new("Part")
		part.Name = spec.name
		local mat = spec.material or Enum.Material.Plastic
		part.Material = mat
		part.Color = spec.color
		part.Size = spec.size * s
		local scaledOffset = CFrame.new(spec.offset.Position * s) * spec.offset.Rotation
		part.CFrame = scaledOffset
		part.Anchored = false
		part.Massless = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = if spec.canQuery ~= nil then spec.canQuery else false
		part.CastShadow = if isInvisible then false else (part.CanQuery == true)

		local useStuds = if spec.useStuds ~= nil then spec.useStuds else (mat == Enum.Material.Plastic)
		applyStudSurfaces(part, useStuds)

		if isInvisible then
			part.Transparency = 1
			local revealAlpha = if spec.isOuterGalaxy then 0.35 else 0
			part:SetAttribute("RevealTransparency", revealAlpha)

			local isCore = spec.isCoreLimb == true or CORE_LIMB_NAMES[spec.name] == true
			if isCore then
				local box = Instance.new("SelectionBox")
				box.Name = "NeonWireframe"
				box.Adornee = part
				box.Color3 = Color3.fromRGB(190, 95, 255)
				box.LineThickness = 0.055
				box.SurfaceTransparency = 1
				box.Visible = false
				box:SetAttribute("RevealVisual", true)
				box.Parent = part
			end
		end

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part

		part.Parent = model

		local halfY = computeOrientedHalfY(scaledOffset, part.Size)
		local posY = scaledOffset.Position.Y
		minY = math.min(minY, posY - halfY)
		table.insert(boundsList, {
			posY = posY,
			halfY = halfY,
			isHeadAccent = spec.isHeadAccent == true,
		})

		if spec.name == "Head" then
			headPart = part
		elseif spec.name == "Torso" then
			torsoPart = part
		end
	end

	for _, spec in preset.bricks do
		addBrick(spec)
	end

	local rootHeight = math.min(preset.coreHeight * s, math.max(0.5, (-minY - 0.5) * 2))
	root.Size = Vector3.new(preset.coreWidth * s, rootHeight, preset.coreDepth * s)

	local hipHeight = math.max(0.5, -minY - 0.5 * rootHeight)
	local rootToFeet = (0.5 * rootHeight) + hipHeight
	local bodyHalfExtent = math.max(root.Size.X, root.Size.Z) * 0.5

	local headTopOffset = 1.0 * s
	local resolvedHead = headPart
	if resolvedHead then
		local headCenterY = resolvedHead.Position.Y
		local headHalfY = resolvedHead.Size.Y * 0.5
		local headMaxY = headCenterY + headHalfY
		for _, entry in boundsList do
			if entry.isHeadAccent or entry.posY >= headCenterY - headHalfY then
				headMaxY = math.max(headMaxY, entry.posY + entry.halfY)
			end
		end
		headTopOffset = math.max(headHalfY, headMaxY - headCenterY)
	end

	local fxHost: BasePart = torsoPart or root
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "BossAura"
	emitter.Color = ColorSequence.new(preset.particleColor)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35 * s),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.5, 1.1)
	emitter.Rate = if isInvisible then 10 else 8
	emitter.Speed = NumberRange.new(1.2 * s, 2.8 * s)
	emitter.SpreadAngle = Vector2.new(35, 35)
	if isInvisible then
		emitter.Enabled = false
		emitter:SetAttribute("RevealVisual", true)
	end
	emitter.Parent = fxHost

	if preset.lightColor then
		local light = Instance.new("PointLight")
		light.Name = "BossLight"
		light.Color = preset.lightColor
		light.Brightness = 1.6
		light.Range = 20
		light.Shadows = false
		if isInvisible then
			light.Enabled = false
			light:SetAttribute("RevealVisual", true)
		end
		light.Parent = fxHost
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.MaxHealth = zoneData.BossHP
	humanoid.Health = zoneData.BossHP
	humanoid.WalkSpeed = zoneData.BossSpeed
	humanoid.HipHeight = hipHeight

	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)

	humanoid.Parent = model

	model.PrimaryPart = root
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local metrics: BossRigMetrics = {
		hipHeight = hipHeight,
		rootToFeet = rootToFeet,
		headTopOffset = headTopOffset,
		bodyHalfExtent = bodyHalfExtent,
	}

	return model, humanoid, root, metrics
end

function StudModelFactory.AttachBossHealthBar(
	bossModel: Model,
	zoneNumber: number,
	bossName: string,
	humanoid: Humanoid,
	headTopOffset: number?
): BillboardGui?
	if humanoid.Health <= 0 then
		return nil
	end

	local head = bossModel:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return nil
	end

	local existing = head:FindFirstChild("BossHealthBar")
	if existing and existing:IsA("BillboardGui") then
		return existing
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BossHealthBar"
	billboard.Adornee = head
	billboard.Size = UDim2.fromOffset(210, 46)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 95
	billboard.StudsOffsetWorldSpace = Vector3.new(0, (headTopOffset or 1.4) + 0.9, 0)

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	container.BackgroundTransparency = 0.18
	container.BorderSizePixel = 0
	container.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = container

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 208, 38)
	stroke.Thickness = 1.5
	stroke.Parent = container

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.fromScale(0.94, 0.44)
	title.Position = UDim2.fromScale(0.03, 0.04)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Color3.fromRGB(255, 244, 214)
	title.TextScaled = true
	title.Text = string.format("LV.%d %s", zoneNumber, bossName)
	title.Parent = container

	local barBack = Instance.new("Frame")
	barBack.Name = "BarBack"
	barBack.Size = UDim2.fromScale(0.92, 0.36)
	barBack.Position = UDim2.fromScale(0.04, 0.54)
	barBack.BackgroundColor3 = Color3.fromRGB(45, 22, 30)
	barBack.BorderSizePixel = 0
	barBack.ClipsDescendants = true
	barBack.Parent = container

	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0, 5)
	barCorner.Parent = barBack

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(245, 72, 72)
	fill.BorderSizePixel = 0
	fill.Parent = barBack

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 5)
	fillCorner.Parent = fill

	local hpText = Instance.new("TextLabel")
	hpText.Name = "HPText"
	hpText.Size = UDim2.fromScale(1, 1)
	hpText.BackgroundTransparency = 1
	hpText.Font = Enum.Font.GothamBold
	hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpText.TextScaled = true
	hpText.ZIndex = 2
	hpText.Parent = barBack

	local function refreshHealth(currentHp: number)
		local safeMax = math.max(1, humanoid.MaxHealth)
		local ratio = math.clamp(currentHp / safeMax, 0, 1)
		fill.Size = UDim2.fromScale(ratio, 1)
		hpText.Text = string.format("%s / %s", formatHp(math.max(0, currentHp)), formatHp(safeMax))
	end

	refreshHealth(humanoid.Health)

	local healthConn = humanoid.HealthChanged:Connect(refreshHealth)
	billboard.Destroying:Connect(function()
		healthConn:Disconnect()
	end)

	billboard.Parent = head
	return billboard
end

local function resolvePetVisualSpec(petName: string, visualSpec: PetVisualSpec?): PetVisualSpec
	if visualSpec then
		return visualSpec
	end
	if petName == "Frost Cub" then
		return {
			primaryColor = Color3.fromRGB(130, 205, 245),
			secondaryColor = Color3.fromRGB(220, 242, 255),
			accentColor = Color3.fromRGB(95, 245, 255),
			archetype = "Beast",
			rarity = "Common",
		}
	elseif petName == "Shadow Stalker" then
		return {
			primaryColor = Color3.fromRGB(58, 52, 85),
			secondaryColor = Color3.fromRGB(40, 34, 62),
			accentColor = Color3.fromRGB(185, 95, 255),
			archetype = "Horned",
			rarity = "Common",
		}
	end
	return {
		primaryColor = Color3.fromRGB(215, 165, 95),
		secondaryColor = Color3.fromRGB(242, 215, 165),
		accentColor = Color3.fromRGB(255, 215, 85),
		archetype = "Beast",
		rarity = "Common",
	}
end

function StudModelFactory.BuildPetModel(
	petName: string,
	visualSpec: PetVisualSpec?
): (Model, { PetPartOffset }, ParticleEmitter?)
	local spec = resolvePetVisualSpec(petName, visualSpec)
	local rarity = spec.rarity

	local model = Instance.new("Model")
	model.Name = petName

	local offsets: { PetPartOffset } = {}

	local root: BasePart = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.CFrame = CFrame.new()
	applyStudSurfaces(root, false)
	root.Parent = model
	model.PrimaryPart = root
	table.insert(offsets, { part = root, offset = CFrame.new() })

	local function addPetPart(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		useStuds: boolean,
		shape: Enum.PartType?,
		transparency: number?,
		isWedge: boolean?
	): BasePart
		local part: BasePart
		if isWedge then
			local wedge = Instance.new("WedgePart")
			part = wedge
		else
			local block = Instance.new("Part")
			if shape then
				block.Shape = shape
			end
			part = block
		end

		part.Name = name
		part.Size = size
		part.CFrame = offset
		part.Color = color
		part.Material = material
		part.Transparency = transparency or 0
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		applyStudSurfaces(part, useStuds)
		part.Parent = model

		table.insert(offsets, { part = part, offset = offset })
		return part
	end

	local haloOffset = CFrame.new(0, -1.05, 0) * CFrame.Angles(0, 0, math.pi * 0.5)
	local haloTransparency = if rarity == "Mythic" then 0.18 elseif rarity == "Epic" then 0.26 else 0.38
	addPetPart(
		"HaloRing",
		Vector3.new(0.08, 2.9, 2.9),
		haloOffset,
		spec.accentColor,
		Enum.Material.Neon,
		false,
		Enum.PartType.Cylinder,
		haloTransparency,
		false
	)
	addPetPart(
		"HaloInner",
		Vector3.new(0.09, 2.35, 2.35),
		haloOffset,
		Color3.fromRGB(22, 24, 34),
		Enum.Material.SmoothPlastic,
		false,
		Enum.PartType.Cylinder,
		0.35,
		false
	)

	addPetPart(
		"Body",
		Vector3.new(1.35, 1.15, 1.55),
		CFrame.new(0, -0.05, 0.12),
		spec.primaryColor,
		Enum.Material.Plastic,
		true,
		nil,
		0,
		false
	)
	addPetPart(
		"Head",
		Vector3.new(1.18, 1.05, 1.15),
		CFrame.new(0, 0.35, -0.68),
		spec.secondaryColor,
		Enum.Material.Plastic,
		true,
		nil,
		0,
		false
	)
	addPetPart(
		"LeftEye",
		Vector3.new(0.18, 0.2, 0.12),
		CFrame.new(-0.28, 0.42, -1.25),
		spec.accentColor,
		Enum.Material.Neon,
		false,
		nil,
		0,
		false
	)
	addPetPart(
		"RightEye",
		Vector3.new(0.18, 0.2, 0.12),
		CFrame.new(0.28, 0.42, -1.25),
		spec.accentColor,
		Enum.Material.Neon,
		false,
		nil,
		0,
		false
	)

	if spec.archetype == "Winged" then
		addPetPart(
			"LeftWing",
			Vector3.new(0.22, 0.95, 1.15),
			CFrame.new(-0.88, 0.32, 0.28) * CFrame.Angles(math.rad(-15), math.rad(18), math.rad(28)),
			spec.accentColor,
			Enum.Material.Plastic,
			true,
			nil,
			0,
			true
		)
		addPetPart(
			"RightWing",
			Vector3.new(0.22, 0.95, 1.15),
			CFrame.new(0.88, 0.32, 0.28) * CFrame.Angles(math.rad(-15), math.rad(-18), math.rad(-28)),
			spec.accentColor,
			Enum.Material.Plastic,
			true,
			nil,
			0,
			true
		)
	elseif spec.archetype == "Horned" then
		addPetPart(
			"LeftHorn",
			Vector3.new(0.24, 0.65, 0.3),
			CFrame.new(-0.38, 1.05, -0.62) * CFrame.Angles(math.rad(15), 0, math.rad(16)),
			spec.accentColor,
			Enum.Material.Neon,
			false,
			nil,
			0,
			true
		)
		addPetPart(
			"RightHorn",
			Vector3.new(0.24, 0.65, 0.3),
			CFrame.new(0.38, 1.05, -0.62) * CFrame.Angles(math.rad(15), 0, math.rad(-16)),
			spec.accentColor,
			Enum.Material.Neon,
			false,
			nil,
			0,
			true
		)
		addPetPart(
			"FrontCrest",
			Vector3.new(0.32, 0.36, 0.48),
			CFrame.new(0, 0.96, -0.82),
			spec.primaryColor,
			Enum.Material.Plastic,
			true,
			nil,
			0,
			false
		)
	elseif spec.archetype == "Mystic" then
		addPetPart(
			"LeftOrb",
			Vector3.new(0.42, 0.42, 0.42),
			CFrame.new(-1.05, 0.25, -0.05) * CFrame.Angles(math.rad(45), math.rad(45), 0),
			spec.accentColor,
			Enum.Material.Neon,
			false,
			nil,
			0,
			false
		)
		addPetPart(
			"RightOrb",
			Vector3.new(0.42, 0.42, 0.42),
			CFrame.new(1.05, 0.25, -0.05) * CFrame.Angles(math.rad(45), math.rad(45), 0),
			spec.accentColor,
			Enum.Material.Neon,
			false,
			nil,
			0,
			false
		)
	else
		addPetPart(
			"LeftEar",
			Vector3.new(0.32, 0.48, 0.28),
			CFrame.new(-0.42, 1.02, -0.65) * CFrame.Angles(0, 0, math.rad(14)),
			spec.primaryColor,
			Enum.Material.Plastic,
			true,
			nil,
			0,
			false
		)
		addPetPart(
			"RightEar",
			Vector3.new(0.32, 0.48, 0.28),
			CFrame.new(0.42, 1.02, -0.65) * CFrame.Angles(0, 0, math.rad(-14)),
			spec.primaryColor,
			Enum.Material.Plastic,
			true,
			nil,
			0,
			false
		)
		addPetPart(
			"Tail",
			Vector3.new(0.36, 0.38, 0.68),
			CFrame.new(0, 0.12, 1.05) * CFrame.Angles(math.rad(-25), 0, 0),
			spec.secondaryColor,
			Enum.Material.Plastic,
			true,
			nil,
			0,
			false
		)
	end

	if rarity == "Epic" then
		addPetPart(
			"EpicCrest",
			Vector3.new(0.3, 0.4, 0.55),
			CFrame.new(0, 1.05, -0.45),
			spec.accentColor,
			Enum.Material.Neon,
			false,
			nil,
			0,
			false
		)
	elseif rarity == "Mythic" then
		addPetPart(
			"MythicCrownLeft",
			Vector3.new(0.24, 0.42, 0.24),
			CFrame.new(-0.28, 1.18, -0.58) * CFrame.Angles(0, 0, math.rad(12)),
			spec.accentColor,
			Enum.Material.Neon,
			false,
			nil,
			0,
			false
		)
		addPetPart(
			"MythicCrownRight",
			Vector3.new(0.24, 0.42, 0.24),
			CFrame.new(0.28, 1.18, -0.58) * CFrame.Angles(0, 0, math.rad(-12)),
			spec.accentColor,
			Enum.Material.Neon,
			false,
			nil,
			0,
			false
		)
	end

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "PetSparkle"
	emitter.Color = ColorSequence.new(spec.accentColor)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.45, 0.9)
	emitter.Rate = if rarity == "Mythic" then 8 elseif rarity == "Epic" then 6 else 4
	emitter.Speed = NumberRange.new(0.6, 1.5)
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.Parent = root

	return model, offsets, emitter
end

local function makeFactoryPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	useStuds: boolean,
	shape: Enum.PartType?,
	transparency: number?
): BasePart
	local part = Instance.new("Part")
	part.Name = name
	if shape then
		part.Shape = shape
	end
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Transparency = transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	applyStudSurfaces(part, useStuds)
	part.Parent = parent
	return part
end

function StudModelFactory.BuildEggModel(eggId: string, rarity: string, isCarried: boolean): Model
	local targetScale = if isCarried then 0.85 else 1.15
	local assetClone = AssetRegistry.CloneEggAsset(eggId, targetScale)
	if assetClone then
		for _, desc in assetClone:GetDescendants() do
			if desc:IsA("BasePart") then
				desc.Anchored = not isCarried
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
				desc.Massless = true
			end
		end
		return assetClone
	end

	local rarityColor = EggConfig.GetRarityColor(rarity)
	local shellColor = Color3.fromRGB(244, 240, 228)
	local model = Instance.new("Model")
	model.Name = string.format("Egg_%s", eggId)

	local root = makeFactoryPart(
		model,
		"Root",
		Vector3.new(2.2, 2.8, 2.2) * targetScale,
		CFrame.new(),
		shellColor,
		Enum.Material.Plastic,
		true,
		Enum.PartType.Ball,
		0
	)
	model.PrimaryPart = root

	makeFactoryPart(
		model,
		"TopCap",
		Vector3.new(1.55, 1.55, 1.55) * targetScale,
		CFrame.new(0, 0.82 * targetScale, 0),
		shellColor,
		Enum.Material.Plastic,
		true,
		Enum.PartType.Ball,
		0
	)
	makeFactoryPart(
		model,
		"RarityBand",
		Vector3.new(2.3, 0.42, 2.3) * targetScale,
		CFrame.new(0, -0.1 * targetScale, 0),
		rarityColor,
		Enum.Material.Neon,
		false,
		Enum.PartType.Cylinder,
		0.1
	).Orientation =
		Vector3.new(0, 0, 90)

	makeFactoryPart(
		model,
		"SpotFront",
		Vector3.new(0.55, 0.55, 0.25) * targetScale,
		CFrame.new(0.35 * targetScale, 0.45 * targetScale, -0.95 * targetScale),
		rarityColor,
		Enum.Material.Neon,
		false,
		Enum.PartType.Ball,
		0
	)

	if isCarried then
		for _, desc in model:GetDescendants() do
			if desc:IsA("BasePart") and desc ~= root then
				desc.Anchored = false
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = desc
				weld.Parent = desc
			end
		end
		root.Anchored = false
	end

	return model
end

function StudModelFactory.BuildBaseAnimalModel(animalData: EggConfig.AnimalData): Model
	local rarityColor = EggConfig.GetRarityColor(animalData.Rarity)
	local assetClone = AssetRegistry.CloneAnimalAsset(animalData.Id, 1.0)
	local model: Model
	local anchorPart: BasePart

	if assetClone and assetClone.PrimaryPart then
		model = assetClone
		anchorPart = assetClone.PrimaryPart
		for _, desc in model:GetDescendants() do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
				desc.CastShadow = false
			elseif desc:IsA("Humanoid") or desc:IsA("PointLight") then
				desc:Destroy()
			end
		end
	else
		local visualSpec: PetVisualSpec = {
			primaryColor = animalData.PrimaryColor,
			secondaryColor = darkenColor(animalData.PrimaryColor, 0.82),
			accentColor = animalData.GlowColor,
			archetype = animalData.Archetype,
			rarity = animalData.Rarity,
		}
		local petModel = StudModelFactory.BuildPetModel(animalData.Name, visualSpec)
		model = petModel
		anchorPart = petModel.PrimaryPart :: BasePart
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "AnimalInfo"
	billboard.Adornee = anchorPart
	billboard.Size = UDim2.fromOffset(175, 58)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 2.3, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 80

	local label = Instance.new("TextLabel")
	label.Name = "Details"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = rarityColor
	label.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	label.TextStrokeTransparency = 0
	label.Text = string.format("[%s]\n%s\n+$%d/s", animalData.Rarity, animalData.Name, animalData.IncomePerSec)
	label.Parent = billboard

	billboard.Parent = anchorPart
	return model
end

function StudModelFactory.BuildGuardMobModel(zone: number, zoneData: ZoneConfig.ZoneData): Model
	local model = Instance.new("Model")
	model.Name = string.format("Zone%d_Guard_%s", zone, zoneData.GuardMobName)

	local bodyColor = zoneData.GuardMobColor
	local darkColor = darkenColor(bodyColor, 0.62)
	local eyeColor = Color3.fromRGB(255, 55, 55)

	local root = makeFactoryPart(
		model,
		"Root",
		Vector3.new(2.1, 2.6, 1.5),
		CFrame.new(),
		bodyColor,
		Enum.Material.Plastic,
		true,
		nil,
		0
	)
	model.PrimaryPart = root

	makeFactoryPart(
		model,
		"Head",
		Vector3.new(1.35, 1.2, 1.35),
		CFrame.new(0, 1.9, -0.2),
		darkColor,
		Enum.Material.Plastic,
		true,
		nil,
		0
	)
	makeFactoryPart(
		model,
		"LeftEye",
		Vector3.new(0.24, 0.2, 0.14),
		CFrame.new(-0.32, 1.98, -0.88),
		eyeColor,
		Enum.Material.Neon,
		false,
		nil,
		0
	)
	makeFactoryPart(
		model,
		"RightEye",
		Vector3.new(0.24, 0.2, 0.14),
		CFrame.new(0.32, 1.98, -0.88),
		eyeColor,
		Enum.Material.Neon,
		false,
		nil,
		0
	)
	makeFactoryPart(
		model,
		"LeftHorn",
		Vector3.new(0.25, 0.72, 0.25),
		CFrame.new(-0.48, 2.75, -0.2) * CFrame.Angles(0, 0, math.rad(18)),
		eyeColor,
		Enum.Material.Neon,
		false,
		nil,
		0
	)
	makeFactoryPart(
		model,
		"RightHorn",
		Vector3.new(0.25, 0.72, 0.25),
		CFrame.new(0.48, 2.75, -0.2) * CFrame.Angles(0, 0, math.rad(-18)),
		eyeColor,
		Enum.Material.Neon,
		false,
		nil,
		0
	)

	return model
end

function StudModelFactory.BuildPlayerTacticalGear(character: Model)
	if character:FindFirstChild("TacticalGearFolder") then
		return
	end

	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local rightLeg = character:FindFirstChild("RightUpperLeg") or character:FindFirstChild("Right Leg")
	if not torso or not torso:IsA("BasePart") then
		return
	end

	local gearFolder = Instance.new("Folder")
	gearFolder.Name = "TacticalGearFolder"
	gearFolder.Parent = character

	local function attachPiece(parentPart: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3)
		local piece = Instance.new("Part")
		piece.Name = name
		piece.Size = size
		piece.Color = color
		piece.Material = Enum.Material.Plastic
		piece.Anchored = false
		piece.Massless = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CanTouch = false
		piece.CastShadow = false
		applyStudSurfaces(piece, true)
		piece.CFrame = parentPart.CFrame * offset

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = parentPart
		weld.Part1 = piece
		weld.Parent = piece

		piece.Parent = gearFolder
	end

	attachPiece(
		torso,
		"TacticalVest",
		Vector3.new(2.08, 1.15, 1.14),
		CFrame.new(0, 0.05, 0),
		Color3.fromRGB(46, 52, 64)
	)
	attachPiece(
		torso,
		"VestChestPlate",
		Vector3.new(1.35, 0.72, 0.16),
		CFrame.new(0, 0.12, -0.58),
		Color3.fromRGB(72, 82, 98)
	)

	if rightLeg and rightLeg:IsA("BasePart") then
		attachPiece(
			rightLeg,
			"ThighHolster",
			Vector3.new(0.32, 0.65, 0.48),
			CFrame.new(0.48, 0.1, 0),
			Color3.fromRGB(38, 42, 52)
		)
	end
end

return StudModelFactory
