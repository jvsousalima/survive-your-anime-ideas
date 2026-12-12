--!strict
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)

local CameraController = require(script.Parent.CameraController)
local LightingController = require(script.Parent.LightingController)
local SoundController = require(script.Parent.SoundController)

local VFXController = {}

local localPlayer = Players.LocalPlayer
local debrisPool: { BasePart } = {}
local activeEventCount = 0
local lowVfxEnabled = false

function VFXController.SetLowVFX(enabled: boolean)
	lowVfxEnabled = enabled
end

function VFXController.SetActiveEventCount(count: number)
	activeEventCount = math.max(0, count)
end

function VFXController.GetParticleRateMultiplier(): number
	if lowVfxEnabled then return GameConfig.LOW_VFX_PARTICLE_MULT end
	if activeEventCount > GameConfig.HIGH_LOAD_EVENT_THRESHOLD then return GameConfig.HIGH_LOAD_PARTICLE_MULT end
	return 1.0
end

local function spawnPooledDebris(pos: Vector3, size: Vector3, color: Color3, velocity: Vector3)
	if lowVfxEnabled then return end
	if #debrisPool >= GameConfig.MAX_CLIENT_DEBRIS then
		local oldest = table.remove(debrisPool, 1)
		if oldest and oldest.Parent then oldest:Destroy() end
	end
	local chunk = Instance.new("Part")
	chunk.Name = "ClientDebrisChunk"
	chunk.Size = Vector3.new(math.clamp(size.X * 0.35, 1.2, 6), math.clamp(size.Y * 0.35, 1.2, 6), math.clamp(size.Z * 0.35, 1.2, 6))
	chunk.Position = pos + Vector3.new(math.random(-2, 2), math.random(0, 2), math.random(-2, 2))
	chunk.Color = color
	chunk.Material = Enum.Material.Slate
	chunk.CollisionGroup = "Debris"
	chunk.CanCollide = true
	chunk.Anchored = false
	chunk.AssemblyLinearVelocity = velocity
	chunk.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
	chunk.Parent = workspace
	table.insert(debrisPool, chunk)
	task.delay(3.2, function()
		if chunk.Parent then TweenService:Create(chunk, TweenInfo.new(0.8), { Transparency = 1 }):Play() end
	end)
	task.delay(4.0, function()
		local idx = table.find(debrisPool, chunk)
		if idx then table.remove(debrisPool, idx) end
		if chunk.Parent then chunk:Destroy() end
	end)
end

function VFXController.SpawnShockwave(origin: Vector3, maxRadius: number, color: Color3, duration: number?)
	local dur = duration or 0.48
	local diameter = maxRadius * 2
	local ring = Instance.new("Part")
	ring.Name = "AnimeShockwave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.15
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.CFrame = CFrame.new(origin) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, diameter, diameter),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, dur + 0.1)
end

function VFXController.EmitBurst(origin: Vector3, color: Color3, baseCount: number)
	local count = math.max(3, math.floor(baseCount * VFXController.GetParticleRateMultiplier()))
	local host = Instance.new("Part")
	host.Name = "VFXBurst"
	host.Size = Vector3.new(0.5, 0.5, 0.5)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Position = origin
	host.Parent = workspace
	local att = Instance.new("Attachment")
	att.Parent = host
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 0
	pe.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	pe.LightEmission = 0.9
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Speed = NumberRange.new(18, 42)
	pe.Lifetime = NumberRange.new(0.4, 0.85)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	pe.Parent = att
	pe:Emit(count)
	Debris:AddItem(host, 1.5)
end

function VFXController.PlayWordVisuals(payload: any)
	if type(payload) ~= "table" then return end
	if payload.Action == "ClearAll" then
		activeEventCount = 0
		LightingController.ClearDomains()
		return
	elseif payload.Action == "Cancel" then
		activeEventCount = payload.StackCount or math.max(0, activeEventCount - 1)
		if type(payload.WordId) == "string" then LightingController.PopDomain(payload.WordId) end
		SoundController.Play2D("MagicChime", 0.9)
		return
	end
	activeEventCount = payload.StackCount or (activeEventCount + 1)
	local wid = payload.WordId
	local color = if typeof(payload.PrimaryColor) == "Color3" then payload.PrimaryColor else Color3.fromRGB(0, 235, 255)
	if payload.Rarity == "Mythic" or payload.Awakened then
		LightingController.PlayImpactFrame(color)
		CameraController.Shake(1.4, 0.45, 13)
		CameraController.KickFOV(14, 0.35)
		SoundController.Play2D("BassDrop", 0.9)
	else
		CameraController.Shake(0.6, 0.25, 10)
		SoundController.Play2D("Impact", 0.75)
	end
	if wid == "meme_truck" then SoundController.Play2D("Horn", 1.0)
	elseif wid == "jjk_boogie" then SoundController.Play2D("Clap", 1.0)
	elseif wid == "ds_castle" then SoundController.Play2D("Biwa", 1.0)
	elseif wid == "jojo_tbc" then LightingController.PlaySepiaFlash(2.5) end
	if payload.Category == "DOM" and type(wid) == "string" then
		LightingController.PushDomain({
			Id = wid,
			TintColor = color:Lerp(Color3.new(1, 1, 1), 0.55),
			AtmoColor = color:Lerp(Color3.fromRGB(20, 20, 35), 0.65),
			AtmoDensity = 0.34,
		})
	end
end

function VFXController.GetDebrisPoolCount(): number
	return #debrisPool
end

function VFXController.Init()
	Remotes.Get("DestructionFX").OnClientEvent:Connect(function(origin: Vector3, radius: number, force: number, visuals: any)
		SoundController.Play3D("Explosion", origin, 0.65, 0.85, 160)
		VFXController.SpawnShockwave(origin, math.min(radius, 45), Color3.fromRGB(255, 150, 40), 0.45)
		VFXController.EmitBurst(origin, Color3.fromRGB(255, 140, 40), 22)
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp and (hrp.Position - origin).Magnitude < radius * 2.2 then CameraController.Shake(1.1, 0.38, 12) end
		if type(visuals) == "table" then
			local step = if lowVfxEnabled then 999 elseif activeEventCount > 5 then 2 else 1
			for i = 1, #visuals, step do
				local item = visuals[i]
				if type(item) == "table" and typeof(item.Pos) == "Vector3" then
					local dir = item.Pos - origin
					local push = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 1, 0)
					spawnPooledDebris(item.Pos, item.Size or Vector3.new(4, 4, 4), item.Color or Color3.fromRGB(80, 80, 100), (push + Vector3.new(0, 0.6, 0)).Unit * (force or 60))
				end
			end
		end
	end)
	Remotes.Get("WordTriggered").OnClientEvent:Connect(function(payload)
		VFXController.PlayWordVisuals(payload)
	end)
end

return VFXController
