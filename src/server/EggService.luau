--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local EggConfig = require(Shared:WaitForChild("Config"):WaitForChild("EggConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local EGG_STATION_TAG = "EggStation"
local DEFAULT_EGG_ID = "StarterEgg"

local EggService = {}
local registeredStations: { [Instance]: boolean } = {}

local function rollPet(pool: { EggConfig.PetReward }): EggConfig.PetReward?
	local totalWeight = 0
	for _, entry in ipairs(pool) do
		totalWeight += entry.Weight
	end
	if totalWeight <= 0 then
		return pool[1]
	end

	local roll = math.random() * totalWeight
	local cumulative = 0
	for _, entry in ipairs(pool) do
		cumulative += entry.Weight
		if roll <= cumulative then
			return entry
		end
	end
	return pool[#pool]
end

local function hatchEggForPlayer(player: Player, eggId: string)
	local eggData = EggConfig[eggId]
	if not eggData then
		return
	end

	if not DataManager.SpendCoins(player, eggData.CostCoins) then
		Remotes.ZoneNotice:FireClient(
			player,
			string.format("Need %d Coins to hatch %s!", eggData.CostCoins, eggData.DisplayName)
		)
		return
	end

	local wonPet = rollPet(eggData.Pool)
	if not wonPet then
		return
	end

	DataManager.SetEquippedPet(player, {
		PetName = wonPet.PetName,
		Rarity = wonPet.Rarity,
		DamageMultiplier = wonPet.DamageMultiplier,
		SpeedMultiplier = wonPet.SpeedMultiplier,
	})

	Remotes.EggHatched:FireClient(player, wonPet.PetName, wonPet.Rarity, wonPet.DamageMultiplier)
end

local function registerStation(station: Instance)
	if registeredStations[station] then
		return
	end
	registeredStations[station] = true

	local eggIdAttr = station:GetAttribute("EggId")
	local eggId = if type(eggIdAttr) == "string" then eggIdAttr else DEFAULT_EGG_ID
	local eggData = EggConfig[eggId] or EggConfig[DEFAULT_EGG_ID]
	if not eggData then
		return
	end

	local promptTarget: Instance? = if station:IsA("BasePart")
		then station
		elseif station:IsA("Model") then station.PrimaryPart or station:FindFirstChildWhichIsA("BasePart")
		else nil
	if not promptTarget then
		return
	end

	local prompt = promptTarget:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Parent = promptTarget
	end

	prompt.ActionText = string.format("Hatch %s (%d Coins)", eggData.DisplayName, eggData.CostCoins)
	prompt.ObjectText = eggData.DisplayName
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false

	prompt.Triggered:Connect(function(player: Player)
		local currentEggAttr = station:GetAttribute("EggId")
		local currentEggId = if type(currentEggAttr) == "string" then currentEggAttr else DEFAULT_EGG_ID
		hatchEggForPlayer(player, currentEggId)
	end)
end

function EggService.Init()
	for _, station in ipairs(CollectionService:GetTagged(EGG_STATION_TAG)) do
		registerStation(station)
	end

	CollectionService:GetInstanceAddedSignal(EGG_STATION_TAG):Connect(registerStation)

	Remotes.HatchEgg.OnServerEvent:Connect(function(player: Player, eggId: unknown)
		local targetId = if type(eggId) == "string" then eggId else DEFAULT_EGG_ID
		hatchEggForPlayer(player, targetId)
	end)
end

return EggService
