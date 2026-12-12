--!strict
-- EventOrchestrator.luau
-- Manages infinite anime event stacking, Trove cleanup, /awaken 2x, /ger undo, & Boss damage forwarding

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Utils.Trove)

local CombatService = require(script.Parent.CombatService)
local DataService = require(script.Parent.DataService)
local DestructionService = require(script.Parent.DestructionService)
local WordEngineService = require(script.Parent.WordEngineService)

local EventsFolder = script.Parent.Parent:WaitForChild("Events")
local EventContext = require(EventsFolder.EventContext)
local DisasterEvents = require(EventsFolder.Disasters.DisasterEvents)
local DomainEvents = require(EventsFolder.Domains.DomainEvents)
local SummonEvents = require(EventsFolder.Summons.SummonEvents)
local WeaponEvents = require(EventsFolder.Weapons.WeaponEvents)
local BuffEvents = require(EventsFolder.Buffs.BuffEvents)
local MemeEvents = require(EventsFolder.Memes.MemeEvents)
local ArchetypeRunner = require(EventsFolder.ArchetypeRunner)

local EventOrchestrator = {}

type ActiveHandle = {
	EventId: string,
	WordId: string,
	Resolved: WordEngineService.ResolvedWord,
	Container: Folder,
	Trove: Trove.Trove,
}

local activeStack: { ActiveHandle } = {}
local matchWordHistory: { string } = {}
local lastResolved: WordEngineService.ResolvedWord? = nil
local nextAwakenMultiplier = 1
local eventSerial = 0
local bossDamageCallback: ((number, Player?) -> ())? = nil

local function ensureEventsFolder(): Folder
	local f = Workspace:FindFirstChild("ActiveEvents")
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "ActiveEvents"
	nf.Parent = Workspace
	return nf
end

function EventOrchestrator.SetBossDamageCallback(fn: ((number, Player?) -> ())?)
	bossDamageCallback = fn
end

function EventOrchestrator.SetNextAwaken(mult: number)
	nextAwakenMultiplier = mult
end

function EventOrchestrator.GetActiveCount(): number
	return #activeStack
end

function EventOrchestrator.GetMatchWordHistory(): { string }
	return matchWordHistory
end

function EventOrchestrator.ResetMatchHistory()
	table.clear(matchWordHistory)
end

function EventOrchestrator.GetLastResolved(): WordEngineService.ResolvedWord?
	return lastResolved
end

function EventOrchestrator.TriggerResolvedEvent(writer: Player?, resolved: WordEngineService.ResolvedWord, scaleOverride: number?): string
	eventSerial += 1
	local eventId = "Evt_" .. tostring(eventSerial) .. "_" .. resolved.WordId
	local awakenMult = nextAwakenMultiplier
	nextAwakenMultiplier = 1
	local finalScale = (scaleOverride or resolved.Scale) * awakenMult

	local rootFolder = ensureEventsFolder()
	local container = Instance.new("Folder")
	container.Name = eventId
	container.Parent = rootFolder

	local trove = Trove.new()
	local handle: ActiveHandle = {
		EventId = eventId,
		WordId = resolved.WordId,
		Resolved = resolved,
		Container = container,
		Trove = trove,
	}
	table.insert(activeStack, handle)
	lastResolved = resolved

	if string.sub(resolved.WordId, 1, 5) ~= "proc_" then
		if not table.find(matchWordHistory, resolved.WordId) then
			table.insert(matchWordHistory, resolved.WordId)
		end
		if writer then
			local isNew = DataService.RecordWordWritten(writer, resolved.WordId)
			if isNew then
				Remotes.Get("NotificationToast"):FireClient(
					writer,
					"GRIMOIRE ENTRY UNLOCKED: " .. resolved.TitleEN,
					"ENTRADA NO GRIMÓRIO: " .. resolved.TitlePT,
					"#00E5FF"
				)
			end
		end
	end

	local ctx: EventContext.Context = {
		EventId = eventId,
		WordId = resolved.WordId,
		TitleEN = resolved.TitleEN,
		TitlePT = resolved.TitlePT,
		Category = resolved.Category,
		Rarity = resolved.Rarity,
		PrimaryColor = resolved.PrimaryColor,
		SecondaryColor = resolved.SecondaryColor,
		Scale = finalScale,
		Speed = resolved.Speed,
		Destructive = resolved.Destructive,
		Writer = writer,
		Container = container,
		Trove = trove,
		Archetype = resolved.Archetype,
		GetLivingPlayers = function(): { Player }
			local out: { Player } = {}
			for _, p in Players:GetPlayers() do
				if not CombatService.IsGhost(p) then
					local char = p.Character
					local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if hum and hum.Health > 0 and hrp and hrp.Position.Y < 250 then
						table.insert(out, p)
					end
				end
			end
			return out
		end,
		DamageInRadius = function(origin: Vector3, radius: number, dmg: number, kbForce: number?, attacker: Player?, ignoreDodge: boolean?)
			for _, p in Players:GetPlayers() do
				local char = p.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp and hrp.Position.Y < 250 and (hrp.Position - origin).Magnitude <= radius then
					local diff = hrp.Position - origin
					local flat = Vector3.new(diff.X, 0.35, diff.Z)
					local dir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 1, 0)
					CombatService.DamagePlayer(p, dmg, attacker, dir * (kbForce or 55), resolved.WordId, ignoreDodge)
				end
			end
		end,
		Fracture = function(origin: Vector3, radius: number, force: number?, dmg: number?): number
			return DestructionService.FractureInRadius(origin, radius, force, dmg)
		end,
		DamageBoss = function(amount: number, attacker: Player?)
			if bossDamageCallback then
				bossDamageCallback(amount, attacker)
			end
		end,
		GetRandomArenaPos = function(yOffset: number?): Vector3
			return Vector3.new(math.random(-85, 85), yOffset or 0, math.random(-85, 85))
		end,
	}

	Remotes.Get("WordTriggered"):FireAllClients({
		EventId = eventId,
		WordId = resolved.WordId,
		WriterName = if writer then writer.Name else "ANIME CHAOS",
		TitleEN = resolved.TitleEN,
		TitlePT = resolved.TitlePT,
		Franchise = resolved.Franchise,
		Category = resolved.Category,
		Rarity = resolved.Rarity,
		PrimaryColor = resolved.PrimaryColor,
		SecondaryColor = resolved.SecondaryColor,
		StackCount = #activeStack,
		Awakened = awakenMult > 1,
	})

	if resolved.Archetype ~= nil then
		ArchetypeRunner.Run(ctx)
	elseif resolved.Category == "DIS" then
		DisasterEvents.Run(ctx)
	elseif resolved.Category == "DOM" then
		DomainEvents.Run(ctx)
	elseif resolved.Category == "SUM" then
		SummonEvents.Run(ctx)
	elseif resolved.Category == "WPN" then
		WeaponEvents.Run(ctx)
	elseif resolved.Category == "BUF" then
		BuffEvents.Run(ctx)
	elseif resolved.Category == "MEM" then
		MemeEvents.Run(ctx)
	end

	return eventId
end

function EventOrchestrator.CancelLatestEvent(): boolean
	local top = table.remove(activeStack)
	if not top then
		return false
	end
	top.Trove:Clean()
	if top.Container.Parent then
		top.Container:Destroy()
	end
	Remotes.Get("WordTriggered"):FireAllClients({
		Action = "Cancel",
		EventId = top.EventId,
		WordId = top.WordId,
		StackCount = #activeStack,
	})
	return true
end

function EventOrchestrator.ClearAllEvents()
	for i = #activeStack, 1, -1 do
		local h = activeStack[i]
		h.Trove:Clean()
		if h.Container.Parent then
			h.Container:Destroy()
		end
	end
	table.clear(activeStack)
	nextAwakenMultiplier = 1
	Workspace.Gravity = 196.2
	for _, p in Players:GetPlayers() do
		p:SetAttribute("SpeedMultiplier", 1)
		p:SetAttribute("MeleeBuff", nil)
		CombatService.SetTimeFrozen(p, false)
	end
	ensureEventsFolder():ClearAllChildren()
	Remotes.Get("WordTriggered"):FireAllClients({
		Action = "ClearAll",
		StackCount = 0,
	})
end

function EventOrchestrator.Init()
	ensureEventsFolder()
end

return EventOrchestrator
