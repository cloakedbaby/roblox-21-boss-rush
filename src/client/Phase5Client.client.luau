--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: any)
local BaseUpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("BaseUpgradeConfig") :: any)
local ZoneConfig = require(Shared:WaitForChild("Config"):WaitForChild("ZoneConfig") :: any)
local UiModalManager = require(script.Parent:WaitForChild("UiModalManager") :: any)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local COLOR_BG = Color3.fromRGB(16, 18, 24)
local COLOR_PANEL = Color3.fromRGB(22, 26, 35)
local COLOR_ROW = Color3.fromRGB(30, 35, 48)
local COLOR_STROKE = Color3.fromRGB(58, 68, 90)
local COLOR_TEXT = Color3.fromRGB(240, 244, 248)
local COLOR_MUTED = Color3.fromRGB(155, 165, 182)
local COLOR_ACCENT = Color3.fromRGB(80, 245, 220)
local COLOR_ZONE_OPEN = Color3.fromRGB(55, 138, 235)
local COLOR_AFFORD = Color3.fromRGB(52, 168, 98)
local COLOR_NO_COINS = Color3.fromRGB(52, 60, 78)
local COLOR_LOCKED = Color3.fromRGB(85, 92, 108)
local COLOR_GOLD = Color3.fromRGB(255, 215, 90)
local COLOR_CLOSE = Color3.fromRGB(190, 68, 68)

local MAX_ZONE = 21

type ZoneRowWidgets = {
	zoneNumber: number,
	rowFrame: Frame,
	button: TextButton,
}

local leaderstatsConns: { RBXScriptConnection } = {}
local zoneRows: { ZoneRowWidgets } = {}

local function getLeaderstatNumber(statName: string, defaultValue: number): number
	local ls = localPlayer:FindFirstChild("leaderstats")
	if not ls then
		return defaultValue
	end
	local stat = ls:FindFirstChild(statName)
	if stat and (stat:IsA("IntValue") or stat:IsA("NumberValue")) then
		return stat.Value
	end
	return defaultValue
end

local function getAttrNumber(attrName: string, defaultValue: number): number
	local val = localPlayer:GetAttribute(attrName)
	if typeof(val) == "number" then
		return val
	end
	return defaultValue
end

-- Build Phase5Hud ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "Phase5Hud"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

-- Top-left ProgressionCard below Roblox CoreGui topbar & chat toast (0, 16, 0, 110)
local progressionCard = Instance.new("Frame")
progressionCard.Name = "ProgressionCard"
progressionCard.Position = UDim2.new(0, 16, 0, 110)
progressionCard.Size = UDim2.fromOffset(260, 96)
progressionCard.BackgroundColor3 = COLOR_BG
progressionCard.BackgroundTransparency = 0.2
progressionCard.BorderSizePixel = 0
progressionCard.Parent = screenGui

local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius = UDim.new(0, 8)
cardCorner.Parent = progressionCard

local cardStroke = Instance.new("UIStroke")
cardStroke.Thickness = 1.3
cardStroke.Color = COLOR_ACCENT
cardStroke.Transparency = 0.35
cardStroke.Parent = progressionCard

local baseLabel = Instance.new("TextLabel")
baseLabel.Name = "BaseLabel"
baseLabel.BackgroundTransparency = 1
baseLabel.Position = UDim2.fromOffset(10, 6)
baseLabel.Size = UDim2.new(1, -20, 0, 18)
baseLabel.Font = Enum.Font.GothamBold
baseLabel.TextSize = 13
baseLabel.TextColor3 = COLOR_ACCENT
baseLabel.TextXAlignment = Enum.TextXAlignment.Left
baseLabel.TextTruncate = Enum.TextTruncate.AtEnd
baseLabel.Text = "Base Lv. 1"
baseLabel.Parent = progressionCard

local multLabel = Instance.new("TextLabel")
multLabel.Name = "MultipliersLabel"
multLabel.BackgroundTransparency = 1
multLabel.Position = UDim2.fromOffset(10, 25)
multLabel.Size = UDim2.new(1, -20, 0, 16)
multLabel.Font = Enum.Font.GothamSemibold
multLabel.TextSize = 11
multLabel.TextColor3 = COLOR_TEXT
multLabel.TextXAlignment = Enum.TextXAlignment.Left
multLabel.TextTruncate = Enum.TextTruncate.AtEnd
multLabel.Text = "Power 1.00x | Coins 1.00x"
multLabel.Parent = progressionCard

local petLabel = Instance.new("TextLabel")
petLabel.Name = "PetLabel"
petLabel.BackgroundTransparency = 1
petLabel.Position = UDim2.fromOffset(10, 43)
petLabel.Size = UDim2.new(1, -20, 0, 16)
petLabel.Font = Enum.Font.GothamSemibold
petLabel.TextSize = 11
petLabel.TextColor3 = COLOR_MUTED
petLabel.TextXAlignment = Enum.TextXAlignment.Left
petLabel.TextTruncate = Enum.TextTruncate.AtEnd
petLabel.Text = "Pet: None | 1.00x DMG"
petLabel.Parent = progressionCard

local upgradeCostLabel = Instance.new("TextLabel")
upgradeCostLabel.Name = "UpgradeCostLabel"
upgradeCostLabel.BackgroundTransparency = 1
upgradeCostLabel.Position = UDim2.fromOffset(10, 64)
upgradeCostLabel.Size = UDim2.fromOffset(118, 24)
upgradeCostLabel.Font = Enum.Font.GothamSemibold
upgradeCostLabel.TextSize = 11
upgradeCostLabel.TextColor3 = COLOR_GOLD
upgradeCostLabel.TextXAlignment = Enum.TextXAlignment.Left
upgradeCostLabel.TextTruncate = Enum.TextTruncate.AtEnd
upgradeCostLabel.Text = "Next: 250 Coins"
upgradeCostLabel.Parent = progressionCard

local upgradeButton = Instance.new("TextButton")
upgradeButton.Name = "UpgradeBaseButton"
upgradeButton.AnchorPoint = Vector2.new(1, 1)
upgradeButton.Position = UDim2.new(1, -10, 1, -7)
upgradeButton.Size = UDim2.fromOffset(120, 26)
upgradeButton.BackgroundColor3 = COLOR_AFFORD
upgradeButton.BorderSizePixel = 0
upgradeButton.Font = Enum.Font.GothamBold
upgradeButton.TextSize = 12
upgradeButton.TextColor3 = COLOR_TEXT
upgradeButton.Text = "Upgrade Base"
upgradeButton.Parent = progressionCard

local upgradeBtnCorner = Instance.new("UICorner")
upgradeBtnCorner.CornerRadius = UDim.new(0, 6)
upgradeBtnCorner.Parent = upgradeButton

upgradeButton.MouseButton1Click:Connect(function()
	if not upgradeButton.Active then
		return
	end
	local remote = Remotes.RequestBaseUpgrade
	if remote then
		remote:FireServer()
	end
end)

-- Bottom-left ZONES [T] button beside GUN SHOP [G] (which is at 0, 24, 1, -96, width 130)
local zonesToggleButton = Instance.new("TextButton")
zonesToggleButton.Name = "ZonesToggle"
zonesToggleButton.AnchorPoint = Vector2.new(0, 1)
zonesToggleButton.Position = UDim2.new(0, 164, 1, -96)
zonesToggleButton.Size = UDim2.fromOffset(120, 32)
zonesToggleButton.BackgroundColor3 = COLOR_PANEL
zonesToggleButton.BackgroundTransparency = 0.1
zonesToggleButton.BorderSizePixel = 0
zonesToggleButton.Font = Enum.Font.GothamBold
zonesToggleButton.TextSize = 13
zonesToggleButton.TextColor3 = COLOR_TEXT
zonesToggleButton.Text = "ZONES [T]"
zonesToggleButton.Parent = screenGui

local zonesToggleCorner = Instance.new("UICorner")
zonesToggleCorner.CornerRadius = UDim.new(0, 8)
zonesToggleCorner.Parent = zonesToggleButton

local zonesToggleStroke = Instance.new("UIStroke")
zonesToggleStroke.Thickness = 1.2
zonesToggleStroke.Color = COLOR_ACCENT
zonesToggleStroke.Transparency = 0.25
zonesToggleStroke.Parent = zonesToggleButton

-- Centered ZoneTeleportPanel (0..21)
local zonePanel = Instance.new("Frame")
zonePanel.Name = "ZoneTeleportPanel"
zonePanel.AnchorPoint = Vector2.new(0.5, 0.5)
zonePanel.Position = UDim2.fromScale(0.5, 0.5)
zonePanel.Size = UDim2.fromOffset(440, 400)
zonePanel.BackgroundColor3 = COLOR_BG
zonePanel.BackgroundTransparency = 0.06
zonePanel.BorderSizePixel = 0
zonePanel.Visible = false
zonePanel.Parent = screenGui

UiModalManager.Register("ZoneTeleport", zonePanel)

local zonePanelCorner = Instance.new("UICorner")
zonePanelCorner.CornerRadius = UDim.new(0, 12)
zonePanelCorner.Parent = zonePanel

local zonePanelStroke = Instance.new("UIStroke")
zonePanelStroke.Thickness = 1.5
zonePanelStroke.Color = COLOR_STROKE
zonePanelStroke.Parent = zonePanel

local panelHeader = Instance.new("Frame")
panelHeader.Name = "Header"
panelHeader.Size = UDim2.new(1, 0, 0, 52)
panelHeader.BackgroundColor3 = COLOR_PANEL
panelHeader.BorderSizePixel = 0
panelHeader.Parent = zonePanel

local panelHeaderCorner = Instance.new("UICorner")
panelHeaderCorner.CornerRadius = UDim.new(0, 12)
panelHeaderCorner.Parent = panelHeader

local panelHeaderCover = Instance.new("Frame")
panelHeaderCover.Name = "BottomCover"
panelHeaderCover.Position = UDim2.new(0, 0, 1, -12)
panelHeaderCover.Size = UDim2.new(1, 0, 0, 12)
panelHeaderCover.BackgroundColor3 = COLOR_PANEL
panelHeaderCover.BorderSizePixel = 0
panelHeaderCover.Parent = panelHeader

local panelTitle = Instance.new("TextLabel")
panelTitle.Name = "Title"
panelTitle.BackgroundTransparency = 1
panelTitle.Position = UDim2.fromOffset(16, 6)
panelTitle.Size = UDim2.fromOffset(240, 22)
panelTitle.Font = Enum.Font.GothamBold
panelTitle.TextSize = 18
panelTitle.TextColor3 = COLOR_TEXT
panelTitle.TextXAlignment = Enum.TextXAlignment.Left
panelTitle.Text = "ZONE FAST TRAVEL"
panelTitle.Parent = panelHeader

local panelSubtitle = Instance.new("TextLabel")
panelSubtitle.Name = "UnlockedInfo"
panelSubtitle.BackgroundTransparency = 1
panelSubtitle.Position = UDim2.fromOffset(16, 28)
panelSubtitle.Size = UDim2.fromOffset(300, 18)
panelSubtitle.Font = Enum.Font.GothamSemibold
panelSubtitle.TextSize = 12
panelSubtitle.TextColor3 = COLOR_MUTED
panelSubtitle.TextXAlignment = Enum.TextXAlignment.Left
panelSubtitle.Text = "Unlocked Zone 1 / 21"
panelSubtitle.Parent = panelHeader

local closeButton = Instance.new("TextButton")
closeButton.Name = "Close"
closeButton.AnchorPoint = Vector2.new(1, 0.5)
closeButton.Position = UDim2.new(1, -12, 0.5, 0)
closeButton.Size = UDim2.fromOffset(72, 28)
closeButton.BackgroundColor3 = COLOR_CLOSE
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 12
closeButton.TextColor3 = COLOR_TEXT
closeButton.Text = "CLOSE"
closeButton.Parent = panelHeader

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeButton

local zoneListFrame = Instance.new("ScrollingFrame")
zoneListFrame.Name = "ZoneList"
zoneListFrame.Position = UDim2.fromOffset(14, 62)
zoneListFrame.Size = UDim2.new(1, -28, 1, -74)
zoneListFrame.BackgroundTransparency = 1
zoneListFrame.BorderSizePixel = 0
zoneListFrame.ScrollBarThickness = 5
zoneListFrame.ScrollBarImageColor3 = COLOR_STROKE
zoneListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
zoneListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
zoneListFrame.Parent = zonePanel

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 6)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = zoneListFrame

local listPadding = Instance.new("UIPadding")
listPadding.PaddingRight = UDim.new(0, 6)
listPadding.PaddingBottom = UDim.new(0, 4)
listPadding.Parent = zoneListFrame

local function refreshZoneRows()
	local unlockedZone = getLeaderstatNumber("UnlockedZone", 1)
	panelSubtitle.Text = string.format("Unlocked Zone %d / %d", math.clamp(unlockedZone, 1, MAX_ZONE), MAX_ZONE)

	for _, row in zoneRows do
		local isUnlocked = row.zoneNumber == 0 or unlockedZone >= row.zoneNumber
		local btn = row.button
		if isUnlocked then
			btn.Text = "TELEPORT"
			btn.BackgroundColor3 = if row.zoneNumber == 0 then COLOR_AFFORD else COLOR_ZONE_OPEN
			btn.TextColor3 = COLOR_TEXT
			btn.Active = true
			btn.AutoButtonColor = true
		else
			btn.Text = "LOCKED"
			btn.BackgroundColor3 = COLOR_LOCKED
			btn.TextColor3 = COLOR_MUTED
			btn.Active = false
			btn.AutoButtonColor = false
		end
	end
end

local function setZonePanelVisible(visible: boolean)
	if visible then
		refreshZoneRows()
		UiModalManager.Open("ZoneTeleport")
	elseif UiModalManager.IsOpen("ZoneTeleport") then
		UiModalManager.CloseAll()
	else
		zonePanel.Visible = false
	end
end

local function toggleZonePanel()
	local isNowOpen = UiModalManager.Toggle("ZoneTeleport")
	if isNowOpen then
		refreshZoneRows()
	end
end

local function buildZoneRows()
	for zoneNumber = 0, MAX_ZONE do
		local rowFrame = Instance.new("Frame")
		rowFrame.Name = "ZoneRow_" .. tostring(zoneNumber)
		rowFrame.LayoutOrder = zoneNumber + 1
		rowFrame.Size = UDim2.new(1, 0, 0, 52)
		rowFrame.BackgroundColor3 = COLOR_ROW
		rowFrame.BorderSizePixel = 0
		rowFrame.Parent = zoneListFrame

		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 8)
		rowCorner.Parent = rowFrame

		local rowStroke = Instance.new("UIStroke")
		rowStroke.Thickness = 1
		rowStroke.Color = COLOR_STROKE
		rowStroke.Transparency = 0.45
		rowStroke.Parent = rowFrame

		local titleText = "Zone 0 — Starter Base"
		local subText = "Training, Armory, Eggs & Base Upgrades"
		if zoneNumber > 0 then
			local zoneData = ZoneConfig[zoneNumber]
			if zoneData then
				titleText = string.format("Zone %d — %s", zoneNumber, zoneData.Name)
				subText = string.format(
					"Boss: %s (%d HP | %d Coins)",
					zoneData.BossName,
					zoneData.BossHP,
					zoneData.RewardCoins
				)
			else
				titleText = string.format("Zone %d", zoneNumber)
				subText = "Boss Arena"
			end
		end

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Name = "ZoneName"
		nameLabel.BackgroundTransparency = 1
		nameLabel.Position = UDim2.fromOffset(12, 6)
		nameLabel.Size = UDim2.new(1, -132, 0, 20)
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextSize = 14
		nameLabel.TextColor3 = COLOR_TEXT
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.Text = titleText
		nameLabel.Parent = rowFrame

		local infoLabel = Instance.new("TextLabel")
		infoLabel.Name = "ZoneInfo"
		infoLabel.BackgroundTransparency = 1
		infoLabel.Position = UDim2.fromOffset(12, 26)
		infoLabel.Size = UDim2.new(1, -132, 0, 18)
		infoLabel.Font = Enum.Font.GothamMedium
		infoLabel.TextSize = 11
		infoLabel.TextColor3 = COLOR_MUTED
		infoLabel.TextXAlignment = Enum.TextXAlignment.Left
		infoLabel.TextTruncate = Enum.TextTruncate.AtEnd
		infoLabel.Text = subText
		infoLabel.Parent = rowFrame

		local tpButton = Instance.new("TextButton")
		tpButton.Name = "TeleportButton"
		tpButton.AnchorPoint = Vector2.new(1, 0.5)
		tpButton.Position = UDim2.new(1, -10, 0.5, 0)
		tpButton.Size = UDim2.fromOffset(102, 32)
		tpButton.BackgroundColor3 = COLOR_ZONE_OPEN
		tpButton.BorderSizePixel = 0
		tpButton.Font = Enum.Font.GothamBold
		tpButton.TextSize = 12
		tpButton.TextColor3 = COLOR_TEXT
		tpButton.Text = "TELEPORT"
		tpButton.Parent = rowFrame

		local tpCorner = Instance.new("UICorner")
		tpCorner.CornerRadius = UDim.new(0, 7)
		tpCorner.Parent = tpButton

		tpButton.MouseButton1Click:Connect(function()
			if not tpButton.Active then
				return
			end
			local remote = Remotes.TeleportToZone
			if remote then
				remote:FireServer(zoneNumber)
			end
			setZonePanelVisible(false)
		end)

		table.insert(zoneRows, {
			zoneNumber = zoneNumber,
			rowFrame = rowFrame,
			button = tpButton,
		})
	end
end

zonesToggleButton.MouseButton1Click:Connect(toggleZonePanel)
closeButton.MouseButton1Click:Connect(function()
	UiModalManager.CloseAll()
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.T then
		toggleZonePanel()
	end
end)

local function refreshProgressionCard()
	local baseLevel = math.max(1, math.floor(getAttrNumber("BaseLevel", 1)))
	local currentTier = BaseUpgradeConfig[baseLevel]
	local nextTier = BaseUpgradeConfig[baseLevel + 1]

	local title = if currentTier and typeof(currentTier.Title) == "string"
		then currentTier.Title
		else "Starter Base"
	local defaultPower = if currentTier and typeof(currentTier.PowerMultiplier) == "number"
		then currentTier.PowerMultiplier
		else 1.0
	local defaultCoin = if currentTier and typeof(currentTier.CoinMultiplier) == "number"
		then currentTier.CoinMultiplier
		else 1.0
	local defaultMaxHp = if currentTier and typeof(currentTier.MaxHealthBonus) == "number"
		then currentTier.MaxHealthBonus
		else 0

	local powerMult = getAttrNumber("BasePowerMultiplier", defaultPower)
	local coinMult = getAttrNumber("BaseCoinMultiplier", defaultCoin)
	local maxHpBonus = math.floor(getAttrNumber("BaseMaxHealthBonus", defaultMaxHp))

	baseLabel.Text = string.format("Base Lv.%d — %s", baseLevel, title)
	multLabel.Text = string.format("Power %.2fx | Coins %.2fx | +%d HP", powerMult, coinMult, maxHpBonus)

	local petAttr = localPlayer:GetAttribute("EquippedPetName")
	local petName = if typeof(petAttr) == "string" and petAttr ~= "" then petAttr else "None"
	local petDmg = getAttrNumber("PetDamageMultiplier", 1.0)
	petLabel.Text = string.format("Pet: %s  |  %.2fx DMG", petName, petDmg)
	petLabel.TextColor3 = if petName == "None" then COLOR_MUTED else COLOR_GOLD

	local coins = getLeaderstatNumber("Coins", 0)
	if nextTier then
		local cost = nextTier.CostCoins
		local canAfford = coins >= cost
		if canAfford then
			upgradeCostLabel.Text = string.format("Next: %d Coins", cost)
			upgradeCostLabel.TextColor3 = COLOR_GOLD
		else
			upgradeCostLabel.Text = "Need +" .. (cost - coins) .. " Coins"
			upgradeCostLabel.TextColor3 = COLOR_MUTED
		end
		upgradeButton.Text = "Upgrade Base"
		upgradeButton.Active = canAfford
		upgradeButton.AutoButtonColor = canAfford
		upgradeButton.BackgroundColor3 = if canAfford then COLOR_AFFORD else COLOR_NO_COINS
		upgradeButton.TextColor3 = if canAfford then COLOR_TEXT else COLOR_MUTED
	else
		upgradeCostLabel.Text = "MAX LEVEL"
		upgradeCostLabel.TextColor3 = COLOR_ACCENT
		upgradeButton.Text = "Max Base"
		upgradeButton.Active = false
		upgradeButton.AutoButtonColor = false
		upgradeButton.BackgroundColor3 = COLOR_LOCKED
		upgradeButton.TextColor3 = COLOR_MUTED
	end
end

local function bindLeaderstats(ls: Instance)
	for _, conn in leaderstatsConns do
		conn:Disconnect()
	end
	table.clear(leaderstatsConns)

	local function hookStat(child: Instance)
		if not (child:IsA("IntValue") or child:IsA("NumberValue")) then
			return
		end
		if child.Name == "UnlockedZone" then
			table.insert(leaderstatsConns, child.Changed:Connect(refreshZoneRows))
			refreshZoneRows()
		elseif child.Name == "Coins" then
			table.insert(leaderstatsConns, child.Changed:Connect(refreshProgressionCard))
			refreshProgressionCard()
		end
	end

	for _, child in ls:GetChildren() do
		hookStat(child)
	end
	table.insert(leaderstatsConns, ls.ChildAdded:Connect(hookStat))
	refreshZoneRows()
	refreshProgressionCard()
end

local existingLeaderstats = localPlayer:FindFirstChild("leaderstats")
if existingLeaderstats then
	bindLeaderstats(existingLeaderstats)
end

localPlayer.ChildAdded:Connect(function(child: Instance)
	if child.Name == "leaderstats" then
		bindLeaderstats(child)
	end
end)

local attributeSignals = {
	"BaseLevel",
	"BasePowerMultiplier",
	"BaseCoinMultiplier",
	"BaseMaxHealthBonus",
	"EquippedPetName",
	"PetDamageMultiplier",
}

for _, attrName in attributeSignals do
	localPlayer:GetAttributeChangedSignal(attrName):Connect(refreshProgressionCard)
end

buildZoneRows()
refreshZoneRows()
refreshProgressionCard()
