--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: any)
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry") :: any)
local StudModelFactory = require(Shared:WaitForChild("StudModelFactory") :: any)
local EggConfig = require(Shared:WaitForChild("Config"):WaitForChild("EggConfig") :: any)

local localPlayer = Players.LocalPlayer

local MAX_PEDESTALS = 30
local MAX_INCUBATORS = 6
local OWN_PLOT_CULL_DIST = 120
local OTHER_PLOT_CULL_DIST = 55
local CULL_CHECK_INTERVAL = 0.25

local COLOR_CASH = Color3.fromRGB(85, 240, 125)
local COLOR_EGG = Color3.fromRGB(255, 220, 90)
local COLOR_BEACON = Color3.fromRGB(70, 225, 255)
local COLOR_BEACON_CARRY = Color3.fromRGB(255, 210, 60)

type PlotVisualState = {
	plotIndex: number,
	folder: Folder,
	animalModels: { [number]: Model },
	eggModels: { [number]: Model },
	cashLabel: TextLabel?,
	lastPendingCash: number,
	culled: boolean,
}

local visualsRoot = Instance.new("Folder")
visualsRoot.Name = "ClientBaseVisuals"
visualsRoot.Parent = workspace

local plotStates: { [number]: PlotVisualState } = {}
local latestPayloads: { [number]: any } = {}

local beaconPart: Part? = nil
local beaconLabel: TextLabel? = nil
local beaconBeam: Part? = nil
local arrowPart: Part? = nil

local function getPlotIndex(inst: Instance): number?
	local val = inst:GetAttribute("PlotIndex")
	if typeof(val) == "number" then
		return val
	end
	return nil
end

local function findTaggedForPlot(tag: string, plotIndex: number): { BasePart }
	local results: { BasePart } = {}
	for _, inst in CollectionService:GetTagged(tag) do
		if getPlotIndex(inst) == plotIndex then
			if inst:IsA("BasePart") then
				table.insert(results, inst)
			elseif inst:IsA("Model") and inst.PrimaryPart then
				table.insert(results, inst.PrimaryPart)
			end
		end
	end
	return results
end

local function findSlotPart(tag: string, attrName: string, plotIndex: number, slot: number): BasePart?
	for _, inst in CollectionService:GetTagged(tag) do
		if getPlotIndex(inst) == plotIndex and inst:GetAttribute(attrName) == slot then
			if inst:IsA("BasePart") then
				return inst
			elseif inst:IsA("Model") and inst.PrimaryPart then
				return inst.PrimaryPart
			end
		end
	end
	return nil
end

local function sanitizeClientModel(model: Model)
	for _, desc in model:GetDescendants() do
		if desc:IsA("Humanoid") or desc:IsA("PointLight") or desc:IsA("SpotLight") or desc:IsA("SurfaceLight") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.CastShadow = false
		end
	end
end

local function ensurePlotState(plotIndex: number): PlotVisualState
	local existing = plotStates[plotIndex]
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "PlotVisuals_" .. tostring(plotIndex)
	folder.Parent = visualsRoot

	local state: PlotVisualState = {
		plotIndex = plotIndex,
		folder = folder,
		animalModels = {},
		eggModels = {},
		cashLabel = nil,
		lastPendingCash = 0,
		culled = false,
	}
	plotStates[plotIndex] = state
	return state
end

local function ensureCashPadBillboard(state: PlotVisualState)
	if state.cashLabel and state.cashLabel.Parent then
		return
	end
	local pads = findTaggedForPlot("CashCollectPad", state.plotIndex)
	local pad = pads[1]
	if not pad then
		return
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "PendingCashBillboard"
	bb.Adornee = pad
	bb.Size = UDim2.fromScale(6.5, 1.8)
	bb.StudsOffset = Vector3.new(0, 4.2, 0)
	bb.MaxDistance = 85
	bb.AlwaysOnTop = false
	bb.Parent = state.folder

	local lbl = Instance.new("TextLabel")
	lbl.Name = "CashText"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = COLOR_CASH
	lbl.Text = "$0"
	lbl.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(10, 20, 12)
	stroke.Parent = lbl

	state.cashLabel = lbl
end

local function spawnFloatingCashPop(pad: BasePart, amount: number)
	local anchor = Instance.new("Part")
	anchor.Name = "CashPopAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = pad.CFrame * CFrame.new(0, 3.2, 0)
	anchor.Parent = visualsRoot

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(5, 1.4)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = COLOR_CASH
	lbl.Text = `+${math.floor(amount)}`
	lbl.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(10, 20, 12)
	stroke.Parent = lbl

	local riseTween = TweenService:Create(
		anchor,
		TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = anchor.CFrame * CFrame.new(0, 3.5, 0) }
	)
	TweenService
		:Create(lbl, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 1 })
		:Play()
	riseTween:Play()
	riseTween.Completed:Connect(function()
		anchor:Destroy()
	end)
end

local function createEggReadyBillboard(model: Model)
	local adornee = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not adornee then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "EggReadyBillboard"
	bb.Adornee = adornee
	bb.Size = UDim2.fromScale(4.5, 1.3)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 65
	bb.Parent = model

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = COLOR_EGG
	lbl.Text = "Egg Ready!"
	lbl.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(24, 18, 8)
	stroke.Parent = lbl
end

local function renderPlotPayload(plotIndex: number, payload: any)
	latestPayloads[plotIndex] = payload
	local state = ensurePlotState(plotIndex)

	local animals: { any } = {}
	local eggs: { any } = {}
	local pendingCash = 0

	if typeof(payload) == "table" then
		if typeof(payload.animals) == "table" then
			animals = payload.animals
		elseif #payload > 0 then
			animals = payload
		end
		if typeof(payload.eggs) == "table" then
			eggs = payload.eggs
		end
		if typeof(payload.pendingCash) == "number" then
			pendingCash = payload.pendingCash
		end
	end

	-- Pending cash display & pop
	ensureCashPadBillboard(state)
	if state.cashLabel then
		state.cashLabel.Text = `${math.floor(pendingCash)}`
	end
	if state.lastPendingCash > 0 and pendingCash == 0 then
		local pads = findTaggedForPlot("CashCollectPad", plotIndex)
		if pads[1] then
			spawnFloatingCashPop(pads[1], state.lastPendingCash)
		end
	end
	state.lastPendingCash = pendingCash

	-- Render up to 30 pedestal animals
	for slot = 1, MAX_PEDESTALS do
		local entry = animals[slot]
		local oldModel = state.animalModels[slot]
		if oldModel then
			oldModel:Destroy()
			state.animalModels[slot] = nil
		end

		if entry and not state.culled then
			local pedestal = findSlotPart("AnimalPedestal", "PedestalSlot", plotIndex, slot)
			if pedestal then
				local animalId = if typeof(entry) == "table" then (entry.Id or entry.id) else tostring(entry)
				local animalData = if typeof(animalId) == "string" then EggConfig.GetAnimalById(animalId) else nil
				if animalData then
					local model = AssetRegistry.CloneAnimalAsset(animalData.Id, 1.0)
						or StudModelFactory.BuildBaseAnimalModel(animalData)
					sanitizeClientModel(model)
					local targetCF = pedestal.CFrame * CFrame.new(0, pedestal.Size.Y * 0.5 + 1.4, 0)
					model:PivotTo(targetCF)
					model.Parent = state.folder
					state.animalModels[slot] = model
				end
			end
		end
	end

	-- Render up to 6 incubator eggs
	for slot = 1, MAX_INCUBATORS do
		local entry = eggs[slot]
		local oldEgg = state.eggModels[slot]
		if oldEgg then
			oldEgg:Destroy()
			state.eggModels[slot] = nil
		end

		if entry and not state.culled then
			local pad = findSlotPart("EggIncubatorPad", "EggSlot", plotIndex, slot)
			if pad then
				local eggId = if typeof(entry) == "table"
					then (entry.eggId or entry.EggId or "StarterEgg")
					else "StarterEgg"
				local rarity = if typeof(entry) == "table" then (entry.rarity or entry.Rarity or "Common") else "Common"
				local eggModel = AssetRegistry.CloneEggAsset(eggId, 0.9)
					or StudModelFactory.BuildEggModel(eggId, rarity, false)
				sanitizeClientModel(eggModel)
				eggModel:PivotTo(pad.CFrame * CFrame.new(0, pad.Size.Y * 0.5 + 1.25, 0))
				createEggReadyBillboard(eggModel)
				eggModel.Parent = state.folder
				state.eggModels[slot] = eggModel
			end
		end
	end
end

-- Hide non-owner ProximityPrompts
local PLOT_INTERACT_TAGS = {
	"EggIncubatorPad",
	"CashCollectPad",
	"BaseUpgradePad",
	"TreadmillUpgradeSign",
}

local function updateOwnerPrompts()
	local myPlot = localPlayer:GetAttribute("PlotIndex")
	for _, tag in PLOT_INTERACT_TAGS do
		for _, inst in CollectionService:GetTagged(tag) do
			local plotIdx = getPlotIndex(inst)
			local isMine = (typeof(myPlot) == "number" and plotIdx == myPlot)
			for _, desc in inst:GetDescendants() do
				if desc:IsA("ProximityPrompt") then
					desc.Enabled = isMine
				end
			end
		end
	end
end

-- Client-only "YOUR BASE" sky beacon + directional arrow
local function ensureBeacon()
	local myPlot = localPlayer:GetAttribute("PlotIndex")
	if typeof(myPlot) ~= "number" then
		return
	end
	local pads = findTaggedForPlot("CashCollectPad", myPlot)
	local anchorPad = pads[1]
	if not anchorPad then
		return
	end

	if not beaconPart then
		local part = Instance.new("Part")
		part.Name = "YourBaseBeacon"
		part.Size = Vector3.new(1.5, 1.5, 1.5)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Parent = visualsRoot
		beaconPart = part

		local beam = Instance.new("Part")
		beam.Name = "BeaconPillar"
		beam.Shape = Enum.PartType.Cylinder
		beam.Material = Enum.Material.Neon
		beam.Color = COLOR_BEACON
		beam.Transparency = 0.78
		beam.Size = Vector3.new(75, 2.2, 2.2)
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.Parent = visualsRoot
		beaconBeam = beam

		local bb = Instance.new("BillboardGui")
		bb.Name = "BeaconBillboard"
		bb.Adornee = part
		bb.Size = UDim2.fromScale(9, 2.4)
		bb.StudsOffset = Vector3.new(0, 18, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 1200
		bb.Parent = part

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = COLOR_BEACON
		lbl.Text = "▼ YOUR BASE ▼"
		lbl.Parent = bb

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.5
		stroke.Color = Color3.fromRGB(10, 14, 22)
		stroke.Parent = lbl
		beaconLabel = lbl
	end

	local carrying = localPlayer:GetAttribute("CarryingEgg") == true
	local color = if carrying then COLOR_BEACON_CARRY else COLOR_BEACON
	if beaconPart then
		beaconPart.CFrame = CFrame.new(anchorPad.Position + Vector3.new(0, 4, 0))
	end
	if beaconBeam then
		beaconBeam.CFrame = CFrame.new(anchorPad.Position + Vector3.new(0, 38, 0)) * CFrame.Angles(0, 0, math.rad(90))
		beaconBeam.Color = color
		beaconBeam.Transparency = if carrying then 0.48 else 0.8
	end
	if beaconLabel then
		beaconLabel.TextColor3 = color
		beaconLabel.Text = if carrying then "★ RETURN EGG TO YOUR BASE! ★" else "▼ YOUR BASE ▼"
	end

	if carrying then
		if not arrowPart then
			local arrow = Instance.new("Part")
			arrow.Name = "BaseGuideArrow"
			arrow.Material = Enum.Material.Neon
			arrow.Color = COLOR_BEACON_CARRY
			arrow.Size = Vector3.new(0.7, 0.35, 2.0)
			arrow.Anchored = true
			arrow.CanCollide = false
			arrow.CanQuery = false
			arrow.CanTouch = false
			arrow.Parent = visualsRoot
			arrowPart = arrow
		end
	elseif arrowPart then
		arrowPart:Destroy()
		arrowPart = nil
	end
end

-- Distance culling + arrow update
local lastCullTime = 0
RunService.Heartbeat:Connect(function()
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return
	end

	if arrowPart and beaconPart then
		local startPos = root.Position + Vector3.new(0, 3.6, 0)
		local targetPos = Vector3.new(beaconPart.Position.X, startPos.Y, beaconPart.Position.Z)
		if (targetPos - startPos).Magnitude > 1 then
			arrowPart.CFrame = CFrame.lookAt(startPos, targetPos) * CFrame.new(0, 0, -2.5)
		end
	end

	local now = os.clock()
	if now - lastCullTime < CULL_CHECK_INTERVAL then
		return
	end
	lastCullTime = now

	local myPlot = localPlayer:GetAttribute("PlotIndex")
	for plotIndex, state in plotStates do
		local pads = findTaggedForPlot("CashCollectPad", plotIndex)
		local ref = pads[1]
		if ref then
			local dist = (ref.Position - root.Position).Magnitude
			local maxDist = if plotIndex == myPlot then OWN_PLOT_CULL_DIST else OTHER_PLOT_CULL_DIST
			local shouldCull = dist > maxDist
			if shouldCull ~= state.culled then
				state.culled = shouldCull
				if latestPayloads[plotIndex] then
					renderPlotPayload(plotIndex, latestPayloads[plotIndex])
				end
			end
		end
	end
end)

Remotes.PlotAnimalsSync.OnClientEvent:Connect(function(plotIndex: number, payload: any)
	renderPlotPayload(plotIndex, payload)
end)

localPlayer:GetAttributeChangedSignal("PlotIndex"):Connect(function()
	updateOwnerPrompts()
	ensureBeacon()
end)

localPlayer:GetAttributeChangedSignal("CarryingEgg"):Connect(ensureBeacon)

for _, tag in PLOT_INTERACT_TAGS do
	CollectionService:GetInstanceAddedSignal(tag):Connect(function()
		updateOwnerPrompts()
		ensureBeacon()
	end)
end

updateOwnerPrompts()
ensureBeacon()
