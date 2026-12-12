--!strict
-- MapBuilders.luau
-- Bright, colorful, large-scale "Survive Your Ideas" Lobby Tower + 3 Destructible 320x320 Arenas

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local AssetOverride = require(Shared.Utils.AssetOverride)

local MapBuilders = {}

local function makePart(props: {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Shape: Enum.PartType?,
	Destructible: boolean?,
	HP: number?,
	BouncePower: number?,
	StudsTop: boolean?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name or "Block"
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	p.Anchored = true
	p.TopSurface = if props.StudsTop then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.CanCollide ~= nil then
		p.CanCollide = props.CanCollide
	end
	if props.Shape then
		p.Shape = props.Shape
	end
	if props.Destructible then
		CollectionService:AddTag(p, "Destructible")
		p:SetAttribute("HP", props.HP or 100)
	end
	if props.BouncePower then
		p:SetAttribute("BouncePower", props.BouncePower)
	end
	p.Parent = props.Parent
	return p
end

local function makeFloatingBanner(
	parent: Instance,
	studsOffset: Vector3,
	sizeScale: Vector2,
	title: string,
	subtitle: string?,
	accentColor: Color3
): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "InfoBanner"
	bb.Size = UDim2.fromScale(sizeScale.X, sizeScale.Y)
	bb.StudsOffset = studsOffset
	bb.MaxDistance = 260
	bb.AlwaysOnTop = false
	bb.Parent = parent

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 3
	stroke.Parent = card

	local tLbl = Instance.new("TextLabel")
	tLbl.Name = "Title"
	tLbl.Size = if subtitle then UDim2.fromScale(0.94, 0.56) else UDim2.fromScale(0.94, 0.86)
	tLbl.Position = UDim2.fromScale(0.03, 0.06)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.LuckiestGuy
	tLbl.TextScaled = true
	tLbl.TextColor3 = accentColor
	tLbl.Text = title
	tLbl.Parent = card

	if subtitle then
		local sLbl = Instance.new("TextLabel")
		sLbl.Name = "Subtitle"
		sLbl.Size = UDim2.fromScale(0.94, 0.34)
		sLbl.Position = UDim2.fromScale(0.03, 0.62)
		sLbl.BackgroundTransparency = 1
		sLbl.Font = Enum.Font.GothamBold
		sLbl.TextScaled = true
		sLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
		sLbl.Text = subtitle
		sLbl.Parent = card
	end

	return bb
end

local function makeInfoBoard(
	parent: Instance,
	boardPos: Vector3,
	lookTarget: Vector3,
	size: Vector3,
	accentColor: Color3,
	headerText: string,
	bodyText: string
): Part
	local faceCF = CFrame.lookAt(boardPos, Vector3.new(lookTarget.X, boardPos.Y, lookTarget.Z))
	-- Support posts
	for _, sx in { -size.X * 0.38, size.X * 0.38 } do
		makePart({
			Name = "BoardPost",
			Size = Vector3.new(1.6, boardPos.Y + size.Y * 0.4, 1.6),
			CFrame = faceCF * CFrame.new(sx, -size.Y * 0.35, 1.1),
			Color = Color3.fromRGB(75, 86, 108),
			Material = Enum.Material.Metal,
			Parent = parent,
		})
	end

	makePart({
		Name = "BoardFrame",
		Size = size + Vector3.new(1.4, 1.4, -0.3),
		CFrame = faceCF * CFrame.new(0, 0, 0.25),
		Color = accentColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})

	local board = makePart({
		Name = "InfoBoard",
		Size = size,
		CFrame = faceCF,
		Color = Color3.fromRGB(24, 30, 46),
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})

	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 0.15
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.Parent = board

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -32, 0.24, 0)
	header.Position = UDim2.fromOffset(16, 12)
	header.BackgroundColor3 = accentColor
	header.BackgroundTransparency = 0.12
	header.Font = Enum.Font.LuckiestGuy
	header.TextScaled = true
	header.TextColor3 = Color3.fromRGB(18, 22, 32)
	header.Text = "  " .. headerText .. "  "
	header.Parent = sg
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0, 12)
	hc.Parent = header

	local body = Instance.new("TextLabel")
	body.Size = UDim2.new(1, -40, 0.70, -16)
	body.Position = UDim2.new(0, 20, 0.27, 6)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.GothamBold
	body.TextScaled = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextColor3 = Color3.fromRGB(245, 248, 255)
	body.Text = bodyText
	body.Parent = sg

	return board
end

local function makeStylizedTree(
	parent: Instance,
	groundPos: Vector3,
	leafColor: Color3,
	scale: number,
	destructible: boolean?
)
	local trunkH = 11 * scale
	makePart({
		Name = "TreeTrunk",
		Size = Vector3.new(2.6 * scale, trunkH, 2.6 * scale),
		CFrame = CFrame.new(groundPos + Vector3.new(0, trunkH * 0.5, 0)),
		Color = Color3.fromRGB(122, 82, 52),
		Material = Enum.Material.Wood,
		Destructible = destructible,
		HP = 70,
		Parent = parent,
	})
	makePart({
		Name = "TreeCrownLow",
		Size = Vector3.new(11 * scale, 5.5 * scale, 11 * scale),
		CFrame = CFrame.new(groundPos + Vector3.new(0, trunkH + 1.5 * scale, 0)),
		Color = leafColor,
		Material = Enum.Material.Grass,
		StudsTop = true,
		Destructible = destructible,
		HP = 55,
		Parent = parent,
	})
	makePart({
		Name = "TreeCrownTop",
		Size = Vector3.new(7.4 * scale, 4.8 * scale, 7.4 * scale),
		CFrame = CFrame.new(groundPos + Vector3.new(0, trunkH + 5.8 * scale, 0)),
		Color = leafColor:Lerp(Color3.new(1, 1, 1), 0.14),
		Material = Enum.Material.Grass,
		StudsTop = true,
		Destructible = destructible,
		HP = 50,
		Parent = parent,
	})
end

local function makeJumpPad(parent: Instance, pos: Vector3, power: number)
	local base = makePart({
		Name = "JumpPadBase",
		Size = Vector3.new(9, 1.2, 9),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.6, 0)),
		Color = Color3.fromRGB(45, 55, 72),
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	local pad = makePart({
		Name = "BouncePad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.0, 7.4, 7.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 215, 35),
		Material = Enum.Material.SmoothPlastic,
		BouncePower = power,
		Parent = parent,
	})
	local _ = base
	makeFloatingBanner(pad, Vector3.new(0, 4.2, 0), Vector2.new(8, 2.2), "JUMP PAD!", nil, Color3.fromRGB(255, 215, 35))
end

local function placeBlenderDecor(
	key: string,
	cframe: CFrame,
	scale: number,
	parent: Instance,
	destructible: boolean?
): Instance
	local inst = AssetOverride.GetModel(key)
	AssetOverride.ScaleModel(inst, scale)
	if inst:IsA("Model") then
		inst:PivotTo(cframe)
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = d.Name ~= "OriginPivot"
				if destructible and d.Name ~= "OriginPivot" then
					CollectionService:AddTag(d, "Destructible")
					d:SetAttribute("HP", 90)
				end
			end
		end
	elseif inst:IsA("BasePart") then
		inst.CFrame = cframe
		inst.Anchored = true
	end
	inst.Parent = parent
	return inst
end

local function createSpawnPoints(mapModel: Model, coords: { Vector3 })
	local folder = Instance.new("Folder")
	folder.Name = "SpawnPoints"
	folder.Parent = mapModel
	for idx, pos in ipairs(coords) do
		local sp = Instance.new("Part")
		sp.Name = "Spawn_" .. tostring(idx)
		sp.Size = Vector3.new(4, 1, 4)
		sp.Position = pos
		sp.Anchored = true
		sp.Transparency = 1
		sp.CanCollide = false
		sp.CanQuery = false
		sp.CanTouch = false
		sp.Parent = folder
	end
end

-- =============================================================================
-- BRIGHT DAYTIME INFORMATIVE LOBBY PLAZA (260 x 260 at (0, 600, 0))
-- =============================================================================
function MapBuilders.BuildLobby(yieldEveryBatch: boolean?): Model
	local lobbyFolder = Workspace:FindFirstChild("Lobby") :: Folder?
	if not lobbyFolder then
		lobbyFolder = Instance.new("Folder")
		lobbyFolder.Name = "Lobby"
		lobbyFolder.Parent = Workspace
	end
	lobbyFolder:ClearAllChildren()

	local model = Instance.new("Model")
	model.Name = "LobbySanctuary"
	local origin = GameConfig.LOBBY_ORIGIN

	local lightStone = Color3.fromRGB(228, 233, 242)
	local borderBlue = Color3.fromRGB(65, 155, 245)
	local grassGreen = Color3.fromRGB(92, 184, 82)
	local gold = Color3.fromRGB(255, 198, 35)
	local coral = Color3.fromRGB(255, 88, 105)
	local cyan = Color3.fromRGB(0, 195, 255)
	local purple = Color3.fromRGB(155, 85, 255)

	-- 4 Bright Courtyard Decks framing the 76x76 Central Observation Glass Window
	makePart({ Name = "DeckNorth", Size = Vector3.new(256, 5, 90), CFrame = CFrame.new(origin + Vector3.new(0, -2.5, -83)), Color = lightStone, StudsTop = true, Parent = model })
	makePart({ Name = "DeckSouth", Size = Vector3.new(256, 5, 90), CFrame = CFrame.new(origin + Vector3.new(0, -2.5, 83)), Color = lightStone, StudsTop = true, Parent = model })
	makePart({ Name = "DeckWest", Size = Vector3.new(90, 5, 76), CFrame = CFrame.new(origin + Vector3.new(-83, -2.5, 0)), Color = lightStone, StudsTop = true, Parent = model })
	makePart({ Name = "DeckEast", Size = Vector3.new(90, 5, 76), CFrame = CFrame.new(origin + Vector3.new(83, -2.5, 0)), Color = lightStone, StudsTop = true, Parent = model })

	-- Observation Window down to live Arena
	local glassFloor = makePart({
		Name = "ObservationGlassFloor",
		Size = Vector3.new(76, 2, 76),
		CFrame = CFrame.new(origin + Vector3.new(0, -1, 0)),
		Color = Color3.fromRGB(135, 215, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.55,
		Parent = model,
	})
	makeFloatingBanner(
		glassFloor,
		Vector3.new(0, 5.5, 0),
		Vector2.new(26, 4.8),
		"ARENA AO VIVO ABAIXO!",
		"Olhe pelo vidro para assistir o caos em tempo real!",
		cyan
	)

	-- Colorful Blue/Gold Trim around Glass Window
	for _, seg in {
		{ Vector3.new(80, 0.8, 3), Vector3.new(0, 0.4, -39) },
		{ Vector3.new(80, 0.8, 3), Vector3.new(0, 0.4, 39) },
		{ Vector3.new(3, 0.8, 80), Vector3.new(-39, 0.4, 0) },
		{ Vector3.new(3, 0.8, 80), Vector3.new(39, 0.4, 0) },
	} do
		makePart({ Name = "WindowTrim", Size = seg[1], CFrame = CFrame.new(origin + seg[2]), Color = borderBlue, Parent = model })
	end

	-- Bright Perimeter Guardrails & Corner Pillars
	for _, rail in {
		{ Vector3.new(256, 5, 2.5), Vector3.new(0, 2.5, -127) },
		{ Vector3.new(256, 5, 2.5), Vector3.new(0, 2.5, 127) },
		{ Vector3.new(2.5, 5, 256), Vector3.new(-127, 2.5, 0) },
		{ Vector3.new(2.5, 5, 256), Vector3.new(127, 2.5, 0) },
	} do
		makePart({ Name = "SafetyRail", Size = rail[1], CFrame = CFrame.new(origin + rail[2]), Color = borderBlue, Material = Enum.Material.SmoothPlastic, Transparency = 0.15, Parent = model })
	end

	-- 4 Lush Green Garden Planters with Stylized Trees
	for _, corner in {
		Vector3.new(-96, 0, -92),
		Vector3.new(96, 0, -92),
		Vector3.new(-96, 0, 92),
		Vector3.new(96, 0, 92),
	} do
		makePart({ Name = "GardenFrame", Size = Vector3.new(32, 2.2, 32), CFrame = CFrame.new(origin + corner + Vector3.new(0, 1.1, 0)), Color = Color3.fromRGB(245, 247, 252), Parent = model })
		makePart({ Name = "GardenGrass", Size = Vector3.new(28, 2.6, 28), CFrame = CFrame.new(origin + corner + Vector3.new(0, 1.3, 0)), Color = grassGreen, Material = Enum.Material.Grass, StudsTop = true, Parent = model })
		makeStylizedTree(model, origin + corner + Vector3.new(-5, 2.5, -4), grassGreen, 1.15, false)
		makeStylizedTree(model, origin + corner + Vector3.new(6, 2.5, 5), Color3.fromRGB(255, 145, 185), 0.95, false)
	end

	-- 8 Bright SpawnLocations in a welcoming circle around the plaza
	for i = 1, 8 do
		local ang = math.rad((i - 1) * 45)
		local sp = Instance.new("SpawnLocation")
		sp.Name = "LobbySpawn_" .. tostring(i)
		sp.Size = Vector3.new(8, 1, 8)
		sp.Anchored = true
		sp.CanCollide = true
		sp.Duration = 0
		sp.Neutral = true
		sp.Enabled = true
		sp.Material = Enum.Material.SmoothPlastic
		sp.TopSurface = Enum.SurfaceType.Studs
		sp.Color = Color3.fromRGB(85, 195, 255)
		sp.CFrame = CFrame.new(origin + Vector3.new(math.cos(ang) * 54, 0.5, math.sin(ang) * 54))
		sp.Parent = model
	end

	-- =========================================================================
	-- NORTH WALL: 3 HUGE READABLE INFORMATION BOARDS (FACING PLAYERS!)
	-- =========================================================================
	makeInfoBoard(
		model,
		origin + Vector3.new(-56, 13, -112),
		origin,
		Vector3.new(42, 20, 1.8),
		gold,
		"COMO JOGAR / HOW TO PLAY",
		"1. A cada rodada um jogador vira o ESCRITOR (25s)!\n"
			.. "2. Digite QUALQUER IDEIA na caixa (Robô, T-Rex, OVNI, Anime...)\n"
			.. "3. Sua ideia GANHA VIDA em 3D e acumula na arena!\n"
			.. "4. [SHIFT] Correr  •  [Q] Dash  •  Último vivo vence +150 YEN!"
	)

	-- Required LobbyLeaderboard (kept exact child names LeaderboardGui -> BoardText!)
	local lbPos = origin + Vector3.new(0, 14, -114)
	local lbFaceCF = CFrame.lookAt(lbPos, Vector3.new(origin.X, lbPos.Y, origin.Z))
	makePart({
		Name = "LeaderboardFrame",
		Size = Vector3.new(38, 22, 1.6),
		CFrame = lbFaceCF * CFrame.new(0, 0, 0.3),
		Color = cyan,
		Parent = model,
	})
	local board = makePart({
		Name = "LobbyLeaderboard",
		Size = Vector3.new(36, 20, 1.8),
		CFrame = lbFaceCF,
		Color = Color3.fromRGB(22, 28, 44),
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	local lbGui = Instance.new("SurfaceGui")
	lbGui.Name = "LeaderboardGui"
	lbGui.Face = Enum.NormalId.Front
	lbGui.LightInfluence = 0.15
	lbGui.Parent = board
	local lbText = Instance.new("TextLabel")
	lbText.Name = "BoardText"
	lbText.Size = UDim2.new(1, -28, 1, -24)
	lbText.Position = UDim2.fromOffset(14, 12)
	lbText.BackgroundTransparency = 1
	lbText.Font = Enum.Font.GothamBlack
	lbText.TextColor3 = gold
	lbText.TextScaled = true
	lbText.TextWrapped = true
	lbText.Text = "HALL DOS CAMPEÕES\nCarregando sobreviventes..."
	lbText.Parent = lbGui

	makeInfoBoard(
		model,
		origin + Vector3.new(56, 13, -112),
		origin,
		Vector3.new(42, 20, 1.8),
		coral,
		"IDEIAS INCRÍVEIS PARA DIGITAR!",
		"• ROBO / MECHA  • DINOSSAURO / KAIJU  • OVNI / ALIEN\n"
			.. "• TANQUE  • ZUMBIS  • TUBARÃO  • TRUCK-KUN\n"
			.. "• VAZIO ROXO  • SANTUÁRIO  • KAMEHAMEHA  • ENMA\n"
			.. "• Ou invente QUALQUER COISA e o jogo cria na hora!"
	)

	-- Giant Showcase Blender Mecha Statue in Northwest Plaza!
	local statuePedestal = makePart({
		Name = "RoboShowcasePedestal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3, 18, 18),
		CFrame = CFrame.new(origin + Vector3.new(-58, 1.5, -62)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(65, 135, 245),
		Parent = model,
	})
	placeBlenderDecor(
		"GiantRobot",
		CFrame.lookAt(origin + Vector3.new(-58, 3, -62), origin + Vector3.new(0, 3, 0)),
		0.65,
		model,
		false
	)
	makeFloatingBanner(
		statuePedestal,
		Vector3.new(0, 27, 0),
		Vector2.new(22, 4.5),
		"DIGITE: \"ROBO\"!",
		"Invoca um Robô Mecha 3D Gigante na Arena!",
		gold
	)

	-- =========================================================================
	-- SOUTH PLAZA: 3 ARCHITECTURAL MAP VOTING BOOTHS (44 studs apart!)
	-- =========================================================================
	local votePadsFolder = Instance.new("Folder")
	votePadsFolder.Name = "VotePads"
	votePadsFolder.Parent = model

	for i, mapInfo in ipairs(GameConfig.MAPS) do
		local x = (i - 2) * 44
		local padPos = origin + Vector3.new(x, 0.6, 78)

		-- Booth Canopy & Columns
		for _, px in { -9, 9 } do
			makePart({
				Name = "VotePillar",
				Size = Vector3.new(2, 13, 2),
				CFrame = CFrame.new(padPos + Vector3.new(px, 6.5, 8)),
				Color = Color3.fromRGB(245, 248, 255),
				Parent = model,
			})
		end
		makePart({
			Name = "VoteRoof",
			Size = Vector3.new(24, 2, 14),
			CFrame = CFrame.new(padPos + Vector3.new(0, 13.5, 4)) * CFrame.Angles(math.rad(-8), 0, 0),
			Color = mapInfo.AccentColor,
			Parent = model,
		})
		makeInfoBoard(
			model,
			padPos + Vector3.new(0, 6.8, 9.5),
			origin,
			Vector3.new(20, 9.5, 1.2),
			mapInfo.AccentColor,
			mapInfo.NamePT,
			mapInfo.DescPT .. "\n(Pise no botão colorido para votar!)"
		)

		-- Required VotePad_<Id> BasePart with MapId attribute & VoteLabel -> Title, Count
		local pad = makePart({
			Name = "VotePad_" .. mapInfo.Id,
			Size = Vector3.new(16, 1.2, 14),
			CFrame = CFrame.new(padPos),
			Color = mapInfo.AccentColor,
			Material = Enum.Material.SmoothPlastic,
			StudsTop = true,
			Parent = votePadsFolder,
		})
		pad:SetAttribute("MapId", mapInfo.Id)

		local bb = Instance.new("BillboardGui")
		bb.Name = "VoteLabel"
		bb.Size = UDim2.fromScale(18, 5.2)
		bb.StudsOffset = Vector3.new(0, 17.5, 4)
		bb.MaxDistance = 220
		bb.AlwaysOnTop = false
		bb.Parent = pad

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Title"
		lbl.Size = UDim2.fromScale(1, 0.60)
		lbl.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
		lbl.BackgroundTransparency = 0.08
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = mapInfo.AccentColor
		lbl.Text = string.upper(mapInfo.NamePT)
		lbl.Parent = bb

		local cnt = Instance.new("TextLabel")
		cnt.Name = "Count"
		cnt.Size = UDim2.fromScale(1, 0.40)
		cnt.Position = UDim2.fromScale(0, 0.60)
		cnt.BackgroundColor3 = Color3.fromRGB(36, 44, 66)
		cnt.Font = Enum.Font.GothamBold
		cnt.TextScaled = true
		cnt.TextColor3 = Color3.new(1, 1, 1)
		cnt.Text = "0 VOTES"
		cnt.Parent = bb
	end

	-- =========================================================================
	-- WEST SIDE: GACHA TORII SHRINE (Clean Architecture, No Blinding Blob!)
	-- =========================================================================
	local shrinePos = origin + Vector3.new(-88, 1, 0)
	local shrineBase = makePart({
		Name = "GachaShrine",
		Size = Vector3.new(18, 2, 18),
		CFrame = CFrame.new(shrinePos),
		Color = Color3.fromRGB(235, 75, 115),
		StudsTop = true,
		Parent = model,
	})
	placeBlenderDecor(
		"ToriiGateShrine",
		CFrame.lookAt(origin + Vector3.new(-88, 2, 0), origin),
		0.9,
		model,
		false
	)
	makePart({
		Name = "GachaCrystal",
		Size = Vector3.new(3.5, 6.5, 3.5),
		CFrame = CFrame.new(origin + Vector3.new(-88, 7.5, 0)) * CFrame.Angles(math.rad(15), math.rad(45), 0),
		Color = gold,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = shrineBase,
	})
	makeFloatingBanner(
		shrineBase,
		Vector3.new(0, 21, 0),
		Vector2.new(22, 4.5),
		"SANTUÁRIO DE GIROS [E]",
		"Role Auras, Rastros de Dash & Passivas!",
		gold
	)
	local gachaPrompt = Instance.new("ProximityPrompt")
	gachaPrompt.Name = "OpenGachaPrompt"
	gachaPrompt.ObjectText = "Santuário de Giros"
	gachaPrompt.ActionText = "Girar / Loja"
	gachaPrompt.MaxActivationDistance = 16
	gachaPrompt.Parent = shrineBase

	-- =========================================================================
	-- EAST SIDE: GRIMOIRE LIBRARY PAVILION
	-- =========================================================================
	local grimPos = origin + Vector3.new(88, 1, -18)
	local grimoireBase = makePart({
		Name = "GrimoireStand",
		Size = Vector3.new(16, 2, 16),
		CFrame = CFrame.new(grimPos),
		Color = purple,
		StudsTop = true,
		Parent = model,
	})
	makePart({
		Name = "GrimoirePedestal",
		Size = Vector3.new(4, 4.5, 4),
		CFrame = CFrame.new(grimPos + Vector3.new(0, 3.2, 0)),
		Color = Color3.fromRGB(242, 245, 252),
		Parent = grimoireBase,
	})
	makePart({
		Name = "GrimoireBook",
		Size = Vector3.new(5.5, 1.2, 7.0),
		CFrame = CFrame.new(grimPos + Vector3.new(0, 6.0, 0)) * CFrame.Angles(0, math.rad(90), math.rad(18)),
		Color = Color3.fromRGB(72, 42, 165),
		Parent = grimoireBase,
	})
	makeFloatingBanner(
		grimoireBase,
		Vector3.new(0, 14, 0),
		Vector2.new(22, 4.5),
		"GRIMÓRIO DE IDEIAS [E]",
		"Descubra 74+ Palavras & Resgate YEN!",
		cyan
	)
	local grimPrompt = Instance.new("ProximityPrompt")
	grimPrompt.Name = "OpenGrimoirePrompt"
	grimPrompt.ObjectText = "Grimório do Caos"
	grimPrompt.ActionText = "Abrir Grimório"
	grimPrompt.MaxActivationDistance = 16
	grimPrompt.Parent = grimoireBase

	-- =========================================================================
	-- EAST/SOUTHEAST SKY PARKOUR: COLORFUL TRAINING OBBY (+40 YEN!)
	-- =========================================================================
	local obbyFolder = Instance.new("Folder")
	obbyFolder.Name = "TrainingObby"
	obbyFolder.Parent = model

	local obbyStartSign = makePart({
		Name = "ObbyStartArch",
		Size = Vector3.new(12, 1.5, 12),
		CFrame = CFrame.new(origin + Vector3.new(92, 0.75, 24)),
		Color = grassGreen,
		StudsTop = true,
		Parent = obbyFolder,
	})
	makeFloatingBanner(
		obbyStartSign,
		Vector3.new(0, 9, 0),
		Vector2.new(20, 4.4),
		"INÍCIO DO OBBY!",
		"Complete os 3 Checkpoints -> +40 YEN!",
		grassGreen
	)

	local obbyPoints = {
		Vector3.new(108, 3.5, 28),
		Vector3.new(118, 7.0, 44),
		Vector3.new(116, 10.5, 64),
		Vector3.new(104, 14.0, 82), -- Checkpoint 1
		Vector3.new(86, 17.5, 98),
		Vector3.new(66, 21.0, 110),
		Vector3.new(44, 24.5, 116), -- Checkpoint 2
		Vector3.new(22, 28.0, 118),
		Vector3.new(0, 31.5, 116), -- Checkpoint 3
		Vector3.new(-24, 35.0, 112),
	}
	for idx, rel in ipairs(obbyPoints) do
		local cpIndex = if idx == 4 then 1 elseif idx == 7 then 2 elseif idx == 9 then 3 else nil
		local isEnd = (idx == 10)
		local platColor = if isEnd
			then gold
			elseif cpIndex then coral
			elseif idx % 2 == 0 then Color3.fromRGB(75, 185, 255)
			else Color3.fromRGB(105, 210, 115)

		local plat = makePart({
			Name = if isEnd
				then "ObbyFinish"
				elseif cpIndex then ("ObbyCheckpoint_" .. tostring(cpIndex))
				else ("ObbyPlat_" .. tostring(idx)),
			Size = if isEnd then Vector3.new(16, 2, 16) else Vector3.new(10, 1.8, 10),
			CFrame = CFrame.new(origin + rel),
			Color = platColor,
			Material = Enum.Material.SmoothPlastic,
			StudsTop = true,
			Parent = obbyFolder,
		})
		if cpIndex then
			makeFloatingBanner(plat, Vector3.new(0, 5.5, 0), Vector2.new(12, 2.8), "CHECKPOINT " .. tostring(cpIndex), nil, coral)
		elseif isEnd then
			makeFloatingBanner(plat, Vector3.new(0, 8.5, 0), Vector2.new(18, 4.0), "CHEGADA! +40 YEN!", "Pise aqui para receber seu prêmio!", gold)
		end
	end

	if yieldEveryBatch then
		task.wait()
	end
	model.Parent = lobbyFolder
	return model
end

-- =============================================================================
-- MAP 1: SHIBUYA SUNNY CROSSROADS CITY (320 x 320, Bright Colorful Buildings!)
-- =============================================================================
function MapBuilders.BuildShibuyaNeonDistrict(yieldEveryBatch: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "ShibuyaNeonDistrict"

	local sidewalk = Color3.fromRGB(218, 224, 234)
	local asphalt = Color3.fromRGB(68, 74, 86)
	local stripeWhite = Color3.fromRGB(248, 250, 255)
	local grass = Color3.fromRGB(95, 188, 84)

	-- Giant 320x320 Sunny City Base + Cross Streets
	makePart({ Name = "CitySidewalkBase", Size = Vector3.new(320, 6, 320), CFrame = CFrame.new(0, -3, 0), Color = sidewalk, StudsTop = true, Parent = m })
	makePart({ Name = "RoadNS", Size = Vector3.new(46, 0.3, 320), CFrame = CFrame.new(0, 0.15, 0), Color = asphalt, Parent = m })
	makePart({ Name = "RoadEW", Size = Vector3.new(320, 0.3, 46), CFrame = CFrame.new(0, 0.15, 0), Color = asphalt, Parent = m })

	-- Crisp White Zebra Crosswalks at Scramble Crossing
	for offset = -16, 16, 6 do
		makePart({ Name = "ZebraN", Size = Vector3.new(3, 0.35, 12), CFrame = CFrame.new(offset, 0.18, -32), Color = stripeWhite, Parent = m })
		makePart({ Name = "ZebraS", Size = Vector3.new(3, 0.35, 12), CFrame = CFrame.new(offset, 0.18, 32), Color = stripeWhite, Parent = m })
		makePart({ Name = "ZebraW", Size = Vector3.new(12, 0.35, 3), CFrame = CFrame.new(-32, 0.18, offset), Color = stripeWhite, Parent = m })
		makePart({ Name = "ZebraE", Size = Vector3.new(12, 0.35, 3), CFrame = CFrame.new(32, 0.18, offset), Color = stripeWhite, Parent = m })
	end

	-- Central Crossing Island Fountain & Map Sign
	local fountain = makePart({ Name = "CenterPlaza", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 22, 22), CFrame = CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(240, 244, 252), Parent = m })
	makePart({ Name = "FountainWater", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.0, 16, 16), CFrame = CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(65, 195, 255), Material = Enum.Material.Glass, Parent = m })
	makeFloatingBanner(fountain, Vector3.new(0, 12, 0), Vector2.new(20, 3.8), "CIDADE DE SHIBUYA", "Suba nos prédios e use os Jump Pads!", Color3.fromRGB(0, 200, 255))

	-- 8 Colorful Multi-Story Destructible City Buildings + Rooftop Access
	local buildingSpecs = {
		{ Pos = Vector3.new(-78, 0, -78), W = 40, D = 40, Floors = 4, Col = Color3.fromRGB(255, 125, 115) }, -- Coral Tower
		{ Pos = Vector3.new(78, 0, -78), W = 42, D = 38, Floors = 4, Col = Color3.fromRGB(95, 185, 255) }, -- Sky Tower
		{ Pos = Vector3.new(-78, 0, 78), W = 38, D = 42, Floors = 3, Col = Color3.fromRGB(255, 210, 95) }, -- Sunny Yellow
		{ Pos = Vector3.new(78, 0, 78), W = 40, D = 40, Floors = 4, Col = Color3.fromRGB(115, 220, 165) }, -- Mint Tower
		{ Pos = Vector3.new(-126, 0, -48), W = 32, D = 34, Floors = 3, Col = Color3.fromRGB(185, 145, 255) }, -- Lavender
		{ Pos = Vector3.new(126, 0, -48), W = 32, D = 34, Floors = 3, Col = Color3.fromRGB(255, 165, 95) }, -- Tangerine
		{ Pos = Vector3.new(-126, 0, 48), W = 32, D = 34, Floors = 3, Col = Color3.fromRGB(245, 240, 225) }, -- Cream Plaza
		{ Pos = Vector3.new(126, 0, 48), W = 32, D = 34, Floors = 3, Col = Color3.fromRGB(125, 210, 245) }, -- Cyan Condo
	}

	for bIdx, b in ipairs(buildingSpecs) do
		for fl = 1, b.Floors do
			local fy = (fl - 1) * 14
			makePart({
				Name = string.format("Bldg_%d_Floor_%d", bIdx, fl),
				Size = Vector3.new(b.W, 12.5, b.D),
				CFrame = CFrame.new(b.Pos + Vector3.new(0, fy + 6.25, 0)),
				Color = b.Col,
				Destructible = true,
				HP = 110,
				Parent = m,
			})
			makePart({
				Name = string.format("Bldg_%d_Band_%d", bIdx, fl),
				Size = Vector3.new(b.W + 1.2, 1.6, b.D + 1.2),
				CFrame = CFrame.new(b.Pos + Vector3.new(0, fy + 13.2, 0)),
				Color = stripeWhite,
				Destructible = true,
				HP = 90,
				Parent = m,
			})
			-- Sunny blue glass window strip
			makePart({
				Name = string.format("Bldg_%d_Win_%d", bIdx, fl),
				Size = Vector3.new(b.W + 0.4, 5.2, b.D * 0.72),
				CFrame = CFrame.new(b.Pos + Vector3.new(0, fy + 7.0, 0)),
				Color = Color3.fromRGB(145, 215, 255),
				Material = Enum.Material.Glass,
				Destructible = true,
				HP = 70,
				Parent = m,
			})
		end
		if yieldEveryBatch then
			task.wait()
		end
	end

	-- 2 Elevated Glass Skybridges connecting North & South Towers + 4 Rooftop Jump Pads!
	makePart({ Name = "SkybridgeNorth", Size = Vector3.new(116, 2, 12), CFrame = CFrame.new(0, 29, -78), Color = Color3.fromRGB(125, 215, 255), Material = Enum.Material.Glass, Transparency = 0.25, Destructible = true, HP = 85, Parent = m })
	makePart({ Name = "SkybridgeSouth", Size = Vector3.new(116, 2, 12), CFrame = CFrame.new(0, 29, 78), Color = Color3.fromRGB(255, 145, 195), Material = Enum.Material.Glass, Transparency = 0.25, Destructible = true, HP = 85, Parent = m })

	makeJumpPad(m, Vector3.new(-48, 0, -48), 92)
	makeJumpPad(m, Vector3.new(48, 0, -48), 92)
	makeJumpPad(m, Vector3.new(-48, 0, 48), 92)
	makeJumpPad(m, Vector3.new(48, 0, 48), 92)

	-- Green Park Corners & Street Trees
	for _, pPos in {
		Vector3.new(-46, 0, -122),
		Vector3.new(46, 0, -122),
		Vector3.new(-46, 0, 122),
		Vector3.new(46, 0, 122),
	} do
		makePart({ Name = "CityParkPatch", Size = Vector3.new(34, 1.2, 34), CFrame = CFrame.new(pPos + Vector3.new(0, 0.6, 0)), Color = grass, Material = Enum.Material.Grass, StudsTop = true, Parent = m })
		makeStylizedTree(m, pPos + Vector3.new(-7, 1.2, -5), grass, 1.1, true)
		makeStylizedTree(m, pPos + Vector3.new(8, 1.2, 6), Color3.fromRGB(255, 155, 195), 1.0, true)
	end

	local spawns: { Vector3 } = {}
	for i = 1, 24 do
		local ang = math.rad((i - 1) * 15)
		local rad = if i % 2 == 0 then 36 else 92
		table.insert(spawns, Vector3.new(math.cos(ang) * rad, 4, math.sin(ang) * rad))
	end
	createSpawnPoints(m, spawns)
	return m
end

-- =============================================================================
-- MAP 2: TOURNAMENT OF REALMS — SUNLIT SKY TEMPLE & FLOATING ISLANDS (320x320)
-- =============================================================================
function MapBuilders.BuildTournamentOfRealms(yieldEveryBatch: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "TournamentOfRealms"

	local marble = Color3.fromRGB(242, 244, 250)
	local gold = Color3.fromRGB(255, 202, 55)
	local grass = Color3.fromRGB(98, 190, 88)
	local skyTile = Color3.fromRGB(195, 222, 250)

	-- Central Sunlit Marble Core + Destructible Outer Tile Ring (210 x 210)
	makePart({ Name = "CoreSanctuary", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8, 96, 96), CFrame = CFrame.new(0, -4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = marble, Parent = m })
	makePart({ Name = "GoldTrimRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8.4, 100, 100), CFrame = CFrame.new(0, -4.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = gold, Parent = m })

	-- Grid of Destructible Sky Tiles around the core
	for gx = -3, 3 do
		for gz = -3, 3 do
			local dist = math.sqrt(gx * gx + gz * gz)
			if dist >= 1.6 and dist <= 3.6 then
				makePart({
					Name = string.format("SkyTile_%d_%d", gx, gz),
					Size = Vector3.new(26, 5, 26),
					CFrame = CFrame.new(gx * 27, -2.5, gz * 27),
					Color = if (gx + gz) % 2 == 0 then marble else skyTile,
					StudsTop = true,
					Destructible = true,
					HP = 95,
					Parent = m,
				})
			end
		end
	end

	-- Central Stepped Pyramid & Blender FloatingObelisk
	for step = 1, 3 do
		local w = 34 - step * 7
		makePart({
			Name = "TempleStep_" .. tostring(step),
			Size = Vector3.new(w, 4, w),
			CFrame = CFrame.new(0, (step - 1) * 4 + 2, 0),
			Color = if step == 2 then gold else marble,
			Destructible = step > 1,
			HP = 110,
			Parent = m,
		})
	end
	local obelisk = placeBlenderDecor("FloatingObelisk", CFrame.new(0, 22, 0), 1.4, m, true)
	local _ = obelisk

	-- 4 Lush Green Outer Floating Islands (N, S, E, W) + Bridges + Jump Pads!
	local islandDirs = {
		Vector3.new(0, 0, -132),
		Vector3.new(0, 0, 132),
		Vector3.new(-132, 0, 0),
		Vector3.new(132, 0, 0),
	}
	for idx, dir in ipairs(islandDirs) do
		makePart({ Name = "OuterIslandRock_" .. tostring(idx), Size = Vector3.new(54, 10, 54), CFrame = CFrame.new(dir + Vector3.new(0, -6, 0)), Color = Color3.fromRGB(135, 128, 122), Material = Enum.Material.Slate, Parent = m })
		makePart({ Name = "OuterIslandGrass_" .. tostring(idx), Size = Vector3.new(56, 3, 56), CFrame = CFrame.new(dir + Vector3.new(0, 0.5, 0)), Color = grass, Material = Enum.Material.Grass, StudsTop = true, Parent = m })
		placeBlenderDecor("FloatingObelisk", CFrame.new(dir + Vector3.new(0, 12, 0)), 0.95, m, true)
		makeStylizedTree(m, dir + Vector3.new(16, 2, 14), grass, 1.1, true)
		makeJumpPad(m, dir * 0.82 + Vector3.new(0, 2, 0), 95)

		-- Bridge connecting Outer Island to Main Ring
		local mid = dir * 0.76
		local bridgeSize = if math.abs(dir.X) > 0 then Vector3.new(28, 2, 12) else Vector3.new(12, 2, 28)
		makePart({
			Name = "SkyBridge_" .. tostring(idx),
			Size = bridgeSize,
			CFrame = CFrame.new(mid + Vector3.new(0, 0.5, 0)),
			Color = gold,
			StudsTop = true,
			Destructible = true,
			HP = 80,
			Parent = m,
		})
	end

	-- 8 Temple Columns around Core
	for i = 1, 8 do
		local ang = math.rad(i * 45)
		local pPos = Vector3.new(math.cos(ang) * 44, 10, math.sin(ang) * 44)
		makePart({
			Name = "TempleColumn_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(20, 4.5, 4.5),
			CFrame = CFrame.new(pPos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = marble,
			Destructible = true,
			HP = 95,
			Parent = m,
		})
	end

	if yieldEveryBatch then
		task.wait()
	end

	local spawns: { Vector3 } = {}
	for i = 1, 24 do
		local ang = math.rad((i - 1) * 15)
		local rad = if i % 3 == 0 then 128 else 58
		table.insert(spawns, Vector3.new(math.cos(ang) * rad, 5, math.sin(ang) * rad))
	end
	createSpawnPoints(m, spawns)
	return m
end

-- =============================================================================
-- MAP 3: HIDDEN SHINOBI VILLAGE — SUNNY GREEN VALLEY, SAKURA TREES & PAGODAS
-- =============================================================================
function MapBuilders.BuildHiddenShinobiVillage(yieldEveryBatch: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "HiddenShinobiVillage"

	local lushGrass = Color3.fromRGB(92, 182, 78)
	local warmCliff = Color3.fromRGB(186, 152, 115)
	local creamWall = Color3.fromRGB(246, 238, 222)
	local terracotta = Color3.fromRGB(205, 62, 52)
	local wood = Color3.fromRGB(138, 92, 54)
	local sakuraPink = Color3.fromRGB(255, 152, 192)

	-- 320 x 320 Sunny Green Valley split by a Clear Turquoise River
	makePart({ Name = "VillageWestGrass", Size = Vector3.new(142, 6, 320), CFrame = CFrame.new(-89, -3, 0), Color = lushGrass, Material = Enum.Material.Grass, StudsTop = true, Parent = m })
	makePart({ Name = "VillageEastGrass", Size = Vector3.new(142, 6, 320), CFrame = CFrame.new(89, -3, 0), Color = lushGrass, Material = Enum.Material.Grass, StudsTop = true, Parent = m })
	makePart({ Name = "RiverBed", Size = Vector3.new(40, 2, 320), CFrame = CFrame.new(0, -5, 0), Color = Color3.fromRGB(215, 198, 155), Material = Enum.Material.Sand, Parent = m })
	makePart({ Name = "ShinobiRiver", Size = Vector3.new(36, 3, 320), CFrame = CFrame.new(0, -2.2, 0), Color = Color3.fromRGB(55, 185, 245), Material = Enum.Material.Glass, Transparency = 0.25, Parent = m })

	-- 3 Arched Wooden Bridges across the River
	for _, zPos in { -72, 0, 72 } do
		makePart({ Name = "WoodenBridge", Size = Vector3.new(44, 2.2, 16), CFrame = CFrame.new(0, 0.8, zPos), Color = wood, Material = Enum.Material.WoodPlanks, Destructible = true, HP = 85, Parent = m })
		makePart({ Name = "BridgeRailN", Size = Vector3.new(44, 3.2, 1.2), CFrame = CFrame.new(0, 3.2, zPos - 7.4), Color = terracotta, Destructible = true, HP = 60, Parent = m })
		makePart({ Name = "BridgeRailS", Size = Vector3.new(44, 3.2, 1.2), CFrame = CFrame.new(0, 3.2, zPos + 7.4), Color = terracotta, Destructible = true, HP = 60, Parent = m })
	end

	-- Sunlit Hokage Monument Cliff on North Edge + Climbable Ledges + Jump Pads!
	makePart({ Name = "CliffBase", Size = Vector3.new(300, 44, 38), CFrame = CFrame.new(0, 22, -141), Color = warmCliff, Material = Enum.Material.Sandstone, Parent = m })
	makePart({ Name = "CliffUpper", Size = Vector3.new(240, 28, 28), CFrame = CFrame.new(0, 58, -146), Color = warmCliff, Material = Enum.Material.Sandstone, Parent = m })
	for i = 1, 7 do
		makePart({
			Name = "CliffLedge_" .. tostring(i),
			Size = Vector3.new(22, 2.5, 14),
			CFrame = CFrame.new(-108 + i * 27, i * 8.5, -118),
			Color = lushGrass,
			Material = Enum.Material.Grass,
			StudsTop = true,
			Parent = m,
		})
	end
	makeJumpPad(m, Vector3.new(-42, 0, -98), 100)
	makeJumpPad(m, Vector3.new(42, 0, -98), 100)

	-- 2 Tall 3-Tier Blender Pagoda Towers
	for _, xPos in { -78, 78 } do
		local basePos = Vector3.new(xPos, 0, -42)
		makePart({ Name = "PagodaFoundation", Size = Vector3.new(28, 4, 28), CFrame = CFrame.new(basePos + Vector3.new(0, 2, 0)), Color = Color3.fromRGB(215, 218, 226), Parent = m })
		for tier = 1, 3 do
			local y = 4 + (tier - 1) * 15
			placeBlenderDecor("PagodaRoofTier", CFrame.new(basePos + Vector3.new(0, y, 0)), 1.05 - (tier - 1) * 0.12, m, true)
		end
		if yieldEveryBatch then
			task.wait()
		end
	end

	-- 3 Iconic Blender Torii Gates along Paths
	placeBlenderDecor("ToriiGateShrine", CFrame.new(0, 1.5, -72), 1.05, m, true)
	placeBlenderDecor("ToriiGateShrine", CFrame.new(-68, 0, 32) * CFrame.Angles(0, math.rad(90), 0), 0.95, m, true)
	placeBlenderDecor("ToriiGateShrine", CFrame.new(68, 0, 32) * CFrame.Angles(0, math.rad(-90), 0), 0.95, m, true)

	-- 6 Bright Cream & Terracotta Traditional Village Houses
	for i, hPos in ipairs({
		Vector3.new(-82, 0, 82),
		Vector3.new(82, 0, 82),
		Vector3.new(-118, 0, 18),
		Vector3.new(118, 0, 18),
		Vector3.new(-118, 0, -68),
		Vector3.new(118, 0, -68),
	}) do
		makePart({ Name = "HouseWalls_" .. tostring(i), Size = Vector3.new(24, 14, 24), CFrame = CFrame.new(hPos + Vector3.new(0, 7, 0)), Color = creamWall, Destructible = true, HP = 90, Parent = m })
		makePart({ Name = "HouseTimber_" .. tostring(i), Size = Vector3.new(24.6, 2, 24.6), CFrame = CFrame.new(hPos + Vector3.new(0, 13.5, 0)), Color = wood, Material = Enum.Material.Wood, Destructible = true, HP = 80, Parent = m })
		makePart({ Name = "HouseRoof_" .. tostring(i), Size = Vector3.new(29, 3.5, 29), CFrame = CFrame.new(hPos + Vector3.new(0, 16.2, 0)), Color = terracotta, Destructible = true, HP = 85, Parent = m })
	end

	-- Cherry Blossom Sakura & Pine Trees across the valley
	for idx, tPos in ipairs({
		Vector3.new(-46, 0, -18),
		Vector3.new(46, 0, -18),
		Vector3.new(-48, 0, 56),
		Vector3.new(48, 0, 56),
		Vector3.new(-98, 0, 122),
		Vector3.new(98, 0, 122),
		Vector3.new(-42, 0, 124),
		Vector3.new(42, 0, 124),
	}) do
		makeStylizedTree(m, tPos, if idx % 2 == 0 then sakuraPink else lushGrass, 1.18, true)
	end

	local spawns: { Vector3 } = {}
	for i = 1, 24 do
		local side = if i % 2 == 0 then -1 else 1
		local x = side * (36 + ((i * 11) % 72))
		local z = -85 + ((i % 8) * 24)
		table.insert(spawns, Vector3.new(x, 4, z))
	end
	createSpawnPoints(m, spawns)
	return m
end

function MapBuilders.BuildAll(yieldEveryBatch: boolean?)
	AssetOverride.MaterializeAllToFolder()
	MapBuilders.BuildLobby(yieldEveryBatch)

	local mapsFolder = ServerStorage:FindFirstChild("Maps") :: Folder?
	if not mapsFolder then
		mapsFolder = Instance.new("Folder")
		mapsFolder.Name = "Maps"
		mapsFolder.Parent = ServerStorage
	end
	mapsFolder:ClearAllChildren()

	local shibuya = MapBuilders.BuildShibuyaNeonDistrict(yieldEveryBatch)
	shibuya.Parent = mapsFolder

	local tournament = MapBuilders.BuildTournamentOfRealms(yieldEveryBatch)
	tournament.Parent = mapsFolder

	local village = MapBuilders.BuildHiddenShinobiVillage(yieldEveryBatch)
	village.Parent = mapsFolder
end

return MapBuilders
