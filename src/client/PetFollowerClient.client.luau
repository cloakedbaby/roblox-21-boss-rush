--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EggConfig = require(Shared:WaitForChild("Config"):WaitForChild("EggConfig"))
local StudModelFactory = require(Shared:WaitForChild("StudModelFactory"))

local SHOW_DISTANCE = 135
local HIDE_DISTANCE = 150
local PET_VFX_DISTANCE = 75

local localPlayer = Players.LocalPlayer

local petSpecs: { [string]: StudModelFactory.PetVisualSpec } = {}
for _, egg in EggConfig do
	for _, reward in egg.Pool do
		if reward.PrimaryColor and reward.SecondaryColor and reward.AccentColor and reward.Archetype then
			petSpecs[reward.PetName] = {
				primaryColor = reward.PrimaryColor,
				secondaryColor = reward.SecondaryColor,
				accentColor = reward.AccentColor,
				archetype = reward.Archetype,
				rarity = reward.Rarity,
			}
		end
	end
end

type PlayerPetEntry = {
	player: Player,
	connections: { RBXScriptConnection },
	petModel: Model?,
	partOffsets: { StudModelFactory.PetPartOffset },
	emitter: ParticleEmitter?,
	ownerRoot: BasePart?,
	currentCFrame: CFrame,
	needsSnap: boolean,
	isVisible: boolean,
	bobPhase: number,
	petName: string,
}

local existingFolder = workspace:FindFirstChild("ClientPets")
local petsFolder: Folder
if existingFolder and existingFolder:IsA("Folder") then
	petsFolder = existingFolder
else
	local folder = Instance.new("Folder")
	folder.Name = "ClientPets"
	folder.Parent = workspace
	petsFolder = folder
end

local playerEntries: { [Player]: PlayerPetEntry } = {}
local partsBuf: { BasePart } = {}
local cframesBuf: { CFrame } = {}

local function destroyPetModel(entry: PlayerPetEntry)
	if entry.petModel ~= nil then
		entry.petModel:Destroy()
		entry.petModel = nil
	end
	entry.emitter = nil
	entry.isVisible = false
	table.clear(entry.partOffsets)
	entry.petName = ""
end

local function buildPetModel(entry: PlayerPetEntry, petName: string)
	destroyPetModel(entry)

	local model, offsets, emitter = StudModelFactory.BuildPetModel(petName, petSpecs[petName])
	model.Name = string.format("Pet_%d_%s", entry.player.UserId, petName)

	entry.petModel = model
	entry.partOffsets = offsets
	entry.emitter = emitter
	entry.petName = petName
	entry.needsSnap = true
	entry.isVisible = false
end

local function refreshPlayerPet(entry: PlayerPetEntry)
	local attr = entry.player:GetAttribute("EquippedPetName")
	local petName = if typeof(attr) == "string" then attr else ""

	if petName == "" or not entry.player.Character then
		destroyPetModel(entry)
		return
	end

	if entry.petModel and entry.petName == petName then
		return
	end

	buildPetModel(entry, petName)
end

local function onPlayerAdded(player: Player)
	if playerEntries[player] then
		return
	end

	local entry: PlayerPetEntry = {
		player = player,
		connections = {},
		petModel = nil,
		partOffsets = {},
		emitter = nil,
		ownerRoot = nil,
		currentCFrame = CFrame.new(),
		needsSnap = true,
		isVisible = false,
		bobPhase = (player.UserId % 31) * 0.41,
		petName = "",
	}
	playerEntries[player] = entry

	table.insert(
		entry.connections,
		player:GetAttributeChangedSignal("EquippedPetName"):Connect(function()
			refreshPlayerPet(entry)
		end)
	)

	table.insert(
		entry.connections,
		player.CharacterAdded:Connect(function()
			entry.ownerRoot = nil
			entry.needsSnap = true
			refreshPlayerPet(entry)
		end)
	)

	table.insert(
		entry.connections,
		player.CharacterRemoving:Connect(function()
			entry.ownerRoot = nil
			destroyPetModel(entry)
		end)
	)

	refreshPlayerPet(entry)
end

local function onPlayerRemoving(player: Player)
	local entry = playerEntries[player]
	if not entry then
		return
	end
	for _, conn in entry.connections do
		conn:Disconnect()
	end
	table.clear(entry.connections)
	destroyPetModel(entry)
	playerEntries[player] = nil
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

local function getReferencePosition(): Vector3?
	local localChar = localPlayer.Character
	if localChar then
		local localRoot = localChar:FindFirstChild("HumanoidRootPart")
		if localRoot and localRoot:IsA("BasePart") then
			return localRoot.Position
		end
	end

	local camera = workspace.CurrentCamera
	if camera then
		return camera.CFrame.Position
	end

	return nil
end

RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	local alpha = 1 - math.exp(-10 * dt)
	local refPos = getReferencePosition()

	for player, entry in playerEntries do
		local petModel = entry.petModel
		if not petModel then
			continue
		end

		local character = player.Character
		if not character then
			if entry.isVisible then
				petModel.Parent = nil
				entry.isVisible = false
				entry.needsSnap = true
			end
			entry.ownerRoot = nil
			continue
		end

		local root = entry.ownerRoot
		if not root or root.Parent ~= character then
			local found = character:FindFirstChild("HumanoidRootPart")
			if found and found:IsA("BasePart") then
				root = found
				entry.ownerRoot = found
			else
				root = nil
				entry.ownerRoot = nil
			end
		end
		if not root then
			if entry.isVisible then
				petModel.Parent = nil
				entry.isVisible = false
				entry.needsSnap = true
			end
			continue
		end

		local isLocal = player == localPlayer
		local dist = if refPos then (root.Position - refPos).Magnitude else 0
		if not isLocal then
			if entry.isVisible and dist > HIDE_DISTANCE then
				petModel.Parent = nil
				entry.isVisible = false
				entry.needsSnap = true
				continue
			end
			if not entry.isVisible and dist >= SHOW_DISTANCE then
				continue
			end
		end

		if not entry.isVisible then
			petModel.Parent = petsFolder
			entry.isVisible = true
			entry.needsSnap = true
		end

		if entry.emitter then
			entry.emitter.Enabled = isLocal or (dist <= PET_VFX_DISTANCE)
		end

		local bobY = math.sin(now * 3.4 + entry.bobPhase) * 0.42
		local tilt = math.sin(now * 2.2 + entry.bobPhase) * 0.08
		local targetCFrame = root.CFrame * CFrame.new(3.0, 1.8 + bobY, 1.2) * CFrame.Angles(0, 0, tilt)

		if entry.needsSnap then
			entry.currentCFrame = targetCFrame
			entry.needsSnap = false
		else
			entry.currentCFrame = entry.currentCFrame:Lerp(targetCFrame, alpha)
		end

		for _, item in entry.partOffsets do
			table.insert(partsBuf, item.part)
			table.insert(cframesBuf, entry.currentCFrame * item.offset)
		end
	end

	if #partsBuf > 0 then
		workspace:BulkMoveTo(partsBuf, cframesBuf, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(partsBuf)
		table.clear(cframesBuf)
	end
end)
