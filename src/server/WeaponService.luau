--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local CombatMath = require(Shared:WaitForChild("CombatMath"))
local GunConfig = require(Shared:WaitForChild("Config"):WaitForChild("GunConfig"))
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry"))
local StudModelFactory = require(Shared:WaitForChild("StudModelFactory"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local BossController = require(script.Parent:WaitForChild("BossController"))
local EggCarryService = require(script.Parent:WaitForChild("EggCarryService"))

local STARTER_GUN_ID = "StarterPistol"
local BOSS_TAG = "Boss"
local MAX_ORIGIN_DISTANCE = 32

type PlayerWeaponState = {
	ammoByGun: { [string]: number },
	isReloading: boolean,
	lastFireTime: number,
	reloadToken: number,
}

local WeaponService = {}
local playerStates: { [number]: PlayerWeaponState } = {}

local function getOrCreateState(player: Player): PlayerWeaponState
	local state = playerStates[player.UserId]
	if not state then
		state = {
			ammoByGun = {},
			isReloading = false,
			lastFireTime = 0,
			reloadToken = 0,
		}
		playerStates[player.UserId] = state
	end
	return state
end

local function getAmmo(state: PlayerWeaponState, gunId: string, magazineSize: number): number
	local current = state.ammoByGun[gunId]
	if current == nil then
		current = magazineSize
		state.ammoByGun[gunId] = current
	end
	return current
end

local function syncGunState(player: Player, gunId: string)
	local gunData = GunConfig.GetGun(gunId)
	if not gunData then
		return
	end
	local state = getOrCreateState(player)
	local ammo = getAmmo(state, gunId, gunData.MagazineSize)
	Remotes.GunState:FireClient(player, gunId, ammo, gunData.MagazineSize, state.isReloading)
end

local function getEquippedGun(player: Player): (Tool?, string?, GunConfig.GunData?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool then
		return nil, nil, nil
	end
	local gunIdAttr = tool:GetAttribute("GunId")
	if type(gunIdAttr) ~= "string" then
		return nil, nil, nil
	end
	local gunData = GunConfig.GetGun(gunIdAttr)
	if not gunData then
		return nil, nil, nil
	end
	return tool, gunIdAttr, gunData
end

local function addToolPart(
	tool: Tool,
	handle: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = handle.CFrame * offset
	part.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = handle
end

local function createGunTool(gunId: string, gunData: GunConfig.GunData): Tool
	local tool = Instance.new("Tool")
	tool.Name = gunId
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("GunId", gunId)

	local assetModel = AssetRegistry.CloneGunAsset(gunId)
	if assetModel and assetModel.PrimaryPart then
		local primary = assetModel.PrimaryPart
		primary.Name = "Handle"
		primary.Anchored = false
		primary.CanCollide = false
		primary.CanQuery = false
		primary.CanTouch = false
		primary.Massless = true
		primary.Parent = tool

		for _, desc in ipairs(assetModel:GetDescendants()) do
			if desc:IsA("BasePart") and desc ~= primary then
				desc.Anchored = false
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
				desc.Massless = true
				desc.Parent = tool

				local weld = Instance.new("WeldConstraint")
				weld.Part0 = primary
				weld.Part1 = desc
				weld.Parent = primary
			end
		end
		assetModel:Destroy()
		return tool
	elseif assetModel then
		assetModel:Destroy()
	end

	local bodyColor = gunData.BodyColor
	local accentColor = gunData.AccentColor
	local style = gunData.ModelStyle

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.32, 0.72, 0.42)
	handle.Color = bodyColor
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool

	if style == "Pistol" then
		addToolPart(
			tool,
			handle,
			"Slide",
			Vector3.new(0.3, 0.28, 1.05),
			CFrame.new(0, 0.35, -0.3),
			bodyColor,
			Enum.Material.Metal
		)
		addToolPart(
			tool,
			handle,
			"Accent",
			Vector3.new(0.32, 0.1, 0.45),
			CFrame.new(0, 0.35, -0.6),
			accentColor,
			Enum.Material.Neon
		)
	elseif style == "SMG" then
		addToolPart(
			tool,
			handle,
			"Receiver",
			Vector3.new(0.36, 0.38, 1.35),
			CFrame.new(0, 0.35, -0.35),
			bodyColor,
			Enum.Material.Metal
		)
		addToolPart(
			tool,
			handle,
			"Mag",
			Vector3.new(0.22, 0.7, 0.24),
			CFrame.new(0, -0.1, -0.55),
			accentColor,
			Enum.Material.SmoothPlastic
		)
		addToolPart(
			tool,
			handle,
			"Barrel",
			Vector3.new(0.2, 0.2, 0.6),
			CFrame.new(0, 0.36, -1.2),
			accentColor,
			Enum.Material.Neon
		)
	elseif style == "Shotgun" then
		addToolPart(
			tool,
			handle,
			"Receiver",
			Vector3.new(0.38, 0.4, 1.5),
			CFrame.new(0, 0.34, -0.35),
			bodyColor,
			Enum.Material.Metal
		)
		addToolPart(
			tool,
			handle,
			"Stock",
			Vector3.new(0.32, 0.42, 0.8),
			CFrame.new(0, 0.22, 0.65),
			bodyColor,
			Enum.Material.WoodPlanks
		)
		addToolPart(
			tool,
			handle,
			"Pump",
			Vector3.new(0.34, 0.28, 0.75),
			CFrame.new(0, 0.22, -1.1),
			accentColor,
			Enum.Material.SmoothPlastic
		)
	elseif style == "Railgun" or style == "Cannon" then
		addToolPart(
			tool,
			handle,
			"Chassis",
			Vector3.new(0.46, 0.48, 1.9),
			CFrame.new(0, 0.38, -0.55),
			bodyColor,
			Enum.Material.Metal
		)
		addToolPart(
			tool,
			handle,
			"Core",
			Vector3.new(0.5, 0.2, 1.3),
			CFrame.new(0, 0.4, -0.8),
			accentColor,
			Enum.Material.Neon
		)
		addToolPart(
			tool,
			handle,
			"Stock",
			Vector3.new(0.36, 0.48, 0.85),
			CFrame.new(0, 0.26, 0.65),
			bodyColor,
			Enum.Material.Metal
		)
	else
		-- Default Rifle
		addToolPart(
			tool,
			handle,
			"Receiver",
			Vector3.new(0.36, 0.4, 1.65),
			CFrame.new(0, 0.36, -0.45),
			bodyColor,
			Enum.Material.Metal
		)
		addToolPart(
			tool,
			handle,
			"Stock",
			Vector3.new(0.3, 0.42, 0.75),
			CFrame.new(0, 0.24, 0.6),
			bodyColor,
			Enum.Material.SmoothPlastic
		)
		addToolPart(
			tool,
			handle,
			"Accent",
			Vector3.new(0.38, 0.14, 0.9),
			CFrame.new(0, 0.38, -0.85),
			accentColor,
			Enum.Material.Neon
		)
	end

	return tool
end

local function removeExistingGunTools(container: Instance?)
	if not container then
		return
	end
	for _, child in ipairs(container:GetChildren()) do
		if child:IsA("Tool") and child:GetAttribute("GunId") ~= nil then
			child:Destroy()
		end
	end
end

function WeaponService.EquipPlayerGun(player: Player, gunId: string)
	local targetGunId = if GunConfig.GetGun(gunId) then gunId else STARTER_GUN_ID
	local gunData = GunConfig.GetGun(targetGunId)
	if not gunData then
		return
	end

	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		backpack = player:WaitForChild("Backpack", 5) :: Backpack?
	end
	if not backpack or not player.Parent then
		return
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		humanoid:UnequipTools()
	end
	removeExistingGunTools(character)
	removeExistingGunTools(backpack)

	local tool = createGunTool(targetGunId, gunData)
	tool.Equipped:Connect(function()
		syncGunState(player, targetGunId)
	end)
	tool.Parent = backpack

	local state = getOrCreateState(player)
	state.isReloading = false
	state.reloadToken += 1
	if state.ammoByGun[targetGunId] == nil then
		state.ammoByGun[targetGunId] = gunData.MagazineSize
	end
	syncGunState(player, targetGunId)

	if humanoid and humanoid.Health > 0 then
		humanoid:EquipTool(tool)
	end
end

local function findBossModel(hitInstance: Instance): Model?
	local current: Instance? = hitInstance
	while current and current ~= workspace do
		if current:IsA("Model") and CollectionService:HasTag(current, BOSS_TAG) then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function onGunFire(
	player: Player,
	origin: Vector3,
	direction: Vector3,
	_hitPart: BasePart?,
	_hitPosition: Vector3?
)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return
	end
	if direction.Magnitude <= 0.001 then
		return
	end

	local character = player.Character
	if not character then
		return
	end
	local head = character:FindFirstChild("Head")
	local root = character:FindFirstChild("HumanoidRootPart")
	local refPart = if head and head:IsA("BasePart") then head elseif root and root:IsA("BasePart") then root else nil
	if not refPart or (origin - refPart.Position).Magnitude > MAX_ORIGIN_DISTANCE then
		return
	end

	local _, gunId, gunData = getEquippedGun(player)
	if not gunId or not gunData then
		return
	end

	local state = getOrCreateState(player)
	if state.isReloading then
		return
	end

	local ammo = getAmmo(state, gunId, gunData.MagazineSize)
	if ammo <= 0 then
		syncGunState(player, gunId)
		return
	end

	local now = os.clock()
	if (now - state.lastFireTime) < (gunData.FireRate * 0.85) then
		return
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }

	local headToOrigin = origin - refPart.Position
	if headToOrigin.Magnitude > 0.5 then
		local losBlock = workspace:Raycast(refPart.Position, headToOrigin, rayParams)
		if losBlock then
			return
		end
	end

	state.lastFireTime = now
	ammo -= 1
	state.ammoByGun[gunId] = ammo
	syncGunState(player, gunId)

	EggCarryService.OnPlayerOffensiveAction(player)

	local unitDir = direction.Unit
	local rayResult = workspace:Raycast(origin, unitDir * gunData.Range, rayParams)
	local endPos = if rayResult then rayResult.Position else origin + unitDir * gunData.Range
	local isHeadshot = false

	if rayResult then
		local bossModel = findBossModel(rayResult.Instance)
		if bossModel then
			local humanoid = bossModel:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				isHeadshot = rayResult.Instance.Name == "Head"
				local animalMult = DataManager.GetBestAnimalDamageMultiplier(player)
				local dmg =
					CombatMath.calculateGunDamage(gunData.Damage, animalMult, isHeadshot, gunData.HeadshotMultiplier)
				local appliedDmg = math.min(dmg, humanoid.Health)
				humanoid:TakeDamage(dmg)
				BossController.RecordDamage(bossModel, player, appliedDmg)
				Remotes.HitConfirm:FireClient(player, dmg, isHeadshot, humanoid.Health <= 0)
			end
		end
	end

	Remotes.GunVfx:FireAllClients(player, origin, endPos, isHeadshot, gunId)
end

local function onGunReload(player: Player)
	local _, gunId, gunData = getEquippedGun(player)
	if not gunId or not gunData then
		return
	end

	local state = getOrCreateState(player)
	if state.isReloading then
		return
	end

	local ammo = getAmmo(state, gunId, gunData.MagazineSize)
	if ammo >= gunData.MagazineSize then
		return
	end

	state.isReloading = true
	state.reloadToken += 1
	local token = state.reloadToken

	Remotes.GunState:FireClient(player, gunId, ammo, gunData.MagazineSize, true)

	task.delay(gunData.ReloadTime, function()
		local currentState = playerStates[player.UserId]
		if not player.Parent or not currentState or currentState.reloadToken ~= token then
			return
		end
		currentState.ammoByGun[gunId] = gunData.MagazineSize
		currentState.isReloading = false
		Remotes.GunState:FireClient(player, gunId, gunData.MagazineSize, gunData.MagazineSize, false)
	end)
end

local function setupPlayer(player: Player)
	getOrCreateState(player)

	local deadline = os.clock() + 5
	while player.Parent and not DataManager.IsLoaded(player) and os.clock() < deadline do
		task.wait(0.05)
	end
	if not player.Parent then
		return
	end

	player.CharacterAdded:Connect(function(character: Model)
		local state = getOrCreateState(player)
		state.isReloading = false
		state.reloadToken += 1
		task.defer(StudModelFactory.BuildPlayerTacticalGear, character)
		local currentGun = DataManager.GetEquippedGun(player)
		task.defer(WeaponService.EquipPlayerGun, player, currentGun)
	end)

	if player.Character then
		task.defer(StudModelFactory.BuildPlayerTacticalGear, player.Character)
	end

	local equippedGun = DataManager.GetEquippedGun(player)
	WeaponService.EquipPlayerGun(player, equippedGun)
	Remotes.GunInventorySync:FireClient(player, DataManager.GetOwnedGuns(player), equippedGun)
end

function WeaponService.Init()
	Remotes.GunFire.OnServerEvent:Connect(onGunFire)
	Remotes.GunReload.OnServerEvent:Connect(onGunReload)

	Players.PlayerAdded:Connect(setupPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		local state = playerStates[player.UserId]
		if state then
			state.reloadToken += 1
		end
		playerStates[player.UserId] = nil
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(setupPlayer, player)
	end
end

return WeaponService
