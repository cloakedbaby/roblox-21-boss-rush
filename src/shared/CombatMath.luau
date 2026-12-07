--!strict

local CombatMath = {}

function CombatMath.getPowerMultiplier(power: number): number
	return 1 + (math.max(0, power) ^ 0.45) * 0.12
end

function CombatMath.calculateGunDamage(
	baseDamage: number,
	power: number,
	isHeadshot: boolean,
	headshotMult: number?,
	petDamageMult: number?
): number
	local safeBase = math.max(1, baseDamage)
	local powerMult = CombatMath.getPowerMultiplier(power)
	local petMult = math.clamp(petDamageMult or 1.0, 1.0, 15.0)
	local headMult = if isHeadshot then (headshotMult or 1.5) else 1.0
	return math.max(1, math.floor(safeBase * powerMult * petMult * headMult + 0.5))
end

return CombatMath
