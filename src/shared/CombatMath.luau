--!strict

local CombatMath = {}

function CombatMath.calculateGunDamage(
	baseDamage: number,
	animalDamageMult: number,
	isHeadshot: boolean,
	headshotMult: number
): number
	local safeBase = math.max(1, baseDamage)
	local clampedAnimalMult = math.clamp(animalDamageMult, 1.0, 30.0)
	local headMult = if isHeadshot then math.max(1.0, headshotMult) else 1.0
	return math.max(1, math.floor(safeBase * clampedAnimalMult * headMult + 0.5))
end

function CombatMath.getWalkSpeedFromStat(speedStat: number): number
	return 16 + math.min(54, math.floor((math.max(0, speedStat) ^ 0.52) * 1.8))
end

function CombatMath.getSprintSpeedFromStat(speedStat: number): number
	return math.floor(CombatMath.getWalkSpeedFromStat(speedStat) * 1.45)
end

function CombatMath.getSlideStartSpeedFromStat(speedStat: number): number
	return math.max(46, math.floor(CombatMath.getSprintSpeedFromStat(speedStat) * 1.35))
end

function CombatMath.getDashSpeedFromStat(speedStat: number): number
	return math.max(68, math.floor(CombatMath.getSprintSpeedFromStat(speedStat) * 1.65))
end

return CombatMath
