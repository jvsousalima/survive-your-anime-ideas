--!strict
-- WeaponEvents.luau
-- Implements all 10 droppable Weapon / Tool (WPN) anime word events

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetOverride = require(Shared.Utils.AssetOverride)

local CombatService = require(script.Parent.Parent.Parent.Services.CombatService)
local EventContext = require(script.Parent.Parent.EventContext)

local WeaponEvents = {}

local function buildSwordHandle(color: Color3, secColor: Color3, isGreatsword: boolean): Part
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.8, 0.8, 2.2)
	handle.Color = Color3.fromRGB(25, 25, 32)
	handle.Material = Enum.Material.Metal

	local blade = Instance.new("Part")
	blade.Name = "Blade"
	blade.Size = if isGreatsword then Vector3.new(1.1, 0.4, 7.5) else Vector3.new(0.45, 0.25, 5.5)
	blade.Color = color
	blade.Material = Enum.Material.Neon
	blade.CanCollide = false
	blade.CFrame = handle.CFrame * CFrame.new(0, 0, -4.0)
	blade.Parent = handle

	local guard = Instance.new("Part")
	guard.Name = "Guard"
	guard.Size = Vector3.new(1.8, 1.4, 0.4)
	guard.Color = secColor
	guard.Material = Enum.Material.Neon
	guard.CanCollide = false
	guard.CFrame = handle.CFrame * CFrame.new(0, 0, -1.2)
	guard.Parent = handle

	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = handle
	w1.Part1 = blade
	w1.Parent = handle
	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = handle
	w2.Part1 = guard
	w2.Parent = handle
	return handle
end

local function createAnimeTool(ctx: EventContext.Context): Tool
	local id = ctx.WordId
	local tool = Instance.new("Tool")
	tool.Name = ctx.TitleEN
	tool.RequiresHandle = true
	tool.CanBeDropped = false

	local isGreatsword = (id == "bc_antimagic")
	local handle: Part
	if id == "meme_opm" then
		handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.new(2.2, 2.2, 2.2)
		handle.Color = Color3.fromRGB(255, 45, 45)
		handle.Material = Enum.Material.Neon
	elseif id == "pk_orbs" then
		handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Shape = Enum.PartType.Ball
		handle.Size = Vector3.new(1.8, 1.8, 1.8)
		handle.Color = Color3.fromRGB(255, 45, 55)
		handle.Material = Enum.Material.Neon
	else
		local overrideKey = if id == "bc_antimagic" then "DemonGreatsword" else "AnimeKatana"
		local custom = AssetOverride.GetModel(overrideKey, function()
			return buildSwordHandle(ctx.PrimaryColor, ctx.SecondaryColor, isGreatsword)
		end)
		if custom:IsA("BasePart") then
			custom.Name = "Handle"
			handle = custom
		elseif custom:IsA("Model") then
			local base = custom.PrimaryPart or custom:FindFirstChildWhichIsA("BasePart")
			if base then
				base.Name = "Handle"
				for _, d in custom:GetDescendants() do
					if d:IsA("BasePart") and d ~= base then
						d.CanCollide = false
						d.Anchored = false
						local w = Instance.new("WeldConstraint")
						w.Part0 = base
						w.Part1 = d
						w.Parent = base
						d.Parent = base
					end
				end
				handle = base
			else
				handle = buildSwordHandle(ctx.PrimaryColor, ctx.SecondaryColor, isGreatsword)
			end
			custom:Destroy()
		else
			handle = buildSwordHandle(ctx.PrimaryColor, ctx.SecondaryColor, isGreatsword)
		end
	end

	handle.Anchored = false
	handle.CanCollide = false
	handle.Parent = tool

	local lastUse = 0
	tool.Activated:Connect(function()
		local char = tool.Parent
		if not char or not char:IsA("Model") then return end
		local player = Players:GetPlayerFromCharacter(char)
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not player or not hrp then return end

		local now = os.clock()
		if (now - lastUse) < 0.75 then return end
		lastUse = now

		local look = hrp.CFrame.LookVector
		if id == "aot_odm" then
			local att = hrp:FindFirstChildOfClass("Attachment")
			if not att then
				local created = Instance.new("Attachment")
				created.Parent = hrp
				att = created
			end
			local targetPos = hrp.Position + look * 45 + Vector3.new(0, 22, 0)
			local anchor = EventContext.MakePart({ Name = "ODMHook", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(targetPos), Color = ctx.SecondaryColor, Parent = workspace })
			local endAtt = Instance.new("Attachment")
			endAtt.Parent = anchor
			local beam = Instance.new("Beam")
			beam.Attachment0 = att :: Attachment
			beam.Attachment1 = endAtt
			beam.Width0 = 0.35
			beam.Width1 = 0.35
			beam.Color = ColorSequence.new(ctx.SecondaryColor)
			beam.Parent = anchor
			Debris:AddItem(anchor, 0.35)

			local lv = Instance.new("LinearVelocity")
			lv.Attachment0 = att :: Attachment
			lv.MaxForce = 95000
			lv.VectorVelocity = (targetPos - hrp.Position).Unit * 95
			lv.Parent = hrp
			Debris:AddItem(lv, 0.28)
			ctx.DamageInRadius(hrp.Position + look * 8, 10, 22, 55, player, false)
			ctx.DamageBoss(90, player)

		elseif id == "meme_opm" then
			local origin = hrp.Position + look * 12
			local wave = EventContext.MakePart({
				Name = "SeriousPunchWave",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(45, 45, 45),
				CFrame = CFrame.new(origin + look * 18),
				Color = Color3.fromRGB(255, 85, 45),
				Transparency = 0.3,
				Parent = workspace,
			})
			Debris:AddItem(wave, 0.45)
			ctx.DamageInRadius(origin + look * 20, 40, 85, 150, player, false)
			ctx.DamageBoss(550, player)
			ctx.Fracture(origin + look * 22, 48, 120, 220)
			tool:Destroy()

		elseif id == "pk_orbs" then
			local orbPos = hrp.Position + look * 14
			local orb = EventContext.MakePart({
				Name = "ThrownCaptureOrb",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(3, 3, 3),
				CFrame = CFrame.new(orbPos),
				Color = ctx.PrimaryColor,
				Parent = workspace,
			})
			Debris:AddItem(orb, 0.45)
			for _, other in Players:GetPlayers() do
				if other ~= player and other:GetAttribute("InMatch") == true then
					local op = EventContext.GetPlayerPos(other)
					if op and (op - orbPos).Magnitude <= 14 then
						CombatService.SetTimeFrozen(other, true)
						task.delay(3.5, function()
							CombatService.SetTimeFrozen(other, false)
						end)
					end
				end
			end
			ctx.DamageBoss(120, player)

		else
			local hitCenter = hrp.Position + look * 10
			local slash = EventContext.MakePart({
				Name = "WeaponSlashFX",
				Size = Vector3.new(9, 2, 12),
				CFrame = CFrame.lookAt(hitCenter, hitCenter + look),
				Color = ctx.PrimaryColor,
				Transparency = 0.25,
				Parent = workspace,
			})
			Debris:AddItem(slash, 0.25)
			local dmg = if id == "bc_antimagic" then 42 elseif id == "csm_chainsaw" then 36 else 28
			ctx.DamageInRadius(hitCenter, 13, dmg, 80, player, false)
			ctx.DamageBoss(dmg * 5, player)
			if ctx.Destructive then
				ctx.Fracture(hitCenter, 16, 65, 110)
			end
		end
	end)

	return tool
end

function WeaponEvents.Run(ctx: EventContext.Context)
	local id = ctx.WordId

	if id == "db_senzu" then
		for i = 1, 4 do
			local pos = ctx.GetRandomArenaPos(3)
			local pad = EventContext.MakePart({
				Name = "SenzuPouch_" .. tostring(i),
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(4.5, 4.5, 4.5),
				CFrame = CFrame.new(pos),
				Color = ctx.PrimaryColor,
				CanCollide = false,
				Parent = ctx.Container,
			})
			pad.CanTouch = true
			ctx.Trove:Add(pad)
			pad.Touched:Connect(function(hit)
				local char = hit.Parent
				if not char then return end
				local p = Players:GetPlayerFromCharacter(char)
				if p and pad.Parent then
					CombatService.HealPlayer(p, 100)
					pad:Destroy()
				end
			end)
		end
		return
	end

	local dropCount = if id == "meme_opm" then 1 else 3
	for i = 1, dropCount do
		local pos = if i == 1 and ctx.Writer
			then (EventContext.GetPlayerPos(ctx.Writer) or ctx.GetRandomArenaPos(0)) + Vector3.new(4, 0, 4)
			else ctx.GetRandomArenaPos(0)
		local ped = EventContext.MakePart({
			Name = "WeaponPedestal_" .. tostring(i),
			Size = Vector3.new(6, 2, 6),
			CFrame = CFrame.new(pos.X, 1.5, pos.Z),
			Color = ctx.PrimaryColor,
			Parent = ctx.Container,
		})
		ped.CanTouch = true
		local beacon = EventContext.MakePart({
			Name = "Beacon",
			Size = Vector3.new(2, 42, 2),
			CFrame = CFrame.new(pos.X, 22, pos.Z),
			Color = ctx.SecondaryColor,
			Transparency = 0.65,
			Parent = ped,
		})
		local _ = beacon
		ctx.Trove:Add(ped)

		local claimed = false
		ped.Touched:Connect(function(hit)
			if claimed then return end
			local char = hit.Parent
			if not char then return end
			local player = Players:GetPlayerFromCharacter(char)
			local bp = if player then player:FindFirstChildOfClass("Backpack") else nil
			if player and bp and ped.Parent then
				claimed = true
				local tool = createAnimeTool(ctx)
				tool.Parent = bp
				ped:Destroy()
			end
		end)
	end
end

return WeaponEvents
