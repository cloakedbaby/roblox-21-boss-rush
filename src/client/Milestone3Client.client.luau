--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local StudModelFactory = require(Shared:WaitForChild("StudModelFactory"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local NOTICE_DURATION = 3.5
local DEFAULT_NOTICE_COLOR = Color3.fromRGB(255, 215, 90)
local EGG_NOTICE_COLOR = Color3.fromRGB(110, 235, 160)
local REVEAL_NOTICE_COLOR = Color3.fromRGB(185, 110, 255)

local isBoss21Revealed = localPlayer:GetAttribute("HasRevealPass") == true
local noticeToken = 0

-- Build Milestone3Hud ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "Milestone3Hud"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

local noticeBanner = Instance.new("Frame")
noticeBanner.Name = "NoticeBanner"
noticeBanner.AnchorPoint = Vector2.new(0.5, 0)
noticeBanner.Position = UDim2.new(0.5, 0, 0, 24)
noticeBanner.Size = UDim2.fromOffset(440, 44)
noticeBanner.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
noticeBanner.BackgroundTransparency = 0.2
noticeBanner.BorderSizePixel = 0
noticeBanner.Visible = false
noticeBanner.Parent = screenGui

local bannerCorner = Instance.new("UICorner")
bannerCorner.CornerRadius = UDim.new(0, 8)
bannerCorner.Parent = noticeBanner

local bannerStroke = Instance.new("UIStroke")
bannerStroke.Thickness = 1.5
bannerStroke.Color = DEFAULT_NOTICE_COLOR
bannerStroke.Transparency = 0.25
bannerStroke.Parent = noticeBanner

local bannerLabel = Instance.new("TextLabel")
bannerLabel.Name = "NoticeText"
bannerLabel.BackgroundTransparency = 1
bannerLabel.Position = UDim2.fromOffset(14, 0)
bannerLabel.Size = UDim2.new(1, -28, 1, 0)
bannerLabel.Font = Enum.Font.GothamBold
bannerLabel.TextSize = 15
bannerLabel.TextColor3 = DEFAULT_NOTICE_COLOR
bannerLabel.TextWrapped = true
bannerLabel.Text = ""
bannerLabel.Parent = noticeBanner

local function showNotice(message: string, color: Color3?)
	noticeToken += 1
	local myToken = noticeToken
	local resolvedColor = color or DEFAULT_NOTICE_COLOR

	bannerLabel.Text = message
	bannerLabel.TextColor3 = resolvedColor
	bannerStroke.Color = resolvedColor
	noticeBanner.BackgroundTransparency = 0.2
	bannerLabel.TextTransparency = 0
	bannerStroke.Transparency = 0.25
	noticeBanner.Visible = true

	task.delay(NOTICE_DURATION, function()
		if noticeToken ~= myToken then
			return
		end
		local fadeInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(noticeBanner, fadeInfo, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(bannerLabel, fadeInfo, { TextTransparency = 1 }):Play()
		local strokeTween = TweenService:Create(bannerStroke, fadeInfo, { Transparency = 1 })
		strokeTween:Play()
		strokeTween.Completed:Connect(function()
			if noticeToken == myToken then
				noticeBanner.Visible = false
			end
		end)
	end)
end

-- Zone 21 client-only reveal (tag-based tracking)
local trackedBosses: { [Model]: { RBXScriptConnection } } = {}
local activeRevealTweens: { [Model]: { Tween } } = {}

local function isZone21Boss(instance: Instance?): boolean
	return instance ~= nil
		and instance:IsA("Model")
		and (instance:GetAttribute("ZoneNumber") == 21 or instance:GetAttribute("IsInvisible") == true)
end

local function setRevealVisualEnabled(desc: Instance, enabled: boolean)
	if desc:GetAttribute("RevealVisual") ~= true then
		return
	end
	if desc:IsA("SelectionBox") then
		desc.Visible = enabled
	elseif desc:IsA("ParticleEmitter") then
		desc.Enabled = enabled
		if not enabled then
			desc:Clear()
		end
	elseif desc:IsA("PointLight") then
		desc.Enabled = enabled
	end
end

local function applyRevealToInstance(desc: Instance, alive: boolean)
	if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
		local targetAttr = desc:GetAttribute("RevealTransparency")
		local desired = if type(targetAttr) == "number" then targetAttr else 0
		desc.Transparency = desired
	elseif desc:GetAttribute("RevealVisual") == true then
		setRevealVisualEnabled(desc, alive)
	end
end

local function ensureHealthBar(model: Model)
	if not isBoss21Revealed or not isZone21Boss(model) then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local bossNameAttr = model:GetAttribute("BossName")
	local bossName = if type(bossNameAttr) == "string" then bossNameAttr else "The Invisible Beast"
	local headTopAttr = model:GetAttribute("HeadTopOffset")
	local headTopOffset: number? = if type(headTopAttr) == "number" then headTopAttr else nil
	StudModelFactory.AttachBossHealthBar(model, 21, bossName, humanoid, headTopOffset)
end

local function destroyHealthBar(model: Model)
	local head = model:FindFirstChild("Head")
	if head then
		local healthBar = head:FindFirstChild("BossHealthBar")
		if healthBar then
			healthBar:Destroy()
		end
	end
end

local function cancelBossTweens(model: Model)
	local tweens = activeRevealTweens[model]
	if tweens then
		for _, tween in tweens do
			tween:Cancel()
		end
		activeRevealTweens[model] = nil
	end
end

local function hideBossReveal(model: Model)
	cancelBossTweens(model)
	destroyHealthBar(model)
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
			desc.Transparency = 1
		elseif desc:GetAttribute("RevealVisual") == true then
			setRevealVisualEnabled(desc, false)
		end
	end
end

local function revealBoss(model: Model, animate: boolean)
	if not isBoss21Revealed or not isZone21Boss(model) then
		return
	end
	cancelBossTweens(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local alive = humanoid == nil or humanoid.Health > 0
	if not alive then
		hideBossReveal(model)
		return
	end

	if animate then
		local tweens: { Tween } = {}
		activeRevealTweens[model] = tweens
		local tweenInfo = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		for _, desc in model:GetDescendants() do
			if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
				desc.Transparency = 1
				local targetAttr = desc:GetAttribute("RevealTransparency")
				local desired = if type(targetAttr) == "number" then targetAttr else 0
				local tween = TweenService:Create(desc, tweenInfo, { Transparency = desired })
				tween:Play()
				table.insert(tweens, tween)
			else
				applyRevealToInstance(desc, true)
			end
		end
	else
		for _, desc in model:GetDescendants() do
			applyRevealToInstance(desc, true)
		end
	end

	ensureHealthBar(model)
end

local function trackBoss(instance: Instance)
	if not isZone21Boss(instance) then
		return
	end
	local model = instance :: Model
	if trackedBosses[model] then
		return
	end

	local conns: { RBXScriptConnection } = {}
	trackedBosses[model] = conns
	local hookedHumanoids: { [Humanoid]: boolean } = {}

	local function onBossDied()
		cancelBossTweens(model)
		destroyHealthBar(model)
		for _, desc in model:GetDescendants() do
			setRevealVisualEnabled(desc, false)
		end
	end

	local function hookHumanoid(hum: Humanoid)
		if hookedHumanoids[hum] then
			return
		end
		hookedHumanoids[hum] = true
		table.insert(conns, hum.Died:Connect(onBossDied))
		if hum.Health <= 0 then
			onBossDied()
		end
	end

	local existingHumanoid = model:FindFirstChildOfClass("Humanoid")
	if existingHumanoid then
		hookHumanoid(existingHumanoid)
	end

	table.insert(
		conns,
		model.DescendantAdded:Connect(function(desc: Instance)
			if desc:IsA("Humanoid") then
				hookHumanoid(desc)
				if isBoss21Revealed then
					ensureHealthBar(model)
				end
			elseif isBoss21Revealed then
				local hum = model:FindFirstChildOfClass("Humanoid")
				local alive = hum == nil or hum.Health > 0
				applyRevealToInstance(desc, alive)
				if desc.Name == "Head" and alive then
					ensureHealthBar(model)
				end
			end
		end)
	)

	if isBoss21Revealed then
		revealBoss(model, false)
	end
end

local function untrackBoss(instance: Instance)
	if instance:IsA("Model") and trackedBosses[instance] then
		for _, conn in trackedBosses[instance] do
			conn:Disconnect()
		end
		trackedBosses[instance] = nil
		cancelBossTweens(instance)
		destroyHealthBar(instance)
	end
end

CollectionService:GetInstanceAddedSignal("Boss"):Connect(trackBoss)
CollectionService:GetInstanceRemovedSignal("Boss"):Connect(untrackBoss)
for _, inst in CollectionService:GetTagged("Boss") do
	trackBoss(inst)
end

-- ZoneGate local open/transparency sync
local function getUnlockedZone(): number
	local leaderstats = localPlayer:FindFirstChild("leaderstats")
	if leaderstats then
		local unlocked = leaderstats:FindFirstChild("UnlockedZone")
		if unlocked and unlocked:IsA("IntValue") then
			return unlocked.Value
		end
	end
	return 1
end

local function updateGate(gate: Instance, unlockedZone: number)
	if not gate:IsA("BasePart") then
		return
	end
	local reqAttr = gate:GetAttribute("ZoneNumber")
	local requiredZone = if typeof(reqAttr) == "number" then reqAttr else 2
	local isOpen = unlockedZone >= requiredZone
	gate.CanCollide = not isOpen
	gate.Transparency = if isOpen then 0.85 else 0.15
end

local function updateAllGates()
	local unlockedZone = getUnlockedZone()
	for _, gate in CollectionService:GetTagged("ZoneGate") do
		updateGate(gate, unlockedZone)
	end
end

CollectionService:GetInstanceAddedSignal("ZoneGate"):Connect(function(gate: Instance)
	updateGate(gate, getUnlockedZone())
	gate:GetAttributeChangedSignal("ZoneNumber"):Connect(function()
		updateGate(gate, getUnlockedZone())
	end)
end)

task.spawn(function()
	local leaderstats = localPlayer:WaitForChild("leaderstats")
	local unlocked = leaderstats:WaitForChild("UnlockedZone") :: IntValue
	unlocked.Changed:Connect(function()
		updateAllGates()
	end)
	updateAllGates()
end)

-- Remote listeners
Remotes.RevealBoss.OnClientEvent:Connect(function(revealed: boolean)
	local shouldReveal = revealed == true
	isBoss21Revealed = shouldReveal
	if shouldReveal then
		for model in trackedBosses do
			revealBoss(model, true)
		end
		showNotice("The Invisible Beast has been revealed!", REVEAL_NOTICE_COLOR)
	else
		for model in trackedBosses do
			hideBossReveal(model)
		end
	end
end)

Remotes.EggHatched.OnClientEvent:Connect(function(petName: string, rarity: string, damageMultiplier: number)
	local multText = string.format("%.2fx", damageMultiplier)
	showNotice(`Hatched [{rarity}] {petName} ({multText} DMG)!`, EGG_NOTICE_COLOR)
end)

Remotes.ZoneNotice.OnClientEvent:Connect(function(message: string, color: Color3?)
	showNotice(message, color)
end)

Remotes.BossSlamVfx.OnClientEvent:Connect(
	function(groundPos: Vector3, slamRadius: number, telegraphTime: number, startDiameter: number)
		if
			typeof(groundPos) ~= "Vector3"
			or type(slamRadius) ~= "number"
			or type(telegraphTime) ~= "number"
			or type(startDiameter) ~= "number"
		then
			return
		end

		local ring = Instance.new("Part")
		ring.Name = "BossSlamTelegraph"
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(215, 70, 255)
		ring.Transparency = 0.55
		ring.Size = Vector3.new(0.25, startDiameter, startDiameter)
		ring.CFrame = CFrame.new(groundPos) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = workspace

		local tween =
			TweenService:Create(ring, TweenInfo.new(telegraphTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.25, slamRadius * 2, slamRadius * 2),
				Transparency = 0.35,
			})
		tween:Play()

		task.delay(telegraphTime, function()
			if ring.Parent then
				ring:Destroy()
			end
		end)
	end
)

localPlayer:GetAttributeChangedSignal("HasRevealPass"):Connect(function()
	local hasPass = localPlayer:GetAttribute("HasRevealPass") == true
	if hasPass then
		if isBoss21Revealed then
			return
		end
		isBoss21Revealed = true
		for model in trackedBosses do
			revealBoss(model, false)
		end
	else
		isBoss21Revealed = false
		for model in trackedBosses do
			hideBossReveal(model)
		end
	end
end)

updateAllGates()
