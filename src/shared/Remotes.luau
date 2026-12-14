--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type RemotesTable = {
	GunFire: RemoteEvent,
	GunReload: RemoteEvent,
	GunVfx: RemoteEvent,
	HitConfirm: RemoteEvent,
	GunState: RemoteEvent,
	BuyOrEquipGun: RemoteEvent,
	GunInventorySync: RemoteEvent,
	OpenGunShop: RemoteEvent,
	HatchEgg: RemoteEvent,
	EggHatched: RemoteEvent,
	RevealBoss: RemoteEvent,
	ZoneNotice: RemoteEvent,
	RequestBaseUpgrade: RemoteEvent,
	TeleportToZone: RemoteEvent,
	BossSlamVfx: RemoteEvent,
}

local REMOTE_NAMES = {
	"GunFire",
	"GunReload",
	"GunVfx",
	"HitConfirm",
	"GunState",
	"BuyOrEquipGun",
	"GunInventorySync",
	"OpenGunShop",
	"HatchEgg",
	"EggHatched",
	"RevealBoss",
	"ZoneNotice",
	"RequestBaseUpgrade",
	"TeleportToZone",
	"BossSlamVfx",
}

local function getOrCreateRemotesFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		return existing
	end

	if RunService:IsServer() then
		local folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
		return folder
	end

	return ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

local function getOrCreateRemoteEvent(folder: Folder, name: string): RemoteEvent
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end

	if RunService:IsServer() then
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		return remote
	end

	return folder:WaitForChild(name) :: RemoteEvent
end

local remotesFolder = getOrCreateRemotesFolder()
local remotesMap: { [string]: RemoteEvent } = {}
for _, remoteName in REMOTE_NAMES do
	remotesMap[remoteName] = getOrCreateRemoteEvent(remotesFolder, remoteName)
end

local Remotes: RemotesTable = {
	GunFire = remotesMap.GunFire,
	GunReload = remotesMap.GunReload,
	GunVfx = remotesMap.GunVfx,
	HitConfirm = remotesMap.HitConfirm,
	GunState = remotesMap.GunState,
	BuyOrEquipGun = remotesMap.BuyOrEquipGun,
	GunInventorySync = remotesMap.GunInventorySync,
	OpenGunShop = remotesMap.OpenGunShop,
	HatchEgg = remotesMap.HatchEgg,
	EggHatched = remotesMap.EggHatched,
	RevealBoss = remotesMap.RevealBoss,
	ZoneNotice = remotesMap.ZoneNotice,
	RequestBaseUpgrade = remotesMap.RequestBaseUpgrade,
	TeleportToZone = remotesMap.TeleportToZone,
	BossSlamVfx = remotesMap.BossSlamVfx,
}

return Remotes
