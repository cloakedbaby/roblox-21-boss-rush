--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type RemotesTable = {
	GunFire: RemoteEvent,
	GunReload: RemoteEvent,
	GunVfx: UnreliableRemoteEvent,
	HitConfirm: RemoteEvent,
	GunState: RemoteEvent,
	EggHatched: RemoteEvent,
	RevealBoss: RemoteEvent,
	BossSlamVfx: RemoteEvent,
	ZoneNotice: RemoteEvent,
	BuyOrEquipGun: RemoteEvent,
	GunInventorySync: RemoteEvent,
	OpenGunShop: RemoteEvent,
	RequestBaseUpgrade: RemoteEvent,
	TeleportToZone: RemoteEvent,
	UpgradeTreadmill: RemoteEvent,
	CollectBaseCash: RemoteEvent,
	EggRouletteStart: RemoteEvent,
	EggRouletteSkip: RemoteEvent,
	EggCarryState: RemoteEvent,
	PlotAnimalsSync: RemoteEvent,
	BossCreditSync: RemoteEvent,
	GuardDangerCue: RemoteEvent,
}

local RELIABLE_REMOTE_NAMES = {
	"GunFire",
	"GunReload",
	"HitConfirm",
	"GunState",
	"EggHatched",
	"RevealBoss",
	"BossSlamVfx",
	"ZoneNotice",
	"BuyOrEquipGun",
	"GunInventorySync",
	"OpenGunShop",
	"RequestBaseUpgrade",
	"TeleportToZone",
	"UpgradeTreadmill",
	"CollectBaseCash",
	"EggRouletteStart",
	"EggRouletteSkip",
	"EggCarryState",
	"PlotAnimalsSync",
	"BossCreditSync",
	"GuardDangerCue",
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
		if existing then
			existing:Destroy()
		end
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		return remote
	end

	return folder:WaitForChild(name) :: RemoteEvent
end

local function getOrCreateUnreliableRemoteEvent(folder: Folder, name: string): UnreliableRemoteEvent
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("UnreliableRemoteEvent") then
		return existing
	end

	if RunService:IsServer() then
		if existing then
			existing:Destroy()
		end
		local remote = Instance.new("UnreliableRemoteEvent")
		remote.Name = name
		remote.Parent = folder
		return remote
	end

	return folder:WaitForChild(name) :: UnreliableRemoteEvent
end

local remotesFolder = getOrCreateRemotesFolder()
local remotesMap: { [string]: RemoteEvent } = {}
for _, remoteName in RELIABLE_REMOTE_NAMES do
	remotesMap[remoteName] = getOrCreateRemoteEvent(remotesFolder, remoteName)
end

local gunVfxRemote = getOrCreateUnreliableRemoteEvent(remotesFolder, "GunVfx")

local Remotes: RemotesTable = {
	GunFire = remotesMap.GunFire,
	GunReload = remotesMap.GunReload,
	GunVfx = gunVfxRemote,
	HitConfirm = remotesMap.HitConfirm,
	GunState = remotesMap.GunState,
	EggHatched = remotesMap.EggHatched,
	RevealBoss = remotesMap.RevealBoss,
	BossSlamVfx = remotesMap.BossSlamVfx,
	ZoneNotice = remotesMap.ZoneNotice,
	BuyOrEquipGun = remotesMap.BuyOrEquipGun,
	GunInventorySync = remotesMap.GunInventorySync,
	OpenGunShop = remotesMap.OpenGunShop,
	RequestBaseUpgrade = remotesMap.RequestBaseUpgrade,
	TeleportToZone = remotesMap.TeleportToZone,
	UpgradeTreadmill = remotesMap.UpgradeTreadmill,
	CollectBaseCash = remotesMap.CollectBaseCash,
	EggRouletteStart = remotesMap.EggRouletteStart,
	EggRouletteSkip = remotesMap.EggRouletteSkip,
	EggCarryState = remotesMap.EggCarryState,
	PlotAnimalsSync = remotesMap.PlotAnimalsSync,
	BossCreditSync = remotesMap.BossCreditSync,
	GuardDangerCue = remotesMap.GuardDangerCue,
}

return Remotes
