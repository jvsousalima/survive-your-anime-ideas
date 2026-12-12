--!strict
-- BuffEvents.luau
-- Implements all 5 Buff / Transformation (BUF) anime word events

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local CombatService = require(script.Parent.Parent.Parent.Services.CombatService)
local EventContext = require(script.Parent.Parent.EventContext)

local BuffEvents = {}

local function attachAuraGlow(player: Player, color: Color3, duration: number)
	local char = player.Character
	local torso = if char then (char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")) else nil
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	pe.LightEmission = 0.9
	pe.Rate = 28
	pe.Lifetime = NumberRange.new(0.4, 0.8)
	pe.Speed = NumberRange.new(4, 10)
	pe.Size = NumberSequence.new(0.6, 0)
	pe.Parent = torso
	Debris:AddItem(pe, duration)
end

function BuffEvents.Run(ctx: EventContext.Context)
	local id = ctx.WordId

	if id == "jjk_blackflash" then
		for _, p in ctx.GetLivingPlayers() do
			CombatService.SetMeleeBuff(p, "black_spark", 20)
			attachAuraGlow(p, ctx.PrimaryColor, 20)
		end

	elseif id == "db_instinct" then
		local target = ctx.Writer or ctx.GetLivingPlayers()[1]
		if target then
			CombatService.GrantDodgeCharges(target, 3)
			target:SetAttribute("SpeedMultiplier", 1.4)
			attachAuraGlow(target, ctx.PrimaryColor, 20)
			local t = task.delay(20, function()
				if target.Parent then
					target:SetAttribute("SpeedMultiplier", 1)
				end
			end)
			ctx.Trove:Add(function()
				pcall(task.cancel, t)
				if target.Parent then
					target:SetAttribute("SpeedMultiplier", 1)
				end
			end)
		end

	elseif id == "jojo_ora" then
		local target = ctx.Writer or ctx.GetLivingPlayers()[1]
		if target then
			CombatService.SetMeleeBuff(target, "phantom_barrage", 16)
			attachAuraGlow(target, ctx.PrimaryColor, 16)
		end

	elseif id == "meme_plot" then
		local target = ctx.Writer or ctx.GetLivingPlayers()[1]
		if target then
			CombatService.GrantPlotArmor(target)
			attachAuraGlow(target, ctx.PrimaryColor, 18)
		end

	elseif id == "meme_opening" then
		for _, p in ctx.GetLivingPlayers() do
			p:SetAttribute("SpeedMultiplier", 1.35)
			attachAuraGlow(p, ctx.PrimaryColor, 12)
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
	end
end

return BuffEvents
