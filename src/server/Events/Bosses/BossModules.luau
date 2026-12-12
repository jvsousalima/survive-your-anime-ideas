--!strict
-- BossModules.luau
-- Implements all 4 Multi-Phase Anime Raid Bosses with articulated models & telegraphed attacks

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetOverride = require(Shared.Utils.AssetOverride)

local CombatService = require(script.Parent.Parent.Parent.Services.CombatService)
local DestructionService = require(script.Parent.Parent.Parent.Services.DestructionService)
local EventContext = require(script.Parent.Parent.EventContext)

local BossModules = {}

export type BossId = "CursedKing" | "AzureSkyDragon" | "ColossalSteamTitan" | "MonarchOfShadows"

export type BossMetadata = {
	Id: BossId,
	NameEN: string,
	NamePT: string,
	PrimaryColor: Color3,
	SecondaryColor: Color3,
	BaseSize: Vector3,
	SpawnPos: Vector3,
}

BossModules.Catalog = {
	CursedKing = {
		Id = "CursedKing" :: BossId,
		NameEN = "THE CURSED KING (HEIAN)",
		NamePT = "O REI AMALDIÇOADO (HEIAN)",
		PrimaryColor = Color3.fromRGB(225, 25, 45),
		SecondaryColor = Color3.fromRGB(255, 165, 35),
		BaseSize = Vector3.new(14, 28, 12),
		SpawnPos = Vector3.new(0, 14, -75),
	},
	AzureSkyDragon = {
		Id = "AzureSkyDragon" :: BossId,
		NameEN = "AZURE SKY DRAGON",
		NamePT = "DRAGÃO CELESTE AZUL",
		PrimaryColor = Color3.fromRGB(0, 215, 255),
		SecondaryColor = Color3.fromRGB(255, 200, 45),
		BaseSize = Vector3.new(16, 14, 42),
		SpawnPos = Vector3.new(0, 52, -80),
	},
	ColossalSteamTitan = {
		Id = "ColossalSteamTitan" :: BossId,
		NameEN = "COLOSSAL STEAM TITAN",
		NamePT = "TITÃ COLOSSAL DE VAPOR",
		PrimaryColor = Color3.fromRGB(255, 75, 45),
		SecondaryColor = Color3.fromRGB(220, 220, 235),
		BaseSize = Vector3.new(32, 85, 24),
		SpawnPos = Vector3.new(0, 42, -108),
	},
	MonarchOfShadows = {
		Id = "MonarchOfShadows" :: BossId,
		NameEN = "MONARCH OF SHADOWS",
		NamePT = "MONARCA DAS SOMBRAS",
		PrimaryColor = Color3.fromRGB(145, 45, 255),
		SecondaryColor = Color3.fromRGB(0, 240, 255),
		BaseSize = Vector3.new(12, 26, 10),
		SpawnPos = Vector3.new(0, 24, -75),
	},
}

BossModules.Order = { "CursedKing", "AzureSkyDragon", "ColossalSteamTitan", "MonarchOfShadows" } :: { BossId }

local function buildCrownMaskFallback(): Model
	local m = Instance.new("Model")
	m.Name = "ColossalCrownMask"
	local mask = EventContext.MakePart({ Name = "MaskPlate", Size = Vector3.new(10, 8, 4), CFrame = CFrame.new(0, 0, 0), Color = Color3.fromRGB(245, 245, 255), Parent = m })
	EventContext.MakePart({ Name = "HornL", Size = Vector3.new(2.2, 8, 2.2), CFrame = CFrame.new(-4.5, 5, 0) * CFrame.Angles(0, 0, math.rad(18)), Color = Color3.fromRGB(255, 200, 40), Parent = m })
	EventContext.MakePart({ Name = "HornR", Size = Vector3.new(2.2, 8, 2.2), CFrame = CFrame.new(4.5, 5, 0) * CFrame.Angles(0, 0, math.rad(-18)), Color = Color3.fromRGB(255, 200, 40), Parent = m })
	m.PrimaryPart = mask
	return m
end

function BossModules.BuildModel(bossId: BossId, parent: Instance): Model
	local meta = BossModules.Catalog[bossId]
	local model = Instance.new("Model")
	model.Name = "RaidBoss_" .. bossId

	local torso = EventContext.MakePart({
		Name = "BossTorso",
		Size = meta.BaseSize,
		CFrame = CFrame.new(meta.SpawnPos),
		Color = Color3.fromRGB(24, 24, 34),
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})

	-- Glowing anime eyes + extra limbs / aura parts per boss
	EventContext.MakePart({
		Name = "BossEyeL",
		Size = Vector3.new(2.4, 1.4, 1.4),
		CFrame = torso.CFrame * CFrame.new(-meta.BaseSize.X * 0.2, meta.BaseSize.Y * 0.35, -meta.BaseSize.Z * 0.5),
		Color = meta.PrimaryColor,
		Parent = model,
	})
	EventContext.MakePart({
		Name = "BossEyeR",
		Size = Vector3.new(2.4, 1.4, 1.4),
		CFrame = torso.CFrame * CFrame.new(meta.BaseSize.X * 0.2, meta.BaseSize.Y * 0.35, -meta.BaseSize.Z * 0.5),
		Color = meta.PrimaryColor,
		Parent = model,
	})

	if bossId == "CursedKing" then
		for _, armPos in {
			Vector3.new(-10, 4, 0),
			Vector3.new(10, 4, 0),
			Vector3.new(-11, -3, -2),
			Vector3.new(11, -3, -2),
		} do
			EventContext.MakePart({
				Name = "HeianArm",
				Size = Vector3.new(4.5, 12, 4.5),
				CFrame = torso.CFrame * CFrame.new(armPos),
				Color = meta.PrimaryColor,
				Parent = model,
			})
		end
	elseif bossId == "AzureSkyDragon" then
		for seg = 1, 5 do
			EventContext.MakePart({
				Name = "DragonSegment_" .. tostring(seg),
				Size = Vector3.new(10 - seg, 10 - seg, 10),
				CFrame = torso.CFrame * CFrame.new(0, math.sin(seg) * 4, seg * 12),
				Color = if seg % 2 == 0 then meta.PrimaryColor else meta.SecondaryColor,
				Parent = model,
			})
		end
	end

	local crown = AssetOverride.GetModel("ColossalCrownMask", buildCrownMaskFallback)
	if crown:IsA("Model") then
		crown:PivotTo(torso.CFrame * CFrame.new(0, meta.BaseSize.Y * 0.55, 0))
		for _, d in crown:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
	end
	crown.Parent = model

	local hl = Instance.new("Highlight")
	hl.FillColor = meta.PrimaryColor
	hl.OutlineColor = meta.SecondaryColor
	hl.FillTransparency = 0.72
	hl.Parent = model

	model.PrimaryPart = torso
	model.Parent = parent
	return model
end

local function damageMatchArea(origin: Vector3, radius: number, dmg: number, kbForce: number)
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMatch") == true then
			local char = p.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hrp and (hrp.Position - origin).Magnitude <= radius then
				local diff = hrp.Position - origin
				local flat = Vector3.new(diff.X, 0.4, diff.Z)
				local dir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 1, 0)
				CombatService.DamagePlayer(p, dmg, nil, dir * kbForce, "RaidBoss", false)
			end
		end
	end
end

function BossModules.ExecuteAttack(bossId: BossId, model: Model, container: Instance, phase: number, attackIndex: number)
	local meta = BossModules.Catalog[bossId]
	local mult = if phase >= 2 then 1.3 else 1.0
	local c1 = meta.PrimaryColor
	local c2 = meta.SecondaryColor
	local bossPos = if model.PrimaryPart then model.PrimaryPart.Position else meta.SpawnPos

	if bossId == "CursedKing" then
		local move = ((attackIndex - 1) % 3) + 1
		if move == 1 then
			-- Cleave Grid
			for i = 1, 4 do
				local z = -70 + (i - 1) * 45
				local line = EventContext.MakePart({ Name = "CleaveTelegraph", Size = Vector3.new(190, 0.5, 6), CFrame = CFrame.new(0, 0.5, z), Color = c1, Transparency = 0.45, Parent = container })
				task.delay(1.1, function()
					if line.Parent then
						line.Size = Vector3.new(190, 16, 7)
						line.Transparency = 0.1
						damageMatchArea(Vector3.new(math.random(-35, 35), 4, z), 24, 24 * mult, 80)
						DestructionService.FractureInRadius(Vector3.new(0, 6, z), 26, 70, 110)
						Debris:AddItem(line, 0.25)
					end
				end)
			end
		elseif move == 2 then
			-- Flame Arrow tracking pillar
			local targetPos = Vector3.new(math.random(-55, 55), 0, math.random(-55, 55))
			EventContext.SpawnTelegraph(container, targetPos, 28 * mult, c2, 1.4)
			task.delay(1.4, function()
				if container.Parent then
					local pillar = EventContext.MakePart({ Name = "FlameArrowPillar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(120, 36 * mult, 36 * mult), CFrame = CFrame.new(targetPos.X, 60, targetPos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = c2, Parent = container })
					damageMatchArea(targetPos, 30 * mult, 38 * mult, 110)
					DestructionService.FractureInRadius(targetPos, 36 * mult, 90, 160)
					Debris:AddItem(pillar, 0.6)
				end
			end)
		else
			-- Shrine Pulse expanding dome
			local dome = EventContext.MakePart({ Name = "BossShrinePulse", Shape = Enum.PartType.Ball, Size = Vector3.new(14, 14, 14), CFrame = CFrame.new(bossPos), Color = c1, Transparency = 0.3, Parent = container })
			TweenService:Create(dome, TweenInfo.new(1.0), { Size = Vector3.new(140 * mult, 140 * mult, 140 * mult), Transparency = 1 }):Play()
			damageMatchArea(bossPos, 65 * mult, 28 * mult, 95)
			Debris:AddItem(dome, 1.05)
		end

	elseif bossId == "AzureSkyDragon" then
		local move = ((attackIndex - 1) % 3) + 1
		if move == 1 then
			-- Sweeping Blast Breath
			local beam = EventContext.MakePart({ Name = "DragonBreath", Size = Vector3.new(12, 12, 180), CFrame = CFrame.new(0, 8, 0), Color = c1, Transparency = 0.2, Parent = container })
			damageMatchArea(Vector3.new(0, 6, 0), 32, 32 * mult, 95)
			DestructionService.FractureInRadius(Vector3.new(0, 8, 0), 35, 80, 130)
			Debris:AddItem(beam, 0.85)
		elseif move == 2 then
			-- 3 Wind Twisters
			for _ = 1, 3 do
				local pos = Vector3.new(math.random(-65, 65), 14, math.random(-65, 65))
				local twister = EventContext.MakePart({ Name = "WindTwister", Shape = Enum.PartType.Cylinder, Size = Vector3.new(32, 18, 18), CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), Color = c1, Transparency = 0.45, Parent = container })
				damageMatchArea(pos, 18, 22 * mult, 100)
				Debris:AddItem(twister, 2.2)
			end
		else
			-- Meteor Dive
			local target = Vector3.new(math.random(-50, 50), 0, math.random(-50, 50))
			EventContext.SpawnTelegraph(container, target, 32, c2, 1.3)
			task.delay(1.3, function()
				if container.Parent then
					damageMatchArea(target, 34, 38 * mult, 115)
					DestructionService.FractureInRadius(target, 38, 95, 160)
				end
			end)
		end

	elseif bossId == "ColossalSteamTitan" then
		local move = ((attackIndex - 1) % 3) + 1
		if move == 1 then
			-- Sweeping Arm Smash
			local arm = EventContext.MakePart({ Name = "ColossalArm", Size = Vector3.new(180, 16, 22), CFrame = CFrame.new(0, 14, -20), Color = c1, Parent = container })
			TweenService:Create(arm, TweenInfo.new(0.85), { CFrame = CFrame.new(0, 14, 50) }):Play()
			damageMatchArea(Vector3.new(0, 12, 10), 45, 34 * mult, 115)
			DestructionService.FractureInRadius(Vector3.new(0, 18, 10), 48, 95, 180)
			Debris:AddItem(arm, 0.9)
		elseif move == 2 then
			-- Scalding Steam Blast
			local steam = EventContext.MakePart({ Name = "SteamBlast", Shape = Enum.PartType.Ball, Size = Vector3.new(20, 20, 20), CFrame = CFrame.new(0, 10, -40), Color = c2, Transparency = 0.35, Parent = container })
			TweenService:Create(steam, TweenInfo.new(1.1), { Size = Vector3.new(155 * mult, 90, 155 * mult), Transparency = 1 }):Play()
			damageMatchArea(Vector3.new(0, 8, -20), 65 * mult, 26 * mult, 90)
			Debris:AddItem(steam, 1.15)
		else
			-- Boulder Rain
			for _ = 1, 5 do
				local pos = Vector3.new(math.random(-70, 70), 0, math.random(-70, 70))
				EventContext.SpawnTelegraph(container, pos, 16, c1, 1.1)
				task.delay(1.1, function()
					if container.Parent then
						damageMatchArea(pos, 18, 28 * mult, 85)
						DestructionService.FractureInRadius(pos, 22, 75, 120)
					end
				end)
			end
		end

	elseif bossId == "MonarchOfShadows" then
		local move = ((attackIndex - 1) % 3) + 1
		if move == 1 then
			-- Shadow Spear Rain
			for _ = 1, 7 do
				local pos = Vector3.new(math.random(-70, 70), 0, math.random(-70, 70))
				EventContext.SpawnTelegraph(container, pos, 12, c2, 0.9)
				task.delay(0.9, function()
					if container.Parent then
						local spear = EventContext.MakePart({ Name = "ShadowSpear", Size = Vector3.new(3, 60, 3), CFrame = CFrame.new(pos.X, 30, pos.Z), Color = c1, Parent = container })
						damageMatchArea(pos, 14, 26 * mult, 75)
						Debris:AddItem(spear, 0.35)
					end
				end)
			end
		elseif move == 2 then
			-- Summon Shadow Guard chasers
			for i = 1, 2 do
				local guard = EventContext.MakePart({ Name = "ShadowGuard_" .. tostring(i), Size = Vector3.new(5, 10, 4), CFrame = CFrame.new(math.random(-40, 40), 5, math.random(-40, 40)), Color = c1, Parent = container })
				task.delay(2.5, function()
					if guard.Parent then
						damageMatchArea(guard.Position, 16, 22 * mult, 75)
						guard:Destroy()
					end
				end)
			end
		else
			-- Dark Nova
			local nova = EventContext.MakePart({ Name = "MonarchDarkNova", Shape = Enum.PartType.Ball, Size = Vector3.new(12, 12, 12), CFrame = CFrame.new(0, 12, 0), Color = c1, Transparency = 0.25, Parent = container })
			TweenService:Create(nova, TweenInfo.new(1.0), { Size = Vector3.new(135 * mult, 135 * mult, 135 * mult), Transparency = 1 }):Play()
			damageMatchArea(Vector3.new(0, 10, 0), 62 * mult, 34 * mult, 120)
			DestructionService.FractureInRadius(Vector3.new(0, 10, 0), 55, 90, 150)
			Debris:AddItem(nova, 1.05)
		end
	end
end

return BossModules
