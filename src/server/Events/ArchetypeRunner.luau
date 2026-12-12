--!strict
-- ArchetypeRunner.luau
-- Executes all 12 Procedural Archetypes for Layer 2 AI Classifier & Layer 3 Fallback

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local EventContext = require(script.Parent.EventContext)
local SummonEvents = require(script.Parent.Summons.SummonEvents)
local WeaponEvents = require(script.Parent.Weapons.WeaponEvents)

local ArchetypeRunner = {}

function ArchetypeRunner.Run(ctx: EventContext.Context)
	local arch = ctx.Archetype or "SHOCKWAVE_NOVA"
	local s = ctx.Scale
	local spd = ctx.Speed
	local c1 = ctx.PrimaryColor
	local c2 = ctx.SecondaryColor

	if arch == "ORBITAL_BEAM" then
		local pos = ctx.GetRandomArenaPos(0)
		EventContext.SpawnTelegraph(ctx.Container, pos, 18 * s, c1, 1.2)
		local t = task.spawn(function()
			task.wait(1.2)
			if not ctx.Container.Parent then return end
			local beam = EventContext.MakePart({
				Name = "ProcOrbitalBeam",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(170, 24 * s, 24 * s),
				CFrame = CFrame.new(pos.X, 85, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = c1,
				Transparency = 0.2,
				Parent = ctx.Container,
			})
			ctx.Trove:Add(beam)
			for step = 1, 16 do
				if not ctx.Container.Parent or not beam.Parent then break end
				ctx.DamageInRadius(Vector3.new(pos.X, 12, pos.Z), 16 * s, 20, 65, ctx.Writer, false)
				if step % 4 == 0 and ctx.Destructive then
					ctx.Fracture(Vector3.new(pos.X, 8, pos.Z), 22 * s, 70, 120)
				end
				task.wait(0.25 / spd)
			end
			if beam.Parent then beam:Destroy() end
		end)
		ctx.Trove:Add(t)

	elseif arch == "METEOR_BARRAGE" then
		local t = task.spawn(function()
			for _ = 1, 7 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(0)
				EventContext.SpawnTelegraph(ctx.Container, pos, 16 * s, c1, 1.3)
				local rock = EventContext.MakePart({
					Name = "ProcMeteor",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(16 * s, 16 * s, 16 * s),
					CFrame = CFrame.new(pos + Vector3.new(0, 120, 0)),
					Color = c1,
					Parent = ctx.Container,
				})
				TweenService:Create(rock, TweenInfo.new(1.3 / spd), { Position = pos + Vector3.new(0, 5, 0) }):Play()
				task.delay(1.3 / spd, function()
					if rock.Parent then
						ctx.DamageInRadius(pos, 18 * s, 32, 90, ctx.Writer, false)
						ctx.DamageBoss(140 * s, ctx.Writer)
						if ctx.Destructive then
							ctx.Fracture(pos, 22 * s, 80, 150)
						end
						rock:Destroy()
					end
				end)
				task.wait(0.55 / spd)
			end
		end)
		ctx.Trove:Add(t)

	elseif arch == "ELEMENTAL_TSUNAMI" then
		local wall = EventContext.MakePart({
			Name = "ProcTsunami",
			Size = Vector3.new(16, 22 * s, 230),
			CFrame = CFrame.new(-130, 11 * s, 0),
			Color = c1,
			Transparency = 0.25,
			Parent = ctx.Container,
		})
		ctx.Trove:Add(wall)
		local t = task.spawn(function()
			for step = 1, 24 do
				if not ctx.Container.Parent or not wall.Parent then break end
				local x = -130 + (step / 24) * 260
				wall.CFrame = CFrame.new(x, 11 * s, 0)
				for _, p in ctx.GetLivingPlayers() do
					local pp = EventContext.GetPlayerPos(p)
					if pp and math.abs(pp.X - x) <= 13 and pp.Y <= 22 * s then
						ctx.DamageInRadius(pp, 6, 22, 75, ctx.Writer, false)
					end
				end
				if ctx.Destructive and step % 4 == 0 then
					ctx.Fracture(Vector3.new(x, 10, 0), 34 * s, 70, 120)
				end
				task.wait(0.2 / spd)
			end
			if wall.Parent then wall:Destroy() end
		end)
		ctx.Trove:Add(t)

	elseif arch == "HUNTER_TITAN" then
		SummonEvents.SpawnGiantRobot(ctx, c1)

	elseif arch == "SWARM_SUMMON" then
		local swarm: { Part } = {}
		for i = 1, 8 do
			local ang = math.rad(i * 45)
			local spirit = EventContext.MakePart({
				Name = "SwarmSpirit_" .. tostring(i),
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(5 * s, 5 * s, 5 * s),
				CFrame = CFrame.new(math.cos(ang) * 55, 5, math.sin(ang) * 55),
				Color = c1,
				Parent = ctx.Container,
			})
			ctx.Trove:Add(spirit)
			table.insert(swarm, spirit)
		end
		local t = task.spawn(function()
			for _ = 1, 45 do
				if not ctx.Container.Parent then break end
				local players = ctx.GetLivingPlayers()
				for idx, sp in swarm do
					if sp.Parent and #players > 0 then
						local targetP = players[((idx - 1) % #players) + 1]
						local tp = EventContext.GetPlayerPos(targetP)
						if tp then
							local delta = tp - sp.Position
							if delta.Magnitude > 0.5 then
								sp.CFrame = CFrame.new(sp.Position + delta.Unit * (5 * spd))
							end
							if delta.Magnitude <= 6 then
								ctx.DamageInRadius(sp.Position, 6, 12, 45, ctx.Writer, false)
							end
						end
					end
				end
				task.wait(0.22)
			end
		end)
		ctx.Trove:Add(t)

	elseif arch == "DOMAIN_DOME" then
		local dome = EventContext.MakePart({
			Name = "ProcDomainDome",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(230 * s, 230 * s, 230 * s),
			CFrame = CFrame.new(0, 10, 0),
			Color = c1,
			Material = Enum.Material.ForceField,
			Transparency = 0.45,
			Parent = ctx.Container,
		})
		ctx.Trove:Add(dome)
		local t = task.spawn(function()
			for _ = 1, 6 do
				if not ctx.Container.Parent then break end
				local p = ctx.GetRandomArenaPos(4)
				ctx.DamageInRadius(p, 22 * s, 16, 45, ctx.Writer, false)
				task.wait(1.8)
			end
		end)
		ctx.Trove:Add(t)

	elseif arch == "GRAVITY_ANOMALY" then
		Workspace.Gravity = 95
		ctx.Trove:Add(function()
			Workspace.Gravity = 196.2
		end)
		task.delay(14, function()
			if Workspace.Gravity == 95 then
				Workspace.Gravity = 196.2
			end
		end)

	elseif arch == "SLASH_STORM" then
		local t = task.spawn(function()
			for _ = 1, 10 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(math.random(4, 24))
				local slash = EventContext.MakePart({
					Name = "ProcSlash",
					Size = Vector3.new(38 * s, 1.5, 4),
					CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(math.random(0, 180)), 0),
					Color = c1,
					Parent = ctx.Container,
				})
				Debris:AddItem(slash, 0.25)
				ctx.DamageInRadius(pos, 18 * s, 22, 65, ctx.Writer, false)
				if ctx.Destructive then
					ctx.Fracture(pos, 22 * s, 70, 110)
				end
				task.wait(0.42 / spd)
			end
		end)
		ctx.Trove:Add(t)

	elseif arch == "WEAPON_DROP" then
		WeaponEvents.Run(ctx)

	elseif arch == "CHAOS_RAIN" then
		local t = task.spawn(function()
			for _ = 1, 16 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(55)
				local obj = EventContext.MakePart({
					Name = "ChaosDrop",
					Size = Vector3.new(5 * s, 5 * s, 5 * s),
					CFrame = CFrame.new(pos) * CFrame.Angles(math.random(), math.random(), 0),
					Color = c1,
					Parent = ctx.Container,
				})
				TweenService:Create(obj, TweenInfo.new(0.95), { Position = Vector3.new(pos.X, 2, pos.Z) }):Play()
				task.delay(0.95, function()
					if obj.Parent then
						ctx.DamageInRadius(Vector3.new(pos.X, 2, pos.Z), 11 * s, 20, 75, ctx.Writer, false)
						obj:Destroy()
					end
				end)
				task.wait(0.35 / spd)
			end
		end)
		ctx.Trove:Add(t)

	elseif arch == "SHOCKWAVE_NOVA" then
		local origin = Vector3.new(0, 8, 0)
		local sphere = EventContext.MakePart({
			Name = "ShockwaveNova",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(12, 12, 12),
			CFrame = CFrame.new(origin),
			Color = c1,
			Transparency = 0.25,
			Parent = ctx.Container,
		})
		TweenService:Create(sphere, TweenInfo.new(1.1), {
			Size = Vector3.new(140 * s, 140 * s, 140 * s),
			Transparency = 1,
		}):Play()
		Debris:AddItem(sphere, 1.15)
		ctx.DamageInRadius(origin, 70 * s, 35, 115, ctx.Writer, false)
		ctx.DamageBoss(240 * s, ctx.Writer)
		if ctx.Destructive then
			ctx.Fracture(origin, 75 * s, 100, 170)
		end

	elseif arch == "TROLL_PHYSICS" then
		for _, p in ctx.GetLivingPlayers() do
			p:SetAttribute("SpeedMultiplier", 1.55)
		end
		local t = task.delay(10, function()
			for _, p in Players:GetPlayers() do
				p:SetAttribute("SpeedMultiplier", 1)
			end
		end)
		ctx.Trove:Add(function()
			pcall(task.cancel, t)
			for _, p in Players:GetPlayers() do
				p:SetAttribute("SpeedMultiplier", 1)
			end
		end)
	end
end

return ArchetypeRunner
