--!strict
-- LobbyService.luau
-- Lobby Vote Pads, Leaderboard, Training Obby checkpoints, Spectate sync, & Ghost Troll Mode

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)

local CombatService = require(script.Parent.CombatService)
local DataService = require(script.Parent.DataService)
local MatchService = require(script.Parent.MatchService)

local LobbyService = {}

local obbyProgress: { [Player]: number } = {}
local obbyStartTimes: { [Player]: number } = {}
local obbyCooldowns: { [Player]: number } = {}
local bestObbyTimes: { { Name: string, Time: number } } = {}
local trollCooldowns: { [Player]: { [string]: number } } = {}

local function getSanctuary(): Model?
	local lobby = Workspace:FindFirstChild("Lobby")
	return if lobby then lobby:FindFirstChild("LobbySanctuary") :: Model? else nil
end

local function updateVotePadLabels(counts: { [string]: number })
	local sanctuary = getSanctuary()
	local pads = if sanctuary then sanctuary:FindFirstChild("VotePads") else nil
	if not pads then
		return
	end
	for _, pad in pads:GetChildren() do
		local mapId = pad:GetAttribute("MapId")
		if type(mapId) == "string" then
			local bb = pad:FindFirstChild("VoteLabel")
			local cnt = if bb then bb:FindFirstChild("Count") :: TextLabel? else nil
			if cnt then
				cnt.Text = tostring(counts[mapId] or 0) .. " VOTES"
			end
		end
	end
end

local function refreshLeaderboard()
	local sanctuary = getSanctuary()
	local board = if sanctuary then sanctuary:FindFirstChild("LobbyLeaderboard") else nil
	local gui = if board then board:FindFirstChild("LeaderboardGui") else nil
	local lbl = if gui then gui:FindFirstChild("BoardText") :: TextLabel? else nil
	if not lbl then
		return
	end

	local topWins: { { Name: string, Wins: number } } = {}
	for _, p in Players:GetPlayers() do
		local prof = DataService.GetProfile(p)
		if prof then
			table.insert(topWins, { Name = p.Name, Wins = prof.Wins })
		end
	end
	table.sort(topWins, function(a, b) return a.Wins > b.Wins end)

	local lines = { "TOP ANIME SURVIVORS" }
	for i = 1, math.min(5, #topWins) do
		table.insert(lines, string.format("#%d %s - %d Wins", i, topWins[i].Name, topWins[i].Wins))
	end
	if #bestObbyTimes > 0 then
		table.insert(lines, "\nFASTEST OBBY RUNS")
		for i = 1, math.min(3, #bestObbyTimes) do
			table.insert(lines, string.format("#%d %s - %.2fs", i, bestObbyTimes[i].Name, bestObbyTimes[i].Time))
		end
	end
	lbl.Text = table.concat(lines, "\n")
end

local function wireLobbyInteractions()
	local sanctuary = getSanctuary()
	if not sanctuary then
		return
	end

	-- Map Vote Pads
	local votePads = sanctuary:FindFirstChild("VotePads")
	if votePads then
		local padDebounces: { [Player]: number } = {}
		for _, pad in votePads:GetChildren() do
			if pad:IsA("BasePart") then
				local mapId = pad:GetAttribute("MapId")
				if type(mapId) == "string" then
					pad.Touched:Connect(function(hit)
						local char = hit.Parent
						local p = if char then Players:GetPlayerFromCharacter(char) else nil
						if not p then return end
						local now = os.clock()
						if (now - (padDebounces[p] or 0)) < 0.8 then return end
						padDebounces[p] = now
						if MatchService.CastVote(p, mapId) then
							updateVotePadLabels(MatchService.GetVoteTallies())
						end
					end)
				end
			end
		end
	end

	-- Gacha Shrine & Grimoire Stand Prompts
	local gachaShrine = sanctuary:FindFirstChild("GachaShrine")
	local gachaPrompt = if gachaShrine then gachaShrine:FindFirstChildOfClass("ProximityPrompt") else nil
	if gachaPrompt then
		gachaPrompt.Triggered:Connect(function(player)
			Remotes.Get("CosmeticSync"):FireClient(player, "OpenPanel", "GachaShop")
		end)
	end

	local grimoireStand = sanctuary:FindFirstChild("GrimoireStand")
	local grimPrompt = if grimoireStand then grimoireStand:FindFirstChildOfClass("ProximityPrompt") else nil
	if grimPrompt then
		grimPrompt.Triggered:Connect(function(player)
			Remotes.Get("CosmeticSync"):FireClient(player, "OpenPanel", "Grimoire")
		end)
	end

	-- Mini-Obby Checkpoints & Finish
	local obby = sanctuary:FindFirstChild("TrainingObby")
	if obby then
		local plat1 = obby:FindFirstChild("ObbyPlat_1") :: BasePart?
		if plat1 then
			plat1.Touched:Connect(function(hit)
				local p = if hit.Parent then Players:GetPlayerFromCharacter(hit.Parent) else nil
				if p and (obbyProgress[p] or 0) == 0 then
					obbyStartTimes[p] = os.clock()
				end
			end)
		end

		for cp = 1, 3 do
			local cpPart = obby:FindFirstChild("ObbyCheckpoint_" .. tostring(cp)) :: BasePart?
			if cpPart then
				cpPart.Touched:Connect(function(hit)
					local p = if hit.Parent then Players:GetPlayerFromCharacter(hit.Parent) else nil
					if p and (obbyProgress[p] or 0) < cp then
						obbyProgress[p] = cp
						if not obbyStartTimes[p] then
							obbyStartTimes[p] = os.clock()
						end
					end
				end)
			end
		end

		local finishPart = obby:FindFirstChild("ObbyFinish") :: BasePart?
		if finishPart then
			finishPart.Touched:Connect(function(hit)
				local p = if hit.Parent then Players:GetPlayerFromCharacter(hit.Parent) else nil
				if p then
					LobbyService.TryCompleteObby(p, false)
				end
			end)
		end
	end
end

function LobbyService.TryCompleteObby(player: Player, bypassCheckpointForTest: boolean?): boolean
	local now = os.clock()
	if (now - (obbyCooldowns[player] or 0)) < GameConfig.OBBY_COOLDOWN then
		return false
	end
	if not bypassCheckpointForTest and (obbyProgress[player] or 0) < 3 then
		return false
	end
	obbyCooldowns[player] = now
	obbyProgress[player] = 0

	local runTime = if obbyStartTimes[player] then math.max(1.5, now - obbyStartTimes[player]) else 12.0
	obbyStartTimes[player] = nil
	table.insert(bestObbyTimes, { Name = player.Name, Time = runTime })
	table.sort(bestObbyTimes, function(a, b) return a.Time < b.Time end)
	if #bestObbyTimes > 5 then
		table.remove(bestObbyTimes)
	end

	local awarded = DataService.AddCash(player, GameConfig.CASH_OBBY, true)
	Remotes.Get("NotificationToast"):FireClient(
		player,
		"TRAINING OBBY COMPLETE! +" .. tostring(awarded) .. " YEN",
		"OBBY DE TREINO COMPLETO! +" .. tostring(awarded) .. " YEN",
		"#00FF9D"
	)
	refreshLeaderboard()
	return true
end

function LobbyService.SetGhostMode(player: Player, enabled: boolean): boolean
	if player:GetAttribute("InMatch") == true then
		return false
	end
	CombatService.SetGhostState(player, enabled)
	if enabled then
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp and MatchService.IsMatchActive() then
			hrp.CFrame = CFrame.new(0, 26, 0)
		end
	else
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp and hrp.Position.Y < 250 then
			hrp.CFrame = CFrame.new(GameConfig.LOBBY_ORIGIN + Vector3.new(0, 6, 0))
		end
	end
	Remotes.Get("CosmeticSync"):FireClient(player, "GhostState", enabled)
	return true
end

function LobbyService.TriggerGhostTroll(player: Player, trollId: string, targetUserId: number?): boolean
	if not CombatService.IsGhost(player) then
		return false
	end
	local now = os.clock()
	trollCooldowns[player] = trollCooldowns[player] or {}
	local cds = trollCooldowns[player]

	if trollId == "Jumpscare" then
		if (now - (cds.Jumpscare or 0)) < 15 then return false end
		cds.Jumpscare = now
		local targets = MatchService.GetLivingPlayersList()
		local target: Player? = if targetUserId then Players:GetPlayerByUserId(targetUserId) else targets[1]
		if target then
			Remotes.Get("GhostTrollFX"):FireClient(target, "Jumpscare", player.Name)
		else
			Remotes.Get("GhostTrollFX"):FireClient(player, "Jumpscare", player.Name)
		end
		return true

	elseif trollId == "WindGust" then
		if (now - (cds.WindGust or 0)) < 20 then return false end
		cds.WindGust = now
		local targets = MatchService.GetLivingPlayersList()
		local target = if targetUserId then Players:GetPlayerByUserId(targetUserId) else targets[1]
		if target and target.Character then
			CombatService.ApplyKnockback(target.Character, Vector3.new(math.random(-18, 18), 16, math.random(-18, 18)))
			local hrp = target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				Remotes.Get("GhostTrollFX"):FireAllClients("WindGust", player.Name, hrp.Position)
			end
		end
		return true

	elseif trollId == "SlipperyRamen" then
		if (now - (cds.SlipperyRamen or 0)) < 30 then return false end
		if not DataService.SpendCash(player, 25) then
			Remotes.Get("NotificationToast"):FireClient(player, "Not enough Yen!", "Yen insuficiente!", "#FF3B30")
			return false
		end
		cds.SlipperyRamen = now
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local pos = if hrp and hrp.Position.Y < 250 then Vector3.new(hrp.Position.X, 0.5, hrp.Position.Z) else Vector3.new(0, 0.5, 0)
		local puddle = Instance.new("Part")
		puddle.Name = "GhostSlipperyRamen"
		puddle.Shape = Enum.PartType.Cylinder
		puddle.Size = Vector3.new(0.5, 9, 9)
		puddle.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		puddle.Color = Color3.fromRGB(255, 200, 85)
		puddle.Material = Enum.Material.Neon
		puddle.Anchored = true
		puddle.CanCollide = false
		puddle.Parent = workspace:FindFirstChild("ActiveEvents") or workspace
		puddle.Touched:Connect(function(hit)
			local tChar = hit.Parent
			local tPlayer = if tChar then Players:GetPlayerFromCharacter(tChar) else nil
			local hum = if tChar then tChar:FindFirstChildOfClass("Humanoid") else nil
			if tPlayer and tPlayer ~= player and hum and not CombatService.IsGhost(tPlayer) then
				hum.Sit = true
				task.delay(0.9, function()
					if hum.Parent then hum.Sit = false end
				end)
				puddle:Destroy()
			end
		end)
		Debris:AddItem(puddle, 12)
		return true
	end
	return false
end

function LobbyService.Init()
	wireLobbyInteractions()

	Remotes.Get("ToggleGhostMode").OnServerEvent:Connect(function(player, enabled)
		if type(enabled) == "boolean" then
			LobbyService.SetGhostMode(player, enabled)
		end
	end)

	Remotes.Get("UseGhostTroll").OnServerEvent:Connect(function(player, trollId, targetUid)
		if type(trollId) == "string" then
			LobbyService.TriggerGhostTroll(player, trollId, if type(targetUid) == "number" then targetUid else nil)
		end
	end)

	Remotes.Get("ClaimObbyFinish").OnServerEvent:Connect(function(player)
		LobbyService.TryCompleteObby(player, false)
	end)

	Players.PlayerRemoving:Connect(function(player)
		obbyProgress[player] = nil
		obbyStartTimes[player] = nil
		obbyCooldowns[player] = nil
		trollCooldowns[player] = nil
	end)

	-- Periodic spectate targets & leaderboard refresh
	task.spawn(function()
		while true do
			task.wait(1.5)
			local targets: { { UserId: number, Name: string, HP: number, MaxHP: number } } = {}
			for _, p in MatchService.GetLivingPlayersList() do
				local char = p.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if hum then
					table.insert(targets, {
						UserId = p.UserId,
						Name = p.Name,
						HP = math.floor(hum.Health),
						MaxHP = math.floor(hum.MaxHealth),
					})
				end
			end
			Remotes.Get("SpectateTargetsSync"):FireAllClients(targets)
			updateVotePadLabels(MatchService.GetVoteTallies())
			refreshLeaderboard()
		end
	end)
end

return LobbyService
