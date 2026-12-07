--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local BaseUpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("BaseUpgradeConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local BASE_UPGRADE_PAD_TAG = "BaseUpgradePad"
local BASE_MAX_HEALTH = 100
local DATA_WAIT_TIMEOUT = 5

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

local function handleUpgradeRequest(player: Player)
	if not player.Parent or player:GetAttribute("DataLoaded") ~= true then
		return
	end

	local currentLevel = DataManager.GetBaseLevel(player)
	local nextLevel = currentLevel + 1
	local nextTier = BaseUpgradeConfig[nextLevel]
	if not nextTier then
		Remotes.ZoneNotice:FireClient(player, "Base is already at Maximum Level!")
		return
	end

	if not DataManager.SpendCoins(player, nextTier.CostCoins) then
		Remotes.ZoneNotice:FireClient(
			player,
			string.format("Need %d Coins to upgrade to %s!", nextTier.CostCoins, nextTier.Title)
		)
		return
	end

	if not DataManager.SetBaseLevel(player, nextLevel) then
		DataManager.AddCoins(player, nextTier.CostCoins)
		return
	end

	Remotes.ZoneNotice:FireClient(
		player,
		string.format(
			"Base Lv.%d: %s (Power x%.2f, Coins x%.2f)",
			nextLevel,
			nextTier.Title,
			nextTier.PowerMultiplier,
			nextTier.CoinMultiplier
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

	local prompt = promptTarget:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Parent = promptTarget
	end

	prompt.ActionText = "Upgrade Base"
	prompt.ObjectText = "Base Upgrade Pad"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false

	prompt.Triggered:Connect(handleUpgradeRequest)
end

local function cleanupPlayer(player: Player)
	setupStarted[player.UserId] = nil
	local conns = playerConnections[player.UserId]
	if conns then
		for _, conn in ipairs(conns) do
			conn:Disconnect()
		end
		playerConnections[player.UserId] = nil
	end
end

local function setupPlayer(player: Player)
	if setupStarted[player.UserId] then
		return
	end
	setupStarted[player.UserId] = true

	local deadline = os.clock() + DATA_WAIT_TIMEOUT
	while player.Parent and player:GetAttribute("DataLoaded") ~= true and os.clock() < deadline do
		task.wait(0.05)
	end
	if not player.Parent then
		cleanupPlayer(player)
		return
	end

	local existingConns = playerConnections[player.UserId]
	if existingConns then
		for _, conn in ipairs(existingConns) do
			conn:Disconnect()
		end
		playerConnections[player.UserId] = nil
	end

	local conns: { RBXScriptConnection } = {}
	playerConnections[player.UserId] = conns

	table.insert(
		conns,
		player.CharacterAdded:Connect(function(character: Model)
			applyBaseHealth(player, character, true)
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
	Remotes.RequestBaseUpgrade.OnServerEvent:Connect(handleUpgradeRequest)

	for _, pad in ipairs(CollectionService:GetTagged(BASE_UPGRADE_PAD_TAG)) do
		registerPad(pad)
	end
	CollectionService:GetInstanceAddedSignal(BASE_UPGRADE_PAD_TAG):Connect(registerPad)

	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(setupPlayer, player)
	end)
	Players.PlayerRemoving:Connect(cleanupPlayer)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(setupPlayer, player)
	end
end

return BaseUpgradeService
