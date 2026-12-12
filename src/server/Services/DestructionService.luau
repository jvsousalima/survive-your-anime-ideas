--!strict
-- DestructionService.luau
-- Modular chunk destruction with clean server removal and client debris FX broadcast

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local DestructionService = {}

export type ChunkVisual = {
	Pos: Vector3,
	Size: Vector3,
	Color: Color3,
	Mat: number,
}

function DestructionService.FractureInRadius(origin: Vector3, radius: number, force: number?, damage: number?): number
	local activeMap = Workspace:FindFirstChild("ActiveMap")
	if not activeMap then
		return 0
	end

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { activeMap }

	local parts = Workspace:GetPartBoundsInRadius(origin, radius, params)
	local dmg = damage or 100
	local blastForce = force or 65
	local brokenCount = 0
	local visuals: { ChunkVisual } = {}

	for _, part in parts do
		if part:IsA("BasePart") and CollectionService:HasTag(part, "Destructible") then
			local hp = (part:GetAttribute("HP") :: number?) or 100
			hp -= dmg
			part:SetAttribute("HP", hp)

			if hp <= 0 then
				brokenCount += 1
				CollectionService:RemoveTag(part, "Destructible")

				if #visuals < 32 then
					table.insert(visuals, {
						Pos = part.Position,
						Size = part.Size,
						Color = part.Color,
						Mat = part.Material.Value,
					})
				end

				for _, ch in part:GetChildren() do
					if ch:IsA("WeldConstraint") or ch:IsA("Weld") then
						ch:Destroy()
					end
				end
				part.CollisionGroup = "Debris"
				part.Anchored = false
				local dir = part.Position - origin
				local push = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 1, 0)
				part.AssemblyLinearVelocity = (push + Vector3.new(0, 0.5, 0)).Unit * blastForce
				part.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), math.random(-6, 6), math.random(-6, 6))
				task.delay(0.45, function()
					if part.Parent then
						part.CanCollide = false
					end
				end)
				Debris:AddItem(part, 1.4)
			end
		end
	end

	if brokenCount > 0 then
		Remotes.Get("DestructionFX"):FireAllClients(origin, radius, blastForce, visuals)
	end

	return brokenCount
end

function DestructionService.Init()
end

return DestructionService
