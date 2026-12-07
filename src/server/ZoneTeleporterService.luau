--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local BOSS_SPAWN_TAG = "BossSpawn"
local ZONE_GATE_TAG = "ZoneGate"
local TELEPORT_COOLDOWN = 1.5
local MIN_ZONE = 0
local MAX_ZONE = 21

local ZoneTeleporterService = {}
local lastTeleportTime: { [number]: number } = {}

local function getZoneAttribute(instance: Instance): number?
	local zoneNumber = instance:GetAttribute("ZoneNumber")
	if type(zoneNumber) == "number" then
		return zoneNumber
	end
	local zone = instance:GetAttribute("Zone")
	if type(zone) == "number" then
		return zone
	end
	return nil
end

local function getInstanceBounds(instance: Instance): (CFrame?, Vector3?)
	if instance:IsA("BasePart") then
		return instance.CFrame, instance.Size
	elseif instance:IsA("Model") then
		local cf, size = instance:GetBoundingBox()
		if size.Magnitude > 0 then
			return cf, size
		end
		if instance.PrimaryPart then
			return instance.PrimaryPart.CFrame, instance.PrimaryPart.Size
		end
	end
	return nil, nil
end

local function findTaggedBoundsByZone(tag: string, targetZone: number): (CFrame?, Vector3?)
	for _, instance in ipairs(CollectionService:GetTagged(tag)) do
		if getZoneAttribute(instance) == targetZone then
			local cf, size = getInstanceBounds(instance)
			if cf and size then
				return cf, size
			end
		end
	end
	return nil, nil
end

local function resolveStarterBaseCFrame(): CFrame
	local spawnLoc = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawnLoc then
		return spawnLoc.CFrame * CFrame.new(0, (spawnLoc.Size.Y * 0.5) + 3.5, 0)
	end

	for _, tag in ipairs({ "BaseUpgradePad", "GunShop", "Treadmill" }) do
		for _, instance in ipairs(CollectionService:GetTagged(tag)) do
			local cf, size = getInstanceBounds(instance)
			if cf and size then
				return cf * CFrame.new(0, (size.Y * 0.5) + 3.5, 0)
			end
		end
	end

	return CFrame.new(0, 6, 0)
end

local function resolveDestinationCFrame(targetZone: number): CFrame?
	if targetZone == 0 then
		return resolveStarterBaseCFrame()
	end

	local gateCF, gateSize = findTaggedBoundsByZone(ZONE_GATE_TAG, targetZone)
	if gateCF and gateSize then
		return gateCF * CFrame.new(0, -(gateSize.Y * 0.5) + 3.5, -8)
	end

	local spawnCF, spawnSize = findTaggedBoundsByZone(BOSS_SPAWN_TAG, targetZone)
	if spawnCF and spawnSize then
		return spawnCF * CFrame.new(0, (spawnSize.Y * 0.5) + 3.5, 16)
	end

	return nil
end

local function onTeleportToZone(player: Player, rawZone: unknown)
	if
		type(rawZone) ~= "number"
		or rawZone < MIN_ZONE
		or rawZone > MAX_ZONE
		or math.floor(rawZone) ~= rawZone
	then
		return
	end
	if player:GetAttribute("DataLoaded") ~= true then
		return
	end

	local now = os.clock()
	local prev = lastTeleportTime[player.UserId]
	if prev and (now - prev) < TELEPORT_COOLDOWN then
		return
	end

	local targetZone = rawZone
	if targetZone >= 1 and DataManager.GetUnlockedZone(player) < targetZone then
		Remotes.ZoneNotice:FireClient(
			player,
			string.format("Zone %d Locked! Defeat Zone %d Boss first.", targetZone, math.max(1, targetZone - 1))
		)
		return
	end

	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end

	local destination = resolveDestinationCFrame(targetZone)
	if not destination then
		Remotes.ZoneNotice:FireClient(player, string.format("Zone %d destination unavailable.", targetZone))
		return
	end

	lastTeleportTime[player.UserId] = now
	humanoid.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = destination
end

function ZoneTeleporterService.Init()
	Remotes.TeleportToZone.OnServerEvent:Connect(onTeleportToZone)

	Players.PlayerRemoving:Connect(function(player: Player)
		lastTeleportTime[player.UserId] = nil
	end)
end

return ZoneTeleporterService
