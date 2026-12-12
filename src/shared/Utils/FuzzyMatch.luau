--!strict
-- FuzzyMatch.luau
-- Accent normalization (EN/PT-BR/JP Romaji) & Levenshtein distance matching

local FuzzyMatch = {}

local ACCENT_MAP: { [string]: string } = {
	["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
	["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a",
	["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
	["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
	["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
	["Í"] = "i", ["Ì"] = "i", ["Î"] = "i", ["Ï"] = "i",
	["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
	["Ó"] = "o", ["Ò"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
	["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
	["Ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
	["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n",
}

function FuzzyMatch.Normalize(input: string): string
	local s = input
	for accented, ascii in ACCENT_MAP do
		if string.find(s, accented, 1, true) then
			s = string.gsub(s, accented, ascii)
		end
	end
	s = string.lower(s)
	s = string.gsub(s, "[%p%c]", " ")
	s = string.gsub(s, "%s+", " ")
	s = string.gsub(s, "^%s*(.-)%s*$", "%1")
	return s
end

function FuzzyMatch.Tokenize(normalized: string): { string }
	local tokens: { string } = {}
	for tok in string.gmatch(normalized, "%S+") do
		table.insert(tokens, tok)
	end
	return tokens
end

function FuzzyMatch.Levenshtein(a: string, b: string): number
	local lenA = #a
	local lenB = #b
	if lenA == 0 then
		return lenB
	end
	if lenB == 0 then
		return lenA
	end
	if math.abs(lenA - lenB) > 4 then
		return math.abs(lenA - lenB)
	end

	local prev: { number } = table.create(lenB + 1, 0)
	local curr: { number } = table.create(lenB + 1, 0)

	for j = 0, lenB do
		prev[j + 1] = j
	end

	for i = 1, lenA do
		curr[1] = i
		local ca = string.byte(a, i)
		for j = 1, lenB do
			local cb = string.byte(b, j)
			local cost = if ca == cb then 0 else 1
			local del = prev[j + 1] + 1
			local ins = curr[j] + 1
			local sub = prev[j] + cost
			local m = if del < ins then del else ins
			if sub < m then
				m = sub
			end
			curr[j + 1] = m
		end
		for j = 1, lenB + 1 do
			prev[j] = curr[j]
		end
	end

	return prev[lenB + 1]
end

return FuzzyMatch
