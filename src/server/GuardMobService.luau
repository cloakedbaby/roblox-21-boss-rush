--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local ZoneConfig = require(Shared:WaitForChild("Config"):WaitForChild("ZoneConfig"))
local StudModelFactory = require(Shared:WaitForChild("StudModelFactory"))
local BossController = require(script.Parent:WaitForChild("BossController"))

local SAFE_LINE_Z = -65
local ZONE_WIDTH = 80
local ZONE_LENGTH = 80
local MAX_GUARD_ZONE = 20
local TICK_RATE = 0.15
local HIBERNATE_SLEEP = 1.0
local HIBERNATE_RANGE = 140
local CONTACT_RANGE = 5.5
local HIT_COOLDOWN = 1.2
local DANGER_CUE_RANGE = 25
local DANGER_CUE_COOLDOWN = 0.4

local GuardMobService = {}
local lastHitTime: { [number]: number } = {}
local lastCueTime: { [number]: number } = {}

local function getOrCreateGuardsFolder(): Folder
	local existing = workspace:FindFirstChild("GuardMobs")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "GuardMobs"
	folder.Parent = workspace
	return folder
end

local function hasAlivePlayerNear(center: Vector3, range: number): boolean
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		if not character then
			continue
		end
		local hum = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and root and root:IsA("BasePart") then
			if (root.Position - center).Magnitude <= range then
				return true
			end
		end
	end
	return false
end

local function runGuardLoop(zone: number, zoneData: ZoneConfig.ZoneData, guardsFolder: Folder)
	local model = StudModelFactory.BuildGuardMobModel(zone, zoneData)
	model.Parent = guardsFolder

	local primary = model.PrimaryPart
	if not primary then
		return
	end

	local zoneZStart = SAFE_LINE_Z - ((zone - 1) * ZONE_LENGTH)
	local zoneZEnd = zoneZStart - ZONE_LENGTH
	local minZ = zoneZEnd + 4
	local maxZ = math.min(zoneZStart - 4, SAFE_LINE_Z - 6)
	local minX = -(ZONE_WIDTH * 0.5) + 4
	local maxX = (ZONE_WIDTH * 0.5) - 4

	local homePos = Vector3.new(0, primary.Position.Y, (minZ + maxZ) * 0.5)
	local currentPos = homePos
	local currentYaw = math.pi
	model:PivotTo(CFrame.new(currentPos) * CFrame.Angles(0, currentYaw, 0))

	local speed = zoneData.GuardMobSpeed

	while model.Parent do
		if not hasAlivePlayerNear(homePos, HIBERNATE_RANGE) then
			task.wait(HIBERNATE_SLEEP)
			continue
		end

		local nearestPlayer: Player? = nil
		local nearestHum: Humanoid? = nil
		local nearestPos: Vector3? = nil
		local bestDist = math.huge

		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			if not character then
				continue
			end
			local hum = character:FindFirstChildOfClass("Humanoid")
			local root = character:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and root and root:IsA("BasePart") then
				local pPos = root.Position
				if pPos.Z >= minZ and pPos.Z <= maxZ and pPos.X >= minX and pPos.X <= maxX then
					local dist = (Vector3.new(pPos.X, currentPos.Y, pPos.Z) - currentPos).Magnitude
					if dist < bestDist then
						bestDist = dist
						nearestPlayer = player
						nearestHum = hum
						nearestPos = pPos
					end
				end
			end
		end

		local now = os.clock()
		local targetPos = if nearestPos then Vector3.new(nearestPos.X, homePos.Y, nearestPos.Z) else homePos
		local toTarget = targetPos - currentPos
		local flatDist = Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude

		if flatDist > 0.25 then
			local step = math.min(flatDist, speed * TICK_RATE)
			local dir = Vector3.new(toTarget.X, 0, toTarget.Z).Unit
			currentPos = Vector3.new(
				math.clamp(currentPos.X + dir.X * step, minX, maxX),
				homePos.Y,
				math.clamp(currentPos.Z + dir.Z * step, minZ, maxZ)
			)
			local targetYaw = math.atan2(-dir.X, -dir.Z)
			currentYaw = targetYaw
		end

		model:PivotTo(CFrame.new(currentPos) * CFrame.Angles(0, currentYaw, 0))

		if nearestPlayer and nearestHum and nearestPos then
			local contactDist = (Vector3.new(nearestPos.X, currentPos.Y, nearestPos.Z) - currentPos).Magnitude
			local userId = nearestPlayer.UserId

			if contactDist <= CONTACT_RANGE and (now - (lastHitTime[userId] or 0)) >= HIT_COOLDOWN then
				lastHitTime[userId] = now
				local dmg = math.ceil(nearestHum.MaxHealth * 0.55)
				BossController.ApplyPlayerDamage(nearestPlayer, dmg)
			end

			if
				contactDist <= DANGER_CUE_RANGE
				and nearestPlayer:GetAttribute("CarryingEgg") == true
				and (now - (lastCueTime[userId] or 0)) >= DANGER_CUE_COOLDOWN
			then
				lastCueTime[userId] = now
				Remotes.GuardDangerCue:FireClient(nearestPlayer, contactDist, zone)
			end
		end

		task.wait(TICK_RATE)
	end
end

function GuardMobService.Init()
	local guardsFolder = getOrCreateGuardsFolder()

	Players.PlayerRemoving:Connect(function(player: Player)
		lastHitTime[player.UserId] = nil
		lastCueTime[player.UserId] = nil
	end)

	for zone = 1, MAX_GUARD_ZONE do
		local zoneData = ZoneConfig[zone]
		if zoneData then
			task.spawn(runGuardLoop, zone, zoneData, guardsFolder)
		end
	end
end

return GuardMobService
