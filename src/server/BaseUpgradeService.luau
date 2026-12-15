--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local BaseUpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("BaseUpgradeConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local BasePlotService = require(script.Parent:WaitForChild("BasePlotService"))

local BASE_UPGRADE_PAD_TAG = "BaseUpgradePad"
local BASE_MAX_HEALTH = 100
local DATA_WAIT_TIMEOUT = 5
local UPGRADE_MAX_DISTANCE = 15

local BaseUpgradeService = {}
local registeredPads: { [Instance]: boolean } = {}
local playerConnections: { [number]: { RBXScriptConnection } } = {}
local setupStarted: { [number]: boolean } = {}

local function applyBaseHealth(player: Player, character: Model, healFull: boolean)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		local waited = character:WaitForChild("Humanoid", DATA_WAIT_TIMEOUT)
		if waited and waited:IsA("Humanoid") then
			humanoid = waited
		end
	end
	if not humanoid or not character.Parent or not player.Parent then
		return
	end

	local bonusAttr = player:GetAttribute("BaseMaxHealthBonus")
	local healthBonus = if type(bonusAttr) == "number" then bonusAttr else 0
	local targetMaxHealth = BASE_MAX_HEALTH + healthBonus

	local prevMaxHealth = humanoid.MaxHealth
	humanoid.MaxHealth = targetMaxHealth
	if healFull then
		humanoid.Health = targetMaxHealth
	elseif humanoid.Health > 0 then
		local delta = math.max(0, targetMaxHealth - prevMaxHealth)
		humanoid.Health = math.min(targetMaxHealth, humanoid.Health + delta)
	end
end

local function handleUpgradeRequest(player: Player, padInstance: Instance?)
	if not player.Parent or not DataManager.IsLoaded(player) then
		return
	end
	local plotIndex = BasePlotService.GetPlayerPlotIndex(player)
	if not plotIndex then
		return
	end

	local targetPad = padInstance
	if not targetPad then
		local plotFolder = BasePlotService.GetPlotFolder(plotIndex)
		targetPad = if plotFolder then plotFolder:FindFirstChild("BaseUpgradePad") else nil
	end
	if not targetPad or targetPad:GetAttribute("PlotIndex") ~= plotIndex then
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local padPos: Vector3? = if targetPad:IsA("BasePart")
		then targetPad.Position
		elseif targetPad:IsA("Model") then targetPad:GetPivot().Position
		else nil
	if not root or not root:IsA("BasePart") or not padPos then
		return
	end
	if (root.Position - padPos).Magnitude > UPGRADE_MAX_DISTANCE then
		return
	end

	local currentLevel = DataManager.GetBaseLevel(player)
	if currentLevel >= BaseUpgradeConfig.MaxLevel then
		Remotes.ZoneNotice:FireClient(player, "Base is already at Maximum Level!")
		return
	end

	local nextLevel = currentLevel + 1
	local nextTier = BaseUpgradeConfig.GetLevel(nextLevel)

	if not DataManager.SpendCoins(player, nextTier.CostCoins) then
		Remotes.ZoneNotice:FireClient(
			player,
			string.format("Need $%d Coins to upgrade to %s!", nextTier.CostCoins, nextTier.Name)
		)
		return
	end

	if not DataManager.SetBaseLevel(player, nextLevel) then
		DataManager.AddCoins(player, nextTier.CostCoins)
		return
	end

	BasePlotService.RefreshPlotFence(player)
	BasePlotService.BroadcastPlotSync(player)

	local maxAnimalsLabel = if nextTier.MaxAnimals == math.huge
		then "Unlimited Animals"
		else string.format("%d Animals", nextTier.MaxAnimals)
	Remotes.ZoneNotice:FireClient(
		player,
		string.format(
			"Base Lv.%d: %s (%s, Coins x%.2f, +%d HP)",
			nextLevel,
			nextTier.Name,
			maxAnimalsLabel,
			nextTier.CoinMultiplier,
			nextTier.MaxHealthBonus
		)
	)
end

local function registerPad(pad: Instance)
	if registeredPads[pad] then
		return
	end
	registeredPads[pad] = true

	local promptTarget: Instance? = if pad:IsA("BasePart")
		then pad
		elseif pad:IsA("Model") then pad.PrimaryPart or pad:FindFirstChildWhichIsA("BasePart")
		else nil
	if not promptTarget then
		return
	end

	local existingPrompt = promptTarget:FindFirstChildOfClass("ProximityPrompt")
	local prompt: ProximityPrompt
	if existingPrompt then
		prompt = existingPrompt
	else
		local created = Instance.new("ProximityPrompt")
		created.Parent = promptTarget
		prompt = created
	end

	prompt.ActionText = "Upgrade Base"
	prompt.ObjectText = "Base Upgrade Pad"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false

	prompt.Triggered:Connect(function(player: Player)
		if pad:GetAttribute("PlotIndex") ~= BasePlotService.GetPlayerPlotIndex(player) then
			Remotes.ZoneNotice:FireClient(player, "This is not your Base!")
			return
		end
		handleUpgradeRequest(player, pad)
	end)
end

local function setupPlayer(player: Player)
	local userId = player.UserId
	if setupStarted[userId] then
		return
	end
	setupStarted[userId] = true

	local conns: { RBXScriptConnection } = {}
	playerConnections[userId] = conns

	table.insert(
		conns,
		player.CharacterAdded:Connect(function(character: Model)
			task.spawn(applyBaseHealth, player, character, true)
		end)
	)

	table.insert(
		conns,
		player:GetAttributeChangedSignal("BaseMaxHealthBonus"):Connect(function()
			local character = player.Character
			if character then
				applyBaseHealth(player, character, false)
			end
		end)
	)

	if player.Character then
		task.spawn(applyBaseHealth, player, player.Character, true)
	end
end

function BaseUpgradeService.Init()
	for _, pad in ipairs(CollectionService:GetTagged(BASE_UPGRADE_PAD_TAG)) do
		registerPad(pad)
	end
	CollectionService:GetInstanceAddedSignal(BASE_UPGRADE_PAD_TAG):Connect(registerPad)

	Remotes.RequestBaseUpgrade.OnServerEvent:Connect(function(player: Player)
		handleUpgradeRequest(player, nil)
	end)

	Players.PlayerAdded:Connect(setupPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		local userId = player.UserId
		local conns = playerConnections[userId]
		if conns then
			for _, conn in ipairs(conns) do
				conn:Disconnect()
			end
			playerConnections[userId] = nil
		end
		setupStarted[userId] = nil
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(setupPlayer, player)
	end
end

return BaseUpgradeService
