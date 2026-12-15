--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatMath = require(Shared:WaitForChild("CombatMath") :: any)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local BASE_FOV = 70
local SPRINT_FOV = 80

local SLIDE_DURATION = 0.65
local SLIDE_COOLDOWN = 0.35
local SLIDE_CAMERA_OFFSET = Vector3.new(0, -1.5, 0)
local SLIDE_ROLL_DEGREES = 3.5

local SLIDE_JUMP_BOOST_DURATION = 0.35
local SLIDE_JUMP_MIN_SPEED = 32

local MAX_DASH_CHARGES = 2
local DASH_RECHARGE_TIME = 1.8
local DASH_DURATION = 0.18

local TREADMILL_IDLE_GRACE = 0.75
local TREADMILL_DRIFT_FACTOR = 0.4

local FOV_TWEEN_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- Initialize HUD-synced player attributes immediately
localPlayer:SetAttribute("DashCharges", MAX_DASH_CHARGES)
localPlayer:SetAttribute("MaxDashCharges", MAX_DASH_CHARGES)
localPlayer:SetAttribute("IsSprinting", false)
localPlayer:SetAttribute("IsSliding", false)

-- Contextual Treadmill Prompt UI
local promptGui = Instance.new("ScreenGui")
promptGui.Name = "TreadmillPromptGui"
promptGui.ResetOnSpawn = false
promptGui.IgnoreGuiInset = true
promptGui.Parent = playerGui

local treadmillPromptFrame = Instance.new("Frame")
treadmillPromptFrame.Name = "TreadmillPrompt"
treadmillPromptFrame.AnchorPoint = Vector2.new(0.5, 1)
treadmillPromptFrame.Position = UDim2.new(0.5, 0, 1, -130)
treadmillPromptFrame.Size = UDim2.fromOffset(330, 36)
treadmillPromptFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
treadmillPromptFrame.BackgroundTransparency = 0.18
treadmillPromptFrame.BorderSizePixel = 0
treadmillPromptFrame.Visible = false
treadmillPromptFrame.Parent = promptGui

local promptCorner = Instance.new("UICorner")
promptCorner.CornerRadius = UDim.new(0, 8)
promptCorner.Parent = treadmillPromptFrame

local promptStroke = Instance.new("UIStroke")
promptStroke.Thickness = 1.3
promptStroke.Color = Color3.fromRGB(70, 225, 255)
promptStroke.Transparency = 0.25
promptStroke.Parent = treadmillPromptFrame

local promptLabel = Instance.new("TextLabel")
promptLabel.Name = "PromptText"
promptLabel.BackgroundTransparency = 1
promptLabel.Size = UDim2.fromScale(1, 1)
promptLabel.Font = Enum.Font.GothamBold
promptLabel.TextSize = 13
promptLabel.TextColor3 = Color3.fromRGB(240, 244, 248)
promptLabel.Text = "Hold Forward to Run! (+Speed & +Coins)"
promptLabel.Parent = treadmillPromptFrame

local dashCharges = MAX_DASH_CHARGES
local dashRechargeElapsed = 0

local isShiftHeld = false
local isSprinting = false
local isSliding = false
local isDashing = false

local slideElapsed = 0
local lastSlideEndTime = 0
local slideStartSpeed = 46
local slideEndSpeed = 22
local slideDirection = Vector3.zero
local currentSlideRoll = 0

local slideJumpTimer = 0
local slideJumpVelocity = Vector3.zero

local dashTimer = 0
local dashVelocity = Vector3.zero

local treadmillIdleElapsed = 0

local currentCharacter: Model? = nil
local currentHumanoid: Humanoid? = nil
local currentRootPart: BasePart? = nil
local movementAttachment: Attachment? = nil
local movementVelocity: LinearVelocity? = nil
local activeFovTween: Tween? = nil
local characterConnections: { RBXScriptConnection } = {}

local function getSpeedStat(): number
	local val = localPlayer:GetAttribute("Speed")
	if typeof(val) == "number" and val == val then
		return math.max(0, val)
	end
	return 0
end

local function getWalkSpeed(): number
	return CombatMath.getWalkSpeedFromStat(getSpeedStat())
end

local function getSprintSpeed(): number
	return CombatMath.getSprintSpeedFromStat(getSpeedStat())
end

local function getSlideStartSpeed(): number
	return CombatMath.getSlideStartSpeedFromStat(getSpeedStat())
end

local function getDashSpeed(): number
	return CombatMath.getDashSpeedFromStat(getSpeedStat())
end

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

local function findOwnTreadmillUnderfoot(rootPos: Vector3): BasePart?
	local myPlot = localPlayer:GetAttribute("PlotIndex")
	if typeof(myPlot) ~= "number" then
		return nil
	end

	for _, inst in CollectionService:GetTagged("Treadmill") do
		if inst:IsA("BasePart") and inst:GetAttribute("PlotIndex") == myPlot then
			local localPos = inst.CFrame:PointToObjectSpace(rootPos)
			local half = inst.Size * 0.5
			if
				math.abs(localPos.X) <= half.X + 0.75
				and math.abs(localPos.Z) <= half.Z + 0.75
				and localPos.Y >= -1.0
				and localPos.Y <= half.Y + 6.5
			then
				return inst
			end
		end
	end
	return nil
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
		humanoid.WalkSpeed = if isSprinting then getSprintSpeed() else getWalkSpeed()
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
		humanoid.WalkSpeed = if isShiftHeld then getSprintSpeed() else getWalkSpeed()
	end

	if preserveMomentum then
		local progress = math.clamp(slideElapsed / SLIDE_DURATION, 0, 1)
		local currentSpeed = slideStartSpeed + (slideEndSpeed - slideStartSpeed) * progress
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
	slideStartSpeed = getSlideStartSpeed()
	slideEndSpeed = math.max(22, math.floor(slideStartSpeed * 0.48))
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
		lv.VectorVelocity = slideDirection * slideStartSpeed
		lv.Enabled = true
	end
end

local function dashDirectionInit(dir: Vector3)
	isDashing = true
	dashTimer = DASH_DURATION
	dashVelocity = Vector3.new(dir.X, 0, dir.Z).Unit * getDashSpeed()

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
	treadmillIdleElapsed = 0
	treadmillPromptFrame.Visible = false
	localPlayer:SetAttribute("IsSprinting", false)
	localPlayer:SetAttribute("IsSliding", false)

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local rootPart = character:WaitForChild("HumanoidRootPart") :: BasePart

	currentCharacter = character
	currentHumanoid = humanoid
	currentRootPart = rootPart
	humanoid.WalkSpeed = getWalkSpeed()
	setFov(BASE_FOV)

	table.insert(
		characterConnections,
		humanoid.Jumping:Connect(function(active: boolean)
			if active and isSliding then
				endSlide(true)
			end
		end)
	)

	table.insert(
		characterConnections,
		humanoid.Died:Connect(function()
			endSlide(false)
			isDashing = false
			isSprinting = false
			treadmillIdleElapsed = 0
			treadmillPromptFrame.Visible = false
			localPlayer:SetAttribute("IsSprinting", false)
			localPlayer:SetAttribute("IsSliding", false)
			destroyVelocityConstraint()
			setFov(BASE_FOV)
		end)
	)
end

local function onCharacterRemoving()
	endSlide(false)
	isDashing = false
	isSprinting = false
	slideJumpTimer = 0
	currentSlideRoll = 0
	treadmillIdleElapsed = 0
	treadmillPromptFrame.Visible = false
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
		treadmillPromptFrame.Visible = false
		return
	end

	updateSprintState()

	local lv = movementVelocity
	local applyingBeltDrift = false

	if isDashing then
		treadmillIdleElapsed = 0
		treadmillPromptFrame.Visible = false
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
		treadmillIdleElapsed = 0
		treadmillPromptFrame.Visible = false
		slideElapsed += dt
		local alpha = math.clamp(slideElapsed / SLIDE_DURATION, 0, 1)
		local speed = slideStartSpeed + (slideEndSpeed - slideStartSpeed) * alpha

		if lv then
			lv.VectorVelocity = slideDirection * speed
			lv.Enabled = true
		end

		humanoid.CameraOffset = humanoid.CameraOffset:Lerp(SLIDE_CAMERA_OFFSET, math.clamp(dt * 14, 0, 1))
		if slideElapsed >= SLIDE_DURATION then
			endSlide(false)
		end
	elseif slideJumpTimer > 0 then
		treadmillIdleElapsed = 0
		treadmillPromptFrame.Visible = false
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

		local treadmill = findOwnTreadmillUnderfoot(rootPart.Position)
		if treadmill and humanoid.MoveDirection.Magnitude <= 0.1 then
			treadmillPromptFrame.Visible = true
			treadmillIdleElapsed += dt
			if treadmillIdleElapsed >= TREADMILL_IDLE_GRACE then
				local driftLv = ensureVelocityConstraint()
				if driftLv then
					local backDir = -treadmill.CFrame.LookVector
					local flatBack = Vector3.new(backDir.X, 0, backDir.Z)
					if flatBack.Magnitude > 0.001 then
						flatBack = flatBack.Unit
					else
						flatBack = Vector3.new(0, 0, 1)
					end
					driftLv.VectorVelocity = flatBack * (getWalkSpeed() * TREADMILL_DRIFT_FACTOR)
					driftLv.Enabled = true
					applyingBeltDrift = true
				end
			end
		else
			treadmillIdleElapsed = 0
			treadmillPromptFrame.Visible = false
		end

		if not applyingBeltDrift and lv and lv.Enabled then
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
