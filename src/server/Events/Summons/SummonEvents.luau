--!strict
-- SummonEvents.luau
-- Implements all Anime & Survive-Your-Ideas 3D Summon NPC (SUM) events (including GiantRobot, GiantTRex, AlienUFO, BattleTank, GiantZombie, GiantShark)

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetOverride = require(Shared.Utils.AssetOverride)

local EventContext = require(script.Parent.Parent.EventContext)

local SummonEvents = {}

local function buildCursedWheel(): Model
	local m = Instance.new("Model")
	m.Name = "CursedWheel"
	local gold = Color3.fromRGB(255, 205, 45)
	local hub = EventContext.MakePart({ Name = "Hub", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.5, 4, 4), CFrame = CFrame.new(0, 0, 0), Color = gold, Parent = m })
	for i = 1, 8 do
		local ang = math.rad(i * 45)
		EventContext.MakePart({
			Name = "Spoke_" .. tostring(i),
			Size = Vector3.new(1.2, 1.2, 10),
			CFrame = CFrame.Angles(0, ang, 0),
			Color = gold,
			Parent = m,
		})
	end
	m.PrimaryPart = hub
	return m
end

local function findNearestTarget(ctx: EventContext.Context, fromPos: Vector3): (Vector3?, number)
	local bestTarget: Vector3? = nil
	local bestDist = 99999
	for _, p in ctx.GetLivingPlayers() do
		local pp = EventContext.GetPlayerPos(p)
		if pp then
			local d = (pp - fromPos).Magnitude
			if d < bestDist then
				bestDist = d
				bestTarget = pp
			end
		end
	end
	return bestTarget, bestDist
end

local function prepareBlenderModel(key: string, scale: number, parent: Instance): Model
	local inst = AssetOverride.GetModel(key)
	local model: Model
	if inst:IsA("Model") then
		model = inst
	else
		model = Instance.new("Model")
		model.Name = key
		inst.Parent = model
		if inst:IsA("BasePart") then
			model.PrimaryPart = inst
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	AssetOverride.ScaleModel(model, scale)
	model.Parent = parent
	return model
end

local function spawnHumanoidTitan(
	ctx: EventContext.Context,
	startPos: Vector3,
	heightScale: number,
	color: Color3,
	outlineColor: Color3,
	moveSpeed: number,
	hitDamage: number,
	duration: number,
	extraWheel: boolean?,
	leapSlam: boolean?
)
	local npc = prepareBlenderModel("GiantZombie", heightScale, ctx.Container)
	npc.Name = "AnimeTitanNPC"
	for _, d in npc:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "OriginPivot" then
			if string.find(d.Name, "Eye", 1, true) then
				d.Color = outlineColor
				d.Material = Enum.Material.Neon
			else
				d.Color = color
			end
		end
	end

	local hl = Instance.new("Highlight")
	hl.FillColor = color
	hl.OutlineColor = outlineColor
	hl.FillTransparency = 0.72
	hl.Parent = npc

	local wheel: Instance? = nil
	if extraWheel then
		wheel = AssetOverride.GetModel("CursedWheel", buildCursedWheel)
		if wheel:IsA("Model") then
			for _, d in wheel:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
				end
			end
		end
		wheel.Parent = npc
	end

	local curPos = Vector3.new(startPos.X, 0, startPos.Z)
	npc:PivotTo(CFrame.new(curPos))
	ctx.Trove:Add(npc)

	local thread = task.spawn(function()
		local elapsed = 0
		local speed = moveSpeed
		local adaptStep = 0
		while elapsed < duration and ctx.Container.Parent and npc.Parent do
			local dt = task.wait(0.14)
			elapsed += dt
			if extraWheel and math.floor(elapsed / 9) > adaptStep then
				adaptStep += 1
				speed *= 1.25
			end
			local bestTarget, bestDist = findNearestTarget(ctx, curPos)
			local target = bestTarget or Vector3.new(math.sin(elapsed) * 40, 0, math.cos(elapsed) * 40)
			local flat = Vector3.new(target.X - curPos.X, 0, target.Z - curPos.Z)
			local stepVec = if flat.Magnitude > 0.5 then flat.Unit * math.min(flat.Magnitude, speed * dt) else Vector3.zero
			local yLift = if leapSlam and math.floor(elapsed * 2) % 6 == 0 then 8 else math.abs(math.sin(elapsed * 7)) * 1.4
			curPos = Vector3.new(curPos.X + stepVec.X, yLift, curPos.Z + stepVec.Z)
			local lookTarget = Vector3.new(target.X, curPos.Y, target.Z)
			if (lookTarget - curPos).Magnitude < 0.1 then
				lookTarget = curPos + Vector3.new(0, 0, -1)
			end
			npc:PivotTo(CFrame.lookAt(curPos, lookTarget))
			if wheel and wheel:IsA("Model") then
				wheel:PivotTo(CFrame.new(curPos + Vector3.new(0, 21 * heightScale, 0)) * CFrame.Angles(0, elapsed * 3, 0))
			end
			if bestTarget and bestDist <= (11 * heightScale) then
				ctx.DamageInRadius(curPos + Vector3.new(0, 6, 0), 12 * heightScale, hitDamage, 85, ctx.Writer, false)
				if ctx.Destructive then
					ctx.Fracture(curPos + Vector3.new(0, 6, 0), 15 * heightScale, 70, 120)
				end
			end
		end
		if npc.Parent then npc:Destroy() end
	end)
	ctx.Trove:Add(thread)
end

-- =============================================================================
-- GIANT BLENDER MECHA ROBOT ("ROBO" / "ROBOT" / "MECHA")
-- =============================================================================
function SummonEvents.SpawnGiantRobot(ctx: EventContext.Context, customTint: Color3?)
	local s = math.max(1.0, ctx.Scale)
	local spawnXZ = ctx.GetRandomArenaPos(0)
	local groundPos = Vector3.new(spawnXZ.X * 0.55, 0, spawnXZ.Z * 0.55)

	EventContext.SpawnTelegraph(ctx.Container, groundPos, 24 * s, ctx.SecondaryColor, 1.0)
	local robot = prepareBlenderModel("GiantRobot", 1.15 * s, ctx.Container)
	if customTint then
		for _, d in robot:GetDescendants() do
			if d:IsA("BasePart") and string.find(d.Name, "Armor", 1, true) then
				d.Color = customTint
			end
		end
	end
	robot:PivotTo(CFrame.new(groundPos + Vector3.new(0, 110, 0)))
	ctx.Trove:Add(robot)

	local thread = task.spawn(function()
		-- Orbital Mecha Drop!
		for i = 1, 14 do
			if not ctx.Container.Parent or not robot.Parent then return end
			local alpha = i / 14
			local y = 110 * (1 - alpha * alpha)
			robot:PivotTo(CFrame.new(groundPos + Vector3.new(0, y, 0)))
			task.wait(0.05)
		end

		-- Impact Crater & Shockwave
		ctx.DamageInRadius(groundPos + Vector3.new(0, 5, 0), 26 * s, 35, 110, ctx.Writer, false)
		ctx.Fracture(groundPos + Vector3.new(0, 5, 0), 28 * s, 95, 160)

		local curPos = groundPos
		local elapsed = 0
		local nextLaserAt = 2.0
		while elapsed < 24 and ctx.Container.Parent and robot.Parent do
			local dt = task.wait(0.12)
			elapsed += dt

			local targetPos, bestDist = findNearestTarget(ctx, curPos)
			local goal = targetPos or Vector3.new(math.cos(elapsed * 0.7) * 55, 0, math.sin(elapsed * 0.7) * 55)
			local flat = Vector3.new(goal.X - curPos.X, 0, goal.Z - curPos.Z)
			local step = if flat.Magnitude > 2 then flat.Unit * math.min(flat.Magnitude, 28 * ctx.Speed * dt) else Vector3.zero
			local stompBob = math.abs(math.sin(elapsed * 5.5)) * 2.2
			curPos = Vector3.new(curPos.X + step.X, stompBob, curPos.Z + step.Z)

			local lookGoal = Vector3.new(goal.X, curPos.Y, goal.Z)
			if (lookGoal - curPos).Magnitude < 0.2 then
				lookGoal = curPos + Vector3.new(0, 0, -1)
			end
			local facingCF = CFrame.lookAt(curPos, lookGoal)
			robot:PivotTo(facingCF)

			-- Stomp damage & building crush
			if math.floor(elapsed * 4) % 3 == 0 then
				ctx.Fracture(curPos + Vector3.new(0, 8, 0), 18 * s, 70, 110)
			end
			if targetPos and bestDist <= 16 * s then
				ctx.DamageInRadius(curPos + Vector3.new(0, 6, 0), 16 * s, 26, 95, ctx.Writer, false)
			end

			-- Arm Plasma Laser Sweep!
			if elapsed >= nextLaserAt then
				nextLaserAt = elapsed + 2.6
				local muzzlePos = (facingCF * CFrame.new(8.5 * s, 23 * s, -12 * s)).Position
				local hitPos = Vector3.new(goal.X, 2, goal.Z)
				local beamVec = hitPos - muzzlePos
				local dist = math.clamp(beamVec.Magnitude, 12, 180)
				local mid = muzzlePos + beamVec.Unit * (dist * 0.5)

				local beam = EventContext.MakePart({
					Name = "MechaPlasmaLaser",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(dist, 4.5 * s, 4.5 * s),
					CFrame = CFrame.lookAt(mid, hitPos) * CFrame.Angles(0, math.rad(90), 0),
					Color = Color3.fromRGB(0, 235, 255),
					Transparency = 0.1,
					Parent = ctx.Container,
				})
				local blast = EventContext.MakePart({
					Name = "LaserImpactSphere",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(16 * s, 16 * s, 16 * s),
					CFrame = CFrame.new(hitPos),
					Color = Color3.fromRGB(255, 70, 90),
					Transparency = 0.2,
					Parent = ctx.Container,
				})
				Debris:AddItem(beam, 0.42)
				Debris:AddItem(blast, 0.45)

				ctx.DamageInRadius(hitPos, 16 * s, 30, 95, ctx.Writer, false)
				ctx.DamageBoss(160 * s, ctx.Writer)
				ctx.Fracture(hitPos, 20 * s, 85, 140)
			end
		end
		if robot.Parent then robot:Destroy() end
	end)
	ctx.Trove:Add(thread)
end

function SummonEvents.Run(ctx: EventContext.Context)
	local id = ctx.WordId
	local s = ctx.Scale

	if id == "idea_robo" then
		SummonEvents.SpawnGiantRobot(ctx, nil)

	elseif id == "idea_trex" then
		local spawnXZ = ctx.GetRandomArenaPos(0)
		local curPos = Vector3.new(spawnXZ.X * 0.6, 0, spawnXZ.Z * 0.6)
		local dino = prepareBlenderModel("GiantTRex", 1.15 * s, ctx.Container)
		dino:PivotTo(CFrame.new(curPos))
		ctx.Trove:Add(dino)

		local t = task.spawn(function()
			local elapsed = 0
			local nextBreath = 3.2
			while elapsed < 22 and ctx.Container.Parent and dino.Parent do
				local dt = task.wait(0.12)
				elapsed += dt
				local targetPos, bestDist = findNearestTarget(ctx, curPos)
				local goal = targetPos or Vector3.new(math.sin(elapsed) * 65, 0, math.cos(elapsed) * 65)
				local flat = Vector3.new(goal.X - curPos.X, 0, goal.Z - curPos.Z)
				local step = if flat.Magnitude > 1.5 then flat.Unit * math.min(flat.Magnitude, 36 * ctx.Speed * dt) else Vector3.zero
				local stride = math.abs(math.sin(elapsed * 7)) * 2.5
				curPos = Vector3.new(curPos.X + step.X, stride, curPos.Z + step.Z)
				local lookGoal = Vector3.new(goal.X, curPos.Y, goal.Z)
				if (lookGoal - curPos).Magnitude < 0.2 then lookGoal = curPos + Vector3.new(0, 0, -1) end
				local cf = CFrame.lookAt(curPos, lookGoal)
				dino:PivotTo(cf)

				ctx.Fracture(curPos + Vector3.new(0, 8, 0), 17 * s, 75, 120)
				if targetPos and bestDist <= 16 * s then
					ctx.DamageInRadius(curPos + Vector3.new(0, 6, 0), 16 * s, 32, 100, ctx.Writer, false)
				end

				if elapsed >= nextBreath then
					nextBreath = elapsed + 3.8
					local jawPos = (cf * CFrame.new(0, 22 * s, -10 * s)).Position
					local breathEnd = Vector3.new(goal.X, 3, goal.Z)
					local seg = breathEnd - jawPos
					local len = math.clamp(seg.Magnitude, 15, 160)
					local beam = EventContext.MakePart({
						Name = "KaijuAtomicBreath",
						Shape = Enum.PartType.Cylinder,
						Size = Vector3.new(len, 6 * s, 6 * s),
						CFrame = CFrame.lookAt(jawPos + seg.Unit * (len * 0.5), breathEnd) * CFrame.Angles(0, math.rad(90), 0),
						Color = Color3.fromRGB(0, 230, 255),
						Transparency = 0.15,
						Parent = ctx.Container,
					})
					Debris:AddItem(beam, 0.5)
					ctx.DamageInRadius(breathEnd, 18 * s, 34, 105, ctx.Writer, false)
					ctx.Fracture(breathEnd, 22 * s, 90, 150)
				end
			end
			if dino.Parent then dino:Destroy() end
		end)
		ctx.Trove:Add(t)

	elseif id == "idea_ufo" then
		local ufo = prepareBlenderModel("AlienUFO", 1.15 * s, ctx.Container)
		local curXZ = Vector3.new(0, 52, 0)
		ufo:PivotTo(CFrame.new(curXZ))
		ctx.Trove:Add(ufo)

		local beam = EventContext.MakePart({
			Name = "UFOTractorBeam",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(52, 20 * s, 20 * s),
			CFrame = CFrame.new(0, 26, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(65, 255, 130),
			Transparency = 0.55,
			Parent = ctx.Container,
		})
		ctx.Trove:Add(beam)

		local t = task.spawn(function()
			local elapsed = 0
			while elapsed < 22 and ctx.Container.Parent and ufo.Parent do
				local dt = task.wait(0.12)
				elapsed += dt
				local targetPos = findNearestTarget(ctx, Vector3.new(curXZ.X, 0, curXZ.Z))
				local goal = targetPos or Vector3.new(math.cos(elapsed * 0.9) * 70, 0, math.sin(elapsed * 0.9) * 70)
				local flat = Vector3.new(goal.X - curXZ.X, 0, goal.Z - curXZ.Z)
				local step = if flat.Magnitude > 1 then flat.Unit * math.min(flat.Magnitude, 42 * ctx.Speed * dt) else Vector3.zero
				curXZ = Vector3.new(curXZ.X + step.X, 52 + math.sin(elapsed * 3) * 3, curXZ.Z + step.Z)
				ufo:PivotTo(CFrame.new(curXZ) * CFrame.Angles(0, elapsed * 2.2, 0))
				beam.CFrame = CFrame.new(curXZ.X, curXZ.Y * 0.5, curXZ.Z) * CFrame.Angles(0, 0, math.rad(90))

				local groundBelow = Vector3.new(curXZ.X, 4, curXZ.Z)
				if math.floor(elapsed * 5) % 4 == 0 then
					ctx.DamageInRadius(groundBelow, 14 * s, 16, 95, ctx.Writer, false)
					ctx.Fracture(groundBelow, 16 * s, 65, 95)
				end
			end
			if ufo.Parent then ufo:Destroy() end
			if beam.Parent then beam:Destroy() end
		end)
		ctx.Trove:Add(t)

	elseif id == "idea_tank" then
		local tank = prepareBlenderModel("BattleTank", 1.15 * s, ctx.Container)
		local curPos = Vector3.new(-95, 0, 0)
		tank:PivotTo(CFrame.new(curPos))
		ctx.Trove:Add(tank)

		local t = task.spawn(function()
			local elapsed = 0
			local nextShot = 1.6
			while elapsed < 22 and ctx.Container.Parent and tank.Parent do
				local dt = task.wait(0.12)
				elapsed += dt
				local targetPos = findNearestTarget(ctx, curPos)
				local goal = targetPos or Vector3.new(math.cos(elapsed * 0.6) * 75, 0, math.sin(elapsed * 0.6) * 75)
				local flat = Vector3.new(goal.X - curPos.X, 0, goal.Z - curPos.Z)
				if flat.Magnitude > 26 then
					local step = flat.Unit * math.min(flat.Magnitude, 26 * ctx.Speed * dt)
					curPos = Vector3.new(curPos.X + step.X, 0, curPos.Z + step.Z)
				end
				local lookGoal = Vector3.new(goal.X, 0, goal.Z)
				if (lookGoal - curPos).Magnitude < 0.2 then lookGoal = curPos + Vector3.new(0, 0, -1) end
				local cf = CFrame.lookAt(curPos, lookGoal)
				tank:PivotTo(cf)
				ctx.Fracture(curPos + Vector3.new(0, 3, 0), 12 * s, 60, 100)

				if elapsed >= nextShot then
					nextShot = elapsed + 2.2
					local impact = Vector3.new(goal.X, 2, goal.Z)
					EventContext.SpawnTelegraph(ctx.Container, impact, 15 * s, Color3.fromRGB(255, 140, 30), 0.65)
					local shell = EventContext.MakePart({
						Name = "TankShell",
						Shape = Enum.PartType.Ball,
						Size = Vector3.new(2.5, 2.5, 2.5),
						CFrame = cf * CFrame.new(0, 6 * s, -15 * s),
						Color = Color3.fromRGB(255, 175, 40),
						Parent = ctx.Container,
					})
					TweenService:Create(shell, TweenInfo.new(0.65), { Position = impact }):Play()
					task.delay(0.65, function()
						if shell.Parent then shell:Destroy() end
						if not ctx.Container.Parent then return end
						local boom = EventContext.MakePart({
							Name = "TankExplosion",
							Shape = Enum.PartType.Ball,
							Size = Vector3.new(24 * s, 24 * s, 24 * s),
							CFrame = CFrame.new(impact),
							Color = Color3.fromRGB(255, 120, 25),
							Transparency = 0.2,
							Parent = ctx.Container,
						})
						Debris:AddItem(boom, 0.35)
						ctx.DamageInRadius(impact, 16 * s, 32, 100, ctx.Writer, false)
						ctx.Fracture(impact, 20 * s, 90, 150)
					end)
				end
			end
			if tank.Parent then tank:Destroy() end
		end)
		ctx.Trove:Add(t)

	elseif id == "idea_zombies" then
		local corners = {
			Vector3.new(-85, 0, -85),
			Vector3.new(85, 0, -85),
			Vector3.new(-85, 0, 85),
			Vector3.new(85, 0, 85),
		}
		for _, cPos in corners do
			spawnHumanoidTitan(ctx, cPos, 0.95 * s, Color3.fromRGB(92, 175, 82), Color3.fromRGB(255, 50, 50), 28 * ctx.Speed, 24, 20, false, false)
		end

	elseif id == "idea_shark" then
		local t = task.spawn(function()
			for wave = 1, 6 do
				if not ctx.Container.Parent then break end
				local ang = math.rad(wave * 60 + math.random(-20, 20))
				local startP = Vector3.new(math.cos(ang) * 125, -4, math.sin(ang) * 125)
				local endP = Vector3.new(-math.cos(ang) * 125, -4, -math.sin(ang) * 125)
				local shark = prepareBlenderModel("GiantShark", 1.2 * s, ctx.Container)
				ctx.Trove:Add(shark)

				task.spawn(function()
					for step = 1, 22 do
						if not ctx.Container.Parent or not shark.Parent then break end
						local a = step / 22
						local flatPos = startP:Lerp(endP, a)
						local arcY = math.sin(a * math.pi) * 28
						local cur = Vector3.new(flatPos.X, arcY, flatPos.Z)
						local nxt = startP:Lerp(endP, math.min(1, a + 0.05))
						local nxtCur = Vector3.new(nxt.X, math.sin(math.min(1, a + 0.05) * math.pi) * 28, nxt.Z)
						if (nxtCur - cur).Magnitude > 0.1 then
							shark:PivotTo(CFrame.lookAt(cur, nxtCur))
						end
						if arcY < 16 then
							ctx.DamageInRadius(cur, 15 * s, 30, 100, ctx.Writer, false)
							ctx.Fracture(cur, 18 * s, 80, 130)
						end
						task.wait(0.08 / ctx.Speed)
					end
					if shark.Parent then shark:Destroy() end
				end)
				task.wait(2.2)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "jjk_mahoraga" then
		spawnHumanoidTitan(ctx, ctx.GetRandomArenaPos(0), 1.2 * s, Color3.fromRGB(238, 236, 245), ctx.SecondaryColor, 32 * ctx.Speed, 34, 24, true, false)

	elseif id == "aot_aberrant" then
		for _ = 1, 3 do
			spawnHumanoidTitan(ctx, ctx.GetRandomArenaPos(0), 1.25 * s, ctx.PrimaryColor, ctx.SecondaryColor, 36 * ctx.Speed, 28, 18, false, true)
		end

	elseif id == "sl_arise" then
		for i = 1, 5 do
			local ang = math.rad(i * 72)
			spawnHumanoidTitan(ctx, Vector3.new(math.cos(ang) * 50, 0, math.sin(ang) * 50), 0.6 * s, Color3.fromRGB(28, 32, 65), ctx.PrimaryColor, 34 * ctx.Speed, 20, 20, false, false)
		end
		spawnHumanoidTitan(ctx, Vector3.new(0, 0, -60), 0.85 * s, Color3.fromRGB(45, 22, 95), Color3.fromRGB(255, 45, 95), 42 * ctx.Speed, 30, 22, false, true)

	elseif id == "sl_statue" then
		local statuePos = Vector3.new(0, 0, -110)
		local statue = prepareBlenderModel("GiantRobot", 1.45 * s, ctx.Container)
		for _, d in statue:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "OriginPivot" then
				if string.find(d.Name, "Visor", 1, true) or string.find(d.Name, "Reactor", 1, true) then
					d.Color = ctx.PrimaryColor
					d.Material = Enum.Material.Neon
				else
					d.Color = Color3.fromRGB(165, 175, 195)
					d.Material = Enum.Material.Slate
				end
			end
		end
		statue:PivotTo(CFrame.lookAt(statuePos, Vector3.new(0, 0, 0)))
		ctx.Trove:Add(statue)

		local headEyePos = statuePos + Vector3.new(0, 44 * s, 0)
		local t = task.spawn(function()
			for _ = 1, 6 do
				if not ctx.Container.Parent then break end
				task.wait(1.8)
				for _, p in ctx.GetLivingPlayers() do
					local char = p.Character
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if hrp and hrp.AssemblyLinearVelocity.Magnitude > 9 then
						local laser = EventContext.MakePart({
							Name = "StatueEyeLaser",
							Size = Vector3.new(2, 2, (hrp.Position - headEyePos).Magnitude),
							CFrame = CFrame.lookAt((headEyePos + hrp.Position) * 0.5, hrp.Position),
							Color = ctx.PrimaryColor,
							Parent = ctx.Container,
						})
						Debris:AddItem(laser, 0.25)
						ctx.DamageInRadius(hrp.Position, 6, 28, 70, ctx.Writer, false)
					end
				end
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "mha_nomu" then
		spawnHumanoidTitan(ctx, ctx.GetRandomArenaPos(0), 1.05 * s, ctx.PrimaryColor, ctx.SecondaryColor, 42 * ctx.Speed, 30, 20, false, true)
	end
end

return SummonEvents
