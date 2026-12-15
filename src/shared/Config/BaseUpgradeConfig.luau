--!strict

export type BaseLevelData = {
	Level: number,
	Name: string,
	CostCoins: number,
	MaxAnimals: number,
	DisplaySlots: number,
	MaxHealthBonus: number,
	CoinMultiplier: number,
	FenceColor: Color3,
}

local MAX_LEVEL = 3

local levels: { [number]: BaseLevelData } = {
	[1] = {
		Level = 1,
		Name = "Wooden Starter Base",
		CostCoins = 0,
		MaxAnimals = 5,
		DisplaySlots = 5,
		MaxHealthBonus = 0,
		CoinMultiplier = 1.0,
		FenceColor = Color3.fromRGB(175, 118, 62),
	},
	[2] = {
		Level = 2,
		Name = "Reinforced Meadow Base",
		CostCoins = 2500,
		MaxAnimals = 15,
		DisplaySlots = 15,
		MaxHealthBonus = 40,
		CoinMultiplier = 1.25,
		FenceColor = Color3.fromRGB(230, 185, 70),
	},
	[3] = {
		Level = 3,
		Name = "Mythic Infinite Sanctuary",
		CostCoins = 25000,
		MaxAnimals = math.huge,
		DisplaySlots = 30,
		MaxHealthBonus = 100,
		CoinMultiplier = 1.6,
		FenceColor = Color3.fromRGB(95, 225, 255),
	},
}

local BaseUpgradeConfig = {
	MaxLevel = MAX_LEVEL,
	Levels = levels,
}

function BaseUpgradeConfig.GetLevel(level: number): BaseLevelData
	local clamped = math.clamp(math.floor(level), 1, MAX_LEVEL)
	return levels[clamped]
end

return BaseUpgradeConfig
