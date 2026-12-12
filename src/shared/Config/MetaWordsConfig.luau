--!strict
-- MetaWordsConfig.luau
-- Meta slash commands (/isekai, /awaken, /ger, /chaos, /timestop, /double, /senzu)

local MetaWordsConfig = {}

export type MetaCommand = {
	Id: string,
	Command: string,
	Aliases: { string },
	YenCost: number,
	RobuxPrice: number,
	Scope: "Match" | "Round",
	NameEN: string,
	NamePT: string,
	DescEN: string,
	DescPT: string,
	AccentHex: string,
}

MetaWordsConfig.Commands = {
	{
		Id = "isekai",
		Command = "/isekai",
		Aliases = { "/isekai", "/swapmap", "/trocar" },
		YenCost = 600,
		RobuxPrice = 49,
		Scope = "Match" :: "Match",
		NameEN = "/isekai (Hotswap Map)",
		NamePT = "/isekai (Trocar Mapa)",
		DescEN = "Summons Truck-kun transition & hotswaps the active map mid-match!",
		DescPT = "Invoca transição Truck-kun e troca o mapa ativo no meio da partida!",
		AccentHex = "#00E5FF",
	},
	{
		Id = "awaken",
		Command = "/awaken",
		Aliases = { "/awaken", "/biju", "/despertar" },
		YenCost = 450,
		RobuxPrice = 35,
		Scope = "Round" :: "Round",
		NameEN = "/awaken (2x Next Word)",
		NamePT = "/awaken (2x Próxima Palavra)",
		DescEN = "Doubles (2x) the size, destruction radius & intensity of the next word!",
		DescPT = "Dobra (2x) o tamanho, destruição e intensidade da próxima palavra!",
		AccentHex = "#FF9500",
	},
	{
		Id = "ger",
		Command = "/ger",
		Aliases = { "/ger", "/undo", "/zero" },
		YenCost = 500,
		RobuxPrice = 39,
		Scope = "Round" :: "Round",
		NameEN = "/ger (Return to Zero)",
		NamePT = "/ger (Retorno ao Zero)",
		DescEN = "Golden rewind flash cancels & erases the latest active anime event!",
		DescPT = "Flash dourado cancela e apaga o evento ativo mais recente!",
		AccentHex = "#FFD000",
	},
	{
		Id = "chaos",
		Command = "/chaos",
		Aliases = { "/chaos", "/caos", "/eclipse" },
		YenCost = 1500,
		RobuxPrice = 99,
		Scope = "Match" :: "Match",
		NameEN = "/chaos (5x Anime Chaos)",
		NamePT = "/chaos (5x Caos Anime)",
		DescEN = "Unleashes 5 random Epic/Mythic Anime Words over 5 seconds!",
		DescPT = "Libera 5 palavras Épicas/Míticas aleatórias em 5 segundos!",
		AccentHex = "#FF2D75",
	},
	{
		Id = "timestop",
		Command = "/timestop",
		Aliases = { "/timestop", "/freeze", "/parar" },
		YenCost = 550,
		RobuxPrice = 45,
		Scope = "Round" :: "Round",
		NameEN = "/timestop (Freeze Rivals)",
		NamePT = "/timestop (Congelar Rivais)",
		DescEN = "Freezes all other living fighters in place for 5 seconds!",
		DescPT = "Congela todos os outros lutadores vivos por 5 segundos!",
		AccentHex = "#A366FF",
	},
	{
		Id = "double",
		Command = "/double",
		Aliases = { "/double", "/duplo", "/clone" },
		YenCost = 400,
		RobuxPrice = 29,
		Scope = "Round" :: "Round",
		NameEN = "/double (Duplicate Chaos)",
		NamePT = "/double (Duplicar Caos)",
		DescEN = "Duplicates the last triggered anime event immediately!",
		DescPT = "Duplica o último evento de anime imediatamente!",
		AccentHex = "#00FF9D",
	},
	{
		Id = "senzu",
		Command = "/senzu",
		Aliases = { "/senzu", "/heal", "/cura" },
		YenCost = 300,
		RobuxPrice = 19,
		Scope = "Match" :: "Match",
		NameEN = "/senzu (Full Heal)",
		NamePT = "/senzu (Cura Total)",
		DescEN = "Instantly restores HP to 100% and refills Stamina!",
		DescPT = "Restaura 100% de Vida e Stamina instantaneamente!",
		AccentHex = "#44FF66",
	},
} :: { MetaCommand }

function MetaWordsConfig.GetById(id: string): MetaCommand?
	for _, cmd in MetaWordsConfig.Commands do
		if cmd.Id == id then
			return cmd
		end
	end
	return nil
end

function MetaWordsConfig.ResolveAlias(rawText: string): MetaCommand?
	local cleaned = string.lower((string.gsub(rawText, "^%s*(.-)%s*$", "%1")))
	local firstToken = string.match(cleaned, "^(%S+)")
	if not firstToken then
		return nil
	end
	for _, cmd in MetaWordsConfig.Commands do
		for _, alias in cmd.Aliases do
			if firstToken == alias then
				return cmd
			end
		end
	end
	return nil
end

return MetaWordsConfig
