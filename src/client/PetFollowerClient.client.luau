--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

type PetColors = {
	body: Color3,
	ear: Color3,
	accent: Color3,
}

type PartOffset = {
	part: BasePart,
	offset: CFrame,
}

type PlayerPetEntry = {
	player: Player,
	connections: { RBXScriptConnection },
	petModel: Model?,
	partOffsets: { PartOffset },
	currentCFrame: CFrame,
	needsSnap: boolean,
	petName: string,
}

local PET_COLORS: { [string]: PetColors } = {
	["Backyard Pup"] = {
		body = Color3.fromRGB(212, 172, 122),
		ear = Color3.fromRGB(165, 120, 74),
		accent = Color3.fromRGB(255, 215, 120),
	},
	["Forest Fox"] = {
		body = Color3.fromRGB(235, 118, 44),
		ear = Color3.fromRGB(180, 76, 24),
		accent = Color3.fromRGB(255, 190, 95),
	},
	["Wild Wolf"] = {
		body = Color3.fromRGB(138, 148, 165),
		ear = Color3.fromRGB(92, 102, 118),
		accent = Color3.fromRGB(115, 225, 255),
	},
	["Alpha Bear"] = {
		body = Color3.fromRGB(128, 82, 48),
		ear = Color3.fromRGB(88, 52, 28),
		accent = Color3.fromRGB(255, 188, 66),
	},
	["Frost Cub"] = {
		body = Color3.fromRGB(132, 214, 255),
		ear = Color3.fromRGB(88, 168, 225),
		accent = Color3.fromRGB(205, 246, 255),
	},
	["Shadow Stalker"] = {
		body = Color3.fromRGB(76, 44, 122),
		ear = Color3.fromRGB(48, 26, 82),
		accent = Color3.fromRGB(185, 92, 255),
	},
	["Ember Imp"] = {
		body = Color3.fromRGB(220, 72, 42),
		ear = Color3.fromRGB(150, 38, 22),
		accent = Color3.fromRGB(255, 155, 55),
	},
	["Magma Hound"] = {
		body = Color3.fromRGB(58, 36, 36),
		ear = Color3.fromRGB(38, 22, 22),
		accent = Color3.fromRGB(255, 95, 35),
	},
	["Sky Seraph"] = {
		body = Color3.fromRGB(238, 242, 252),
		ear = Color3.fromRGB(175, 208, 245),
		accent = Color3.fromRGB(255, 222, 115),
	},
	["Ancient Kong"] = {
		body = Color3.fromRGB(82, 74, 68),
		ear = Color3.fromRGB(54, 48, 44),
		accent = Color3.fromRGB(120, 235, 130),
	},
	["Abyssal Squid"] = {
		body = Color3.fromRGB(36, 98, 135),
		ear = Color3.fromRGB(22, 66, 96),
		accent = Color3.fromRGB(75, 235, 230),
	},
	["Yeti Cub"] = {
		body = Color3.fromRGB(224, 240, 252),
		ear = Color3.fromRGB(165, 202, 228),
		accent = Color3.fromRGB(115, 228, 255),
	},
	["Crystal Golem"] = {
		body = Color3.fromRGB(85, 195, 225),
		ear = Color3.fromRGB(52, 145, 185),
		accent = Color3.fromRGB(180, 252, 255),
	},
	["Frost Monarch"] = {
		body = Color3.fromRGB(70, 142, 225),
		ear = Color3.fromRGB(45, 98, 175),
		accent = Color3.fromRGB(190, 240, 255),
	},
	["Cyber Drone"] = {
		body = Color3.fromRGB(68, 78, 96),
		ear = Color3.fromRGB(44, 52, 66),
		accent = Color3.fromRGB(65, 225, 255),
	},
	["Void Wyvern"] = {
		body = Color3.fromRGB(52, 30, 86),
		ear = Color3.fromRGB(34, 18, 58),
		accent = Color3.fromRGB(205, 85, 255),
	},
	["Chrono Phoenix"] = {
		body = Color3.fromRGB(228, 138, 42),
		ear = Color3.fromRGB(172, 74, 24),
		accent = Color3.fromRGB(255, 226, 96),
	},
	["Unseen Oracle"] = {
		body = Color3.fromRGB(40, 34, 78),
		ear = Color3.fromRGB(26, 20, 54),
		accent = Color3.fromRGB(170, 125, 255),
	},
}

local DEFAULT_COLORS: PetColors = {
	body = Color3.fromRGB(120, 200, 190),
	ear = Color3.fromRGB(80, 150, 145),
	accent = Color3.fromRGB(170, 245, 235),
}

local petsFolder = workspace:FindFirstChild("ClientPets")
if not petsFolder or not petsFolder:IsA("Folder") then
	local folder = Instance.new("Folder")
	folder.Name = "ClientPets"
	folder.Parent = workspace
	petsFolder = folder
end

local playerEntries: { [Player]: PlayerPetEntry } = {}

local function makePetPart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function destroyPetModel(entry: PlayerPetEntry)
	if entry.petModel then
		entry.petModel:Destroy()
		entry.petModel = nil
	end
	table.clear(entry.partOffsets)
	entry.petName = ""
end

local function buildPetModel(entry: PlayerPetEntry, petName: string)
	destroyPetModel(entry)

	local colors = PET_COLORS[petName] or DEFAULT_COLORS

	local model = Instance.new("Model")
	model.Name = string.format("Pet_%d_%s", entry.player.UserId, petName)

	local body = makePetPart("Body", Vector3.new(1.3, 1.1, 1.35), colors.body, Enum.Material.SmoothPlastic, model)
	local leftEye = makePetPart("LeftEye", Vector3.new(0.18, 0.22, 0.12), Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic, model)
	local rightEye = makePetPart("RightEye", Vector3.new(0.18, 0.22, 0.12), Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic, model)
	local leftEar = makePetPart("LeftEar", Vector3.new(0.32, 0.46, 0.26), colors.ear, Enum.Material.SmoothPlastic, model)
	local rightEar = makePetPart("RightEar", Vector3.new(0.32, 0.46, 0.26), colors.ear, Enum.Material.SmoothPlastic, model)
	local neonAccent = makePetPart("NeonAccent", Vector3.new(1.38, 0.16, 1.42), colors.accent, Enum.Material.Neon, model)

	local selectionSphere = Instance.new("SelectionSphere")
	selectionSphere.Name = "SelectionSphere"
	selectionSphere.Adornee = body
	selectionSphere.Color3 = colors.accent
	selectionSphere.Transparency = 0.65
	selectionSphere.SurfaceTransparency = 0.88
	selectionSphere.Parent = body

	model.PrimaryPart = body
	model.Parent = petsFolder

	local offsets: { PartOffset } = {
		{ part = body, offset = CFrame.new() },
		{ part = leftEye, offset = CFrame.new(-0.30, 0.14, -0.68) },
		{ part = rightEye, offset = CFrame.new(0.30, 0.14, -0.68) },
		{ part = leftEar, offset = CFrame.new(-0.42, 0.64, 0.05) * CFrame.Angles(0, 0, math.rad(14)) },
		{ part = rightEar, offset = CFrame.new(0.42, 0.64, 0.05) * CFrame.Angles(0, 0, math.rad(-14)) },
		{ part = neonAccent, offset = CFrame.new(0, -0.32, 0) },
	}

	entry.petModel = model
	entry.partOffsets = offsets
	entry.petName = petName
	entry.needsSnap = true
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
		currentCFrame = CFrame.new(),
		needsSnap = true,
		petName = "",
	}
	playerEntries[player] = entry

	table.insert(entry.connections, player:GetAttributeChangedSignal("EquippedPetName"):Connect(function()
		refreshPlayerPet(entry)
	end))

	table.insert(entry.connections, player.CharacterAdded:Connect(function()
		entry.needsSnap = true
		refreshPlayerPet(entry)
	end))

	table.insert(entry.connections, player.CharacterRemoving:Connect(function()
		destroyPetModel(entry)
	end))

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

RunService.RenderStepped:Connect(function(dt: number)
	local bobOffset = 1.5 + math.sin(os.clock() * 3.5) * 0.45
	local alpha = 1 - math.exp(-10 * dt)

	for player, entry in playerEntries do
		if not entry.petModel then
			continue
		end

		local character = player.Character
		if not character then
			continue
		end

		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			continue
		end

		local targetCFrame = root.CFrame * CFrame.new(2.8, bobOffset, 2.0)
		if entry.needsSnap then
			entry.currentCFrame = targetCFrame
			entry.needsSnap = false
		else
			entry.currentCFrame = entry.currentCFrame:Lerp(targetCFrame, alpha)
		end

		for _, item in entry.partOffsets do
			item.part.CFrame = entry.currentCFrame * item.offset
		end
	end
end)
