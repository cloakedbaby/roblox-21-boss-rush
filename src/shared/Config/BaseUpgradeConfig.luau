--!strict

export type BaseUpgradeTier = {
	Level: number,
	Title: string,
	CostCoins: number,
	PowerMultiplier: number,
	CoinMultiplier: number,
	MaxHealthBonus: number,
}

local BaseUpgradeConfig: { [number]: BaseUpgradeTier } = {
	[1] = {
		Level = 1,
		Title = "Campfire Starter Base",
		CostCoins = 0,
		PowerMultiplier = 1.0,
		CoinMultiplier = 1.0,
		MaxHealthBonus = 0,
	},
	[2] = {
		Level = 2,
		Title = "Reinforced Timber Base",
		CostCoins = 250,
		PowerMultiplier = 1.35,
		CoinMultiplier = 1.25,
		MaxHealthBonus = 25,
	},
	[3] = {
		Level = 3,
		Title = "Iron Bastion Base",
		CostCoins = 1200,
		PowerMultiplier = 1.85,
		CoinMultiplier = 1.60,
		MaxHealthBonus = 60,
	},
	[4] = {
		Level = 4,
		Title = "Frost Citadel Base",
		CostCoins = 4500,
		PowerMultiplier = 2.60,
		CoinMultiplier = 2.15,
		MaxHealthBonus = 110,
	},
	[5] = {
		Level = 5,
		Title = "Mythic Astral Fortress",
		CostCoins = 15000,
		PowerMultiplier = 4.00,
		CoinMultiplier = 3.00,
		MaxHealthBonus = 200,
	},
}

return BaseUpgradeConfig
