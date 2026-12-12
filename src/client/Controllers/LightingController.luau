--!strict
-- LightingController.luau
-- Dark Cinematic base lighting, Domain Expansion stackable overrides, & Manga Impact Frames

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local LightingController = {}

type DomainOverride = {
	Id: string,
	Ambient: Color3?,
	OutdoorAmbient: Color3?,
	ClockTime: number?,
	TintColor: Color3?,
	Saturation: number?,
	Contrast: number?,
	AtmoColor: Color3?,
	AtmoDensity: number?,
}

local BASE = {
	Ambient = Color3.fromRGB(152, 164, 182),
	OutdoorAmbient = Color3.fromRGB(174, 186, 204),
	ClockTime = 14.2,
	TintColor = Color3.fromRGB(255, 255, 255),
	Saturation = 0.16,
	Contrast = 0.08,
	AtmoColor = Color3.fromRGB(185, 222, 255),
	AtmoDensity = 0.12,
}

local overrideStack: { DomainOverride } = {}
local impactPlaying = false

local function getCC(): ColorCorrectionEffect
	local cc = Lighting:FindFirstChild("AnimeCC") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "AnimeCC"
		cc.Parent = Lighting
	end
	return cc :: ColorCorrectionEffect
end

local function getAtmo(): Atmosphere?
	return Lighting:FindFirstChild("AnimeAtmosphere") :: Atmosphere?
end

local function applyCurrentTop(tweenDuration: number?)
	local top = overrideStack[#overrideStack]
	local dur = tweenDuration or 0.6
	local info = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local targetAmbient = if top and top.Ambient then top.Ambient else BASE.Ambient
	local targetOutdoor = if top and top.OutdoorAmbient then top.OutdoorAmbient else BASE.OutdoorAmbient
	local targetClock = if top and top.ClockTime then top.ClockTime else BASE.ClockTime
	local targetTint = if top and top.TintColor then top.TintColor else BASE.TintColor
	local targetSat = if top and top.Saturation then top.Saturation else BASE.Saturation
	local targetContrast = if top and top.Contrast then top.Contrast else BASE.Contrast

	TweenService:Create(Lighting, info, {
		Ambient = targetAmbient,
		OutdoorAmbient = targetOutdoor,
		ClockTime = targetClock,
	}):Play()

	if not impactPlaying then
		local cc = getCC()
		TweenService:Create(cc, info, {
			TintColor = targetTint,
			Saturation = targetSat,
			Contrast = targetContrast,
			Brightness = 0,
		}):Play()
	end

	local atmo = getAtmo()
	if atmo then
		TweenService:Create(atmo, info, {
			Color = if top and top.AtmoColor then top.AtmoColor else BASE.AtmoColor,
			Density = if top and top.AtmoDensity then top.AtmoDensity else BASE.AtmoDensity,
		}):Play()
	end
end

function LightingController.PushDomain(override: DomainOverride)
	for i = #overrideStack, 1, -1 do
		if overrideStack[i].Id == override.Id then
			table.remove(overrideStack, i)
		end
	end
	table.insert(overrideStack, override)
	applyCurrentTop(0.55)
end

function LightingController.PopDomain(id: string)
	for i = #overrideStack, 1, -1 do
		if overrideStack[i].Id == id then
			table.remove(overrideStack, i)
			applyCurrentTop(0.6)
			return
		end
	end
end

function LightingController.ClearDomains()
	table.clear(overrideStack)
	applyCurrentTop(0.4)
end

function LightingController.PlayImpactFrame(flashColor: Color3?)
	if impactPlaying then
		return
	end
	impactPlaying = true
	task.spawn(function()
		local cc = getCC()
		cc.Saturation = -1
		cc.Contrast = 1.8
		cc.Brightness = 0.08
		cc.TintColor = Color3.new(1, 1, 1)
		task.wait(0.06)

		cc.Brightness = -0.35
		cc.Contrast = 2.0
		cc.TintColor = flashColor or Color3.fromRGB(200, 140, 255)
		task.wait(0.05)

		impactPlaying = false
		applyCurrentTop(0.18)
	end)
end

function LightingController.PlaySepiaFlash(duration: number)
	task.spawn(function()
		LightingController.PushDomain({
			Id = "__sepia_tbc",
			TintColor = Color3.fromRGB(235, 198, 145),
			Saturation = -0.55,
			Contrast = 0.35,
		})
		task.wait(duration)
		LightingController.PopDomain("__sepia_tbc")
	end)
end

function LightingController.Init()
	applyCurrentTop(0.1)
end

return LightingController
