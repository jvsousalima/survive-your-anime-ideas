--!strict
-- GachaShopView.luau
-- 4-Tab Manga Panel: Spins Shrine, Cosmetics/Passives Loadout, Meta Words, & Robux/Mock Shop

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MetaWordsConfig = require(Shared.Config.MetaWordsConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local PassivesConfig = require(Shared.Config.PassivesConfig)
local Strings = require(Shared.Localization.Strings)
local Remotes = require(Shared.Net.Remotes)
local Spring = require(Shared.Utils.Spring)

local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local MangaTheme = require(script.Parent.MangaTheme)

local GachaShopView = {}

local localPlayer = Players.LocalPlayer
local panel: Frame? = nil
local titleLbl: TextLabel? = nil
local contentScroll: ScrollingFrame? = nil
local rollShowcase: Frame? = nil
local rollResultLbl: TextLabel? = nil

local currentLang: Strings.Language = "EN"
local currentTab = "Spins"
local lastProfile: { [string]: any }? = nil

local function clearContent()
	if not contentScroll then return end
	if rollShowcase and rollShowcase.Parent == contentScroll then
		rollShowcase.Parent = nil
	end
	for _, ch in contentScroll:GetChildren() do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIGridLayout") then
			ch:Destroy()
		end
	end
end

local function hasOwnedItem(prof: { [string]: any }, slot: string, id: string): boolean
	local inv = prof.Inventory
	if not inv then return false end
	local map: { [string]: { string }? } = {
		Aura = inv.Auras,
		Trail = inv.Trails,
		Skin = inv.Skins,
		KillVFX = inv.KillVFX,
		Passive = inv.Passives,
	}
	local list = map[slot]
	return list ~= nil and table.find(list, id) ~= nil
end

local function renderTab()
	if not contentScroll then return end
	clearContent()
	local prof = lastProfile
	local grid = contentScroll:FindFirstChildOfClass("UIGridLayout")

	if currentTab == "Spins" then
		if grid then grid.CellSize = UDim2.fromOffset(312, 130) end
		if rollShowcase then rollShowcase.Parent = contentScroll end

		local cCard = Instance.new("Frame")
		cCard.Parent = contentScroll
		MangaTheme.StyleBox(cCard, MangaTheme.Magenta, 2, 8)
		MangaTheme.MakeLabel(cCard, "T", "COSMETICS BANNER", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 8), Enum.Font.GothamBlack, 15, MangaTheme.Magenta)
		local cDesc = MangaTheme.MakeLabel(cCard, "D", "Auras, Dash Trails, Typing Box Skins & Elimination VFX!\n55% Common • 28% Rare • 12% Epic • 5% Mythic", UDim2.new(1, -16, 0, 44), UDim2.fromOffset(8, 34), Enum.Font.Gotham, 11, MangaTheme.Muted)
		cDesc.TextWrapped = true
		MangaTheme.MakeButton(cCard, "RollCos", Strings.Get(currentLang, "SPIN_COSMETICS"), UDim2.new(1, -24, 0, 36), UDim2.new(0, 12, 1, -44), MangaTheme.Magenta, function()
			Remotes.Get("SpinGacha"):FireServer("Cosmetics")
		end)

		local pCard = Instance.new("Frame")
		pCard.Parent = contentScroll
		MangaTheme.StyleBox(pCard, MangaTheme.Cyan, 2, 8)
		MangaTheme.MakeLabel(pCard, "T", "PASSIVES BANNER", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 8), Enum.Font.GothamBlack, 15, MangaTheme.Cyan)
		local pDesc = MangaTheme.MakeLabel(pCard, "D", "Shinobi Footwork, Flash Step, Protagonist Luck, Iron Will, Domain Resonance!", UDim2.new(1, -16, 0, 44), UDim2.fromOffset(8, 34), Enum.Font.Gotham, 11, MangaTheme.Muted)
		pDesc.TextWrapped = true
		MangaTheme.MakeButton(pCard, "RollPas", Strings.Get(currentLang, "SPIN_PASSIVES"), UDim2.new(1, -24, 0, 36), UDim2.new(0, 12, 1, -44), MangaTheme.Cyan, function()
			Remotes.Get("SpinGacha"):FireServer("Passives")
		end)

	elseif currentTab == "Loadout" then
		if rollShowcase then rollShowcase.Parent = nil end
		if grid then grid.CellSize = UDim2.fromOffset(206, 112) end
		local allItems: { PassivesConfig.GachaItem } = {}
		for _, it in PassivesConfig.Cosmetics do table.insert(allItems, it) end
		for _, it in PassivesConfig.Passives do table.insert(allItems, it) end

		for _, item in allItems do
			local owned = prof ~= nil and hasOwnedItem(prof, item.Slot, item.Id)
			local equipped = prof ~= nil and type(prof.Equipped) == "table" and prof.Equipped[item.Slot] == item.Id
			local card = Instance.new("Frame")
			card.Parent = contentScroll
			MangaTheme.StyleBox(card, if equipped then MangaTheme.Green elseif owned then item.PrimaryColor else Color3.fromRGB(65, 70, 90), 2, 8)

			local nLbl = MangaTheme.MakeLabel(card, "Name", if currentLang == "PT" then item.NamePT else item.NameEN, UDim2.new(1, -14, 0, 24), UDim2.fromOffset(7, 6), Enum.Font.GothamBlack, 12, item.PrimaryColor)
			nLbl.TextScaled = true
			MangaTheme.MakeLabel(card, "Meta", string.upper(item.Slot .. " • " .. item.Rarity), UDim2.new(1, -14, 0, 14), UDim2.fromOffset(7, 30), Enum.Font.GothamBold, 10, MangaTheme.Gold)
			local dLbl = MangaTheme.MakeLabel(card, "Desc", if currentLang == "PT" then item.DescPT else item.DescEN, UDim2.new(1, -14, 0, 30), UDim2.fromOffset(7, 44), Enum.Font.Gotham, 10, MangaTheme.Muted)
			dLbl.TextWrapped = true

			local bText = if equipped then Strings.Get(currentLang, "EQUIPPED") elseif owned then Strings.Get(currentLang, "EQUIP") else Strings.Get(currentLang, "LOCKED")
			MangaTheme.MakeButton(card, "EquipBtn", bText, UDim2.new(1, -18, 0, 26), UDim2.new(0, 9, 1, -32), if equipped then MangaTheme.Green elseif owned then MangaTheme.Cyan else MangaTheme.Muted, function()
				if not owned then return end
				if equipped and item.Slot ~= "Skin" and item.Slot ~= "KillVFX" then
					Remotes.Get("EquipCosmetic"):FireServer(item.Slot, nil)
				else
					Remotes.Get("EquipCosmetic"):FireServer(item.Slot, item.Id)
				end
			end)
		end

	elseif currentTab == "Meta" then
		if rollShowcase then rollShowcase.Parent = nil end
		if grid then grid.CellSize = UDim2.fromOffset(312, 114) end
		for _, cmd in MetaWordsConfig.Commands do
			local accent = MangaTheme.FromHex(cmd.AccentHex)
			local card = Instance.new("Frame")
			card.Parent = contentScroll
			MangaTheme.StyleBox(card, accent, 2, 8)

			local nLbl = MangaTheme.MakeLabel(card, "Cmd", if currentLang == "PT" then cmd.NamePT else cmd.NameEN, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 6), Enum.Font.GothamBlack, 13, accent)
			nLbl.TextXAlignment = Enum.TextXAlignment.Left
			local dLbl = MangaTheme.MakeLabel(card, "Desc", if currentLang == "PT" then cmd.DescPT else cmd.DescEN, UDim2.new(1, -16, 0, 36), UDim2.fromOffset(8, 32), Enum.Font.Gotham, 11, MangaTheme.White)
			dLbl.TextWrapped = true
			dLbl.TextXAlignment = Enum.TextXAlignment.Left

			MangaTheme.MakeButton(card, "CastYenBtn", Strings.Get(currentLang, "CAST_YEN", { cost = cmd.YenCost }), UDim2.new(1, -20, 0, 32), UDim2.new(0, 10, 1, -40), accent, function()
				Remotes.Get("TriggerMetaCommand"):FireServer(cmd.Id)
			end)
		end

	elseif currentTab == "Passes" then
		if rollShowcase then rollShowcase.Parent = nil end
		if grid then grid.CellSize = UDim2.fromOffset(312, 120) end
		local isMock = RunService:IsStudio() and MonetizationConfig.ALLOW_STUDIO_MOCK_PURCHASES
		for _, entry in MonetizationConfig.GetAllOrdered() do
			local accent = MangaTheme.FromHex(entry.AccentHex)
			local owned = entry.Kind == "Gamepass" and prof ~= nil and type(prof.OwnedPasses) == "table" and prof.OwnedPasses[entry.Key] == true
			local card = Instance.new("Frame")
			card.Parent = contentScroll
			MangaTheme.StyleBox(card, if owned then MangaTheme.Green else accent, 2, 8)

			local nLbl = MangaTheme.MakeLabel(card, "Title", if currentLang == "PT" then entry.NamePT else entry.NameEN, UDim2.new(1, -90, 0, 24), UDim2.fromOffset(10, 6), Enum.Font.GothamBlack, 14, accent)
			nLbl.TextXAlignment = Enum.TextXAlignment.Left
			MangaTheme.MakeLabel(card, "Badge", entry.BadgeText, UDim2.fromOffset(78, 20), UDim2.new(1, -86, 0, 8), Enum.Font.GothamBlack, 10, MangaTheme.Gold)
			local dLbl = MangaTheme.MakeLabel(card, "Desc", if currentLang == "PT" then entry.DescPT else entry.DescEN, UDim2.new(1, -20, 0, 42), UDim2.fromOffset(10, 32), Enum.Font.Gotham, 11, MangaTheme.Muted)
			dLbl.TextWrapped = true
			dLbl.TextXAlignment = Enum.TextXAlignment.Left

			local btnText = if owned then Strings.Get(currentLang, "OWNED")
				elseif isMock and entry.Id == 0 then Strings.Get(currentLang, "MOCK_BUY", { price = entry.RobuxPrice })
				else Strings.Get(currentLang, "BUY_ROBUX", { price = entry.RobuxPrice })

			MangaTheme.MakeButton(card, "BuyBtn", btnText, UDim2.new(1, -20, 0, 32), UDim2.new(0, 10, 1, -40), if owned then MangaTheme.Green else accent, function()
				if owned then return end
				if isMock or entry.Id <= 0 then
					Remotes.Get("RequestMockPurchase"):FireServer(entry.Key)
				elseif entry.Kind == "Gamepass" then
					MarketplaceService:PromptGamePassPurchase(localPlayer, entry.Id)
				else
					MarketplaceService:PromptProductPurchase(localPlayer, entry.Id)
				end
			end)
		end
	end
end

function GachaShopView.SetTab(tabName: string)
	currentTab = tabName
	if panel and panel.Visible then
		renderTab()
	end
end

function GachaShopView.SetVisible(visible: boolean, tabName: string?)
	if tabName then
		currentTab = tabName
	end
	if panel then
		panel.Visible = visible
		if visible then
			renderTab()
		end
	end
end

function GachaShopView.IsVisible(): boolean
	return panel ~= nil and panel.Visible
end

function GachaShopView.Refresh(lang: Strings.Language, profile: { [string]: any }?)
	currentLang = lang
	if profile then lastProfile = profile end
	if titleLbl then titleLbl.Text = Strings.Get(lang, "SHOP_TITLE") end
	if panel and panel.Visible then
		renderTab()
	end
end

function GachaShopView.Mount(screenGui: ScreenGui, onClose: () -> ())
	local p = Instance.new("Frame")
	p.Name = "GachaShopPanel"
	p.Size = UDim2.fromOffset(680, 445)
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.5)
	p.Visible = false
	p.ZIndex = 24
	p.Parent = screenGui
	MangaTheme.StyleBox(p, MangaTheme.Magenta, 3, 10)
	p.BackgroundTransparency = 0.03
	panel = p

	titleLbl = MangaTheme.MakeLabel(p, "Title", "ANIME SHRINE & PASSES", UDim2.new(1, -80, 0, 34), UDim2.fromOffset(16, 8), Enum.Font.LuckiestGuy, 24, MangaTheme.Magenta)
	if titleLbl then titleLbl.TextXAlignment = Enum.TextXAlignment.Left end

	MangaTheme.MakeButton(p, "CloseBtn", "X", UDim2.fromOffset(36, 36), UDim2.new(1, -46, 0, 8), MangaTheme.Red, function()
		GachaShopView.SetVisible(false)
		onClose()
	end)

	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -32, 0, 34)
	tabBar.Position = UDim2.fromOffset(16, 48)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = p
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Padding = UDim.new(0, 8)
	tl.Parent = tabBar

	for idx, t in {
		{ Key = "Spins", Label = "SPINS SHRINE", Col = MangaTheme.Magenta },
		{ Key = "Loadout", Label = "LOADOUT", Col = MangaTheme.Cyan },
		{ Key = "Meta", Label = "META WORDS", Col = MangaTheme.Purple },
		{ Key = "Passes", Label = "ROBUX SHOP", Col = MangaTheme.Gold },
	} do
		local tb = MangaTheme.MakeButton(tabBar, "Tab_" .. t.Key, t.Label, UDim2.fromOffset(154, 32), nil, t.Col, function()
			GachaShopView.SetTab(t.Key)
		end)
		tb.LayoutOrder = idx
	end

	local sc = Instance.new("ScrollingFrame")
	sc.Name = "ShopScroll"
	sc.Size = UDim2.new(1, -32, 1, -104)
	sc.Position = UDim2.fromOffset(16, 90)
	sc.BackgroundTransparency = 1
	sc.ScrollBarThickness = 6
	sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sc.CanvasSize = UDim2.fromScale(0, 0)
	sc.Parent = p
	local gl = Instance.new("UIGridLayout")
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.CellSize = UDim2.fromOffset(312, 130)
	gl.CellPadding = UDim2.fromOffset(12, 12)
	gl.Parent = sc
	contentScroll = sc

	-- Gacha Roll Showcase Banner (kept unparented unless on Spins tab)
	local rs = Instance.new("Frame")
	rs.Name = "RollShowcase"
	MangaTheme.StyleBox(rs, MangaTheme.Gold, 2, 8)
	rollResultLbl = MangaTheme.MakeLabel(rs, "ResultLbl", "READY TO SUMMON!", UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4), Enum.Font.LuckiestGuy, 18, MangaTheme.Gold)
	if rollResultLbl then rollResultLbl.TextWrapped = true end
	rollShowcase = rs

	Remotes.Get("GachaResult").OnClientEvent:Connect(function(res)
		if type(res) ~= "table" or not rollResultLbl or not rollShowcase then return end
		local name = if currentLang == "PT" then tostring(res.NamePT) else tostring(res.NameEN)
		local col = if typeof(res.PrimaryColor) == "Color3" then res.PrimaryColor else MangaTheme.Gold
		local st = rollShowcase:FindFirstChildOfClass("UIStroke")
		if st then st.Color = col end
		rollResultLbl.TextColor3 = col
		if res.IsDuplicate then
			rollResultLbl.Text = Strings.Get(currentLang, "NOTIF_SPIN_DUP", { rarity = res.Rarity, item = name, refund = res.Refund })
		else
			rollResultLbl.Text = Strings.Get(currentLang, "NOTIF_SPIN_NEW", { rarity = res.Rarity, item = name })
		end
		Spring.PulseScale(rollShowcase, 1.12, 0.35)
		SoundController.Play2D("LevelUp", 0.85)
	end)
end

return GachaShopView
