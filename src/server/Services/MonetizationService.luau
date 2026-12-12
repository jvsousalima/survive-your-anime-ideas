--!strict
-- MonetizationService.luau
-- Gamepasses, compliant idempotent ProcessReceipt, & Studio Mock Purchase testing

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local Remotes = require(Shared.Net.Remotes)

local BossService = require(script.Parent.BossService)
local DataService = require(script.Parent.DataService)
local GachaGrimoireService = require(script.Parent.GachaGrimoireService)
local MatchService = require(script.Parent.MatchService)
local MetaCommandService = require(script.Parent.MetaCommandService)

local MonetizationService = {}

local function fulfillProductByKey(player: Player, key: string): boolean
	if key == "SUMMON_BOSS" then
		BossService.QueueForceSummon(player.Name, nil)
		return true
	elseif key == "TRIGGER_CHAOS" then
		MetaCommandService.Execute(player, "chaos", true)
		return true
	elseif key == "FORCE_WRITER" then
		MatchService.QueueForceWriter(player)
		Remotes.Get("NotificationToast"):FireClient(
			player,
			"You are guaranteed to be the NEXT WRITER!",
			"Você será o PRÓXIMO ESCRITOR garantido!",
			"#00FF9D"
		)
		return true
	elseif key == "SPIN_PACK_5" then
		DataService.AddSpins(player, 5)
		return true
	elseif key == "CASH_PACK_1K" then
		DataService.AddCash(player, 1500, false)
		return true
	end
	return false
end

local function checkRealGamepasses(player: Player)
	for key, pass in MonetizationConfig.Gamepasses do
		if pass.Id > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if ok and owns then
				DataService.GrantPass(player, key)
			end
		end
	end
end

local function processReceipt(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not DataService.IsLoaded(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = DataService.GetProfile(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local purchaseId = tostring(receiptInfo.PurchaseId)
	if profile.ProcessedReceipts[purchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local entry = MonetizationConfig.GetDevProductById(receiptInfo.ProductId)
	if not entry then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local granted = fulfillProductByKey(player, entry.Key)
	if not granted then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	profile.ProcessedReceipts[purchaseId] = true
	local saved = DataService.SavePlayer(player, false)
	if not saved then
		profile.ProcessedReceipts[purchaseId] = nil
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	DataService.SyncPlayer(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.GrantMockPurchase(player: Player, key: string): boolean
	if not (RunService:IsStudio() and MonetizationConfig.ALLOW_STUDIO_MOCK_PURCHASES) then
		return false
	end
	local entry = MonetizationConfig.GetByKey(key)
	if not entry or not DataService.IsLoaded(player) then
		return false
	end
	if entry.Kind == "Gamepass" then
		DataService.GrantPass(player, entry.Key)
		if entry.Key == "VIP" then
			GachaGrimoireService.ApplyCharacterAura(player)
		end
		Remotes.Get("NotificationToast"):FireClient(
			player,
			"[STUDIO MOCK] Unlocked " .. entry.NameEN,
			"[TESTE STUDIO] Desbloqueou " .. entry.NamePT,
			entry.AccentHex
		)
		return true
	else
		local ok = fulfillProductByKey(player, entry.Key)
		if ok then
			Remotes.Get("NotificationToast"):FireClient(
				player,
				"[STUDIO MOCK] Activated " .. entry.NameEN,
				"[TESTE STUDIO] Ativou " .. entry.NamePT,
				entry.AccentHex
			)
		end
		return ok
	end
end

function MonetizationService.Init()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, wasPurchased)
		if not wasPurchased then
			return
		end
		for key, pass in MonetizationConfig.Gamepasses do
			if pass.Id == gamePassId and pass.Id > 0 then
				DataService.GrantPass(player, key)
				if key == "VIP" then
					GachaGrimoireService.ApplyCharacterAura(player)
				end
				break
			end
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		task.spawn(function()
			local t0 = os.clock()
			while not DataService.IsLoaded(player) and (os.clock() - t0) < 10 do
				task.wait(0.25)
			end
			if player.Parent == Players then
				checkRealGamepasses(player)
			end
		end)
	end)

	Remotes.Get("RequestMockPurchase").OnServerEvent:Connect(function(player, key)
		if type(key) == "string" then
			MonetizationService.GrantMockPurchase(player, key)
		end
	end)
end

return MonetizationService
