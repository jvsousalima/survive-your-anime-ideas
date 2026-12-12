--!strict
-- MetaCommandService.luau
-- Implements all 7 Anime Meta Words (/isekai, /awaken, /ger, /chaos, /timestop, /double, /senzu)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MetaWordsConfig = require(Shared.Config.MetaWordsConfig)
local Remotes = require(Shared.Net.Remotes)

local CombatService = require(script.Parent.CombatService)
local DataService = require(script.Parent.DataService)
local EventOrchestrator = require(script.Parent.EventOrchestrator)
local MapService = require(script.Parent.MapService)
local WordEngineService = require(script.Parent.WordEngineService)

local MetaCommandService = {}

local matchCooldowns: { [Player]: { [string]: boolean } } = {}
local roundCooldowns: { [Player]: { [string]: boolean } } = {}
local getMatchPlayersFn: (() -> { Player })? = nil
local isMatchActiveFn: (() -> boolean)? = nil

function MetaCommandService.SetMatchCallbacks(getPlayers: () -> { Player }, isActive: () -> boolean)
	getMatchPlayersFn = getPlayers
	isMatchActiveFn = isActive
end

function MetaCommandService.ResetMatchCooldowns()
	table.clear(matchCooldowns)
	table.clear(roundCooldowns)
end

function MetaCommandService.ResetRoundCooldowns()
	table.clear(roundCooldowns)
end

function MetaCommandService.Execute(player: Player?, commandId: string, bypassCost: boolean?): (boolean, string)
	local cmd = MetaWordsConfig.GetById(commandId)
	if not cmd then
		return false, "INVALID_COMMAND"
	end

	if player and not bypassCost then
		local mc = matchCooldowns[player]
		local rc = roundCooldowns[player]
		if cmd.Scope == "Match" and mc and mc[commandId] then
			Remotes.Get("NotificationToast"):FireClient(player, "Ability on match cooldown!", "Habilidade em recarga nesta partida!", "#FF3B30")
			return false, "COOLDOWN"
		end
		if cmd.Scope == "Round" and rc and rc[commandId] then
			Remotes.Get("NotificationToast"):FireClient(player, "Ability on round cooldown!", "Habilidade em recarga nesta rodada!", "#FF3B30")
			return false, "COOLDOWN"
		end

		local profile = DataService.GetProfile(player)
		if not profile then
			return false, "NO_PROFILE"
		end
		local charges = profile.Inventory.MetaCharges[commandId] or 0
		if charges > 0 then
			profile.Inventory.MetaCharges[commandId] = charges - 1
			DataService.SyncPlayer(player)
		else
			if not DataService.SpendCash(player, cmd.YenCost) then
				Remotes.Get("NotificationToast"):FireClient(player, "Not enough Yen!", "Yen insuficiente!", "#FF3B30")
				return false, "NO_YEN"
			end
		end

		if cmd.Scope == "Match" then
			matchCooldowns[player] = matchCooldowns[player] or {}
			matchCooldowns[player][commandId] = true
		else
			roundCooldowns[player] = roundCooldowns[player] or {}
			roundCooldowns[player][commandId] = true
		end
	end

	local casterName = if player then player.Name else "ANIME CHAOS"
	Remotes.Get("NotificationToast"):FireAllClients(
		casterName .. " CAST " .. cmd.Command .. "!",
		casterName .. " ATIVOU " .. cmd.Command .. "!",
		cmd.AccentHex
	)

	if commandId == "isekai" then
		local activePlayers = if getMatchPlayersFn then getMatchPlayersFn() else Players:GetPlayers()
		local nextMap = MapService.HotswapMap(activePlayers)
		return nextMap ~= nil, tostring(nextMap)

	elseif commandId == "awaken" then
		EventOrchestrator.SetNextAwaken(2)
		return true, "AWAKENED_2X"

	elseif commandId == "ger" then
		local ok = EventOrchestrator.CancelLatestEvent()
		return ok, if ok then "CANCELLED_LATEST" else "NONE_ACTIVE"

	elseif commandId == "chaos" then
		task.spawn(function()
			for _ = 1, 5 do
				local entry = WordEngineService.GetRandomByRarity({ Epic = true, Mythic = true })
				local resolved = WordEngineService.ResolveEntryDirect(entry)
				EventOrchestrator.TriggerResolvedEvent(player, resolved)
				task.wait(1.0)
			end
		end)
		return true, "CHAOS_5X"

	elseif commandId == "timestop" then
		for _, p in Players:GetPlayers() do
			if p ~= player and p:GetAttribute("InMatch") == true then
				CombatService.SetTimeFrozen(p, true)
			end
		end
		task.delay(5.0, function()
			for _, p in Players:GetPlayers() do
				CombatService.SetTimeFrozen(p, false)
			end
		end)
		return true, "TIMESTOP_5S"

	elseif commandId == "double" then
		local last = EventOrchestrator.GetLastResolved()
		if last then
			EventOrchestrator.TriggerResolvedEvent(player, last)
			return true, "DUPLICATED"
		end
		local entry = WordEngineService.GetRandomDictionaryEntry()
		EventOrchestrator.TriggerResolvedEvent(player, WordEngineService.ResolveEntryDirect(entry))
		return true, "SPAWNED_RANDOM"

	elseif commandId == "senzu" then
		if player then
			CombatService.HealPlayer(player, 100)
		end
		return true, "HEALED"
	end

	return false, "UNHANDLED"
end

function MetaCommandService.Init()
	Remotes.Get("TriggerMetaCommand").OnServerEvent:Connect(function(player, commandId)
		if type(commandId) ~= "string" then
			return
		end
		if isMatchActiveFn and not isMatchActiveFn() and commandId ~= "senzu" then
			Remotes.Get("NotificationToast"):FireClient(
				player,
				"Wait until a match is active to cast " .. commandId .. "!",
				"Aguarde uma partida ativa para usar " .. commandId .. "!",
				"#FF9500"
			)
			return
		end
		MetaCommandService.Execute(player, commandId, false)
	end)

	Players.PlayerRemoving:Connect(function(player)
		matchCooldowns[player] = nil
		roundCooldowns[player] = nil
	end)
end

return MetaCommandService
