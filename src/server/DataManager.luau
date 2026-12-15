--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BaseUpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("BaseUpgradeConfig"))
local EggConfig = require(Shared:WaitForChild("Config"):WaitForChild("EggConfig"))
local GunConfig = require(Shared:WaitForChild("Config"):WaitForChild("GunConfig"))
local TreadmillConfig = require(Shared:WaitForChild("Config"):WaitForChild("TreadmillConfig"))

local DATA_STORE_V2 = "PlayerData_v2"
local DATA_STORE_V1 = "PlayerData_v1"
local playerDataStore = DataStoreService:GetDataStore(DATA_STORE_V2)
local legacyDataStore = DataStoreService:GetDataStore(DATA_STORE_V1)

local DEFAULT_GUN_ID = "StarterPistol"
local MAX_STORED_EGGS = 6
local MAX_RECEIPT_HISTORY = 50
local MAX_DS_RETRIES = 3

export type StoredEggData = {
	EggId: string,
	Rarity: string,
	AnimalId: string,
}

export type PlayerSaveData = {
	Coins: number,
	Speed: number,
	TreadmillLevel: number,
	BestZone: number,
	BaseLevel: number,
	HasRevealPass: boolean,
	OwnedGuns: { string },
	EquippedGunId: string,
	StoredEggs: { StoredEggData },
	AnimalCounts: { [string]: number },
	ProcessedReceipts: { string },
}

local DataManager = {}
local sessionData: { [number]: PlayerSaveData } = {}
local loadedFlags: { [number]: boolean } = {}
local savingInProgress: { [number]: boolean } = {}

local function sanitizeNonNegInt(value: unknown, fallback: number): number
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return fallback
	end
	return math.max(0, math.floor(value))
end

local function sanitizeClampedInt(value: unknown, minVal: number, maxVal: number, fallback: number): number
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return fallback
	end
	return math.clamp(math.floor(value), minVal, maxVal)
end

local function createDefaultData(): PlayerSaveData
	return {
		Coins = 0,
		Speed = 0,
		TreadmillLevel = 1,
		BestZone = 1,
		BaseLevel = 1,
		HasRevealPass = false,
		OwnedGuns = { DEFAULT_GUN_ID },
		EquippedGunId = DEFAULT_GUN_ID,
		StoredEggs = {},
		AnimalCounts = {},
		ProcessedReceipts = {},
	}
end

local function sanitizeSaveData(raw: unknown, isLegacyV1: boolean): PlayerSaveData
	local data = createDefaultData()
	if type(raw) ~= "table" then
		return data
	end

	local t = raw :: { [string]: any }
	data.Coins = sanitizeNonNegInt(t.Coins, 0)
	data.Speed = if isLegacyV1 then 0 else sanitizeNonNegInt(t.Speed, 0)
	data.TreadmillLevel = sanitizeClampedInt(t.TreadmillLevel, 1, TreadmillConfig.MaxLevel, 1)

	local zoneSource = if t.BestZone ~= nil then t.BestZone else t.UnlockedZone
	data.BestZone = sanitizeClampedInt(zoneSource, 1, 21, 1)
	data.BaseLevel = sanitizeClampedInt(t.BaseLevel, 1, BaseUpgradeConfig.MaxLevel, 1)
	data.HasRevealPass = t.HasRevealPass == true

	local ownedSet: { [string]: boolean } = { [DEFAULT_GUN_ID] = true }
	local ownedList: { string } = { DEFAULT_GUN_ID }
	if type(t.OwnedGuns) == "table" then
		for _, gunId in ipairs(t.OwnedGuns) do
			if type(gunId) == "string" and GunConfig.GetGun(gunId) ~= nil and not ownedSet[gunId] then
				ownedSet[gunId] = true
				table.insert(ownedList, gunId)
			end
		end
	end
	data.OwnedGuns = ownedList

	if type(t.EquippedGunId) == "string" and ownedSet[t.EquippedGunId] then
		data.EquippedGunId = t.EquippedGunId
	else
		data.EquippedGunId = DEFAULT_GUN_ID
	end

	if type(t.StoredEggs) == "table" then
		for _, eggEntry in ipairs(t.StoredEggs) do
			if #data.StoredEggs >= MAX_STORED_EGGS then
				break
			end
			if type(eggEntry) == "table" then
				local animalId = eggEntry.AnimalId
				if type(animalId) == "string" then
					local animalData = EggConfig.GetAnimalById(animalId)
					if animalData then
						table.insert(data.StoredEggs, {
							EggId = animalData.EggId,
							Rarity = animalData.Rarity,
							AnimalId = animalData.Id,
						})
					end
				end
			end
		end
	end

	if type(t.AnimalCounts) == "table" then
		for animalId, count in pairs(t.AnimalCounts) do
			if type(animalId) == "string" and EggConfig.GetAnimalById(animalId) ~= nil then
				local cleanCount = sanitizeNonNegInt(count, 0)
				if cleanCount > 0 then
					data.AnimalCounts[animalId] = cleanCount
				end
			end
		end
	end

	if type(t.ProcessedReceipts) == "table" then
		local seen: { [string]: boolean } = {}
		for _, receiptId in ipairs(t.ProcessedReceipts) do
			if type(receiptId) == "string" and receiptId ~= "" and not seen[receiptId] then
				seen[receiptId] = true
				table.insert(data.ProcessedReceipts, receiptId)
				if #data.ProcessedReceipts > MAX_RECEIPT_HISTORY then
					table.remove(data.ProcessedReceipts, 1)
				end
			end
		end
	end

	return data
end

local function cloneSaveData(src: PlayerSaveData): PlayerSaveData
	local copy: PlayerSaveData = {
		Coins = src.Coins,
		Speed = src.Speed,
		TreadmillLevel = src.TreadmillLevel,
		BestZone = src.BestZone,
		BaseLevel = src.BaseLevel,
		HasRevealPass = src.HasRevealPass,
		OwnedGuns = table.clone(src.OwnedGuns),
		EquippedGunId = src.EquippedGunId,
		StoredEggs = {},
		AnimalCounts = table.clone(src.AnimalCounts),
		ProcessedReceipts = table.clone(src.ProcessedReceipts),
	}
	for _, egg in ipairs(src.StoredEggs) do
		table.insert(copy.StoredEggs, {
			EggId = egg.EggId,
			Rarity = egg.Rarity,
			AnimalId = egg.AnimalId,
		})
	end
	return copy
end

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

local function computeAnimalStats(data: PlayerSaveData): (number, number, number)
	local totalAnimals = 0
	local totalIncome = 0
	local bestDamageMult = 1.0

	for animalId, count in pairs(data.AnimalCounts) do
		if count > 0 then
			local animalData = EggConfig.GetAnimalById(animalId)
			if animalData then
				totalAnimals += count
				totalIncome += animalData.IncomePerSec * count
				if animalData.DamageMultiplier > bestDamageMult then
					bestDamageMult = animalData.DamageMultiplier
				end
			end
		end
	end

	return totalAnimals, math.floor(totalIncome), bestDamageMult
end

local function syncPlayerAttributes(player: Player)
	local data = sessionData[player.UserId]
	if not data then
		return
	end

	local baseTier = BaseUpgradeConfig.GetLevel(data.BaseLevel)
	local totalAnimals, totalIncome, bestDamageMult = computeAnimalStats(data)

	player:SetAttribute("Speed", data.Speed)
	player:SetAttribute("TreadmillLevel", data.TreadmillLevel)
	player:SetAttribute("BaseLevel", data.BaseLevel)
	player:SetAttribute("BaseCoinMultiplier", baseTier.CoinMultiplier)
	player:SetAttribute("BaseMaxHealthBonus", baseTier.MaxHealthBonus)
	player:SetAttribute("BestAnimalDamageMult", bestDamageMult)
	player:SetAttribute("TotalAnimals", totalAnimals)
	player:SetAttribute("TotalIncomePerSec", totalIncome)
	player:SetAttribute("StoredEggCount", #data.StoredEggs)
	player:SetAttribute("HasRevealPass", data.HasRevealPass)
	player:SetAttribute("EquippedGun", data.EquippedGunId)
	player:SetAttribute("OwnedGunsCsv", table.concat(data.OwnedGuns, ","))
	player:SetAttribute("DataLoaded", loadedFlags[player.UserId] == true)
end

local function syncLeaderstats(player: Player)
	local data = sessionData[player.UserId]
	if not data then
		return
	end
	local coinsStat = getStatValue(player, "Coins")
	if coinsStat then
		coinsStat.Value = math.floor(data.Coins)
	end
	local speedStat = getStatValue(player, "Speed")
	if speedStat then
		speedStat.Value = math.floor(data.Speed)
	end
	local zoneStat = getStatValue(player, "BestZone")
	if zoneStat then
		zoneStat.Value = math.floor(data.BestZone)
	end
end

local function updateStoreWithRetries(key: string, transformFn: (unknown) -> PlayerSaveData): boolean
	for attempt = 1, MAX_DS_RETRIES do
		local ok, err = pcall(function()
			playerDataStore:UpdateAsync(key, transformFn)
		end)
		if ok then
			return true
		end
		warn(
			string.format(
				"[DataManager] UpdateAsync attempt %d/%d failed for %s: %s",
				attempt,
				MAX_DS_RETRIES,
				key,
				tostring(err)
			)
		)
		if attempt < MAX_DS_RETRIES then
			task.wait(0.5 * (2 ^ (attempt - 1)))
		end
	end
	return false
end

local function loadPlayerData(player: Player)
	local key = "Player_" .. tostring(player.UserId)
	local loadedData: PlayerSaveData? = nil

	for attempt = 1, MAX_DS_RETRIES do
		local ok, result = pcall(function()
			return playerDataStore:GetAsync(key)
		end)
		if ok then
			if type(result) == "table" then
				loadedData = sanitizeSaveData(result, false)
			end
			break
		end
		warn(
			string.format(
				"[DataManager] GetAsync v2 attempt %d/%d failed: %s",
				attempt,
				MAX_DS_RETRIES,
				tostring(result)
			)
		)
		if attempt < MAX_DS_RETRIES then
			task.wait(0.5 * (2 ^ (attempt - 1)))
		end
	end

	if not loadedData then
		local okV1, resV1 = pcall(function()
			return legacyDataStore:GetAsync(key)
		end)
		if okV1 and type(resV1) == "table" then
			loadedData = sanitizeSaveData(resV1, true)
		else
			loadedData = createDefaultData()
		end
	end

	if not player.Parent then
		return
	end

	local data = loadedData :: PlayerSaveData
	sessionData[player.UserId] = data
	loadedFlags[player.UserId] = true

	local existingLeaderstats = player:FindFirstChild("leaderstats")
	if existingLeaderstats then
		existingLeaderstats:Destroy()
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = math.floor(data.Coins)
	coins.Parent = leaderstats

	local speed = Instance.new("IntValue")
	speed.Name = "Speed"
	speed.Value = math.floor(data.Speed)
	speed.Parent = leaderstats

	local bestZone = Instance.new("IntValue")
	bestZone.Name = "BestZone"
	bestZone.Value = math.floor(data.BestZone)
	bestZone.Parent = leaderstats

	syncPlayerAttributes(player)
end

local function savePlayerData(player: Player)
	local userId = player.UserId
	local data = sessionData[userId]
	if not data or not loadedFlags[userId] or savingInProgress[userId] then
		return
	end

	savingInProgress[userId] = true
	local snapshot = cloneSaveData(data)
	local key = "Player_" .. tostring(userId)

	updateStoreWithRetries(key, function(existingRaw: unknown): PlayerSaveData
		local merged = snapshot
		if type(existingRaw) == "table" then
			local existing = sanitizeSaveData(existingRaw, false)
			if existing.HasRevealPass then
				merged.HasRevealPass = true
			end
			local seen: { [string]: boolean } = {}
			local receipts: { string } = {}
			for _, id in ipairs(existing.ProcessedReceipts) do
				if not seen[id] then
					seen[id] = true
					table.insert(receipts, id)
				end
			end
			for _, id in ipairs(snapshot.ProcessedReceipts) do
				if not seen[id] then
					seen[id] = true
					table.insert(receipts, id)
				end
			end
			while #receipts > MAX_RECEIPT_HISTORY do
				table.remove(receipts, 1)
			end
			merged.ProcessedReceipts = receipts
		end
		return merged
	end)

	savingInProgress[userId] = nil
end

function DataManager.IsLoaded(player: Player): boolean
	return loadedFlags[player.UserId] == true
end

function DataManager.GetCoins(player: Player): number
	local data = sessionData[player.UserId]
	return if data then data.Coins else 0
end

function DataManager.AddCoins(player: Player, amount: number)
	local data = sessionData[player.UserId]
	if not data or type(amount) ~= "number" or amount ~= amount or math.abs(amount) == math.huge or amount <= 0 then
		return
	end
	data.Coins += math.floor(amount)
	syncLeaderstats(player)
end

function DataManager.SpendCoins(player: Player, amount: number): boolean
	local data = sessionData[player.UserId]
	if not data or type(amount) ~= "number" or amount ~= amount or math.abs(amount) == math.huge or amount < 0 then
		return false
	end
	local cost = math.floor(amount)
	if data.Coins < cost then
		return false
	end
	data.Coins -= cost
	syncLeaderstats(player)
	return true
end

function DataManager.GetSpeed(player: Player): number
	local data = sessionData[player.UserId]
	return if data then data.Speed else 0
end

function DataManager.AddSpeed(player: Player, amount: number)
	local data = sessionData[player.UserId]
	if not data or type(amount) ~= "number" or amount ~= amount or math.abs(amount) == math.huge or amount <= 0 then
		return
	end
	data.Speed += math.floor(amount)
	syncLeaderstats(player)
	syncPlayerAttributes(player)
end

function DataManager.GetTreadmillLevel(player: Player): number
	local data = sessionData[player.UserId]
	return if data then data.TreadmillLevel else 1
end

function DataManager.SetTreadmillLevel(player: Player, level: number): boolean
	local data = sessionData[player.UserId]
	if not data then
		return false
	end
	local clamped = sanitizeClampedInt(level, 1, TreadmillConfig.MaxLevel, data.TreadmillLevel)
	data.TreadmillLevel = clamped
	syncPlayerAttributes(player)
	return true
end

function DataManager.GetBestZone(player: Player): number
	local data = sessionData[player.UserId]
	return if data then data.BestZone else 1
end

function DataManager.SetBestZone(player: Player, zone: number)
	local data = sessionData[player.UserId]
	if not data then
		return
	end
	local clamped = sanitizeClampedInt(zone, 1, 21, data.BestZone)
	if clamped > data.BestZone then
		data.BestZone = clamped
		syncLeaderstats(player)
	end
end

function DataManager.UnlockZone(player: Player, zone: number)
	DataManager.SetBestZone(player, zone)
end

function DataManager.GetBaseLevel(player: Player): number
	local data = sessionData[player.UserId]
	return if data then data.BaseLevel else 1
end

function DataManager.SetBaseLevel(player: Player, level: number): boolean
	local data = sessionData[player.UserId]
	if not data then
		return false
	end
	local clamped = sanitizeClampedInt(level, 1, BaseUpgradeConfig.MaxLevel, data.BaseLevel)
	data.BaseLevel = clamped
	syncPlayerAttributes(player)
	return true
end

function DataManager.GetStoredEggs(player: Player): { StoredEggData }
	local data = sessionData[player.UserId]
	if not data then
		return {}
	end
	local copy: { StoredEggData } = {}
	for _, egg in ipairs(data.StoredEggs) do
		table.insert(copy, {
			EggId = egg.EggId,
			Rarity = egg.Rarity,
			AnimalId = egg.AnimalId,
		})
	end
	return copy
end

function DataManager.AddStoredEgg(player: Player, eggEntry: StoredEggData): boolean
	local data = sessionData[player.UserId]
	if not data or #data.StoredEggs >= MAX_STORED_EGGS then
		return false
	end
	local animalData = EggConfig.GetAnimalById(eggEntry.AnimalId)
	if not animalData then
		return false
	end
	table.insert(data.StoredEggs, {
		EggId = animalData.EggId,
		Rarity = animalData.Rarity,
		AnimalId = animalData.Id,
	})
	syncPlayerAttributes(player)
	return true
end

function DataManager.RemoveStoredEgg(player: Player, index: number?): StoredEggData?
	local data = sessionData[player.UserId]
	if not data or #data.StoredEggs == 0 then
		return nil
	end
	local targetIdx = if index then math.clamp(math.floor(index), 1, #data.StoredEggs) else 1
	local removed = table.remove(data.StoredEggs, targetIdx)
	syncPlayerAttributes(player)
	return removed
end

function DataManager.AddAnimal(player: Player, animalId: string): boolean
	local data = sessionData[player.UserId]
	if not data or EggConfig.GetAnimalById(animalId) == nil then
		return false
	end
	data.AnimalCounts[animalId] = (data.AnimalCounts[animalId] or 0) + 1
	syncPlayerAttributes(player)
	return true
end

function DataManager.GetAnimalCounts(player: Player): { [string]: number }
	local data = sessionData[player.UserId]
	return if data then table.clone(data.AnimalCounts) else {}
end

function DataManager.GetTotalAnimalCount(player: Player): number
	local data = sessionData[player.UserId]
	if not data then
		return 0
	end
	local total = 0
	for _, count in pairs(data.AnimalCounts) do
		total += count
	end
	return total
end

function DataManager.GetTotalIncomePerSec(player: Player): number
	local data = sessionData[player.UserId]
	if not data then
		return 0
	end
	local _, totalIncome = computeAnimalStats(data)
	return totalIncome
end

function DataManager.GetBestAnimalDamageMultiplier(player: Player): number
	local data = sessionData[player.UserId]
	if not data then
		return 1.0
	end
	local _, _, bestMult = computeAnimalStats(data)
	return bestMult
end

function DataManager.GetOwnedGuns(player: Player): { string }
	local data = sessionData[player.UserId]
	return if data then table.clone(data.OwnedGuns) else { DEFAULT_GUN_ID }
end

function DataManager.GetEquippedGun(player: Player): string
	local data = sessionData[player.UserId]
	return if data then data.EquippedGunId else DEFAULT_GUN_ID
end

function DataManager.HasGun(player: Player, gunId: string): boolean
	local data = sessionData[player.UserId]
	if not data then
		return gunId == DEFAULT_GUN_ID
	end
	return table.find(data.OwnedGuns, gunId) ~= nil
end

function DataManager.UnlockGun(player: Player, gunId: string): boolean
	local data = sessionData[player.UserId]
	if not data or GunConfig.GetGun(gunId) == nil then
		return false
	end
	if table.find(data.OwnedGuns, gunId) == nil then
		table.insert(data.OwnedGuns, gunId)
		syncPlayerAttributes(player)
	end
	return true
end

function DataManager.BuyGun(player: Player, gunId: string): boolean
	return DataManager.UnlockGun(player, gunId)
end

function DataManager.SetEquippedGun(player: Player, gunId: string): boolean
	local data = sessionData[player.UserId]
	if not data or not DataManager.HasGun(player, gunId) then
		return false
	end
	data.EquippedGunId = gunId
	syncPlayerAttributes(player)
	return true
end

function DataManager.EquipGun(player: Player, gunId: string): boolean
	return DataManager.SetEquippedGun(player, gunId)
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
	data.HasRevealPass = unlocked == true
	syncPlayerAttributes(player)
end

function DataManager.GrantRevealPassWithReceipt(player: Player, purchaseId: string): boolean
	local userId = player.UserId
	local data = sessionData[userId]
	if not data then
		return false
	end

	if table.find(data.ProcessedReceipts, purchaseId) ~= nil then
		data.HasRevealPass = true
		syncPlayerAttributes(player)
		return true
	end

	local key = "Player_" .. tostring(userId)
	local snapshot = cloneSaveData(data)
	snapshot.HasRevealPass = true
	table.insert(snapshot.ProcessedReceipts, purchaseId)
	if #snapshot.ProcessedReceipts > MAX_RECEIPT_HISTORY then
		table.remove(snapshot.ProcessedReceipts, 1)
	end

	local ok = updateStoreWithRetries(key, function(existingRaw: unknown): PlayerSaveData
		local base = if type(existingRaw) == "table" then sanitizeSaveData(existingRaw, false) else snapshot
		base.HasRevealPass = true
		if table.find(base.ProcessedReceipts, purchaseId) == nil then
			table.insert(base.ProcessedReceipts, purchaseId)
			while #base.ProcessedReceipts > MAX_RECEIPT_HISTORY do
				table.remove(base.ProcessedReceipts, 1)
			end
		end
		return base
	end)

	if not ok then
		return false
	end

	data.HasRevealPass = true
	if table.find(data.ProcessedReceipts, purchaseId) == nil then
		table.insert(data.ProcessedReceipts, purchaseId)
		while #data.ProcessedReceipts > MAX_RECEIPT_HISTORY do
			table.remove(data.ProcessedReceipts, 1)
		end
	end
	syncPlayerAttributes(player)
	return true
end

function DataManager.Init()
	Players.PlayerAdded:Connect(loadPlayerData)

	Players.PlayerRemoving:Connect(function(player: Player)
		savePlayerData(player)
		sessionData[player.UserId] = nil
		loadedFlags[player.UserId] = nil
		savingInProgress[player.UserId] = nil
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			savePlayerData(player)
		end
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(loadPlayerData, player)
	end
end

return DataManager
