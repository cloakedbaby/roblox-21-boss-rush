--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local BaseUpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("BaseUpgradeConfig"))
local EggConfig = require(Shared:WaitForChild("Config"):WaitForChild("EggConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local PLOT_COUNT = 7
local SAFE_LINE_Z = -65
local MAX_DISPLAY_ANIMALS = 30
local COLLECT_MAX_DISTANCE = 15
local INCOME_TICK_INTERVAL = 1.0

export type SyncedAnimalEntry = {
	id: string,
	count: number,
}

export type PlotSyncPayload = {
	animals: { SyncedAnimalEntry },
	totalAnimals: number,
	totalIncomePerSec: number,
	pendingCash: number,
	eggs: { DataManager.StoredEggData },
}

local BasePlotService = {}

local plotOwners: { [number]: number? } = {}
local playerPlotMap: { [number]: number } = {}
local pendingCash: { [number]: number } = {}
local lastCollectTime: { [number]: number } = {}
local registeredCashPads: { [BasePart]: boolean } = {}

function BasePlotService.GetSafeLineZ(): number
	return SAFE_LINE_Z
end

function BasePlotService.GetPlayerPlotIndex(player: Player): number?
	return playerPlotMap[player.UserId]
end

function BasePlotService.GetPlotFolder(plotIndex: number): Folder?
	local generatedWorld = workspace:FindFirstChild("GeneratedWorld")
	if not generatedWorld then
		return nil
	end
	local playerBases = generatedWorld:FindFirstChild("PlayerBases")
	if not playerBases then
		return nil
	end
	local plotFolder = playerBases:FindFirstChild(string.format("Plot_%d", plotIndex))
	if plotFolder and plotFolder:IsA("Folder") then
		return plotFolder
	end
	return nil
end

function BasePlotService.GetPlotSpawnCFrame(player: Player): CFrame
	local plotIndex = playerPlotMap[player.UserId]
	if plotIndex then
		local plotFolder = BasePlotService.GetPlotFolder(plotIndex)
		if plotFolder then
			local spawnLoc = plotFolder:FindFirstChild("PlotSpawn")
			if spawnLoc and spawnLoc:IsA("BasePart") then
				return spawnLoc.CFrame * CFrame.new(0, 3.5, 0)
			end
		end
	end
	return CFrame.new(0, 5, 20)
end

local function updatePlotOwnerSign(plotIndex: number, text: string)
	local plotFolder = BasePlotService.GetPlotFolder(plotIndex)
	if not plotFolder then
		return
	end
	local sign = plotFolder:FindFirstChild("PlotOwnerSign")
	if not sign then
		return
	end
	local gui = sign:FindFirstChild("SignGui")
	if not gui then
		return
	end
	local label = gui:FindFirstChildOfClass("TextLabel")
	if label then
		label.Text = text
	end
end

function BasePlotService.RefreshPlotFence(player: Player)
	local plotIndex = playerPlotMap[player.UserId]
	if not plotIndex then
		return
	end
	local level = DataManager.GetBaseLevel(player)
	local tier = BaseUpgradeConfig.GetLevel(level)

	for _, fence in ipairs(CollectionService:GetTagged("BaseFence")) do
		if fence:IsA("BasePart") and fence:GetAttribute("PlotIndex") == plotIndex then
			fence.Color = tier.FenceColor
		end
	end
end

local function buildPlotSyncPayload(player: Player): PlotSyncPayload
	local counts = DataManager.GetAnimalCounts(player)
	local sortable: { { id: string, count: number, income: number } } = {}

	for animalId, count in pairs(counts) do
		if count > 0 then
			local data = EggConfig.GetAnimalById(animalId)
			if data then
				table.insert(sortable, {
					id = animalId,
					count = count,
					income = data.IncomePerSec,
				})
			end
		end
	end

	table.sort(sortable, function(a, b)
		return a.income > b.income
	end)

	local topAnimals: { SyncedAnimalEntry } = {}
	local remainingSlots = MAX_DISPLAY_ANIMALS
	for _, entry in ipairs(sortable) do
		if remainingSlots <= 0 then
			break
		end
		local shownCount = math.min(entry.count, remainingSlots)
		table.insert(topAnimals, {
			id = entry.id,
			count = shownCount,
		})
		remainingSlots -= shownCount
	end

	return {
		animals = topAnimals,
		totalAnimals = DataManager.GetTotalAnimalCount(player),
		totalIncomePerSec = DataManager.GetTotalIncomePerSec(player),
		pendingCash = math.floor(pendingCash[player.UserId] or 0),
		eggs = DataManager.GetStoredEggs(player),
	}
end

function BasePlotService.BroadcastPlotSync(player: Player)
	local plotIndex = playerPlotMap[player.UserId]
	if not plotIndex or not DataManager.IsLoaded(player) then
		return
	end
	local payload = buildPlotSyncPayload(player)
	Remotes.PlotAnimalsSync:FireAllClients(plotIndex, payload)
end

local function collectCashForPlayer(player: Player, padPart: BasePart?)
	local userId = player.UserId
	local plotIndex = playerPlotMap[userId]
	if not plotIndex or not DataManager.IsLoaded(player) then
		return
	end

	local now = os.clock()
	if (now - (lastCollectTime[userId] or 0)) < 0.5 then
		return
	end
	lastCollectTime[userId] = now

	local targetPad = padPart
	if not targetPad then
		local plotFolder = BasePlotService.GetPlotFolder(plotIndex)
		local found = if plotFolder then plotFolder:FindFirstChild("CashCollectPad") else nil
		if found and found:IsA("BasePart") then
			targetPad = found
		end
	end

	if not targetPad then
		return
	end
	if targetPad:GetAttribute("PlotIndex") ~= plotIndex then
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	if (root.Position - targetPad.Position).Magnitude > COLLECT_MAX_DISTANCE then
		return
	end

	local amount = math.floor(pendingCash[userId] or 0)
	if amount <= 0 then
		return
	end

	pendingCash[userId] = 0
	DataManager.AddCoins(player, amount)
	BasePlotService.BroadcastPlotSync(player)
	Remotes.ZoneNotice:FireClient(player, string.format("Collected +$%d Coins!", amount))
end

local function registerCashPad(instance: Instance)
	if not instance:IsA("BasePart") or registeredCashPads[instance] then
		return
	end
	registeredCashPads[instance] = true

	instance.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		if not character then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		if instance:GetAttribute("PlotIndex") == playerPlotMap[player.UserId] then
			collectCashForPlayer(player, instance)
		end
	end)
end

local function assignPlot(player: Player)
	local userId = player.UserId
	if playerPlotMap[userId] then
		return
	end

	local assignedIndex: number? = nil
	for idx = 1, PLOT_COUNT do
		if plotOwners[idx] == nil then
			plotOwners[idx] = userId
			playerPlotMap[userId] = idx
			assignedIndex = idx
			break
		end
	end

	if not assignedIndex then
		warn("[BasePlotService] No free plots for", player.Name)
		return
	end

	pendingCash[userId] = 0
	player:SetAttribute("PlotIndex", assignedIndex)

	local plotFolder = BasePlotService.GetPlotFolder(assignedIndex)
	if plotFolder then
		local spawnLoc = plotFolder:FindFirstChild("PlotSpawn")
		if spawnLoc and spawnLoc:IsA("SpawnLocation") then
			player.RespawnLocation = spawnLoc
		end
	end

	updatePlotOwnerSign(assignedIndex, string.format("%s's Base", player.Name))

	local function onDataReady()
		if not player.Parent then
			return
		end
		BasePlotService.RefreshPlotFence(player)
		BasePlotService.BroadcastPlotSync(player)
	end

	if DataManager.IsLoaded(player) then
		onDataReady()
	else
		local conn: RBXScriptConnection
		conn = player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
			if player:GetAttribute("DataLoaded") == true then
				conn:Disconnect()
				onDataReady()
			end
		end)
	end
end

local function releasePlot(player: Player)
	local userId = player.UserId
	local plotIndex = playerPlotMap[userId]
	playerPlotMap[userId] = nil
	pendingCash[userId] = nil
	lastCollectTime[userId] = nil

	if plotIndex then
		if plotOwners[plotIndex] == userId then
			plotOwners[plotIndex] = nil
		end
		updatePlotOwnerSign(plotIndex, string.format("Plot %d (Open)", plotIndex))

		local tier1 = BaseUpgradeConfig.GetLevel(1)
		for _, fence in ipairs(CollectionService:GetTagged("BaseFence")) do
			if fence:IsA("BasePart") and fence:GetAttribute("PlotIndex") == plotIndex then
				fence.Color = tier1.FenceColor
			end
		end

		Remotes.PlotAnimalsSync:FireAllClients(plotIndex, {
			animals = {},
			totalAnimals = 0,
			totalIncomePerSec = 0,
			pendingCash = 0,
			eggs = {},
		})
	end
end

function BasePlotService.Init()
	for _, pad in ipairs(CollectionService:GetTagged("CashCollectPad")) do
		registerCashPad(pad)
	end
	CollectionService:GetInstanceAddedSignal("CashCollectPad"):Connect(registerCashPad)

	Remotes.CollectBaseCash.OnServerEvent:Connect(function(player: Player)
		collectCashForPlayer(player, nil)
	end)

	Players.PlayerAdded:Connect(assignPlot)
	Players.PlayerRemoving:Connect(releasePlot)

	for _, player in ipairs(Players:GetPlayers()) do
		assignPlot(player)
	end

	task.spawn(function()
		while true do
			task.wait(INCOME_TICK_INTERVAL)
			for _, player in ipairs(Players:GetPlayers()) do
				local userId = player.UserId
				if playerPlotMap[userId] and DataManager.IsLoaded(player) then
					local income = DataManager.GetTotalIncomePerSec(player)
					if income > 0 then
						pendingCash[userId] = (pendingCash[userId] or 0) + income
					end
					BasePlotService.BroadcastPlotSync(player)
				end
			end
		end
	end)
end

return BasePlotService
