--!strict
-- MonetizationConfig.luau
-- Gamepasses & Developer Products configuration (replace placeholder IDs before publishing)

local MonetizationConfig = {}

-- Set to false when publishing live; in Studio allows instant mock purchases for testing
MonetizationConfig.ALLOW_STUDIO_MOCK_PURCHASES = true

export type ProductEntry = {
	Key: string,
	Kind: "Gamepass" | "DevProduct",
	Id: number,
	RobuxPrice: number,
	NameEN: string,
	NamePT: string,
	DescEN: string,
	DescPT: string,
	BadgeText: string,
	AccentHex: string,
	Order: number,
}

MonetizationConfig.Gamepasses = {
	TWO_WORDS = {
		Key = "TWO_WORDS",
		Kind = "Gamepass" :: "Gamepass",
		Id = 0,
		RobuxPrice = 299,
		NameEN = "2 Words Writer",
		NamePT = "Escritor 2 Palavras",
		DescEN = "Unlock 2 Word Input Slots +3s extra typing time! Trigger double anime chaos.",
		DescPT = "Libere 2 slots de palavra +3s extras! Ative caos duplo de anime.",
		BadgeText = "2X CHAOS",
		AccentHex = "#FF2D75",
		Order = 1,
	},
	VIP = {
		Key = "VIP",
		Kind = "Gamepass" :: "Gamepass",
		Id = 0,
		RobuxPrice = 399,
		NameEN = "VIP Emperor",
		NamePT = "Imperador VIP",
		DescEN = "Permanent 2x Yen Cash, [VIP] golden tag, Golden Emperor Aura & daily bonus Spin.",
		DescPT = "2x Yen permanente, tag dourada [VIP], Aura Imperador Dourado e Giro bônus.",
		BadgeText = "2X YEN",
		AccentHex = "#FFD000",
		Order = 2,
	},
	DOUBLE_VOTE = {
		Key = "DOUBLE_VOTE",
		Kind = "Gamepass" :: "Gamepass",
		Id = 0,
		RobuxPrice = 99,
		NameEN = "2x Map Vote",
		NamePT = "Voto de Mapa 2x",
		DescEN = "Your map votes always count as 2 votes with a golden 2X badge.",
		DescPT = "Seus votos de mapa valem sempre 2 votos com emblema dourado 2X.",
		BadgeText = "2X VOTE",
		AccentHex = "#00E5FF",
		Order = 3,
	},
}

MonetizationConfig.DevProducts = {
	SUMMON_BOSS = {
		Key = "SUMMON_BOSS",
		Kind = "DevProduct" :: "DevProduct",
		Id = 0,
		RobuxPrice = 149,
		NameEN = "Summon Anime Boss",
		NamePT = "Invocar Boss Anime",
		DescEN = "Forces an Anime Boss Raid immediately or on the next round with server banner!",
		DescPT = "Força uma Raid de Boss Anime imediatamente ou na próxima rodada!",
		BadgeText = "BOSS RAID",
		AccentHex = "#FF3B30",
		Order = 4,
	},
	TRIGGER_CHAOS = {
		Key = "TRIGGER_CHAOS",
		Kind = "DevProduct" :: "DevProduct",
		Id = 0,
		RobuxPrice = 99,
		NameEN = "Trigger /chaos",
		NamePT = "Ativar /chaos",
		DescEN = "Unleashes 5 random Epic/Mythic anime words back-to-back right now!",
		DescPT = "Libera 5 palavras Épicas/Míticas de anime em sequência agora!",
		BadgeText = "5X CHAOS",
		AccentHex = "#B84DFF",
		Order = 5,
	},
	FORCE_WRITER = {
		Key = "FORCE_WRITER",
		Kind = "DevProduct" :: "DevProduct",
		Id = 0,
		RobuxPrice = 49,
		NameEN = "Force Next Writer",
		NamePT = "Próximo Escritor",
		DescEN = "Guarantees YOU are selected as the very next Writer!",
		DescPT = "Garante que VOCÊ será escolhido como o próximo Escritor!",
		BadgeText = "NEXT TURN",
		AccentHex = "#00FF9D",
		Order = 6,
	},
	SPIN_PACK_5 = {
		Key = "SPIN_PACK_5",
		Kind = "DevProduct" :: "DevProduct",
		Id = 0,
		RobuxPrice = 79,
		NameEN = "5x Anime Spins",
		NamePT = "Pacote 5 Giros",
		DescEN = "Instantly receive +5 Gacha Spins for Auras, Trails & Passives.",
		DescPT = "Receba +5 Giros instantaneamente para Auras, Rastros e Passivas.",
		BadgeText = "+5 SPINS",
		AccentHex = "#00E5FF",
		Order = 7,
	},
	CASH_PACK_1K = {
		Key = "CASH_PACK_1K",
		Kind = "DevProduct" :: "DevProduct",
		Id = 0,
		RobuxPrice = 59,
		NameEN = "1,500 Yen Pack",
		NamePT = "Pacote 1.500 Yen",
		DescEN = "Instantly receive +1,500 Yen to cast Meta Words & unlock chaos.",
		DescPT = "Receba +1.500 Yen para usar Meta Palavras e ativar o caos.",
		BadgeText = "+1.5K YEN",
		AccentHex = "#FFD000",
		Order = 8,
	},
}

function MonetizationConfig.GetAllOrdered(): { ProductEntry }
	local list: { ProductEntry } = {}
	for _, entry in MonetizationConfig.Gamepasses do
		table.insert(list, entry)
	end
	for _, entry in MonetizationConfig.DevProducts do
		table.insert(list, entry)
	end
	table.sort(list, function(a, b)
		return a.Order < b.Order
	end)
	return list
end

function MonetizationConfig.GetByKey(key: string): ProductEntry?
	if (MonetizationConfig.Gamepasses :: any)[key] then
		return (MonetizationConfig.Gamepasses :: any)[key]
	end
	if (MonetizationConfig.DevProducts :: any)[key] then
		return (MonetizationConfig.DevProducts :: any)[key]
	end
	return nil
end

function MonetizationConfig.GetDevProductById(productId: number): ProductEntry?
	if productId <= 0 then
		return nil
	end
	for _, entry in MonetizationConfig.DevProducts do
		if entry.Id == productId then
			return entry
		end
	end
	return nil
end

return MonetizationConfig
