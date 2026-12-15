--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: any)
local GunConfig = require(Shared:WaitForChild("Config"):WaitForChild("GunConfig") :: any)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local COLOR_BG = Color3.fromRGB(16, 18, 24)
local COLOR_TEXT = Color3.fromRGB(240, 244, 248)
local COLOR_MUTED = Color3.fromRGB(150, 160, 175)
local COLOR_ACCENT = Color3.fromRGB(80, 200, 255)
local COLOR_SLIDE = Color3.fromRGB(255, 190, 70)
local COLOR_RELOAD = Color3.fromRGB(255, 110, 90)
local COLOR_HIT_BODY = Color3.fromRGB(255, 255, 255)
local COLOR_HIT_HEADSHOT = Color3.fromRGB(255, 205, 50)
local COLOR_QUALIFIED = Color3.fromRGB(85, 235, 130)
local COLOR_WARN = Color3.fromRGB(255, 145, 70)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MythHud"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

-- Bottom-left: Movement & Dash HUD
local moveFrame = Instance.new("Frame")
moveFrame.Name = "MovementPanel"
moveFrame.AnchorPoint = Vector2.new(0, 1)
moveFrame.Position = UDim2.new(0, 24, 1, -24)
moveFrame.Size = UDim2.fromOffset(210, 64)
moveFrame.BackgroundColor3 = COLOR_BG
moveFrame.BackgroundTransparency = 0.25
moveFrame.BorderSizePixel = 0
moveFrame.Parent = screenGui

local moveCorner = Instance.new("UICorner")
moveCorner.CornerRadius = UDim.new(0, 8)
moveCorner.Parent = moveFrame

local dashLabel = Instance.new("TextLabel")
dashLabel.Name = "DashLabel"
dashLabel.BackgroundTransparency = 1
dashLabel.Position = UDim2.fromOffset(12, 8)
dashLabel.Size = UDim2.new(1, -24, 0, 24)
dashLabel.Font = Enum.Font.GothamBold
dashLabel.TextSize = 18
dashLabel.TextColor3 = COLOR_TEXT
dashLabel.TextXAlignment = Enum.TextXAlignment.Left
dashLabel.Text = "Q [● ●]"
dashLabel.Parent = moveFrame

local stateLabel = Instance.new("TextLabel")
stateLabel.Name = "StateLabel"
stateLabel.BackgroundTransparency = 1
stateLabel.Position = UDim2.fromOffset(12, 34)
stateLabel.Size = UDim2.new(1, -24, 0, 20)
stateLabel.Font = Enum.Font.GothamMedium
stateLabel.TextSize = 13
stateLabel.TextColor3 = COLOR_MUTED
stateLabel.TextXAlignment = Enum.TextXAlignment.Left
stateLabel.Text = "READY"
stateLabel.Parent = moveFrame

-- Bottom-right: Weapon & Ammo HUD
local gunFrame = Instance.new("Frame")
gunFrame.Name = "WeaponPanel"
gunFrame.AnchorPoint = Vector2.new(1, 1)
gunFrame.Position = UDim2.new(1, -24, 1, -24)
gunFrame.Size = UDim2.fromOffset(230, 74)
gunFrame.BackgroundColor3 = COLOR_BG
gunFrame.BackgroundTransparency = 0.25
gunFrame.BorderSizePixel = 0
gunFrame.Visible = false
gunFrame.Parent = screenGui

local gunCorner = Instance.new("UICorner")
gunCorner.CornerRadius = UDim.new(0, 8)
gunCorner.Parent = gunFrame

local gunNameLabel = Instance.new("TextLabel")
gunNameLabel.Name = "GunNameLabel"
gunNameLabel.BackgroundTransparency = 1
gunNameLabel.Position = UDim2.fromOffset(12, 8)
gunNameLabel.Size = UDim2.new(1, -24, 0, 20)
gunNameLabel.Font = Enum.Font.GothamMedium
gunNameLabel.TextSize = 14
gunNameLabel.TextColor3 = COLOR_MUTED
gunNameLabel.TextXAlignment = Enum.TextXAlignment.Right
gunNameLabel.Text = ""
gunNameLabel.Parent = gunFrame

local ammoLabel = Instance.new("TextLabel")
ammoLabel.Name = "AmmoLabel"
ammoLabel.BackgroundTransparency = 1
ammoLabel.Position = UDim2.fromOffset(12, 28)
ammoLabel.Size = UDim2.new(1, -24, 0, 28)
ammoLabel.Font = Enum.Font.GothamBold
ammoLabel.TextSize = 24
ammoLabel.TextColor3 = COLOR_TEXT
ammoLabel.TextXAlignment = Enum.TextXAlignment.Right
ammoLabel.Text = "0 / 0"
ammoLabel.Parent = gunFrame

local reloadLabel = Instance.new("TextLabel")
reloadLabel.Name = "ReloadLabel"
reloadLabel.BackgroundTransparency = 1
reloadLabel.Position = UDim2.fromOffset(12, 54)
reloadLabel.Size = UDim2.new(1, -24, 0, 16)
reloadLabel.Font = Enum.Font.GothamBold
reloadLabel.TextSize = 11
reloadLabel.TextColor3 = COLOR_RELOAD
reloadLabel.TextXAlignment = Enum.TextXAlignment.Right
reloadLabel.Text = "RELOADING..."
reloadLabel.Visible = false
reloadLabel.Parent = gunFrame

-- Boss Credit Qualification Indicator (top-center below NoticeBanner)
local creditFrame = Instance.new("Frame")
creditFrame.Name = "BossCreditPanel"
creditFrame.AnchorPoint = Vector2.new(0.5, 0)
creditFrame.Position = UDim2.new(0.5, 0, 0, 122)
creditFrame.Size = UDim2.fromOffset(290, 34)
creditFrame.BackgroundColor3 = COLOR_BG
creditFrame.BackgroundTransparency = 0.22
creditFrame.BorderSizePixel = 0
creditFrame.Visible = false
creditFrame.Parent = screenGui

local creditCorner = Instance.new("UICorner")
creditCorner.CornerRadius = UDim.new(0, 8)
creditCorner.Parent = creditFrame

local creditStroke = Instance.new("UIStroke")
creditStroke.Thickness = 1.2
creditStroke.Color = COLOR_ACCENT
creditStroke.Parent = creditFrame

local creditLabel = Instance.new("TextLabel")
creditLabel.Name = "CreditText"
creditLabel.BackgroundTransparency = 1
creditLabel.Size = UDim2.fromScale(1, 1)
creditLabel.Font = Enum.Font.GothamBold
creditLabel.TextSize = 13
creditLabel.TextColor3 = COLOR_TEXT
creditLabel.Text = "Boss Damage: 0% / 15%"
creditLabel.Parent = creditFrame

-- Center: Minimal Crosshair + Hitmarker
local centerContainer = Instance.new("Frame")
centerContainer.Name = "CrosshairContainer"
centerContainer.AnchorPoint = Vector2.new(0.5, 0.5)
centerContainer.Position = UDim2.fromScale(0.5, 0.5)
centerContainer.Size = UDim2.fromOffset(32, 32)
centerContainer.BackgroundTransparency = 1
centerContainer.Parent = screenGui

local function makeCrosshairTick(name: string, pos: UDim2, size: UDim2)
	local tick = Instance.new("Frame")
	tick.Name = name
	tick.AnchorPoint = Vector2.new(0.5, 0.5)
	tick.Position = pos
	tick.Size = size
	tick.BackgroundColor3 = COLOR_TEXT
	tick.BackgroundTransparency = 0.15
	tick.BorderSizePixel = 0
	tick.Parent = centerContainer
end

makeCrosshairTick("Dot", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(2, 2))
makeCrosshairTick("Top", UDim2.new(0.5, 0, 0.5, -7), UDim2.fromOffset(2, 5))
makeCrosshairTick("Bottom", UDim2.new(0.5, 0, 0.5, 7), UDim2.fromOffset(2, 5))
makeCrosshairTick("Left", UDim2.new(0.5, -7, 0.5, 0), UDim2.fromOffset(5, 2))
makeCrosshairTick("Right", UDim2.new(0.5, 7, 0.5, 0), UDim2.fromOffset(5, 2))

local hitmarkerTicks: { Frame } = {}
local hitmarkerSpecs = {
	{ pos = UDim2.new(0.5, -6, 0.5, -6), rot = 45 },
	{ pos = UDim2.new(0.5, 6, 0.5, -6), rot = -45 },
	{ pos = UDim2.new(0.5, -6, 0.5, 6), rot = -45 },
	{ pos = UDim2.new(0.5, 6, 0.5, 6), rot = 45 },
}

for i, spec in hitmarkerSpecs do
	local hm = Instance.new("Frame")
	hm.Name = `Hitmarker_{i}`
	hm.AnchorPoint = Vector2.new(0.5, 0.5)
	hm.Position = spec.pos
	hm.Size = UDim2.fromOffset(2, 8)
	hm.Rotation = spec.rot
	hm.BackgroundColor3 = COLOR_HIT_BODY
	hm.BackgroundTransparency = 1
	hm.BorderSizePixel = 0
	hm.Parent = centerContainer
	table.insert(hitmarkerTicks, hm)
end

local activeHitTweens: { Tween } = {}

local function flashHitmarker(isHeadshot: boolean)
	for _, tween in activeHitTweens do
		tween:Cancel()
	end
	table.clear(activeHitTweens)

	local color = if isHeadshot then COLOR_HIT_HEADSHOT else COLOR_HIT_BODY
	local tweenInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	for _, tick in hitmarkerTicks do
		tick.BackgroundColor3 = color
		tick.BackgroundTransparency = 0
		local tween = TweenService:Create(tick, tweenInfo, { BackgroundTransparency = 1 })
		table.insert(activeHitTweens, tween)
		tween:Play()
	end
end

local function updateMovementHud()
	local charges = localPlayer:GetAttribute("DashCharges")
	local maxCharges = localPlayer:GetAttribute("MaxDashCharges")
	local currentCount = if typeof(charges) == "number" then charges else 0
	local totalCount = if typeof(maxCharges) == "number" then maxCharges else 2

	local pips = table.create(totalCount, "○")
	for i = 1, math.clamp(currentCount, 0, totalCount) do
		pips[i] = "●"
	end
	dashLabel.Text = `Q [{table.concat(pips, " ")}]`

	local sliding = localPlayer:GetAttribute("IsSliding") == true
	local sprinting = localPlayer:GetAttribute("IsSprinting") == true

	if sliding then
		stateLabel.Text = "SLIDING"
		stateLabel.TextColor3 = COLOR_SLIDE
	elseif sprinting then
		stateLabel.Text = "SPRINTING"
		stateLabel.TextColor3 = COLOR_ACCENT
	else
		stateLabel.Text = "READY"
		stateLabel.TextColor3 = COLOR_MUTED
	end
end

local function updateWeaponHud()
	local gunIdAttr = localPlayer:GetAttribute("EquippedGunId")
	local gunId = if typeof(gunIdAttr) == "string" then gunIdAttr else ""
	if gunId == "" then
		gunFrame.Visible = false
		return
	end

	gunFrame.Visible = true
	local gun = GunConfig.GetGun(gunId)
	gunNameLabel.Text = if gun and gun.Name then gun.Name else gunId

	local ammoAttr = localPlayer:GetAttribute("GunAmmo")
	local maxAttr = localPlayer:GetAttribute("GunMaxAmmo")
	local ammo = if typeof(ammoAttr) == "number" then ammoAttr else 0
	local maxMag = if typeof(maxAttr) == "number" then maxAttr else 0
	ammoLabel.Text = `{ammo} / {maxMag}`

	local reloading = localPlayer:GetAttribute("GunReloading") == true
	reloadLabel.Visible = reloading
end

local creditToken = 0
Remotes.BossCreditSync.OnClientEvent:Connect(
	function(zone: number, damagePct: number, inRange: boolean, qualified: boolean)
		if zone == 21 and localPlayer:GetAttribute("HasRevealPass") ~= true then
			creditFrame.Visible = false
			return
		end

		creditToken += 1
		local myToken = creditToken
		local pct = math.clamp(math.floor(damagePct * 100 + 0.5), 0, 100)

		if not inRange then
			creditLabel.Text = `Zone {zone} Boss: {pct}% — Move Closer!`
			creditLabel.TextColor3 = COLOR_WARN
			creditStroke.Color = COLOR_WARN
		elseif qualified then
			creditLabel.Text = `Zone {zone} Boss: {pct}% / 15% ✓ QUALIFIED`
			creditLabel.TextColor3 = COLOR_QUALIFIED
			creditStroke.Color = COLOR_QUALIFIED
		else
			creditLabel.Text = `Zone {zone} Boss: {pct}% / 15%`
			creditLabel.TextColor3 = COLOR_TEXT
			creditStroke.Color = COLOR_ACCENT
		end

		creditFrame.Visible = true
		task.delay(4.0, function()
			if creditToken == myToken then
				creditFrame.Visible = false
			end
		end)
	end
)

localPlayer:GetAttributeChangedSignal("DashCharges"):Connect(updateMovementHud)
localPlayer:GetAttributeChangedSignal("MaxDashCharges"):Connect(updateMovementHud)
localPlayer:GetAttributeChangedSignal("IsSprinting"):Connect(updateMovementHud)
localPlayer:GetAttributeChangedSignal("IsSliding"):Connect(updateMovementHud)

localPlayer:GetAttributeChangedSignal("EquippedGunId"):Connect(updateWeaponHud)
localPlayer:GetAttributeChangedSignal("GunAmmo"):Connect(updateWeaponHud)
localPlayer:GetAttributeChangedSignal("GunMaxAmmo"):Connect(updateWeaponHud)
localPlayer:GetAttributeChangedSignal("GunReloading"):Connect(updateWeaponHud)

Remotes.HitConfirm.OnClientEvent:Connect(function(_damage: number, isHeadshot: boolean, _isKill: boolean)
	flashHitmarker(isHeadshot)
end)

updateMovementHud()
updateWeaponHud()
