--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: any)
local GunConfig = require(Shared:WaitForChild("Config"):WaitForChild("GunConfig") :: any)
local UiModalManager = require(script.Parent:WaitForChild("UiModalManager") :: any)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local COLOR_BG = Color3.fromRGB(16, 18, 24)
local COLOR_PANEL = Color3.fromRGB(22, 26, 35)
local COLOR_ROW = Color3.fromRGB(30, 35, 48)
local COLOR_STROKE = Color3.fromRGB(58, 68, 90)
local COLOR_TEXT = Color3.fromRGB(240, 244, 248)
local COLOR_MUTED = Color3.fromRGB(155, 165, 182)
local COLOR_EQUIPPED = Color3.fromRGB(52, 168, 98)
local COLOR_EQUIP = Color3.fromRGB(55, 138, 235)
local COLOR_LOCKED = Color3.fromRGB(85, 92, 108)
local COLOR_BUY = Color3.fromRGB(225, 172, 48)
local COLOR_CLOSE = Color3.fromRGB(190, 68, 68)

type GunEntry = {
	id: string,
	data: { [string]: any },
}

type RowWidgets = {
	id: string,
	data: { [string]: any },
	button: TextButton,
	reqLabel: TextLabel,
}

local equippedGunId: string = ""
local ownedGuns: { [string]: boolean } = {}
local rowWidgets: { RowWidgets } = {}
local leaderstatsConnections: { RBXScriptConnection } = {}

local function parseCsvIntoSet(csv: string): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for token in string.gmatch(csv, "[^,]+") do
		local trimmed = string.match(token, "^%s*(.-)%s*$")
		if trimmed and trimmed ~= "" then
			set[trimmed] = true
		end
	end
	return set
end

local function syncFromAttributes()
	local eqAttr = localPlayer:GetAttribute("EquippedGun")
	if typeof(eqAttr) == "string" then
		equippedGunId = eqAttr
	end

	local csvAttr = localPlayer:GetAttribute("OwnedGunsCsv")
	if typeof(csvAttr) == "string" then
		ownedGuns = parseCsvIntoSet(csvAttr)
	end
end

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

-- Build ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "GunShopGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

-- Compact toggle button above MovementPanel
local toggleButton = Instance.new("TextButton")
toggleButton.Name = "GunShopToggle"
toggleButton.AnchorPoint = Vector2.new(0, 1)
toggleButton.Position = UDim2.new(0, 24, 1, -96)
toggleButton.Size = UDim2.fromOffset(130, 32)
toggleButton.BackgroundColor3 = COLOR_PANEL
toggleButton.BackgroundTransparency = 0.1
toggleButton.BorderSizePixel = 0
toggleButton.Font = Enum.Font.GothamBold
toggleButton.TextSize = 13
toggleButton.TextColor3 = COLOR_TEXT
toggleButton.Text = "GUN SHOP [G]"
toggleButton.Parent = screenGui

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 8)
toggleCorner.Parent = toggleButton

local toggleStroke = Instance.new("UIStroke")
toggleStroke.Thickness = 1.2
toggleStroke.Color = COLOR_EQUIP
toggleStroke.Transparency = 0.25
toggleStroke.Parent = toggleButton

-- Centered 480x380 modal panel
local modalFrame = Instance.new("Frame")
modalFrame.Name = "GunShopPanel"
modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
modalFrame.Position = UDim2.fromScale(0.5, 0.5)
modalFrame.Size = UDim2.fromOffset(480, 380)
modalFrame.BackgroundColor3 = COLOR_BG
modalFrame.BackgroundTransparency = 0.06
modalFrame.BorderSizePixel = 0
modalFrame.Visible = false
modalFrame.Parent = screenGui

UiModalManager.Register("GunShop", modalFrame)

local modalCorner = Instance.new("UICorner")
modalCorner.CornerRadius = UDim.new(0, 12)
modalCorner.Parent = modalFrame

local modalStroke = Instance.new("UIStroke")
modalStroke.Thickness = 1.5
modalStroke.Color = COLOR_STROKE
modalStroke.Parent = modalFrame

-- Header
local headerFrame = Instance.new("Frame")
headerFrame.Name = "Header"
headerFrame.Size = UDim2.new(1, 0, 0, 52)
headerFrame.BackgroundColor3 = COLOR_PANEL
headerFrame.BorderSizePixel = 0
headerFrame.Parent = modalFrame

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 12)
headerCorner.Parent = headerFrame

local headerCover = Instance.new("Frame")
headerCover.Name = "BottomCover"
headerCover.Position = UDim2.new(0, 0, 1, -12)
headerCover.Size = UDim2.new(1, 0, 0, 12)
headerCover.BackgroundColor3 = COLOR_PANEL
headerCover.BorderSizePixel = 0
headerCover.Parent = headerFrame

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "Title"
titleLabel.BackgroundTransparency = 1
titleLabel.Position = UDim2.fromOffset(16, 6)
titleLabel.Size = UDim2.fromOffset(180, 22)
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 18
titleLabel.TextColor3 = COLOR_TEXT
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "ARMORY / GUN SHOP"
titleLabel.Parent = headerFrame

local walletLabel = Instance.new("TextLabel")
walletLabel.Name = "WalletInfo"
walletLabel.BackgroundTransparency = 1
walletLabel.Position = UDim2.fromOffset(16, 28)
walletLabel.Size = UDim2.fromOffset(340, 18)
walletLabel.Font = Enum.Font.GothamSemibold
walletLabel.TextSize = 12
walletLabel.TextColor3 = COLOR_MUTED
walletLabel.TextXAlignment = Enum.TextXAlignment.Left
walletLabel.Text = "Zone 1 | 0 Coins"
walletLabel.Parent = headerFrame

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
closeButton.Parent = headerFrame

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeButton

-- Scrolling gun list
local listFrame = Instance.new("ScrollingFrame")
listFrame.Name = "GunList"
listFrame.Position = UDim2.fromOffset(14, 64)
listFrame.Size = UDim2.new(1, -28, 1, -78)
listFrame.BackgroundTransparency = 1
listFrame.BorderSizePixel = 0
listFrame.ScrollBarThickness = 5
listFrame.ScrollBarImageColor3 = COLOR_STROKE
listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
listFrame.Parent = modalFrame

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 8)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = listFrame

local listPadding = Instance.new("UIPadding")
listPadding.PaddingRight = UDim.new(0, 6)
listPadding.PaddingBottom = UDim.new(0, 4)
listPadding.Parent = listFrame

local function refreshRows()
	local unlockedZone = getLeaderstatNumber("UnlockedZone", 1)
	local coins = getLeaderstatNumber("Coins", 0)
	walletLabel.Text = string.format("Unlocked Zone %d  |  %d Coins", unlockedZone, coins)

	for _, row in rowWidgets do
		local id = row.id
		local data = row.data
		local reqZone = if typeof(data.RequiredZone) == "number" then data.RequiredZone else 1
		local costCoins = if typeof(data.CostCoins) == "number" then data.CostCoins else 0
		local button = row.button

		if equippedGunId == id then
			button.Text = "EQUIPPED"
			button.BackgroundColor3 = COLOR_EQUIPPED
			button.TextColor3 = COLOR_TEXT
			button.Active = false
			button.AutoButtonColor = false
		elseif ownedGuns[id] then
			button.Text = "EQUIP"
			button.BackgroundColor3 = COLOR_EQUIP
			button.TextColor3 = COLOR_TEXT
			button.Active = true
			button.AutoButtonColor = true
		elseif unlockedZone < reqZone then
			button.Text = string.format("LOCKED (Zone %d)", reqZone)
			button.BackgroundColor3 = COLOR_LOCKED
			button.TextColor3 = COLOR_MUTED
			button.Active = false
			button.AutoButtonColor = false
		else
			button.Text = string.format("BUY (%d Coins)", costCoins)
			button.BackgroundColor3 = COLOR_BUY
			button.TextColor3 = Color3.fromRGB(20, 22, 28)
			button.Active = true
			button.AutoButtonColor = true
		end
	end
end

local function buildRows()
	local entries: { GunEntry } = {}
	for id, data in GunConfig do
		if typeof(id) == "string" and typeof(data) == "table" then
			table.insert(entries, { id = id, data = data })
		end
	end

	table.sort(entries, function(a: GunEntry, b: GunEntry): boolean
		local orderA = if typeof(a.data.Order) == "number" then a.data.Order else 999
		local orderB = if typeof(b.data.Order) == "number" then b.data.Order else 999
		if orderA ~= orderB then
			return orderA < orderB
		end
		local zoneA = if typeof(a.data.RequiredZone) == "number" then a.data.RequiredZone else 1
		local zoneB = if typeof(b.data.RequiredZone) == "number" then b.data.RequiredZone else 1
		if zoneA ~= zoneB then
			return zoneA < zoneB
		end
		return a.id < b.id
	end)

	for index, entry in entries do
		local id = entry.id
		local data = entry.data
		local gunName = if typeof(data.Name) == "string" then data.Name else id
		local damage = if typeof(data.Damage) == "number" then data.Damage else 0
		local fireRate = if typeof(data.FireRate) == "number" then data.FireRate else 0
		local magSize = if typeof(data.MagazineSize) == "number" then data.MagazineSize else 0
		local reqZone = if typeof(data.RequiredZone) == "number" then data.RequiredZone else 1
		local costCoins = if typeof(data.CostCoins) == "number" then data.CostCoins else 0

		local rowFrame = Instance.new("Frame")
		rowFrame.Name = "Row_" .. id
		rowFrame.LayoutOrder = index
		rowFrame.Size = UDim2.new(1, 0, 0, 74)
		rowFrame.BackgroundColor3 = COLOR_ROW
		rowFrame.BorderSizePixel = 0
		rowFrame.Parent = listFrame

		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 8)
		rowCorner.Parent = rowFrame

		local rowStroke = Instance.new("UIStroke")
		rowStroke.Thickness = 1
		rowStroke.Color = COLOR_STROKE
		rowStroke.Transparency = 0.45
		rowStroke.Parent = rowFrame

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Name = "GunName"
		nameLabel.BackgroundTransparency = 1
		nameLabel.Position = UDim2.fromOffset(12, 8)
		nameLabel.Size = UDim2.new(1, -164, 0, 22)
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextSize = 15
		nameLabel.TextColor3 = COLOR_TEXT
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.Text = gunName
		nameLabel.Parent = rowFrame

		local statsLabel = Instance.new("TextLabel")
		statsLabel.Name = "Stats"
		statsLabel.BackgroundTransparency = 1
		statsLabel.Position = UDim2.fromOffset(12, 30)
		statsLabel.Size = UDim2.new(1, -164, 0, 18)
		statsLabel.Font = Enum.Font.GothamMedium
		statsLabel.TextSize = 12
		statsLabel.TextColor3 = COLOR_MUTED
		statsLabel.TextXAlignment = Enum.TextXAlignment.Left
		statsLabel.Text = string.format("DMG %d | Rate %.2fs | Mag %d", damage, fireRate, magSize)
		statsLabel.Parent = rowFrame

		local reqLabel = Instance.new("TextLabel")
		reqLabel.Name = "Requirement"
		reqLabel.BackgroundTransparency = 1
		reqLabel.Position = UDim2.fromOffset(12, 48)
		reqLabel.Size = UDim2.new(1, -164, 0, 18)
		reqLabel.Font = Enum.Font.GothamSemibold
		reqLabel.TextSize = 11
		reqLabel.TextColor3 = Color3.fromRGB(190, 200, 218)
		reqLabel.TextXAlignment = Enum.TextXAlignment.Left
		reqLabel.Text = string.format("Zone %d | %d Coins", reqZone, costCoins)
		reqLabel.Parent = rowFrame

		local actionButton = Instance.new("TextButton")
		actionButton.Name = "ActionButton"
		actionButton.AnchorPoint = Vector2.new(1, 0.5)
		actionButton.Position = UDim2.new(1, -12, 0.5, 0)
		actionButton.Size = UDim2.fromOffset(136, 36)
		actionButton.BackgroundColor3 = COLOR_BUY
		actionButton.BorderSizePixel = 0
		actionButton.Font = Enum.Font.GothamBold
		actionButton.TextSize = 12
		actionButton.TextColor3 = COLOR_TEXT
		actionButton.Text = "BUY"
		actionButton.Parent = rowFrame

		local btnCorner = Instance.new("UICorner")
		btnCorner.CornerRadius = UDim.new(0, 7)
		btnCorner.Parent = actionButton

		actionButton.MouseButton1Click:Connect(function()
			if not actionButton.Active then
				return
			end
			local buyOrEquipRemote = Remotes.BuyOrEquipGun
			if buyOrEquipRemote then
				buyOrEquipRemote:FireServer(id)
			end
		end)

		table.insert(rowWidgets, {
			id = id,
			data = data,
			button = actionButton,
			reqLabel = reqLabel,
		})
	end
end

local function setShopVisible(visible: boolean)
	if visible then
		refreshRows()
		UiModalManager.Open("GunShop")
	elseif UiModalManager.IsOpen("GunShop") then
		UiModalManager.CloseAll()
	else
		modalFrame.Visible = false
	end
end

local function toggleShop()
	local isNowOpen = UiModalManager.Toggle("GunShop")
	if isNowOpen then
		refreshRows()
	end
end

toggleButton.MouseButton1Click:Connect(toggleShop)
closeButton.MouseButton1Click:Connect(function()
	UiModalManager.CloseAll()
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.G then
		toggleShop()
	end
end)

if Remotes.OpenGunShop then
	Remotes.OpenGunShop.OnClientEvent:Connect(function(forceOpen: unknown)
		if typeof(forceOpen) == "boolean" then
			setShopVisible(forceOpen)
		else
			setShopVisible(true)
		end
	end)
end

if Remotes.GunInventorySync then
	Remotes.GunInventorySync.OnClientEvent:Connect(function(ownedArg: unknown, equippedArg: unknown)
		if typeof(ownedArg) == "table" then
			local nextOwned: { [string]: boolean } = {}
			for key, value in ownedArg :: { [any]: any } do
				if typeof(key) == "number" and typeof(value) == "string" then
					nextOwned[value] = true
				elseif typeof(key) == "string" and value == true then
					nextOwned[key] = true
				end
			end
			ownedGuns = nextOwned
		elseif typeof(ownedArg) == "string" then
			ownedGuns = parseCsvIntoSet(ownedArg)
		end
		if typeof(equippedArg) == "string" then
			equippedGunId = equippedArg
		end
		refreshRows()
	end)
end

localPlayer:GetAttributeChangedSignal("EquippedGun"):Connect(function()
	syncFromAttributes()
	refreshRows()
end)

localPlayer:GetAttributeChangedSignal("OwnedGunsCsv"):Connect(function()
	syncFromAttributes()
	refreshRows()
end)

local function bindLeaderstats(ls: Instance)
	for _, conn in leaderstatsConnections do
		conn:Disconnect()
	end
	table.clear(leaderstatsConnections)

	local function hookStat(child: Instance)
		if (child.Name == "Coins" or child.Name == "UnlockedZone") and (child:IsA("IntValue") or child:IsA("NumberValue")) then
			table.insert(leaderstatsConnections, child.Changed:Connect(function()
				refreshRows()
			end))
		end
	end

	for _, child in ls:GetChildren() do
		hookStat(child)
	end
	table.insert(leaderstatsConnections, ls.ChildAdded:Connect(hookStat))
	refreshRows()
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

syncFromAttributes()
buildRows()
refreshRows()
