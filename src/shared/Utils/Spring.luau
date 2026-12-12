--!strict
-- Spring.luau
-- Elastic spring animations & manga UI tween helpers

local TweenService = game:GetService("TweenService")

local Spring = {}
Spring.__index = Spring

export type Spring = typeof(setmetatable({} :: {
	Target: any,
	Position: any,
	Velocity: any,
	Damping: number,
	Frequency: number,
}, Spring))

function Spring.new(initialValue: any, damping: number?, frequency: number?): Spring
	local zero: any = 0
	if typeof(initialValue) == "Vector3" then
		zero = Vector3.zero
	elseif typeof(initialValue) == "Vector2" then
		zero = Vector2.zero
	end
	local self = setmetatable({
		Target = initialValue,
		Position = initialValue,
		Velocity = zero,
		Damping = damping or 0.72,
		Frequency = frequency or 14,
	}, Spring)
	return self
end

function Spring:Step(dt: number): any
	local clamped = math.min(dt, 0.05)
	local f = self.Frequency * 2 * math.pi
	local accel = (self.Target - self.Position) * (f * f) - (self.Velocity * (2 * self.Damping * f))
	self.Velocity = self.Velocity + accel * clamped
	self.Position = self.Position + self.Velocity * clamped
	return self.Position
end

function Spring:SetTarget(newTarget: any)
	self.Target = newTarget
end

function Spring.PulseScale(guiObject: GuiObject, peakScale: number?, duration: number?)
	local uiScale = guiObject:FindFirstChildOfClass("UIScale")
	if not uiScale then
		uiScale = Instance.new("UIScale")
		uiScale.Scale = 1
		uiScale.Parent = guiObject
	end
	uiScale.Scale = peakScale or 1.16
	TweenService:Create(uiScale, TweenInfo.new(duration or 0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
end

function Spring.BindHoverScale(guiObject: GuiObject, hoverScale: number?, pressScale: number?)
	local uiScale = guiObject:FindFirstChildOfClass("UIScale")
	if not uiScale then
		uiScale = Instance.new("UIScale")
		uiScale.Scale = 1
		uiScale.Parent = guiObject
	end
	local h = hoverScale or 1.06
	local p = pressScale or 0.94

	guiObject.MouseEnter:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = h }):Play()
	end)
	guiObject.MouseLeave:Connect(function()
		TweenService:Create(uiScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
	if guiObject:IsA("GuiButton") then
		guiObject.MouseButton1Down:Connect(function()
			TweenService:Create(uiScale, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = p }):Play()
		end)
		guiObject.MouseButton1Up:Connect(function()
			TweenService:Create(uiScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = h }):Play()
		end)
	end
end

return Spring
