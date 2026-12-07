--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: any)
local GunConfig = require(Shared:WaitForChild("Config"):WaitForChild("GunConfig") :: any)

local localPlayer = Players.LocalPlayer

local TRACER_LIFETIME = 0.12
local MUZZLE_LIGHT_LIFETIME = 0.06
local DEFAULT_TRACER_COLOR = Color3.fromRGB(255, 220, 90)

local equippedTool: Tool? = nil
local equippedGunId: string? = nil
local currentAmmo = 0
local maxAmmo = 0
local isReloading = false
local isMouseHeld = false
local lastFireTime = 0

local characterConnections: { RBXScriptConnection } = {}
local rng = Random.new()

local function syncGunAttributes(gunId: string?, ammo: number, maxMag: number, reloading: boolean)
	localPlayer:SetAttribute("EquippedGunId", gunId or "")
	localPlayer:SetAttribute("GunAmmo", ammo)
	localPlayer:SetAttribute("GunMaxAmmo", maxMag)
	localPlayer:SetAttribute("GunReloading", reloading)
end

syncGunAttributes(nil, 0, 0, false)

local function clearCharacterConnections()
	for _, conn in characterConnections do
		conn:Disconnect()
	end
	table.clear(characterConnections)
end

local function spawnTracer(startPos: Vector3, endPos: Vector3, color: Color3)
	local delta = endPos - startPos
	local distance = delta.Magnitude
	if distance < 0.05 then
		return
	end

	local tracer = Instance.new("Part")
	tracer.Name = "GunTracer"
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.CastShadow = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = color
	tracer.Transparency = 0.15
	tracer.Size = Vector3.new(0.08, 0.08, distance)
	tracer.CFrame = CFrame.lookAt(startPos, endPos) * CFrame.new(0, 0, -distance * 0.5)
	tracer.Parent = workspace

	local tween = TweenService:Create(
		tracer,
		TweenInfo.new(TRACER_LIFETIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	)
	tween:Play()
	Debris:AddItem(tracer, TRACER_LIFETIME + 0.02)
end

local function spawnMuzzleFlash(tool: Tool?)
	if not tool then
		return
	end
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 210, 120)
	light.Brightness = 4
	light.Range = 10
	light.Parent = handle
	Debris:AddItem(light, MUZZLE_LIGHT_LIFETIME)
end

local function getMuzzleOrigin(fallbackOrigin: Vector3): Vector3
	local tool = equippedTool
	if tool then
		local handle = tool:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			return handle.Position
		end
	end
	return fallbackOrigin
end

local function applySpread(direction: Vector3, spreadDegrees: number): Vector3
	if spreadDegrees <= 0 then
		return direction.Unit
	end
	local maxRad = math.rad(spreadDegrees)
	local yaw = rng:NextNumber(-maxRad, maxRad)
	local pitch = rng:NextNumber(-maxRad, maxRad)
	local baseCFrame = CFrame.lookAt(Vector3.zero, direction.Unit)
	local spreadCFrame = baseCFrame * CFrame.Angles(pitch, yaw, 0)
	return spreadCFrame.LookVector.Unit
end

local function requestReload()
	if not equippedGunId or isReloading then
		return
	end
	if maxAmmo > 0 and currentAmmo >= maxAmmo then
		return
	end
	isReloading = true
	syncGunAttributes(equippedGunId, currentAmmo, maxAmmo, true)
	Remotes.GunReload:FireServer()
end

local function tryFire()
	local gunId = equippedGunId
	if not gunId or not equippedTool then
		return
	end

	local gun = GunConfig[gunId]
	if not gun then
		return
	end

	if isReloading then
		return
	end

	if currentAmmo <= 0 then
		requestReload()
		return
	end

	local now = os.clock()
	if now - lastFireTime < gun.FireRate then
		return
	end

	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	lastFireTime = now
	currentAmmo = math.max(0, currentAmmo - 1)
	syncGunAttributes(gunId, currentAmmo, maxAmmo, false)

	local origin = camera.CFrame.Position
	local spreadDir = applySpread(camera.CFrame.LookVector, gun.SpreadDegrees)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local filterList: { Instance } = {}
	if localPlayer.Character then
		table.insert(filterList, localPlayer.Character)
	end
	rayParams.FilterDescendantsInstances = filterList

	local rayResult = workspace:Raycast(origin, spreadDir * gun.Range, rayParams)
	local hitPart: BasePart? = nil
	local hitPos: Vector3
	if rayResult then
		hitPart = rayResult.Instance
		hitPos = rayResult.Position
	else
		hitPos = origin + spreadDir * gun.Range
	end

	local tracerStart = getMuzzleOrigin(origin)
	spawnTracer(tracerStart, hitPos, gun.TracerColor or DEFAULT_TRACER_COLOR)
	spawnMuzzleFlash(equippedTool)

	Remotes.GunFire:FireServer(origin, spreadDir, hitPart, hitPos)

	if currentAmmo <= 0 then
		requestReload()
	end
end

local function hookTool(tool: Tool)
	local gunIdAttr = tool:GetAttribute("GunId")
	if typeof(gunIdAttr) ~= "string" then
		return
	end
	local gun = GunConfig[gunIdAttr]
	if not gun then
		return
	end

	equippedTool = tool
	equippedGunId = gunIdAttr
	maxAmmo = gun.MagazineSize
	if currentAmmo <= 0 or currentAmmo > maxAmmo then
		currentAmmo = maxAmmo
	end
	isReloading = false
	syncGunAttributes(equippedGunId, currentAmmo, maxAmmo, isReloading)
end

local function unhookTool(tool: Tool)
	if equippedTool == tool then
		equippedTool = nil
		equippedGunId = nil
		isReloading = false
		syncGunAttributes(nil, 0, 0, false)
	end
end

local function onCharacterAdded(character: Model)
	clearCharacterConnections()
	equippedTool = nil
	equippedGunId = nil
	isReloading = false
	syncGunAttributes(nil, 0, 0, false)

	for _, child in character:GetChildren() do
		if child:IsA("Tool") then
			hookTool(child)
		end
	end

	table.insert(characterConnections, character.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Tool") then
			hookTool(child)
		end
	end))

	table.insert(characterConnections, character.ChildRemoved:Connect(function(child: Instance)
		if child:IsA("Tool") then
			unhookTool(child)
		end
	end))
end

local function onCharacterRemoving()
	clearCharacterConnections()
	equippedTool = nil
	equippedGunId = nil
	isMouseHeld = false
	isReloading = false
	syncGunAttributes(nil, 0, 0, false)
end

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		isMouseHeld = true
		tryFire()
	elseif input.KeyCode == Enum.KeyCode.R then
		requestReload()
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject, _gameProcessed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		isMouseHeld = false
	end
end)

RunService.RenderStepped:Connect(function()
	if isMouseHeld and equippedTool and equippedGunId then
		local gun = GunConfig[equippedGunId]
		if gun and gun.Automatic then
			tryFire()
		end
	end
end)

Remotes.GunVfx.OnClientEvent:Connect(function(shooter: Player, origin: Vector3, endPos: Vector3, _isHeadshot: boolean, gunId: string)
	if shooter == localPlayer then
		return
	end
	local gun = GunConfig[gunId]
	local color = if gun and gun.TracerColor then gun.TracerColor else DEFAULT_TRACER_COLOR
	spawnTracer(origin, endPos, color)
end)

Remotes.GunState.OnClientEvent:Connect(function(gunId: string, ammo: number, remoteMaxAmmo: number, reloading: boolean)
	currentAmmo = ammo
	maxAmmo = remoteMaxAmmo
	isReloading = reloading
	if equippedGunId == gunId or equippedGunId == nil then
		if equippedTool then
			equippedGunId = gunId
		end
		syncGunAttributes(equippedGunId, currentAmmo, maxAmmo, isReloading)
	end
end)

Remotes.HitConfirm.OnClientEvent:Connect(function(damage: number, isHeadshot: boolean, isKill: boolean)
	localPlayer:SetAttribute("LastHitTime", os.clock())
	localPlayer:SetAttribute("LastHitDamage", damage)
	localPlayer:SetAttribute("LastHitHeadshot", isHeadshot)
	localPlayer:SetAttribute("LastHitKill", isKill)
end)

localPlayer.CharacterAdded:Connect(onCharacterAdded)
localPlayer.CharacterRemoving:Connect(onCharacterRemoving)

if localPlayer.Character then
	onCharacterAdded(localPlayer.Character)
end
