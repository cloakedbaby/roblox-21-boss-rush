--!strict

export type PetReward = {
	PetName: string,
	Rarity: string,
	Weight: number,
	DamageMultiplier: number,
	SpeedMultiplier: number,
}

export type EggData = {
	DisplayName: string,
	CostCoins: number,
	Pool: { PetReward },
}

local EggConfig: { [string]: EggData } = {
	StarterEgg = {
		DisplayName = "Backyard Egg",
		CostCoins = 100,
		Pool = {
			{
				PetName = "Backyard Pup",
				Rarity = "Common",
				Weight = 60,
				DamageMultiplier = 1.15,
				SpeedMultiplier = 1.05,
			},
			{
				PetName = "Forest Fox",
				Rarity = "Rare",
				Weight = 30,
				DamageMultiplier = 1.35,
				SpeedMultiplier = 1.10,
			},
			{
				PetName = "Wild Wolf",
				Rarity = "Epic",
				Weight = 9,
				DamageMultiplier = 1.75,
				SpeedMultiplier = 1.15,
			},
			{
				PetName = "Alpha Bear",
				Rarity = "Mythic",
				Weight = 1,
				DamageMultiplier = 2.50,
				SpeedMultiplier = 1.25,
			},
		},
	},
	LavaEgg = {
		DisplayName = "Lava Egg",
		CostCoins = 800,
		Pool = {
			{
				PetName = "Ember Imp",
				Rarity = "Common",
				Weight = 60,
				DamageMultiplier = 2.00,
				SpeedMultiplier = 1.10,
			},
			{
				PetName = "Magma Hound",
				Rarity = "Rare",
				Weight = 30,
				DamageMultiplier = 2.60,
				SpeedMultiplier = 1.15,
			},
			{
				PetName = "Sky Seraph",
				Rarity = "Epic",
				Weight = 9,
				DamageMultiplier = 3.40,
				SpeedMultiplier = 1.22,
			},
			{
				PetName = "Ancient Kong",
				Rarity = "Mythic",
				Weight = 1,
				DamageMultiplier = 4.75,
				SpeedMultiplier = 1.30,
			},
		},
	},
	FrostEgg = {
		DisplayName = "Frost Egg",
		CostCoins = 3500,
		Pool = {
			{
				PetName = "Abyssal Squid",
				Rarity = "Common",
				Weight = 60,
				DamageMultiplier = 3.50,
				SpeedMultiplier = 1.15,
			},
			{
				PetName = "Yeti Cub",
				Rarity = "Rare",
				Weight = 30,
				DamageMultiplier = 4.50,
				SpeedMultiplier = 1.20,
			},
			{
				PetName = "Crystal Golem",
				Rarity = "Epic",
				Weight = 9,
				DamageMultiplier = 6.00,
				SpeedMultiplier = 1.28,
			},
			{
				PetName = "Frost Monarch",
				Rarity = "Mythic",
				Weight = 1,
				DamageMultiplier = 8.50,
				SpeedMultiplier = 1.35,
			},
		},
	},
	CosmicEgg = {
		DisplayName = "Cosmic Egg",
		CostCoins = 14000,
		Pool = {
			{
				PetName = "Cyber Drone",
				Rarity = "Common",
				Weight = 60,
				DamageMultiplier = 6.50,
				SpeedMultiplier = 1.22,
			},
			{
				PetName = "Void Wyvern",
				Rarity = "Rare",
				Weight = 30,
				DamageMultiplier = 8.50,
				SpeedMultiplier = 1.28,
			},
			{
				PetName = "Chrono Phoenix",
				Rarity = "Epic",
				Weight = 9,
				DamageMultiplier = 11.50,
				SpeedMultiplier = 1.35,
			},
			{
				PetName = "Unseen Oracle",
				Rarity = "Mythic",
				Weight = 1,
				DamageMultiplier = 16.00,
				SpeedMultiplier = 1.45,
			},
		},
	},
}

return EggConfig
