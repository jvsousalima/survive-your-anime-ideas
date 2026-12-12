--!strict
-- Archetypes.luau
-- 12 Procedural Anime Chaos Archetypes & EN/PT Semantic Stemmer for Layer 2/3

local Archetypes = {}

export type ArchetypeId =
	"ORBITAL_BEAM"
	| "METEOR_BARRAGE"
	| "ELEMENTAL_TSUNAMI"
	| "HUNTER_TITAN"
	| "SWARM_SUMMON"
	| "DOMAIN_DOME"
	| "GRAVITY_ANOMALY"
	| "SLASH_STORM"
	| "WEAPON_DROP"
	| "CHAOS_RAIN"
	| "SHOCKWAVE_NOVA"
	| "TROLL_PHYSICS"

export type ResolvedArchetypeSpec = {
	Archetype: ArchetypeId,
	ColorHex: string,
	SecondaryHex: string,
	Scale: number,
	Speed: number,
	Destructive: boolean,
	Category: "DIS" | "DOM" | "SUM" | "WPN" | "BUF" | "MEM",
	FlavorEN: string,
	FlavorPT: string,
}

Archetypes.ValidSet = {
	ORBITAL_BEAM = true,
	METEOR_BARRAGE = true,
	ELEMENTAL_TSUNAMI = true,
	HUNTER_TITAN = true,
	SWARM_SUMMON = true,
	DOMAIN_DOME = true,
	GRAVITY_ANOMALY = true,
	SLASH_STORM = true,
	WEAPON_DROP = true,
	CHAOS_RAIN = true,
	SHOCKWAVE_NOVA = true,
	TROLL_PHYSICS = true,
}

Archetypes.List = {
	"ORBITAL_BEAM",
	"METEOR_BARRAGE",
	"ELEMENTAL_TSUNAMI",
	"HUNTER_TITAN",
	"SWARM_SUMMON",
	"DOMAIN_DOME",
	"GRAVITY_ANOMALY",
	"SLASH_STORM",
	"WEAPON_DROP",
	"CHAOS_RAIN",
	"SHOCKWAVE_NOVA",
	"TROLL_PHYSICS",
} :: { ArchetypeId }

local PALETTES = {
	{ "#00E5FF", "#FFFFFF" },
	{ "#FF2D75", "#FFD000" },
	{ "#A838FF", "#00F5FF" },
	{ "#FF5E1A", "#FFE600" },
	{ "#38FF7A", "#00B8FF" },
	{ "#FF3B30", "#1A0E18" },
}

type StemRule = {
	Patterns: { string },
	Archetype: ArchetypeId,
	ColorHex: string,
	SecondaryHex: string,
	Destructive: boolean,
	Category: "DIS" | "DOM" | "SUM" | "WPN" | "BUF" | "MEM",
}

local STEM_RULES: { StemRule } = {
	{ Patterns = { "fire", "flame", "lava", "fogo", "chama", "inferno", "magma", "burn" }, Archetype = "METEOR_BARRAGE", ColorHex = "#FF5500", SecondaryHex = "#FFE600", Destructive = true, Category = "DIS" },
	{ Patterns = { "ice", "frost", "snow", "gelo", "neve", "congel" }, Archetype = "DOMAIN_DOME", ColorHex = "#66E5FF", SecondaryHex = "#FFFFFF", Destructive = false, Category = "DOM" },
	{ Patterns = { "sword", "blade", "katana", "espada", "lamina", "slash", "corte", "cut" }, Archetype = "SLASH_STORM", ColorHex = "#FF2D75", SecondaryHex = "#FFFFFF", Destructive = true, Category = "DIS" },
	{ Patterns = { "weapon", "arma", "gun", "rifle", "hammer", "martelo", "axe", "machado", "bow", "arco" }, Archetype = "WEAPON_DROP", ColorHex = "#00F0FF", SecondaryHex = "#FFD000", Destructive = false, Category = "WPN" },
	{ Patterns = { "giant", "titan", "gigante", "coloss", "monst", "boss", "dragon", "dragao", "kaiju" }, Archetype = "HUNTER_TITAN", ColorHex = "#FF3B30", SecondaryHex = "#FFD000", Destructive = true, Category = "SUM" },
	{ Patterns = { "swarm", "army", "exercito", "clone", "shadow", "sombra", "ghost", "fantasma", "spirit" }, Archetype = "SWARM_SUMMON", ColorHex = "#9D4EDD", SecondaryHex = "#00E5FF", Destructive = false, Category = "SUM" },
	{ Patterns = { "laser", "beam", "raio", "light", "luz", "thunder", "trovao", "volt", "plasma" }, Archetype = "ORBITAL_BEAM", ColorHex = "#00E5FF", SecondaryHex = "#FFE600", Destructive = true, Category = "DIS" },
	{ Patterns = { "bomb", "bomba", "nuke", "explod", "blast", "nova", "boom", "kaboom" }, Archetype = "SHOCKWAVE_NOVA", ColorHex = "#FF6600", SecondaryHex = "#FF0055", Destructive = true, Category = "DIS" },
	{ Patterns = { "water", "ocean", "sea", "wave", "agua", "mar", "onda", "flood", "tsunami" }, Archetype = "ELEMENTAL_TSUNAMI", ColorHex = "#00B4FF", SecondaryHex = "#E0FFFF", Destructive = true, Category = "DIS" },
	{ Patterns = { "gravity", "gravidade", "space", "espaco", "moon", "lua", "float", "voar" }, Archetype = "GRAVITY_ANOMALY", ColorHex = "#7B2CBF", SecondaryHex = "#00E5FF", Destructive = false, Category = "DOM" },
	{ Patterns = { "speed", "fast", "rapido", "heal", "cura", "buff", "god", "deus", "super", "power" }, Archetype = "TROLL_PHYSICS", ColorHex = "#00FF9D", SecondaryHex = "#FFE600", Destructive = false, Category = "BUF" },
	{ Patterns = { "rain", "chuva", "food", "comida", "potato", "batata", "pizza", "taco", "cat", "gato" }, Archetype = "CHAOS_RAIN", ColorHex = "#FFD000", SecondaryHex = "#FF2D75", Destructive = false, Category = "MEM" },
}

local function hashString(str: string): number
	local h = 5381
	for i = 1, #str do
		h = (h * 33 + string.byte(str, i)) % 2147483647
	end
	return h
end

function Archetypes.FromColorHex(hex: string): Color3
	local clean = string.gsub(hex, "#", "")
	if #clean ~= 6 then
		return Color3.fromRGB(0, 235, 255)
	end
	local r = tonumber(string.sub(clean, 1, 2), 16) or 0
	local g = tonumber(string.sub(clean, 3, 4), 16) or 235
	local b = tonumber(string.sub(clean, 5, 6), 16) or 255
	return Color3.fromRGB(r, g, b)
end

function Archetypes.ComposeProcedural(normalizedWord: string, displayWord: string): ResolvedArchetypeSpec
	for _, rule in STEM_RULES do
		for _, pat in rule.Patterns do
			if string.find(normalizedWord, pat, 1, true) then
				return {
					Archetype = rule.Archetype,
					ColorHex = rule.ColorHex,
					SecondaryHex = rule.SecondaryHex,
					Scale = 1.15,
					Speed = 1.1,
					Destructive = rule.Destructive,
					Category = rule.Category,
					FlavorEN = string.upper(displayWord) .. " MANIFESTED!",
					FlavorPT = string.upper(displayWord) .. " MANIFESTADO!",
				}
			end
		end
	end

	local h = hashString(normalizedWord)
	local archIdx = (h % #Archetypes.List) + 1
	local palIdx = ((math.floor(h / 13)) % #PALETTES) + 1
	local arch = Archetypes.List[archIdx]
	local pal = PALETTES[palIdx]
	local destructive = (arch == "ORBITAL_BEAM" or arch == "METEOR_BARRAGE" or arch == "SHOCKWAVE_NOVA" or arch == "SLASH_STORM" or arch == "ELEMENTAL_TSUNAMI")
	local cat: "DIS" | "DOM" | "SUM" | "WPN" | "BUF" | "MEM" = if arch == "DOMAIN_DOME" or arch == "GRAVITY_ANOMALY"
		then "DOM"
		elseif arch == "HUNTER_TITAN" or arch == "SWARM_SUMMON" then "SUM"
		elseif arch == "WEAPON_DROP" then "WPN"
		elseif arch == "TROLL_PHYSICS" or arch == "CHAOS_RAIN" then "MEM"
		else "DIS"

	return {
		Archetype = arch,
		ColorHex = pal[1],
		SecondaryHex = pal[2],
		Scale = 1.0 + ((h % 5) * 0.1),
		Speed = 1.0 + (((math.floor(h / 7)) % 4) * 0.1),
		Destructive = destructive,
		Category = cat,
		FlavorEN = "CUSTOM ANIME TECHNIQUE!",
		FlavorPT = "TÉCNICA ANIME CUSTOMIZADA!",
	}
end

return Archetypes
