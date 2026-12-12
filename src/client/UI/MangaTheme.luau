--!strict
-- MangaTheme.luau
-- Shared Dark Tactical Manga UI palette, stroke styling, & button builders

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spring = require(Shared.Utils.Spring)

local SoundController = require(script.Parent.Parent.Controllers.SoundController)

local MangaTheme = {}

MangaTheme.Obsidian = Color3.fromRGB(13, 14, 20)
MangaTheme.PanelBg = Color3.fromRGB(18, 20, 29)
MangaTheme.CardBg = Color3.fromRGB(26, 29, 42)
MangaTheme.White = Color3.fromRGB(245, 247, 255)
MangaTheme.Muted = Color3.fromRGB(165, 175, 198)
MangaTheme.Cyan = Color3.fromRGB(0, 235, 255)
MangaTheme.Magenta = Color3.fromRGB(255, 45, 125)
MangaTheme.Gold = Color3.fromRGB(255, 208, 0)
MangaTheme.Green = Color3.fromRGB(0, 255, 157)
MangaTheme.Red = Color3.fromRGB(255, 55, 75)
MangaTheme.Purple = Color3.fromRGB(175, 75, 255)

function MangaTheme.FromHex(hex: string): Color3
	local clean = string.gsub(hex, "#", "")
	if #clean ~= 6 then
		return MangaTheme.Cyan
	end
	local r = tonumber(string.sub(clean, 1, 2), 16) or 0
	local g = tonumber(string.sub(clean, 3, 4), 16) or 235
	local b = tonumber(string.sub(clean, 5, 6), 16) or 255
	return Color3.fromRGB(r, g, b)
end

function MangaTheme.StyleBox(obj: GuiObject, borderColor: Color3?, thickness: number?, radiusPx: number?)
	obj.BackgroundColor3 = MangaTheme.Obsidian
	obj.BackgroundTransparency = 0.12
	obj.BorderSizePixel = 0

	local stroke = obj:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	stroke.Color = borderColor or MangaTheme.White
	stroke.Thickness = thickness or 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = obj

	local corner = obj:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radiusPx or 6)
	corner.Parent = obj
end

function MangaTheme.MakeLabel(parent: Instance, name: string, text: string, size: UDim2, pos: UDim2?, font: Enum.Font?, textSize: number?, color: Color3?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.Size = size
	if pos then lbl.Position = pos end
	lbl.BackgroundTransparency = 1
	lbl.Font = font or Enum.Font.GothamBold
	lbl.TextSize = textSize or 16
	lbl.TextColor3 = color or MangaTheme.White
	lbl.Text = text
	lbl.TextXAlignment = Enum.TextXAlignment.Center
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.Parent = parent
	return lbl
end

function MangaTheme.MakeButton(
	parent: Instance,
	name: string,
	text: string,
	size: UDim2,
	pos: UDim2?,
	accentColor: Color3?,
	onClick: (() -> ())?
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = size
	if pos then btn.Position = pos end
	btn.AutoButtonColor = false
	btn.Font = Enum.Font.GothamBlack
	btn.TextSize = 14
	btn.TextColor3 = MangaTheme.White
	btn.Text = text
	btn.Parent = parent
	MangaTheme.StyleBox(btn, accentColor or MangaTheme.White, 2, 6)
	Spring.BindHoverScale(btn, 1.05, 0.94)
	if onClick then
		btn.MouseButton1Click:Connect(function()
			SoundController.Play2D("Click", 0.7)
			onClick()
		end)
	end
	return btn
end

return MangaTheme
