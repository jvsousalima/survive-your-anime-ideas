--!strict
-- DisasterEvents.luau
-- Implements all 26 Disaster (DIS) anime word events

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local EventContext = require(script.Parent.Parent.EventContext)

local DisasterEvents = {}

local function spawnOrbitalBeam(ctx: EventContext.Context, pos: Vector3, radius: number, duration: number, color: Color3, trackTarget: boolean)
	EventContext.SpawnTelegraph(ctx.Container, pos, radius, color, 1.2)
	local thread = task.spawn(function()
		task.wait(1.2)
		if not ctx.Container.Parent then return end
		local beam = EventContext.MakePart({
			Name = "OrbitalBeam",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(180, radius * 1.4, radius * 1.4),
			CFrame = CFrame.new(pos.X, 90, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = color,
			Transparency = 0.15,
			Parent = ctx.Container,
		})
		ctx.Trove:Add(beam)

		local curPos = pos
		local elapsed = 0
		while elapsed < duration and ctx.Container.Parent and beam.Parent do
			local dt = task.wait(0.2)
			elapsed += dt
			if trackTarget then
				local bestY = -999
				local targetPos: Vector3? = nil
				for _, p in ctx.GetLivingPlayers() do
					local pp = EventContext.GetPlayerPos(p)
					if pp and pp.Y > bestY then
						bestY = pp.Y
						targetPos = pp
					end
				end
				if targetPos then
					local flat = Vector3.new(targetPos.X - curPos.X, 0, targetPos.Z - curPos.Z)
					if flat.Magnitude > 1 then
						curPos += flat.Unit * math.min(flat.Magnitude, 24 * ctx.Speed * dt)
					end
					beam.CFrame = CFrame.new(curPos.X, 90, curPos.Z) * CFrame.Angles(0, 0, math.rad(90))
				end
			end
			ctx.DamageInRadius(Vector3.new(curPos.X, 12, curPos.Z), radius * 1.1, 20, 55, ctx.Writer, false)
			if ctx.Destructive and math.floor(elapsed * 5) % 4 == 0 then
				ctx.Fracture(Vector3.new(curPos.X, 8, curPos.Z), radius * 1.2, 65, 110)
			end
		end
		if beam.Parent then
			beam:Destroy()
		end
	end)
	ctx.Trove:Add(thread)
end

local function spawnMeteor(ctx: EventContext.Context, targetPos: Vector3, radius: number, delaySec: number, color: Color3, secColor: Color3)
	EventContext.SpawnTelegraph(ctx.Container, targetPos, radius, color, delaySec)
	local thread = task.spawn(function()
		local rock = EventContext.MakePart({
			Name = "AnimeMeteor",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(radius * 1.1, radius * 1.1, radius * 1.1),
			CFrame = CFrame.new(targetPos + Vector3.new(12, 160, 12)),
			Color = color,
			Material = Enum.Material.Neon,
			Parent = ctx.Container,
		})
		local shell = EventContext.MakePart({
			Name = "MeteorCore",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(radius * 0.85, radius * 0.85, radius * 0.85),
			CFrame = rock.CFrame,
			Color = secColor,
			Material = Enum.Material.Slate,
			Parent = rock,
		})
		ctx.Trove:Add(rock)
		TweenService:Create(rock, TweenInfo.new(delaySec, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(targetPos + Vector3.new(0, radius * 0.25, 0)),
		}):Play()
		TweenService:Create(shell, TweenInfo.new(delaySec, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(targetPos + Vector3.new(0, radius * 0.25, 0)),
		}):Play()
		task.wait(delaySec)
		if not ctx.Container.Parent then return end

		ctx.DamageInRadius(targetPos, radius * 1.25, 58, 105, ctx.Writer, false)
		ctx.DamageBoss(240 * ctx.Scale, ctx.Writer)
		if ctx.Destructive then
			ctx.Fracture(targetPos, radius * 1.4, 90, 200)
		end
		if rock.Parent then
			TweenService:Create(rock, TweenInfo.new(0.4), { Size = rock.Size * 1.8, Transparency = 1 }):Play()
			Debris:AddItem(rock, 0.45)
		end
	end)
	ctx.Trove:Add(thread)
end

local function spawnSweepingWave(ctx: EventContext.Context, fromNeg: boolean, height: number, color: Color3, yLevel: number?, damage: number?)
	local startX = if fromNeg then -130 else 130
	local endX = if fromNeg then 130 else -130
	local y = yLevel or (height * 0.5)
	local wall = EventContext.MakePart({
		Name = "SweepingWave",
		Size = Vector3.new(16, height, 230),
		CFrame = CFrame.new(startX, y, 0),
		Color = color,
		Transparency = 0.25,
		Parent = ctx.Container,
	})
	ctx.Trove:Add(wall)

	local thread = task.spawn(function()
		local duration = 5.0 / ctx.Speed
		local steps = 25
		for s = 1, steps do
			if not ctx.Container.Parent or not wall.Parent then break end
			local alpha = s / steps
			local x = startX + (endX - startX) * alpha
			wall.CFrame = CFrame.new(x, y, 0)
			local hitCenter = Vector3.new(x, y, 0)
			for _, p in ctx.GetLivingPlayers() do
				local pp = EventContext.GetPlayerPos(p)
				if pp and math.abs(pp.X - x) <= 13 and math.abs(pp.Y - y) <= height * 0.55 then
					ctx.DamageInRadius(pp, 6, damage or 26, 75, ctx.Writer, false)
				end
			end
			if ctx.Destructive and s % 3 == 0 then
				ctx.Fracture(hitCenter + Vector3.new(0, 0, math.random(-65, 65)), 32 * ctx.Scale, 70, 120)
			end
			task.wait(duration / steps)
		end
		if wall.Parent then wall:Destroy() end
	end)
	ctx.Trove:Add(thread)
end

function DisasterEvents.Run(ctx: EventContext.Context)
	local id = ctx.WordId
	local s = ctx.Scale

	if id == "jjk_purple" then
		local startPos = Vector3.new(-100, 14, math.random(-35, 35))
		local endPos = Vector3.new(100, 14, -startPos.Z)
		local redOrb = EventContext.MakePart({ Name = "RedOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(10, 10, 10), CFrame = CFrame.new(startPos + Vector3.new(0, 0, -18)), Color = Color3.fromRGB(255, 35, 70), Parent = ctx.Container })
		local blueOrb = EventContext.MakePart({ Name = "BlueOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(10, 10, 10), CFrame = CFrame.new(startPos + Vector3.new(0, 0, 18)), Color = Color3.fromRGB(0, 180, 255), Parent = ctx.Container })
		ctx.Trove:Add(redOrb)
		ctx.Trove:Add(blueOrb)
		local t = task.spawn(function()
			TweenService:Create(redOrb, TweenInfo.new(1.1), { Position = startPos }):Play()
			TweenService:Create(blueOrb, TweenInfo.new(1.1), { Position = startPos }):Play()
			task.wait(1.15)
			if not ctx.Container.Parent then return end
			redOrb:Destroy()
			blueOrb:Destroy()
			local sphere = EventContext.MakePart({
				Name = "VoidPurpleSphere",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(28 * s, 28 * s, 28 * s),
				CFrame = CFrame.new(startPos),
				Color = ctx.PrimaryColor,
				Transparency = 0.1,
				Parent = ctx.Container,
			})
			ctx.Trove:Add(sphere)
			for step = 1, 24 do
				if not ctx.Container.Parent or not sphere.Parent then break end
				local p = startPos:Lerp(endPos, step / 24)
				sphere.CFrame = CFrame.new(p)
				ctx.DamageInRadius(p, 18 * s, 65, 110, ctx.Writer, false)
				ctx.DamageBoss(320 * s, ctx.Writer)
				ctx.Fracture(p, 26 * s, 95, 200)
				task.wait(0.14)
			end
			if sphere.Parent then sphere:Destroy() end
		end)
		ctx.Trove:Add(t)

	elseif id == "db_beam" then
		local t = task.spawn(function()
			local origin = Vector3.new(0, 10, -100)
			local beam = EventContext.MakePart({
				Name = "TurtleWaveBeam",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(220, 14 * s, 14 * s),
				CFrame = CFrame.new(origin) * CFrame.Angles(0, math.rad(90), 0),
				Color = ctx.PrimaryColor,
				Transparency = 0.15,
				Parent = ctx.Container,
			})
			ctx.Trove:Add(beam)
			for i = 1, 26 do
				if not ctx.Container.Parent or not beam.Parent then break end
				local yaw = math.rad(-55 + (i / 26) * 110)
				local dir = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
				local mid = origin + dir * 110
				beam.CFrame = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0)
				for dist = 25, 200, 35 do
					local sample = origin + dir * dist
					ctx.DamageInRadius(sample, 13 * s, 32, 85, ctx.Writer, false)
					ctx.Fracture(sample, 18 * s, 75, 150)
				end
				ctx.DamageBoss(180 * s, ctx.Writer)
				task.wait(0.18)
			end
			if beam.Parent then beam:Destroy() end
		end)
		ctx.Trove:Add(t)

	elseif id == "db_spiritbomb" then
		local target = ctx.GetRandomArenaPos(0)
		EventContext.SpawnTelegraph(ctx.Container, target, 55 * s, ctx.PrimaryColor, 4.5)
		local t = task.spawn(function()
			local orb = EventContext.MakePart({
				Name = "PlanetSphere",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(8, 8, 8),
				CFrame = CFrame.new(target + Vector3.new(0, 130, 0)),
				Color = ctx.PrimaryColor,
				Transparency = 0.12,
				Parent = ctx.Container,
			})
			ctx.Trove:Add(orb)
			TweenService:Create(orb, TweenInfo.new(3.0), { Size = Vector3.new(64 * s, 64 * s, 64 * s) }):Play()
			task.wait(3.2)
			if not ctx.Container.Parent then return end
			TweenService:Create(orb, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(target + Vector3.new(0, 18 * s, 0)),
			}):Play()
			task.wait(1.3)
			if not ctx.Container.Parent then return end
			ctx.DamageInRadius(target, 62 * s, 72, 130, ctx.Writer, false)
			ctx.DamageBoss(400 * s, ctx.Writer)
			ctx.Fracture(target, 70 * s, 110, 250)
			if orb.Parent then
				TweenService:Create(orb, TweenInfo.new(0.45), { Size = orb.Size * 1.7, Transparency = 1 }):Play()
				Debris:AddItem(orb, 0.5)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "op_buster" then
		local t = task.spawn(function()
			for wave = 1, 14 do
				if not ctx.Container.Parent then break end
				for _ = 1, 2 do
					local pos = ctx.GetRandomArenaPos(0)
					spawnMeteor(ctx, pos, 14 * s, 1.3, ctx.PrimaryColor, ctx.SecondaryColor)
				end
				task.wait(0.65)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "op_quake" then
		local t = task.spawn(function()
			ctx.Fracture(Vector3.new(0, 10, 0), 95 * s, 70, 90)
			spawnSweepingWave(ctx, true, 26 * s, ctx.SecondaryColor, 13 * s, 30)
			task.wait(0.8)
			if ctx.Container.Parent then
				spawnSweepingWave(ctx, false, 26 * s, ctx.SecondaryColor, 13 * s, 30)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "op_haki" then
		local t = task.spawn(function()
			for pulse = 1, 2 do
				if not ctx.Container.Parent then break end
				local ring = EventContext.MakePart({
					Name = "ConquerorPulse",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(3, 8, 8),
					CFrame = CFrame.new(0, 4, 0) * CFrame.Angles(0, 0, math.rad(90)),
					Color = ctx.PrimaryColor,
					Transparency = 0.2,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(ring)
				TweenService:Create(ring, TweenInfo.new(1.1), {
					Size = Vector3.new(2, 180 * s, 180 * s),
					Transparency = 1,
				}):Play()
				ctx.DamageInRadius(Vector3.new(0, 6, 0), 95 * s, 26, 115, ctx.Writer, false)
				ctx.DamageBoss(150 * s, ctx.Writer)
				Debris:AddItem(ring, 1.15)
				task.wait(2.2)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "nar_biju" then
		local target = ctx.GetRandomArenaPos(0)
		EventContext.SpawnTelegraph(ctx.Container, target, 68 * s, ctx.PrimaryColor, 2.2)
		local t = task.spawn(function()
			local orb = EventContext.MakePart({ Name = "BijuOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(8, 8, 8), CFrame = CFrame.new(target + Vector3.new(0, 28, 0)), Color = ctx.PrimaryColor, Parent = ctx.Container })
			ctx.Trove:Add(orb)
			TweenService:Create(orb, TweenInfo.new(1.8), { Size = Vector3.new(26 * s, 26 * s, 26 * s), Position = target + Vector3.new(0, 8, 0) }):Play()
			task.wait(2.1)
			if not ctx.Container.Parent then return end
			ctx.DamageInRadius(target, 75 * s, 70, 125, ctx.Writer, false)
			ctx.DamageBoss(350 * s, ctx.Writer)
			ctx.Fracture(target, 75 * s, 105, 220)
			if orb.Parent then
				TweenService:Create(orb, TweenInfo.new(0.45), { Size = Vector3.new(145 * s, 145 * s, 145 * s), Transparency = 1 }):Play()
				Debris:AddItem(orb, 0.5)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "nar_meteor" then
		local pos = ctx.GetRandomArenaPos(0)
		spawnMeteor(ctx, pos, 42 * s, 2.5, ctx.PrimaryColor, ctx.SecondaryColor)
		local t = task.spawn(function()
			task.wait(4.0)
			if ctx.Container.Parent then
				spawnMeteor(ctx, pos + Vector3.new(8, 0, -8), 46 * s, 2.2, ctx.SecondaryColor, ctx.PrimaryColor)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "nar_amaterasu" then
		local t = task.spawn(function()
			local patches: { Part } = {}
			for _ = 1, 14 do
				local pos = ctx.GetRandomArenaPos(0.5)
				local patch = EventContext.MakePart({
					Name = "BlackFlamePatch",
					Size = Vector3.new(16 * s, 1.2, 16 * s),
					CFrame = CFrame.new(pos),
					Color = Color3.fromRGB(15, 10, 25),
					Parent = ctx.Container,
				})
				local pe = Instance.new("ParticleEmitter")
				pe.Color = ColorSequence.new(Color3.fromRGB(20, 10, 35), ctx.SecondaryColor)
				pe.Rate = 24
				pe.Lifetime = NumberRange.new(0.5, 1.0)
				pe.Speed = NumberRange.new(4, 10)
				pe.Parent = patch
				ctx.Trove:Add(patch)
				table.insert(patches, patch)
			end
			for _ = 1, 20 do
				if not ctx.Container.Parent then break end
				for _, patch in patches do
					if patch.Parent then
						ctx.DamageInRadius(patch.Position, 10 * s, 12, 20, ctx.Writer, false)
					end
				end
				task.wait(0.6)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "aot_rumbling" then
		local t = task.spawn(function()
			local titans: { Part } = {}
			for i = 1, 6 do
				local z = -85 + (i - 1) * 34
				local titan = EventContext.MakePart({
					Name = "ColossalGiant_" .. tostring(i),
					Size = Vector3.new(18, 68 * s, 18),
					CFrame = CFrame.new(-125, 34 * s, z),
					Color = ctx.PrimaryColor,
					Material = Enum.Material.CrackedLava,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(titan)
				table.insert(titans, titan)
			end
			for step = 1, 30 do
				if not ctx.Container.Parent then break end
				local x = -125 + (step / 30) * 250
				for _, titan in titans do
					if titan.Parent then
						local z = titan.Position.Z
						titan.CFrame = CFrame.new(x, 34 * s, z)
						ctx.DamageInRadius(Vector3.new(x, 12, z), 18 * s, 35, 95, ctx.Writer, false)
						if step % 3 == 0 then
							ctx.Fracture(Vector3.new(x, 12, z), 24 * s, 85, 140)
						end
					end
				end
				task.wait(0.22)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "aot_beast" then
		local t = task.spawn(function()
			local origin = Vector3.new(115, 32, 0)
			for _ = 1, 16 do
				if not ctx.Container.Parent then break end
				local target = ctx.GetRandomArenaPos(2)
				local boulder = EventContext.MakePart({
					Name = "BeastBoulder",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(8 * s, 8 * s, 8 * s),
					CFrame = CFrame.new(origin),
					Color = ctx.PrimaryColor,
					Material = Enum.Material.Slate,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(boulder)
				TweenService:Create(boulder, TweenInfo.new(0.75, Enum.EasingStyle.Linear), {
					Position = target,
				}):Play()
				task.delay(0.75, function()
					if boulder.Parent then
						ctx.DamageInRadius(target, 14 * s, 32, 85, ctx.Writer, false)
						ctx.Fracture(target, 18 * s, 75, 120)
						boulder:Destroy()
					end
				end)
				task.wait(0.35)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "ds_sun" then
		spawnSweepingWave(ctx, true, 16 * s, ctx.PrimaryColor, 8 * s, 34)

	elseif id == "ds_thunder" then
		local t = task.spawn(function()
			for _ = 1, 14 do
				if not ctx.Container.Parent then break end
				local players = ctx.GetLivingPlayers()
				local pos = if #players > 0
					then (EventContext.GetPlayerPos(players[math.random(1, #players)]) or ctx.GetRandomArenaPos(0))
					else ctx.GetRandomArenaPos(0)
				EventContext.SpawnTelegraph(ctx.Container, pos, 14 * s, ctx.PrimaryColor, 1.1)
				task.delay(1.1, function()
					if not ctx.Container.Parent then return end
					local bolt = EventContext.MakePart({
						Name = "ThunderFlash",
						Size = Vector3.new(4, 150, 4),
						CFrame = CFrame.new(pos.X, 75, pos.Z),
						Color = ctx.PrimaryColor,
						Parent = ctx.Container,
					})
					ctx.DamageInRadius(pos, 15 * s, 36, 85, ctx.Writer, false)
					ctx.DamageBoss(120 * s, ctx.Writer)
					Debris:AddItem(bolt, 0.25)
				end)
				task.wait(0.42)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "bl_getsuga" or id == "bc_dimslash" then
		local t = task.spawn(function()
			local count = if id == "bc_dimslash" then 2 else 8
			for _ = 1, count do
				if not ctx.Container.Parent then break end
				local ang = math.rad(math.random(0, 360))
				local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
				local startP = -dir * 110 + Vector3.new(0, 12, 0)
				local endP = dir * 110 + Vector3.new(0, 12, 0)
				local slash = EventContext.MakePart({
					Name = "EnergyCrescent",
					Size = if id == "bc_dimslash" then Vector3.new(6, 95 * s, 38 * s) else Vector3.new(4, 24 * s, 34 * s),
					CFrame = CFrame.lookAt(startP, endP),
					Color = ctx.PrimaryColor,
					Transparency = 0.15,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(slash)
				for step = 1, 14 do
					if not ctx.Container.Parent or not slash.Parent then break end
					local p = startP:Lerp(endP, step / 14)
					slash.CFrame = CFrame.lookAt(p, endP)
					ctx.DamageInRadius(p, 20 * s, 32, 80, ctx.Writer, false)
					ctx.Fracture(p, 24 * s, 80, 130)
					task.wait(0.08)
				end
				if slash.Parent then slash:Destroy() end
				task.wait(0.45)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "bl_cero" then
		local pos = ctx.GetRandomArenaPos(0)
		spawnOrbitalBeam(ctx, pos, 22 * s, 4.5, ctx.PrimaryColor, false)

	elseif id == "bl_petals" then
		local t = task.spawn(function()
			local center = ctx.GetRandomArenaPos(12)
			local vortex = EventContext.MakePart({
				Name = "SakuraVortex",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(36 * s, 32 * s, 32 * s),
				CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
				Color = ctx.PrimaryColor,
				Transparency = 0.45,
				Parent = ctx.Container,
			})
			ctx.Trove:Add(vortex)
			for step = 1, 24 do
				if not ctx.Container.Parent or not vortex.Parent then break end
				local players = ctx.GetLivingPlayers()
				if #players > 0 then
					local tp = EventContext.GetPlayerPos(players[1])
					if tp then
						local flat = Vector3.new(tp.X - center.X, 0, tp.Z - center.Z)
						if flat.Magnitude > 1 then
							center += flat.Unit * math.min(flat.Magnitude, 14)
						end
					end
				end
				vortex.CFrame = CFrame.new(center.X, 18, center.Z) * CFrame.Angles(0, 0, math.rad(90))
				ctx.DamageInRadius(center, 18 * s, 18, 45, ctx.Writer, false)
				task.wait(0.4)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "jojo_roller" then
		local target = ctx.GetRandomArenaPos(0)
		EventContext.SpawnTelegraph(ctx.Container, target, 28 * s, ctx.PrimaryColor, 1.6)
		local t = task.spawn(function()
			local roller = EventContext.MakePart({
				Name = "SteamRoller",
				Size = Vector3.new(26 * s, 16 * s, 38 * s),
				CFrame = CFrame.new(target + Vector3.new(0, 120, 0)),
				Color = ctx.PrimaryColor,
				Material = Enum.Material.Metal,
				Parent = ctx.Container,
			})
			ctx.Trove:Add(roller)
			TweenService:Create(roller, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(target + Vector3.new(0, 8 * s, 0)),
			}):Play()
			task.wait(1.55)
			if not ctx.Container.Parent then return end
			ctx.DamageInRadius(target, 32 * s, 55, 115, ctx.Writer, false)
			ctx.DamageBoss(260 * s, ctx.Writer)
			ctx.Fracture(target, 38 * s, 95, 180)
			task.wait(0.8)
			if roller.Parent then roller:Destroy() end
		end)
		ctx.Trove:Add(t)

	elseif id == "csm_gun" then
		local t = task.spawn(function()
			for _ = 1, 22 do
				if not ctx.Container.Parent then break end
				local z = math.random(-85, 85)
				local y = math.random(4, 34)
				local tracer = EventContext.MakePart({
					Name = "GunTracer",
					Size = Vector3.new(220, 2.5, 2.5),
					CFrame = CFrame.new(0, y, z),
					Color = ctx.SecondaryColor,
					Parent = ctx.Container,
				})
				ctx.DamageInRadius(Vector3.new(math.random(-65, 65), y, z), 14 * s, 28, 70, ctx.Writer, false)
				ctx.Fracture(Vector3.new(math.random(-65, 65), y, z), 20 * s, 60, 100)
				Debris:AddItem(tracer, 0.18)
				task.wait(0.24)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "csm_bang" then
		local t = task.spawn(function()
			local targets = ctx.GetLivingPlayers()
			for i = 1, math.min(3, math.max(1, #targets)) do
				local pos = if targets[i] then (EventContext.GetPlayerPos(targets[i]) or ctx.GetRandomArenaPos(0)) else ctx.GetRandomArenaPos(0)
				EventContext.SpawnTelegraph(ctx.Container, pos, 18 * s, ctx.PrimaryColor, 1.5)
				task.delay(1.5, function()
					if ctx.Container.Parent then
						ctx.DamageInRadius(pos, 20 * s, 45, 125, ctx.Writer, false)
						ctx.Fracture(pos, 26 * s, 90, 150)
					end
				end)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "csm_bomb" then
		local t = task.spawn(function()
			for _ = 1, 14 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(1)
				spawnMeteor(ctx, pos, 14 * s, 1.2, ctx.PrimaryColor, ctx.SecondaryColor)
				task.wait(0.38)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "mha_smash" then
		local t = task.spawn(function()
			local center = Vector3.new(0, 12, 0)
			ctx.DamageInRadius(center, 70 * s, 40, 130, ctx.Writer, false)
			ctx.DamageBoss(260 * s, ctx.Writer)
			ctx.Fracture(center, 75 * s, 110, 180)
			for i = 1, 4 do
				local ring = EventContext.MakePart({
					Name = "SmashWave_" .. tostring(i),
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(4, 12, 12),
					CFrame = CFrame.new(0, i * 6, 0) * CFrame.Angles(0, 0, math.rad(90)),
					Color = ctx.PrimaryColor,
					Transparency = 0.2,
					Parent = ctx.Container,
				})
				TweenService:Create(ring, TweenInfo.new(0.85), { Size = Vector3.new(2, 160 * s, 160 * s), Transparency = 1 }):Play()
				Debris:AddItem(ring, 0.9)
				task.wait(0.15)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "mha_decay" then
		local t = task.spawn(function()
			for step = 1, 10 do
				if not ctx.Container.Parent then break end
				local rad = step * 12 * s
				local disc = EventContext.MakePart({
					Name = "DecayZone",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(1, rad * 2, rad * 2),
					CFrame = CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
					Color = ctx.PrimaryColor,
					Transparency = 0.45,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(disc)
				ctx.DamageInRadius(Vector3.new(0, 3, 0), rad, 18, 25, ctx.Writer, false)
				ctx.Fracture(Vector3.new(0, 6, 0), rad, 45, 110)
				Debris:AddItem(disc, 0.75)
				task.wait(0.65)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "mha_icefire" then
		local t = task.spawn(function()
			for i = 1, 12 do
				local p = Vector3.new(math.random(-95, -10), 14, math.random(-85, 85))
				local spike = EventContext.MakePart({ Name = "IceSpike", Size = Vector3.new(8 * s, 32 * s, 8 * s), CFrame = CFrame.new(p), Color = ctx.PrimaryColor, Transparency = 0.2, Parent = ctx.Container })
				ctx.Trove:Add(spike)
				ctx.DamageInRadius(p, 12 * s, 25, 65, ctx.Writer, false)
				ctx.Fracture(p, 16 * s, 60, 110)
			end
			for _ = 1, 6 do
				local p = Vector3.new(math.random(10, 95), 10, math.random(-85, 85))
				local fire = EventContext.MakePart({ Name = "FirePillar", Size = Vector3.new(18 * s, 28 * s, 18 * s), CFrame = CFrame.new(p), Color = ctx.SecondaryColor, Transparency = 0.25, Parent = ctx.Container })
				ctx.Trove:Add(fire)
				ctx.DamageInRadius(p, 16 * s, 28, 65, ctx.Writer, false)
				ctx.Fracture(p, 20 * s, 60, 110)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "pk_bolt" then
		local t = task.spawn(function()
			for _ = 1, 20 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(0)
				EventContext.SpawnTelegraph(ctx.Container, pos, 11 * s, ctx.PrimaryColor, 0.9)
				task.delay(0.9, function()
					if ctx.Container.Parent then
						local bolt = EventContext.MakePart({ Name = "VoltStrike", Size = Vector3.new(3.5, 120, 3.5), CFrame = CFrame.new(pos.X, 60, pos.Z), Color = ctx.PrimaryColor, Parent = ctx.Container })
						ctx.DamageInRadius(pos, 12 * s, 28, 70, ctx.Writer, false)
						Debris:AddItem(bolt, 0.2)
					end
				end)
				task.wait(0.32)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "pk_beam" then
		local pos = ctx.GetRandomArenaPos(0)
		spawnOrbitalBeam(ctx, pos, 18 * s, 6.0, ctx.PrimaryColor, true)
	end
end

return DisasterEvents
