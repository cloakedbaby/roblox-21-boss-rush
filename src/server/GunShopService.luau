--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local GunConfig = require(Shared:WaitForChild("Config"):WaitForChild("GunConfig"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local WeaponService = require(script.Parent:WaitForChild("WeaponService"))

local GUN_SHOP_TAG = "GunShop"

local GunShopService = {}
local registeredShops: { [Instance]: boolean } = {}

local function registerShop(shopInstance: Instance)
	if registeredShops[shopInstance] then
		return
	end
	registeredShops[shopInstance] = true

	local promptTarget: Instance? = if shopInstance:IsA("BasePart")
		then shopInstance
		elseif shopInstance:IsA("Model") then shopInstance.PrimaryPart or shopInstance:FindFirstChildWhichIsA("BasePart")
		else nil
	if not promptTarget then
		return
	end

	local prompt = promptTarget:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Parent = promptTarget
	end

	prompt.ActionText = "Open Gun Shop"
	prompt.ObjectText = "Gun Shop"
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false

	prompt.Triggered:Connect(function(player: Player)
		Remotes.OpenGunShop:FireClient(player)
	end)
end

local function onBuyOrEquipGun(player: Player, gunId: unknown)
	if type(gunId) ~= "string" then
		return
	end
	local gunData = GunConfig[gunId]
	if not gunData then
		return
	end

	if DataManager.HasGun(player, gunId) then
		if DataManager.SetEquippedGun(player, gunId) then
			WeaponService.EquipPlayerGun(player, gunId)
			Remotes.GunInventorySync:FireClient(player, DataManager.GetOwnedGuns(player), gunId)
		end
		return
	end

	if DataManager.GetUnlockedZone(player) < gunData.RequiredZone then
		Remotes.ZoneNotice:FireClient(player, string.format("Requires Zone %d!", gunData.RequiredZone))
		return
	end

	if not DataManager.SpendCoins(player, gunData.CostCoins) then
		Remotes.ZoneNotice:FireClient(player, string.format("Need %d Coins!", gunData.CostCoins))
		return
	end

	DataManager.UnlockGun(player, gunId)
	DataManager.SetEquippedGun(player, gunId)
	WeaponService.EquipPlayerGun(player, gunId)
	Remotes.GunInventorySync:FireClient(player, DataManager.GetOwnedGuns(player), gunId)
	Remotes.ZoneNotice:FireClient(player, string.format("Purchased & Equipped %s!", gunData.Name))
end

function GunShopService.Init()
	Remotes.BuyOrEquipGun.OnServerEvent:Connect(onBuyOrEquipGun)

	for _, shopInstance in ipairs(CollectionService:GetTagged(GUN_SHOP_TAG)) do
		registerShop(shopInstance)
	end

	CollectionService:GetInstanceAddedSignal(GUN_SHOP_TAG):Connect(registerShop)
end

return GunShopService
