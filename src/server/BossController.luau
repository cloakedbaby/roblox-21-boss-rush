--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZoneConfig = require(Shared:WaitForChild("Config"):WaitForChild("ZoneConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local StudModelFactory = require(Shared:WaitForChild("StudModelFactory"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local BOSS_SPAWN_TAG = "BossSpawn"
local BOSS_TAG = "Boss"
local AI_TICK_RATE = 0.2
local PATROL_RADIUS = 12
local PATROL_INTERVAL = 3.5

local BossController = {}

local damageContributors: { [Model]: { [Player]: number } } = {}
local activeSpawns: { [BasePart]: boolean } = {}

local function buildBossRig(
	spawnPart: BasePart,
	zone: number,
	zoneData: ZoneConfig.ZoneData
): (Model, Humanoid, BasePart, StudModelFactory.BossRigMetrics)
	local model, humanoid, hrp, metrics = StudModelFactory.BuildBossModel(zone, zoneData)
	local isInvisible = zoneData.IsInvisible == true

	model:SetAttribute("Zone", zone)
	model:SetAttribute("ZoneNumber", zone)
	model:SetAttribute("IsInvisible", isInvisible)
	model:SetAttribute("BossName", zoneData.BossName)
	model:SetAttribute("HeadTopOffset", metrics.headTopOffset)

	local spawnY = spawnPart.Position.Y + (spawnPart.Size.Y * 0.5) + metrics.rootToFeet
	model:PivotTo(CFrame.new(spawnPart.Position.X, spawnY, spawnPart.Position.Z) * CFrame.Angles(0, math.pi, 0))

	CollectionService:AddTag(model, BOSS_TAG)
	model.Parent = workspace

	local ok, err = pcall(function()
		hrp:SetNetworkOwner(nil)
	end)
	if not ok then
		warn("[BossController] Failed to set server network owner on boss:", err)
	end

	if not isInvisible then
		StudModelFactory.AttachBossHealthBar(model, zone, zoneData.BossName, humanoid, metrics.headTopOffset)
	end

	return model, humanoid, hrp, metrics
end

local function findNearestTarget(originPos: Vector3, aggroRange: number): (Player?, Humanoid?, BasePart?)
	local nearestPlayer: Player? = nil
	local nearestHum: Humanoid? = nil
	local nearestRoot: BasePart? = nil
	local bestDist = aggroRange

	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		if not character then
			continue
		end
		local hum = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and root and root:IsA("BasePart") then
			local dist = (root.Position - originPos).Magnitude
			if dist <= bestDist then
				bestDist = dist
				nearestPlayer = player
				nearestHum = hum
				nearestRoot = root
			end
		end
	end

	return nearestPlayer, nearestHum, nearestRoot
end

local function performTelegraphedSlam(
	model: Model,
	humanoid: Humanoid,
	hrp: BasePart,
	slamRadius: number,
	slamDamage: number,
	telegraphTime: number,
	metrics: StudModelFactory.BossRigMetrics,
	isInvisible: boolean
)
	local groundPos = Vector3.new(hrp.Position.X, hrp.Position.Y - metrics.rootToFeet + 0.15, hrp.Position.Z)
	local startDiameter = math.min(math.max(2, slamRadius * 2 - 2), math.max(2, metrics.bodyHalfExtent * 2))

	local ring: Part? = nil
	if isInvisible then
		for _, player in ipairs(Players:GetPlayers()) do
			if DataManager.HasRevealPass(player) == true then
				Remotes.BossSlamVfx:FireClient(player, groundPos, slamRadius, telegraphTime, startDiameter)
			end
		end
	else
		local telegraphRing = Instance.new("Part")
		telegraphRing.Name = "BossSlamTelegraph"
		telegraphRing.Shape = Enum.PartType.Cylinder
		telegraphRing.Anchored = true
		telegraphRing.CanCollide = false
		telegraphRing.CanQuery = false
		telegraphRing.Material = Enum.Material.Neon
		telegraphRing.Color = Color3.fromRGB(255, 45, 45)
		telegraphRing.Transparency = 0.55
		telegraphRing.Size = Vector3.new(0.25, startDiameter, startDiameter)
		telegraphRing.CFrame = CFrame.new(groundPos) * CFrame.Angles(0, 0, math.rad(90))
		telegraphRing.Parent = workspace
		ring = telegraphRing

		local targetSize = Vector3.new(0.25, slamRadius * 2, slamRadius * 2)
		local tween = TweenService:Create(
			telegraphRing,
			TweenInfo.new(telegraphTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = targetSize, Transparency = 0.35 }
		)
		tween:Play()
	end

	task.delay(telegraphTime, function()
		if ring and ring.Parent then
			ring:Destroy()
		end
		if not model.Parent or humanoid.Health <= 0 then
			return
		end

		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			if not character then
				continue
			end
			local pHum = character:FindFirstChildOfClass("Humanoid")
			local pRoot = character:FindFirstChild("HumanoidRootPart")
			if pHum and pHum.Health > 0 and pRoot and pRoot:IsA("BasePart") then
				local flatOffset = Vector3.new(pRoot.Position.X - groundPos.X, 0, pRoot.Position.Z - groundPos.Z)
				if flatOffset.Magnitude <= slamRadius and math.abs(pRoot.Position.Y - groundPos.Y) <= 10 then
					pHum:TakeDamage(slamDamage)
				end
			end
		end
	end)
end

local function spawnBossLoop(spawnPart: BasePart)
	while spawnPart.Parent do
		local zoneAttr = spawnPart:GetAttribute("ZoneNumber")
		if type(zoneAttr) ~= "number" then
			zoneAttr = spawnPart:GetAttribute("Zone")
		end
		local zone = if type(zoneAttr) == "number" then zoneAttr else 1
		local zoneData = ZoneConfig[zone] or ZoneConfig[1]
		if not zoneData then
			warn("[BossController] Missing ZoneConfig for zone", zone)
			return
		end

		local model, humanoid, hrp, metrics = buildBossRig(spawnPart, zone, zoneData)
		damageContributors[model] = {}

		local isInvisible = zoneData.IsInvisible == true
		local aggroRange = if type(zoneData.AggroRange) == "number" then zoneData.AggroRange else 65
		local attackRange = if type(zoneData.AttackRange) == "number" then zoneData.AttackRange else 6
		local maxVerticalDelta = math.max(12, metrics.rootToFeet + 6)
		local effectiveAttackRange = math.max(attackRange, metrics.bodyHalfExtent + 4.5)
		local attackCooldown = if type(zoneData.AttackCooldown) == "number" then zoneData.AttackCooldown else 1.4
		local bossDamage = if type(zoneData.BossDamage) == "number" then zoneData.BossDamage else 10
		local slamCooldown = if type(zoneData.SlamCooldown) == "number" then zoneData.SlamCooldown else 6.0
		local slamRadius = if type(zoneData.SlamRadius) == "number" then zoneData.SlamRadius else 14
		local slamDamage = if type(zoneData.SlamDamage) == "number" then zoneData.SlamDamage else 35
		local slamTelegraphTime = if type(zoneData.SlamTelegraphTime) == "number"
			then zoneData.SlamTelegraphTime
			else 0.85
		local rewardCoins = if type(zoneData.RewardCoins) == "number" then zoneData.RewardCoins else 50
		local respawnTime = if type(zoneData.RespawnTime) == "number" then zoneData.RespawnTime else 8

		local isDead = false
		local diedSignal = Instance.new("BindableEvent")

		humanoid.Died:Connect(function()
			if isDead then
				return
			end
			isDead = true

			local contributors = damageContributors[model]
			if contributors then
				for player, totalDmg in pairs(contributors) do
					if player.Parent and totalDmg > 0 then
						local coinAttr = player:GetAttribute("BaseCoinMultiplier")
						local baseCoinMult = if type(coinAttr) == "number" and coinAttr > 0 then coinAttr else 1.0
						DataManager.AddCoins(player, math.floor(rewardCoins * baseCoinMult))
						DataManager.UnlockZone(player, zone + 1)
					end
				end
			end

			local head = model:FindFirstChild("Head")
			if head then
				local hpBar = head:FindFirstChild("BossHealthBar")
				if hpBar then
					hpBar:Destroy()
				end
			end
			for _, desc in model:GetDescendants() do
				if desc:IsA("ParticleEmitter") then
					desc.Enabled = false
					desc:Clear()
				elseif desc:IsA("PointLight") then
					desc.Enabled = false
				end
			end
			hrp.Anchored = true
			local groundY = hrp.Position.Y - metrics.rootToFeet
			local _, yaw, _ = hrp.CFrame:ToEulerAnglesYXZ()
			model:PivotTo(
				CFrame.new(hrp.Position.X, groundY + (hrp.Size.Z * 0.5), hrp.Position.Z)
					* CFrame.Angles(0, yaw, 0)
					* CFrame.Angles(math.rad(-82), 0, 0)
			)

			diedSignal:Fire()
		end)

		local lastAttackTime = 0
		local lastSlamTime = 0
		local nextPatrolTime = 0

		while not isDead and model.Parent and spawnPart.Parent do
			local now = os.clock()
			local _, targetHum, targetRoot = findNearestTarget(hrp.Position, aggroRange)

			if targetHum and targetRoot then
				local flatDist = Vector3.new(
					targetRoot.Position.X - hrp.Position.X,
					0,
					targetRoot.Position.Z - hrp.Position.Z
				).Magnitude
				local vertDist = math.abs(targetRoot.Position.Y - hrp.Position.Y)
				humanoid:MoveTo(targetRoot.Position)

				if flatDist <= slamRadius and vertDist <= maxVerticalDelta and (now - lastSlamTime) >= slamCooldown then
					lastSlamTime = now
					performTelegraphedSlam(
						model,
						humanoid,
						hrp,
						slamRadius,
						slamDamage,
						slamTelegraphTime,
						metrics,
						isInvisible
					)
				elseif
					flatDist <= effectiveAttackRange
					and vertDist <= maxVerticalDelta
					and (now - lastAttackTime) >= attackCooldown
				then
					lastAttackTime = now
					targetHum:TakeDamage(bossDamage)
				end
			else
				if now >= nextPatrolTime then
					nextPatrolTime = now + PATROL_INTERVAL
					local angle = math.random() * math.pi * 2
					local offset = Vector3.new(math.cos(angle) * PATROL_RADIUS, 0, math.sin(angle) * PATROL_RADIUS)
					humanoid:MoveTo(spawnPart.Position + offset)
				end
			end

			task.wait(AI_TICK_RATE)
		end

		diedSignal:Destroy()
		task.wait(1.2)
		damageContributors[model] = nil
		if model.Parent then
			model:Destroy()
		end

		if not spawnPart.Parent then
			break
		end
		task.wait(respawnTime)
	end
end

local function registerSpawn(instance: Instance)
	if not instance:IsA("BasePart") or activeSpawns[instance] then
		return
	end
	activeSpawns[instance] = true
	task.spawn(spawnBossLoop, instance)
end

function BossController.RecordDamage(bossModel: Model, player: Player, amount: number)
	if amount <= 0 then
		return
	end
	local contributors = damageContributors[bossModel]
	if not contributors then
		return
	end
	contributors[player] = (contributors[player] or 0) + amount
end

function BossController.Init()
	for _, spawnInst in ipairs(CollectionService:GetTagged(BOSS_SPAWN_TAG)) do
		registerSpawn(spawnInst)
	end

	CollectionService:GetInstanceAddedSignal(BOSS_SPAWN_TAG):Connect(registerSpawn)
end

return BossController
