--!strict
-- EventContext.luau
-- Shared server-side helpers for anime event spawning, telegraphs, & area damage

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local EventContext = {}

export type Context = {
	EventId: string,
	WordId: string,
	TitleEN: string,
	TitlePT: string,
	Category: string,
	Rarity: string,
	PrimaryColor: Color3,
	SecondaryColor: Color3,
	Scale: number,
	Speed: number,
	Destructive: boolean,
	Writer: Player?,
	Container: Folder,
	Trove: any,
	Archetype: string?,
	CustomSpec: any?,
	GetLivingPlayers: () -> { Player },
	DamageInRadius: (origin: Vector3, radius: number, dmg: number, kbForce: number?, attacker: Player?, ignoreDodge: boolean?) -> (),
	Fracture: (origin: Vector3, radius: number, force: number?, dmg: number?) -> number,
	DamageBoss: (amount: number, attacker: Player?) -> (),
	GetRandomArenaPos: (yOffset: number?) -> Vector3,
}

function EventContext.MakePart(props: {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	Shape: Enum.PartType?,
	CanCollide: boolean?,
	Anchored: boolean?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name or "EventFXPart"
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.Neon
	p.Transparency = props.Transparency or 0
	p.Anchored = if props.Anchored ~= nil then props.Anchored else true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Parent = props.Parent
	return p
end

function EventContext.SpawnTelegraph(parent: Instance, pos: Vector3, radius: number, color: Color3, duration: number): Part
	local disc = EventContext.MakePart({
		Name = "TelegraphDisc",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, radius * 2, radius * 2),
		CFrame = CFrame.new(pos.X, 0.35, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Transparency = 0.55,
		Parent = parent,
	})
	TweenService:Create(disc, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 0.15,
	}):Play()
	Debris:AddItem(disc, duration + 0.05)
	return disc
end

function EventContext.GetArenaPlayers(): { Player }
	local list: { Player } = {}
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hum and hum.Health > 0 and hrp and hrp.Position.Y < 250 then
			table.insert(list, p)
		end
	end
	return list
end

function EventContext.GetPlayerPos(player: Player): Vector3?
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	return if hrp then hrp.Position else nil
end

function EventContext.EnsureArenaAnchor(): Vector3
	local activeMap = Workspace:FindFirstChild("ActiveMap")
	if activeMap then
		local model = activeMap:FindFirstChildOfClass("Model")
		if model and model.PrimaryPart then
			return model.PrimaryPart.Position
		end
	end
	return Vector3.new(0, 0, 0)
end

return EventContext
