--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZoneConfig = require(Shared:WaitForChild("Config"):WaitForChild("ZoneConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local BOSS_SPAWN_TAG = "BossSpawn"
local BOSS_TAG = "Boss"
local AI_TICK_RATE = 0.2
local PATROL_RADIUS = 12
local PATROL_INTERVAL = 3.5

local BossController = {}

local damageContributors: { [Model]: { [Player]: number } } = {}
local activeSpawns: { [BasePart]: boolean } = {}

local function createMotor(
	parent: BasePart,
	name: string,
	part0: BasePart,
	part1: BasePart,
	c0: CFrame,
	c1: CFrame
): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = c0
	motor.C1 = c1
	motor.Parent = parent
	return motor
end

local function createLimb(
	model: Model,
	name: string,
	size: Vector3,
	color: Color3,
	transparency: number,
	canCollide: boolean
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = transparency
	part.CanCollide = canCollide
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

local function addBossAccent(
	model: Model,
	limb: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = limb.CFrame * offset
	part.Color = color
	part.Material = material
	part.Transparency = transparency
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = part
	weld.Parent = part

	return part
end

local function createHealthBillboard(head: BasePart, bossName: string, humanoid: Humanoid): BillboardGui
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BossHealthBar"
	billboard.Adornee = head
	billboard.Size = UDim2.fromOffset(180, 44)
	billboard.StudsOffset = Vector3.new(0, 3.2, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 120
	billboard.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "BossName"
	nameLabel.Size = UDim2.new(1, 0, 0.45, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = bossName
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLabel.TextStrokeTransparency = 0.3
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextScaled = true
	nameLabel.Parent = billboard

	local barBg = Instance.new("Frame")
	barBg.Name = "BarBackground"
	barBg.Position = UDim2.fromScale(0, 0.5)
	barBg.Size = UDim2.new(1, 0, 0.45, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
	barBg.BorderSizePixel = 0
	barBg.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(220, 50, 50)
	fill.BorderSizePixel = 0
	fill.Parent = barBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 4)
	fillCorner.Parent = fill

	local hpText = Instance.new("TextLabel")
	hpText.Name = "HPText"
	hpText.Size = UDim2.fromScale(1, 1)
	hpText.BackgroundTransparency = 1
	hpText.Text = string.format("%d / %d", math.ceil(humanoid.Health), math.ceil(humanoid.MaxHealth))
	hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpText.TextStrokeTransparency = 0.4
	hpText.Font = Enum.Font.GothamBold
	hpText.TextScaled = true
	hpText.Parent = barBg

	humanoid.HealthChanged:Connect(function(health: number)
		local maxHp = math.max(1, humanoid.MaxHealth)
		local ratio = math.clamp(health / maxHp, 0, 1)
		fill.Size = UDim2.fromScale(ratio, 1)
		hpText.Text = string.format("%d / %d", math.max(0, math.ceil(health)), math.ceil(maxHp))
	end)

	return billboard
end

local function buildBossRig(spawnPart: BasePart, zone: number, zoneData: any): (Model, Humanoid, BasePart)
	local scale = if type(zoneData.Scale) == "number" then zoneData.Scale else 1.4
	local bodyColor = if typeof(zoneData.BodyColor) == "Color3"
		then zoneData.BodyColor
		else Color3.fromRGB(190, 75, 75)
	local isInvisible = zoneData.IsInvisible == true
	local partTransparency = if isInvisible then 1 else 0

	local model = Instance.new("Model")
	model.Name = string.format("Zone%d_Boss_%s", zone, tostring(zoneData.BossName or "Boss"))

	local hrp = createLimb(model, "HumanoidRootPart", Vector3.new(2, 2, 1) * scale, bodyColor, 1, false)
	local torso = createLimb(model, "Torso", Vector3.new(2, 2, 1) * scale, bodyColor, partTransparency, true)
	local headColor = Color3.new(
		math.min(1, bodyColor.R + 0.12),
		math.min(1, bodyColor.G + 0.12),
		math.min(1, bodyColor.B + 0.12)
	)
	local head = createLimb(model, "Head", Vector3.new(1.2, 1.2, 1.2) * scale, headColor, partTransparency, true)
	local leftArm = createLimb(model, "Left Arm", Vector3.new(1, 2, 1) * scale, bodyColor, partTransparency, false)
	local rightArm = createLimb(model, "Right Arm", Vector3.new(1, 2, 1) * scale, bodyColor, partTransparency, false)
	local leftLeg = createLimb(model, "Left Leg", Vector3.new(1, 2, 1) * scale, bodyColor, partTransparency, false)
	local rightLeg = createLimb(model, "Right Leg", Vector3.new(1, 2, 1) * scale, bodyColor, partTransparency, false)

	local spawnPos = spawnPart.Position + Vector3.new(0, (3 * scale) + (spawnPart.Size.Y * 0.5), 0)
	hrp.CFrame = CFrame.new(spawnPos) * CFrame.Angles(0, math.pi, 0)
	torso.CFrame = hrp.CFrame
	head.CFrame = hrp.CFrame * CFrame.new(0, 1.6 * scale, 0)
	leftArm.CFrame = hrp.CFrame * CFrame.new(-1.5 * scale, 0, 0)
	rightArm.CFrame = hrp.CFrame * CFrame.new(1.5 * scale, 0, 0)
	leftLeg.CFrame = hrp.CFrame * CFrame.new(-0.5 * scale, -2 * scale, 0)
	rightLeg.CFrame = hrp.CFrame * CFrame.new(0.5 * scale, -2 * scale, 0)

	createMotor(hrp, "RootJoint", hrp, torso, CFrame.new(), CFrame.new())
	createMotor(torso, "Neck", torso, head, CFrame.new(0, 1 * scale, 0), CFrame.new(0, -0.6 * scale, 0))
	createMotor(
		torso,
		"Left Shoulder",
		torso,
		leftArm,
		CFrame.new(-1 * scale, 0.5 * scale, 0),
		CFrame.new(0.5 * scale, 0.5 * scale, 0)
	)
	createMotor(
		torso,
		"Right Shoulder",
		torso,
		rightArm,
		CFrame.new(1 * scale, 0.5 * scale, 0),
		CFrame.new(-0.5 * scale, 0.5 * scale, 0)
	)
	createMotor(
		torso,
		"Left Hip",
		torso,
		leftLeg,
		CFrame.new(-0.5 * scale, -1 * scale, 0),
		CFrame.new(0, 1 * scale, 0)
	)
	createMotor(
		torso,
		"Right Hip",
		torso,
		rightLeg,
		CFrame.new(0.5 * scale, -1 * scale, 0),
		CFrame.new(0, 1 * scale, 0)
	)

	local eyeColor = Color3.fromRGB(255, 225, 110)
	local browColor = Color3.fromRGB(40, 44, 54)
	local hornColor = Color3.fromRGB(58, 50, 56)
	local armorColor = Color3.fromRGB(48, 52, 64)

	addBossAccent(
		model,
		head,
		"LeftEye",
		Vector3.new(0.22, 0.16, 0.12) * scale,
		CFrame.new(-0.26 * scale, 0.1 * scale, -0.58 * scale),
		eyeColor,
		Enum.Material.Neon,
		partTransparency
	)
	addBossAccent(
		model,
		head,
		"RightEye",
		Vector3.new(0.22, 0.16, 0.12) * scale,
		CFrame.new(0.26 * scale, 0.1 * scale, -0.58 * scale),
		eyeColor,
		Enum.Material.Neon,
		partTransparency
	)
	addBossAccent(
		model,
		head,
		"BrowRidge",
		Vector3.new(1.1, 0.18, 0.2) * scale,
		CFrame.new(0, 0.34 * scale, -0.56 * scale),
		browColor,
		Enum.Material.Slate,
		partTransparency
	)
	addBossAccent(
		model,
		head,
		"LeftHorn",
		Vector3.new(0.22, 0.72, 0.22) * scale,
		CFrame.new(-0.48 * scale, 0.76 * scale, -0.05 * scale) * CFrame.Angles(math.rad(-14), 0, math.rad(22)),
		hornColor,
		Enum.Material.Metal,
		partTransparency
	)
	addBossAccent(
		model,
		head,
		"RightHorn",
		Vector3.new(0.22, 0.72, 0.22) * scale,
		CFrame.new(0.48 * scale, 0.76 * scale, -0.05 * scale) * CFrame.Angles(math.rad(-14), 0, math.rad(-22)),
		hornColor,
		Enum.Material.Metal,
		partTransparency
	)
	addBossAccent(
		model,
		leftArm,
		"LeftShoulderCap",
		Vector3.new(1.18, 0.42, 1.18) * scale,
		CFrame.new(-0.04 * scale, 0.86 * scale, 0) * CFrame.Angles(0, 0, math.rad(10)),
		armorColor,
		Enum.Material.Metal,
		partTransparency
	)
	addBossAccent(
		model,
		rightArm,
		"RightShoulderCap",
		Vector3.new(1.18, 0.42, 1.18) * scale,
		CFrame.new(0.04 * scale, 0.86 * scale, 0) * CFrame.Angles(0, 0, math.rad(-10)),
		armorColor,
		Enum.Material.Metal,
		partTransparency
	)
	addBossAccent(
		model,
		torso,
		"ChestPlate",
		Vector3.new(1.65, 1.15, 0.24) * scale,
		CFrame.new(0, 0.22 * scale, -0.52 * scale),
		armorColor,
		Enum.Material.Metal,
		partTransparency
	)
	addBossAccent(
		model,
		torso,
		"ChestCoreStrip",
		Vector3.new(0.95, 0.16, 0.1) * scale,
		CFrame.new(0, 0.22 * scale, -0.63 * scale),
		eyeColor,
		Enum.Material.Neon,
		partTransparency
	)

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.MaxHealth = if type(zoneData.BossHP) == "number" then zoneData.BossHP else 100
	humanoid.Health = humanoid.MaxHealth
	humanoid.WalkSpeed = if type(zoneData.BossSpeed) == "number" then zoneData.BossSpeed else 14
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	model.PrimaryPart = hrp
	model:SetAttribute("Zone", zone)
	model:SetAttribute("ZoneNumber", zone)
	model:SetAttribute("IsInvisible", isInvisible)

	if isInvisible then
		for _, descendant in ipairs(model:GetDescendants()) do
			if descendant:IsA("BasePart") then
				descendant.Transparency = 1
			end
		end
	else
		createHealthBillboard(head, tostring(zoneData.BossName or "Boss"), humanoid)
	end

	CollectionService:AddTag(model, BOSS_TAG)
	model.Parent = workspace

	return model, humanoid, hrp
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
	telegraphTime: number
)
	local groundPos = Vector3.new(hrp.Position.X, hrp.Position.Y - (hrp.Size.Y * 1.5), hrp.Position.Z)

	local ring = Instance.new("Part")
	ring.Name = "BossSlamTelegraph"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 45, 45)
	ring.Transparency = 0.55
	ring.Size = Vector3.new(0.25, 2, 2)
	ring.CFrame = CFrame.new(groundPos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace

	local targetSize = Vector3.new(0.25, slamRadius * 2, slamRadius * 2)
	local tween = TweenService:Create(
		ring,
		TweenInfo.new(telegraphTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = targetSize, Transparency = 0.35 }
	)
	tween:Play()

	task.delay(telegraphTime, function()
		if ring.Parent then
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
		local zoneData: any = ZoneConfig[zone] or ZoneConfig[1]
		if not zoneData then
			warn("[BossController] Missing ZoneConfig for zone", zone)
			return
		end

		local model, humanoid, hrp = buildBossRig(spawnPart, zone, zoneData)
		damageContributors[model] = {}

		local aggroRange = if type(zoneData.AggroRange) == "number" then zoneData.AggroRange else 65
		local attackRange = if type(zoneData.AttackRange) == "number" then zoneData.AttackRange else 6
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

			diedSignal:Fire()
		end)

		local lastAttackTime = 0
		local lastSlamTime = 0
		local nextPatrolTime = 0

		while not isDead and model.Parent and spawnPart.Parent do
			local now = os.clock()
			local _, targetHum, targetRoot = findNearestTarget(hrp.Position, aggroRange)

			if targetHum and targetRoot then
				local dist = (targetRoot.Position - hrp.Position).Magnitude
				humanoid:MoveTo(targetRoot.Position)

				if dist <= slamRadius and (now - lastSlamTime) >= slamCooldown then
					lastSlamTime = now
					performTelegraphedSlam(model, humanoid, hrp, slamRadius, slamDamage, slamTelegraphTime)
				elseif dist <= attackRange and (now - lastAttackTime) >= attackCooldown then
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
		task.wait(2)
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
