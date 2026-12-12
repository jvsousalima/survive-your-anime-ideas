--!strict
-- DomainEvents.luau
-- Implements all 9 Domain / Arena Modifier (DOM) anime word events

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetOverride = require(Shared.Utils.AssetOverride)

local CombatService = require(script.Parent.Parent.Parent.Services.CombatService)
local EventContext = require(script.Parent.Parent.EventContext)

local DomainEvents = {}

local function spawnDomainDome(ctx: EventContext.Context, radius: number, color: Color3, transparency: number): Part
	local dome = EventContext.MakePart({
		Name = "AnimeDomainDome",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(radius * 2, radius * 2, radius * 2),
		CFrame = CFrame.new(0, 10, 0),
		Color = color,
		Material = Enum.Material.ForceField,
		Transparency = transparency,
		Parent = ctx.Container,
	})
	ctx.Trove:Add(dome)
	return dome
end

function DomainEvents.Run(ctx: EventContext.Context)
	local id = ctx.WordId
	local s = ctx.Scale

	if id == "jjk_void" then
		spawnDomainDome(ctx, 130 * s, ctx.PrimaryColor, 0.35)
		local t = task.spawn(function()
			for _ = 1, 5 do
				if not ctx.Container.Parent then break end
				for _, p in ctx.GetLivingPlayers() do
					if p ~= ctx.Writer then
						CombatService.SetTimeFrozen(p, true)
					end
				end
				task.wait(1.2)
				for _, p in Players:GetPlayers() do
					if p:GetAttribute("TimeFrozen") then
						CombatService.SetTimeFrozen(p, false)
					end
				end
				task.wait(2.2)
			end
		end)
		ctx.Trove:Add(function()
			for _, p in Players:GetPlayers() do
				CombatService.SetTimeFrozen(p, false)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "jjk_shrine" then
		spawnDomainDome(ctx, 125 * s, ctx.PrimaryColor, 0.45)
		local shrine = AssetOverride.GetModel("ToriiGateShrine", function()
			return EventContext.MakePart({
				Name = "ShrineCenter",
				Size = Vector3.new(26, 36, 12),
				CFrame = CFrame.new(0, 18, 0),
				Color = ctx.PrimaryColor,
				Parent = ctx.Container,
			})
		end)
		if shrine:IsA("Model") then
			shrine:PivotTo(CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, 0))
			for _, d in shrine:GetDescendants() do
				if d:IsA("BasePart") then d.Anchored = true end
			end
		end
		shrine.Parent = ctx.Container
		ctx.Trove:Add(shrine)

		local t = task.spawn(function()
			for step = 1, 16 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(math.random(4, 24))
				local slash = EventContext.MakePart({
					Name = "ShrineCleave",
					Size = Vector3.new(34 * s, 1.2, 3.5),
					CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(math.random(0, 180)), math.rad(math.random(-35, 35))),
					Color = Color3.fromRGB(255, 40, 65),
					Parent = ctx.Container,
				})
				Debris:AddItem(slash, 0.25)
				ctx.DamageInRadius(pos, 18 * s, 18, 40, ctx.Writer, false)
				if step % 2 == 0 then
					ctx.Fracture(pos, 22 * s, 65, 110)
				end
				task.wait(0.7)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "db_gravity" then
		spawnDomainDome(ctx, 130 * s, ctx.PrimaryColor, 0.55)
		Workspace.Gravity = 560
		ctx.Trove:Add(function()
			Workspace.Gravity = 196.2
		end)
		local t = task.spawn(function()
			for _ = 1, 16 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(0)
				local wt = EventContext.MakePart({
					Name = "GravityWeight",
					Size = Vector3.new(7 * s, 7 * s, 7 * s),
					CFrame = CFrame.new(pos + Vector3.new(0, 85, 0)),
					Color = Color3.fromRGB(95, 110, 145),
					Material = Enum.Material.Metal,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(wt)
				task.delay(0.85, function()
					if wt.Parent then
						ctx.DamageInRadius(pos, 11 * s, 26, 30, ctx.Writer, false)
						wt:Destroy()
					end
				end)
				task.wait(0.65)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "op_toon" then
		spawnDomainDome(ctx, 130 * s, ctx.SecondaryColor, 0.55)
		local t = task.spawn(function()
			for _ = 1, 8 do
				if not ctx.Container.Parent then break end
				for _, p in ctx.GetLivingPlayers() do
					local char = p.Character
					if char then
						CombatService.ApplyKnockback(char, Vector3.new(math.random(-25, 25), 62, math.random(-25, 25)))
					end
				end
				local fistPos = ctx.GetRandomArenaPos(0)
				EventContext.SpawnTelegraph(ctx.Container, fistPos, 22 * s, ctx.SecondaryColor, 1.1)
				task.delay(1.1, function()
					if ctx.Container.Parent then
						local fist = EventContext.MakePart({
							Name = "GiantToonFist",
							Shape = Enum.PartType.Ball,
							Size = Vector3.new(26 * s, 26 * s, 26 * s),
							CFrame = CFrame.new(fistPos + Vector3.new(0, 10, 0)),
							Color = Color3.fromRGB(255, 245, 235),
							Parent = ctx.Container,
						})
						ctx.DamageInRadius(fistPos, 24 * s, 32, 95, ctx.Writer, false)
						Debris:AddItem(fist, 0.55)
					end
				end)
				task.wait(1.7)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "op_room" then
		spawnDomainDome(ctx, 125 * s, ctx.PrimaryColor, 0.4)
		local t = task.spawn(function()
			for _ = 1, 10 do
				if not ctx.Container.Parent then break end
				local pA = ctx.GetRandomArenaPos(12)
				local rock = EventContext.MakePart({
					Name = "ShamblesRock",
					Size = Vector3.new(10, 10, 10),
					CFrame = CFrame.new(pA),
					Color = ctx.PrimaryColor,
					Material = Enum.Material.Slate,
					CanCollide = true,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(rock)
				local players = ctx.GetLivingPlayers()
				if #players > 0 then
					local pick = players[math.random(1, #players)]
					local char = pick.Character
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if hrp then
						local oldPos = hrp.Position
						hrp.CFrame = CFrame.new(pA + Vector3.new(0, 6, 0))
						rock.CFrame = CFrame.new(oldPos)
					end
				end
				task.wait(1.5)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "ds_castle" then
		spawnDomainDome(ctx, 130 * s, ctx.PrimaryColor, 0.5)
		local t = task.spawn(function()
			local doors: { Part } = {}
			for i = 1, 6 do
				local pos = ctx.GetRandomArenaPos(math.random(16, 42))
				local shoji = EventContext.MakePart({
					Name = "ShojiPlatform_" .. tostring(i),
					Size = Vector3.new(24 * s, 2.5, 24 * s),
					CFrame = CFrame.new(pos),
					Color = Color3.fromRGB(165, 95, 55),
					Material = Enum.Material.Wood,
					CanCollide = true,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(shoji)
				table.insert(doors, shoji)
			end
			for _ = 1, 12 do
				if not ctx.Container.Parent then break end
				for _, d in doors do
					if d.Parent then
						d.CFrame = d.CFrame * CFrame.new(math.random(-14, 14), math.random(-6, 6), math.random(-14, 14))
					end
				end
				task.wait(1.2)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "bc_chrono" then
		spawnDomainDome(ctx, 130 * s, ctx.PrimaryColor, 0.6)
		local t = task.spawn(function()
			for _ = 1, 6 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(6)
				local sphere = EventContext.MakePart({
					Name = "ChronoBubble",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(20 * s, 20 * s, 20 * s),
					CFrame = CFrame.new(pos),
					Color = ctx.PrimaryColor,
					Material = Enum.Material.ForceField,
					Transparency = 0.25,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(sphere)
				for _, p in ctx.GetLivingPlayers() do
					local pp = EventContext.GetPlayerPos(p)
					if pp and (pp - pos).Magnitude <= 11 * s then
						CombatService.SetTimeFrozen(p, true)
						task.delay(3.5, function()
							CombatService.SetTimeFrozen(p, false)
						end)
					end
				end
				task.wait(2.2)
			end
		end)
		ctx.Trove:Add(function()
			for _, p in Players:GetPlayers() do
				CombatService.SetTimeFrozen(p, false)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "jojo_world" then
		spawnDomainDome(ctx, 135 * s, ctx.PrimaryColor, 0.4)
		local t = task.spawn(function()
			for _, p in ctx.GetLivingPlayers() do
				if p ~= ctx.Writer then
					CombatService.SetTimeFrozen(p, true)
				end
			end
			local knives: { { Part: Part, TargetPos: Vector3 } } = {}
			for _, p in ctx.GetLivingPlayers() do
				if p ~= ctx.Writer then
					local tp = EventContext.GetPlayerPos(p)
					if tp then
						for k = 1, 4 do
							local ang = math.rad(k * 90)
							local kPos = tp + Vector3.new(math.cos(ang) * 14, 6, math.sin(ang) * 14)
							local knife = EventContext.MakePart({
								Name = "DioKnife",
								Size = Vector3.new(1.2, 1.2, 4.5),
								CFrame = CFrame.lookAt(kPos, tp),
								Color = Color3.fromRGB(220, 235, 255),
								Parent = ctx.Container,
							})
							ctx.Trove:Add(knife)
							table.insert(knives, { Part = knife, TargetPos = tp })
						end
					end
				end
			end
			task.wait(4.0)
			for _, p in Players:GetPlayers() do
				CombatService.SetTimeFrozen(p, false)
			end
			for _, item in knives do
				if item.Part.Parent then
					item.Part.CFrame = CFrame.lookAt(item.TargetPos, item.TargetPos + Vector3.new(0, 0, 1))
					ctx.DamageInRadius(item.TargetPos, 8, 16, 45, ctx.Writer, false)
					Debris:AddItem(item.Part, 0.3)
				end
			end
		end)
		ctx.Trove:Add(function()
			for _, p in Players:GetPlayers() do
				CombatService.SetTimeFrozen(p, false)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "meme_beach" then
		local water = EventContext.MakePart({
			Name = "BeachEpisodeWater",
			Size = Vector3.new(240, 8, 240),
			CFrame = CFrame.new(0, 4, 0),
			Color = ctx.PrimaryColor,
			Material = Enum.Material.Neon,
			Transparency = 0.45,
			Parent = ctx.Container,
		})
		ctx.Trove:Add(water)
		local t = task.spawn(function()
			for _ = 1, 10 do
				if not ctx.Container.Parent then break end
				local bPos = ctx.GetRandomArenaPos(28)
				local ball = EventContext.MakePart({
					Name = "GiantBeachBall",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(18 * s, 18 * s, 18 * s),
					CFrame = CFrame.new(bPos),
					Color = ctx.SecondaryColor,
					CanCollide = true,
					Anchored = false,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(ball)
				ball.AssemblyLinearVelocity = Vector3.new(math.random(-35, 35), 25, math.random(-35, 35))
				ctx.DamageInRadius(bPos, 14 * s, 18, 95, ctx.Writer, false)
				task.wait(1.4)
			end
		end)
		ctx.Trove:Add(t)
	end
end

return DomainEvents
