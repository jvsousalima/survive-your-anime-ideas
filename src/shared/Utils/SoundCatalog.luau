--!strict
-- SoundCatalog.luau
-- Verified Roblox sound asset IDs for dynamic SFX layering

local SoundCatalog = {}

SoundCatalog.Sounds = {
	Click = "rbxassetid://6895079853",
	Hover = "rbxassetid://6895079775",
	Pop = "rbxassetid://9119713951",
	Coin = "rbxassetid://131323304",
	Success = "rbxassetid://4590657391",
	LevelUp = "rbxassetid://4590662766",
	Error = "rbxassetid://6895079853",
	Explosion = "rbxassetid://138186576",
	Whoosh = "rbxassetid://12222200",
	MagicChime = "rbxassetid://9119713951",
}

function SoundCatalog.Resolve(keyOrId: string): string
	local mapped = (SoundCatalog.Sounds :: { [string]: string })[keyOrId]
	if mapped then
		return mapped
	end
	if string.find(keyOrId, "rbxassetid://", 1, true) then
		return keyOrId
	end
	return "rbxassetid://" .. keyOrId
end

return SoundCatalog
