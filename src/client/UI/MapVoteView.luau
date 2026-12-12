--!strict
-- MapVoteView.luau
-- 3 Map Vote Cards with live vote tallies & 2X Map Vote badge

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Strings = require(Shared.Localization.Strings)
local Remotes = require(Shared.Net.Remotes)

local MangaTheme = require(script.Parent.MangaTheme)

local MapVoteView = {}

local panel: Frame? = nil
local titleLbl: TextLabel? = nil
local subLbl: TextLabel? = nil
local cards: { [string]: { Title: TextLabel, Desc: TextLabel, Votes: TextLabel, Badge2x: TextLabel } } = {}
local currentLang: Strings.Language = "EN"
local lastCounts: { [string]: number } = {}
local hasDoubleVote = false

function MapVoteView.SetVisible(visible: boolean)
	if panel then
		panel.Visible = visible
	end
end

function MapVoteView.Refresh(lang: Strings.Language, counts: { [string]: number }?, ownsDoubleVote: boolean?)
	currentLang = lang
	if counts then lastCounts = counts end
	if ownsDoubleVote ~= nil then hasDoubleVote = ownsDoubleVote end

	if titleLbl then titleLbl.Text = Strings.Get(lang, "MAP_VOTE_TITLE") end
	if subLbl then subLbl.Text = Strings.Get(lang, "MAP_VOTE_SUB") end

	for _, m in GameConfig.MAPS do
		local c = cards[m.Id]
		if c then
			c.Title.Text = string.upper(if lang == "PT" then m.NamePT else m.NameEN)
			c.Desc.Text = if lang == "PT" then m.DescPT else m.DescEN
			c.Votes.Text = Strings.Get(lang, "VOTES_COUNT", { votes = lastCounts[m.Id] or 0 })
			c.Badge2x.Visible = hasDoubleVote
		end
	end
end

function MapVoteView.Mount(screenGui: ScreenGui)
	local p = Instance.new("Frame")
	p.Name = "MapVotePanel"
	p.Size = UDim2.fromOffset(680, 280)
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.45)
	p.Visible = false
	p.ZIndex = 16
	p.Parent = screenGui
	MangaTheme.StyleBox(p, MangaTheme.Cyan, 3, 10)
	panel = p

	titleLbl = MangaTheme.MakeLabel(p, "Title", "CHOOSE THE BATTLEGROUND", UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, 10), Enum.Font.LuckiestGuy, 24, MangaTheme.Cyan)
	subLbl = MangaTheme.MakeLabel(p, "Sub", "2x Map Vote doubles your vote!", UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 42), Enum.Font.GothamBold, 12, MangaTheme.Muted)

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -28, 0, 198)
	row.Position = UDim2.fromOffset(14, 68)
	row.BackgroundTransparency = 1
	row.Parent = p
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 12)
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rl.Parent = row

	for _, m in GameConfig.MAPS do
		local card = Instance.new("Frame")
		card.Name = "Card_" .. m.Id
		card.Size = UDim2.fromOffset(208, 194)
		card.Parent = row
		MangaTheme.StyleBox(card, m.AccentColor, 2, 8)

		local mTitle = MangaTheme.MakeLabel(card, "Name", m.NameEN, UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 8), Enum.Font.GothamBlack, 14, m.AccentColor)
		mTitle.TextWrapped = true
		local mDesc = MangaTheme.MakeLabel(card, "Desc", m.DescEN, UDim2.new(1, -16, 0, 74), UDim2.fromOffset(8, 50), Enum.Font.Gotham, 11, MangaTheme.Muted)
		mDesc.TextWrapped = true
		local mVotes = MangaTheme.MakeLabel(card, "Votes", "0 VOTES", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 126), Enum.Font.GothamBlack, 13, MangaTheme.White)
		local b2x = MangaTheme.MakeLabel(card, "Badge2X", "2X", UDim2.fromOffset(36, 20), UDim2.new(1, -42, 0, 6), Enum.Font.GothamBlack, 11, MangaTheme.Gold)
		b2x.Visible = false

		MangaTheme.MakeButton(card, "VoteBtn", "VOTE", UDim2.new(1, -20, 0, 32), UDim2.new(0, 10, 1, -40), m.AccentColor, function()
			Remotes.Get("CastVote"):FireServer(m.Id)
		end)

		cards[m.Id] = { Title = mTitle, Desc = mDesc, Votes = mVotes, Badge2x = b2x }
	end
end

return MapVoteView
