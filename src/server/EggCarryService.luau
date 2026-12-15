--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local CombatMath = require(Shared:WaitForChild("CombatMath"))
local EggConfig = require(Shared:WaitForChild("Config"):WaitForChild("EggConfig"))
local BaseUpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("BaseUpgradeConfig"))
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry"))
local StudModelFactory = require(Shared:WaitForChild("StudModelFactory"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local BasePlotService = require(script.Parent:WaitForChild("BasePlotService"))
local BossController = require(script.Parent:WaitForChild("BossController"))

local INCUBATOR_TAG = "EggIncubatorPad"
local MAX_STORED_EGGS = 6
local SHIELD_DURATION = 4.5
local SHIELD_GRACE = 0.6
local SHIELD_BREAK_MOVE_DIST = 12
local DEPOSIT_RADIUS = 18
local INCUBATOR_PROMPT_DIST = 15
local FULL_WARN_COOLDOWN = 3.0
local DISPLACEMENT_SAMPLE_INTERVAL = 0.75

type CarriedEggState = {
	eggId: string,
	rarity: string,
	animalData: EggConfig.AnimalData,
	zone: number,
	model: Model?,
	lastSamplePos: Vector3,
	lastSampleTime: number,
}

type ShieldState = {
	untilTime: number,
	graceUntil: number,
	startPos: Vector3,
}

local EggCarryService = {}

local carriedEggs: { [number]: CarriedEggState } = {}
local shieldStates: { [number]: ShieldState } = {}
local lastFullWarn: { [number]: number } = {}
local registeredIncubators: { [Instance]: boolean } = {}

local function clearCarriedEgg(player: Player, reasonNotice: string?)
	local userId = player.UserId
	local state = carriedEggs[userId]
	if not state then
		return
	end
	carriedEggs[userId] = nil

	if state.model and state.model.Parent then
		state.model:Destroy()
	end

	player:SetAttribute("CarryingEgg", false)
	Remotes.EggCarryState:FireClient(player, false, nil, nil)
	if reasonNotice then
		Remotes.ZoneNotice:FireClient(player, reasonNotice)
	end
end

function EggCarryService.IsShieldActive(player: Player): boolean
	local shield = shieldStates[player.UserId]
	if not shield then
		return false
	end
	local now = os.clock()
	if now >= shield.untilTime then
		shieldStates[player.UserId] = nil
		return false
	end
	if now >= shield.graceUntil then
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			if (root.Position - shield.startPos).Magnitude > SHIELD_BREAK_MOVE_DIST then
				shieldStates[player.UserId] = nil
				return false
			end
		end
	end
	return true
end

function EggCarryService.IsCarryingEgg(player: Player): boolean
	return carriedEggs[player.UserId] ~= nil
end

function EggCarryService.OnPlayerOffensiveAction(player: Player)
	local shield = shieldStates[player.UserId]
	if shield and os.clock() >= shield.graceUntil then
		shieldStates[player.UserId] = nil
	end
end

local function attachCarriedEggModel(player: Player, eggId: string, rarity: string): Model?
	local character = player.Character
	if not character then
		return nil
	end
	local attachPart = character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("HumanoidRootPart")
	if not attachPart or not attachPart:IsA("BasePart") then
		return nil
	end

	local eggModel: Model = AssetRegistry.CloneEggAsset(eggId, 1.0)
		or StudModelFactory.BuildEggModel(eggId, rarity, true)
	eggModel.Name = "CarriedEgg"

	local targetCF = attachPart.CFrame * CFrame.new(0, 0.3, 1.35)
	eggModel:PivotTo(targetCF)

	local primary = eggModel.PrimaryPart or eggModel:FindFirstChildWhichIsA("BasePart")
	if not primary then
		eggModel:Destroy()
		return nil
	end

	for _, desc in ipairs(eggModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.Massless = true
			if desc ~= primary then
				local w = Instance.new("WeldConstraint")
				w.Part0 = primary
				w.Part1 = desc
				w.Parent = primary
			end
		end
	end

	local attachWeld = Instance.new("WeldConstraint")
	attachWeld.Part0 = attachPart
	attachWeld.Part1 = primary
	attachWeld.Parent = primary

	eggModel.Parent = character
	return eggModel
end

function EggCarryService.TriggerBossRoulette(player: Player, zone: number)
	if not player.Parent then
		return
	end
	local userId = player.UserId
	if carriedEggs[userId] then
		Remotes.ZoneNotice:FireClient(player, "Already carrying an egg! Return to your Base to deposit it.")
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end

	local eggId, rarity, animalData, strip = EggConfig.RollRouletteEggForZone(zone)
	local now = os.clock()
	shieldStates[userId] = {
		untilTime = now + SHIELD_DURATION,
		graceUntil = now + SHIELD_GRACE,
		startPos = root.Position,
	}

	Remotes.EggRouletteStart:FireClient(player, eggId, rarity, animalData, strip)

	local eggModel = attachCarriedEggModel(player, eggId, rarity)
	carriedEggs[userId] = {
		eggId = eggId,
		rarity = rarity,
		animalData = animalData,
		zone = zone,
		model = eggModel,
		lastSamplePos = root.Position,
		lastSampleTime = now,
	}

	player:SetAttribute("CarryingEgg", true)
	Remotes.EggCarryState:FireClient(player, true, zone, rarity)
end

local function getPlotIncubatorCenter(plotIndex: number): Vector3?
	local plotFolder = BasePlotService.GetPlotFolder(plotIndex)
	if not plotFolder then
		return nil
	end
	local pad = plotFolder:FindFirstChild("EggIncubatorPad_2") or plotFolder:FindFirstChild("PlotFloor")
	if pad and pad:IsA("BasePart") then
		return pad.Position
	end
	return nil
end

local function registerIncubator(pad: Instance)
	if registeredIncubators[pad] then
		return
	end
	registeredIncubators[pad] = true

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

	prompt.ActionText = "Hatch Stored Egg"
	prompt.ObjectText = "Egg Incubator"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false

	prompt.Triggered:Connect(function(player: Player)
		local plotIndex = BasePlotService.GetPlayerPlotIndex(player)
		if not plotIndex or pad:GetAttribute("PlotIndex") ~= plotIndex or not DataManager.IsLoaded(player) then
			Remotes.ZoneNotice:FireClient(player, "This is not your Base's Incubator!")
			return
		end

		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local padPos: Vector3? = if pad:IsA("BasePart")
			then pad.Position
			elseif pad:IsA("Model") then pad:GetPivot().Position
			else nil
		if not root or not root:IsA("BasePart") or not padPos then
			return
		end
		if (root.Position - padPos).Magnitude > INCUBATOR_PROMPT_DIST then
			return
		end

		local stored = DataManager.GetStoredEggs(player)
		if #stored == 0 then
			Remotes.ZoneNotice:FireClient(player, "No stored eggs! Defeat a Boss to steal an egg.")
			return
		end

		local baseLevel = DataManager.GetBaseLevel(player)
		local tier = BaseUpgradeConfig.GetLevel(baseLevel)
		if DataManager.GetTotalAnimalCount(player) >= tier.MaxAnimals then
			Remotes.ZoneNotice:FireClient(player, "Base Animal cap reached! Upgrade your Base.")
			return
		end

		local popped = DataManager.RemoveStoredEgg(player, 1)
		if not popped then
			return
		end

		local animalData = EggConfig.GetAnimalById(popped.AnimalId)
		if not animalData then
			return
		end

		DataManager.AddAnimal(player, animalData.Id)
		Remotes.EggHatched:FireClient(player, animalData.Name, animalData.Rarity, animalData.DamageMultiplier)
		BasePlotService.BroadcastPlotSync(player)
	end)
end

local function hookPlayer(player: Player)
	player:SetAttribute("CarryingEgg", false)

	local function hookCharacter(character: Model)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			local waited = character:WaitForChild("Humanoid", 5)
			if waited and waited:IsA("Humanoid") then
				humanoid = waited
			end
		end
		if humanoid then
			humanoid.Died:Connect(function()
				shieldStates[player.UserId] = nil
				clearCarriedEgg(player, "You died and dropped the stolen egg!")
			end)
		end
	end

	player.CharacterRemoving:Connect(function()
		shieldStates[player.UserId] = nil
		clearCarriedEgg(player, nil)
	end)

	player.CharacterAdded:Connect(hookCharacter)
	if player.Character then
		task.spawn(hookCharacter, player.Character)
	end
end

function EggCarryService.Init()
	BossController.RegisterEggCarryHandlers(EggCarryService.IsShieldActive, EggCarryService.TriggerBossRoulette)

	for _, pad in ipairs(CollectionService:GetTagged(INCUBATOR_TAG)) do
		registerIncubator(pad)
	end
	CollectionService:GetInstanceAddedSignal(INCUBATOR_TAG):Connect(registerIncubator)

	Remotes.EggRouletteSkip.OnServerEvent:Connect(function(player: Player)
		local shield = shieldStates[player.UserId]
		if shield and os.clock() >= shield.graceUntil then
			shieldStates[player.UserId] = nil
		end
	end)

	Players.PlayerAdded:Connect(hookPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		shieldStates[player.UserId] = nil
		lastFullWarn[player.UserId] = nil
		clearCarriedEgg(player, nil)
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end

	task.spawn(function()
		while true do
			task.wait(DISPLACEMENT_SAMPLE_INTERVAL)
			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				local userId = player.UserId
				local state = carriedEggs[userId]
				if not state then
					continue
				end

				local character = player.Character
				local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
				local hum = if character then character:FindFirstChildOfClass("Humanoid") else nil
				if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then
					clearCarriedEgg(player, nil)
					continue
				end

				local dt = math.max(0.1, now - state.lastSampleTime)
				local horizDelta = Vector3.new(
					root.Position.X - state.lastSamplePos.X,
					0,
					root.Position.Z - state.lastSamplePos.Z
				).Magnitude
				local maxAllowed = (CombatMath.getDashSpeedFromStat(DataManager.GetSpeed(player)) * 1.45) * dt + 32

				state.lastSamplePos = root.Position
				state.lastSampleTime = now

				if horizDelta > maxAllowed then
					clearCarriedEgg(player, "Dropped egg due to abnormal movement!")
					continue
				end

				local plotIndex = BasePlotService.GetPlayerPlotIndex(player)
				if plotIndex then
					local center = getPlotIncubatorCenter(plotIndex)
					if center and (root.Position - center).Magnitude <= DEPOSIT_RADIUS then
						local stored = DataManager.GetStoredEggs(player)
						if #stored < MAX_STORED_EGGS then
							local ok = DataManager.AddStoredEgg(player, {
								EggId = state.eggId,
								Rarity = state.rarity,
								AnimalId = state.animalData.Id,
							})
							if ok then
								clearCarriedEgg(
									player,
									string.format(
										"Deposited %s %s into Base Incubator!",
										state.rarity,
										state.animalData.EggDisplayName
									)
								)
								BasePlotService.BroadcastPlotSync(player)
							end
						else
							if (now - (lastFullWarn[userId] or 0)) >= FULL_WARN_COOLDOWN then
								lastFullWarn[userId] = now
								Remotes.ZoneNotice:FireClient(
									player,
									"Base Incubator is full (6/6)! Hatch an egg first."
								)
							end
						end
					end
				end
			end
		end
	end)
end

return EggCarryService
