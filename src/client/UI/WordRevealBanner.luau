--!strict
-- WordRevealBanner.luau
-- Writer Typing Box (with 2 Words pass slot & /meta quick-chips) + Dramatic Word Reveal Banner

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PassivesConfig = require(Shared.Config.PassivesConfig)
local Strings = require(Shared.Localization.Strings)
local Remotes = require(Shared.Net.Remotes)
local Spring = require(Shared.Utils.Spring)

local MovementController = require(script.Parent.Parent.Controllers.MovementController)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local MangaTheme = require(script.Parent.MangaTheme)

local WordRevealBanner = {}

local localPlayer = Players.LocalPlayer
local writerFrame: Frame? = nil
local writerTitleLbl: TextLabel? = nil
local writerSubLbl: TextLabel? = nil
local inputBox1: TextBox? = nil
local inputBox2: TextBox? = nil
local submitBtn: TextButton? = nil
local timerFill: Frame? = nil
local shieldLbl: TextLabel? = nil

local revealBanner: Frame? = nil
local revealPrefixLbl: TextLabel? = nil
local revealTitleLbl: TextLabel? = nil
local revealMetaLbl: TextLabel? = nil
local revealStackLbl: TextLabel? = nil

local currentLang: Strings.Language = "EN"
local twoWordsActive = false
local isPromptOpen = false

function WordRevealBanner.ApplySkin(skinId: string?)
	if not writerFrame then return end
	local item = if skinId then PassivesConfig.FindItemById(skinId) else nil
	local bg = if item then item.PrimaryColor else MangaTheme.Obsidian
	local strokeCol = if item then item.SecondaryColor else MangaTheme.Cyan
	writerFrame.BackgroundColor3 = bg
	local st = writerFrame:FindFirstChildOfClass("UIStroke")
	if st then st.Color = strokeCol end
end

function WordRevealBanner.OpenWriterPrompt(duration: number, hasTwoWords: boolean)
	if not writerFrame or not inputBox1 or not inputBox2 then return end
	twoWordsActive = hasTwoWords
	isPromptOpen = true
	inputBox1.Text = ""
	inputBox2.Text = ""
	inputBox2.Visible = hasTwoWords
	writerFrame.Size = UDim2.fromOffset(480, if hasTwoWords then 265 else 215)
	writerFrame.Visible = true
	Spring.PulseScale(writerFrame, 1.12, 0.25)

	if timerFill then
		timerFill.Size = UDim2.fromScale(1, 1)
		TweenService:Create(timerFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
			Size = UDim2.fromScale(0, 1),
		}):Play()
	end
end

function WordRevealBanner.CloseWriterPrompt()
	isPromptOpen = false
	MovementController.SetTypingLocked(false)
	if writerFrame then
		writerFrame.Visible = false
	end
end

function WordRevealBanner.IsPromptOpen(): boolean
	return isPromptOpen
end

function WordRevealBanner.ShowReveal(payload: { [string]: any })
	if not revealBanner or not revealPrefixLbl or not revealTitleLbl or not revealMetaLbl or not revealStackLbl then
		return
	end
	local color = if typeof(payload.PrimaryColor) == "Color3" then payload.PrimaryColor else MangaTheme.Cyan
	local st = revealBanner:FindFirstChildOfClass("UIStroke")
	if st then st.Color = color end

	revealPrefixLbl.Text = Strings.Get(currentLang, "WROTE_BANNER_PREFIX", { player = tostring(payload.WriterName or "ANIME") })
	revealTitleLbl.Text = if currentLang == "PT" then tostring(payload.TitlePT or "") else tostring(payload.TitleEN or "")
	revealTitleLbl.TextColor3 = color
	local catKey = "CATEGORY_" .. tostring(payload.Category or "DIS")
	revealMetaLbl.Text = string.format("%s  •  %s  •  %s",
		string.upper(tostring(payload.Rarity or "RARE")),
		tostring(payload.Franchise or "ANIME"),
		Strings.Get(currentLang, catKey)
	)
	revealStackLbl.Text = Strings.Get(currentLang, "STACK_BADGE", { index = payload.StackCount or 1 })

	revealBanner.Visible = true
	Spring.PulseScale(revealBanner, 1.2, 0.3)

	local bannerRef = revealBanner
	local stamp = os.clock()
	bannerRef:SetAttribute("LastShown", stamp)
	task.delay(3.4, function()
		if bannerRef.Parent and bannerRef:GetAttribute("LastShown") == stamp then
			bannerRef.Visible = false
		end
	end)
end

function WordRevealBanner.RefreshTexts(lang: Strings.Language)
	currentLang = lang
	if writerTitleLbl then writerTitleLbl.Text = Strings.Get(lang, "WRITER_TITLE") end
	if writerSubLbl then writerSubLbl.Text = Strings.Get(lang, "WRITER_SUBTITLE") end
	if inputBox1 then inputBox1.PlaceholderText = Strings.Get(lang, "WRITER_PLACEHOLDER_1") end
	if inputBox2 then inputBox2.PlaceholderText = Strings.Get(lang, "WRITER_PLACEHOLDER_2") end
	if submitBtn then submitBtn.Text = Strings.Get(lang, "WRITER_SUBMIT") end
	if shieldLbl then shieldLbl.Text = Strings.Get(lang, "WRITER_PROTECTED") end
end

local function submitCurrentWords()
	if not inputBox1 then return end
	local w1 = inputBox1.Text
	if string.gsub(w1, "%s+", "") == "" then return end
	local w2 = if twoWordsActive and inputBox2 then inputBox2.Text else nil
	SoundController.Play2D("Pop", 0.9)
	Remotes.Get("SubmitWord"):FireServer(w1, w2)
	WordRevealBanner.CloseWriterPrompt()
end

function WordRevealBanner.Mount(screenGui: ScreenGui)
	-- 1. Writer Prompt Frame
	local wf = Instance.new("Frame")
	wf.Name = "WriterPromptFrame"
	wf.Size = UDim2.fromOffset(480, 215)
	wf.AnchorPoint = Vector2.new(0.5, 0.5)
	wf.Position = UDim2.fromScale(0.5, 0.48)
	wf.Visible = false
	wf.ZIndex = 20
	wf.Parent = screenGui
	MangaTheme.StyleBox(wf, MangaTheme.Cyan, 3, 10)
	writerFrame = wf

	writerTitleLbl = MangaTheme.MakeLabel(wf, "Title", "YOU ARE THE ANIME WRITER!", UDim2.new(1, -24, 0, 28), UDim2.fromOffset(12, 8), Enum.Font.LuckiestGuy, 22, MangaTheme.Gold)
	writerSubLbl = MangaTheme.MakeLabel(wf, "Sub", "TYPE ANY ANIME IDEA!", UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 36), Enum.Font.GothamBold, 12, MangaTheme.Muted)

	local b1 = Instance.new("TextBox")
	b1.Name = "WordInput1"
	b1.Size = UDim2.new(1, -32, 0, 40)
	b1.Position = UDim2.fromOffset(16, 62)
	b1.Font = Enum.Font.GothamBlack
	b1.TextSize = 16
	b1.TextColor3 = MangaTheme.White
	b1.PlaceholderColor3 = MangaTheme.Muted
	b1.Text = ""
	b1.ClearTextOnFocus = false
	b1.Parent = wf
	MangaTheme.StyleBox(b1, MangaTheme.White, 2, 6)
	b1.Focused:Connect(function() MovementController.SetTypingLocked(true) end)
	b1.FocusLost:Connect(function(enterPressed)
		MovementController.SetTypingLocked(false)
		if enterPressed and not twoWordsActive then
			submitCurrentWords()
		end
	end)
	inputBox1 = b1

	local b2 = Instance.new("TextBox")
	b2.Name = "WordInput2"
	b2.Size = UDim2.new(1, -32, 0, 38)
	b2.Position = UDim2.fromOffset(16, 108)
	b2.Font = Enum.Font.GothamBlack
	b2.TextSize = 15
	b2.TextColor3 = MangaTheme.Gold
	b2.PlaceholderColor3 = MangaTheme.Muted
	b2.Text = ""
	b2.Visible = false
	b2.ClearTextOnFocus = false
	b2.Parent = wf
	MangaTheme.StyleBox(b2, MangaTheme.Gold, 2, 6)
	b2.Focused:Connect(function() MovementController.SetTypingLocked(true) end)
	b2.FocusLost:Connect(function() MovementController.SetTypingLocked(false) end)
	inputBox2 = b2

	-- /meta Quick-Chips row
	local chips = Instance.new("Frame")
	chips.Size = UDim2.new(1, -32, 0, 26)
	chips.Position = UDim2.new(0, 16, 1, -90)
	chips.BackgroundTransparency = 1
	chips.Parent = wf
	local cl = Instance.new("UIListLayout")
	cl.FillDirection = Enum.FillDirection.Horizontal
	cl.Padding = UDim.new(0, 6)
	cl.Parent = chips
	for _, cmd in { "/awaken", "/ger", "/isekai", "/timestop", "/senzu" } do
		local chipBtn = MangaTheme.MakeButton(chips, "Chip_" .. cmd, cmd, UDim2.fromOffset(82, 24), nil, MangaTheme.Purple, function()
			if inputBox1 then
				inputBox1.Text = cmd
			end
		end)
		chipBtn.TextSize = 11
	end

	local btn = MangaTheme.MakeButton(wf, "SubmitBtn", "UNLEASH!", UDim2.new(1, -32, 0, 36), UDim2.new(0, 16, 1, -56), MangaTheme.Green, submitCurrentWords)
	btn.TextSize = 16
	submitBtn = btn

	local barTrack = Instance.new("Frame")
	barTrack.Size = UDim2.new(1, -32, 0, 6)
	barTrack.Position = UDim2.new(0, 16, 1, -14)
	barTrack.BackgroundColor3 = Color3.fromRGB(30, 32, 48)
	barTrack.BorderSizePixel = 0
	barTrack.Parent = wf
	local tf = Instance.new("Frame")
	tf.Size = UDim2.fromScale(1, 1)
	tf.BackgroundColor3 = MangaTheme.Cyan
	tf.BorderSizePixel = 0
	tf.Parent = barTrack
	timerFill = tf

	shieldLbl = MangaTheme.MakeLabel(wf, "ShieldNotice", "WRITER SHIELD ACTIVE!", UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, 4), Enum.Font.GothamBold, 11, MangaTheme.Cyan)

	-- 2. Dramatic Word Reveal Banner
	local rb = Instance.new("Frame")
	rb.Name = "WordRevealBanner"
	rb.Size = UDim2.fromOffset(560, 108)
	rb.AnchorPoint = Vector2.new(0.5, 0)
	rb.Position = UDim2.new(0.5, 0, 0, 76)
	rb.Visible = false
	rb.ZIndex = 18
	rb.Parent = screenGui
	MangaTheme.StyleBox(rb, MangaTheme.Magenta, 3, 10)
	revealBanner = rb

	revealPrefixLbl = MangaTheme.MakeLabel(rb, "Prefix", "PLAYER WROTE:", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 8), Enum.Font.GothamBlack, 13, MangaTheme.White)
	revealTitleLbl = MangaTheme.MakeLabel(rb, "WordTitle", "VOID PURPLE", UDim2.new(1, -24, 0, 44), UDim2.fromOffset(12, 28), Enum.Font.LuckiestGuy, 32, MangaTheme.Cyan)
	if revealTitleLbl then revealTitleLbl.TextScaled = true end
	revealMetaLbl = MangaTheme.MakeLabel(rb, "Meta", "MYTHIC • JJK • DISASTER", UDim2.new(0.7, 0, 0, 22), UDim2.fromOffset(14, 78), Enum.Font.GothamBold, 12, MangaTheme.Gold)
	if revealMetaLbl then revealMetaLbl.TextXAlignment = Enum.TextXAlignment.Left end
	revealStackLbl = MangaTheme.MakeLabel(rb, "Stack", "STACK #1", UDim2.new(0.26, 0, 0, 22), UDim2.new(0.72, 0, 0, 78), Enum.Font.GothamBlack, 12, MangaTheme.Magenta)
	if revealStackLbl then revealStackLbl.TextXAlignment = Enum.TextXAlignment.Right end

	Remotes.Get("WriterSelected").OnClientEvent:Connect(function(writerUid: number, duration: number, twoWords: boolean)
		if writerUid == localPlayer.UserId then
			WordRevealBanner.OpenWriterPrompt(duration or 10, twoWords == true)
		else
			WordRevealBanner.CloseWriterPrompt()
		end
	end)

	Remotes.Get("WordTriggered").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and not payload.Action then
			WordRevealBanner.CloseWriterPrompt()
			WordRevealBanner.ShowReveal(payload)
		end
	end)
end

return WordRevealBanner
