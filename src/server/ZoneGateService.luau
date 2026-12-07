--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local ZONE_GATE_TAG = "ZoneGate"
local NOTICE_COOLDOWN = 1.5

local ZoneGateService = {}
local registeredGates: { [BasePart]: boolean } = {}
local lastNoticeTime: { [number]: number } = {}

local function registerGate(instance: Instance)
	if not instance:IsA("BasePart") or registeredGates[instance] then
		return
	end
	registeredGates[instance] = true

	instance.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		if not character or not character:IsA("Model") then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end

		local zoneAttr = instance:GetAttribute("ZoneNumber")
		local requiredZone = if type(zoneAttr) == "number" then zoneAttr else 2

		if DataManager.GetUnlockedZone(player) < requiredZone then
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				root.CFrame = instance.CFrame * CFrame.new(0, 2, 8)
			end

			local now = os.clock()
			local prev = lastNoticeTime[player.UserId] or 0
			if (now - prev) >= NOTICE_COOLDOWN then
				lastNoticeTime[player.UserId] = now
				Remotes.ZoneNotice:FireClient(
					player,
					string.format("Zone %d Locked! Defeat Zone %d Boss first.", requiredZone, math.max(1, requiredZone - 1))
				)
			end
		end
	end)
end

function ZoneGateService.Init()
	for _, gate in ipairs(CollectionService:GetTagged(ZONE_GATE_TAG)) do
		registerGate(gate)
	end

	CollectionService:GetInstanceAddedSignal(ZONE_GATE_TAG):Connect(registerGate)

	Players.PlayerRemoving:Connect(function(player: Player)
		lastNoticeTime[player.UserId] = nil
	end)
end

return ZoneGateService
