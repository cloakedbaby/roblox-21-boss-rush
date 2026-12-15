--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local TreadmillConfig = require(Shared:WaitForChild("Config"):WaitForChild("TreadmillConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local BasePlotService = require(script.Parent:WaitForChild("BasePlotService"))

local TREADMILL_TAG = TreadmillConfig.TagName
local UPGRADE_SIGN_TAG = "TreadmillUpgradeSign"
local UPGRADE_MAX_DISTANCE = 15
local UPGRADE_COOLDOWN = 0.5

local TreadmillService = {}
local registeredSigns: { [Instance]: boolean } = {}
local lastUpgradeTime: { [number]: number } = {}

local function updatePlotTreadmillVisuals(plotIndex: number, level: number)
	local levelData = TreadmillConfig.GetLevelData(level)
	for _, pad in ipairs(CollectionService:GetTagged(TREADMILL_TAG)) do
		if pad:IsA("BasePart") and pad:GetAttribute("PlotIndex") == plotIndex then
			pad.Color = levelData.BeltColor
		end
	end
	for _, sign in ipairs(CollectionService:GetTagged(UPGRADE_SIGN_TAG)) do
		if sign:GetAttribute("PlotIndex") == plotIndex then
			local gui = sign:FindFirstChild("SignGui")
			local label = if gui then gui:FindFirstChildOfClass("TextLabel") else nil
			if label then
				if level >= TreadmillConfig.MaxLevel then
					label.Text = string.format("TREADMILL\nLv.%d (MAX)", level)
				else
					local nextData = TreadmillConfig.GetLevelData(level + 1)
					label.Text = string.format("TREADMILL Lv.%d\nNext: $%d", level, nextData.UpgradeCostCoins)
				end
			end
		end
	end
end

local function handleUpgradeRequest(player: Player, signInstance: Instance?)
	if not player.Parent or not DataManager.IsLoaded(player) then
		return
	end
	local plotIndex = BasePlotService.GetPlayerPlotIndex(player)
	if not plotIndex then
		return
	end

	local now = os.clock()
	if (now - (lastUpgradeTime[player.UserId] or 0)) < UPGRADE_COOLDOWN then
		return
	end
	lastUpgradeTime[player.UserId] = now

	local targetSign = signInstance
	if not targetSign then
		local plotFolder = BasePlotService.GetPlotFolder(plotIndex)
		targetSign = if plotFolder then plotFolder:FindFirstChild("TreadmillUpgradeSign") else nil
	end
	if not targetSign or targetSign:GetAttribute("PlotIndex") ~= plotIndex then
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local signPos: Vector3? = if targetSign:IsA("BasePart")
		then targetSign.Position
		elseif targetSign:IsA("Model") then targetSign:GetPivot().Position
		else nil
	if not root or not root:IsA("BasePart") or not signPos then
		return
	end
	if (root.Position - signPos).Magnitude > UPGRADE_MAX_DISTANCE then
		return
	end

	local currentLevel = DataManager.GetTreadmillLevel(player)
	if currentLevel >= TreadmillConfig.MaxLevel then
		Remotes.ZoneNotice:FireClient(player, "Treadmill is already at Max Level (25)!")
		return
	end

	local nextLevel = currentLevel + 1
	local nextData = TreadmillConfig.GetLevelData(nextLevel)
	if not DataManager.SpendCoins(player, nextData.UpgradeCostCoins) then
		Remotes.ZoneNotice:FireClient(
			player,
			string.format("Need $%d Coins for Treadmill Lv.%d!", nextData.UpgradeCostCoins, nextLevel)
		)
		return
	end

	DataManager.SetTreadmillLevel(player, nextLevel)
	updatePlotTreadmillVisuals(plotIndex, nextLevel)
	Remotes.ZoneNotice:FireClient(
		player,
		string.format(
			"Treadmill Upgraded to %s! (+%d Speed/s, +$%d/s)",
			nextData.DisplayName,
			nextData.SpeedPerTick,
			nextData.CoinsPerTick
		)
	)
end

local function registerUpgradeSign(sign: Instance)
	if registeredSigns[sign] then
		return
	end
	registeredSigns[sign] = true

	local promptTarget: Instance? = if sign:IsA("BasePart")
		then sign
		elseif sign:IsA("Model") then sign.PrimaryPart or sign:FindFirstChildWhichIsA("BasePart")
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

	prompt.ActionText = "Upgrade Treadmill"
	prompt.ObjectText = "Personal Treadmill"
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false

	prompt.Triggered:Connect(function(player: Player)
		if sign:GetAttribute("PlotIndex") ~= BasePlotService.GetPlayerPlotIndex(player) then
			Remotes.ZoneNotice:FireClient(player, "This is not your Base's Treadmill!")
			return
		end
		handleUpgradeRequest(player, sign)
	end)
end

local function processTreadmill(pad: BasePart)
	local plotAttr = pad:GetAttribute("PlotIndex")
	if type(plotAttr) ~= "number" then
		return
	end

	local detectionCFrame = pad.CFrame * CFrame.new(0, (pad.Size.Y * 0.5) + 4, 0)
	local detectionSize = Vector3.new(pad.Size.X, 8, pad.Size.Z)
	local partsInBox = workspace:GetPartBoundsInBox(detectionCFrame, detectionSize)

	local rewardedPlayers: { [Player]: boolean } = {}
	for _, part in ipairs(partsInBox) do
		local character = part.Parent
		if not character then
			continue
		end
		local player = Players:GetPlayerFromCharacter(character)
		if not player or rewardedPlayers[player] then
			continue
		end
		rewardedPlayers[player] = true

		if BasePlotService.GetPlayerPlotIndex(player) ~= plotAttr or not DataManager.IsLoaded(player) then
			continue
		end

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and humanoid.MoveDirection.Magnitude > 0.1 then
			local levelData = TreadmillConfig.GetLevelData(DataManager.GetTreadmillLevel(player))
			DataManager.AddSpeed(player, levelData.SpeedPerTick)
			DataManager.AddCoins(player, levelData.CoinsPerTick)
		end
	end
end

function TreadmillService.Init()
	for _, sign in ipairs(CollectionService:GetTagged(UPGRADE_SIGN_TAG)) do
		registerUpgradeSign(sign)
	end
	CollectionService:GetInstanceAddedSignal(UPGRADE_SIGN_TAG):Connect(registerUpgradeSign)

	Remotes.UpgradeTreadmill.OnServerEvent:Connect(function(player: Player)
		handleUpgradeRequest(player, nil)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		lastUpgradeTime[player.UserId] = nil
	end)

	task.spawn(function()
		while true do
			for _, pad in ipairs(CollectionService:GetTagged(TREADMILL_TAG)) do
				if pad:IsA("BasePart") then
					processTreadmill(pad)
				end
			end
			task.wait(TreadmillConfig.TickInterval)
		end
	end)
end

return TreadmillService
