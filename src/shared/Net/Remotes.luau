--!strict
-- Remotes.luau
-- Typed RemoteEvent registry under ReplicatedStorage.Remotes

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local EVENT_NAMES = {
	-- Client -> Server
	"SubmitWord",
	"CastVote",
	"UseDash",
	"RequestWeaponAttack",
	"TriggerMetaCommand",
	"SpinGacha",
	"EquipCosmetic",
	"ClaimGrimoireReward",
	"ToggleGhostMode",
	"UseGhostTroll",
	"UpdateSetting",
	"ClaimObbyFinish",
	"RequestMockPurchase",
	"RequestProfileSync",
	"TriggerDebugCommand",

	-- Server -> Client
	"MatchStateChanged",
	"WriterSelected",
	"WordTriggered",
	"BossStateUpdated",
	"DestructionFX",
	"PlayerDataSync",
	"GhostTrollFX",
	"NotificationToast",
	"DashFX",
	"CosmeticSync",
	"SpectateTargetsSync",
	"SystemQuestPrompt",
	"GachaResult",
	"VoteCountsUpdated",
}

local function ensureFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		return existing
	end
	if RunService:IsServer() then
		local folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
		return folder
	end
	return (ReplicatedStorage:WaitForChild("Remotes", 15) :: Folder)
end

local function getOrCreateEvent(folder: Folder, name: string): RemoteEvent
	local found = folder:FindFirstChild(name)
	if found and found:IsA("RemoteEvent") then
		return found
	end
	if RunService:IsServer() then
		local ev = Instance.new("RemoteEvent")
		ev.Name = name
		ev.Parent = folder
		return ev
	end
	return (folder:WaitForChild(name, 15) :: RemoteEvent)
end

local folder = ensureFolder()
local map: { [string]: RemoteEvent } = {}
for _, name in EVENT_NAMES do
	map[name] = getOrCreateEvent(folder, name)
end

function Remotes.Get(name: string): RemoteEvent
	local ev = map[name]
	if ev then
		return ev
	end
	ev = getOrCreateEvent(folder, name)
	map[name] = ev
	return ev
end

return Remotes
