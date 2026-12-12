--!strict
-- BossHealthView.luau
-- Dramatic Top Boss Health Bar & Phase Banner

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Localization.Strings)
local Remotes = require(Shared.Net.Remotes)

local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local MangaTheme = require(script.Parent.MangaTheme)

local BossHealthView = {}

local barFrame: Frame? = nil
local nameLbl: TextLabel? = nil
local phaseLbl: TextLabel? = nil
local hpFill: Frame? = nil
local hpText: TextLabel? = nil
local currentLang: Strings.Language = "EN"
local lastState: { [string]: any }? = nil

function BossHealthView.Refresh(lang: Strings.Language, state: { [string]: any }?)
	currentLang = lang
	if state then lastState = state end
	local st = lastState
	if not barFrame or not nameLbl or not phaseLbl or not hpFill or not hpText then return end
	if not st or not st.Active then
		barFrame.Visible = false
		return
	end
	barFrame.Visible = true
	nameLbl.Text = if lang == "PT" then tostring(st.NamePT or "") else tostring(st.NameEN or "")
	phaseLbl.Text = if (st.Phase or 1) >= 2 then Strings.Get(lang, "BOSS_PHASE_2") else "PHASE 1"
	local maxHp = math.max(1, st.MaxHP or 1)
	local hp = math.clamp(st.HP or 0, 0, maxHp)
	TweenService:Create(hpFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(hp / maxHp, 1) }):Play()
	hpText.Text = Strings.Get(lang, "BOSS_HP_LABEL", { hp = hp, max = maxHp })
end

function BossHealthView.Mount(screenGui: ScreenGui)
	local f = Instance.new("Frame")
	f.Name = "BossHealthBar"
	f.Size = UDim2.fromOffset(480, 56)
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, 74)
	f.Visible = false
	f.ZIndex = 15
	f.Parent = screenGui
	MangaTheme.StyleBox(f, MangaTheme.Red, 2, 8)
	barFrame = f

	nameLbl = MangaTheme.MakeLabel(f, "BossName", "THE CURSED KING", UDim2.new(0.68, 0, 0, 22), UDim2.fromOffset(10, 4), Enum.Font.LuckiestGuy, 16, MangaTheme.Gold)
	if nameLbl then nameLbl.TextXAlignment = Enum.TextXAlignment.Left end
	phaseLbl = MangaTheme.MakeLabel(f, "BossPhase", "PHASE 1", UDim2.new(0.3, 0, 0, 22), UDim2.new(0.68, 0, 0, 4), Enum.Font.GothamBlack, 12, MangaTheme.Red)
	if phaseLbl then phaseLbl.TextXAlignment = Enum.TextXAlignment.Right end

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -20, 0, 20)
	track.Position = UDim2.fromOffset(10, 28)
	track.BackgroundColor3 = Color3.fromRGB(35, 12, 16)
	track.BorderSizePixel = 0
	track.Parent = f

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = MangaTheme.Red
	fill.BorderSizePixel = 0
	fill.Parent = track
	hpFill = fill

	hpText = MangaTheme.MakeLabel(track, "BossHPText", "BOSS HP", UDim2.fromScale(1, 1), nil, Enum.Font.GothamBlack, 12, MangaTheme.White)

	local wasActive = false
	Remotes.Get("BossStateUpdated").OnClientEvent:Connect(function(state)
		if type(state) == "table" then
			if state.Active and not wasActive then
				SoundController.Play2D("BossRoar", 0.9)
			end
			wasActive = state.Active == true
			BossHealthView.Refresh(currentLang, state)
		end
	end)
end

return BossHealthView
