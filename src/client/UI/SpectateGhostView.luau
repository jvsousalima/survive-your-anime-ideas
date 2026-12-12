--!strict
-- SpectateGhostView.luau
-- Spectator camera switcher, Cinema Mode toggle, & Ghost Troll Action Bar

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Localization.Strings)
local Remotes = require(Shared.Net.Remotes)

local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local MovementController = require(script.Parent.Parent.Controllers.MovementController)
local MangaTheme = require(script.Parent.MangaTheme)

local SpectateGhostView = {}

local localPlayer = Players.LocalPlayer
local barFrame: Frame? = nil
local specToggleBtn: TextButton? = nil
local prevBtn: TextButton? = nil
local nextBtn: TextButton? = nil
local targetLbl: TextLabel? = nil
local cinemaBtn: TextButton? = nil
local ghostBtn: TextButton? = nil
local trollJumpBtn: TextButton? = nil
local trollWindBtn: TextButton? = nil
local trollRamenBtn: TextButton? = nil

local currentLang: Strings.Language = "EN"
local spectating = false
local ghostActive = false
local cinemaActive = false
local specIndex = 1
local targets: { { UserId: number, Name: string, HP: number, MaxHP: number } } = {}
local onCinemaToggleCb: ((boolean) -> ())? = nil

local function updateSpectateTarget()
	if not targetLbl then return end
	if not spectating then
		CameraController.SetSpectateTarget(nil)
		targetLbl.Text = ""
		return
	end
	if #targets == 0 then
		CameraController.SetSpectateTarget(nil)
		targetLbl.Text = Strings.Get(currentLang, "SPECTATE_NONE")
		return
	end
	specIndex = ((specIndex - 1) % #targets) + 1
	local t = targets[specIndex]
	targetLbl.Text = Strings.Get(currentLang, "SPECTATE_TARGET", { name = t.Name, hp = t.HP })
	local plr = Players:GetPlayerByUserId(t.UserId)
	local hum = if plr and plr.Character then plr.Character:FindFirstChildOfClass("Humanoid") else nil
	CameraController.SetSpectateTarget(hum)
end

function SpectateGhostView.SetGhostState(enabled: boolean)
	ghostActive = enabled
	MovementController.SetGhostFlight(enabled)
	if ghostBtn then
		ghostBtn.Text = Strings.Get(currentLang, if enabled then "GHOST_MODE_ON" else "GHOST_MODE_OFF")
	end
	if trollJumpBtn then trollJumpBtn.Visible = enabled end
	if trollWindBtn then trollWindBtn.Visible = enabled end
	if trollRamenBtn then trollRamenBtn.Visible = enabled end
end

function SpectateGhostView.Refresh(lang: Strings.Language, inMatch: boolean)
	currentLang = lang
	if barFrame then
		barFrame.Visible = not inMatch
	end
	if inMatch and spectating then
		spectating = false
		CameraController.SetSpectateTarget(nil)
	end
	if specToggleBtn then specToggleBtn.Text = Strings.Get(lang, "SPECTATE_BTN") end
	if prevBtn then prevBtn.Text = Strings.Get(lang, "SPECTATE_PREV") end
	if nextBtn then nextBtn.Text = Strings.Get(lang, "SPECTATE_NEXT") end
	if cinemaBtn then cinemaBtn.Text = Strings.Get(lang, "HIDE_HUD") end
	if ghostBtn then ghostBtn.Text = Strings.Get(lang, if ghostActive then "GHOST_MODE_ON" else "GHOST_MODE_OFF") end
	if trollJumpBtn then trollJumpBtn.Text = Strings.Get(lang, "TROLL_JUMPSCARE") end
	if trollWindBtn then trollWindBtn.Text = Strings.Get(lang, "TROLL_WIND") end
	if trollRamenBtn then trollRamenBtn.Text = Strings.Get(lang, "TROLL_RAMEN") end
	updateSpectateTarget()
end

function SpectateGhostView.Mount(screenGui: ScreenGui, onCinemaToggle: (boolean) -> ())
	onCinemaToggleCb = onCinemaToggle

	local f = Instance.new("Frame")
	f.Name = "SpectateGhostBar"
	f.Size = UDim2.fromOffset(560, 86)
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.new(0.5, 0, 1, -12)
	f.Visible = true
	f.ZIndex = 14
	f.Parent = screenGui
	MangaTheme.StyleBox(f, MangaTheme.Purple, 2, 8)
	barFrame = f

	-- Row 1: Spectate & Mode Toggles
	specToggleBtn = MangaTheme.MakeButton(f, "SpecToggle", "SPECTATE", UDim2.fromOffset(102, 30), UDim2.fromOffset(10, 8), MangaTheme.Cyan, function()
		spectating = not spectating
		updateSpectateTarget()
	end)
	prevBtn = MangaTheme.MakeButton(f, "SpecPrev", "< PREV", UDim2.fromOffset(66, 30), UDim2.fromOffset(118, 8), MangaTheme.White, function()
		spectating = true
		specIndex -= 1
		updateSpectateTarget()
	end)
	nextBtn = MangaTheme.MakeButton(f, "SpecNext", "NEXT >", UDim2.fromOffset(66, 30), UDim2.fromOffset(190, 8), MangaTheme.White, function()
		spectating = true
		specIndex += 1
		updateSpectateTarget()
	end)
	targetLbl = MangaTheme.MakeLabel(f, "TargetLbl", "", UDim2.fromOffset(145, 30), UDim2.fromOffset(262, 8), Enum.Font.GothamBold, 11, MangaTheme.Cyan)

	cinemaBtn = MangaTheme.MakeButton(f, "CinemaBtn", "CINEMA MODE", UDim2.fromOffset(136, 30), UDim2.fromOffset(414, 8), MangaTheme.Muted, function()
		cinemaActive = not cinemaActive
		if onCinemaToggleCb then
			onCinemaToggleCb(cinemaActive)
		end
	end)

	-- Row 2: Ghost Mode & 3 Troll Actions
	ghostBtn = MangaTheme.MakeButton(f, "GhostToggle", "GHOST MODE: OFF", UDim2.fromOffset(142, 32), UDim2.fromOffset(10, 46), MangaTheme.Purple, function()
		Remotes.Get("ToggleGhostMode"):FireServer(not ghostActive)
	end)
	ghostBtn.TextSize = 10

	trollJumpBtn = MangaTheme.MakeButton(f, "TrollJump", "MANGA JUMPSCARE", UDim2.fromOffset(132, 32), UDim2.fromOffset(158, 46), MangaTheme.Magenta, function()
		local t = targets[specIndex]
		Remotes.Get("UseGhostTroll"):FireServer("Jumpscare", if t then t.UserId else nil)
	end)
	trollJumpBtn.TextSize = 10
	trollJumpBtn.Visible = false

	trollWindBtn = MangaTheme.MakeButton(f, "TrollWind", "WIND GUST", UDim2.fromOffset(118, 32), UDim2.fromOffset(296, 46), MangaTheme.Cyan, function()
		local t = targets[specIndex]
		Remotes.Get("UseGhostTroll"):FireServer("WindGust", if t then t.UserId else nil)
	end)
	trollWindBtn.TextSize = 10
	trollWindBtn.Visible = false

	trollRamenBtn = MangaTheme.MakeButton(f, "TrollRamen", "SLIPPERY RAMEN", UDim2.fromOffset(130, 32), UDim2.fromOffset(420, 46), MangaTheme.Gold, function()
		Remotes.Get("UseGhostTroll"):FireServer("SlipperyRamen", nil)
	end)
	trollRamenBtn.TextSize = 10
	trollRamenBtn.Visible = false

	Remotes.Get("SpectateTargetsSync").OnClientEvent:Connect(function(list)
		if type(list) == "table" then
			targets = list
			if spectating then
				updateSpectateTarget()
			end
		end
	end)

	Remotes.Get("CosmeticSync").OnClientEvent:Connect(function(kind, val)
		if kind == "GhostState" and type(val) == "boolean" then
			SpectateGhostView.SetGhostState(val)
		end
	end)

	local _ = localPlayer
end

return SpectateGhostView
