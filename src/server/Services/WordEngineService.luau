--!strict
-- WordEngineService.luau
-- 3-Layer Hybrid Anime Word Engine: Safety Filter -> Local Dict/Fuzzy -> AI Worker -> Procedural Composer

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local MetaWordsConfig = require(Shared.Config.MetaWordsConfig)
local AnimeDictionary = require(Shared.Data.AnimeDictionary)
local Archetypes = require(Shared.Data.Archetypes)
local FuzzyMatch = require(Shared.Utils.FuzzyMatch)

local WordEngineService = {}

export type ResolvedWord = {
	SourceLayer: "Dictionary" | "Fuzzy" | "AIWorker" | "Procedural" | "SafeFallback",
	WordId: string,
	Franchise: string,
	TitleEN: string,
	TitlePT: string,
	DescEN: string,
	DescPT: string,
	Category: AnimeDictionary.Category,
	Rarity: AnimeDictionary.Rarity,
	Destructive: boolean,
	PrimaryColor: Color3,
	SecondaryColor: Color3,
	RawFiltered: string,
	Archetype: Archetypes.ArchetypeId?,
	Scale: number,
	Speed: number,
}

local aliasLookup: { [string]: AnimeDictionary.WordEntry } = {}
local allAliases: { { Norm: string, Entry: AnimeDictionary.WordEntry } } = {}

local function buildLookup()
	for _, entry in AnimeDictionary.Words do
		for _, alias in entry.Aliases do
			local norm = FuzzyMatch.Normalize(alias)
			if norm ~= "" then
				aliasLookup[norm] = entry
				table.insert(allAliases, { Norm = norm, Entry = entry })
			end
		end
	end
	table.sort(allAliases, function(a, b)
		return #a.Norm > #b.Norm
	end)
end

local function isFilteredBlocked(filtered: string): boolean
	if filtered == "" then
		return true
	end
	local stripped = string.gsub(filtered, "[#%s]", "")
	return stripped == ""
end

local function filterPlayerText(rawText: string, userId: number): (boolean, string)
	local trimmed = string.sub((string.gsub(rawText, "^%s*(.-)%s*$", "%1")), 1, 48)
	if trimmed == "" then
		return false, ""
	end

	local ok, filtered = pcall(function()
		if userId <= 0 then
			return trimmed
		end
		local filterResult = TextService:FilterStringAsync(trimmed, userId)
		return filterResult:GetNonChatStringForBroadcastAsync()
	end)

	if not ok then
		if RunService:IsStudio() then
			return true, trimmed
		end
		return false, ""
	end

	if isFilteredBlocked(filtered) then
		return false, ""
	end
	return true, filtered
end

local function entryToResolved(entry: AnimeDictionary.WordEntry, layer: "Dictionary" | "Fuzzy" | "SafeFallback", filtered: string): ResolvedWord
	return {
		SourceLayer = layer,
		WordId = entry.Id,
		Franchise = entry.Franchise,
		TitleEN = entry.TitleEN,
		TitlePT = entry.TitlePT,
		DescEN = entry.DescEN,
		DescPT = entry.DescPT,
		Category = entry.Category,
		Rarity = entry.Rarity,
		Destructive = entry.Destructive,
		PrimaryColor = entry.PrimaryColor,
		SecondaryColor = entry.SecondaryColor,
		RawFiltered = filtered,
		Archetype = nil,
		Scale = 1.0,
		Speed = 1.0,
	}
end

local function tryLayer1Dictionary(normalized: string): (AnimeDictionary.WordEntry?, boolean)
	local exact = aliasLookup[normalized]
	if exact then
		return exact, false
	end

	local padded = " " .. normalized .. " "
	for _, item in allAliases do
		if #item.Norm >= 3 then
			if string.find(padded, " " .. item.Norm .. " ", 1, true) then
				return item.Entry, false
			end
		end
	end

	local bestEntry: AnimeDictionary.WordEntry? = nil
	local bestDist = 3
	local tokens = FuzzyMatch.Tokenize(normalized)

	for _, item in allAliases do
		if #item.Norm >= 5 then
			local allowedDist = if #item.Norm >= 8 then 2 else 1
			local d = FuzzyMatch.Levenshtein(normalized, item.Norm)
			if d <= allowedDist and d < bestDist then
				bestDist = d
				bestEntry = item.Entry
			end
			for _, tok in tokens do
				if #tok >= 5 then
					local td = FuzzyMatch.Levenshtein(tok, item.Norm)
					if td <= allowedDist and td < bestDist then
						bestDist = td
						bestEntry = item.Entry
					end
				end
			end
		end
	end

	if bestEntry and bestDist <= 2 then
		return bestEntry, true
	end
	return nil, false
end

local function tryLayer2AIWorker(filteredWord: string, locale: string): (Archetypes.ResolvedArchetypeSpec?, boolean)
	if GameConfig.AI_ENDPOINT_URL == "" then
		return nil, false
	end

	local validCats = { DIS = true, DOM = true, SUM = true, WPN = true, BUF = true, MEM = true }
	local ok, response = pcall(function()
		return HttpService:RequestAsync({
			Url = GameConfig.AI_ENDPOINT_URL,
			Method = "POST",
			Headers = {
				["Content-Type"] = "application/json",
				["X-API-Secret"] = GameConfig.AI_API_SECRET,
			},
			Body = HttpService:JSONEncode({
				word = filteredWord,
				locale = locale,
			}),
		})
	end)

	if not ok or not response or not response.Success then
		return nil, false
	end
	local decOk, data = pcall(function()
		return HttpService:JSONDecode(response.Body)
	end)
	if not decOk or type(data) ~= "table" then
		return nil, false
	end
	if data.safe == false then
		return nil, true
	end
	if type(data.archetype) ~= "string" or not (Archetypes.ValidSet :: any)[data.archetype] then
		return nil, false
	end
	local cat = if type(data.category) == "string" and (validCats :: any)[data.category] then data.category else "DIS"
	return {
		Archetype = data.archetype :: Archetypes.ArchetypeId,
		ColorHex = if type(data.colorHex) == "string" then data.colorHex else "#00E5FF",
		SecondaryHex = if type(data.secondaryHex) == "string" then data.secondaryHex else "#FFFFFF",
		Scale = math.clamp(tonumber(data.scale) or 1.0, 0.7, 1.6),
		Speed = math.clamp(tonumber(data.speed) or 1.0, 0.7, 1.6),
		Destructive = data.destructive == true,
		Category = cat,
		FlavorEN = if type(data.flavorEN) == "string" then string.sub(data.flavorEN, 1, 48) else "ANIME SURGE!",
		FlavorPT = if type(data.flavorPT) == "string" then string.sub(data.flavorPT, 1, 48) else "SURTO ANIME!",
	}, false
end

function WordEngineService.GetRandomDictionaryEntry(): AnimeDictionary.WordEntry
	return AnimeDictionary.Words[math.random(1, #AnimeDictionary.Words)]
end

function WordEngineService.GetRandomByRarity(allowedRarities: { [string]: boolean }): AnimeDictionary.WordEntry
	local pool: { AnimeDictionary.WordEntry } = {}
	for _, w in AnimeDictionary.Words do
		if allowedRarities[w.Rarity] then
			table.insert(pool, w)
		end
	end
	if #pool == 0 then
		return WordEngineService.GetRandomDictionaryEntry()
	end
	return pool[math.random(1, #pool)]
end

function WordEngineService.ResolveEntryDirect(entry: AnimeDictionary.WordEntry): ResolvedWord
	return entryToResolved(entry, "Dictionary", entry.TitleEN)
end

function WordEngineService.ResolveWord(rawInput: string, writerUserId: number, locale: string?): (ResolvedWord?, string?)
	local trimmed = string.gsub(rawInput, "^%s*(.-)%s*$", "%1")
	if string.sub(trimmed, 1, 1) == "/" then
		local metaCmd = MetaWordsConfig.ResolveAlias(trimmed)
		if metaCmd then
			return nil, metaCmd.Id
		end
	end

	local safeOk, filtered = filterPlayerText(trimmed, writerUserId)
	if not safeOk then
		local fallback = AnimeDictionary.GetById("meme_truck") or WordEngineService.GetRandomDictionaryEntry()
		return entryToResolved(fallback, "SafeFallback", fallback.TitleEN), nil
	end

	local normalized = FuzzyMatch.Normalize(filtered)
	if normalized == "" then
		local fallback = WordEngineService.GetRandomDictionaryEntry()
		return entryToResolved(fallback, "SafeFallback", fallback.TitleEN), nil
	end

	local dictEntry, usedFuzzy = tryLayer1Dictionary(normalized)
	if dictEntry then
		return entryToResolved(dictEntry, if usedFuzzy then "Fuzzy" else "Dictionary", filtered), nil
	end

	local aiSpec, rejectedUnsafe = tryLayer2AIWorker(filtered, locale or "EN")
	if rejectedUnsafe then
		local fallback = AnimeDictionary.GetById("meme_truck") or WordEngineService.GetRandomDictionaryEntry()
		return entryToResolved(fallback, "SafeFallback", fallback.TitleEN), nil
	end
	if aiSpec then
		return {
			SourceLayer = "AIWorker",
			WordId = "proc_" .. normalized,
			Franchise = "Custom Anime",
			TitleEN = string.upper(filtered),
			TitlePT = string.upper(filtered),
			DescEN = aiSpec.FlavorEN,
			DescPT = aiSpec.FlavorPT,
			Category = aiSpec.Category,
			Rarity = "Epic",
			Destructive = aiSpec.Destructive,
			PrimaryColor = Archetypes.FromColorHex(aiSpec.ColorHex),
			SecondaryColor = Archetypes.FromColorHex(aiSpec.SecondaryHex),
			RawFiltered = filtered,
			Archetype = aiSpec.Archetype,
			Scale = aiSpec.Scale,
			Speed = aiSpec.Speed,
		}, nil
	end

	local procSpec = Archetypes.ComposeProcedural(normalized, filtered)
	return {
		SourceLayer = "Procedural",
		WordId = "proc_" .. normalized,
		Franchise = "Custom Chaos",
		TitleEN = string.upper(filtered),
		TitlePT = string.upper(filtered),
		DescEN = procSpec.FlavorEN,
		DescPT = procSpec.FlavorPT,
		Category = procSpec.Category,
		Rarity = "Rare",
		Destructive = procSpec.Destructive,
		PrimaryColor = Archetypes.FromColorHex(procSpec.ColorHex),
		SecondaryColor = Archetypes.FromColorHex(procSpec.SecondaryHex),
		RawFiltered = filtered,
		Archetype = procSpec.Archetype,
		Scale = procSpec.Scale,
		Speed = procSpec.Speed,
	}, nil
end

function WordEngineService.Init()
	buildLookup()
end

return WordEngineService
