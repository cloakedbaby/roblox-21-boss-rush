--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: any)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local NOTICE_DURATION = 3.5
local DEFAULT_NOTICE_COLOR = Color3.fromRGB(255, 215, 90)
local EGG_NOTICE_COLOR = Color3.fromRGB(110, 235, 160)
local REVEAL_NOTICE_COLOR = Color3.fromRGB(140, 210, 255)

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

-- Zone 21 client-only reveal
local function isZone21Model(instance: Instance?): boolean
	return instance ~= nil and instance:IsA("Model") and instance:GetAttribute("ZoneNumber") == 21
end

local function applyRevealToPart(part: BasePart)
	if not isBoss21Revealed then
		return
	end
	if part.Name == "HumanoidRootPart" then
		return
	end
	part.LocalTransparencyModifier = -1
end

local function applyRevealToModel(model: Model)
	if not isBoss21Revealed or not isZone21Model(model) then
		return
	end
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			applyRevealToPart(desc)
		end
	end
end

local function revealAllZone21Bosses()
	if not isBoss21Revealed then
		return
	end
	for _, desc in workspace:GetDescendants() do
		if desc:IsA("Model") and isZone21Model(desc) then
			applyRevealToModel(desc)
		end
	end
end

workspace.DescendantAdded:Connect(function(descendant: Instance)
	if not isBoss21Revealed then
		return
	end
	if descendant:IsA("Model") then
		if isZone21Model(descendant) then
			applyRevealToModel(descendant)
		else
			descendant:GetAttributeChangedSignal("ZoneNumber"):Connect(function()
				if isZone21Model(descendant) then
					applyRevealToModel(descendant)
				end
			end)
		end
	elseif descendant:IsA("BasePart") then
		local modelAncestor = descendant:FindFirstAncestorOfClass("Model")
		if isZone21Model(modelAncestor) then
			applyRevealToPart(descendant)
		end
	end
end)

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
	isBoss21Revealed = revealed == true
	if isBoss21Revealed then
		revealAllZone21Bosses()
		showNotice("The Invisible Beast has been revealed!", REVEAL_NOTICE_COLOR)
	end
end)

Remotes.EggHatched.OnClientEvent:Connect(function(petName: string, rarity: string, damageMultiplier: number)
	local multText = string.format("%.2fx", damageMultiplier)
	showNotice(`Hatched [{rarity}] {petName} ({multText} DMG)!`, EGG_NOTICE_COLOR)
end)

Remotes.ZoneNotice.OnClientEvent:Connect(function(message: string, color: Color3?)
	showNotice(message, color)
end)

localPlayer:GetAttributeChangedSignal("HasRevealPass"):Connect(function()
	if localPlayer:GetAttribute("HasRevealPass") == true then
		isBoss21Revealed = true
		revealAllZone21Bosses()
	end
end)

if isBoss21Revealed then
	revealAllZone21Bosses()
end
updateAllGates()
