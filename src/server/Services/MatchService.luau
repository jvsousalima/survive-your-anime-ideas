--!strict
-- MatchService.luau
-- 40-Player Lobby / 20-Player Fair Priority Match State Machine & 30s Chaos Loop

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local FuzzyMatch = require(Shared.Utils.FuzzyMatch)
local Remotes = require(Shared.Net.Remotes)

local BossService = require(script.Parent.BossService)
local CombatService = require(script.Parent.CombatService)
local DataService = require(script.Parent.DataService)
local EventOrchestrator = require(script.Parent.EventOrchestrator)
local MapService = require(script.Parent.MapService)
local MetaCommandService = require(script.Parent.MetaCommandService)
local WordEngineService = require(script.Parent.WordEngineService)

local MatchService = {}

export type MatchState =
	"WAITING_FOR_PLAYERS"
	| "MAP_VOTING"
	| "MATCH_INTRO"
	| "ACTIVE_ROUND_LOOP"
	| "VICTORY_AND_CLEANUP"

local currentState: MatchState = "WAITING_FOR_PLAYERS"
local stateTimer = 0
local queuePriority: { [Player]: number } = {}
local mapVotes: { [Player]: string } = {}
local forceWriterQueue: { Player } = {}
local activeRoster: { Player } = {}
local livingPlayers: { [Player]: boolean } = {}
local activeWriter: Player? = nil
local previousWriter: Player? = nil
local submissionReceived = false
local submittedWord1 = ""
local submittedWord2: string? = nil
local isBossMatch = false
local autoLoopPaused = false
local matchEndRequested = false
local bossVictoryPending = false

local function broadcastMatchState(extra: { [string]: any }?)
	local aliveCount = 0
	for p, isAlive in livingPlayers do
		if isAlive and p.Parent == Players then
			aliveCount += 1
		end
	end
	local payload: { [string]: any } = {
		State = currentState,
		Timer = math.max(0, math.ceil(stateTimer)),
		AliveCount = aliveCount,
		TotalFighters = #activeRoster,
		StackCount = EventOrchestrator.GetActiveCount(),
		WriterUserId = if activeWriter then activeWriter.UserId else nil,
		WriterName = if activeWriter then activeWriter.Name else nil,
		IsBossMatch = isBossMatch,
		MapId = MapService.GetCurrentMapId(),
	}
	if extra then
		for k, v in extra do
			payload[k] = v
		end
	end
	Remotes.Get("MatchStateChanged"):FireAllClients(payload)
end

function MatchService.GetState(): MatchState
	return currentState
end

function MatchService.GetLivingPlayersList(): { Player }
	local out: { Player } = {}
	for p, alive in livingPlayers do
		if alive and p.Parent == Players then
			local char = p.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum and hum.Health > 0 then
				table.insert(out, p)
			else
				livingPlayers[p] = nil
			end
		end
	end
	return out
end

function MatchService.GetVoteTallies(): { [string]: number }
	local counts: { [string]: number } = {}
	for _, m in GameConfig.MAPS do
		counts[m.Id] = 0
	end
	for player, mapId in mapVotes do
		if player.Parent == Players and counts[mapId] ~= nil then
			local weight = if DataService.HasPass(player, "DOUBLE_VOTE") then 2 else 1
			counts[mapId] += weight
		end
	end
	return counts
end

function MatchService.CastVote(player: Player, mapId: string): boolean
	local valid = false
	for _, m in GameConfig.MAPS do
		if m.Id == mapId then
			valid = true
			break
		end
	end
	if not valid then
		return false
	end
	mapVotes[player] = mapId
	Remotes.Get("VoteCountsUpdated"):FireAllClients(MatchService.GetVoteTallies())
	return true
end

function MatchService.QueueForceWriter(player: Player)
	if not table.find(forceWriterQueue, player) then
		table.insert(forceWriterQueue, player)
	end
end

function MatchService.IsMatchActive(): boolean
	return currentState == "ACTIVE_ROUND_LOOP"
end

function MatchService.PauseAutoLoop(paused: boolean)
	autoLoopPaused = paused
end

local function pickWinningMap(): string
	local counts = MatchService.GetVoteTallies()
	local bestIds: { string } = {}
	local bestScore = -1
	for mapId, score in counts do
		if score > bestScore then
			bestScore = score
			bestIds = { mapId }
		elseif score == bestScore then
			table.insert(bestIds, mapId)
		end
	end
	if #bestIds == 0 then
		return GameConfig.MAPS[1].Id
	end
	return bestIds[math.random(1, #bestIds)]
end

local function draftParticipants(): { Player }
	local eligible: { { Player: Player, Priority: number, Tie: number } } = {}
	for _, p in Players:GetPlayers() do
		local prof = DataService.GetProfile(p)
		if prof and not prof.Settings.AFK and p.Character then
			table.insert(eligible, {
				Player = p,
				Priority = queuePriority[p] or 0,
				Tie = math.random(),
			})
		end
	end
	table.sort(eligible, function(a, b)
		if a.Priority ~= b.Priority then
			return a.Priority > b.Priority
		end
		return a.Tie < b.Tie
	end)

	local drafted: { Player } = {}
	for i, item in ipairs(eligible) do
		local p = item.Player
		if i <= GameConfig.MAX_MATCH_PLAYERS then
			table.insert(drafted, p)
			queuePriority[p] = 0
		else
			queuePriority[p] = (queuePriority[p] or 0) + 1
		end
		p:SetAttribute("QueuePriority", queuePriority[p])
	end
	return drafted
end

local function selectNextWriter(fighters: { Player }): Player?
	if #fighters == 0 then
		return nil
	end
	while #forceWriterQueue > 0 do
		local forced = table.remove(forceWriterQueue, 1)
		if forced and livingPlayers[forced] and forced.Parent == Players then
			return forced
		end
	end
	local weights: { number } = {}
	local totalWeight = 0
	for i, p in ipairs(fighters) do
		local w = 1.0
		if #fighters > 1 and p == previousWriter then
			w *= 0.35
		end
		local prof = DataService.GetProfile(p)
		if prof and prof.Equipped.Passive == "protagonist_luck" then
			w *= 1.15
		end
		weights[i] = w
		totalWeight += w
	end
	local roll = math.random() * totalWeight
	local acc = 0
	for i, w in ipairs(weights) do
		acc += w
		if roll <= acc then
			return fighters[i]
		end
	end
	return fighters[1]
end

local function clearTools(player: Player)
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		for _, item in bp:GetChildren() do
			if item:IsA("Tool") then item:Destroy() end
		end
	end
	if player.Character then
		for _, item in player.Character:GetChildren() do
			if item:IsA("Tool") then item:Destroy() end
		end
	end
end

local function checkFightersStatus(): { Player }
	local alive: { Player } = {}
	for _, p in activeRoster do
		if livingPlayers[p] and p.Parent == Players then
			local char = p.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if not hum or hum.Health <= 0 or not hrp then
				livingPlayers[p] = false
				p:SetAttribute("InMatch", false)
			elseif hrp.Position.Y < GameConfig.VOID_KILL_Y and not CombatService.IsWriterProtected(p) then
				CombatService.DamagePlayer(p, 9999, nil, nil, "void", true)
				livingPlayers[p] = false
				p:SetAttribute("InMatch", false)
			else
				table.insert(alive, p)
			end
		end
	end
	return alive
end

local function shouldEndMatch(aliveCount: number): boolean
	if matchEndRequested or bossVictoryPending then
		return true
	end
	if #activeRoster <= 1 and GameConfig.ALLOW_SOLO_TEST then
		return aliveCount == 0
	end
	return aliveCount <= 1
end

local function executeSingleInput(writer: Player, rawText: string)
	local prof = DataService.GetProfile(writer)
	local locale = if prof then prof.Settings.Language else "EN"
	local norm = FuzzyMatch.Normalize(rawText)
	if norm == "eclipse king" or norm == "rei do eclipse" then
		BossService.TrySecretBossWord(writer.Name)
		return
	end
	local resolved, metaCmdId = WordEngineService.ResolveWord(rawText, writer.UserId, locale)
	if metaCmdId then
		MetaCommandService.Execute(writer, metaCmdId, false)
	elseif resolved then
		EventOrchestrator.TriggerResolvedEvent(writer, resolved)
	end
end

function MatchService.HandleWordSubmission(player: Player, word1: string, word2: string?): boolean
	if currentState ~= "ACTIVE_ROUND_LOOP" or activeWriter ~= player or submissionReceived then
		return false
	end
	if type(word1) ~= "string" then
		return false
	end
	local clean1 = string.gsub(word1, "^%s*(.-)%s*$", "%1")
	if clean1 == "" then
		return false
	end
	submissionReceived = true
	submittedWord1 = clean1
	if DataService.HasPass(player, "TWO_WORDS") and type(word2) == "string" then
		local clean2 = string.gsub(word2, "^%s*(.-)%s*$", "%1")
		submittedWord2 = if clean2 ~= "" then clean2 else nil
	else
		submittedWord2 = nil
	end
	return true
end

function MatchService.BeginMatch(forcedMapId: string?, forcedBossId: any?): boolean
	activeRoster = draftParticipants()
	if #activeRoster == 0 then
		return false
	end
	local mapId = forcedMapId or pickWinningMap()
	MapService.LoadMap(mapId)
	EventOrchestrator.ResetMatchHistory()
	MetaCommandService.ResetMatchCooldowns()
	table.clear(livingPlayers)
	table.clear(mapVotes)
	bossVictoryPending = false
	matchEndRequested = false
	previousWriter = nil

	for _, p in activeRoster do
		livingPlayers[p] = true
		p:SetAttribute("InMatch", true)
		CombatService.SetGhostState(p, false)
		CombatService.ApplyMatchPassives(p)
		clearTools(p)
	end
	MapService.TeleportPlayersToMap(activeRoster)

	local spawnBoss, bossPick = false, nil
	if forcedBossId then
		spawnBoss = true
		bossPick = forcedBossId
	else
		spawnBoss, bossPick = BossService.ShouldSpawnBossForMatch()
	end
	isBossMatch = spawnBoss
	if spawnBoss then
		BossService.SpawnBoss(bossPick, #activeRoster)
	else
		BossService.RecordStandardMatch()
	end

	currentState = "MATCH_INTRO"
	stateTimer = GameConfig.INTRO_DURATION
	broadcastMatchState()
	return true
end

function MatchService.RunSingleWordTurn(typingSec: number, revealSec: number, survivalSec: number)
	currentState = "ACTIVE_ROUND_LOOP"
	local alive = checkFightersStatus()
	if shouldEndMatch(#alive) then
		return
	end
	MetaCommandService.ResetRoundCooldowns()

	local writer = selectNextWriter(alive)
	activeWriter = writer
	previousWriter = writer
	submissionReceived = false
	submittedWord1 = ""
	submittedWord2 = nil

	local twoWords = if writer then DataService.HasPass(writer, "TWO_WORDS") else false
	local typDur = typingSec + (if twoWords then GameConfig.TWO_WORDS_EXTRA_TIME else 0)
	if writer then
		CombatService.SetWriterProtected(writer, true)
		Remotes.Get("WriterSelected"):FireAllClients(writer.UserId, typDur, twoWords)
	end

	-- Phase A: Typing Window
	stateTimer = typDur
	while stateTimer > 0 and not submissionReceived do
		broadcastMatchState({ Phase = "Typing" })
		local step = math.min(0.25, stateTimer)
		task.wait(step)
		stateTimer -= step
		alive = checkFightersStatus()
		if shouldEndMatch(#alive) then
			if writer then CombatService.SetWriterProtected(writer, false) end
			return
		end
	end

	-- Phase B: Reveal & Immediate Shield Drop
	if writer then
		CombatService.SetWriterProtected(writer, false)
		local w1 = submittedWord1
		if w1 == "" then
			w1 = WordEngineService.GetRandomDictionaryEntry().TitleEN
		end
		executeSingleInput(writer, w1)
		if twoWords and submittedWord2 then
			local w2 = submittedWord2
			task.delay(GameConfig.SECOND_WORD_DELAY, function()
				if currentState == "ACTIVE_ROUND_LOOP" and writer.Parent == Players then
					executeSingleInput(writer, w2)
				end
			end)
		end
	end
	activeWriter = nil
	stateTimer = revealSec
	broadcastMatchState({ Phase = "Reveal" })
	task.wait(revealSec)

	-- Phase C: Survival Escalation
	stateTimer = survivalSec
	while stateTimer > 0 do
		broadcastMatchState({ Phase = "Survival" })
		local step = math.min(0.25, stateTimer)
		task.wait(step)
		stateTimer -= step
		alive = checkFightersStatus()
		if shouldEndMatch(#alive) then
			return
		end
	end

	-- Reward living survivors for surviving this word
	for _, p in checkFightersStatus() do
		DataService.AddCash(p, GameConfig.CASH_PER_WORD, true)
	end
end

function MatchService.FinishAndCleanup()
	currentState = "VICTORY_AND_CLEANUP"
	local survivors = checkFightersStatus()
	local history = EventOrchestrator.GetMatchWordHistory()

	for _, p in survivors do
		for _, wid in history do
			DataService.RecordWordSurvived(p, wid)
		end
		DataService.SyncPlayer(p)
	end

	if bossVictoryPending and #survivors > 0 then
		for _, p in survivors do
			local prof = DataService.GetProfile(p)
			if prof then
				prof.Wins += 1
				prof.BossKills += 1
			end
			local cashAwarded = DataService.AddCash(p, GameConfig.CASH_BOSS_WIN, true)
			DataService.AddSpins(p, 1)
			local _ = cashAwarded
		end
		Remotes.Get("NotificationToast"):FireAllClients(
			"BOSS DEFEATED! SURVIVORS CLAIM +350 YEN & +1 SPIN!",
			"BOSS DERROTADO! SOBREVIVENTES GANHAM +350 YEN E +1 GIRO!",
			"#FFD000"
		)
	elseif #survivors >= 1 then
		local winner = survivors[1]
		local prof = DataService.GetProfile(winner)
		if prof then
			prof.Wins += 1
			if prof.Wins % GameConfig.WINS_PER_FREE_SPIN == 0 then
				DataService.AddSpins(winner, 1)
			end
		end
		local awarded = DataService.AddCash(winner, GameConfig.CASH_MATCH_WIN, true)
		Remotes.Get("NotificationToast"):FireAllClients(
			"VICTORY! " .. winner.Name .. " IS THE LAST SURVIVOR! (+" .. tostring(awarded) .. " YEN)",
			"VITÓRIA! " .. winner.Name .. " É O ÚLTIMO SOBREVIVENTE! (+" .. tostring(awarded) .. " YEN)",
			"#00FF9D"
		)
	else
		Remotes.Get("NotificationToast"):FireAllClients(
			"MUTUAL ANNIHILATION! NOBODY SURVIVED!",
			"ANIQUILAÇÃO MÚTUA! NINGUÉM SOBREVIVEU!",
			"#FF3B30"
		)
	end

	stateTimer = GameConfig.VICTORY_DURATION
	broadcastMatchState()

	-- Cleanup entities cleanly
	BossService.DespawnBoss()
	EventOrchestrator.ClearAllEvents()
	MapService.ClearMap()
	activeWriter = nil

	for _, p in Players:GetPlayers() do
		p:SetAttribute("InMatch", false)
		CombatService.SetWriterProtected(p, false)
		CombatService.SetGhostState(p, false)
		clearTools(p)
		if table.find(activeRoster, p) then
			MapService.TeleportPlayerToLobby(p)
		end
	end
	table.clear(activeRoster)
	table.clear(livingPlayers)
	isBossMatch = false
end

local function runMatchLoop()
	while true do
		if autoLoopPaused then
			task.wait(0.25)
			continue
		end

		local readyCount = 0
		for _, p in Players:GetPlayers() do
			local prof = DataService.GetProfile(p)
			if prof and not prof.Settings.AFK and p.Character then
				readyCount += 1
			end
		end
		local minPlayers = if RunService:IsStudio() and GameConfig.ALLOW_SOLO_TEST then 1 else 2

		if readyCount < minPlayers then
			currentState = "WAITING_FOR_PLAYERS"
			stateTimer = 0
			broadcastMatchState()
			task.wait(GameConfig.WAITING_POLL_INTERVAL)
			continue
		end

		-- Map Voting (15s)
		currentState = "MAP_VOTING"
		stateTimer = GameConfig.VOTE_DURATION
		table.clear(mapVotes)
		Remotes.Get("VoteCountsUpdated"):FireAllClients(MatchService.GetVoteTallies())
		while stateTimer > 0 and not autoLoopPaused do
			broadcastMatchState()
			task.wait(1)
			stateTimer -= 1
		end
		if autoLoopPaused then continue end

		-- Match Intro (5s)
		if not MatchService.BeginMatch() then
			task.wait(1)
			continue
		end
		while stateTimer > 0 and not autoLoopPaused do
			broadcastMatchState()
			task.wait(1)
			stateTimer -= 1
		end
		if autoLoopPaused then continue end

		-- Active Round Loop (30s turns)
		currentState = "ACTIVE_ROUND_LOOP"
		while not autoLoopPaused do
			local alive = checkFightersStatus()
			if shouldEndMatch(#alive) then
				break
			end
			MatchService.RunSingleWordTurn(GameConfig.TYPING_DURATION, GameConfig.REVEAL_DURATION, GameConfig.SURVIVAL_DURATION)
		end
		if autoLoopPaused then continue end

		MatchService.FinishAndCleanup()
		task.wait(GameConfig.VICTORY_DURATION)
	end
end

function MatchService.Init()
	MetaCommandService.SetMatchCallbacks(MatchService.GetLivingPlayersList, MatchService.IsMatchActive)

	BossService.SetOnBossDefeated(function(_bossId)
		bossVictoryPending = true
	end)

	Remotes.Get("CastVote").OnServerEvent:Connect(function(player, mapId)
		if type(mapId) == "string" then
			MatchService.CastVote(player, mapId)
		end
	end)

	Remotes.Get("SubmitWord").OnServerEvent:Connect(function(player, w1, w2)
		MatchService.HandleWordSubmission(player, w1, w2)
	end)

	Players.PlayerRemoving:Connect(function(player)
		queuePriority[player] = nil
		mapVotes[player] = nil
		livingPlayers[player] = nil
	end)

	task.spawn(runMatchLoop)
end

return MatchService
