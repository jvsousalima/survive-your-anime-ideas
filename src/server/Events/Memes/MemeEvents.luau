--!strict
-- MemeEvents.luau
-- Implements all 13 Anime Memes & Trolls (MEM) events including TRUCK-KUN

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local AssetOverride = require(Shared.Utils.AssetOverride)

local CombatService = require(script.Parent.Parent.Parent.Services.CombatService)
local EventContext = require(script.Parent.Parent.EventContext)

local MemeEvents = {}

local function buildProceduralTruck(): Model
	local m = Instance.new("Model")
	m.Name = "TruckKun"
	local body = EventContext.MakePart({ Name = "CargoBox", Size = Vector3.new(10, 10, 20), CFrame = CFrame.new(0, 6, 3), Color = Color3.fromRGB(245, 245, 250), Material = Enum.Material.SmoothPlastic, Parent = m })
	EventContext.MakePart({ Name = "Cab", Size = Vector3.new(9.6, 8, 7), CFrame = CFrame.new(0, 5, -10), Color = Color3.fromRGB(235, 240, 255), Material = Enum.Material.SmoothPlastic, Parent = m })
	EventContext.MakePart({ Name = "Windshield", Size = Vector3.new(8.6, 3.2, 0.5), CFrame = CFrame.new(0, 6.5, -13.6), Color = Color3.fromRGB(20, 35, 55), Material = Enum.Material.Glass, Parent = m })
	EventContext.MakePart({ Name = "HeadlightL", Size = Vector3.new(1.8, 1.4, 0.6), CFrame = CFrame.new(-3.2, 3.2, -13.7), Color = Color3.fromRGB(255, 245, 130), Parent = m })
	EventContext.MakePart({ Name = "HeadlightR", Size = Vector3.new(1.8, 1.4, 0.6), CFrame = CFrame.new(3.2, 3.2, -13.7), Color = Color3.fromRGB(255, 245, 130), Parent = m })
	EventContext.MakePart({ Name = "IsekaiStripe", Size = Vector3.new(10.2, 1.6, 19.5), CFrame = CFrame.new(0, 5.5, 3), Color = Color3.fromRGB(0, 225, 255), Parent = m })
	m.PrimaryPart = body
	return m
end

function MemeEvents.Run(ctx: EventContext.Context)
	local id = ctx.WordId
	local s = ctx.Scale

	if id == "meme_truck" then
		local t = task.spawn(function()
			for idx = 1, 3 do
				if not ctx.Container.Parent then break end
				local laneZ = math.random(-75, 75)
				local startPos = Vector3.new(-135, 0, laneZ)
				local endPos = Vector3.new(135, 0, laneZ + math.random(-35, 35))
				local truck = AssetOverride.GetModel("TruckKun", buildProceduralTruck)
				if truck:IsA("Model") then
					for _, d in truck:GetDescendants() do
						if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false end
					end
					truck:PivotTo(CFrame.lookAt(startPos, endPos))
				end
				truck.Parent = ctx.Container
				ctx.Trove:Add(truck)

				for step = 1, 22 do
					if not ctx.Container.Parent or not truck.Parent then break end
					local pos = startPos:Lerp(endPos, step / 22)
					if truck:IsA("Model") then
						truck:PivotTo(CFrame.lookAt(pos, endPos))
					end
					ctx.DamageInRadius(pos + Vector3.new(0, 6, 0), 14 * s, 45, 145, ctx.Writer, false)
					ctx.DamageBoss(220 * s, ctx.Writer)
					if step % 3 == 0 then
						ctx.Fracture(pos + Vector3.new(0, 6, 0), 18 * s, 90, 140)
					end
					task.wait(0.08)
				end
				if truck.Parent then truck:Destroy() end
				if idx < 3 then task.wait(0.45) end
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "jjk_boogie" then
		local t = task.spawn(function()
			for _ = 1, 5 do
				if not ctx.Container.Parent then break end
				local alive = ctx.GetLivingPlayers()
				if #alive >= 2 then
					local p1 = alive[math.random(1, #alive)]
					local p2 = alive[math.random(1, #alive)]
					if p1 ~= p2 and p1.Character and p2.Character then
						local h1 = p1.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						local h2 = p2.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if h1 and h2 then
							local cf1 = h1.CFrame
							h1.CFrame = h2.CFrame + Vector3.new(0, 4, 0)
							h2.CFrame = cf1 + Vector3.new(0, 4, 0)
						end
					end
				elseif #alive == 1 then
					local h1 = alive[1].Character and alive[1].Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if h1 then
						h1.CFrame = h1.CFrame + Vector3.new(math.random(-22, 22), 12, math.random(-22, 22))
					end
				end
				task.wait(3.0)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "db_yamcha" then
		local t = task.spawn(function()
			for _ = 1, 8 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(2)
				EventContext.SpawnTelegraph(ctx.Container, pos, 12 * s, ctx.PrimaryColor, 1.0)
				task.delay(1.0, function()
					if ctx.Container.Parent then
						ctx.DamageInRadius(pos, 14 * s, 28, 95, ctx.Writer, false)
						ctx.Fracture(pos, 18 * s, 75, 110)
					end
				end)
				task.wait(0.6)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "nar_talk" then
		for _, p in ctx.GetLivingPlayers() do
			CombatService.HealPlayer(p, 35)
		end
		Remotes.Get("NotificationToast"):FireAllClients(
			"Talk Therapy: \"We are the same...\" (+35 HP to everyone!)",
			"Discurso no Jutsu: \"Nós somos iguais...\" (+35 HP para todos!)",
			"#FFD000"
		)

	elseif id == "bl_illusion" then
		local t = task.spawn(function()
			for i = 1, 10 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(0)
				EventContext.SpawnTelegraph(ctx.Container, pos, 16 * s, ctx.SecondaryColor, 1.2)
				if i % 3 == 0 then
					task.delay(1.2, function()
						if ctx.Container.Parent then
							ctx.DamageInRadius(pos, 16 * s, 30, 80, ctx.Writer, false)
						end
					end)
				end
				task.wait(0.8)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "bc_scream" then
		local center = if ctx.Writer then (EventContext.GetPlayerPos(ctx.Writer) or Vector3.new(0, 6, 0)) else Vector3.new(0, 6, 0)
		local ring = EventContext.MakePart({
			Name = "ScreamWave",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2, 10, 10),
			CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
			Color = ctx.SecondaryColor,
			Transparency = 0.25,
			Parent = ctx.Container,
		})
		TweenService:Create(ring, TweenInfo.new(0.8), { Size = Vector3.new(1, 130, 130), Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.85)
		ctx.DamageInRadius(center, 65, 10, 115, ctx.Writer, false)

	elseif id == "sl_system" then
		local jumpCounts: { [Player]: number } = {}
		local conns: { RBXScriptConnection } = {}
		local targets = ctx.GetLivingPlayers()
		for _, p in targets do
			jumpCounts[p] = 0
			local char = p.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum then
				local c = hum.Jumping:Connect(function(active)
					if active then
						jumpCounts[p] = (jumpCounts[p] or 0) + 1
					end
				end)
				table.insert(conns, c)
			end
		end
		Remotes.Get("SystemQuestPrompt"):FireAllClients(6)
		local t = task.delay(6.0, function()
			for _, c in conns do
				c:Disconnect()
			end
			for p, jumps in jumpCounts do
				if p.Parent and jumps < 5 then
					local pos = EventContext.GetPlayerPos(p)
					if pos then
						local bolt = EventContext.MakePart({ Name = "PenaltyBolt", Size = Vector3.new(4, 120, 4), CFrame = CFrame.new(pos.X, 60, pos.Z), Color = ctx.SecondaryColor, Parent = ctx.Container })
						Debris:AddItem(bolt, 0.3)
						CombatService.DamagePlayer(p, 35, ctx.Writer, Vector3.new(0, 55, 0), "sl_system", true)
					end
				end
			end
		end)
		ctx.Trove:Add(function()
			pcall(task.cancel, t)
			for _, c in conns do
				c:Disconnect()
			end
		end)

	elseif id == "jojo_tbc" then
		local t = task.spawn(function()
			for _, p in ctx.GetLivingPlayers() do
				CombatService.SetTimeFrozen(p, true)
			end
			task.wait(2.5)
			for _, p in Players:GetPlayers() do
				CombatService.SetTimeFrozen(p, false)
				if p.Character and p:GetAttribute("InMatch") == true then
					CombatService.ApplyKnockback(p.Character, Vector3.new(math.random(-35, 35), 80, math.random(-35, 35)))
				end
			end
		end)
		ctx.Trove:Add(function()
			for _, p in Players:GetPlayers() do
				CombatService.SetTimeFrozen(p, false)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "jojo_menacing" then
		Workspace.Gravity = 115
		ctx.Trove:Add(function()
			Workspace.Gravity = 196.2
		end)
		task.delay(14, function()
			if Workspace.Gravity == 115 then
				Workspace.Gravity = 196.2
			end
		end)

	elseif id == "pk_snorlax" then
		local center = Vector3.new(0, 16 * s, 0)
		local snorlax = EventContext.MakePart({
			Name = "GiantSleeper",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(42 * s, 34 * s, 42 * s),
			CFrame = CFrame.new(center + Vector3.new(0, 90, 0)),
			Color = ctx.PrimaryColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = true,
			Parent = ctx.Container,
		})
		ctx.Trove:Add(snorlax)
		local t = task.spawn(function()
			TweenService:Create(snorlax, TweenInfo.new(1.1, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(center),
			}):Play()
			task.wait(0.85)
			if ctx.Container.Parent then
				ctx.DamageInRadius(Vector3.new(0, 4, 0), 42 * s, 38, 110, ctx.Writer, false)
				ctx.Fracture(Vector3.new(0, 4, 0), 38 * s, 85, 130)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "meme_filler" then
		for _, p in ctx.GetLivingPlayers() do
			p:SetAttribute("SpeedMultiplier", 0.55)
		end
		local t = task.delay(12, function()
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

	elseif id == "meme_ramen" then
		local t = task.spawn(function()
			for i = 1, 14 do
				if not ctx.Container.Parent then break end
				local pos = ctx.GetRandomArenaPos(45)
				local isGiant = (i % 4 == 0)
				local bowl = EventContext.MakePart({
					Name = "RamenBowl",
					Shape = Enum.PartType.Cylinder,
					Size = if isGiant then Vector3.new(6, 18, 18) else Vector3.new(3, 6, 6),
					CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
					Color = if isGiant then ctx.SecondaryColor else ctx.PrimaryColor,
					CanCollide = false,
					Parent = ctx.Container,
				})
				ctx.Trove:Add(bowl)
				TweenService:Create(bowl, TweenInfo.new(1.2), {
					Position = Vector3.new(pos.X, 2, pos.Z),
				}):Play()
				task.delay(1.2, function()
					if not bowl.Parent then return end
					if isGiant then
						ctx.DamageInRadius(Vector3.new(pos.X, 2, pos.Z), 11, 18, 80, ctx.Writer, false)
					else
						for _, p in ctx.GetLivingPlayers() do
							local pp = EventContext.GetPlayerPos(p)
							if pp and (pp - Vector3.new(pos.X, 2, pos.Z)).Magnitude <= 7 then
								CombatService.HealPlayer(p, 15)
							end
						end
					end
					bowl:Destroy()
				end)
				task.wait(0.55)
			end
		end)
		ctx.Trove:Add(t)

	elseif id == "meme_power" then
		local t = task.spawn(function()
			for _ = 1, 4 do
				if not ctx.Container.Parent then break end
				local alive = ctx.GetLivingPlayers()
				if #alive > 1 then
					for _, p in alive do
						local pos = EventContext.GetPlayerPos(p)
						local hasFriend = false
						if pos then
							for _, other in alive do
								if other ~= p then
									local op = EventContext.GetPlayerPos(other)
									if op and (op - pos).Magnitude <= 22 then
										hasFriend = true
										break
									end
								end
							end
							if hasFriend then
								CombatService.HealPlayer(p, 12)
							else
								CombatService.DamagePlayer(p, 14, ctx.Writer, Vector3.new(0, 35, 0), "meme_power", false)
							end
						end
					end
				end
				task.wait(2.5)
			end
		end)
		ctx.Trove:Add(t)
	end
end

return MemeEvents
