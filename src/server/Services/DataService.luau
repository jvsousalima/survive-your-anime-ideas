--!strict
-- DataService.luau
-- Session-locked DataStore profile service with Studio fallback & leaderstats sync

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local PassivesConfig = require(Shared.Config.PassivesConfig)
local Strings = require(Shared.Localization.Strings)
local Remotes = require(Shared.Net.Remotes)

export type PlayerProfile = {
	SchemaVersion: number,
	Cash: number,
	Spins: number,
	Wins: number,
	BossKills: number,
	WordsSurvivedTotal: number,
	Grimoire: {
		Written: { [string]: boolean },
		Survived: { [string]: boolean },
		ClaimedMilestones: { [string]: boolean },
	},
	Inventory: {
		Auras: { string },
		Trails: { string },
		Skins: { string },
		KillVFX: { string },
		Passives: { string },
		MetaCharges: { [string]: number },
	},
	Equipped: {
		Aura: string?,
		Trail: string?,
		Skin: string,
		KillVFX: string,
		Passive: string?,
	},
	Settings: {
		Language: "EN" | "PT",
		LowVFX: boolean,
		AFK: boolean,
	},
	ProcessedReceipts: { [string]: boolean },
	OwnedPasses: { [string]: boolean },
	SessionLock: {
		JobId: string,
		Timestamp: number,
	}?,
}

local DataService = {}

local profiles: { [Player]: PlayerProfile } = {}
local loadingPlayers: { [Player]: boolean } = {}
local dataStore: DataStore? = nil
local storeAvailable = false
local serverLockId = if game.JobId ~= "" then game.JobId else ("Studio_" .. tostring(math.floor(os.clock() * 1000)))
local SESSION_LOCK_TIMEOUT = 180

local function createDefaultProfile(localeId: string?): PlayerProfile
	local lang = Strings.DetectLocale(localeId)
	return {
		SchemaVersion = 1,
		Cash = 100,
		Spins = 2,
		Wins = 0,
		BossKills = 0,
		WordsSurvivedTotal = 0,
		Grimoire = {
			Written = {},
			Survived = {},
			ClaimedMilestones = {},
		},
		Inventory = {
			Auras = {},
			Trails = {},
			Skins = { "skin_dark_shonen" },
			KillVFX = { "kill_isekai_portal" },
			Passives = {},
			MetaCharges = {},
		},
		Equipped = {
			Aura = nil,
			Trail = nil,
			Skin = "skin_dark_shonen",
			KillVFX = "kill_isekai_portal",
			Passive = nil,
		},
		Settings = {
			Language = lang,
			LowVFX = false,
			AFK = false,
		},
		ProcessedReceipts = {},
		OwnedPasses = {},
		SessionLock = nil,
	}
end

local function deepCopy(tbl: any): any
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy: { [any]: any } = {}
	for k, v in tbl do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function reconcileProfile(raw: any, localeId: string?): PlayerProfile
	local def = createDefaultProfile(localeId)
	if type(raw) ~= "table" then
		return def
	end
	local function merge(dst: { [any]: any }, src: { [any]: any })
		for k, v in src do
			if dst[k] == nil then
				dst[k] = deepCopy(v)
			elseif type(v) == "table" and type(dst[k]) == "table" then
				if #v > 0 and #dst[k] == 0 then
					dst[k] = deepCopy(v)
				elseif #v == 0 then
					merge(dst[k], v)
				end
			end
		end
	end
	local copy = deepCopy(raw)
	merge(copy, def)
	return copy :: PlayerProfile
end

local function ensureLeaderstats(player: Player, profile: PlayerProfile)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end
	local winsVal = ls:FindFirstChild("Wins") :: IntValue?
	if not winsVal then
		winsVal = Instance.new("IntValue")
		winsVal.Name = "Wins"
		winsVal.Parent = ls
	end
	winsVal.Value = profile.Wins

	local cashVal = ls:FindFirstChild("Cash") :: IntValue?
	if not cashVal then
		cashVal = Instance.new("IntValue")
		cashVal.Name = "Cash"
		cashVal.Parent = ls
	end
	cashVal.Value = profile.Cash
end

function DataService.GetProfile(player: Player): PlayerProfile?
	return profiles[player]
end

function DataService.IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

function DataService.SyncPlayer(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	ensureLeaderstats(player, profile)
	player:SetAttribute("Language", profile.Settings.Language)
	player:SetAttribute("AFK", profile.Settings.AFK)
	player:SetAttribute("LowVFX", profile.Settings.LowVFX)

	local snapshot = deepCopy(profile)
	snapshot.SessionLock = nil
	Remotes.Get("PlayerDataSync"):FireClient(player, snapshot)
end

function DataService.HasPass(player: Player, passKey: string): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	return profile.OwnedPasses[passKey] == true
end

function DataService.GrantPass(player: Player, passKey: string)
	local profile = profiles[player]
	if not profile then
		return
	end
	profile.OwnedPasses[passKey] = true
	if passKey == "VIP" and not table.find(profile.Inventory.Auras, "aura_vip_emperor") then
		table.insert(profile.Inventory.Auras, "aura_vip_emperor")
		if profile.Equipped.Aura == nil then
			profile.Equipped.Aura = "aura_vip_emperor"
		end
	end
	DataService.SyncPlayer(player)
end

function DataService.AddCash(player: Player, amount: number, applyMultipliers: boolean?): number
	local profile = profiles[player]
	if not profile then
		return 0
	end
	local finalAmount = amount
	if applyMultipliers then
		if profile.OwnedPasses.VIP then
			finalAmount *= 2
		end
		if profile.Equipped.Passive == "domain_resonance" then
			finalAmount = math.ceil(finalAmount * 1.2)
		end
	end
	finalAmount = math.max(0, math.floor(finalAmount))
	profile.Cash += finalAmount
	DataService.SyncPlayer(player)
	return finalAmount
end

function DataService.SpendCash(player: Player, cost: number): boolean
	local profile = profiles[player]
	if not profile or cost < 0 or profile.Cash < cost then
		return false
	end
	profile.Cash -= cost
	DataService.SyncPlayer(player)
	return true
end

function DataService.AddSpins(player: Player, count: number)
	local profile = profiles[player]
	if not profile then
		return
	end
	profile.Spins = math.max(0, profile.Spins + count)
	DataService.SyncPlayer(player)
end

function DataService.RecordWordWritten(player: Player, wordId: string): boolean
	local profile = profiles[player]
	if not profile or wordId == "" or string.sub(wordId, 1, 5) == "proc_" then
		return false
	end
	local isNew = not profile.Grimoire.Written[wordId] and not profile.Grimoire.Survived[wordId]
	profile.Grimoire.Written[wordId] = true
	DataService.SyncPlayer(player)
	return isNew
end

function DataService.RecordWordSurvived(player: Player, wordId: string): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.WordsSurvivedTotal += 1
	if wordId == "" or string.sub(wordId, 1, 5) == "proc_" then
		return false
	end
	local isNew = not profile.Grimoire.Written[wordId] and not profile.Grimoire.Survived[wordId]
	profile.Grimoire.Survived[wordId] = true
	return isNew
end

function DataService.SavePlayer(player: Player, releaseLock: boolean?): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if not storeAvailable or not dataStore then
		return true
	end

	local key = "Player_" .. tostring(player.UserId)
	local snapshot = deepCopy(profile)
	if releaseLock then
		snapshot.SessionLock = nil
	else
		snapshot.SessionLock = {
			JobId = serverLockId,
			Timestamp = os.time(),
		}
	end

	for attempt = 1, 3 do
		local ds = dataStore :: DataStore
		local ok, err = pcall(function()
			ds:UpdateAsync(key, function(existing: any)
				if type(existing) == "table" and type(existing.SessionLock) == "table" then
					local lock = existing.SessionLock
					if lock.JobId ~= serverLockId and (os.time() - (lock.Timestamp or 0)) < SESSION_LOCK_TIMEOUT then
						return nil
					end
				end
				return snapshot
			end)
		end)
		if ok then
			return true
		end
		if attempt < 3 then
			task.wait(0.4 * attempt)
		else
			warn("[SYAI][DataService] Save failed for " .. player.Name .. ": " .. tostring(err))
		end
	end
	return false
end

local function loadPlayer(player: Player)
	if profiles[player] or loadingPlayers[player] then
		return
	end
	loadingPlayers[player] = true

	local loadedProfile: PlayerProfile = createDefaultProfile(player.LocaleId)
	if storeAvailable and dataStore then
		local key = "Player_" .. tostring(player.UserId)
		for attempt = 1, 3 do
			local ds = dataStore :: DataStore
			local ok, result = pcall(function()
				return ds:UpdateAsync(key, function(existing: any)
					local now = os.time()
					if type(existing) == "table" and type(existing.SessionLock) == "table" then
						local lock = existing.SessionLock
						if lock.JobId ~= serverLockId and (now - (lock.Timestamp or 0)) < SESSION_LOCK_TIMEOUT then
							return nil
						end
					end
					local reconciled = reconcileProfile(existing, player.LocaleId)
					reconciled.SessionLock = {
						JobId = serverLockId,
						Timestamp = now,
					}
					return reconciled
				end)
			end)
			if ok and type(result) == "table" then
				loadedProfile = reconcileProfile(result, player.LocaleId)
				break
			elseif not ok and attempt == 3 then
				warn("[SYAI][DataService] DataStore unavailable (Studio/offline fallback): " .. tostring(result))
			else
				task.wait(0.35 * attempt)
			end
		end
	end

	loadingPlayers[player] = nil
	if not player:IsDescendantOf(Players) then
		return
	end

	profiles[player] = loadedProfile
	DataService.SyncPlayer(player)
end

function DataService.Init()
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DATASTORE_NAME)
	end)
	if ok and ds then
		dataStore = ds
		if RunService:IsStudio() then
			local probeOk = pcall(function()
				ds:GetAsync("__SYAI_PROBE__")
			end)
			storeAvailable = probeOk
		else
			storeAvailable = true
		end
	else
		storeAvailable = false
	end

	Players.PlayerAdded:Connect(function(player)
		task.spawn(loadPlayer, player)
	end)

	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		if profiles[player] then
			DataService.SavePlayer(player, true)
			profiles[player] = nil
		end
		loadingPlayers[player] = nil
	end)

	Remotes.Get("RequestProfileSync").OnServerEvent:Connect(function(player)
		if profiles[player] then
			DataService.SyncPlayer(player)
		end
	end)

	Remotes.Get("UpdateSetting").OnServerEvent:Connect(function(player, key, value)
		local profile = profiles[player]
		if not profile then
			return
		end
		if key == "Language" and (value == "EN" or value == "PT") then
			profile.Settings.Language = value
		elseif key == "LowVFX" and type(value) == "boolean" then
			profile.Settings.LowVFX = value
		elseif key == "AFK" and type(value) == "boolean" then
			profile.Settings.AFK = value
		else
			return
		end
		DataService.SyncPlayer(player)
	end)

	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			if profiles[player] then
				DataService.SavePlayer(player, true)
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(GameConfig.AUTOSAVE_INTERVAL)
			for _, player in Players:GetPlayers() do
				if profiles[player] then
					DataService.SavePlayer(player, false)
				end
			end
		end
	end)

	local _ = PassivesConfig.RarityWeights
end

return DataService
