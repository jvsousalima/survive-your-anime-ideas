--!strict
-- CameraController.luau
-- Perlin camera shake, FOV bursts, sprint lift & Spectator camera sync

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CameraController = {}

type ShakeItem = {
	Magnitude: number,
	Roughness: number,
	FadeOut: number,
	Elapsed: number,
	Seed: number,
}

local activeShakes: { ShakeItem } = {}
local baseFov = 70
local sprintLift = 0
local kickFovOffset = 0
local spectateTarget: Humanoid? = nil
local localPlayer = Players.LocalPlayer

function CameraController.Shake(magnitude: number, duration: number?, roughness: number?)
	table.insert(activeShakes, {
		Magnitude = magnitude,
		Roughness = roughness or 10,
		FadeOut = duration or 0.45,
		Elapsed = 0,
		Seed = math.random() * 500,
	})
end

function CameraController.KickFOV(boost: number, recoverTime: number?)
	kickFovOffset = boost
	local dur = recoverTime or 0.35
	local startVal = boost
	task.spawn(function()
		local t = 0
		while t < dur do
			t += RunService.RenderStepped:Wait()
			local alpha = math.clamp(t / dur, 0, 1)
			kickFovOffset = startVal * (1 - alpha)
		end
		kickFovOffset = 0
	end)
end

function CameraController.SetSprintFOV(sprinting: boolean)
	local target = if sprinting then 6 else 0
	if sprintLift ~= target then
		sprintLift = target
	end
end

function CameraController.SetSpectateTarget(humanoid: Humanoid?)
	spectateTarget = humanoid
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if humanoid and humanoid.Parent then
		cam.CameraSubject = humanoid
	else
		local char = localPlayer.Character
		local localHum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if localHum then
			cam.CameraSubject = localHum
		end
	end
end

function CameraController.GetSpectateTarget(): Humanoid?
	return spectateTarget
end

function CameraController.Init()
	RunService:BindToRenderStep("SYAI_CameraController", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end

		local desiredFov = baseFov + sprintLift + kickFovOffset
		cam.FieldOfView = cam.FieldOfView + (desiredFov - cam.FieldOfView) * math.min(1, dt * 12)

		if #activeShakes > 0 then
			local offset = Vector3.zero
			for i = #activeShakes, 1, -1 do
				local s = activeShakes[i]
				s.Elapsed += dt
				local alpha = 1 - math.clamp(s.Elapsed / s.FadeOut, 0, 1)
				if alpha <= 0 then
					table.remove(activeShakes, i)
				else
					local t = s.Seed + s.Elapsed * s.Roughness
					local vec = Vector3.new(math.noise(t, 0), math.noise(0, t), math.noise(t, t))
					offset += vec * s.Magnitude * alpha
				end
			end
			if offset.Magnitude > 0.001 then
				cam.CFrame = cam.CFrame * CFrame.new(offset * 0.45) * CFrame.Angles(math.rad(offset.Y * 0.6), math.rad(offset.X * 0.6), 0)
			end
		end
	end)

	localPlayer.CharacterAdded:Connect(function(char)
		if not spectateTarget then
			local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
			local cam = workspace.CurrentCamera
			if hum and cam then
				cam.CameraSubject = hum
			end
		end
	end)
end

return CameraController
