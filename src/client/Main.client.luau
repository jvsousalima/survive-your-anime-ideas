--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

local Controllers = script.Parent:WaitForChild("Controllers")
local SoundController = require(Controllers.SoundController)
local CameraController = require(Controllers.CameraController)
local LightingController = require(Controllers.LightingController)
local MovementController = require(Controllers.MovementController)
local VFXController = require(Controllers.VFXController)
local UIController = require(Controllers.UIController)

SoundController.Init()
CameraController.Init()
LightingController.Init()
MovementController.Init()
VFXController.Init()
UIController.Init()

Remotes.Get("PlayerDataSync").OnClientEvent:Connect(function(profile)
	if type(profile) == "table" then
		if type(profile.Equipped) == "table" then
			MovementController.SetPassive(profile.Equipped.Passive)
		end
		if type(profile.Settings) == "table" then
			VFXController.SetLowVFX(profile.Settings.LowVFX == true)
		end
	end
end)

if RunService:IsStudio() then
	local lp = Players.LocalPlayer
	local old = lp:FindFirstChild("__SYAI_ClientInvoke")
	if old then old:Destroy() end
	local clientFn = Instance.new("BindableFunction")
	clientFn.Name = "__SYAI_ClientInvoke"
	clientFn.OnInvoke = function(action: string, ...: any): any
		if action == "Gate1DashCheck" then
			local s0, sMax = MovementController.GetStaminaState()
			local dashed = MovementController.TriggerDash()
			local s1 = MovementController.GetStaminaState()
			task.wait(1.3)
			local s2 = MovementController.GetStaminaState()
			return string.format("Dash=%s | Stamina: %.1f -> %.1f -> %.1f (max %.1f)",
				tostring(dashed), s0, s1, s2, sMax)
		elseif action == "GetDebrisCount" then
			return VFXController.GetDebrisPoolCount()
		elseif action == "Gate5UICheck" then
			local args = { ... }
			local finalView = args[1]
			local st0 = UIController.GetUIState()
			assert(st0.HasGui, "AnimeChaosUI ScreenGui missing")
			local initialLang = st0.Language

			UIController.SetLanguage("EN")
			UIController.OpenPanel("Grimoire")
			task.wait(0.15)
			local stEn = UIController.GetUIState()
			assert(stEn.GrimoireVisible, "Grimoire panel failed to open")
			local grimTitleEN = stEn.GrimoireTitle

			UIController.SetLanguage("PT")
			task.wait(0.2)
			local stPt = UIController.GetUIState()
			local grimTitlePT = stPt.GrimoireTitle
			assert(grimTitleEN ~= grimTitlePT, "Grimoire title did not translate EN->PT: " .. tostring(grimTitleEN) .. " vs " .. tostring(grimTitlePT))

			UIController.OpenPanel("Spins")
			task.wait(0.1)
			local stSpins = UIController.GetUIState()
			assert(stSpins.GachaShopVisible and stSpins.GachaTab == "Spins", "Spins tab failed to open")

			UIController.OpenPanel("Passes")
			task.wait(0.1)
			local stPasses = UIController.GetUIState()
			assert(stPasses.GachaShopVisible and stPasses.GachaTab == "Passes", "Passes tab failed to open")

			UIController.SetLanguage(initialLang)
			task.wait(0.2)

			if finalView == "Grimoire" then
				UIController.OpenPanel("Grimoire")
			elseif finalView == "Passes" or finalView == "Spins" then
				UIController.OpenPanel(finalView)
			elseif finalView == "Close" then
				UIController.CloseAllPanels()
			end

			local stFinal = UIController.GetUIState()
			return string.format(
				"HasGui=%s | Scale=%.2f | GrimEN=%s | GrimPT=%s | Cash=%s | Spins=%s | LangAfter=%s",
				tostring(stFinal.HasGui), stFinal.Scale,
				grimTitleEN, grimTitlePT,
				stFinal.CashText, stFinal.SpinsText,
				stFinal.Language
			)
		end
		return "UNKNOWN_CLIENT_ACTION:" .. tostring(action)
	end
	clientFn.Parent = lp
end

print("[SYAI][Client] Phase 5 UI & Controllers initialized cleanly.")
