--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local CombatMath = require(Shared:WaitForChild("CombatMath"))
local GunConfig = require(Shared:WaitForChild("Config"):WaitForChild("GunConfig"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local BossController = require(script.Parent:WaitForChild("BossController"))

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
	local gunData = GunConfig[gunId]
	if not gunData then
		return
	end
	local state = getOrCreateState(player)
	local ammo = getAmmo(state, gunId, gunData.MagazineSize)
	Remotes.GunState:FireClient(player, gunId, ammo, gunData.MagazineSize, state.isReloading)
end

local function getEquippedGun(player: Player): (Tool?, string?, any?)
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
	local gunData = GunConfig[gunIdAttr]
	if not gunData then
		return nil, nil, nil
	end
	return tool, gunIdAttr, gunData
end

local function createGunTool(gunId: string, gunData: any): Tool
	local tool = Instance.new("Tool")
	tool.Name = gunId
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("GunId", gunId)

	local gunColor: Color3 = if typeof(gunData) == "table" and typeof(gunData.GunColor) == "Color3"
		then gunData.GunColor
		else Color3.fromRGB(45, 45, 52)
	local barrelColor = gunColor:Lerp(Color3.fromRGB(255, 255, 255), 0.18)

	local lowerId = string.lower(gunId)
	local lowerName = if typeof(gunData) == "table" and type(gunData.Name) == "string"
		then string.lower(gunData.Name)
		else ""
	local isLongGun = string.find(lowerId, "carbine", 1, true) ~= nil
		or string.find(lowerId, "railgun", 1, true) ~= nil
		or string.find(lowerId, "rifle", 1, true) ~= nil
		or string.find(lowerName, "carbine", 1, true) ~= nil
		or string.find(lowerName, "railgun", 1, true) ~= nil
		or string.find(lowerName, "rifle", 1, true) ~= nil

	local barrelLength = if isLongGun then 1.35 else 0.7
	local barrelOffsetZ = if isLongGun then -1.05 else -0.75

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.35, 0.75, 1.2)
	handle.Color = gunColor
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local barrel = Instance.new("Part")
	barrel.Name = "Barrel"
	barrel.Size = Vector3.new(0.25, 0.25, barrelLength)
	barrel.Color = barrelColor
	barrel.Material = Enum.Material.Metal
	barrel.CanCollide = false
	barrel.Massless = true
	barrel.CFrame = handle.CFrame * CFrame.new(0, 0.2, barrelOffsetZ)
	barrel.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = barrel
	weld.Parent = handle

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
	local targetGunId = if GunConfig[gunId] then gunId else STARTER_GUN_ID
	local gunData = GunConfig[targetGunId]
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
	local refPart = if head and head:IsA("BasePart")
		then head
		elseif root and root:IsA("BasePart") then root
		else nil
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

	state.lastFireTime = now
	ammo -= 1
	state.ammoByGun[gunId] = ammo
	syncGunState(player, gunId)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }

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
				local petDamageMult = (player:GetAttribute("PetDamageMultiplier") :: number?) or 1.0
				local dmg = CombatMath.calculateGunDamage(
					gunData.Damage,
					DataManager.GetPower(player),
					isHeadshot,
					gunData.HeadshotMultiplier,
					petDamageMult
				)
				humanoid:TakeDamage(dmg)
				BossController.RecordDamage(bossModel, player, dmg)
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
	while player.Parent and player:GetAttribute("DataLoaded") ~= true and os.clock() < deadline do
		task.wait(0.05)
	end
	if not player.Parent then
		return
	end

	player.CharacterAdded:Connect(function()
		local state = getOrCreateState(player)
		state.isReloading = false
		state.reloadToken += 1
		local currentGun = DataManager.GetEquippedGun(player)
		task.defer(WeaponService.EquipPlayerGun, player, currentGun)
	end)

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
