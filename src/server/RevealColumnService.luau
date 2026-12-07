--!strict

local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local REVEAL_COLUMN_TAG = "RevealColumn"
local REVEAL_PRODUCT_ID = 0 -- 0 = Studio free test mode; set Developer Product ID for live 123 Robux purchase

local RevealColumnService = {}
local registeredColumns: { [Instance]: boolean } = {}

local function grantRevealPass(player: Player)
	DataManager.SetRevealPass(player, true)
	Remotes.RevealBoss:FireClient(player, true)
	Remotes.ZoneNotice:FireClient(player, "The Invisible Beast has been revealed!")
end

local function registerColumn(column: Instance)
	if registeredColumns[column] then
		return
	end
	registeredColumns[column] = true

	local promptTarget: Instance? = if column:IsA("BasePart")
		then column
		elseif column:IsA("Model") then column.PrimaryPart or column:FindFirstChildWhichIsA("BasePart")
		else nil
	if not promptTarget then
		return
	end

	local prompt = promptTarget:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Parent = promptTarget
	end

	prompt.ActionText = if REVEAL_PRODUCT_ID == 0
		then "Reveal Zone 21 Boss (Free Test)"
		else "Reveal Zone 21 Boss (123 R$)"
	prompt.ObjectText = "Reveal Column"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false

	prompt.Triggered:Connect(function(player: Player)
		if DataManager.HasRevealPass(player) then
			Remotes.RevealBoss:FireClient(player, true)
			Remotes.ZoneNotice:FireClient(player, "Zone 21 Boss is already revealed!")
			return
		end

		if REVEAL_PRODUCT_ID == 0 then
			grantRevealPass(player)
		else
			MarketplaceService:PromptProductPurchase(player, REVEAL_PRODUCT_ID)
		end
	end)
end

local function syncPlayerReveal(player: Player)
	if DataManager.HasRevealPass(player) then
		Remotes.RevealBoss:FireClient(player, true)
	end

	player:GetAttributeChangedSignal("HasRevealPass"):Connect(function()
		if player:GetAttribute("HasRevealPass") == true then
			Remotes.RevealBoss:FireClient(player, true)
		end
	end)
end

function RevealColumnService.Init()
	for _, column in ipairs(CollectionService:GetTagged(REVEAL_COLUMN_TAG)) do
		registerColumn(column)
	end

	CollectionService:GetInstanceAddedSignal(REVEAL_COLUMN_TAG):Connect(registerColumn)

	if REVEAL_PRODUCT_ID ~= 0 then
		MarketplaceService.ProcessReceipt = function(receiptInfo): Enum.ProductPurchaseDecision
			if receiptInfo.ProductId ~= REVEAL_PRODUCT_ID then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
			if not player then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			grantRevealPass(player)
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end

	Players.PlayerAdded:Connect(syncPlayerReveal)
	for _, player in ipairs(Players:GetPlayers()) do
		syncPlayerReveal(player)
	end
end

return RevealColumnService
