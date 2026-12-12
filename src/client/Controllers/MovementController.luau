--!strict
-- MovementController.luau
-- R6 Sprint, Q-Key Anime Dash (IAS + UserInputService + Mobile), Stamina, Ghost Flight, & Afterimages

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)

local CameraController = require(script.Parent.CameraController)
local SoundController = require(script.Parent.SoundController)

local MovementController = {}

local localPlayer = Players.LocalPlayer
local stamina = GameConfig.MAX_STAMINA
local sprintInputHeld = false
local sprintMobileToggled = false
local lastStaminaSpend = 0
local lastDashTimestamp = 0
local typingLocked = false
local ghostMode = false
local equippedPassive: string? = nil

local gameplayContext: InputContext? = nil
local ghostVelocity: LinearVelocity? = nil
local ghostAttachment: Attachment? = nil

local function getDashCooldown(): number
	local cd = GameConfig.DASH_COOLDOWN
	if equippedPassive == "flash_step" then
		cd = math.max(0.8, cd - 0.2)
	end
	return cd
end

local function spawnAfterimage(character: Model, trailColor: Color3)
	local cloneParts = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
	local container = Instance.new("Model")
	container.Name = "DashAfterimage"
	container.Parent = workspace

	for _, partName in cloneParts do
		local src = character:FindFirstChild(partName)
		if src and src:IsA("BasePart") then
			local ghost = Instance.new("Part")
			ghost.Size = src.Size
			ghost.CFrame = src.CFrame
			ghost.Anchored = true
			ghost.CanCollide = false
			ghost.CanQuery = false
			ghost.CanTouch = false
			ghost.Material = Enum.Material.SmoothPlastic
			ghost.Color = trailColor
			ghost.Transparency = 0.55
			ghost.Parent = container

			TweenService:Create(ghost, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
			}):Play()
		end
	end
	Debris:AddItem(container, 0.3)
end

local function spawnWindRing(position: Vector3, lookDir: Vector3, color: Color3)
	local ring = Instance.new("Part")
	ring.Name = "DashWindRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.35
	ring.Size = Vector3.new(0.25, 2.5, 2.5)
	ring.CFrame = CFrame.lookAt(position, position + lookDir) * CFrame.Angles(0, math.rad(90), 0)
	ring.Parent = workspace

	TweenService:Create(ring, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, 7.5, 7.5),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.26)
end

function MovementController.SetPassive(passiveId: string?)
	equippedPassive = passiveId
end

function MovementController.SetTypingLocked(locked: boolean)
	typingLocked = locked
	if gameplayContext then
		gameplayContext.Enabled = not locked
	end
	if locked then
		sprintInputHeld = false
	end
end

function MovementController.SetSprintHeld(held: boolean)
	sprintMobileToggled = held
end

function MovementController.ToggleSprintMobile(): boolean
	sprintMobileToggled = not sprintMobileToggled
	return sprintMobileToggled
end

function MovementController.SetGhostFlight(enabled: boolean)
	ghostMode = enabled
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil

	if ghostVelocity then
		ghostVelocity:Destroy()
		ghostVelocity = nil
	end
	if ghostAttachment then
		ghostAttachment:Destroy()
		ghostAttachment = nil
	end

	if enabled and hrp and hum then
		hum.PlatformStand = true
		local att = Instance.new("Attachment")
		att.Parent = hrp
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.MaxForce = 45000
		lv.VectorVelocity = Vector3.zero
		lv.Parent = hrp
		ghostAttachment = att
		ghostVelocity = lv
	elseif hum then
		hum.PlatformStand = false
	end
end

function MovementController.TriggerDash(): boolean
	if typingLocked or ghostMode then
		return false
	end
	if UserInputService:GetFocusedTextBox() ~= nil then
		return false
	end
	if localPlayer:GetAttribute("TimeFrozen") == true then
		return false
	end
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or not hum or hum.Health <= 0 or not hrp then
		return false
	end

	local now = os.clock()
	local cd = getDashCooldown()
	if (now - lastDashTimestamp) < cd then
		return false
	end
	if stamina < GameConfig.DASH_COST then
		return false
	end

	lastDashTimestamp = now
	stamina = math.max(0, stamina - GameConfig.DASH_COST)
	lastStaminaSpend = now

	local moveDir = hum.MoveDirection
	local flatDir = Vector3.new(moveDir.X, 0, moveDir.Z)
	if flatDir.Magnitude < 0.05 then
		local look = hrp.CFrame.LookVector
		flatDir = Vector3.new(look.X, 0, look.Z)
		if flatDir.Magnitude < 0.05 then
			local cam = workspace.CurrentCamera
			if cam then
				local cLook = cam.CFrame.LookVector
				flatDir = Vector3.new(cLook.X, 0, cLook.Z)
			end
		end
	end
	local dashDir = if flatDir.Magnitude > 0.01 then flatDir.Unit else Vector3.new(0, 0, -1)

	local oldLv = hrp:FindFirstChild("DashVelocity")
	if oldLv then
		oldLv:Destroy()
	end

	local att = hrp:FindFirstChild("DashAttachment") :: Attachment?
	if not att then
		local created = Instance.new("Attachment")
		created.Name = "DashAttachment"
		created.Parent = hrp
		att = created
	end

	-- Horizontal-only plane impulse so gravity, slopes, and jumps never glitch or trip R6
	local lv = Instance.new("LinearVelocity")
	lv.Name = "DashVelocity"
	lv.Attachment0 = att :: Attachment
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	lv.MaxAxesForce = Vector3.new(120000, 0, 120000)
	lv.VectorVelocity = dashDir * GameConfig.DASH_SPEED
	lv.Parent = hrp
	Debris:AddItem(lv, GameConfig.DASH_DURATION)

	SoundController.Play2D("Dash", 0.85)
	CameraController.KickFOV(6, 0.22)
	spawnWindRing(hrp.Position, dashDir, Color3.fromRGB(0, 210, 255))
	spawnAfterimage(char, Color3.fromRGB(0, 210, 255))
	task.delay(0.08, function()
		if char.Parent then
			spawnAfterimage(char, Color3.fromRGB(95, 165, 255))
		end
	end)

	Remotes.Get("UseDash"):FireServer(dashDir)
	return true
end

function MovementController.GetStaminaState(): (number, number, number, boolean)
	local cd = getDashCooldown()
	local cdRemaining = math.max(0, cd - (os.clock() - lastDashTimestamp))
	return stamina, GameConfig.MAX_STAMINA, cdRemaining / cd, (sprintInputHeld or sprintMobileToggled)
end

local function bindIAS()
	local inputs = ReplicatedStorage:FindFirstChild("Inputs")
	if not inputs then
		inputs = ReplicatedStorage:WaitForChild("Inputs", 5)
	end
	local ctx = if inputs then inputs:FindFirstChild("GameplayContext") else nil
	if ctx and ctx:IsA("InputContext") then
		gameplayContext = ctx
		local sprintAct = ctx:FindFirstChild("SprintAction")
		if sprintAct and sprintAct:IsA("InputAction") then
			sprintAct.Pressed:Connect(function()
				if not typingLocked and UserInputService:GetFocusedTextBox() == nil then
					sprintInputHeld = true
				end
			end)
			sprintAct.Released:Connect(function()
				sprintInputHeld = false
			end)
		end

		local dashAct = ctx:FindFirstChild("DashAction")
		if dashAct and dashAct:IsA("InputAction") then
			-- Strip any mouse bindings so right-click camera rotation NEVER triggers Dash
			for _, child in dashAct:GetChildren() do
				if child:IsA("InputBinding") then
					if
						child.KeyCode == Enum.KeyCode.MouseRightButton
						or child.KeyCode == Enum.KeyCode.MouseLeftButton
						or child.KeyCode == Enum.KeyCode.MouseMiddleButton
					then
						child:Destroy()
					end
				end
			end
			dashAct.Pressed:Connect(function()
				MovementController.TriggerDash()
			end)
		end

		local atkAct = ctx:FindFirstChild("AttackAction")
		if atkAct and atkAct:IsA("InputAction") then
			atkAct.Pressed:Connect(function()
				if typingLocked or ghostMode or UserInputService:GetFocusedTextBox() ~= nil then
					return
				end
				if localPlayer:GetAttribute("MeleeBuff") ~= nil then
					local char = localPlayer.Character
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if hrp then
						Remotes.Get("RequestWeaponAttack"):FireServer(hrp.Position + hrp.CFrame.LookVector * 6)
						SoundController.Play2D("Slash", 0.75)
					end
				end
			end)
		end
	end
end

local function bindKeyboardFallback()
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or typingLocked or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			MovementController.TriggerDash()
		elseif input.KeyCode == Enum.KeyCode.LeftShift then
			sprintInputHeld = true
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftShift then
			sprintInputHeld = false
		end
	end)
end

function MovementController.Init()
	bindIAS()
	bindKeyboardFallback()

	Remotes.Get("DashFX").OnClientEvent:Connect(function(otherPlayer: Player, pos: Vector3, dir: Vector3, color: Color3)
		if otherPlayer == localPlayer then
			return
		end
		if typeof(pos) == "Vector3" and typeof(dir) == "Vector3" then
			spawnWindRing(pos, dir, color or Color3.fromRGB(0, 210, 255))
			if otherPlayer.Character then
				spawnAfterimage(otherPlayer.Character, color or Color3.fromRGB(0, 210, 255))
			end
		end
	end)

	localPlayer.CharacterAdded:Connect(function()
		stamina = GameConfig.MAX_STAMINA
		sprintInputHeld = false
		sprintMobileToggled = false
		if ghostMode then
			task.defer(function()
				MovementController.SetGhostFlight(true)
			end)
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hum or not hrp then
			return
		end

		if ghostMode and ghostVelocity and ghostVelocity.Parent then
			local cam = workspace.CurrentCamera
			local moveVec = hum.MoveDirection
			if cam and moveVec.Magnitude > 0.05 then
				local camLook = cam.CFrame.LookVector
				local vertical = camLook.Y * 45
				ghostVelocity.VectorVelocity = Vector3.new(moveVec.X * 54, vertical, moveVec.Z * 54)
			else
				ghostVelocity.VectorVelocity = Vector3.zero
			end
			return
		end

		if localPlayer:GetAttribute("TimeFrozen") == true then
			hum.WalkSpeed = 0
			return
		end

		local speedMult = (localPlayer:GetAttribute("SpeedMultiplier") :: number?) or 1
		local isMoving = hum.MoveDirection.Magnitude > 0.08
		local wantsSprint = (sprintInputHeld or sprintMobileToggled) and not typingLocked and isMoving

		local now = os.clock()
		if wantsSprint and stamina > 0.5 then
			stamina = math.max(0, stamina - GameConfig.SPRINT_DRAIN * dt)
			lastStaminaSpend = now
			hum.WalkSpeed = GameConfig.SPRINT_WALKSPEED * speedMult
			CameraController.SetSprintFOV(true)
		else
			if wantsSprint and stamina <= 0.5 then
				sprintMobileToggled = false
			end
			hum.WalkSpeed = GameConfig.BASE_WALKSPEED * speedMult
			CameraController.SetSprintFOV(false)
			if (now - lastStaminaSpend) >= GameConfig.STAMINA_REGEN_DELAY then
				local regenMult = if equippedPassive == "shinobi_footwork" then 1.1 else 1.0
				stamina = math.min(GameConfig.MAX_STAMINA, stamina + GameConfig.STAMINA_REGEN * regenMult * dt)
			end
		end
	end)
end

return MovementController
