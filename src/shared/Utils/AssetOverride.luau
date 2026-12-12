--!strict
-- AssetOverride.luau
-- Resolves Blender-exported models in ReplicatedStorage.Assets.BlenderModels (from FBX or BlenderModelBlueprints)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlenderModelBlueprints = require(script.Parent.Parent.Data.BlenderModelBlueprints)

local AssetOverride = {}

AssetOverride.KnownKeys = {
	"GiantRobot",
	"GiantTRex",
	"AlienUFO",
	"BattleTank",
	"GiantZombie",
	"GiantShark",
	"ToriiGateShrine",
	"PagodaRoofTier",
	"TruckKun",
	"AnimeKatana",
	"DemonGreatsword",
	"FloatingObelisk",
	"CursedWheel",
	"ColossalCrownMask",
}

local MATERIAL_MAP: { [string]: Enum.Material } = {
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Metal = Enum.Material.Metal,
	Neon = Enum.Material.Neon,
	Glass = Enum.Material.Glass,
}

function AssetOverride.BuildFromBlueprint(key: string): Model?
	local specs = BlenderModelBlueprints[key]
	if not specs then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = key

	local pivot = Instance.new("Part")
	pivot.Name = "OriginPivot"
	pivot.Size = Vector3.new(1, 1, 1)
	pivot.CFrame = CFrame.new(0, 0, 0)
	pivot.Transparency = 1
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.Parent = model
	model.PrimaryPart = pivot

	for _, spec in specs do
		local p = Instance.new("Part")
		p.Name = spec.Name
		if spec.Shape == "Cylinder" then
			p.Shape = Enum.PartType.Cylinder
		elseif spec.Shape == "Ball" then
			p.Shape = Enum.PartType.Ball
		else
			p.Shape = Enum.PartType.Block
		end
		p.Size = Vector3.new(spec.Size[1], spec.Size[2], spec.Size[3])
		local cf = spec.CF
		p.CFrame = CFrame.new(
			cf[1], cf[2], cf[3],
			cf[4], cf[5], cf[6],
			cf[7], cf[8], cf[9],
			cf[10], cf[11], cf[12]
		)
		p.Color = Color3.fromRGB(spec.Color[1], spec.Color[2], spec.Color[3])
		p.Material = MATERIAL_MAP[spec.Mat] or Enum.Material.SmoothPlastic
		if spec.Mat == "Glass" then
			p.Transparency = 0.35
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
	end

	return model
end

function AssetOverride.ScaleModel(inst: Instance, scale: number)
	if math.abs(scale - 1.0) < 0.02 then
		return
	end
	if inst:IsA("Model") then
		pcall(function()
			inst:ScaleTo(scale)
		end)
	elseif inst:IsA("BasePart") then
		inst.Size *= scale
	end
end

function AssetOverride.MaterializeAllToFolder()
	if not RunService:IsServer() and RunService:IsRunning() then
		return
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end
	local blenderFolder = assets:FindFirstChild("BlenderModels")
	if not blenderFolder then
		blenderFolder = Instance.new("Folder")
		blenderFolder.Name = "BlenderModels"
		blenderFolder.Parent = assets
	end

	for _, key in AssetOverride.KnownKeys do
		local existing = blenderFolder:FindFirstChild(key)
		-- Preserve user-imported MeshPart FBX overrides; refresh generated Blueprint Models
		if existing and existing:GetAttribute("GeneratedFromBlenderPy") == true then
			existing:Destroy()
			existing = nil
		end
		if not existing then
			local built = AssetOverride.BuildFromBlueprint(key)
			if built then
				built:SetAttribute("GeneratedFromBlenderPy", true)
				built.Parent = blenderFolder
			end
		end
	end
end

function AssetOverride.GetModel(key: string, buildProceduralFn: (() -> Instance)?): Instance
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local blenderFolder = if assets then assets:FindFirstChild("BlenderModels") else nil
	if blenderFolder then
		local override = blenderFolder:FindFirstChild(key)
		if override then
			return override:Clone()
		end
	end
	local fromBp = AssetOverride.BuildFromBlueprint(key)
	if fromBp then
		return fromBp
	end
	if buildProceduralFn then
		return buildProceduralFn()
	end
	local fallback = Instance.new("Model")
	fallback.Name = key
	return fallback
end

return AssetOverride
