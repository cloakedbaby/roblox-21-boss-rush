--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TreadmillConfig = require(Shared:WaitForChild("Config"):WaitForChild("TreadmillConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local TreadmillService = {}

local function processTreadmill(pad: BasePart)
	local tierAttr = pad:GetAttribute("Tier")
	local tierIndex = if type(tierAttr) == "number" then tierAttr else 1
	local tierData = TreadmillConfig.Tiers[tierIndex] or TreadmillConfig.Tiers[1]

	-- 트레드밀 패드 바로 위 공간(높이 6 스터드) 검사
	local detectionCFrame = pad.CFrame * CFrame.new(0, (pad.Size.Y * 0.5) + 3, 0)
	local detectionSize = Vector3.new(pad.Size.X, 6, pad.Size.Z)
	local partsInBox = workspace:GetPartBoundsInBox(detectionCFrame, detectionSize)

	-- 한 틱에 동일 플레이어 중복 지급 방지
	local rewardedPlayers: { [Player]: boolean } = {}

	for _, part in ipairs(partsInBox) do
		local character = part.Parent
		if not character then
			continue
		end

		local player = Players:GetPlayerFromCharacter(character)
		if player and not rewardedPlayers[player] then
			rewardedPlayers[player] = true

			if DataManager.GetPower(player) >= tierData.RequiredPower then
				local powerAttr = player:GetAttribute("BasePowerMultiplier")
				local basePowerMult = if type(powerAttr) == "number" and powerAttr > 0 then powerAttr else 1.0
				local coinAttr = player:GetAttribute("BaseCoinMultiplier")
				local baseCoinMult = if type(coinAttr) == "number" and coinAttr > 0 then coinAttr else 1.0

				DataManager.AddPower(player, math.floor(tierData.PowerPerTick * basePowerMult))
				DataManager.AddCoins(player, math.floor(tierData.CoinsPerTick * baseCoinMult))
			end
		end
	end
end

function TreadmillService.Init()
	task.spawn(function()
		while true do
			task.wait(TreadmillConfig.TickInterval)

			local treadmills = CollectionService:GetTagged(TreadmillConfig.TagName)
			for _, instance in ipairs(treadmills) do
				if instance:IsA("BasePart") then
					processTreadmill(instance)
				end
			end
		end
	end)
end

return TreadmillService
