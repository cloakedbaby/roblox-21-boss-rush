--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZoneConfig = require(Shared:WaitForChild("Config"):WaitForChild("ZoneConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry"))
local StudModelFactory = require(Shared:WaitForChild("StudModelFactory"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local BOSS_SPAWN_TAG = "BossSpawn"
local BOSS_TAG = "Boss"
local AI_TICK_RATE = 0.2
local HIBERNATE_SLEEP = 1.0
local HIBERNATE_RANGE = 140
local CREDIT_RANGE = 100
local CREDIT_MIN_PCT = 0.15
local PATROL_RADIUS = 12
local PATROL_INTERVAL = 3.5

local R15_IDLE_ANIM_ID = "rbxassetid://616088211"
local R15_WALK_ANIM_ID = "rbxassetid://616095330"
local R15_ATTACK_ANIM_ID = "rbxassetid://522635514"

type BossAnimController = {
	playAttack: () -> (),
	cleanup: () -> (),
}

local BossController = {}

local damageContributors: { [Model]: { [Player]: number } } = {}
local activeSpawns: { [BasePart]: boolean } = {}
local activeZones: { [number]: boolean } = {}

local isShieldActiveFn: ((Player) -> boolean)? = nil
local triggerRouletteFn: ((Player, number) -> ())? = nil

function BossController.RegisterEggCarryHandlers(
	shieldChecker: (Player) -> boolean,
	rouletteTrigger: (Player, number) -> ()
)
	isShieldActiveFn = shieldChecker
	triggerRouletteFn = rouletteTrigger
end

function BossController.ApplyPlayerDamage(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	if isShieldActiveFn and isShieldActiveFn(player) then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid:TakeDamage(amount)
	end
end

local function buildBossRig(
	spawnPart: BasePart,
	zone: number,
	zoneData: ZoneConfig.ZoneData
): (Model, Humanoid, BasePart, StudModelFactory.BossRigMetrics)
	local model: Model? = nil
	local humanoid: Humanoid? = nil
	local hrp: BasePart? = nil
	local metrics: StudModelFactory.BossRigMetrics? = nil

	local customKey = (zoneData :: any).ModelPreset or zoneData.BossName
	local assetClone = if type(customKey) == "string"
		then AssetRegistry.CloneBossAsset(customKey, 8 * (zoneData.Scale or 1.4))
		else nil

	if assetClone then
		local assetHum = assetClone:FindFirstChildOfClass("Humanoid")
		local assetRoot = assetClone:FindFirstChild("HumanoidRootPart") or assetClone.PrimaryPart
		if assetHum and assetRoot and assetRoot:IsA("BasePart") then
			for _, desc in ipairs(assetClone:GetDescendants()) do
				if desc:IsA("BasePart") then
					local isRoot = desc == assetRoot
					desc.Anchored = false
					desc.Massless = not isRoot
					desc.CanCollide = isRoot
					desc.CanQuery = not isRoot
				end
			end
			assetHum.MaxHealth = zoneData.BossHP
			assetHum.Health = zoneData.BossHP
			assetHum.WalkSpeed = zoneData.BossSpeed
			model = assetClone
			humanoid = assetHum
			hrp = assetRoot
			local boxCF, boxSize = assetClone:GetBoundingBox()
			local boxBottomY = boxCF.Position.Y - boxSize.Y * 0.5
			local boxTopY = boxCF.Position.Y + boxSize.Y * 0.5
			metrics = {
				hipHeight = assetHum.HipHeight,
				rootToFeet = math.max(1, assetRoot.Position.Y - boxBottomY),
				headTopOffset = math.max(2, boxTopY - assetRoot.Position.Y + 1.5),
				bodyHalfExtent = math.max(boxSize.X, boxSize.Z) * 0.5,
			}
		else
			assetClone:Destroy()
		end
	end

	if not model or not humanoid or not hrp or not metrics then
		model, humanoid, hrp, metrics = StudModelFactory.BuildBossModel(zone, zoneData)
	end

	local finalModel = model :: Model
	local finalHum = humanoid :: Humanoid
	local finalHrp = hrp :: BasePart
	local finalMetrics = metrics :: StudModelFactory.BossRigMetrics

	local isInvisible = zoneData.IsInvisible == true
	if isInvisible then
		for _, desc in ipairs(finalModel:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Transparency = 1
			end
		end
	end

	finalModel:SetAttribute("Zone", zone)
	finalModel:SetAttribute("ZoneNumber", zone)
	finalModel:SetAttribute("IsInvisible", isInvisible)
	finalModel:SetAttribute("BossName", zoneData.BossName)
	finalModel:SetAttribute("HeadTopOffset", finalMetrics.headTopOffset)

	local spawnY = spawnPart.Position.Y + (spawnPart.Size.Y * 0.5) + finalMetrics.rootToFeet
	finalModel:PivotTo(CFrame.new(spawnPart.Position.X, spawnY, spawnPart.Position.Z) * CFrame.Angles(0, math.pi, 0))

	CollectionService:AddTag(finalModel, BOSS_TAG)
	finalModel.Parent = workspace

	local ok, err = pcall(function()
		finalHrp:SetNetworkOwner(nil)
	end)
	if not ok then
		warn("[BossController] Failed to set server network owner on boss:", err)
	end

	if not isInvisible then
		StudModelFactory.AttachBossHealthBar(finalModel, zone, zoneData.BossName, finalHum, finalMetrics.headTopOffset)
	end

	return finalModel, finalHum, finalHrp, finalMetrics
end

local function attachR15BossAnimations(humanoid: Humanoid): BossAnimController
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return {
			playAttack = function() end,
			cleanup = function() end,
		}
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		local created = Instance.new("Animator")
		created.Parent = humanoid
		animator = created
	end

	local function loadTrack(animId: string, priority: Enum.AnimationPriority, looped: boolean): AnimationTrack?
		local anim = Instance.new("Animation")
		anim.AnimationId = animId
		anim.Parent = animator
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(anim)
		end)
		if not ok or not track then
			warn("[BossController] Failed to load R15 animation:", animId)
			return nil
		end
		track.Priority = priority
		track.Looped = looped
		return track
	end

	local idleTrack = loadTrack(R15_IDLE_ANIM_ID, Enum.AnimationPriority.Idle, true)
	local walkTrack = loadTrack(R15_WALK_ANIM_ID, Enum.AnimationPriority.Movement, true)
	local attackTrack = loadTrack(R15_ATTACK_ANIM_ID, Enum.AnimationPriority.Action, false)

	if idleTrack then
		idleTrack:Play(0.15)
	end

	local runningConn: RBXScriptConnection? = humanoid.Running:Connect(function(speed: number)
		if speed > 0.75 then
			if walkTrack then
				if idleTrack and idleTrack.IsPlaying then
					idleTrack:Stop(0.15)
				end
				if not walkTrack.IsPlaying then
					walkTrack:Play(0.15)
				end
				walkTrack:AdjustSpeed(math.clamp(speed / 14, 0.55, 1.35))
			end
		else
			if walkTrack and walkTrack.IsPlaying then
				walkTrack:Stop(0.2)
			end
			if idleTrack and not idleTrack.IsPlaying then
				idleTrack:Play(0.2)
			end
		end
	end)

	local function playAttack()
		if attackTrack then
			if attackTrack.IsPlaying then
				attackTrack:Stop(0.05)
			end
			attackTrack:Play(0.08)
			attackTrack:AdjustSpeed(0.85)
		end
	end

	local function cleanup()
		if runningConn then
			runningConn:Disconnect()
			runningConn = nil
		end
		if idleTrack and idleTrack.IsPlaying then
			idleTrack:Stop(0)
		end
		if walkTrack and walkTrack.IsPlaying then
			walkTrack:Stop(0)
		end
		if attackTrack and attackTrack.IsPlaying then
			attackTrack:Stop(0)
		end
	end

	return {
		playAttack = playAttack,
		cleanup = cleanup,
	}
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
			if DataManager.HasRevealPass(player) then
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
				if flatOffset.Magnitude <= slamRadius then
					BossController.ApplyPlayerDamage(player, slamDamage)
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
		local animCtrl = attachR15BossAnimations(humanoid)
		damageContributors[model] = {}

		local aggroRange = if type(zoneData.AggroRange) == "number" then zoneData.AggroRange else 65
		local attackRange = if type(zoneData.AttackRange) == "number" then zoneData.AttackRange else 6
		local attackCooldown = if type(zoneData.AttackCooldown) == "number" then zoneData.AttackCooldown else 1.4
		local bossDamage = zoneData.BossDamage
		local slamCooldown = if type(zoneData.SlamCooldown) == "number" then zoneData.SlamCooldown else 6.0
		local slamRadius = if type(zoneData.SlamRadius) == "number" then zoneData.SlamRadius else 14
		local slamDamage = if type(zoneData.SlamDamage) == "number" then zoneData.SlamDamage else 35
		local slamTelegraphTime = if type(zoneData.SlamTelegraphTime) == "number"
			then zoneData.SlamTelegraphTime
			else 0.85
		local rewardCoins = zoneData.RewardCoins
		local respawnTime = if type(zoneData.RespawnTime) == "number" then zoneData.RespawnTime else 45
		local isInvisible = zoneData.IsInvisible == true

		local isDead = false

		humanoid.Died:Connect(function()
			if isDead then
				return
			end
			isDead = true
			animCtrl.cleanup()

			local minDmgThreshold = humanoid.MaxHealth * CREDIT_MIN_PCT
			local contributors = damageContributors[model]
			if contributors then
				for player, totalDmg in pairs(contributors) do
					if not player.Parent or totalDmg < minDmgThreshold then
						continue
					end
					local character = player.Character
					local pHum = if character then character:FindFirstChildOfClass("Humanoid") else nil
					local pRoot = if character then character:FindFirstChild("HumanoidRootPart") else nil
					if not pHum or pHum.Health <= 0 or not pRoot or not pRoot:IsA("BasePart") then
						continue
					end
					if (pRoot.Position - hrp.Position).Magnitude > CREDIT_RANGE then
						continue
					end

					local coinMultAttr = player:GetAttribute("BaseCoinMultiplier")
					local coinMultiplier = if type(coinMultAttr) == "number" then coinMultAttr else 1.0
					local finalCoins = math.max(1, math.round(rewardCoins * coinMultiplier))
					DataManager.AddCoins(player, finalCoins)
					DataManager.SetBestZone(player, zone + 1)

					if triggerRouletteFn then
						triggerRouletteFn(player, zone)
					end
				end
			end
		end)

		local lastAttackTime = 0
		local lastSlamTime = 0
		local nextPatrolTime = 0

		while not isDead and model.Parent and spawnPart.Parent do
			local _, _, nearCheckRoot = findNearestTarget(hrp.Position, HIBERNATE_RANGE)
			if not nearCheckRoot then
				task.wait(HIBERNATE_SLEEP)
				continue
			end

			local now = os.clock()
			local targetPlayer, targetHum, targetRoot = findNearestTarget(hrp.Position, aggroRange)

			if targetPlayer and targetHum and targetRoot then
				local dist = (targetRoot.Position - hrp.Position).Magnitude
				humanoid:MoveTo(targetRoot.Position)

				if dist <= slamRadius and (now - lastSlamTime) >= slamCooldown then
					lastSlamTime = now
					animCtrl.playAttack()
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
				elseif dist <= attackRange and (now - lastAttackTime) >= attackCooldown then
					lastAttackTime = now
					animCtrl.playAttack()
					BossController.ApplyPlayerDamage(targetPlayer, bossDamage)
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

		task.wait(2)
		animCtrl.cleanup()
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
	local zoneAttr = instance:GetAttribute("ZoneNumber")
	if type(zoneAttr) ~= "number" then
		zoneAttr = instance:GetAttribute("Zone")
	end
	local zone = if type(zoneAttr) == "number" then zoneAttr else 1
	if activeZones[zone] then
		return
	end
	activeSpawns[instance] = true
	activeZones[zone] = true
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
	local humanoid = bossModel:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	local prevDmg = contributors[player] or 0
	local maxPossible = math.max(0, humanoid.MaxHealth)
	local newDmg = math.min(maxPossible, prevDmg + amount)
	contributors[player] = newDmg

	local zoneAttr = bossModel:GetAttribute("ZoneNumber")
	local zone = if type(zoneAttr) == "number" then zoneAttr else 1
	local isInvisible = bossModel:GetAttribute("IsInvisible") == true
	if isInvisible and not DataManager.HasRevealPass(player) then
		return
	end

	local hrp = bossModel.PrimaryPart
	local pRoot = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	local inRange = false
	if hrp and pRoot and pRoot:IsA("BasePart") then
		inRange = (pRoot.Position - hrp.Position).Magnitude <= CREDIT_RANGE
	end

	local damagePct = if maxPossible > 0 then math.clamp(newDmg / maxPossible, 0, 1) else 0
	local qualified = newDmg >= (maxPossible * CREDIT_MIN_PCT)
	Remotes.BossCreditSync:FireClient(player, zone, damagePct, inRange, qualified)
end

function BossController.Init()
	for _, spawnInst in ipairs(CollectionService:GetTagged(BOSS_SPAWN_TAG)) do
		registerSpawn(spawnInst)
	end

	CollectionService:GetInstanceAddedSignal(BOSS_SPAWN_TAG):Connect(registerSpawn)
end

return BossController
