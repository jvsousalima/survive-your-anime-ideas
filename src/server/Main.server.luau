--!strict
-- Main.server.luau
-- Server bootstrapper for Survive Your ANIME Ideas

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

if not StarterPlayer:FindFirstChild("StarterCharacter") then
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
	end)
	if ok and rig then
		rig.Name = "StarterCharacter"
		local hrp = rig:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			rig.PrimaryPart = hrp
		end
		rig.Parent = StarterPlayer
	end
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local _Remotes = require(Shared.Net.Remotes)
local AssetOverride = require(Shared.Utils.AssetOverride)
AssetOverride.MaterializeAllToFolder()

local Services = script.Parent:WaitForChild("Services")
local DataService = require(Services.DataService)
local CombatService = require(Services.CombatService)
local MapService = require(Services.MapService)
local DestructionService = require(Services.DestructionService)
local WordEngineService = require(Services.WordEngineService)
local EventOrchestrator = require(Services.EventOrchestrator)
local BossService = require(Services.BossService)
local MetaCommandService = require(Services.MetaCommandService)
local MatchService = require(Services.MatchService)
local GachaGrimoireService = require(Services.GachaGrimoireService)
local LobbyService = require(Services.LobbyService)
local MonetizationService = require(Services.MonetizationService)

DataService.Init()
CombatService.Init()
MapService.Init()
DestructionService.Init()
WordEngineService.Init()
EventOrchestrator.Init()
BossService.Init()
MetaCommandService.Init()
MatchService.Init()
GachaGrimoireService.Init()
LobbyService.Init()
MonetizationService.Init()

if RunService:IsStudio() then
	local old = ServerStorage:FindFirstChild("__SYAI_TestInvoke")
	if old then
		old:Destroy()
	end
	local testFn = Instance.new("BindableFunction")
	testFn.Name = "__SYAI_TestInvoke"
	testFn.OnInvoke = function(action: string, ...: any): any
		local args = { ... }
		if action == "Gate3Check" then
			local p = Players:GetPlayers()[1]
			local uid = if p then p.UserId else 0
			MapService.LoadMap("ShibuyaNeonDistrict")
			local inputs = {
				"hollow purple",
				"malevolent shrine",
				"mahoraga",
				"enma",
				"ultra instinct",
				"truck-kun",
				"kamehamea",
				"vazio infinito",
				"super mega quantum potato dragon",
			}
			local summary: { string } = {}
			for _, raw in inputs do
				local resolved = WordEngineService.ResolveWord(raw, uid, "EN")
				assert(resolved ~= nil, "Failed to resolve: " .. raw)
				EventOrchestrator.TriggerResolvedEvent(p, resolved)
				table.insert(summary, string.format("%s->%s(%s/%s)", raw, resolved.WordId, resolved.Category, resolved.SourceLayer))
				task.wait(0.08)
			end
			local stacked = EventOrchestrator.GetActiveCount()
			task.wait(0.8)
			EventOrchestrator.ClearAllEvents()
			local afterClear = EventOrchestrator.GetActiveCount()
			MapService.ClearMap()
			return string.format("Count=%d/%d | AfterClear=%d | %s", #inputs, stacked, afterClear, table.concat(summary, "; "))

		elseif action == "Gate4Check" then
			local p = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
			if not p.Character then p.CharacterAdded:Wait() end
			local t0 = os.clock()
			while not DataService.IsLoaded(p) and (os.clock() - t0) < 5 do task.wait(0.1) end
			local prof = DataService.GetProfile(p)
			assert(prof ~= nil, "Profile missing")

			MatchService.PauseAutoLoop(true)
			EventOrchestrator.ClearAllEvents()
			BossService.DespawnBoss()

			local startWins = prof.Wins
			local startBossKills = prof.BossKills

			-- 1. Vote & Begin Match w/ CursedKing Boss
			MatchService.CastVote(p, "TournamentOfRealms")
			local began = MatchService.BeginMatch("TournamentOfRealms", "CursedKing")
			assert(began, "BeginMatch failed")
			assert(BossService.IsBossActive(), "CursedKing failed to spawn")

			-- 2. Run abbreviated turn: submit /awaken + word, then /ger
			DataService.AddCash(p, 2000, false)
			local okAwaken = MetaCommandService.Execute(p, "awaken", false)
			assert(okAwaken, "/awaken failed")

			-- Trigger turn asynchronously while submitting word cleanly
			task.spawn(function()
				task.wait(0.35)
				MatchService.HandleWordSubmission(p, "hollow purple", nil)
			end)
			MatchService.RunSingleWordTurn(2.0, 0.4, 0.6)
			local activeAfterWord = EventOrchestrator.GetActiveCount()
			local okGer = MetaCommandService.Execute(p, "ger", false)
			local activeAfterGer = EventOrchestrator.GetActiveCount()

			-- 3. Defeat Boss & Finish
			BossService.DamageBoss(99999, p)
			MatchService.FinishAndCleanup()
			MatchService.PauseAutoLoop(false)

			local mapKids = #(workspace:WaitForChild("ActiveMap"):GetChildren())
			local evtKids = #(workspace:WaitForChild("ActiveEvents"):GetChildren())

			return string.format(
				"Began=%s | Awaken=%s | Ger=%s | Active:%d->%d | Wins:%d->%d | BossKills:%d->%d | CleanMap=%d CleanEvt=%d",
				tostring(began), tostring(okAwaken), tostring(okGer),
				activeAfterWord, activeAfterGer,
				startWins, prof.Wins, startBossKills, prof.BossKills,
				mapKids, evtKids
			)

		elseif action == "Gate5Check" then
			local p = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
			if not p.Character then p.CharacterAdded:Wait() end
			local t0 = os.clock()
			while not DataService.IsLoaded(p) and (os.clock() - t0) < 5 do task.wait(0.1) end
			local prof = DataService.GetProfile(p)
			assert(prof ~= nil, "Profile missing")

			MatchService.PauseAutoLoop(true)
			if MatchService.IsMatchActive() then
				MatchService.FinishAndCleanup()
			end
			task.wait(0.2)

			-- 1. Gacha spin & equip
			DataService.AddSpins(p, 2)
			local spinsBefore = prof.Spins
			local spinOk, rolledItem = GachaGrimoireService.RollSpin(p, "Cosmetics")
			assert(spinOk and rolledItem ~= nil, "RollSpin Cosmetics failed")
			local equipOk = GachaGrimoireService.Equip(p, rolledItem.Slot, rolledItem.ItemId)
			assert(equipOk, "Equip rolled item failed")

			-- 2. Mock purchases (TWO_WORDS pass + CASH_PACK_1K)
			local mockPassOk = MonetizationService.GrantMockPurchase(p, "TWO_WORDS")
			assert(mockPassOk and DataService.HasPass(p, "TWO_WORDS"), "Mock TWO_WORDS failed")
			local cashBeforePack = prof.Cash
			local mockCashOk = MonetizationService.GrantMockPurchase(p, "CASH_PACK_1K")
			assert(mockCashOk and prof.Cash > cashBeforePack, "Mock CASH_PACK_1K failed")

			-- 3. Obby completion bypass for test
			local cashBeforeObby = prof.Cash
			local obbyOk = LobbyService.TryCompleteObby(p, true)
			assert(obbyOk and prof.Cash > cashBeforeObby, "TryCompleteObby failed")

			-- 4. Ghost Mode collision group & Jumpscare troll
			local ghostOnOk = LobbyService.SetGhostMode(p, true)
			assert(ghostOnOk, "SetGhostMode(true) failed")
			task.wait(0.15)
			local allGhostCol = true
			if p.Character then
				for _, d in p.Character:GetDescendants() do
					if d:IsA("BasePart") and d.CollisionGroup ~= "Ghosts" then
						allGhostCol = false
						break
					end
				end
			end
			assert(allGhostCol, "Character CollisionGroup ~= Ghosts")
			local trollOk = LobbyService.TriggerGhostTroll(p, "Jumpscare", p.UserId)
			assert(trollOk, "TriggerGhostTroll Jumpscare failed")
			local ghostOffOk = LobbyService.SetGhostMode(p, false)
			assert(ghostOffOk, "SetGhostMode(false) failed")

			MatchService.PauseAutoLoop(false)
			return string.format(
				"Spin=%s(%d->%d) | Equip=%s | MockTwoWords=%s | MockCash=%s | Obby=%s(%d->%d) | GhostCol=%s | Jumpscare=%s | CashEnd=%d",
				tostring(rolledItem.ItemId), spinsBefore, prof.Spins,
				tostring(equipOk), tostring(mockPassOk), tostring(mockCashOk),
				tostring(obbyOk), cashBeforeObby, prof.Cash,
				tostring(allGhostCol), tostring(trollOk), prof.Cash
			)

		elseif action == "Gate8Preview" or action == "Gate8StressCheck" then
			local p = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
			if not p.Character then p.CharacterAdded:Wait() end
			local t0 = os.clock()
			while not DataService.IsLoaded(p) and (os.clock() - t0) < 5 do task.wait(0.1) end
			local prof = DataService.GetProfile(p)
			assert(prof ~= nil, "Profile missing")

			MatchService.PauseAutoLoop(true)
			EventOrchestrator.ClearAllEvents()
			BossService.DespawnBoss()

			DataService.AddCash(p, 5000, false)
			local began = MatchService.BeginMatch("ShibuyaNeonDistrict", "AzureSkyDragon")
			assert(began, "Gate8 BeginMatch failed")
			assert(BossService.IsBossActive(), "AzureSkyDragon failed to spawn")

			local stressWords = {
				"santuario",
				"mahoraga",
				"hollow purple",
				"madara",
				"truck-kun",
				"enma",
				"ultra instinct",
				"cosmic ninja toaster",
			}
			for _, w in stressWords do
				local res = WordEngineService.ResolveWord(w, p.UserId, "EN")
				assert(res ~= nil, "Gate8 ResolveWord failed: " .. w)
				EventOrchestrator.TriggerResolvedEvent(p, res)
				task.wait(0.06)
			end

			local stackedPeak = EventOrchestrator.GetActiveCount()
			local okGer = MetaCommandService.Execute(p, "ger", false)
			local afterGer = EventOrchestrator.GetActiveCount()
			local okIsekai, swappedMap = MetaCommandService.Execute(p, "isekai", false)
			assert(okGer, "Gate8 /ger failed")
			assert(okIsekai, "Gate8 /isekai failed")

			if action == "Gate8Preview" then
				return string.format(
					"PREVIEW_LIVE | Boss=%s | StackedPeak=%d | AfterGer=%d | IsekaiMap=%s",
					tostring(BossService.IsBossActive()), stackedPeak, afterGer, tostring(swappedMap)
				)
			end

			task.wait(0.6)
			BossService.DamageBoss(999999, p)
			MatchService.FinishAndCleanup()
			task.wait(0.25)
			MatchService.PauseAutoLoop(false)

			local cleanMap = #(workspace:WaitForChild("ActiveMap"):GetChildren())
			local cleanEvt = #(workspace:WaitForChild("ActiveEvents"):GetChildren())
			local activeAfter = EventOrchestrator.GetActiveCount()
			local bossAfter = BossService.IsBossActive()

			return string.format(
				"Began=%s | Peak=%d | Ger=%s(%d) | Isekai=%s(%s) | CleanMap=%d CleanEvt=%d | ActiveAfter=%d | BossAfter=%s",
				tostring(began), stackedPeak, tostring(okGer), afterGer,
				tostring(okIsekai), tostring(swappedMap),
				cleanMap, cleanEvt, activeAfter, tostring(bossAfter)
			)

		elseif action == "VerifyUpgradeCheck" then
			local p = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
			if not p.Character then p.CharacterAdded:Wait() end

			MatchService.PauseAutoLoop(true)
			EventOrchestrator.ClearAllEvents()
			MapService.LoadMap("ShibuyaNeonDistrict")

			local testWords = { "ROBO", "DINOSSAURO", "OVNI", "TANQUE", "ZUMBIS", "TUBARAO" }
			local resolvedOut: { string } = {}
			for _, w in testWords do
				local res = WordEngineService.ResolveWord(w, p.UserId, "PT")
				assert(res ~= nil, "Failed to resolve " .. w)
				table.insert(resolvedOut, w .. "->" .. res.WordId)
			end

			local roboRes = WordEngineService.ResolveWord("ROBO", p.UserId, "PT")
			assert(roboRes ~= nil and roboRes.WordId == "idea_robo", "ROBO did not resolve to idea_robo")
			EventOrchestrator.TriggerResolvedEvent(p, roboRes)
			task.wait(0.9)

			local evtFolder = workspace:WaitForChild("ActiveEvents")
			local foundRobotParts = 0
			for _, desc in evtFolder:GetDescendants() do
				if desc:IsA("Model") and desc.Name == "GiantRobot" then
					foundRobotParts = #desc:GetDescendants()
					break
				end
			end
			assert(foundRobotParts >= 40, "GiantRobot model missing or incomplete: " .. tostring(foundRobotParts))

			local blenderModelsCount = #(ReplicatedStorage:WaitForChild("Assets"):WaitForChild("BlenderModels"):GetChildren())

			EventOrchestrator.ClearAllEvents()
			MapService.ClearMap()
			MatchService.PauseAutoLoop(false)

			return string.format(
				"TypingDur=%ds | BlenderModels=%d | GiantRobotParts=%d | Words=[%s]",
				GameConfig.TYPING_DURATION,
				blenderModelsCount,
				foundRobotParts,
				table.concat(resolvedOut, ", ")
			)
		end
		return "UNKNOWN_ACTION:" .. tostring(action) .. ":" .. tostring(#args)
	end
	testFn.Parent = ServerStorage
end

print("[SYAI][Server] Phase 5 Full Services initialized cleanly.")
