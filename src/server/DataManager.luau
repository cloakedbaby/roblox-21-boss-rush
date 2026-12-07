--!strict

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BaseUpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("BaseUpgradeConfig"))

local DATA_STORE_NAME = "PlayerData_v1"
local playerDataStore = DataStoreService:GetDataStore(DATA_STORE_NAME)

export type EquippedPetData = {
	PetName: string,
	Rarity: string,
	DamageMultiplier: number,
	SpeedMultiplier: number,
}

export type PlayerSaveData = {
	Coins: number,
	Power: number,
	UnlockedZone: number,
	BaseLevel: number,
	HasRevealPass: boolean,
	EquippedPet: EquippedPetData?,
	OwnedGuns: { string },
	EquippedGunId: string,
}

local DEFAULT_GUN_ID = "StarterPistol"

local DEFAULT_DATA: PlayerSaveData = {
	Coins = 0,
	Power = 0,
	UnlockedZone = 1,
	BaseLevel = 1,
	HasRevealPass = false,
	EquippedPet = nil,
	OwnedGuns = { DEFAULT_GUN_ID },
	EquippedGunId = DEFAULT_GUN_ID,
}

local DataManager = {}
local sessionData: { [number]: PlayerSaveData } = {}

local function getStatValue(player: Player, statName: string): IntValue?
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return nil
	end
	local stat = leaderstats:FindFirstChild(statName)
	if stat and stat:IsA("IntValue") then
		return stat
	end
	return nil
end

local function syncPlayerAttributes(player: Player)
	local data = sessionData[player.UserId]
	if not data then
		return
	end
	player:SetAttribute("HasRevealPass", data.HasRevealPass)
	player:SetAttribute("EquippedGun", data.EquippedGunId)
	player:SetAttribute("OwnedGunsCsv", table.concat(data.OwnedGuns, ","))
	if data.EquippedPet then
		player:SetAttribute("PetDamageMultiplier", data.EquippedPet.DamageMultiplier)
		player:SetAttribute("PetSpeedMultiplier", data.EquippedPet.SpeedMultiplier)
		player:SetAttribute("EquippedPetName", data.EquippedPet.PetName)
	else
		player:SetAttribute("PetDamageMultiplier", 1.0)
		player:SetAttribute("PetSpeedMultiplier", 1.0)
		player:SetAttribute("EquippedPetName", "")
	end

	local baseTier = BaseUpgradeConfig[data.BaseLevel] or BaseUpgradeConfig[1]
	player:SetAttribute("BaseLevel", data.BaseLevel)
	player:SetAttribute("BasePowerMultiplier", if baseTier then baseTier.PowerMultiplier else 1.0)
	player:SetAttribute("BaseCoinMultiplier", if baseTier then baseTier.CoinMultiplier else 1.0)
	player:SetAttribute("BaseMaxHealthBonus", if baseTier then baseTier.MaxHealthBonus else 0)
end

local function loadPlayerData(player: Player)
	local key = "Player_" .. tostring(player.UserId)
	local success, result = pcall(function()
		return playerDataStore:GetAsync(key)
	end)

	local data: PlayerSaveData = table.clone(DEFAULT_DATA)
	data.OwnedGuns = table.clone(DEFAULT_DATA.OwnedGuns)
	if success and type(result) == "table" then
		data.Coins = if type(result.Coins) == "number" then result.Coins else DEFAULT_DATA.Coins
		data.Power = if type(result.Power) == "number" then result.Power else DEFAULT_DATA.Power
		data.UnlockedZone = if type(result.UnlockedZone) == "number"
			then result.UnlockedZone
			else DEFAULT_DATA.UnlockedZone
		if
			type(result.BaseLevel) == "number"
			and result.BaseLevel >= 1
			and result.BaseLevel < math.huge
			and math.floor(result.BaseLevel) == result.BaseLevel
			and BaseUpgradeConfig[result.BaseLevel] ~= nil
		then
			data.BaseLevel = result.BaseLevel
		else
			data.BaseLevel = DEFAULT_DATA.BaseLevel
		end
		data.HasRevealPass = if type(result.HasRevealPass) == "boolean"
			then result.HasRevealPass
			else DEFAULT_DATA.HasRevealPass
		if type(result.EquippedPet) == "table" then
			local pet = result.EquippedPet
			if
				type(pet.PetName) == "string"
				and type(pet.Rarity) == "string"
				and type(pet.DamageMultiplier) == "number"
				and type(pet.SpeedMultiplier) == "number"
			then
				data.EquippedPet = {
					PetName = pet.PetName,
					Rarity = pet.Rarity,
					DamageMultiplier = pet.DamageMultiplier,
					SpeedMultiplier = pet.SpeedMultiplier,
				}
			end
		end

		if type(result.OwnedGuns) == "table" then
			local validatedGuns: { string } = {}
			local seenGuns: { [string]: boolean } = {}
			for _, gunId in ipairs(result.OwnedGuns) do
				if type(gunId) == "string" and gunId ~= "" and not seenGuns[gunId] then
					seenGuns[gunId] = true
					table.insert(validatedGuns, gunId)
				end
			end
			if not seenGuns[DEFAULT_GUN_ID] then
				table.insert(validatedGuns, 1, DEFAULT_GUN_ID)
			end
			data.OwnedGuns = validatedGuns
		end

		if type(result.EquippedGunId) == "string" and table.find(data.OwnedGuns, result.EquippedGunId) ~= nil then
			data.EquippedGunId = result.EquippedGunId
		else
			data.EquippedGunId = DEFAULT_GUN_ID
		end
	elseif not success then
		warn("[DataManager] DataStore load skipped/failed (Studio API disabled?):", result)
	end

	sessionData[player.UserId] = data
	syncPlayerAttributes(player)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = data.Coins
	coins.Parent = leaderstats

	local power = Instance.new("IntValue")
	power.Name = "Power"
	power.Value = data.Power
	power.Parent = leaderstats

	local unlockedZone = Instance.new("IntValue")
	unlockedZone.Name = "UnlockedZone"
	unlockedZone.Value = data.UnlockedZone
	unlockedZone.Parent = leaderstats

	player:SetAttribute("DataLoaded", true)
end

local function savePlayerData(player: Player)
	local data = sessionData[player.UserId]
	if not data then
		return
	end

	local key = "Player_" .. tostring(player.UserId)
	local success, err = pcall(function()
		playerDataStore:SetAsync(key, data)
	end)

	if not success then
		warn("[DataManager] Failed to save data for", player.Name, ":", err)
	end
end

function DataManager.AddCoins(player: Player, amount: number)
	local data = sessionData[player.UserId]
	if not data then
		return
	end
	data.Coins += amount
	local stat = getStatValue(player, "Coins")
	if stat then
		stat.Value = data.Coins
	end
end

function DataManager.AddPower(player: Player, amount: number)
	local data = sessionData[player.UserId]
	if not data then
		return
	end
	data.Power += amount
	local stat = getStatValue(player, "Power")
	if stat then
		stat.Value = data.Power
	end
end

function DataManager.GetPower(player: Player): number
	local data = sessionData[player.UserId]
	return if data then data.Power else 0
end

function DataManager.GetUnlockedZone(player: Player): number
	local data = sessionData[player.UserId]
	return if data then data.UnlockedZone else DEFAULT_DATA.UnlockedZone
end

function DataManager.UnlockZone(player: Player, zone: number)
	local data = sessionData[player.UserId]
	if not data then
		return
	end
	if zone > data.UnlockedZone then
		data.UnlockedZone = zone
		local stat = getStatValue(player, "UnlockedZone")
		if stat then
			stat.Value = zone
		end
	end
end

function DataManager.SpendCoins(player: Player, amount: number): boolean
	local data = sessionData[player.UserId]
	if not data or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	local stat = getStatValue(player, "Coins")
	if stat then
		stat.Value = data.Coins
	end
	return true
end

function DataManager.SetEquippedPet(player: Player, pet: EquippedPetData): boolean
	local data = sessionData[player.UserId]
	if not data then
		return false
	end
	if data.EquippedPet and pet.DamageMultiplier <= data.EquippedPet.DamageMultiplier then
		return false
	end
	data.EquippedPet = {
		PetName = pet.PetName,
		Rarity = pet.Rarity,
		DamageMultiplier = pet.DamageMultiplier,
		SpeedMultiplier = pet.SpeedMultiplier,
	}
	syncPlayerAttributes(player)
	return true
end

function DataManager.HasRevealPass(player: Player): boolean
	local data = sessionData[player.UserId]
	return if data then data.HasRevealPass else false
end

function DataManager.SetRevealPass(player: Player, unlocked: boolean)
	local data = sessionData[player.UserId]
	if not data then
		return
	end
	data.HasRevealPass = unlocked
	syncPlayerAttributes(player)
end

function DataManager.GetOwnedGuns(player: Player): { string }
	local data = sessionData[player.UserId]
	if not data then
		return table.clone(DEFAULT_DATA.OwnedGuns)
	end
	return table.clone(data.OwnedGuns)
end

function DataManager.HasGun(player: Player, gunId: string): boolean
	local data = sessionData[player.UserId]
	if not data then
		return false
	end
	return table.find(data.OwnedGuns, gunId) ~= nil
end

function DataManager.UnlockGun(player: Player, gunId: string): boolean
	local data = sessionData[player.UserId]
	if not data then
		return false
	end
	if table.find(data.OwnedGuns, gunId) ~= nil then
		return false
	end
	table.insert(data.OwnedGuns, gunId)
	syncPlayerAttributes(player)
	return true
end

function DataManager.GetEquippedGun(player: Player): string
	local data = sessionData[player.UserId]
	return if data then data.EquippedGunId else DEFAULT_GUN_ID
end

function DataManager.SetEquippedGun(player: Player, gunId: string): boolean
	local data = sessionData[player.UserId]
	if not data or table.find(data.OwnedGuns, gunId) == nil then
		return false
	end
	data.EquippedGunId = gunId
	syncPlayerAttributes(player)
	return true
end

function DataManager.GetBaseLevel(player: Player): number
	local data = sessionData[player.UserId]
	return if data then data.BaseLevel else DEFAULT_DATA.BaseLevel
end

function DataManager.SetBaseLevel(player: Player, level: number): boolean
	local data = sessionData[player.UserId]
	if not data or type(level) ~= "number" or math.floor(level) ~= level or not BaseUpgradeConfig[level] then
		return false
	end
	data.BaseLevel = level
	syncPlayerAttributes(player)
	return true
end

function DataManager.Init()
	Players.PlayerAdded:Connect(loadPlayerData)

	Players.PlayerRemoving:Connect(function(player: Player)
		savePlayerData(player)
		sessionData[player.UserId] = nil
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			savePlayerData(player)
		end
	end)

	-- 이미 접속해 있는 플레이어 처리 (Studio 빠른 테스트용)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(loadPlayerData, player)
	end
end

return DataManager
