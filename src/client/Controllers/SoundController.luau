--!strict
-- SoundController.luau
-- Dynamic 2D & 3D anime SFX layering using verified SoundCatalog IDs

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundCatalog = require(Shared.Utils.SoundCatalog)

local SoundController = {}

local function spawn2D(key: string, volume: number, pitch: number)
	local sfx = Instance.new("Sound")
	sfx.SoundId = SoundCatalog.Resolve(key)
	sfx.Volume = volume
	sfx.PlaybackSpeed = math.clamp(pitch, 0.25, 3.0)
	sfx.Parent = SoundService
	sfx:Play()
	Debris:AddItem(sfx, 4)
end

function SoundController.Play2D(presetOrKey: string, volumeMult: number?)
	local v = volumeMult or 1
	if presetOrKey == "Impact" then
		spawn2D("Explosion", 0.55 * v, 1.35)
		spawn2D("Whoosh", 0.5 * v, 0.75)
	elseif presetOrKey == "BassDrop" then
		spawn2D("Explosion", 0.7 * v, 0.45)
		spawn2D("MagicChime", 0.45 * v, 0.7)
	elseif presetOrKey == "Slash" then
		spawn2D("Whoosh", 0.65 * v, 1.55)
		spawn2D("Click", 0.45 * v, 1.8)
	elseif presetOrKey == "Horn" then
		spawn2D("Error", 0.65 * v, 0.55)
		task.delay(0.16, function()
			spawn2D("Error", 0.65 * v, 0.52)
		end)
	elseif presetOrKey == "Clap" then
		spawn2D("Pop", 0.75 * v, 1.4)
		spawn2D("Click", 0.5 * v, 1.9)
	elseif presetOrKey == "BossRoar" then
		spawn2D("Explosion", 0.7 * v, 0.35)
		spawn2D("LevelUp", 0.55 * v, 0.5)
	elseif presetOrKey == "Biwa" then
		spawn2D("MagicChime", 0.6 * v, 1.25)
		spawn2D("Pop", 0.5 * v, 0.75)
	elseif presetOrKey == "Dash" then
		spawn2D("Whoosh", 0.45 * v, 1.2 + math.random() * 0.15)
	else
		local jitter = (math.random() * 2 - 1) * 0.05
		spawn2D(presetOrKey, 0.5 * v, 1.0 + jitter)
	end
end

function SoundController.Play3D(key: string, position: Vector3, volume: number?, pitch: number?, maxDistance: number?)
	local host = Instance.new("Part")
	host.Name = "SFXHost3D"
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Position = position
	host.Parent = workspace

	local sfx = Instance.new("Sound")
	sfx.SoundId = SoundCatalog.Resolve(key)
	sfx.Volume = volume or 0.6
	sfx.PlaybackSpeed = pitch or (0.95 + math.random() * 0.1)
	sfx.RollOffMaxDistance = maxDistance or 110
	sfx.RollOffMinDistance = 10
	sfx.Parent = host
	sfx:Play()
	Debris:AddItem(host, 4)
end

function SoundController.Init()
end

return SoundController
