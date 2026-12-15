--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: any)
local GunConfig = require(Shared:WaitForChild("Config"):WaitForChild("GunConfig") :: any)

local localPlayer = Players.LocalPlayer

local BULLET_SPEED = 600
local MUZZLE_LIGHT_LIFETIME = 0.06
local MAX_CASINGS = 20
local CASING_LIFETIME = 0.6
local CASING_CULL_DIST = 60
local REMOTE_VFX_CULL_DIST = 180
local DEFAULT_TRACER_COLOR = Color3.fromRGB(255, 220, 90)
local DEFAULT_CASING_COLOR = Color3.fromRGB(220, 175, 65)

local equippedTool: Tool? = nil
local equippedGunId: string? = nil
local currentAmmo = 0
local maxAmmo = 0
local isReloading = false
local isMouseHeld = false
local lastFireTime = 0

local characterConnections: { RBXScriptConnection } = {}
local rng = Random.new()

local vfxFolder = Instance.new("Folder")
vfxFolder.Name = "ClientGunVfx"
vfxFolder.Parent = workspace

-- SFX
local fireSound = Instance.new("Sound")
fireSound.Name = "GunFireSfx"
fireSound.SoundId = "rbxassetid://168143115"
fireSound.Volume = 0.35
fireSound.Parent = SoundService

local reloadSound = Instance.new("Sound")
reloadSound.Name = "GunReloadSfx"
reloadSound.SoundId = "rbxassetid://9114122577"
reloadSound.Volume = 0.4
reloadSound.Parent = SoundService

-- Active projectiles & pooled casings
type ActiveProjectile = {
	part: Part,
	velocity: Vector3,
	remainingDist: number,
}

type ActiveCasing = {
	part: Part,
	pos: Vector3,
	vel: Vector3,
	rotVel: Vector3,
	age: number,
	active: boolean,
}

local activeProjectiles: { ActiveProjectile } = {}
local casingPool: { ActiveCasing } = {}

for i = 1, MAX_CASINGS do
	local p = Instance.new("Part")
	p.Name = "ShellCasing_" .. tostring(i)
	p.Size = Vector3.new(0.12, 0.12, 0.32)
	p.Material = Enum.Material.Metal
	p.Color = DEFAULT_CASING_COLOR
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = vfxFolder
	table.insert(casingPool, {
		part = p,
		pos = Vector3.zero,
		vel = Vector3.zero,
		rotVel = Vector3.zero,
		age = 0,
		active = false,
	})
end
local nextCasingIdx = 1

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

local function spawnBulletProjectile(startPos: Vector3, endPos: Vector3, color: Color3)
	local delta = endPos - startPos
	local distance = delta.Magnitude
	if distance < 0.05 then
		return
	end
	local dir = delta.Unit

	local bullet = Instance.new("Part")
	bullet.Name = "BulletProjectile"
	bullet.Size = Vector3.new(0.14, 0.14, 0.85)
	bullet.Material = Enum.Material.Neon
	bullet.Color = color
	bullet.Anchored = true
	bullet.CanCollide = false
	bullet.CanQuery = false
	bullet.CanTouch = false
	bullet.CastShadow = false
	bullet.CFrame = CFrame.lookAt(startPos, endPos)
	bullet.Parent = vfxFolder

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.06, 0)
	a0.Parent = bullet
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.06, 0)
	a1.Parent = bullet

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Lifetime = 0.09
	trail.LightEmission = 1
	trail.Parent = bullet

	table.insert(activeProjectiles, {
		part = bullet,
		velocity = dir * BULLET_SPEED,
		remainingDist = distance,
	})
end

local function spawnMuzzleVfx(tool: Tool?, color: Color3)
	if not tool then
		return
	end
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end

	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 4.5
	light.Range = 11
	light.Parent = handle
	Debris:AddItem(light, MUZZLE_LIGHT_LIFETIME)

	local flash = Instance.new("ParticleEmitter")
	flash.Color = ColorSequence.new(color, Color3.fromRGB(255, 245, 210))
	flash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	flash.Lifetime = NumberRange.new(0.05, 0.09)
	flash.Speed = NumberRange.new(6, 12)
	flash.SpreadAngle = Vector2.new(25, 25)
	flash.LightEmission = 1
	flash.Rate = 0
	flash.Parent = handle
	flash:Emit(4)
	Debris:AddItem(flash, 0.2)

	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(Color3.fromRGB(190, 195, 205))
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1.2),
	})
	smoke.Lifetime = NumberRange.new(0.25, 0.45)
	smoke.Speed = NumberRange.new(2, 5)
	smoke.SpreadAngle = Vector2.new(30, 30)
	smoke.Rate = 0
	smoke.Parent = handle
	smoke:Emit(3)
	Debris:AddItem(smoke, 0.5)
end

local function spawnImpactSparks(hitPos: Vector3, hitNormal: Vector3, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Name = "ImpactSparks"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.lookAt(hitPos, hitPos + hitNormal)
	anchor.Parent = vfxFolder

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(color, Color3.fromRGB(255, 255, 255))
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.14, 0.26)
	sparks.Speed = NumberRange.new(10, 22)
	sparks.SpreadAngle = Vector2.new(45, 45)
	sparks.LightEmission = 1
	sparks.Rate = 0
	sparks.Parent = anchor
	sparks:Emit(6)

	Debris:AddItem(anchor, 0.35)
end

local function ejectShellCasing(originCF: CFrame, color: Color3)
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - originCF.Position).Magnitude > CASING_CULL_DIST then
		return
	end

	local casing = casingPool[nextCasingIdx]
	nextCasingIdx = (nextCasingIdx % MAX_CASINGS) + 1

	casing.active = true
	casing.age = 0
	casing.pos = originCF.Position
	casing.vel = originCF.RightVector * rng:NextNumber(8, 13)
		+ Vector3.new(0, rng:NextNumber(6, 10), 0)
		- originCF.LookVector * rng:NextNumber(1, 4)
	casing.rotVel = Vector3.new(rng:NextNumber(10, 20), rng:NextNumber(10, 20), rng:NextNumber(10, 20))
	casing.part.Color = color
	casing.part.Transparency = 0
	casing.part.CFrame = CFrame.new(casing.pos)
end

local function applyRecoilKick(kick: number)
	local camera = workspace.CurrentCamera
	if not camera or kick <= 0 then
		return
	end
	local pitchRad = math.rad(kick * 2.4)
	local yawRad = math.rad(rng:NextNumber(-kick * 0.8, kick * 0.8))
	camera.CFrame = camera.CFrame * CFrame.Angles(pitchRad, yawRad, 0)
end

local function getMuzzleOrigin(fallbackOrigin: Vector3): (Vector3, CFrame)
	local tool = equippedTool
	if tool then
		local handle = tool:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			return handle.Position, handle.CFrame
		end
	end
	return fallbackOrigin, CFrame.new(fallbackOrigin)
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
	reloadSound:Play()
	syncGunAttributes(equippedGunId, currentAmmo, maxAmmo, true)
	Remotes.GunReload:FireServer()
end

local function tryFire()
	local gunId = equippedGunId
	if not gunId or not equippedTool then
		return
	end

	local gun = GunConfig.GetGun(gunId)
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
	local filterList: { Instance } = { vfxFolder }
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

	local muzzlePos, muzzleCF = getMuzzleOrigin(origin)
	local tracerColor = gun.TracerColor or DEFAULT_TRACER_COLOR
	spawnBulletProjectile(muzzlePos, hitPos, tracerColor)
	spawnMuzzleVfx(equippedTool, tracerColor)
	ejectShellCasing(muzzleCF, gun.CasingColor or DEFAULT_CASING_COLOR)
	if rayResult then
		spawnImpactSparks(hitPos, rayResult.Normal, tracerColor)
	end
	applyRecoilKick(gun.RecoilKick or 0.2)
	fireSound:Play()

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
	local gun = GunConfig.GetGun(gunIdAttr)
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

	table.insert(
		characterConnections,
		character.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Tool") then
				hookTool(child)
			end
		end)
	)

	table.insert(
		characterConnections,
		character.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("Tool") then
				unhookTool(child)
			end
		end)
	)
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

RunService.RenderStepped:Connect(function(dt: number)
	if isMouseHeld and equippedTool then
		tryFire()
	end

	-- Update active bullet projectiles
	for i = #activeProjectiles, 1, -1 do
		local proj = activeProjectiles[i]
		local stepDist = BULLET_SPEED * dt
		if stepDist >= proj.remainingDist then
			proj.part:Destroy()
			table.remove(activeProjectiles, i)
		else
			proj.part.CFrame = proj.part.CFrame + proj.velocity * dt
			proj.remainingDist -= stepDist
		end
	end

	-- Update pooled brass shell casings
	for _, casing in casingPool do
		if casing.active then
			casing.age += dt
			if casing.age >= CASING_LIFETIME then
				casing.active = false
				casing.part.Transparency = 1
			else
				casing.vel += Vector3.new(0, -45 * dt, 0)
				casing.pos += casing.vel * dt
				local angles = casing.rotVel * casing.age
				casing.part.CFrame = CFrame.new(casing.pos) * CFrame.Angles(angles.X, angles.Y, angles.Z)
			end
		end
	end
end)

Remotes.GunVfx.OnClientEvent:Connect(
	function(shooter: Player, origin: Vector3, endPos: Vector3, _isHeadshot: boolean, gunId: string)
		if shooter == localPlayer then
			return
		end
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - origin).Magnitude > REMOTE_VFX_CULL_DIST then
			return
		end

		local gun = GunConfig.GetGun(gunId)
		local color = if gun and gun.TracerColor then gun.TracerColor else DEFAULT_TRACER_COLOR
		spawnBulletProjectile(origin, endPos, color)
	end
)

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
