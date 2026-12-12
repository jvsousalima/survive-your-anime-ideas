--!strict
-- UIController.luau
-- Coordinates AnimeChaosUI ScreenGui, responsive UIScale, 7 Manga UI views, EN/PT live switching, & Remotes

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Localization.Strings)
local Remotes = require(Shared.Net.Remotes)

local BossHealthView = require(script.Parent.Parent.UI.BossHealthView)
local GachaShopView = require(script.Parent.Parent.UI.GachaShopView)
local GrimoireView = require(script.Parent.Parent.UI.GrimoireView)
local HUDView = require(script.Parent.Parent.UI.HUDView)
local MapVoteView = require(script.Parent.Parent.UI.MapVoteView)
local SpectateGhostView = require(script.Parent.Parent.UI.SpectateGhostView)
local WordRevealBanner = require(script.Parent.Parent.UI.WordRevealBanner)

local SoundController = require(script.Parent.SoundController)

local UIController = {}

local localPlayer = Players.LocalPlayer
local screenGui: ScreenGui? = nil
local uiScale: UIScale? = nil
local currentLang: Strings.Language = "EN"
local lastProfile: { [string]: any }? = nil
local lastMatchState: { [string]: any } = {
	State = "WAITING_FOR_PLAYERS",
	Timer = 0,
	AliveCount = 0,
	TotalFighters = 0,
	StackCount = 0,
}
local lastVoteCounts: { [string]: number } = {}
local cinemaHidden = false
local lastGachaTab = "Spins"
local initialized = false

local function updateResponsiveScale()
	local scaleObj = uiScale
	if not scaleObj then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		scaleObj.Scale = 1
		return
	end
	local h = cam.ViewportSize.Y
	if h <= 0 then
		scaleObj.Scale = 1
		return
	end
	scaleObj.Scale = math.clamp(h / 900, 0.72, 1.15)
end

local function hookCameraViewport()
	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	end
	updateResponsiveScale()
end

local function refreshAllViews()
	local inMatch = localPlayer:GetAttribute("InMatch") == true
	local ownsDoubleVote = if lastProfile and type(lastProfile.OwnedPasses) == "table"
		then lastProfile.OwnedPasses.DOUBLE_VOTE == true
		else false

	HUDView.RefreshTexts(currentLang, lastProfile, lastMatchState)
	WordRevealBanner.RefreshTexts(currentLang)
	if lastProfile and type(lastProfile.Equipped) == "table" then
		WordRevealBanner.ApplySkin(lastProfile.Equipped.Skin)
	end
	MapVoteView.Refresh(currentLang, lastVoteCounts, ownsDoubleVote)
	MapVoteView.SetVisible(not cinemaHidden and lastMatchState.State == "MAP_VOTING")
	GrimoireView.Refresh(currentLang, lastProfile)
	GachaShopView.Refresh(currentLang, lastProfile)
	BossHealthView.Refresh(currentLang, nil)
	SpectateGhostView.Refresh(currentLang, inMatch)
end

function UIController.CloseAllPanels()
	GrimoireView.SetVisible(false)
	GachaShopView.SetVisible(false)
end

function UIController.OpenPanel(panelOrTab: string)
	if cinemaHidden then
		return
	end
	if panelOrTab == "Grimoire" then
		GachaShopView.SetVisible(false)
		GrimoireView.Refresh(currentLang, lastProfile)
		GrimoireView.SetVisible(true)
		return
	end

	local tabMap: { [string]: string } = {
		GachaShop = "Spins",
		Spins = "Spins",
		Loadout = "Loadout",
		Meta = "Meta",
		Shop = "Passes",
		Passes = "Passes",
	}
	local targetTab = tabMap[panelOrTab] or "Spins"
	lastGachaTab = targetTab
	GrimoireView.SetVisible(false)
	GachaShopView.Refresh(currentLang, lastProfile)
	GachaShopView.SetVisible(true, targetTab)
end

local function handleRailToggle(panelKey: string)
	if panelKey == "Grimoire" then
		if GrimoireView.IsVisible() then
			GrimoireView.SetVisible(false)
		else
			UIController.OpenPanel("Grimoire")
		end
		return
	end

	local mappedTab = if panelKey == "Shop" then "Passes" else panelKey
	if GachaShopView.IsVisible() and lastGachaTab == mappedTab then
		GachaShopView.SetVisible(false)
	else
		UIController.OpenPanel(mappedTab)
	end
end

function UIController.SetLanguage(lang: Strings.Language)
	if lang ~= "EN" and lang ~= "PT" then
		return
	end
	currentLang = lang
	refreshAllViews()
	Remotes.Get("UpdateSetting"):FireServer("Language", lang)
end

function UIController.ToggleLanguage(): Strings.Language
	local nextLang: Strings.Language = if currentLang == "EN" then "PT" else "EN"
	UIController.SetLanguage(nextLang)
	return nextLang
end

function UIController.GetLanguage(): Strings.Language
	return currentLang
end

function UIController.GetUIState(): { [string]: any }
	local gui = screenGui
	local grimoireTitle = ""
	local shopTitle = ""
	local cashText = ""
	local spinsText = ""
	local langText = ""
	local grimoireVisible = GrimoireView.IsVisible()
	local gachaVisible = GachaShopView.IsVisible()
	local mapVoteVisible = false
	local bossBarVisible = false

	if gui then
		local grim = gui:FindFirstChild("GrimoirePanel")
		local gTitle = if grim then grim:FindFirstChild("Title") :: TextLabel? else nil
		if gTitle then
			grimoireTitle = gTitle.Text
		end

		local shop = gui:FindFirstChild("GachaShopPanel")
		local sTitle = if shop then shop:FindFirstChild("Title") :: TextLabel? else nil
		if sTitle then
			shopTitle = sTitle.Text
		end

		local mv = gui:FindFirstChild("MapVotePanel") :: GuiObject?
		if mv then
			mapVoteVisible = mv.Visible
		end

		local bb = gui:FindFirstChild("BossHealthBar") :: GuiObject?
		if bb then
			bossBarVisible = bb.Visible
		end

		local hud = gui:FindFirstChild("HUDRoot")
		if hud then
			local stats = hud:FindFirstChild("StatsPanel")
			local cash = if stats then stats:FindFirstChild("CashLbl") :: TextLabel? else nil
			local spins = if stats then stats:FindFirstChild("SpinsLbl") :: TextLabel? else nil
			if cash then cashText = cash.Text end
			if spins then spinsText = spins.Text end

			local rail = hud:FindFirstChild("LeftRail")
			local lBtn = if rail then rail:FindFirstChild("BtnLang") :: TextButton? else nil
			if lBtn then langText = lBtn.Text end
		end
	end

	return {
		HasGui = gui ~= nil,
		Scale = if uiScale then uiScale.Scale else 1,
		Language = currentLang,
		GrimoireVisible = grimoireVisible,
		GachaShopVisible = gachaVisible,
		GachaTab = lastGachaTab,
		MapVoteVisible = mapVoteVisible,
		BossBarVisible = bossBarVisible,
		GrimoireTitle = grimoireTitle,
		ShopTitle = shopTitle,
		CashText = cashText,
		SpinsText = spinsText,
		LangButtonText = langText,
	}
end

function UIController.Init()
	if initialized then
		return
	end
	initialized = true

	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local existing = playerGui:FindFirstChild("AnimeChaosUI")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "AnimeChaosUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	screenGui = gui

	local sc = Instance.new("UIScale")
	sc.Name = "ResponsiveScale"
	sc.Parent = gui
	uiScale = sc

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCameraViewport)
	hookCameraViewport()

	local initialLangAttr = localPlayer:GetAttribute("Language")
	if initialLangAttr == "PT" or initialLangAttr == "EN" then
		currentLang = initialLangAttr
	end

	HUDView.Mount(gui, {
		OnTogglePanel = handleRailToggle,
		OnToggleLang = function()
			UIController.ToggleLanguage()
		end,
		OnToggleLowVFX = function()
			local cur = lastProfile ~= nil and type(lastProfile.Settings) == "table" and lastProfile.Settings.LowVFX == true
			Remotes.Get("UpdateSetting"):FireServer("LowVFX", not cur)
		end,
		OnToggleAFK = function()
			local cur = lastProfile ~= nil and type(lastProfile.Settings) == "table" and lastProfile.Settings.AFK == true
			Remotes.Get("UpdateSetting"):FireServer("AFK", not cur)
		end,
	})
	BossHealthView.Mount(gui)
	MapVoteView.Mount(gui)
	WordRevealBanner.Mount(gui)
	SpectateGhostView.Mount(gui, function(hidden: boolean)
		cinemaHidden = hidden
		HUDView.SetVisible(not hidden)
		if hidden then
			UIController.CloseAllPanels()
			MapVoteView.SetVisible(false)
		else
			refreshAllViews()
		end
	end)
	GrimoireView.Mount(gui, function() end)
	GachaShopView.Mount(gui, function() end)

	Remotes.Get("PlayerDataSync").OnClientEvent:Connect(function(profile)
		if type(profile) == "table" then
			lastProfile = profile
			if type(profile.Settings) == "table" and (profile.Settings.Language == "PT" or profile.Settings.Language == "EN") then
				currentLang = profile.Settings.Language
			end
			refreshAllViews()
		end
	end)

	Remotes.Get("MatchStateChanged").OnClientEvent:Connect(function(state)
		if type(state) == "table" then
			lastMatchState = state
			refreshAllViews()
		end
	end)

	Remotes.Get("VoteCountsUpdated").OnClientEvent:Connect(function(counts)
		if type(counts) == "table" then
			lastVoteCounts = counts
			local ownsDoubleVote = if lastProfile and type(lastProfile.OwnedPasses) == "table"
				then lastProfile.OwnedPasses.DOUBLE_VOTE == true
				else false
			MapVoteView.Refresh(currentLang, counts, ownsDoubleVote)
		end
	end)

	Remotes.Get("NotificationToast").OnClientEvent:Connect(function(enText, ptText, colorHex)
		local msg = if currentLang == "PT" then tostring(ptText or enText or "") else tostring(enText or ptText or "")
		HUDView.ShowToast(msg, if type(colorHex) == "string" then colorHex else nil)
	end)

	Remotes.Get("GhostTrollFX").OnClientEvent:Connect(function(kind, sourceName, pos)
		if kind == "Jumpscare" then
			HUDView.ShowJumpscare(tostring(sourceName or "GHOST"))
			SoundController.Play2D("Error", 0.6)
		elseif kind == "WindGust" and typeof(pos) == "Vector3" then
			SoundController.Play3D("Whoosh", pos, 0.7, 1.15, 110)
		end
	end)

	Remotes.Get("WordTriggered").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and not payload.Action then
			if payload.WordId == "meme_truck" then
				HUDView.ShowIsekaiPopup()
			end
		end
	end)

	Remotes.Get("CosmeticSync").OnClientEvent:Connect(function(kind, val)
		if kind == "OpenPanel" and type(val) == "string" then
			UIController.OpenPanel(val)
		end
	end)

	localPlayer:GetAttributeChangedSignal("InMatch"):Connect(refreshAllViews)
	localPlayer:GetAttributeChangedSignal("QueuePriority"):Connect(refreshAllViews)

	refreshAllViews()
	Remotes.Get("RequestProfileSync"):FireServer()
end

return UIController
