--!strict
-- MapService.luau
-- Map cloning, reset, bounce pads, & mid-match /isekai hotswap

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local MapBuilders = require(script.Parent.Parent.Maps.MapBuilders)

local MapService = {}

local currentMapId: string? = nil
local bounceCooldowns: { [Player]: number } = {}

local function ensureActiveMapFolder(): Folder
	local f = Workspace:FindFirstChild("ActiveMap")
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "ActiveMap"
	nf.Parent = Workspace
	return nf
end

local function wireBouncePads(mapModel: Model)
	for _, desc in mapModel:GetDescendants() do
		if desc:IsA("BasePart") then
			local power = desc:GetAttribute("BouncePower")
			if type(power) == "number" then
				desc.Touched:Connect(function(hit: BasePart)
					local char = hit.Parent
					if not char then
						return
					end
					local player = Players:GetPlayerFromCharacter(char)
					if not player then
						return
					end
					local now = os.clock()
					if (now - (bounceCooldowns[player] or 0)) < 0.7 then
						return
					end
					bounceCooldowns[player] = now
					local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if hrp then
						local att = hrp:FindFirstChildOfClass("Attachment")
						if not att then
							local created = Instance.new("Attachment")
							created.Parent = hrp
							att = created
						end
						local lv = Instance.new("LinearVelocity")
						lv.Attachment0 = att :: Attachment
						lv.MaxForce = 90000
						lv.VectorVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, power, hrp.AssemblyLinearVelocity.Z)
						lv.Parent = hrp
						Debris:AddItem(lv, 0.25)
					end
				end)
			end
		end
	end
end

function MapService.GetAvailableMaps(): { typeof(GameConfig.MAPS[1]) }
	return GameConfig.MAPS
end

function MapService.GetCurrentMapId(): string?
	return currentMapId
end

function MapService.ClearMap()
	local active = ensureActiveMapFolder()
	active:ClearAllChildren()
	currentMapId = nil
end

function MapService.LoadMap(mapId: string): Model?
	local mapsFolder = ServerStorage:FindFirstChild("Maps")
	local template = if mapsFolder then mapsFolder:FindFirstChild(mapId) else nil
	if not template then
		warn("[SYAI][MapService] Missing map template: " .. tostring(mapId))
		return nil
	end
	local active = ensureActiveMapFolder()
	active:ClearAllChildren()

	local clone = template:Clone()
	clone.Parent = active
	currentMapId = mapId
	if clone:IsA("Model") then
		wireBouncePads(clone)
		return clone
	end
	return nil
end

function MapService.GetSpawnPoints(): { Vector3 }
	local active = ensureActiveMapFolder()
	local mapModel = active:FindFirstChildOfClass("Model")
	local points: { Vector3 } = {}
	if mapModel then
		local spFolder = mapModel:FindFirstChild("SpawnPoints")
		if spFolder then
			for _, p in spFolder:GetChildren() do
				if p:IsA("BasePart") then
					table.insert(points, p.Position + Vector3.new(0, 3, 0))
				end
			end
		end
	end
	if #points == 0 then
		table.insert(points, Vector3.new(0, 8, 0))
	end
	return points
end

function MapService.TeleportPlayersToMap(playersList: { Player })
	local points = MapService.GetSpawnPoints()
	for i, player in ipairs(playersList) do
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp then
			local pos = points[((i - 1) % #points) + 1]
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = CFrame.new(pos)
		end
	end
end

function MapService.TeleportPlayerToLobby(player: Player)
	local lobby = Workspace:FindFirstChild("Lobby")
	local spawns: { SpawnLocation } = {}
	if lobby then
		for _, desc in lobby:GetDescendants() do
			if desc:IsA("SpawnLocation") then
				table.insert(spawns, desc)
			end
		end
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
		if #spawns > 0 then
			local sp = spawns[math.random(1, #spawns)]
			hrp.CFrame = sp.CFrame + Vector3.new(0, 4, 0)
		else
			hrp.CFrame = CFrame.new(GameConfig.LOBBY_ORIGIN + Vector3.new(0, 6, 0))
		end
	end
end

function MapService.HotswapMap(activePlayers: { Player }): string?
	local choices: { string } = {}
	for _, entry in GameConfig.MAPS do
		if entry.Id ~= currentMapId then
			table.insert(choices, entry.Id)
		end
	end
	if #choices == 0 then
		return nil
	end
	local nextId = choices[math.random(1, #choices)]
	for _, p in activePlayers do
		local char = p.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp then
			hrp.Anchored = true
		end
	end
	MapService.LoadMap(nextId)
	MapService.TeleportPlayersToMap(activePlayers)
	for _, p in activePlayers do
		local char = p.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp and p:GetAttribute("WriterProtected") ~= true and p:GetAttribute("TimeFrozen") ~= true then
			hrp.Anchored = false
		end
	end
	return nextId
end

function MapService.CountActiveDestructibles(): number
	local active = ensureActiveMapFolder()
	local count = 0
	for _, part in CollectionService:GetTagged("Destructible") do
		if part:IsDescendantOf(active) then
			count += 1
		end
	end
	return count
end

function MapService.Init()
	local mapsFolder = ServerStorage:FindFirstChild("Maps")
	local lobby = Workspace:FindFirstChild("Lobby")
	local needsLobby = not lobby or #lobby:GetChildren() == 0
	local needsMaps = not mapsFolder or #mapsFolder:GetChildren() < #GameConfig.MAPS

	if needsLobby or needsMaps then
		MapBuilders.BuildAll(false)
	end
end

return MapService
