--!strict

export type TreadmillLevelData = {
	Level: number,
	DisplayName: string,
	UpgradeCostCoins: number,
	SpeedPerTick: number,
	CoinsPerTick: number,
	BeltColor: Color3,
}

local MAX_LEVEL = 25

local BELT_COLORS: { Color3 } = {
	Color3.fromRGB(58, 64, 78),
	Color3.fromRGB(70, 95, 130),
	Color3.fromRGB(65, 145, 195),
	Color3.fromRGB(55, 195, 145),
	Color3.fromRGB(235, 175, 55),
	Color3.fromRGB(225, 85, 75),
	Color3.fromRGB(175, 85, 245),
	Color3.fromRGB(115, 240, 255),
}

local TIER_NAMES: { string } = {
	"Starter Belt",
	"Brisk Runner",
	"Turbo Track",
	"Hyper Stride",
	"Sonic Tread",
	"Plasma Mill",
	"Quantum Track",
	"Mythic Warp",
}

local levels: { [number]: TreadmillLevelData } = {}
levels[1] = {
	Level = 1,
	DisplayName = "Starter Belt Lv.1",
	UpgradeCostCoins = 0,
	SpeedPerTick = 2,
	CoinsPerTick = 3,
	BeltColor = BELT_COLORS[1],
}
levels[2] = {
	Level = 2,
	DisplayName = "Brisk Runner Lv.2",
	UpgradeCostCoins = 75,
	SpeedPerTick = 5,
	CoinsPerTick = 8,
	BeltColor = BELT_COLORS[2],
}

for lv = 3, MAX_LEVEL do
	local paletteIndex = math.clamp(math.ceil(lv / 3), 1, #BELT_COLORS)
	local cost = math.floor(75 * (1.88 ^ (lv - 2)) + 0.5)
	local speedGain = math.floor(5 * (1.32 ^ (lv - 2)) + 0.5)
	local coinGain = math.floor(8 * (1.42 ^ (lv - 2)) + 0.5)
	levels[lv] = {
		Level = lv,
		DisplayName = string.format("%s Lv.%d", TIER_NAMES[paletteIndex], lv),
		UpgradeCostCoins = cost,
		SpeedPerTick = speedGain,
		CoinsPerTick = coinGain,
		BeltColor = BELT_COLORS[paletteIndex],
	}
end

local TreadmillConfig = {
	TagName = "Treadmill",
	TickInterval = 1.0,
	MaxLevel = MAX_LEVEL,
	Levels = levels,
}

function TreadmillConfig.GetLevelData(level: number): TreadmillLevelData
	local clamped = math.clamp(math.floor(level), 1, MAX_LEVEL)
	return levels[clamped]
end

return TreadmillConfig
