--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: any)
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry") :: any)
local StudModelFactory = require(Shared:WaitForChild("StudModelFactory") :: any)
local EggConfig = require(Shared:WaitForChild("Config"):WaitForChild("EggConfig") :: any)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local SHIELD_DURATION = 4.5
local SKIP_GRACE_TIME = 0.6
local REEL_TWEEN_TIME = 3.2

local COLOR_BG = Color3.fromRGB(14, 16, 22)
local COLOR_GOLD = Color3.fromRGB(255, 210, 65)
local COLOR_TEXT = Color3.fromRGB(245, 248, 255)
local COLOR_DANGER = Color3.fromRGB(255, 60, 75)
local COLOR_GUIDE_DONE = Color3.fromRGB(85, 235, 135)
local COLOR_GUIDE_MUTED = Color3.fromRGB(165, 175, 192)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "EggRouletteGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 15
screenGui.Parent = playerGui

-- Tick & danger sounds
local tickSound = Instance.new("Sound")
tickSound.Name = "RouletteTick"
tickSound.SoundId = "rbxassetid://9119713951"
tickSound.Volume = 0.45
tickSound.Parent = SoundService

local winSound = Instance.new("Sound")
winSound.Name = "RouletteWin"
winSound.SoundId = "rbxassetid://9120386436"
winSound.Volume = 0.65
winSound.Parent = SoundService

local dangerSound = Instance.new("Sound")
dangerSound.Name = "GuardDangerSound"
dangerSound.SoundId = "rbxassetid://9114221580"
dangerSound.Volume = 0.4
dangerSound.Parent = SoundService

-- ============================================================================
-- 1. Full-screen Vault Unlocked! Roulette Modal
-- ============================================================================
local modalRoot = Instance.new("Frame")
modalRoot.Name = "RouletteModal"
modalRoot.Size = UDim2.fromScale(1, 1)
modalRoot.BackgroundColor3 = Color3.fromRGB(8, 10, 14)
modalRoot.BackgroundTransparency = 0.35
modalRoot.BorderSizePixel = 0
modalRoot.Visible = false
modalRoot.ZIndex = 10
modalRoot.Parent = screenGui

-- Spinning golden starburst rays
local raysContainer = Instance.new("Frame")
raysContainer.Name = "StarburstRays"
raysContainer.AnchorPoint = Vector2.new(0.5, 0.5)
raysContainer.Position = UDim2.fromScale(0.5, 0.44)
raysContainer.Size = UDim2.fromOffset(420, 420)
raysContainer.BackgroundTransparency = 1
raysContainer.ZIndex = 11
raysContainer.Parent = modalRoot

local rayCount = 8
for i = 1, rayCount do
	local ray = Instance.new("Frame")
	ray.Name = "Ray_" .. tostring(i)
	ray.AnchorPoint = Vector2.new(0.5, 0.5)
	ray.Position = UDim2.fromScale(0.5, 0.5)
	ray.Size = UDim2.fromOffset(22, 400)
	ray.Rotation = (i - 1) * (180 / rayCount)
	ray.BackgroundColor3 = COLOR_GOLD
	ray.BackgroundTransparency = 0.78
	ray.BorderSizePixel = 0
	ray.ZIndex = 11
	ray.Parent = raysContainer
end

local headerLabel = Instance.new("TextLabel")
headerLabel.Name = "VaultHeader"
headerLabel.AnchorPoint = Vector2.new(0.5, 0)
headerLabel.Position = UDim2.fromScale(0.5, 0.08)
headerLabel.Size = UDim2.fromOffset(480, 48)
headerLabel.BackgroundTransparency = 1
headerLabel.Font = Enum.Font.GothamBlack
headerLabel.TextSize = 36
headerLabel.TextColor3 = COLOR_GOLD
headerLabel.Text = "VAULT UNLOCKED!"
headerLabel.ZIndex = 13
headerLabel.Parent = modalRoot

local headerStroke = Instance.new("UIStroke")
headerStroke.Thickness = 2
headerStroke.Color = Color3.fromRGB(40, 24, 5)
headerStroke.Parent = headerLabel

local subHeaderLabel = Instance.new("TextLabel")
subHeaderLabel.Name = "VaultSub"
subHeaderLabel.AnchorPoint = Vector2.new(0.5, 0)
subHeaderLabel.Position = UDim2.fromScale(0.5, 0.145)
subHeaderLabel.Size = UDim2.fromOffset(480, 26)
subHeaderLabel.BackgroundTransparency = 1
subHeaderLabel.Font = Enum.Font.GothamBold
subHeaderLabel.TextSize = 16
subHeaderLabel.TextColor3 = COLOR_TEXT
subHeaderLabel.Text = "Rolling Zone Egg..."
subHeaderLabel.ZIndex = 13
subHeaderLabel.Parent = modalRoot

-- Centered 3D ViewportFrame
local viewport = Instance.new("ViewportFrame")
viewport.Name = "EggViewport"
viewport.AnchorPoint = Vector2.new(0.5, 0.5)
viewport.Position = UDim2.fromScale(0.5, 0.43)
viewport.Size = UDim2.fromOffset(240, 240)
viewport.BackgroundTransparency = 1
viewport.LightColor = Color3.fromRGB(255, 248, 230)
viewport.Ambient = Color3.fromRGB(190, 190, 200)
viewport.ZIndex = 12
viewport.Parent = modalRoot

local vpCamera = Instance.new("Camera")
vpCamera.FieldOfView = 40
vpCamera.CFrame = CFrame.lookAt(Vector3.new(0, 1.4, 5.5), Vector3.new(0, 0.5, 0))
vpCamera.Parent = viewport
viewport.CurrentCamera = vpCamera

local vpWorldModel = Instance.new("WorldModel")
vpWorldModel.Parent = viewport

-- Golden Shield Countdown Bar
local shieldBarBg = Instance.new("Frame")
shieldBarBg.Name = "ShieldBarBg"
shieldBarBg.AnchorPoint = Vector2.new(0.5, 0)
shieldBarBg.Position = UDim2.fromScale(0.5, 0.64)
shieldBarBg.Size = UDim2.fromOffset(360, 12)
shieldBarBg.BackgroundColor3 = COLOR_BG
shieldBarBg.BackgroundTransparency = 0.2
shieldBarBg.BorderSizePixel = 0
shieldBarBg.ZIndex = 13
shieldBarBg.Parent = modalRoot

local shieldBgCorner = Instance.new("UICorner")
shieldBgCorner.CornerRadius = UDim.new(1, 0)
shieldBgCorner.Parent = shieldBarBg

local shieldFill = Instance.new("Frame")
shieldFill.Name = "ShieldFill"
shieldFill.Size = UDim2.fromScale(1, 1)
shieldFill.BackgroundColor3 = COLOR_GOLD
shieldFill.BorderSizePixel = 0
shieldFill.ZIndex = 14
shieldFill.Parent = shieldBarBg

local shieldFillCorner = Instance.new("UICorner")
shieldFillCorner.CornerRadius = UDim.new(1, 0)
shieldFillCorner.Parent = shieldFill

local shieldText = Instance.new("TextLabel")
shieldText.Name = "ShieldLabel"
shieldText.AnchorPoint = Vector2.new(0.5, 0)
shieldText.Position = UDim2.fromScale(0.5, 0.665)
shieldText.Size = UDim2.fromOffset(360, 18)
shieldText.BackgroundTransparency = 1
shieldText.Font = Enum.Font.GothamMedium
shieldText.TextSize = 12
shieldText.TextColor3 = COLOR_GOLD
shieldText.Text = "GOLDEN SHIELD ACTIVE"
shieldText.ZIndex = 13
shieldText.Parent = modalRoot

-- Bottom Horizontal Reel
local reelWindow = Instance.new("Frame")
reelWindow.Name = "ReelWindow"
reelWindow.AnchorPoint = Vector2.new(0.5, 1)
reelWindow.Position = UDim2.fromScale(0.5, 0.9)
reelWindow.Size = UDim2.fromOffset(580, 94)
reelWindow.BackgroundColor3 = COLOR_BG
reelWindow.BackgroundTransparency = 0.12
reelWindow.BorderSizePixel = 0
reelWindow.ClipsDescendants = true
reelWindow.ZIndex = 12
reelWindow.Parent = modalRoot

local reelCorner = Instance.new("UICorner")
reelCorner.CornerRadius = UDim.new(0, 10)
reelCorner.Parent = reelWindow

local reelStroke = Instance.new("UIStroke")
reelStroke.Thickness = 2
reelStroke.Color = COLOR_GOLD
reelStroke.Parent = reelWindow

local reelTrack = Instance.new("Frame")
reelTrack.Name = "ReelTrack"
reelTrack.Position = UDim2.fromOffset(0, 8)
reelTrack.Size = UDim2.fromOffset(3000, 78)
reelTrack.BackgroundTransparency = 1
reelTrack.ZIndex = 13
reelTrack.Parent = reelWindow

local reelPointer = Instance.new("Frame")
reelPointer.Name = "CenterPointer"
reelPointer.AnchorPoint = Vector2.new(0.5, 0)
reelPointer.Position = UDim2.fromScale(0.5, 0)
reelPointer.Size = UDim2.new(0, 3, 1, 0)
reelPointer.BackgroundColor3 = COLOR_GOLD
reelPointer.BorderSizePixel = 0
reelPointer.ZIndex = 15
reelPointer.Parent = reelWindow

-- Corner Skip Button
local skipButton = Instance.new("TextButton")
skipButton.Name = "SkipButton"
skipButton.AnchorPoint = Vector2.new(1, 0)
skipButton.Position = UDim2.new(1, -28, 0, 28)
skipButton.Size = UDim2.fromOffset(110, 38)
skipButton.BackgroundColor3 = Color3.fromRGB(36, 42, 56)
skipButton.BorderSizePixel = 0
skipButton.Font = Enum.Font.GothamBold
skipButton.TextSize = 14
skipButton.TextColor3 = COLOR_TEXT
skipButton.Text = "SKIP"
skipButton.Active = false
skipButton.AutoButtonColor = false
skipButton.ZIndex = 16
skipButton.Parent = modalRoot

local skipCorner = Instance.new("UICorner")
skipCorner.CornerRadius = UDim.new(0, 8)
skipCorner.Parent = skipButton

local skipStroke = Instance.new("UIStroke")
skipStroke.Thickness = 1.4
skipStroke.Color = COLOR_GOLD
skipStroke.Transparency = 0.35
skipStroke.Parent = skipButton

-- ============================================================================
-- 2. Egg Carry Banner & Guard Danger Pulse
-- ============================================================================
local carryBanner = Instance.new("Frame")
carryBanner.Name = "EggCarryBanner"
carryBanner.AnchorPoint = Vector2.new(0.5, 0)
carryBanner.Position = UDim2.new(0.5, 0, 0, 76)
carryBanner.Size = UDim2.fromOffset(390, 38)
carryBanner.BackgroundColor3 = Color3.fromRGB(28, 22, 12)
carryBanner.BackgroundTransparency = 0.15
carryBanner.BorderSizePixel = 0
carryBanner.Visible = false
carryBanner.ZIndex = 5
carryBanner.Parent = screenGui

local carryCorner = Instance.new("UICorner")
carryCorner.CornerRadius = UDim.new(0, 8)
carryCorner.Parent = carryBanner

local carryStroke = Instance.new("UIStroke")
carryStroke.Thickness = 1.5
carryStroke.Color = COLOR_GOLD
carryStroke.Parent = carryBanner

local carryLabel = Instance.new("TextLabel")
carryLabel.Name = "CarryText"
carryLabel.BackgroundTransparency = 1
carryLabel.Size = UDim2.fromScale(1, 1)
carryLabel.Font = Enum.Font.GothamBold
carryLabel.TextSize = 14
carryLabel.TextColor3 = COLOR_GOLD
carryLabel.Text = "Take Egg to YOUR BASE! Don't die!"
carryLabel.ZIndex = 6
carryLabel.Parent = carryBanner

local dangerOverlay = Instance.new("Frame")
dangerOverlay.Name = "GuardDangerOverlay"
dangerOverlay.Size = UDim2.fromScale(1, 1)
dangerOverlay.BackgroundTransparency = 1
dangerOverlay.BorderSizePixel = 0
dangerOverlay.Visible = false
dangerOverlay.ZIndex = 2
dangerOverlay.Parent = screenGui

local dangerStroke = Instance.new("UIStroke")
dangerStroke.Thickness = 14
dangerStroke.Color = COLOR_DANGER
dangerStroke.Transparency = 1
dangerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
dangerStroke.Parent = dangerOverlay

-- ============================================================================
-- 3. Dismissible / Auto-Completing 3-Step Starter Guide
-- ============================================================================
local guideFrame = Instance.new("Frame")
guideFrame.Name = "StarterGuide"
guideFrame.AnchorPoint = Vector2.new(1, 0)
guideFrame.Position = UDim2.new(1, -18, 0, 110)
guideFrame.Size = UDim2.fromOffset(250, 108)
guideFrame.BackgroundColor3 = COLOR_BG
guideFrame.BackgroundTransparency = 0.2
guideFrame.BorderSizePixel = 0
guideFrame.Visible = true
guideFrame.ZIndex = 4
guideFrame.Parent = screenGui

local guideCorner = Instance.new("UICorner")
guideCorner.CornerRadius = UDim.new(0, 8)
guideCorner.Parent = guideFrame

local guideStroke = Instance.new("UIStroke")
guideStroke.Thickness = 1.2
guideStroke.Color = Color3.fromRGB(70, 225, 255)
guideStroke.Transparency = 0.35
guideStroke.Parent = guideFrame

local guideTitle = Instance.new("TextLabel")
guideTitle.Name = "Title"
guideTitle.BackgroundTransparency = 1
guideTitle.Position = UDim2.fromOffset(10, 6)
guideTitle.Size = UDim2.new(1, -36, 0, 18)
guideTitle.Font = Enum.Font.GothamBold
guideTitle.TextSize = 12
guideTitle.TextColor3 = Color3.fromRGB(70, 225, 255)
guideTitle.TextXAlignment = Enum.TextXAlignment.Left
guideTitle.Text = "STARTER GUIDE"
guideTitle.ZIndex = 5
guideTitle.Parent = guideFrame

local guideClose = Instance.new("TextButton")
guideClose.Name = "Dismiss"
guideClose.AnchorPoint = Vector2.new(1, 0)
guideClose.Position = UDim2.new(1, -6, 0, 4)
guideClose.Size = UDim2.fromOffset(22, 20)
guideClose.BackgroundTransparency = 1
guideClose.Font = Enum.Font.GothamBold
guideClose.TextSize = 13
guideClose.TextColor3 = COLOR_GUIDE_MUTED
guideClose.Text = "✕"
guideClose.ZIndex = 5
guideClose.Parent = guideFrame

local stepLabels: { TextLabel } = {}
local stepTexts = {
	"1. Run on Treadmill",
	"2. Defeat Zone 1 Boss",
	"3. Hatch Egg at Base",
}

for i, text in stepTexts do
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Step_" .. tostring(i)
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromOffset(10, 28 + (i - 1) * 24)
	lbl.Size = UDim2.new(1, -20, 0, 20)
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 12
	lbl.TextColor3 = COLOR_TEXT
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = "○ " .. text
	lbl.ZIndex = 5
	lbl.Parent = guideFrame
	table.insert(stepLabels, lbl)
end

local guideDismissed = false
guideClose.MouseButton1Click:Connect(function()
	guideDismissed = true
	guideFrame.Visible = false
end)

local function refreshStarterGuide()
	if guideDismissed then
		return
	end
	local speedAttr = localPlayer:GetAttribute("Speed")
	local speed = if typeof(speedAttr) == "number" then speedAttr else 0
	local totalAnimalsAttr = localPlayer:GetAttribute("TotalAnimals")
	local totalAnimals = if typeof(totalAnimalsAttr) == "number" then totalAnimalsAttr else 0
	local storedEggsAttr = localPlayer:GetAttribute("StoredEggCount")
	local storedEggs = if typeof(storedEggsAttr) == "number" then storedEggsAttr else 0
	local carrying = localPlayer:GetAttribute("CarryingEgg") == true

	local bestZone = 1
	local ls = localPlayer:FindFirstChild("leaderstats")
	if ls then
		local bz = ls:FindFirstChild("BestZone")
		if bz and (bz:IsA("IntValue") or bz:IsA("NumberValue")) then
			bestZone = bz.Value
		end
	end

	local step1Done = speed > 0
	local step2Done = bestZone >= 2 or carrying or storedEggs > 0 or totalAnimals > 0
	local step3Done = totalAnimals > 0

	local doneStates = { step1Done, step2Done, step3Done }
	for i, done in doneStates do
		local lbl = stepLabels[i]
		lbl.Text = (if done then "✓ " else "○ ") .. stepTexts[i]
		lbl.TextColor3 = if done then COLOR_GUIDE_DONE else COLOR_TEXT
	end

	if step1Done and step2Done and step3Done then
		task.delay(2.5, function()
			if not guideDismissed then
				guideDismissed = true
				guideFrame.Visible = false
			end
		end)
	end
end

-- ============================================================================
-- Roulette State & Logic
-- ============================================================================
local activeSessionToken = 0
local activeEggModel: Model? = nil
local activeReelTween: Tween? = nil
local activeShieldTween: Tween? = nil
local isRouletteOpen = false
local lastTickSlot = -1
local slotStride = 114

local function clearViewportEgg()
	if activeEggModel then
		activeEggModel:Destroy()
		activeEggModel = nil
	end
end

local function closeRoulette()
	isRouletteOpen = false
	modalRoot.Visible = false
	if activeReelTween then
		activeReelTween:Cancel()
		activeReelTween = nil
	end
	if activeShieldTween then
		activeShieldTween:Cancel()
		activeShieldTween = nil
	end
	clearViewportEgg()
end

skipButton.MouseButton1Click:Connect(function()
	if not skipButton.Active or not isRouletteOpen then
		return
	end
	Remotes.EggRouletteSkip:FireServer()
	closeRoulette()
end)

local function buildEggForViewport(eggId: string, rarity: string): Model
	local asset = AssetRegistry.CloneEggAsset(eggId, 1.3)
	if asset then
		return asset
	end
	return StudModelFactory.BuildEggModel(eggId, rarity, false)
end

local function startRoulette(eggId: string, rarity: string, animalData: any, stripArg: any)
	activeSessionToken += 1
	local myToken = activeSessionToken

	closeRoulette()
	isRouletteOpen = true
	modalRoot.Visible = true

	local rarityColor = EggConfig.GetRarityColor(rarity)
	local eggDisplayName = if typeof(animalData) == "table" and typeof(animalData.EggDisplayName) == "string"
		then animalData.EggDisplayName
		else eggId
	subHeaderLabel.Text = `[{rarity}] {eggDisplayName}`
	subHeaderLabel.TextColor3 = rarityColor

	-- Populate 3D Viewport egg
	local eggModel = buildEggForViewport(eggId, rarity)
	eggModel:PivotTo(CFrame.new(0, 0.4, 0))
	eggModel.Parent = vpWorldModel
	activeEggModel = eggModel

	-- Populate reel strip
	for _, child in reelTrack:GetChildren() do
		child:Destroy()
	end

	local strip: { { eggId: string, rarity: string, eggName: string } } = if typeof(stripArg) == "table"
		then stripArg
		else {}
	if #strip == 0 then
		for _ = 1, 25 do
			table.insert(strip, {
				eggId = eggId,
				rarity = rarity,
				eggName = eggDisplayName,
			})
		end
	end

	local winSlot = math.min(21, #strip)
	local cardWidth = 106
	local cardGap = 8
	slotStride = cardWidth + cardGap
	reelTrack.Size = UDim2.fromOffset(#strip * slotStride, 78)

	for i, entry in strip do
		local card = Instance.new("Frame")
		card.Name = "Slot_" .. tostring(i)
		card.Position = UDim2.fromOffset((i - 1) * slotStride, 0)
		card.Size = UDim2.fromOffset(cardWidth, 78)
		card.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
		card.BorderSizePixel = 0
		card.ZIndex = 13
		card.Parent = reelTrack

		local cCorner = Instance.new("UICorner")
		cCorner.CornerRadius = UDim.new(0, 7)
		cCorner.Parent = card

		local cStroke = Instance.new("UIStroke")
		cStroke.Thickness = if i == winSlot then 2 else 1.2
		cStroke.Color = EggConfig.GetRarityColor(entry.rarity or "Common")
		cStroke.Parent = card

		local rLbl = Instance.new("TextLabel")
		rLbl.BackgroundTransparency = 1
		rLbl.Position = UDim2.fromOffset(6, 6)
		rLbl.Size = UDim2.new(1, -12, 0, 18)
		rLbl.Font = Enum.Font.GothamBold
		rLbl.TextSize = 11
		rLbl.TextColor3 = EggConfig.GetRarityColor(entry.rarity or "Common")
		rLbl.Text = string.upper(entry.rarity or "Common")
		rLbl.ZIndex = 14
		rLbl.Parent = card

		local nLbl = Instance.new("TextLabel")
		nLbl.BackgroundTransparency = 1
		nLbl.Position = UDim2.fromOffset(6, 28)
		nLbl.Size = UDim2.new(1, -12, 0, 42)
		nLbl.Font = Enum.Font.GothamMedium
		nLbl.TextSize = 12
		nLbl.TextWrapped = true
		nLbl.TextColor3 = COLOR_TEXT
		nLbl.Text = entry.eggName or entry.eggId or "Egg"
		nLbl.ZIndex = 14
		nLbl.Parent = card
	end

	local centerOffset = reelWindow.AbsoluteSize.X * 0.5
	if centerOffset <= 0 then
		centerOffset = 290
	end
	local startX = centerOffset - cardWidth * 0.5
	local targetX = centerOffset - ((winSlot - 1) * slotStride + cardWidth * 0.5)
	reelTrack.Position = UDim2.fromOffset(startX, 8)
	lastTickSlot = -1

	local reelTween = TweenService:Create(
		reelTrack,
		TweenInfo.new(REEL_TWEEN_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(targetX, 8) }
	)
	activeReelTween = reelTween
	reelTween:Play()

	reelTween.Completed:Connect(function(state: Enum.PlaybackState)
		if activeSessionToken ~= myToken or state ~= Enum.PlaybackState.Completed then
			return
		end
		winSound:Play()
		subHeaderLabel.Text = `WON: [{rarity}] {eggDisplayName}!`
		task.delay(0.85, function()
			if activeSessionToken == myToken and isRouletteOpen then
				closeRoulette()
			end
		end)
	end)

	-- Golden shield bar
	shieldFill.Size = UDim2.fromScale(1, 1)
	local shieldTween = TweenService:Create(
		shieldFill,
		TweenInfo.new(SHIELD_DURATION, Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(0, 1) }
	)
	activeShieldTween = shieldTween
	shieldTween:Play()

	-- Skip button grace
	skipButton.Active = false
	skipButton.AutoButtonColor = false
	skipButton.BackgroundColor3 = Color3.fromRGB(36, 42, 56)
	skipButton.TextColor3 = COLOR_GUIDE_MUTED
	skipButton.Text = "WAIT..."

	task.delay(SKIP_GRACE_TIME, function()
		if activeSessionToken ~= myToken or not isRouletteOpen then
			return
		end
		skipButton.Active = true
		skipButton.AutoButtonColor = true
		skipButton.BackgroundColor3 = Color3.fromRGB(58, 48, 20)
		skipButton.TextColor3 = COLOR_GOLD
		skipButton.Text = "SKIP"
	end)

	task.delay(SHIELD_DURATION + 0.15, function()
		if activeSessionToken == myToken and isRouletteOpen then
			closeRoulette()
		end
	end)
end

-- ============================================================================
-- Remote & Attribute Bindings
-- ============================================================================
Remotes.EggRouletteStart.OnClientEvent:Connect(function(eggId: string, rarity: string, animalData: any, strip: any)
	startRoulette(eggId, rarity, animalData, strip)
end)

Remotes.EggCarryState.OnClientEvent:Connect(function(carrying: boolean, _zoneNumber: number?, eggRarity: string?)
	carryBanner.Visible = carrying == true
	if carrying then
		local rarityLabel = if typeof(eggRarity) == "string" and eggRarity ~= "" then `[{eggRarity}] ` else ""
		carryLabel.Text = `Take {rarityLabel}Egg to YOUR BASE! Don't die!`
	end
end)

local dangerToken = 0
Remotes.GuardDangerCue.OnClientEvent:Connect(function(arg1: any)
	local active = false
	local intensity = 0.7
	if typeof(arg1) == "number" then
		active = arg1 <= 25
		intensity = 1 - math.clamp(arg1 / 25, 0, 1)
	elseif typeof(arg1) == "boolean" then
		active = arg1
	end

	if not active then
		return
	end

	dangerToken += 1
	local myToken = dangerToken
	dangerOverlay.Visible = true
	dangerStroke.Transparency = math.clamp(0.65 - intensity * 0.45, 0.15, 0.7)
	if not dangerSound.IsPlaying then
		dangerSound:Play()
	end

	local fade = TweenService:Create(
		dangerStroke,
		TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	)
	fade:Play()
	fade.Completed:Connect(function()
		if dangerToken == myToken then
			dangerOverlay.Visible = false
		end
	end)
end)

RunService.RenderStepped:Connect(function(dt: number)
	if not isRouletteOpen then
		return
	end
	raysContainer.Rotation = (raysContainer.Rotation + 28 * dt) % 360

	if activeEggModel then
		local pivot = activeEggModel:GetPivot()
		activeEggModel:PivotTo(pivot * CFrame.Angles(0, math.rad(85 * dt), 0))
	end

	local centerOffset = reelWindow.AbsoluteSize.X * 0.5
	local trackX = reelTrack.Position.X.Offset
	local currentSlot = math.floor((centerOffset - trackX) / slotStride)
	if currentSlot ~= lastTickSlot then
		lastTickSlot = currentSlot
		tickSound:Play()
	end
end)

localPlayer:GetAttributeChangedSignal("CarryingEgg"):Connect(function()
	local carrying = localPlayer:GetAttribute("CarryingEgg") == true
	carryBanner.Visible = carrying
	refreshStarterGuide()
end)

for _, attr in { "Speed", "StoredEggCount", "TotalAnimals" } do
	localPlayer:GetAttributeChangedSignal(attr):Connect(refreshStarterGuide)
end

task.spawn(function()
	local ls = localPlayer:WaitForChild("leaderstats")
	local bz = ls:WaitForChild("BestZone")
	if bz:IsA("IntValue") or bz:IsA("NumberValue") then
		bz.Changed:Connect(refreshStarterGuide)
	end
	refreshStarterGuide()
end)

refreshStarterGuide()
