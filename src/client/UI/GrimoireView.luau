--!strict
-- GrimoireView.luau
-- Searchable/Filterable Bilingual Anime Index (68 words) + Claimable Milestones

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PassivesConfig = require(Shared.Config.PassivesConfig)
local AnimeDictionary = require(Shared.Data.AnimeDictionary)
local Strings = require(Shared.Localization.Strings)
local Remotes = require(Shared.Net.Remotes)

local MovementController = require(script.Parent.Parent.Controllers.MovementController)
local MangaTheme = require(script.Parent.MangaTheme)

local GrimoireView = {}

local panel: Frame? = nil
local titleLbl: TextLabel? = nil
local subLbl: TextLabel? = nil
local searchBox: TextBox? = nil
local gridFrame: ScrollingFrame? = nil
local filterBar: ScrollingFrame? = nil

local currentLang: Strings.Language = "EN"
local currentFilter = "ALL"
local currentSearch = ""
local lastProfile: { [string]: any }? = nil

local function clearChildrenKeepLayout(inst: Instance)
	for _, ch in inst:GetChildren() do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIGridLayout") and not ch:IsA("UIPadding") then
			ch:Destroy()
		end
	end
end

local function isMilestoneReady(m: PassivesConfig.GrimoireMilestone, prof: { [string]: any }): boolean
	if m.CheckType == "TotalDiscovered" then
		local count = 0
		for _, w in AnimeDictionary.Words do
			if prof.Grimoire.Written[w.Id] or prof.Grimoire.Survived[w.Id] then
				count += 1
			end
		end
		return count >= (m.TargetValue :: number)
	elseif m.CheckType == "FranchiseAll" then
		for _, w in AnimeDictionary.Words do
			if w.Franchise == m.TargetValue and not prof.Grimoire.Written[w.Id] and not prof.Grimoire.Survived[w.Id] then
				return false
			end
		end
		return true
	elseif m.CheckType == "BossKills" then
		return (prof.BossKills or 0) >= (m.TargetValue :: number)
	end
	return false
end

local function renderContents()
	if not gridFrame or not filterBar then return end
	clearChildrenKeepLayout(gridFrame)

	local prof = lastProfile
	local written = if prof and type(prof.Grimoire) == "table" then prof.Grimoire.Written or {} else {}
	local survived = if prof and type(prof.Grimoire) == "table" then prof.Grimoire.Survived or {} else {}
	local claimed = if prof and type(prof.Grimoire) == "table" then prof.Grimoire.ClaimedMilestones or {} else {}

	local gridLayout = gridFrame:FindFirstChildOfClass("UIGridLayout")
	if currentFilter == "MILESTONES" then
		if gridLayout then gridLayout.CellSize = UDim2.fromOffset(310, 96) end
		for _, m in PassivesConfig.GrimoireMilestones do
			local card = Instance.new("Frame")
			card.Parent = gridFrame
			local isClaimed = claimed[m.Id] == true
			local ready = prof ~= nil and isMilestoneReady(m, prof)
			MangaTheme.StyleBox(card, if isClaimed then MangaTheme.Green elseif ready then MangaTheme.Gold else MangaTheme.Muted, 2, 8)

			local mName = MangaTheme.MakeLabel(card, "Name", if currentLang == "PT" then m.NamePT else m.NameEN, UDim2.new(1, -110, 0, 24), UDim2.fromOffset(10, 6), Enum.Font.GothamBlack, 14, MangaTheme.Gold)
			mName.TextXAlignment = Enum.TextXAlignment.Left
			local mDesc = MangaTheme.MakeLabel(card, "Desc", if currentLang == "PT" then m.DescPT else m.DescEN, UDim2.new(1, -110, 0, 38), UDim2.fromOffset(10, 30), Enum.Font.Gotham, 11, MangaTheme.White)
			mDesc.TextWrapped = true
			mDesc.TextXAlignment = Enum.TextXAlignment.Left
			local rew = MangaTheme.MakeLabel(card, "Reward", string.format("+%d YEN  •  +%d SPINS", m.RewardCash, m.RewardSpins), UDim2.new(1, -110, 0, 18), UDim2.fromOffset(10, 72), Enum.Font.GothamBold, 11, MangaTheme.Cyan)
			rew.TextXAlignment = Enum.TextXAlignment.Left

			local btnText = if isClaimed then Strings.Get(currentLang, "GRIMOIRE_CLAIMED") else Strings.Get(currentLang, "GRIMOIRE_CLAIM")
			local btnCol = if isClaimed then MangaTheme.Green elseif ready then MangaTheme.Gold else MangaTheme.Muted
			MangaTheme.MakeButton(card, "ClaimBtn", btnText, UDim2.fromOffset(92, 34), UDim2.new(1, -100, 0.5, -17), btnCol, function()
				if ready and not isClaimed then
					Remotes.Get("ClaimGrimoireReward"):FireServer(m.Id)
				end
			end)
		end
	else
		if gridLayout then gridLayout.CellSize = UDim2.fromOffset(204, 112) end
		local q = string.lower(currentSearch)
		for _, w in AnimeDictionary.Words do
			if currentFilter ~= "ALL" and w.Franchise ~= currentFilter then
				continue
			end
			local isW = written[w.Id] == true
			local isS = survived[w.Id] == true
			local unlocked = isW or isS
			local titleText = if unlocked then (if currentLang == "PT" then w.TitlePT else w.TitleEN) else Strings.Get(currentLang, "GRIMOIRE_LOCKED")
			if q ~= "" then
				local hay = string.lower(w.Franchise .. " " .. w.TitleEN .. " " .. w.TitlePT)
				if not string.find(hay, q, 1, true) then
					continue
				end
			end

			local card = Instance.new("Frame")
			card.Parent = gridFrame
			MangaTheme.StyleBox(card, if unlocked then w.PrimaryColor else Color3.fromRGB(70, 75, 95), 2, 8)

			local tLbl = MangaTheme.MakeLabel(card, "Title", titleText, UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 6), Enum.Font.GothamBlack, 13, if unlocked then w.PrimaryColor else MangaTheme.Muted)
			tLbl.TextScaled = true
			local fLbl = MangaTheme.MakeLabel(card, "Franchise", string.upper(w.Franchise .. " • " .. w.Rarity), UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 32), Enum.Font.GothamBold, 10, MangaTheme.Gold)
			local dLbl = MangaTheme.MakeLabel(card, "Desc", if unlocked then (if currentLang == "PT" then w.DescPT else w.DescEN) else Strings.Get(currentLang, "GRIMOIRE_LOCKED_DESC"), UDim2.new(1, -16, 0, 42), UDim2.fromOffset(8, 48), Enum.Font.Gotham, 10, MangaTheme.White)
			dLbl.TextWrapped = true

			local statusStr = ""
			if isW then statusStr ..= "✓ " .. Strings.Get(currentLang, "GRIMOIRE_WRITTEN") .. "  " end
			if isS then statusStr ..= "✓ " .. Strings.Get(currentLang, "GRIMOIRE_SURVIVED") end
			MangaTheme.MakeLabel(card, "Flags", statusStr, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 92), Enum.Font.GothamBlack, 10, MangaTheme.Green)
		end
	end
end

function GrimoireView.SetVisible(visible: boolean)
	if panel then
		panel.Visible = visible
		if visible then
			renderContents()
		end
	end
end

function GrimoireView.IsVisible(): boolean
	return panel ~= nil and panel.Visible
end

function GrimoireView.Refresh(lang: Strings.Language, profile: { [string]: any }?)
	currentLang = lang
	if profile then lastProfile = profile end
	if titleLbl then titleLbl.Text = Strings.Get(lang, "GRIMOIRE_TITLE") end
	if subLbl then subLbl.Text = Strings.Get(lang, "GRIMOIRE_SUB") end
	if searchBox then searchBox.PlaceholderText = Strings.Get(lang, "GRIMOIRE_SEARCH") end
	if panel and panel.Visible then
		renderContents()
	end
end

function GrimoireView.Mount(screenGui: ScreenGui, onClose: () -> ())
	local p = Instance.new("Frame")
	p.Name = "GrimoirePanel"
	p.Size = UDim2.fromOffset(690, 450)
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.5)
	p.Visible = false
	p.ZIndex = 24
	p.Parent = screenGui
	MangaTheme.StyleBox(p, MangaTheme.Cyan, 3, 10)
	p.BackgroundTransparency = 0.03
	panel = p

	titleLbl = MangaTheme.MakeLabel(p, "Title", "ANIME CHAOS GRIMOIRE", UDim2.new(1, -80, 0, 32), UDim2.fromOffset(16, 10), Enum.Font.LuckiestGuy, 24, MangaTheme.Cyan)
	if titleLbl then titleLbl.TextXAlignment = Enum.TextXAlignment.Left end
	subLbl = MangaTheme.MakeLabel(p, "Sub", "", UDim2.new(1, -80, 0, 18), UDim2.fromOffset(16, 42), Enum.Font.GothamBold, 11, MangaTheme.Muted)
	if subLbl then subLbl.TextXAlignment = Enum.TextXAlignment.Left end

	MangaTheme.MakeButton(p, "CloseBtn", "X", UDim2.fromOffset(36, 36), UDim2.new(1, -46, 0, 10), MangaTheme.Red, function()
		GrimoireView.SetVisible(false)
		onClose()
	end)

	local sb = Instance.new("TextBox")
	sb.Name = "SearchBox"
	sb.Size = UDim2.new(1, -32, 0, 30)
	sb.Position = UDim2.fromOffset(16, 66)
	sb.Font = Enum.Font.GothamBold
	sb.TextSize = 13
	sb.TextColor3 = MangaTheme.White
	sb.PlaceholderColor3 = MangaTheme.Muted
	sb.Text = ""
	sb.ClearTextOnFocus = false
	sb.Parent = p
	MangaTheme.StyleBox(sb, MangaTheme.White, 1, 6)
	sb.Focused:Connect(function() MovementController.SetTypingLocked(true) end)
	sb.FocusLost:Connect(function() MovementController.SetTypingLocked(false) end)
	sb:GetPropertyChangedSignal("Text"):Connect(function()
		currentSearch = sb.Text
		if p.Visible then renderContents() end
	end)
	searchBox = sb

	local fb = Instance.new("ScrollingFrame")
	fb.Name = "FilterBar"
	fb.Size = UDim2.new(1, -32, 0, 36)
	fb.Position = UDim2.fromOffset(16, 102)
	fb.BackgroundTransparency = 1
	fb.ScrollBarThickness = 4
	fb.AutomaticCanvasSize = Enum.AutomaticSize.X
	fb.CanvasSize = UDim2.fromScale(0, 0)
	fb.Parent = p
	local fl = Instance.new("UIListLayout")
	fl.FillDirection = Enum.FillDirection.Horizontal
	fl.SortOrder = Enum.SortOrder.LayoutOrder
	fl.Padding = UDim.new(0, 6)
	fl.Parent = fb
	filterBar = fb

	local filters = { "ALL", "MILESTONES" }
	for _, fr in AnimeDictionary.GetFranchises() do
		table.insert(filters, fr)
	end
	for idx, fName in filters do
		local b = MangaTheme.MakeButton(fb, "Filter_" .. fName, string.upper(fName), UDim2.fromOffset(116, 28), nil, if fName == "MILESTONES" then MangaTheme.Gold else MangaTheme.Cyan, function()
			currentFilter = fName
			renderContents()
		end)
		b.LayoutOrder = idx
		b.TextSize = 11
	end

	local gf = Instance.new("ScrollingFrame")
	gf.Name = "GridScroll"
	gf.Size = UDim2.new(1, -32, 1, -156)
	gf.Position = UDim2.fromOffset(16, 144)
	gf.BackgroundTransparency = 1
	gf.ScrollBarThickness = 6
	gf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gf.CanvasSize = UDim2.fromScale(0, 0)
	gf.Parent = p
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(204, 112)
	gl.CellPadding = UDim2.fromOffset(10, 10)
	gl.Parent = gf
	gridFrame = gf
end

return GrimoireView
