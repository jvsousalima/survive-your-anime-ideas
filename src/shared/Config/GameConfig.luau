--!strict
-- GameConfig.luau
-- Central configuration for Survive Your ANIME Ideas

local GameConfig = {}

-- Server & Queue Architecture
GameConfig.MAX_LOBBY_PLAYERS = 40
GameConfig.MAX_MATCH_PLAYERS = 20
GameConfig.ALLOW_SOLO_TEST = true -- Allows 1-player solo testing in Studio / private test

-- Spatial Origins
GameConfig.LOBBY_ORIGIN = Vector3.new(0, 600, 0)
GameConfig.ARENA_ORIGIN = Vector3.new(0, 0, 0)
GameConfig.VOID_KILL_Y = -60

-- Match State Timings (seconds)
GameConfig.WAITING_POLL_INTERVAL = 1
GameConfig.VOTE_DURATION = 15
GameConfig.INTRO_DURATION = 5
GameConfig.TYPING_DURATION = 25
GameConfig.TWO_WORDS_EXTRA_TIME = 5
GameConfig.SECOND_WORD_DELAY = 1.5
GameConfig.REVEAL_DURATION = 2
GameConfig.SURVIVAL_DURATION = 18
GameConfig.VICTORY_DURATION = 8

-- Boss Raid Pity & Chance
GameConfig.BOSS_MIN_STANDARD_ROUNDS = 3
GameConfig.BOSS_BASE_CHANCE = 0.15
GameConfig.BOSS_PITY_STEP = 0.10
GameConfig.BOSS_SECRET_COOLDOWN = 240 -- seconds between secret boss word triggers

-- R6 Movement & Stamina
GameConfig.BASE_WALKSPEED = 16
GameConfig.SPRINT_WALKSPEED = 25
GameConfig.JUMP_POWER = 52
GameConfig.MAX_STAMINA = 100
GameConfig.SPRINT_DRAIN = 18
GameConfig.DASH_COST = 28
GameConfig.DASH_COOLDOWN = 1.6
GameConfig.DASH_SPEED = 72
GameConfig.DASH_DURATION = 0.22
GameConfig.DASH_IFRAMES = 0.15
GameConfig.STAMINA_REGEN = 22
GameConfig.STAMINA_REGEN_DELAY = 0.85

-- Progression & Rewards (Cash = Yen)
GameConfig.CASH_PER_WORD = 15
GameConfig.CASH_PVP_KILL = 25
GameConfig.CASH_MATCH_WIN = 150
GameConfig.CASH_BOSS_WIN = 350
GameConfig.CASH_OBBY = 40
GameConfig.OBBY_COOLDOWN = 60
GameConfig.WINS_PER_FREE_SPIN = 3
GameConfig.KILL_CREDIT_WINDOW = 8

-- DataStore
GameConfig.DATASTORE_NAME = "SYAI_Profile_v1"
GameConfig.AUTOSAVE_INTERVAL = 120

-- Hybrid Layer 2 AI Edge Classifier (Leave URL "" to skip Layer 2 in 0ms and use Layer 3)
GameConfig.AI_ENDPOINT_URL = ""
GameConfig.AI_API_SECRET = ""
GameConfig.AI_TIMEOUT_SECONDS = 2.5

-- Client Performance & VFX Budgets
GameConfig.MAX_CLIENT_DEBRIS = 120
GameConfig.HIGH_LOAD_EVENT_THRESHOLD = 5
GameConfig.HIGH_LOAD_PARTICLE_MULT = 0.6
GameConfig.LOW_VFX_PARTICLE_MULT = 0.25

-- Maps Order & Metadata
GameConfig.MAPS = {
	{
		Id = "ShibuyaNeonDistrict",
		NameEN = "Shibuya Neon District",
		NamePT = "Distrito Neon de Shibuya",
		DescEN = "High-rise Tokyo scramble crossing with climbable neon rooftops and skybridges.",
		DescPT = "Cruzamento neon de Tóquio com arranha-céus escaláveis e passarelas de vidro.",
		AccentColor = Color3.fromRGB(0, 235, 255),
	},
	{
		Id = "TournamentOfRealms",
		NameEN = "Tournament of Realms",
		NamePT = "Torneio dos Reinos",
		DescEN = "Floating cosmic arena over a lethal void with crumbling ring tiles and central obelisk.",
		DescPT = "Arena cósmica flutuante sobre o vazio com blocos quebráveis e obelisco central.",
		AccentColor = Color3.fromRGB(175, 95, 255),
	},
	{
		Id = "HiddenShinobiVillage",
		NameEN = "Hidden Shinobi Village",
		NamePT = "Vila Oculta Shinobi",
		DescEN = "Feudal temple village with multi-tier Pagodas, Torii gates, and carved cliff ledges.",
		DescPT = "Vila feudal com Pagodes de 3 andares, portais Torii e penhasco escalável.",
		AccentColor = Color3.fromRGB(255, 85, 85),
	},
}

return GameConfig
