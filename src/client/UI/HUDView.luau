--!strict
-- HUDView.luau
-- Top Status Pill, Bottom-Left HP/Stamina/Currencies, Bottom-Right Dash/Sprint, Left Rail, & Popups

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PassivesConfig = require(Shared.Config.PassivesConfig)
local Strings = require(Shared.Localization.Strings)
local Remotes = require(Shared.Net.Remotes)

local MovementController = require(script.Parent.Parent.Controllers.MovementController)
local MangaTheme = require(script.Parent.MangaTheme)

local HUDView = {}

local localPlayer = Players.LocalPlayer
local root: Frame? = nil
local statusLbl: TextLabel? = nil
local subStatusLbl: TextLabel? = nil
local hpFill: Frame? = nil
local hpText: TextLabel? = nil
local stamFill: Frame? = nil
local stamText: TextLabel? = nil
local passiveLbl: TextLabel? = nil
local cashLbl: TextLabel? = nil
local spinsLbl: TextLabel? = nil
local dashFill: Frame? = nil
local dashBtn: TextButton? = nil
local sprintBtn: TextButton? = nil
local toastHolder: Frame? = nil
local jumpscareLabel: TextLabel? = nil
local systemQuestBox: Frame? = nil
local systemQuestLbl: TextLabel? = nil
local isekaiPopup: Frame? = nil
local isekaiPopupLbl: TextLabel? = nil

local railButtons: { [string]: TextButton } = {}
local currentLang: Strings.Language = "EN"
local lastMatchState: { [string]: any } = { State = "WAITING_FOR_PLAYERS", Timer = 0, AliveCount = 0, TotalFighters = 0, StackCount = 0 }
local lastProfile: { [string]: any }? = nil
local currentVisible = true

local function getPassiveDisplay(passiveId: string?): string
	if not passiveId then
		return Strings.Get(currentLang, "NO_PASSIVE")
	end
	local item = PassivesConfig.FindItemById(passiveId)
	if not item then
		return Strings.Get(currentLang, "NO_PASSIVE")
	end
	return if currentLang == "PT" then item.NamePT else item.NameEN
end

function HUDView.SetVisible(visible: boolean)
	currentVisible = visible
	if root then
		root.Visible = visible
	end
end

function HUDView.ShowToast(text: string, colorHex: string?)
	if not toastHolder then return end
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 36)
	card.Parent = toastHolder
	local col = if colorHex then MangaTheme.FromHex(colorHex) else MangaTheme.Cyan
	MangaTheme.StyleBox(card, col, 2, 6)

	local lbl = MangaTheme.MakeLabel(card, "Msg", text, UDim2.new(1, -12, 1, 0), UDim2.fromOffset(6, 0), Enum.Font.GothamBold, 13, MangaTheme.White)
	lbl.TextWrapped = true
	lbl.TextScaled = false
	task.delay(3.6, function()
		if card.Parent then
			TweenService:Create(card, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
			task.wait(0.26)
			if card.Parent then card:Destroy() end
		end
	end)
end

function HUDView.ShowJumpscare(sourceName: string)
	if not jumpscareLabel then return end
	local words = { "NANI?!", "BAKA!", "MASAKA!", "OH NO!" }
	jumpscareLabel.Text = words[math.random(1, #words)] .. "\n(" .. sourceName .. ")"
	jumpscareLabel.Visible = true
	task.delay(1.5, function()
		if jumpscareLabel then
			jumpscareLabel.Visible = false
		end
	end)
end

function HUDView.ShowSystemQuest(duration: number)
	if not systemQuestBox or not systemQuestLbl then return end
	systemQuestLbl.Text = if currentLang == "PT"
		then "[SISTEMA] PULE 5 VEZES EM " .. tostring(duration) .. "s OU LEVE RAIO!"
		else "[SYSTEM] JUMP 5 TIMES IN " .. tostring(duration) .. "s OR PENALTY STRIKE!"
	systemQuestBox.Visible = true
	task.delay(duration, function()
		if systemQuestBox then
			systemQuestBox.Visible = false
		end
	end)
end

function HUDView.ShowIsekaiPopup()
	if not isekaiPopup or not isekaiPopupLbl then return end
	isekaiPopupLbl.Text = Strings.Get(currentLang, "ISEKAI_POPUP")
	isekaiPopup.Visible = true
	task.delay(2.2, function()
		if isekaiPopup then
			isekaiPopup.Visible = false
		end
	end)
end

function HUDView.RefreshTexts(lang: Strings.Language, profile: { [string]: any }?, matchState: { [string]: any }?)
	currentLang = lang
	if profile then lastProfile = profile end
	if matchState then lastMatchState = matchState end

	local st = lastMatchState
	if statusLbl and subStatusLbl then
		local state = st.State or "WAITING_FOR_PLAYERS"
		local sec = st.Timer or 0
		if state == "WAITING_FOR_PLAYERS" then
			statusLbl.Text = Strings.Get(lang, "STATE_WAITING")
		elseif state == "MAP_VOTING" then
			statusLbl.Text = Strings.Get(lang, "STATE_MAP_VOTING", { sec = sec })
		elseif state == "MATCH_INTRO" then
			statusLbl.Text = Strings.Get(lang, "STATE_MATCH_INTRO", { sec = sec })
		elseif state == "ACTIVE_ROUND_LOOP" then
			if st.Phase == "Typing" then
				statusLbl.Text = Strings.Get(lang, "STATE_ACTIVE_TYPING", { writer = st.WriterName or "?", sec = sec })
			elseif st.Phase == "Reveal" then
				statusLbl.Text = Strings.Get(lang, "STATE_ACTIVE_REVEAL")
			else
				statusLbl.Text = Strings.Get(lang, "STATE_ACTIVE_SURVIVAL", { sec = sec })
			end
		else
			statusLbl.Text = Strings.Get(lang, "STATE_VICTORY", { sec = sec })
		end

		local aliveStr = Strings.Get(lang, "ALIVE_COUNT", { alive = st.AliveCount or 0, total = st.TotalFighters or 0 })
		local stackStr = Strings.Get(lang, "STACKED_CHAOS", { count = st.StackCount or 0 })
		local prio = (localPlayer:GetAttribute("QueuePriority") :: number?) or 0
		local prioStr = Strings.Get(lang, "LOBBY_WAITING", { prio = prio })
		subStatusLbl.Text = if state == "ACTIVE_ROUND_LOOP" then (aliveStr .. "  |  " .. stackStr) else (aliveStr .. "  |  " .. prioStr)
	end

	local prof = lastProfile
	if prof then
		if cashLbl then
			cashLbl.Text = Strings.Get(lang, "CASH_DISPLAY", { cash = prof.Cash or 0 })
		end
		if spinsLbl then
			spinsLbl.Text = Strings.Get(lang, "SPINS_DISPLAY", { spins = prof.Spins or 0 })
		end
		if passiveLbl and type(prof.Equipped) == "table" then
			passiveLbl.Text = getPassiveDisplay(prof.Equipped.Passive)
		end
		if railButtons.LowVFX then
			local low = type(prof.Settings) == "table" and prof.Settings.LowVFX == true
			railButtons.LowVFX.Text = Strings.Get(lang, if low then "BTN_LOW_VFX_ON" else "BTN_LOW_VFX_OFF")
		end
		if railButtons.AFK then
			local afk = type(prof.Settings) == "table" and prof.Settings.AFK == true
			railButtons.AFK.Text = Strings.Get(lang, if afk then "BTN_AFK_ON" else "BTN_AFK_OFF")
		end
	end

	if railButtons.Grimoire then railButtons.Grimoire.Text = Strings.Get(lang, "BTN_GRIMOIRE") end
	if railButtons.Spins then railButtons.Spins.Text = Strings.Get(lang, "BTN_SPINS") end
	if railButtons.Shop then railButtons.Shop.Text = Strings.Get(lang, "BTN_SHOP") end
	if railButtons.Meta then railButtons.Meta.Text = Strings.Get(lang, "BTN_META") end
	if railButtons.Lang then railButtons.Lang.Text = Strings.Get(lang, "BTN_LANG") end
	if dashBtn then dashBtn.Text = Strings.Get(lang, "DASH_BTN") end
	if sprintBtn then sprintBtn.Text = Strings.Get(lang, "SPRINT_BTN") end
end

function HUDView.Mount(screenGui: ScreenGui, callbacks: {
	OnTogglePanel: (string) -> (),
	OnToggleLang: () -> (),
	OnToggleLowVFX: () -> (),
	OnToggleAFK: () -> (),
})
	local container = Instance.new("Frame")
	container.Name = "HUDRoot"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.Visible = currentVisible
	container.Parent = screenGui
	root = container

	-- 1. Top Center Match Status Pill
	local topPill = Instance.new("Frame")
	topPill.Name = "TopStatusPill"
	topPill.Size = UDim2.fromOffset(440, 56)
	topPill.Position = UDim2.new(0.5, -220, 0, 12)
	topPill.Parent = container
	MangaTheme.StyleBox(topPill, MangaTheme.Cyan, 2, 8)
	statusLbl = MangaTheme.MakeLabel(topPill, "MainStatus", "WAITING...", UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 4), Enum.Font.GothamBlack, 16, MangaTheme.White)
	subStatusLbl = MangaTheme.MakeLabel(topPill, "SubStatus", "ALIVE: 0/0", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 32), Enum.Font.GothamBold, 12, MangaTheme.Cyan)

	-- 2. Bottom-Left Stats Panel (HP, Stamina, Passive, Yen/Spins)
	local statsFrame = Instance.new("Frame")
	statsFrame.Name = "StatsPanel"
	statsFrame.Size = UDim2.fromOffset(250, 114)
	statsFrame.Position = UDim2.new(0, 14, 1, -128)
	statsFrame.Parent = container
	MangaTheme.StyleBox(statsFrame, MangaTheme.White, 2, 8)

	local hpTrack = Instance.new("Frame")
	hpTrack.Size = UDim2.fromOffset(226, 20)
	hpTrack.Position = UDim2.fromOffset(12, 10)
	hpTrack.BackgroundColor3 = Color3.fromRGB(35, 18, 24)
	hpTrack.BorderSizePixel = 0
	hpTrack.Parent = statsFrame
	hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = MangaTheme.Red
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpTrack
	hpText = MangaTheme.MakeLabel(hpTrack, "HPText", "HP 100/100", UDim2.fromScale(1, 1), nil, Enum.Font.GothamBlack, 12, MangaTheme.White)

	local stamTrack = Instance.new("Frame")
	stamTrack.Size = UDim2.fromOffset(226, 18)
	stamTrack.Position = UDim2.fromOffset(12, 36)
	stamTrack.BackgroundColor3 = Color3.fromRGB(16, 30, 40)
	stamTrack.BorderSizePixel = 0
	stamTrack.Parent = statsFrame
	stamFill = Instance.new("Frame")
	stamFill.Size = UDim2.fromScale(1, 1)
	stamFill.BackgroundColor3 = MangaTheme.Cyan
	stamFill.BorderSizePixel = 0
	stamFill.Parent = stamTrack
	stamText = MangaTheme.MakeLabel(stamTrack, "StamText", "STAMINA 100%", UDim2.fromScale(1, 1), nil, Enum.Font.GothamBlack, 11, MangaTheme.White)

	passiveLbl = MangaTheme.MakeLabel(statsFrame, "PassiveLbl", "NO PASSIVE", UDim2.fromOffset(226, 20), UDim2.fromOffset(12, 60), Enum.Font.GothamBold, 12, MangaTheme.Gold)
	if passiveLbl then passiveLbl.TextXAlignment = Enum.TextXAlignment.Left end
	cashLbl = MangaTheme.MakeLabel(statsFrame, "CashLbl", "100 YEN", UDim2.fromOffset(110, 22), UDim2.fromOffset(12, 84), Enum.Font.GothamBlack, 13, MangaTheme.Gold)
	if cashLbl then cashLbl.TextXAlignment = Enum.TextXAlignment.Left end
	spinsLbl = MangaTheme.MakeLabel(statsFrame, "SpinsLbl", "2 SPINS", UDim2.fromOffset(110, 22), UDim2.fromOffset(128, 84), Enum.Font.GothamBlack, 13, MangaTheme.Magenta)
	if spinsLbl then spinsLbl.TextXAlignment = Enum.TextXAlignment.Right end

	-- 3. Bottom-Right Action Buttons (Dash & Sprint - Touch + Click)
	local actBox = Instance.new("Frame")
	actBox.Name = "ActionButtons"
	actBox.Size = UDim2.fromOffset(190, 80)
	actBox.Position = UDim2.new(1, -204, 1, -96)
	actBox.BackgroundTransparency = 1
	actBox.Parent = container

	local dBtn = MangaTheme.MakeButton(actBox, "DashButton", "DASH [Q]", UDim2.fromOffset(88, 72), UDim2.fromOffset(0, 4), MangaTheme.Cyan, function()
		MovementController.TriggerDash()
	end)
	dashBtn = dBtn
	local dOverlay = Instance.new("Frame")
	dOverlay.Name = "CooldownFill"
	dOverlay.Size = UDim2.fromScale(1, 0)
	dOverlay.AnchorPoint = Vector2.new(0, 1)
	dOverlay.Position = UDim2.fromScale(0, 1)
	dOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	dOverlay.BackgroundTransparency = 0.45
	dOverlay.BorderSizePixel = 0
	dOverlay.Parent = dBtn
	dashFill = dOverlay

	sprintBtn = MangaTheme.MakeButton(actBox, "SprintButton", "SPRINT", UDim2.fromOffset(88, 72), UDim2.fromOffset(98, 4), MangaTheme.Magenta, function()
		local on = MovementController.ToggleSprintMobile()
		if sprintBtn then
			local st = sprintBtn:FindFirstChildOfClass("UIStroke")
			if st then st.Color = if on then MangaTheme.Green else MangaTheme.Magenta end
		end
	end)

	-- 4. Left Rail Menu
	local rail = Instance.new("Frame")
	rail.Name = "LeftRail"
	rail.Size = UDim2.fromOffset(126, 268)
	rail.Position = UDim2.new(0, 14, 0.5, -134)
	rail.BackgroundTransparency = 1
	rail.Parent = container
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = rail

	railButtons.Grimoire = MangaTheme.MakeButton(rail, "BtnGrimoire", "GRIMOIRE", UDim2.fromOffset(124, 32), nil, MangaTheme.Cyan, function() callbacks.OnTogglePanel("Grimoire") end)
	railButtons.Grimoire.LayoutOrder = 1
	railButtons.Spins = MangaTheme.MakeButton(rail, "BtnSpins", "SPINS & GEAR", UDim2.fromOffset(124, 32), nil, MangaTheme.Magenta, function() callbacks.OnTogglePanel("Spins") end)
	railButtons.Spins.LayoutOrder = 2
	railButtons.Shop = MangaTheme.MakeButton(rail, "BtnShop", "SHOP / PASSES", UDim2.fromOffset(124, 32), nil, MangaTheme.Gold, function() callbacks.OnTogglePanel("Shop") end)
	railButtons.Shop.LayoutOrder = 3
	railButtons.Meta = MangaTheme.MakeButton(rail, "BtnMeta", "META /CMD", UDim2.fromOffset(124, 32), nil, MangaTheme.Purple, function() callbacks.OnTogglePanel("Meta") end)
	railButtons.Meta.LayoutOrder = 4
	railButtons.Lang = MangaTheme.MakeButton(rail, "BtnLang", "LANG: EN", UDim2.fromOffset(124, 30), nil, MangaTheme.White, callbacks.OnToggleLang)
	railButtons.Lang.LayoutOrder = 5
	railButtons.LowVFX = MangaTheme.MakeButton(rail, "BtnLowVFX", "VFX: HIGH", UDim2.fromOffset(124, 30), nil, MangaTheme.Muted, callbacks.OnToggleLowVFX)
	railButtons.LowVFX.LayoutOrder = 6
	railButtons.AFK = MangaTheme.MakeButton(rail, "BtnAFK", "AFK: OFF", UDim2.fromOffset(124, 30), nil, MangaTheme.Muted, callbacks.OnToggleAFK)
	railButtons.AFK.LayoutOrder = 7

	-- 5. Top-Right Notification Toasts
	local toasts = Instance.new("Frame")
	toasts.Name = "ToastHolder"
	toasts.Size = UDim2.fromOffset(300, 220)
	toasts.Position = UDim2.new(1, -314, 0, 14)
	toasts.BackgroundTransparency = 1
	toasts.Parent = container
	local tLayout = Instance.new("UIListLayout")
	tLayout.Padding = UDim.new(0, 6)
	tLayout.Parent = toasts
	toastHolder = toasts

	-- 6. Ghost Jumpscare Corner Sticker
	local js = MangaTheme.MakeLabel(container, "GhostJumpscare", "NANI?!", UDim2.fromOffset(240, 110), UDim2.new(1, -260, 0.25, 0), Enum.Font.LuckiestGuy, 38, MangaTheme.Magenta)
	js.Visible = false
	MangaTheme.StyleBox(js, MangaTheme.White, 3, 10)
	jumpscareLabel = js

	-- 7. System Quest Box (Solo Leveling Penalty)
	local sq = Instance.new("Frame")
	sq.Name = "SystemQuestBox"
	sq.Size = UDim2.fromOffset(380, 64)
	sq.Position = UDim2.new(0.5, -190, 0, 140)
	sq.Visible = false
	sq.Parent = container
	MangaTheme.StyleBox(sq, MangaTheme.Cyan, 3, 8)
	systemQuestLbl = MangaTheme.MakeLabel(sq, "Text", "SYSTEM QUEST", UDim2.new(1, -16, 1, 0), UDim2.fromOffset(8, 0), Enum.Font.GothamBlack, 15, MangaTheme.Cyan)
	if systemQuestLbl then systemQuestLbl.TextWrapped = true end
	systemQuestBox = sq

	-- 8. Truck-kun Isekai Popup
	local ik = Instance.new("Frame")
	ik.Name = "IsekaiPopup"
	ik.Size = UDim2.fromOffset(420, 56)
	ik.Position = UDim2.new(0.5, -210, 0.22, 0)
	ik.Visible = false
	ik.Parent = container
	MangaTheme.StyleBox(ik, MangaTheme.Gold, 3, 8)
	isekaiPopupLbl = MangaTheme.MakeLabel(ik, "Text", "REINCARNATED IN ANOTHER WORLD!", UDim2.new(1, -16, 1, 0), UDim2.fromOffset(8, 0), Enum.Font.LuckiestGuy, 20, MangaTheme.Gold)
	isekaiPopup = ik

	-- Live Heartbeat bars updater
	RunService.RenderStepped:Connect(function()
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum and hpFill and hpText then
			local ratio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
			hpFill.Size = UDim2.fromScale(ratio, 1)
			hpText.Text = string.format("%s %d/%d", Strings.Get(currentLang, "HP_LABEL"), math.floor(hum.Health), math.floor(hum.MaxHealth))
		end
		local s, sMax, cdFrac = MovementController.GetStaminaState()
		if stamFill and stamText then
			stamFill.Size = UDim2.fromScale(math.clamp(s / sMax, 0, 1), 1)
			stamText.Text = string.format("%s %d%%", Strings.Get(currentLang, "STAMINA_LABEL"), math.floor((s / sMax) * 100))
		end
		if dashFill then
			dashFill.Size = UDim2.fromScale(1, math.clamp(cdFrac, 0, 1))
		end
	end)

	Remotes.Get("SystemQuestPrompt").OnClientEvent:Connect(function(dur)
		HUDView.ShowSystemQuest(tonumber(dur) or 6)
	end)
end

return HUDView
