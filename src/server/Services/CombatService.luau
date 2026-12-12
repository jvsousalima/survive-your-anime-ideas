--!strict
-- CombatService.luau
-- Always-on PvP, Dash i-frames, Writer Invulnerability Barrier, R6 appearance, & CollisionGroups

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)

local DataService = require(script.Parent.DataService)

local CombatService = {}

local descriptionCache: { [number]: HumanoidDescription } = {}
local dashIFramesUntil: { [Player]: number } = {}
local lastDashTime: { [Player]: number } = {}
local lastAttackerInfo: { [Player]: { Attacker: Player, Timestamp: number } } = {}
local writerBarriers: { [Player]: Instance } = {}
local dodgeCharges: { [Player]: number } = {}
local plotArmorActive: { [Player]: boolean } = {}
local domainResonanceUsed: { [Player]: boolean } = {}
local meleeBuffUntil: { [Player]: { Kind: string, ExpiresAt: number } } = {}
local ghostPlayers: { [Player]: boolean } = {}

local function registerCollisionGroups()
	local groups = { "Players", "Ghosts", "Debris" }
	for _, g in groups do
		pcall(function()
			PhysicsService:RegisterCollisionGroup(g)
		end)
	end
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable("Ghosts", "Players", false)
		PhysicsService:CollisionGroupSetCollidable("Ghosts", "Default", false)
		PhysicsService:CollisionGroupSetCollidable("Ghosts", "Debris", false)
		PhysicsService:CollisionGroupSetCollidable("Ghosts", "Ghosts", false)
		PhysicsService:CollisionGroupSetCollidable("Debris", "Players", false)
		PhysicsService:CollisionGroupSetCollidable("Debris", "Debris", false)
	end)
end

function CombatService.SetCharacterCollisionGroup(character: Model, groupName: string)
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CollisionGroup = groupName
		end
	end
end

function CombatService.SetGhostState(player: Player, isGhost: boolean)
	ghostPlayers[player] = if isGhost then true else nil
	player:SetAttribute("IsGhost", isGhost)
	local char = player.Character
	if char then
		CombatService.SetCharacterCollisionGroup(char, if isGhost then "Ghosts" else "Players")
		for _, desc in char:GetDescendants() do
			if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
				desc.Transparency = if isGhost then 0.55 else 0
				if isGhost then
					desc.Material = Enum.Material.Neon
				else
					desc.Material = Enum.Material.Plastic
				end
			end
		end
	end
end

function CombatService.IsGhost(player: Player): boolean
	return ghostPlayers[player] == true
end

function CombatService.ApplyMatchPassives(player: Player)
	domainResonanceUsed[player] = false
	plotArmorActive[player] = false
	dodgeCharges[player] = 0
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and profile.Equipped.Passive == "iron_will" then
		hum.MaxHealth = 115
		hum.Health = 115
	elseif hum then
		hum.MaxHealth = 100
		hum.Health = 100
	end
end

function CombatService.SetWriterProtected(player: Player, protected: boolean)
	player:SetAttribute("WriterProtected", protected)
	local existing = writerBarriers[player]
	if existing then
		existing:Destroy()
		writerBarriers[player] = nil
	end

	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if protected and char then
		if hrp then
			hrp.Anchored = false
		end
		local ff = Instance.new("ForceField")
		ff.Name = "WriterShieldForceField"
		ff.Visible = true
		ff.Parent = char
		writerBarriers[player] = ff
	elseif hrp then
		hrp.Anchored = false
	end
end

function CombatService.IsWriterProtected(player: Player): boolean
	return player:GetAttribute("WriterProtected") == true
end

function CombatService.GrantDodgeCharges(player: Player, charges: number)
	dodgeCharges[player] = (dodgeCharges[player] or 0) + charges
	player:SetAttribute("DodgeCharges", dodgeCharges[player])
end

function CombatService.GrantPlotArmor(player: Player)
	plotArmorActive[player] = true
	player:SetAttribute("PlotArmor", true)
end

function CombatService.SetMeleeBuff(player: Player, kind: string, duration: number)
	meleeBuffUntil[player] = {
		Kind = kind,
		ExpiresAt = os.clock() + duration,
	}
	player:SetAttribute("MeleeBuff", kind)
	task.delay(duration, function()
		local info = meleeBuffUntil[player]
		if info and info.Kind == kind and os.clock() >= info.ExpiresAt then
			meleeBuffUntil[player] = nil
			player:SetAttribute("MeleeBuff", nil)
		end
	end)
end

function CombatService.GetMeleeBuff(player: Player): string?
	local info = meleeBuffUntil[player]
	if info and os.clock() < info.ExpiresAt then
		return info.Kind
	end
	return nil
end

function CombatService.SetTimeFrozen(player: Player, frozen: boolean)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp then
		hrp.Anchored = frozen
	end
	player:SetAttribute("TimeFrozen", frozen)
end

function CombatService.ApplyKnockback(character: Model, velocity: Vector3)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or hrp.Anchored then
		return
	end
	local att = hrp:FindFirstChildOfClass("Attachment")
	if not att then
		local created = Instance.new("Attachment")
		created.Parent = hrp
		att = created
	end
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att :: Attachment
	lv.MaxForce = 65000
	lv.VectorVelocity = velocity
	lv.Parent = hrp
	Debris:AddItem(lv, 0.22)
end

function CombatService.HealPlayer(player: Player, amount: number)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and hum.Health > 0 then
		hum.Health = math.min(hum.MaxHealth, hum.Health + amount)
	end
end

function CombatService.DamagePlayer(
	target: Player,
	amount: number,
	attacker: Player?,
	knockbackVec: Vector3?,
	sourceTag: string?,
	ignoreDodge: boolean?
): boolean
	if ghostPlayers[target] or CombatService.IsWriterProtected(target) then
		return false
	end
	local char = target.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hum or hum.Health <= 0 or not hrp then
		return false
	end

	if not ignoreDodge then
		local iframeUntil = dashIFramesUntil[target]
		if iframeUntil and os.clock() <= iframeUntil then
			return false
		end
	end

	local charges = dodgeCharges[target] or 0
	if charges > 0 and not ignoreDodge then
		dodgeCharges[target] = charges - 1
		target:SetAttribute("DodgeCharges", dodgeCharges[target])
		local offset = Vector3.new(math.random(-10, 10), 2, math.random(-10, 10))
		hrp.CFrame = hrp.CFrame + offset
		Remotes.Get("DashFX"):FireAllClients(target, hrp.Position, Vector3.new(0, 0, -1), Color3.fromRGB(220, 240, 255))
		return false
	end

	if attacker and attacker ~= target then
		lastAttackerInfo[target] = {
			Attacker = attacker,
			Timestamp = os.clock(),
		}
	end

	local nextHealth = hum.Health - amount
	if nextHealth <= 0 then
		if plotArmorActive[target] then
			plotArmorActive[target] = false
			target:SetAttribute("PlotArmor", false)
			hum.Health = 1
			Remotes.Get("NotificationToast"):FireClient(
				target,
				"PLOT ARMOR ACTIVATED! Survived at 1 HP!",
				"ARMADURA DE ROTEIRO! Sobreviveu com 1 HP!",
				"#FFD000"
			)
			return false
		end
		local profile = DataService.GetProfile(target)
		if profile and profile.Equipped.Passive == "domain_resonance" and not domainResonanceUsed[target] then
			domainResonanceUsed[target] = true
			hum.Health = 1
			Remotes.Get("NotificationToast"):FireClient(
				target,
				"DOMAIN RESONANCE SAVED YOU AT 1 HP!",
				"RESSONÂNCIA DE DOMÍNIO SALVOU COM 1 HP!",
				"#FF2D75"
			)
			return false
		end
	end

	hum:TakeDamage(amount)
	if knockbackVec and knockbackVec.Magnitude > 0.1 then
		CombatService.ApplyKnockback(char, knockbackVec)
	end
	if sourceTag and target:GetAttribute("LastDamageTag") ~= sourceTag then
		target:SetAttribute("LastDamageTag", sourceTag)
	end
	return true
end

local function applyR6Appearance(player: Player, character: Model)
	if player.UserId <= 0 then
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	task.spawn(function()
		local desc = descriptionCache[player.UserId]
		if not desc then
			local ok, fetched = pcall(function()
				return Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
			end)
			if ok and fetched then
				fetched.Torso = 0
				fetched.LeftArm = 0
				fetched.RightArm = 0
				fetched.LeftLeg = 0
				fetched.RightLeg = 0
				descriptionCache[player.UserId] = fetched
				desc = fetched
			end
		end
		if desc and hum.Parent and hum.Health > 0 then
			pcall(function()
				hum:ApplyDescriptionAsync(desc)
			end)
		end
	end)
end

local function onCharacterAdded(player: Player, character: Model)
	CombatService.SetCharacterCollisionGroup(character, if ghostPlayers[player] then "Ghosts" else "Players")
	applyR6Appearance(player, character)

	local hum = character:WaitForChild("Humanoid", 5) :: Humanoid?
	if not hum then
		return
	end
	hum.UseJumpPower = true
	hum.JumpPower = GameConfig.JUMP_POWER
	hum.WalkSpeed = GameConfig.BASE_WALKSPEED

	hum.Died:Connect(function()
		CombatService.SetWriterProtected(player, false)
		local info = lastAttackerInfo[player]
		if info and (os.clock() - info.Timestamp) <= GameConfig.KILL_CREDIT_WINDOW then
			local killer = info.Attacker
			if killer and killer.Parent == Players and killer ~= player then
				local awarded = DataService.AddCash(killer, GameConfig.CASH_PVP_KILL, true)
				local killerProf = DataService.GetProfile(killer)
				local killVFX = if killerProf then killerProf.Equipped.KillVFX else "kill_isekai_portal"
				local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					Remotes.Get("CosmeticSync"):FireAllClients("KillVFX", killVFX, hrp.Position)
				end
				Remotes.Get("NotificationToast"):FireClient(
					killer,
					"ELIMINATED " .. player.Name .. "! +" .. tostring(awarded) .. " YEN",
					"ELIMINOU " .. player.Name .. "! +" .. tostring(awarded) .. " YEN",
					"#FF2D75"
				)
			end
		end
		lastAttackerInfo[player] = nil
	end)
end

function CombatService.Init()
	registerCollisionGroups()

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			onCharacterAdded(player, char)
		end)
		if player.Character then
			onCharacterAdded(player, player.Character)
		end
	end)

	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(char)
			onCharacterAdded(player, char)
		end)
		if player.Character then
			onCharacterAdded(player, player.Character)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		CombatService.SetWriterProtected(player, false)
		dashIFramesUntil[player] = nil
		lastDashTime[player] = nil
		lastAttackerInfo[player] = nil
		dodgeCharges[player] = nil
		plotArmorActive[player] = nil
		domainResonanceUsed[player] = nil
		meleeBuffUntil[player] = nil
		ghostPlayers[player] = nil
	end)

	Remotes.Get("UseDash").OnServerEvent:Connect(function(player, dir)
		if typeof(dir) ~= "Vector3" or dir.Magnitude < 0.01 then
			return
		end
		local unitDir = dir.Unit
		local now = os.clock()
		local cd = GameConfig.DASH_COOLDOWN
		local profile = DataService.GetProfile(player)
		if profile and profile.Equipped.Passive == "flash_step" then
			cd = math.max(0.8, cd - 0.2)
		end
		local prev = lastDashTime[player] or 0
		if (now - prev) < (cd - 0.15) then
			return
		end
		lastDashTime[player] = now
		dashIFramesUntil[player] = now + GameConfig.DASH_IFRAMES

		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp then
			local trailColor = Color3.fromRGB(0, 235, 255)
			if profile and profile.Equipped.Trail == "trail_lightning_yellow" then
				trailColor = Color3.fromRGB(255, 235, 35)
			elseif profile and profile.Equipped.Trail == "trail_sakura_petals" then
				trailColor = Color3.fromRGB(255, 125, 195)
			elseif profile and profile.Equipped.Trail == "trail_void_glitch" then
				trailColor = Color3.fromRGB(175, 45, 255)
			elseif profile and profile.Equipped.Trail == "trail_rainbow_toon" then
				trailColor = Color3.fromRGB(255, 80, 180)
			elseif profile and profile.Equipped.Trail == "trail_manga_ink" then
				trailColor = Color3.fromRGB(245, 245, 255)
			end
			Remotes.Get("DashFX"):FireAllClients(player, hrp.Position, unitDir, trailColor)
		end
	end)

	Remotes.Get("RequestWeaponAttack").OnServerEvent:Connect(function(player, targetPos)
		if typeof(targetPos) ~= "Vector3" then
			return
		end
		local buff = CombatService.GetMeleeBuff(player)
		if not buff then
			return
		end
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp then
			return
		end
		local dmg = if buff == "phantom_barrage" then 24 else 18
		local kbForce = if buff == "black_spark" then 95 else 70
		for _, other in Players:GetPlayers() do
			if other ~= player and other:GetAttribute("InMatch") == true then
				local oChar = other.Character
				local oHrp = if oChar then oChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if oHrp and (oHrp.Position - hrp.Position).Magnitude <= 14 then
					local diff = oHrp.Position - hrp.Position
					local flat = Vector3.new(diff.X, 0.35, diff.Z)
					local pushDir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 1, 0)
					CombatService.DamagePlayer(other, dmg, player, pushDir * kbForce, buff, false)
				end
			end
		end
	end)
end

return CombatService
