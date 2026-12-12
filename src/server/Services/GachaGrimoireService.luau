--!strict
-- GachaGrimoireService.luau
-- Weighted Gacha Spins, Cosmetics equipping + live Aura VFX, & Grimoire Milestone claims

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PassivesConfig = require(Shared.Config.PassivesConfig)
local AnimeDictionary = require(Shared.Data.AnimeDictionary)
local Remotes = require(Shared.Net.Remotes)

local DataService = require(script.Parent.DataService)

local GachaGrimoireService = {}

local function rollWeightedRarity(): PassivesConfig.Rarity
	local weights = PassivesConfig.RarityWeights
	local total = weights.Common + weights.Rare + weights.Epic + weights.Mythic
	local r = math.random() * total
	if r <= weights.Mythic then
		return "Mythic"
	elseif r <= weights.Mythic + weights.Epic then
		return "Epic"
	elseif r <= weights.Mythic + weights.Epic + weights.Rare then
		return "Rare"
	end
	return "Common"
end

local function pickPoolItem(bannerId: string): PassivesConfig.GachaItem
	local source = if bannerId == "Passives" then PassivesConfig.Passives else PassivesConfig.Cosmetics
	local targetRarity = rollWeightedRarity()
	local matches: { PassivesConfig.GachaItem } = {}
	for _, item in source do
		if item.Id ~= "aura_vip_emperor" and item.Rarity == targetRarity then
			table.insert(matches, item)
		end
	end
	if #matches == 0 then
		for _, item in source do
			if item.Id ~= "aura_vip_emperor" then
				table.insert(matches, item)
			end
		end
	end
	return matches[math.random(1, #matches)]
end

local function getInventoryList(profile: DataService.PlayerProfile, slot: PassivesConfig.CosmeticSlot): { string }?
	if slot == "Aura" then
		return profile.Inventory.Auras
	elseif slot == "Trail" then
		return profile.Inventory.Trails
	elseif slot == "Skin" then
		return profile.Inventory.Skins
	elseif slot == "KillVFX" then
		return profile.Inventory.KillVFX
	elseif slot == "Passive" then
		return profile.Inventory.Passives
	end
	return nil
end

function GachaGrimoireService.ApplyCharacterAura(player: Player)
	local char = player.Character
	local profile = DataService.GetProfile(player)
	if not char or not profile then
		return
	end
	local torso = char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	for _, ch in torso:GetChildren() do
		if ch.Name == "EquippedAuraFX" then
			ch:Destroy()
		end
	end
	local oldHl = char:FindFirstChild("EquippedAuraHighlight")
	if oldHl then
		oldHl:Destroy()
	end

	local auraId = profile.Equipped.Aura
	if not auraId then
		return
	end
	local item = PassivesConfig.FindItemById(auraId)
	if not item then
		return
	end

	local pe = Instance.new("ParticleEmitter")
	pe.Name = "EquippedAuraFX"
	pe.Color = ColorSequence.new(item.PrimaryColor, item.SecondaryColor)
	pe.LightEmission = 0.85
	pe.Rate = 18
	pe.Lifetime = NumberRange.new(0.45, 0.9)
	pe.Speed = NumberRange.new(2, 6)
	pe.Size = NumberSequence.new(0.45, 0)
	pe.Parent = torso

	local hl = Instance.new("Highlight")
	hl.Name = "EquippedAuraHighlight"
	hl.FillTransparency = 0.92
	hl.OutlineColor = item.PrimaryColor
	hl.OutlineTransparency = 0.25
	hl.Parent = char
end

function GachaGrimoireService.RollSpin(player: Player, bannerId: string): (boolean, any?)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, nil
	end
	if profile.Spins < 1 then
		Remotes.Get("NotificationToast"):FireClient(player, "No Spins remaining!", "Sem Giros disponíveis!", "#FF3B30")
		return false, nil
	end
	profile.Spins -= 1

	local item = pickPoolItem(bannerId)
	local invList = getInventoryList(profile, item.Slot)
	local isDuplicate = false
	local refund = 0

	if invList then
		if table.find(invList, item.Id) then
			isDuplicate = true
			refund = PassivesConfig.DuplicateRefund[item.Rarity] or 35
			profile.Cash += refund
		else
			table.insert(invList, item.Id)
			-- Auto-equip if slot empty
			local eqMap = profile.Equipped :: { [string]: any }
			if eqMap[item.Slot] == nil then
				eqMap[item.Slot] = item.Id
			end
		end
	end

	DataService.SyncPlayer(player)
	GachaGrimoireService.ApplyCharacterAura(player)

	local payload = {
		ItemId = item.Id,
		Slot = item.Slot,
		Rarity = item.Rarity,
		NameEN = item.NameEN,
		NamePT = item.NamePT,
		PrimaryColor = item.PrimaryColor,
		IsDuplicate = isDuplicate,
		Refund = refund,
	}
	Remotes.Get("GachaResult"):FireClient(player, payload)
	return true, payload
end

function GachaGrimoireService.Equip(player: Player, slot: string, itemId: string?): boolean
	local profile = DataService.GetProfile(player)
	if not profile then
		return false
	end
	if slot ~= "Aura" and slot ~= "Trail" and slot ~= "Skin" and slot ~= "KillVFX" and slot ~= "Passive" then
		return false
	end
	local eqMap = profile.Equipped :: { [string]: any }
	if itemId == nil or itemId == "" then
		if slot == "Skin" or slot == "KillVFX" then
			return false
		end
		eqMap[slot] = nil
	else
		local invList = getInventoryList(profile, slot :: PassivesConfig.CosmeticSlot)
		if not invList or not table.find(invList, itemId) then
			return false
		end
		eqMap[slot] = itemId
	end

	DataService.SyncPlayer(player)
	if slot == "Aura" then
		GachaGrimoireService.ApplyCharacterAura(player)
	end
	return true
end

function GachaGrimoireService.ClaimMilestone(player: Player, milestoneId: string): boolean
	local profile = DataService.GetProfile(player)
	if not profile or profile.Grimoire.ClaimedMilestones[milestoneId] then
		return false
	end
	local milestone: PassivesConfig.GrimoireMilestone? = nil
	for _, m in PassivesConfig.GrimoireMilestones do
		if m.Id == milestoneId then
			milestone = m
			break
		end
	end
	if not milestone then
		return false
	end

	local eligible = false
	if milestone.CheckType == "TotalDiscovered" then
		local count = 0
		for _, w in AnimeDictionary.Words do
			if profile.Grimoire.Written[w.Id] or profile.Grimoire.Survived[w.Id] then
				count += 1
			end
		end
		eligible = count >= (milestone.TargetValue :: number)
	elseif milestone.CheckType == "FranchiseAll" then
		local allFound = true
		for _, w in AnimeDictionary.Words do
			if w.Franchise == milestone.TargetValue then
				if not profile.Grimoire.Written[w.Id] and not profile.Grimoire.Survived[w.Id] then
					allFound = false
					break
				end
			end
		end
		eligible = allFound
	elseif milestone.CheckType == "BossKills" then
		eligible = profile.BossKills >= (milestone.TargetValue :: number)
	end

	if not eligible then
		return false
	end

	profile.Grimoire.ClaimedMilestones[milestoneId] = true
	profile.Cash += milestone.RewardCash
	profile.Spins += milestone.RewardSpins
	DataService.SyncPlayer(player)
	Remotes.Get("NotificationToast"):FireClient(
		player,
		"MILESTONE CLAIMED: +" .. tostring(milestone.RewardCash) .. " YEN & +" .. tostring(milestone.RewardSpins) .. " SPINS!",
		"CONQUISTA RESGATADA: +" .. tostring(milestone.RewardCash) .. " YEN & +" .. tostring(milestone.RewardSpins) .. " GIROS!",
		"#00FF9D"
	)
	return true
end

function GachaGrimoireService.Init()
	Remotes.Get("SpinGacha").OnServerEvent:Connect(function(player, bannerId)
		if bannerId == "Cosmetics" or bannerId == "Passives" then
			GachaGrimoireService.RollSpin(player, bannerId)
		end
	end)

	Remotes.Get("EquipCosmetic").OnServerEvent:Connect(function(player, slot, itemId)
		if type(slot) == "string" and (itemId == nil or type(itemId) == "string") then
			GachaGrimoireService.Equip(player, slot, itemId)
		end
	end)

	Remotes.Get("ClaimGrimoireReward").OnServerEvent:Connect(function(player, milestoneId)
		if type(milestoneId) == "string" then
			GachaGrimoireService.ClaimMilestone(player, milestoneId)
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.25)
			GachaGrimoireService.ApplyCharacterAura(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			task.wait(0.25)
			GachaGrimoireService.ApplyCharacterAura(player)
		end)
		if player.Character then
			GachaGrimoireService.ApplyCharacterAura(player)
		end
	end
end

return GachaGrimoireService
