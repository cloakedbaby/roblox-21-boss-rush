--!strict

export type AnimalData = {
	Id: string,
	Name: string,
	EggId: string,
	EggDisplayName: string,
	Rarity: string,
	Archetype: string,
	IncomePerSec: number,
	DamageMultiplier: number,
	PrimaryColor: Color3,
	GlowColor: Color3,
}

export type RouletteStripEntry = {
	eggId: string,
	rarity: string,
	eggName: string,
}

local RARITIES: { string } = {
	"Common",
	"Uncommon",
	"Rare",
	"Epic",
	"Mythic",
	"Secret",
	"Divine",
}

local RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(185, 195, 210),
	Uncommon = Color3.fromRGB(95, 225, 125),
	Rare = Color3.fromRGB(85, 175, 255),
	Epic = Color3.fromRGB(185, 95, 255),
	Mythic = Color3.fromRGB(255, 185, 55),
	Secret = Color3.fromRGB(255, 65, 115),
	Divine = Color3.fromRGB(95, 245, 255),
}

local animalsList: { AnimalData } = {
	{
		Id = "BackyardPup",
		Name = "Backyard Pup",
		EggId = "BackyardEgg",
		EggDisplayName = "Backyard Egg",
		Rarity = "Common",
		Archetype = "Beast",
		IncomePerSec = 12,
		DamageMultiplier = 1.20,
		PrimaryColor = Color3.fromRGB(212, 172, 122),
		GlowColor = Color3.fromRGB(245, 210, 130),
	},
	{
		Id = "ForestFox",
		Name = "Forest Fox",
		EggId = "WildlifeEgg",
		EggDisplayName = "Wildlife Egg",
		Rarity = "Uncommon",
		Archetype = "Beast",
		IncomePerSec = 28,
		DamageMultiplier = 1.45,
		PrimaryColor = Color3.fromRGB(235, 118, 44),
		GlowColor = Color3.fromRGB(115, 235, 135),
	},
	{
		Id = "MagmaImp",
		Name = "Magma Imp",
		EggId = "LavaEgg",
		EggDisplayName = "Lava Egg",
		Rarity = "Uncommon",
		Archetype = "Horned",
		IncomePerSec = 65,
		DamageMultiplier = 1.85,
		PrimaryColor = Color3.fromRGB(220, 72, 42),
		GlowColor = Color3.fromRGB(255, 145, 50),
	},
	{
		Id = "FrostYetiCub",
		Name = "Frost Yeti Cub",
		EggId = "FrostEgg",
		EggDisplayName = "Frost Egg",
		Rarity = "Rare",
		Archetype = "Beast",
		IncomePerSec = 140,
		DamageMultiplier = 2.40,
		PrimaryColor = Color3.fromRGB(210, 235, 252),
		GlowColor = Color3.fromRGB(95, 205, 255),
	},
	{
		Id = "AbyssalKrakenlet",
		Name = "Abyssal Krakenlet",
		EggId = "AbyssEgg",
		EggDisplayName = "Abyss Egg",
		Rarity = "Rare",
		Archetype = "Mystic",
		IncomePerSec = 320,
		DamageMultiplier = 3.20,
		PrimaryColor = Color3.fromRGB(45, 115, 165),
		GlowColor = Color3.fromRGB(75, 235, 230),
	},
	{
		Id = "SkySeraph",
		Name = "Sky Seraph",
		EggId = "HeavenEgg",
		EggDisplayName = "Heaven Egg",
		Rarity = "Epic",
		Archetype = "Winged",
		IncomePerSec = 750,
		DamageMultiplier = 4.20,
		PrimaryColor = Color3.fromRGB(238, 242, 252),
		GlowColor = Color3.fromRGB(255, 222, 115),
	},
	{
		Id = "MiniKingKong",
		Name = "Mini King Kong",
		EggId = "AncientEgg",
		EggDisplayName = "Ancient Egg",
		Rarity = "Epic",
		Archetype = "Beast",
		IncomePerSec = 1600,
		DamageMultiplier = 5.80,
		PrimaryColor = Color3.fromRGB(74, 66, 60),
		GlowColor = Color3.fromRGB(255, 195, 55),
	},
	{
		Id = "CyberMechaWolf",
		Name = "Cyber Mecha Wolf",
		EggId = "CyberEgg",
		EggDisplayName = "Cyber Egg",
		Rarity = "Mythic",
		Archetype = "Horned",
		IncomePerSec = 3400,
		DamageMultiplier = 7.80,
		PrimaryColor = Color3.fromRGB(68, 86, 128),
		GlowColor = Color3.fromRGB(65, 245, 255),
	},
	{
		Id = "PhantomReaperCub",
		Name = "Phantom Reaper Cub",
		EggId = "PhantomEgg",
		EggDisplayName = "Phantom Egg",
		Rarity = "Mythic",
		Archetype = "Mystic",
		IncomePerSec = 6500,
		DamageMultiplier = 10.5,
		PrimaryColor = Color3.fromRGB(85, 55, 125),
		GlowColor = Color3.fromRGB(205, 115, 255),
	},
	{
		Id = "KaijuHatchling",
		Name = "Kaiju Hatchling",
		EggId = "KaijuEgg",
		EggDisplayName = "Kaiju Egg",
		Rarity = "Secret",
		Archetype = "Horned",
		IncomePerSec = 12000,
		DamageMultiplier = 13.5,
		PrimaryColor = Color3.fromRGB(48, 65, 58),
		GlowColor = Color3.fromRGB(85, 255, 165),
	},
	{
		Id = "ScrambledExperiment001",
		Name = "Scrambled Experiment #001",
		EggId = "LabEgg",
		EggDisplayName = "Experiment Egg",
		Rarity = "Secret",
		Archetype = "Mystic",
		IncomePerSec = 20000,
		DamageMultiplier = 17.0,
		PrimaryColor = Color3.fromRGB(245, 235, 145),
		GlowColor = Color3.fromRGB(255, 75, 145),
	},
	{
		Id = "VoidLeviathanSpawn",
		Name = "Void Leviathan Spawn",
		EggId = "VoidEgg",
		EggDisplayName = "Void Egg",
		Rarity = "Secret",
		Archetype = "Winged",
		IncomePerSec = 28000,
		DamageMultiplier = 20.0,
		PrimaryColor = Color3.fromRGB(52, 28, 92),
		GlowColor = Color3.fromRGB(215, 95, 255),
	},
	{
		Id = "CosmicDragonling",
		Name = "Cosmic Dragonling",
		EggId = "CosmicEgg",
		EggDisplayName = "Cosmic Egg",
		Rarity = "Divine",
		Archetype = "Winged",
		IncomePerSec = 36000,
		DamageMultiplier = 22.5,
		PrimaryColor = Color3.fromRGB(135, 72, 225),
		GlowColor = Color3.fromRGB(115, 245, 255),
	},
	{
		Id = "DivineAlienSovereign",
		Name = "Divine Alien Sovereign",
		EggId = "UnseenEgg",
		EggDisplayName = "Sovereign Egg",
		Rarity = "Divine",
		Archetype = "Mystic",
		IncomePerSec = 45000,
		DamageMultiplier = 25.0,
		PrimaryColor = Color3.fromRGB(65, 215, 195),
		GlowColor = Color3.fromRGB(145, 255, 245),
	},
}

local animalsById: { [string]: AnimalData } = {}
for _, animal in animalsList do
	animalsById[animal.Id] = animal
end

local EggConfig = {
	Rarities = RARITIES,
	Animals = animalsById,
	AnimalsList = animalsList,
}

function EggConfig.GetAnimalById(id: string): AnimalData?
	return animalsById[id]
end

function EggConfig.GetRarityColor(rarity: string): Color3
	return RARITY_COLORS[rarity] or RARITY_COLORS.Common
end

local function pickWeightedAnimalForZone(zone: number): AnimalData
	local clampedZone = math.clamp(math.floor(zone), 1, 21)
	local maxIndex = math.clamp(math.ceil((clampedZone / 21) * #animalsList) + 2, 2, #animalsList)
	local minIndex = math.clamp(maxIndex - 5, 1, maxIndex)

	local totalWeight = 0
	local candidates: { { animal: AnimalData, weight: number } } = {}
	for i = minIndex, maxIndex do
		local animal = animalsList[i]
		local distanceFromTop = maxIndex - i
		local weight = math.max(1, math.floor((distanceFromTop + 1) ^ 1.6 * 10))
		totalWeight += weight
		table.insert(candidates, { animal = animal, weight = weight })
	end

	local roll = math.random() * totalWeight
	local cumulative = 0
	for _, entry in candidates do
		cumulative += entry.weight
		if roll <= cumulative then
			return entry.animal
		end
	end

	return candidates[1].animal
end

function EggConfig.RollRouletteEggForZone(zone: number): (string, string, AnimalData, { RouletteStripEntry })
	local wonAnimal = pickWeightedAnimalForZone(zone)
	local strip: { RouletteStripEntry } = {}
	local stripLength = 25
	local winSlot = 21

	for i = 1, stripLength do
		if i == winSlot then
			table.insert(strip, {
				eggId = wonAnimal.EggId,
				rarity = wonAnimal.Rarity,
				eggName = wonAnimal.EggDisplayName,
			})
		else
			local decoy = animalsList[math.random(1, #animalsList)]
			table.insert(strip, {
				eggId = decoy.EggId,
				rarity = decoy.Rarity,
				eggName = decoy.EggDisplayName,
			})
		end
	end

	return wonAnimal.EggId, wonAnimal.Rarity, wonAnimal, strip
end

return EggConfig
