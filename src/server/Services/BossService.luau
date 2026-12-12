--!strict
-- BossService.luau
-- Manages Anime Raid Boss probability/pity, forced summons, multi-phase AI loop, & HP sync

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)

local EventOrchestrator = require(script.Parent.EventOrchestrator)
local BossModules = require(script.Parent.Parent.Events.Bosses.BossModules)

local BossService = {}

local activeBossId: BossModules.BossId? = nil
local activeModel: Model? = nil
local activeContainer: Folder? = nil
local bossHP = 0
local bossMaxHP = 0
local bossPhase = 1
local roundsSinceLastBoss = 0
local queuedForceSummon: { Summoner: string, BossId: BossModules.BossId? }? = nil
local lastSecretTriggerTime = -999
local bossLoopThread: thread? = nil
local onBossDefeatedCallback: ((BossModules.BossId) -> ())? = nil

local function broadcastState(active: boolean)
	local meta = if activeBossId then BossModules.Catalog[activeBossId] else nil
	Remotes.Get("BossStateUpdated"):FireAllClients({
		Active = active,
		BossId = activeBossId,
		NameEN = if meta then meta.NameEN else "",
		NamePT = if meta then meta.NamePT else "",
		HP = math.max(0, math.floor(bossHP)),
		MaxHP = bossMaxHP,
		Phase = bossPhase,
		PrimaryColor = if meta then meta.PrimaryColor else Color3.fromRGB(255, 45, 75),
	})
end

function BossService.SetOnBossDefeated(cb: ((BossModules.BossId) -> ())?)
	onBossDefeatedCallback = cb
end

function BossService.IsBossActive(): boolean
	return activeBossId ~= nil and bossHP > 0
end

function BossService.HasQueuedSummon(): boolean
	return queuedForceSummon ~= nil
end

function BossService.QueueForceSummon(summonerName: string, bossId: BossModules.BossId?)
	queuedForceSummon = {
		Summoner = summonerName,
		BossId = bossId,
	}
	Remotes.Get("NotificationToast"):FireAllClients(
		summonerName .. " SUMMONED AN ANIME RAID BOSS!",
		summonerName .. " INVOCOU UM BOSS DE RAID ANIME!",
		"#FF3B30"
	)
end

function BossService.TrySecretBossWord(casterName: string): boolean
	local now = os.clock()
	if (now - lastSecretTriggerTime) < GameConfig.BOSS_SECRET_COOLDOWN then
		return false
	end
	lastSecretTriggerTime = now
	if not BossService.IsBossActive() then
		BossService.SpawnBoss("MonarchOfShadows", 1)
		Remotes.Get("NotificationToast"):FireAllClients(
			"SECRET WORD! " .. casterName .. " AWAKENED MONARCH OF SHADOWS!",
			"PALAVRA SECRETA! " .. casterName .. " DESPERTOU O MONARCA DAS SOMBRAS!",
			"#A838FF"
		)
	end
	return true
end

function BossService.ShouldSpawnBossForMatch(): (boolean, BossModules.BossId?)
	if queuedForceSummon then
		local q = queuedForceSummon
		queuedForceSummon = nil
		return true, q.BossId
	end
	if roundsSinceLastBoss < GameConfig.BOSS_MIN_STANDARD_ROUNDS then
		return false, nil
	end
	local chance = math.min(
		GameConfig.BOSS_BASE_CHANCE + GameConfig.BOSS_PITY_STEP * math.max(0, roundsSinceLastBoss - GameConfig.BOSS_MIN_STANDARD_ROUNDS),
		1.0
	)
	if math.random() <= chance then
		return true, nil
	end
	return false, nil
end

function BossService.RecordStandardMatch()
	roundsSinceLastBoss += 1
end

function BossService.SpawnBoss(forcedId: BossModules.BossId?, fighterCount: number?)
	BossService.DespawnBoss()

	local pick = forcedId or BossModules.Order[math.random(1, #BossModules.Order)]
	local fighters = math.max(1, fighterCount or 1)
	activeBossId = pick
	bossMaxHP = 1200 + 350 * fighters
	bossHP = bossMaxHP
	bossPhase = 1
	roundsSinceLastBoss = 0

	local eventsFolder = Workspace:FindFirstChild("ActiveEvents") or Workspace
	local container = Instance.new("Folder")
	container.Name = "ActiveRaidBoss"
	container.Parent = eventsFolder
	activeContainer = container

	local model = BossModules.BuildModel(pick, container)
	activeModel = model
	broadcastState(true)

	bossLoopThread = task.spawn(function()
		local attackIdx = 0
		local t = 0
		while activeBossId == pick and bossHP > 0 and container.Parent do
			task.wait(0.25)
			t += 0.25
			if model.PrimaryPart and pick == "AzureSkyDragon" then
				local ang = t * 0.65
				model:PivotTo(CFrame.new(math.cos(ang) * 75, 52 + math.sin(t * 1.5) * 6, math.sin(ang) * 75) * CFrame.Angles(0, -ang, 0))
			end
			if t >= (if bossPhase >= 2 then 3.2 else 4.2) then
				t = 0
				attackIdx += 1
				BossModules.ExecuteAttack(pick, model, container, bossPhase, attackIdx)
			end
		end
	end)
end

function BossService.DamageBoss(amount: number, _attacker: Player?)
	if not activeBossId or bossHP <= 0 then
		return
	end
	bossHP = math.max(0, bossHP - amount)
	if bossPhase == 1 and bossHP > 0 and bossHP <= bossMaxHP * 0.5 then
		bossPhase = 2
		Remotes.Get("NotificationToast"):FireAllClients(
			"BOSS PHASE 2: ENRAGED AWAKENING!",
			"FASE 2 DO BOSS: DESPERTAR FURIOSO!",
			"#FF3B30"
		)
	end
	broadcastState(bossHP > 0)

	if bossHP <= 0 then
		local defeatedId = activeBossId :: BossModules.BossId
		BossService.DespawnBoss()
		if onBossDefeatedCallback then
			onBossDefeatedCallback(defeatedId)
		end
	end
end

function BossService.DespawnBoss()
	if bossLoopThread then
		pcall(task.cancel, bossLoopThread)
		bossLoopThread = nil
	end
	activeBossId = nil
	activeModel = nil
	bossHP = 0
	bossMaxHP = 0
	bossPhase = 1
	if activeContainer and activeContainer.Parent then
		activeContainer:Destroy()
	end
	activeContainer = nil
	broadcastState(false)
end

function BossService.Init()
	EventOrchestrator.SetBossDamageCallback(function(amount: number, attacker: Player?)
		BossService.DamageBoss(amount, attacker)
	end)
end

return BossService
