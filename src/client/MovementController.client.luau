--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer

local BASE_WALK_SPEED = 16
local SPRINT_WALK_SPEED = 26
local BASE_FOV = 70
local SPRINT_FOV = 80

local SLIDE_DURATION = 0.65
local SLIDE_START_SPEED = 46
local SLIDE_END_SPEED = 22
local SLIDE_COOLDOWN = 0.35
local SLIDE_CAMERA_OFFSET = Vector3.new(0, -1.5, 0)
local SLIDE_ROLL_DEGREES = 3.5

local SLIDE_JUMP_BOOST_DURATION = 0.35
local SLIDE_JUMP_MIN_SPEED = 32

local MAX_DASH_CHARGES = 2
local DASH_RECHARGE_TIME = 1.8
local DASH_DURATION = 0.18
local DASH_SPEED = 68

local FOV_TWEEN_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- Initialize HUD-synced player attributes immediately
localPlayer:SetAttribute("DashCharges", MAX_DASH_CHARGES)
localPlayer:SetAttribute("MaxDashCharges", MAX_DASH_CHARGES)
localPlayer:SetAttribute("IsSprinting", false)
localPlayer:SetAttribute("IsSliding", false)

local dashCharges = MAX_DASH_CHARGES
local dashRechargeElapsed = 0

local isShiftHeld = false
local isSprinting = false
local isSliding = false
local isDashing = false

local slideElapsed = 0
local lastSlideEndTime = 0
local slideDirection = Vector3.zero
local currentSlideRoll = 0

local slideJumpTimer = 0
local slideJumpVelocity = Vector3.zero

local dashTimer = 0
local dashVelocity = Vector3.zero

local currentCharacter: Model? = nil
local currentHumanoid: Humanoid? = nil
local currentRootPart: BasePart? = nil
local movementAttachment: Attachment? = nil
local movementVelocity: LinearVelocity? = nil
local activeFovTween: Tween? = nil
local characterConnections: { RBXScriptConnection } = {}

local function setFov(targetFov: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if activeFovTween then
		activeFovTween:Cancel()
		activeFovTween = nil
	end
	local tween = TweenService:Create(camera, FOV_TWEEN_INFO, { FieldOfView = targetFov })
	activeFovTween = tween
	tween:Play()
end

local function clearConnections()
	for _, conn in characterConnections do
		conn:Disconnect()
	end
	table.clear(characterConnections)
end

local function destroyVelocityConstraint()
	if movementVelocity then
		movementVelocity:Destroy()
		movementVelocity = nil
	end
	if movementAttachment then
		movementAttachment:Destroy()
		movementAttachment = nil
	end
end

local function ensureVelocityConstraint(): LinearVelocity?
	local rootPart = currentRootPart
	if not rootPart or not rootPart.Parent then
		return nil
	end

	if not movementAttachment or movementAttachment.Parent ~= rootPart then
		destroyVelocityConstraint()
		local att = Instance.new("Attachment")
		att.Name = "MovementAttachment"
		att.Parent = rootPart
		movementAttachment = att

		local lv = Instance.new("LinearVelocity")
		lv.Name = "MovementLinearVelocity"
		lv.Attachment0 = att
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
		lv.MaxAxesForce = Vector3.new(100000, 0, 100000)
		lv.VectorVelocity = Vector3.zero
		lv.Enabled = false
		lv.Parent = rootPart
		movementVelocity = lv
	end

	return movementVelocity
end

local function getHorizontalMoveDirection(): Vector3
	local camera = workspace.CurrentCamera
	if not camera then
		return Vector3.new(0, 0, -1)
	end

	local camLook = camera.CFrame.LookVector
	local flatLook = Vector3.new(camLook.X, 0, camLook.Z)
	if flatLook.Magnitude > 0.001 then
		flatLook = flatLook.Unit
	else
		flatLook = Vector3.new(0, 0, -1)
	end

	local camRight = camera.CFrame.RightVector
	local flatRight = Vector3.new(camRight.X, 0, camRight.Z)
	if flatRight.Magnitude > 0.001 then
		flatRight = flatRight.Unit
	else
		flatRight = Vector3.new(1, 0, 0)
	end

	local moveVec = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then
		moveVec += flatLook
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then
		moveVec -= flatLook
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then
		moveVec += flatRight
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then
		moveVec -= flatRight
	end

	if moveVec.Magnitude > 0.001 then
		return moveVec.Unit
	end
	return Vector3.zero
end

local function getPetSpeedMultiplier(): number
	local mult = localPlayer:GetAttribute("PetSpeedMultiplier")
	if typeof(mult) == "number" and mult > 0 then
		return mult
	end
	return 1.0
end

local function updateSprintState()
	local humanoid = currentHumanoid
	if not humanoid or humanoid.Health <= 0 then
		if isSprinting then
			isSprinting = false
			localPlayer:SetAttribute("IsSprinting", false)
			setFov(BASE_FOV)
		end
		return
	end

	local isMoving = humanoid.MoveDirection.Magnitude > 0.05
	local shouldSprint = isShiftHeld and isMoving and not isSliding
	if shouldSprint ~= isSprinting then
		isSprinting = shouldSprint
		localPlayer:SetAttribute("IsSprinting", isSprinting)
		setFov(if isSprinting then SPRINT_FOV else BASE_FOV)
	end

	if not isSliding and not isDashing then
		local baseSpeed = if isSprinting then SPRINT_WALK_SPEED else BASE_WALK_SPEED
		humanoid.WalkSpeed = baseSpeed * getPetSpeedMultiplier()
	end
end

local function endSlide(preserveMomentum: boolean)
	if not isSliding then
		return
	end
	isSliding = false
	lastSlideEndTime = os.clock()
	localPlayer:SetAttribute("IsSliding", false)

	local humanoid = currentHumanoid
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
		local baseSpeed = if isShiftHeld then SPRINT_WALK_SPEED else BASE_WALK_SPEED
		humanoid.WalkSpeed = baseSpeed * getPetSpeedMultiplier()
	end

	if preserveMomentum then
		local progress = math.clamp(slideElapsed / SLIDE_DURATION, 0, 1)
		local currentSpeed = SLIDE_START_SPEED + (SLIDE_END_SPEED - SLIDE_START_SPEED) * progress
		local boostSpeed = math.max(currentSpeed, SLIDE_JUMP_MIN_SPEED)
		slideJumpTimer = SLIDE_JUMP_BOOST_DURATION
		slideJumpVelocity = slideDirection * boostSpeed
	elseif not isDashing and movementVelocity then
		movementVelocity.Enabled = false
	end

	updateSprintState()
end

local function startSlide()
	local humanoid = currentHumanoid
	local rootPart = currentRootPart
	if not humanoid or not rootPart or humanoid.Health <= 0 then
		return
	end
	if isSliding or isDashing then
		return
	end
	if os.clock() - lastSlideEndTime < SLIDE_COOLDOWN then
		return
	end
	if humanoid.FloorMaterial == Enum.Material.Air then
		return
	end

	local moveDir = humanoid.MoveDirection
	local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
	if flatMove.Magnitude < 0.1 then
		return
	end

	slideDirection = flatMove.Unit
	slideElapsed = 0
	isSliding = true
	slideJumpTimer = 0
	localPlayer:SetAttribute("IsSliding", true)

	if isSprinting then
		isSprinting = false
		localPlayer:SetAttribute("IsSprinting", false)
		setFov(BASE_FOV)
	end

	local lv = ensureVelocityConstraint()
	if lv then
		lv.VectorVelocity = slideDirection * SLIDE_START_SPEED
		lv.Enabled = true
	end
end

local function dashDirectionInit(dir: Vector3)
	isDashing = true
	dashTimer = DASH_DURATION
	dashVelocity = Vector3.new(dir.X, 0, dir.Z).Unit * DASH_SPEED

	local lv = ensureVelocityConstraint()
	if lv then
		lv.VectorVelocity = dashVelocity
		lv.Enabled = true
	end
end

local function startDash()
	local humanoid = currentHumanoid
	local rootPart = currentRootPart
	if not humanoid or not rootPart or humanoid.Health <= 0 then
		return
	end
	if isDashing or dashCharges <= 0 then
		return
	end

	if isSliding then
		endSlide(false)
	end
	slideJumpTimer = 0

	dashCharges -= 1
	localPlayer:SetAttribute("DashCharges", dashCharges)

	local inputDir = getHorizontalMoveDirection()
	if inputDir.Magnitude < 0.01 then
		local camera = workspace.CurrentCamera
		if camera then
			local look = camera.CFrame.LookVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			inputDir = if flatLook.Magnitude > 0.001 then flatLook.Unit else rootPart.CFrame.LookVector
		else
			inputDir = rootPart.CFrame.LookVector
		end
	end

	dashDirectionInit(inputDir)
end

local function onCharacterAdded(character: Model)
	clearConnections()
	destroyVelocityConstraint()

	isSliding = false
	isDashing = false
	isSprinting = false
	slideJumpTimer = 0
	currentSlideRoll = 0
	localPlayer:SetAttribute("IsSprinting", false)
	localPlayer:SetAttribute("IsSliding", false)

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local rootPart = character:WaitForChild("HumanoidRootPart") :: BasePart

	currentCharacter = character
	currentHumanoid = humanoid
	currentRootPart = rootPart
	humanoid.WalkSpeed = BASE_WALK_SPEED * getPetSpeedMultiplier()
	setFov(BASE_FOV)

	table.insert(characterConnections, humanoid.Jumping:Connect(function(active: boolean)
		if active and isSliding then
			endSlide(true)
		end
	end))

	table.insert(characterConnections, humanoid.Died:Connect(function()
		endSlide(false)
		isDashing = false
		isSprinting = false
		localPlayer:SetAttribute("IsSprinting", false)
		localPlayer:SetAttribute("IsSliding", false)
		destroyVelocityConstraint()
		setFov(BASE_FOV)
	end))
end

local function onCharacterRemoving()
	endSlide(false)
	isDashing = false
	isSprinting = false
	slideJumpTimer = 0
	currentSlideRoll = 0
	localPlayer:SetAttribute("IsSprinting", false)
	localPlayer:SetAttribute("IsSliding", false)
	clearConnections()
	destroyVelocityConstraint()
	currentCharacter = nil
	currentHumanoid = nil
	currentRootPart = nil
	setFov(BASE_FOV)
end

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.LeftShift then
		isShiftHeld = true
		updateSprintState()
	elseif input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.LeftControl then
		startSlide()
	elseif input.KeyCode == Enum.KeyCode.Q then
		startDash()
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject, _gameProcessed: boolean)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		isShiftHeld = false
		updateSprintState()
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	-- Recharge dash charges sequentially
	if dashCharges < MAX_DASH_CHARGES then
		dashRechargeElapsed += dt
		if dashRechargeElapsed >= DASH_RECHARGE_TIME then
			dashRechargeElapsed -= DASH_RECHARGE_TIME
			dashCharges = math.min(MAX_DASH_CHARGES, dashCharges + 1)
			localPlayer:SetAttribute("DashCharges", dashCharges)
			if dashCharges >= MAX_DASH_CHARGES then
				dashRechargeElapsed = 0
			end
		end
	else
		dashRechargeElapsed = 0
	end

	local humanoid = currentHumanoid
	local rootPart = currentRootPart
	if not humanoid or not rootPart or not currentCharacter or humanoid.Health <= 0 then
		return
	end

	updateSprintState()

	local lv = movementVelocity

	if isDashing then
		dashTimer -= dt
		if dashTimer <= 0 then
			isDashing = false
			if lv and not isSliding and slideJumpTimer <= 0 then
				lv.Enabled = false
			end
		elseif lv then
			lv.VectorVelocity = dashVelocity
			lv.Enabled = true
		end
	elseif isSliding then
		slideElapsed += dt
		local alpha = math.clamp(slideElapsed / SLIDE_DURATION, 0, 1)
		local speed = SLIDE_START_SPEED + (SLIDE_END_SPEED - SLIDE_START_SPEED) * alpha

		if lv then
			lv.VectorVelocity = slideDirection * speed
			lv.Enabled = true
		end

		humanoid.CameraOffset = humanoid.CameraOffset:Lerp(SLIDE_CAMERA_OFFSET, math.clamp(dt * 14, 0, 1))
		if slideElapsed >= SLIDE_DURATION then
			endSlide(false)
		end
	elseif slideJumpTimer > 0 then
		slideJumpTimer -= dt
		if humanoid.FloorMaterial ~= Enum.Material.Air or slideJumpTimer <= 0 then
			slideJumpTimer = 0
			if lv then
				lv.Enabled = false
			end
		elseif lv then
			lv.VectorVelocity = slideJumpVelocity
			lv.Enabled = true
		end
	else
		if humanoid.CameraOffset.Magnitude > 0.005 then
			humanoid.CameraOffset = humanoid.CameraOffset:Lerp(Vector3.zero, math.clamp(dt * 14, 0, 1))
		else
			humanoid.CameraOffset = Vector3.zero
		end
		if lv and lv.Enabled then
			lv.Enabled = false
		end
	end

	-- Subtle camera roll during slide
	local targetRoll = if isSliding then SLIDE_ROLL_DEGREES else 0
	currentSlideRoll += (targetRoll - currentSlideRoll) * math.clamp(dt * 12, 0, 1)
	if math.abs(currentSlideRoll) > 0.01 then
		local camera = workspace.CurrentCamera
		if camera then
			camera.CFrame = camera.CFrame * CFrame.Angles(0, 0, math.rad(currentSlideRoll))
		end
	end
end)

localPlayer.CharacterAdded:Connect(onCharacterAdded)
localPlayer.CharacterRemoving:Connect(onCharacterRemoving)

if localPlayer.Character then
	onCharacterAdded(localPlayer.Character)
end
