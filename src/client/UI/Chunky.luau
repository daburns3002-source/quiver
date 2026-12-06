--!strict
--[[
	The chunky UI kit (owner, 2026-11-05: "WE NEED TO DO SEVERE WORK ON THE
	UI FOR EVERYTHING").

	**Its shapes are the owner's major reference of 2026-11-11** ("use this
	as the major reference image": a house-tycoon game's store screen) and
	**its colours are Lagoon** (owner, 2026-11-12, of the reference's cream,
	brown and orange: "awful bland colors. make it have nice soft colors but
	still have everything be readable"; `Config/UiPalette` lists every
	colour and `Util/UiContrast` holds every words-on-ground pair to its
	contrast):

	- a mint-white panel with a thick deep-sea outline and modest corners, a
	  sea-blue header bar across its top with soft diagonal stripes, the
	  title at the bar's left and a red hexagon X at its right;
	- buttons that are rounded rectangles with the same diagonal stripes,
	  outlined in the dark shade of their own colour (leaf-green go, sunny
	  primary, coral action, teal secondary, red danger, violet gems) over a
	  darker lip, the words in white with that dark shade as their stroke
	  (dark and unstroked on the sunny one). A face is lit only between its
	  two colours and its stripes are a faint dark wash, never white: either
	  would drop white words under 3:1 (`Chunky.face`);
	- item tiles washed pale in their rarity's colour inside its frame, the
	  caption on a white chip; white row cards on the panel; tabs as pale
	  pieces with dark words;
	- currency as an icon on a white pill with the amount in dark ink;
	- one bold rounded font: white with a dark stroke on anything coloured,
	  `Chunky.ink` unstroked on a panel, a card, a chip or a pill;
	- **effects** (owner, the same day: "make sure there are effects as
	  well, the top games have effects"): panels pop in, every button
	  swells under the pointer, squashes when pressed, clicks and throws a
	  few sparks, primary buttons carry a shine that sweeps across, and
	  `Chunky.twinkle` puts blinking sparkles on whatever is selected or new.

	Layout is in sheet pixels: `Chunky.sheet` makes the station canvas
	1920 x 1080 (landscape) or 1080 x 1920 (a phone held upright), and every
	piece is placed and outlined in those pixels, so a stroke stays as thick
	as the mockup's at any screen size.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local GearAssets = require(ReplicatedStorage.Shared.Config.GearAssets)
local GearGlory = require(ReplicatedStorage.Shared.Util.GearGlory)
local Kit = require(script.Parent.Kit)
local PadFocus = require(script.Parent.PadFocus)
local Palette = require(ReplicatedStorage.Shared.Config.UiPalette)
local Preload = require(script.Parent.Parent.Preload)
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)
local SoundFx = require(script.Parent.Parent.Fx.SoundFx)
local UiContrast = require(ReplicatedStorage.Shared.Util.UiContrast)
local Chunky = {}

--[[ One piece of what `Chunky.spell` says: words, or a merge tier's badge. ]]
--[[ One piece of a spelled line (`Chunky.spell`): words, a merge tier's
     badge, or a picture (a coin, a diamond) one row high. ]]
export type Part = string | { tier: string } | { image: string }

--[[ The smallest a pressable's hit area may be, in screen points. ]]
local MIN_TOUCH = 48

Chunky.font = Enum.Font.FredokaOne
--[[ The outline round the panel and header pieces and the stroke round the
     kit's words: Lagoon's deep sea. `navy` is the same colour under the
     name the first blue look gave it, which the screens still use. ]]
Chunky.edge = Palette.edge
Chunky.navy = Chunky.edge
--[[ Words on a panel, a card, a chip or a pill: dark, with no stroke.
     `inkSoft` is for the small grey ones. ]]
Chunky.ink = Palette.ink
Chunky.inkSoft = Palette.inkSoft
Chunky.inkDark = Palette.inkDark
Chunky.white = Palette.white
--[[ The button colours, each the top of its face (`Chunky.face` knows the
     rest): leaf-green go, sunny primary, coral action, teal secondary, red
     danger, violet gems, and the grey of one that cannot be pressed. ]]
Chunky.green = Palette.go.top
Chunky.gold = Palette.primary.top
Chunky.orange = Palette.action.top
Chunky.blue = Palette.secondary.top
Chunky.red = Palette.danger.top
Chunky.purple = Palette.gems.top
Chunky.grey = Palette.off.top
Chunky.panelTop = Palette.panelTop
Chunky.panelBottom = Palette.panelBottom
Chunky.headerTop = Palette.header.top
Chunky.headerBottom = Palette.header.bottom
--[[ The dark inside of a bar, and the bright green that reads on it or on
     any dark ground (a bar's fill, CLAIMED over a dimmed card). ]]
Chunky.trough = Palette.trough
Chunky.lime = Palette.barFill
--[[ A pale piece on a panel or a card that is not a button (an unchosen
     tab, a detail pill): dark words. ]]
Chunky.cardFill = Palette.card
Chunky.glow = Palette.glow
Chunky.pale = Palette.tabOff

--[[ How a piece in `colour` is drawn: the two colours its face is lit
     between, its words and their stroke, and its outline. One of the kit's
     own colours has all of that listed (`Config/UiPalette`); any other gets
     a face worked out to keep its words readable (`Util/UiContrast`). ]]
function Chunky.face(colour: Color3): Palette.Face
	return UiContrast.faceOf(colour)
end

--[[ The dark shade of a colour that outlines it and strokes the white
     words on it, as the green button is edged dark green and the red one
     dark red. ]]
function Chunky.shade(colour: Color3): Color3
	return Chunky.face(colour).edge
end

--[[ A colour deepened until small white words stand 4.5:1 on it. ]]
function Chunky.deep(colour: Color3): Color3
	return UiContrast.deepFor(colour, 4.5)
end

--[[ A colour as it reads on a dark ground (a bar's fill in its trough). ]]
function Chunky.lit(colour: Color3): Color3
	return if colour == Chunky.green then Chunky.lime else colour:Lerp(Chunky.white, 0.3)
end

--[[ The six rarity frames; `rarityTile` has the pale wash inside each. ]]
Chunky.rarity = {
	Common = Palette.rarity.Common.frame,
	Uncommon = Palette.rarity.Uncommon.frame,
	Rare = Palette.rarity.Rare.frame,
	Epic = Palette.rarity.Epic.frame,
	Legendary = Palette.rarity.Legendary.frame,
	Mythic = Palette.rarity.Mythic.frame,
}
Chunky.rarityTile = Palette.rarity

export type Box = { x: number, y: number, w: number, h: number }

export type Sheet = {
	canvas: Frame,
	w: number,
	h: number,
	upright: boolean,
	--[[ The panel last drawn on this sheet and the header bar across its
	     top, in sheet pixels, so the title and the X know where it is. ]]
	panel: Box?,
	panelFrame: Frame?,
	panelFoot: Frame?,
	header: number?,
}

--[[ Shapes the station canvas for the screen it is on and returns the sheet
     to lay out against: upright when the screen is taller than wide. ]]
function Chunky.sheet(canvas: Frame): Sheet
	local holder = canvas.Parent :: GuiObject
	local upright = holder.AbsoluteSize.Y > holder.AbsoluteSize.X
	local w, h = if upright then 1080 else 1920, if upright then 1920 else 1080
	local aspect = canvas:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect then
		aspect.AspectRatio = w / h
	end
	canvas:SetAttribute("SheetW", w)
	return {
		canvas = canvas,
		w = w,
		h = h,
		upright = upright,
		panel = nil,
		panelFrame = nil,
		panelFoot = nil,
		header = nil,
	}
end

--[[ A sheet over any frame laid out in screen points rather than on the
     station canvas (the run's MENU, the draft's phone tray): two sheet
     pixels to a point when the frame is `w` points wide, so the kit's
     outlines come out as thick as they do on a station screen, and thicker
     or thinner with the frame if it is resized. ]]
function Chunky.pointSheet(frame: Frame, w: number, h: number): Sheet
	frame:SetAttribute("SheetW", w * 2)
	return {
		canvas = frame,
		w = w * 2,
		h = h * 2,
		upright = h > w,
		panel = nil,
		panelFrame = nil,
		panelFoot = nil,
		header = nil,
	}
end

--[[ Places `item` on the sheet, in sheet pixels. ]]
function Chunky.put(sheet: Sheet, item: GuiObject, x: number, y: number, w: number, h: number)
	item.Position = UDim2.fromScale(x / sheet.w, y / sheet.h)
	item.Size = UDim2.fromScale(w / sheet.w, h / sheet.h)
	item.Parent = sheet.canvas
end

--[[ Calls `apply(unit)` now and whenever the canvas resizes, where `unit`
     is screen pixels per sheet pixel. ]]
local function scaled(item: Instance, apply: (number) -> ())
	local canvas: Instance? = item
	while canvas and not (canvas:IsA("Frame") and canvas:GetAttribute("SheetW")) do
		canvas = canvas.Parent
	end
	if not canvas then
		apply(0.5)
		return
	end
	local frame = canvas :: Frame
	local function update()
		local sheetW = frame:GetAttribute("SheetW")
		apply(frame.AbsoluteSize.X / (if type(sheetW) == "number" then sheetW else 1920))
	end
	local changed = frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	item.Destroying:Once(function()
		changed:Disconnect()
	end)
	update()
end

--[[ A navy (or `colour`) outline `px` sheet pixels thick. ]]
function Chunky.outline(item: GuiObject, px: number, colour: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = colour or Chunky.navy
	stroke.Parent = item
	scaled(item, function(unit)
		stroke.Thickness = math.max(1, px * unit)
	end)
	return stroke
end

--[[ Corners `px` sheet pixels round. ]]
function Chunky.round(item: GuiObject, px: number)
	local corner = Instance.new("UICorner")
	corner.Parent = item
	scaled(item, function(unit)
		corner.CornerRadius = UDim.new(0, px * unit)
	end)
end

local function gradient(item: GuiObject, top: Color3, bottom: Color3)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(top, bottom)
	g.Parent = item
end

local function fill(parent: Instance, colour: Color3, z: number): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	f.Parent = parent
	return f
end

--[[ Words in the one font: white with a thick navy stroke unless told
     otherwise, filling their box. ]]
function Chunky.text(
	parent: Instance,
	words: string,
	colour: Color3?,
	strokePx: number?,
	strokeColour: Color3?
): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Chunky.font
	t.Text = words
	t.TextScaled = true
	t.TextColor3 = colour or Chunky.white
	t.Size = UDim2.fromScale(1, 1)
	t.ZIndex = 30
	t.Parent = parent
	local px = strokePx or 4
	if px > 0 then
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Color = strokeColour or Chunky.navy
		stroke.Parent = t
		scaled(t, function(unit)
			stroke.Thickness = math.max(1, px * unit)
		end)
	end
	return t
end

--[[ Words on a piece of `colour`, in the words colour that colour's face
     has (`Chunky.face`): white with its dark shade round them `strokePx`
     thick, or dark and unstroked on a pale one. ]]
function Chunky.textOn(
	parent: Instance,
	words: string,
	colour: Color3,
	strokePx: number?
): TextLabel
	local look = Chunky.face(colour)
	return Chunky.text(parent, words, look.text, if look.stroke then strokePx else 0, look.stroke)
end

--[[ Lights a piece from top to bottom between `colour`'s own two shades
     (never towards white, which would lose white words on it). ]]
function Chunky.light(item: GuiObject, colour: Color3)
	local look = Chunky.face(colour)
	item.BackgroundColor3 = Color3.new(1, 1, 1)
	gradient(item, look.top, look.bottom)
end

--[[ Soft diagonal stripes over a coloured piece, as the reference's
     header and buttons carry: a faint dark wash whose see-through runs in
     bands along a slanted line (dark, because a white stripe lightens the
     face under white words). ]]
local function stripes(parent: GuiObject, z: number, radius: number): Frame
	local wash = fill(parent, Palette.stripe, z)
	wash.Name = "Stripes"
	if radius > 0 then
		Chunky.round(wash, radius)
	end
	local bands = Instance.new("UIGradient")
	bands.Rotation = -58
	local clear, solid = 1, 1 - Palette.stripeStrength
	local keys = {}
	local last = 19
	for n = 0, last do
		table.insert(
			keys,
			NumberSequenceKeypoint.new(n / last, if n % 2 == 0 then clear else solid)
		)
	end
	bands.Transparency = NumberSequence.new(keys)
	bands.Parent = wash
	return wash
end

--[[ The navy panel (midnight cyan, owner 2026-12-04: "i like b"): a cyan
     edge that glows and slowly breathes, a faint cyan rim just inside it,
     and a dark foot under it so it stands off the screen. A
     `Chunky.ribbon` drawn after it becomes its head: the title plate. ]]
function Chunky.panel(sheet: Sheet, x: number, y: number, w: number, h: number): Frame
	local foot = Instance.new("Frame")
	foot.Name = "ChunkyPanelFoot"
	foot.BorderSizePixel = 0
	foot.BackgroundColor3 = Chunky.edge
	foot.ZIndex = 1
	Chunky.put(sheet, foot, x, y + 12, w, h)
	Chunky.round(foot, 24)
	Chunky.outline(foot, 7)
	local p = Instance.new("Frame")
	p.Name = "ChunkyPanel"
	p.BorderSizePixel = 0
	p.BackgroundColor3 = Color3.new(1, 1, 1)
	p.ZIndex = 2
	Chunky.put(sheet, p, x, y, w, h)
	gradient(p, Chunky.panelTop, Chunky.panelBottom)
	Chunky.round(p, 24)
	local edge = Chunky.outline(p, 5, Palette.glow)
	local halo = Instance.new("Frame")
	halo.Name = "Glow"
	halo.BackgroundTransparency = 1
	halo.Size = UDim2.fromScale(1, 1)
	halo.ZIndex = 1
	halo.Parent = p
	Chunky.round(halo, 24)
	local glow = Chunky.outline(halo, 16, Palette.glow)
	glow.Transparency = 0.8
	Kit.animate(halo, function(t)
		local breath = (math.sin(t * 2) + 1) / 2
		glow.Transparency = 0.872 - breath * 0.176
		edge.Transparency = 0.36 - breath * 0.16
	end)
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.BackgroundTransparency = 1
	rim.Position = UDim2.fromScale(7 / w, 7 / h)
	rim.Size = UDim2.fromScale(1 - 14 / w, 1 - 14 / h)
	rim.ZIndex = 2
	rim.Parent = p
	Chunky.round(rim, 18)
	Chunky.outline(rim, 3, Palette.glow).Transparency = 0.84
	sheet.panel = { x = x, y = y, w = w, h = h }
	sheet.panelFrame = p
	sheet.panelFoot = foot
	sheet.header = nil
	return p
end

--[[ A card inside a panel: a deeper navy well with a soft cyan line. ]]
function Chunky.card(sheet: Sheet, x: number, y: number, w: number, h: number): Frame
	local c = Instance.new("Frame")
	c.Name = "ChunkyCard"
	c.BorderSizePixel = 0
	c.BackgroundColor3 = Color3.new(1, 1, 1)
	c.ZIndex = 4
	Chunky.put(sheet, c, x, y, w, h)
	gradient(c, Palette.card, Palette.card:Lerp(Palette.panelBottom, 0.4))
	Chunky.round(c, 18)
	Chunky.outline(c, 3, Palette.glow).Transparency = 0.64
	return c
end

--[[ The sea-blue striped bar, lit from the top: a header across a panel, or
     a title plate standing alone. Its lower half is one colour so a square
     skirt can hide the rounded bottom corners where it meets the panel. ]]
local function headerBar(parent: Instance, radius: number, skirt: boolean): Frame
	local bar = fill(parent, Color3.new(1, 1, 1), 3)
	bar.Name = "Header"
	local light = Instance.new("UIGradient")
	light.Rotation = 90
	light.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Chunky.headerTop),
		ColorSequenceKeypoint.new(0.5, Chunky.headerBottom),
		ColorSequenceKeypoint.new(1, Chunky.headerBottom),
	})
	light.Parent = bar
	Chunky.round(bar, radius)
	if skirt then
		local square = fill(bar, Chunky.headerBottom, 3)
		square.Name = "Skirt"
		square.Position, square.Size = UDim2.fromScale(0, 0.5), UDim2.fromScale(1, 0.5)
	end
	stripes(bar, 4, radius)
	return bar
end

--[[
	A screen's title. Drawn after a `Chunky.panel` it is that panel's
	header: the sea-blue striped bar across its top, as deep as the old gold
	ribbon reached into the panel, the title at its left in white with the
	header's dark stroke and a deep-sea line under the bar. `x`, `y`, `w` and `h` are
	the box the ribbon used to hang in; with no panel on the sheet the title
	stands in that box on a plate of its own.
]]
function Chunky.ribbon(sheet: Sheet, words: string, x: number, y: number, w: number, h: number)
	local on, frame = sheet.panel, sheet.panelFrame
	if not on or not frame then
		local holder = Instance.new("Frame")
		holder.Name = "Ribbon"
		holder.BackgroundTransparency = 1
		holder.ZIndex = 20
		Chunky.put(sheet, holder, x, y, w, h)
		local plate = headerBar(holder, 18, false)
		plate.ZIndex = 20
		Chunky.outline(plate, 7)
		local t = Chunky.text(plate, words, Palette.header.text, 6, Palette.header.stroke)
		t.Position, t.Size = UDim2.fromScale(0.06, 0.16), UDim2.fromScale(0.88, 0.7)
		return
	end
	--[[ The bar is as deep as the old ribbon reached into the panel, so it
	     never covers what the screen laid out under it. Where that is too
	     shallow to carry the title, the panel's top rises to make room
	     rather than the bar coming down. ]]
	local natural = math.max(1, y + h - on.y)
	local grow = math.clamp(80 - natural, 0, 26)
	if grow > 0 then
		on = { x = on.x, y = on.y - grow, w = on.w, h = on.h + grow }
		sheet.panel = on
		frame.Position = UDim2.fromScale(on.x / sheet.w, on.y / sheet.h)
		frame.Size = UDim2.fromScale(on.w / sheet.w, on.h / sheet.h)
		local foot = sheet.panelFoot
		if foot then
			foot.Position = UDim2.fromScale(on.x / sheet.w, (on.y + 12) / sheet.h)
			foot.Size = frame.Size
		end
	end
	local deep = math.min(natural + grow, on.h * 0.3)
	sheet.header = deep
	--[[ Midnight cyan (2026-12-04): no bar across the panel. The title
	     sits on a blue plate with a pointed end at the head's left, over a
	     thin glowing line, as the owner's chosen preview has it. ]]
	local bar = Instance.new("Frame")
	bar.Name = "Header"
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.fromScale(1, deep / on.h)
	bar.ZIndex = 3
	bar.Parent = frame
	local line = fill(bar, Palette.glow, 4)
	line.Name = "Line"
	line.BackgroundTransparency = 0.55
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position, line.Size = UDim2.fromScale(0.5, 1), UDim2.fromScale(1 - 48 / on.w, 3 / deep)
	local tall = deep * 0.7
	local size = TextService:GetTextSize(words, 100, Chunky.font, Vector2.new(10000, 1000))
	local wordsW = size.X / math.max(size.Y, 1) * tall * 0.8
	local plateW = math.min(wordsW + tall * 0.9, on.w * 0.45)
	local tip = fill(bar, Chunky.headerBottom, 4)
	tip.Name = "Point"
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Rotation = 45
	local side = tall * 0.7
	tip.Position = UDim2.fromScale((18 + plateW - side * 0.08) / on.w, 0.5)
	tip.Size = UDim2.fromScale(side / on.w, side / deep)
	Chunky.round(tip, 6)
	Chunky.outline(tip, 5)
	local plate = fill(bar, Color3.new(1, 1, 1), 5)
	plate.Name = "TitlePlate"
	plate.Position = UDim2.fromScale(18 / on.w, (deep - tall) / 2 / deep)
	plate.Size = UDim2.fromScale(plateW / on.w, tall / deep)
	gradient(plate, Chunky.headerTop, Chunky.headerBottom)
	Chunky.round(plate, 14)
	Chunky.outline(plate, 5)
	stripes(plate, 6, 14)
	local t = Chunky.text(plate, words, Palette.header.text, 6, Palette.header.stroke)
	t.Name = "Title"
	t.Position, t.Size = UDim2.fromScale(0.1, 0.12), UDim2.fromScale(0.84, 0.76)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.ZIndex = 7
end

--[[ A few sparks thrown out of a pressed piece: small diamonds in white
     and gold that fly a short way, turn and fade (the owner's "effects"). ]]
function Chunky.burst(item: GuiObject)
	local layer = item:FindFirstAncestorWhichIsA("ScreenGui")
	if not layer then
		return
	end
	local middle = item.AbsolutePosition + item.AbsoluteSize / 2 - layer.AbsolutePosition
	local reach = math.clamp(math.min(item.AbsoluteSize.X, item.AbsoluteSize.Y), 28, 90)
	for n = 1, 7 do
		local angle = (n + math.random()) * math.pi * 2 / 7
		local size = math.random(7, 13)
		local spark = Instance.new("Frame")
		spark.Name = "Spark"
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.BorderSizePixel = 0
		spark.BackgroundColor3 = if n % 2 == 0 then Chunky.gold else Color3.new(1, 1, 1)
		spark.Position = UDim2.fromOffset(
			middle.X + math.cos(angle) * item.AbsoluteSize.X * 0.3,
			middle.Y + math.sin(angle) * item.AbsoluteSize.Y * 0.3
		)
		spark.Rotation = 45
		spark.Size = UDim2.fromOffset(size, size)
		spark.ZIndex = 60
		spark.Parent = layer
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.2, 0)
		corner.Parent = spark
		local fly = TweenService:Create(
			spark,
			TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Position = UDim2.fromOffset(
					middle.X + math.cos(angle) * (item.AbsoluteSize.X * 0.5 + reach * 0.6),
					middle.Y + math.sin(angle) * (item.AbsoluteSize.Y * 0.5 + reach * 0.6)
				),
				Size = UDim2.fromOffset(0, 0),
				BackgroundTransparency = 0.4,
				Rotation = 225,
			}
		)
		fly:Play()
		fly.Completed:Once(function()
			spark:Destroy()
		end)
	end
end

--[[ Squash on press, swell a touch on hover; the click, its sound and its
     sparks. ]]
local function pressable(
	holder: GuiObject,
	visual: GuiObject,
	action: () -> (),
	swell: number?
): TextButton
	local hit = Instance.new("TextButton")
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 40
	hit.Parent = holder
	hit.Activated:Connect(function()
		SoundFx.play("card_click")
		Chunky.burst(visual)
		action()
	end)
	Kit.pressFx(hit, visual, false, swell)
	return hit
end

--[[ A fat striped button: a darker lip under a face lit from the top, soft
     diagonal stripes across it, all of it outlined in the colour's dark
     shade, the words (and an icon) in white with that shade round them
     (`Chunky.face`; dark and unstroked on a pale colour such as the sunny
     one). A gold one, the screen's main action, carries a shine that sweeps
     it. ]]
function Chunky.button(
	sheet: Sheet,
	words: string,
	colour: Color3,
	x: number,
	y: number,
	w: number,
	h: number,
	action: () -> (),
	icon: string?
): Frame
	local holder = Instance.new("Frame")
	holder.Name = "ChunkyButton"
	holder.BackgroundTransparency = 1
	holder.ZIndex = 10
	Chunky.put(sheet, holder, x, y, w, h)
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.ZIndex = 10
	body.Parent = holder
	local look = Chunky.face(colour)
	local dark = look.edge
	local radius = math.min(18, h * 0.22)
	local lip = fill(body, look.bottom:Lerp(Color3.new(0, 0, 0), 0.2), 10)
	lip.Name = "Lip"
	lip.Position, lip.Size = UDim2.fromScale(0, 0.1), UDim2.fromScale(1, 0.9)
	Chunky.round(lip, radius)
	Chunky.outline(lip, 6, dark)
	local face = fill(body, Color3.new(1, 1, 1), 11)
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 0.88)
	gradient(face, look.top, look.bottom)
	Chunky.round(face, radius)
	Chunky.outline(face, 6, dark)
	stripes(face, 12, radius)
	local left = 0.08
	if icon and icon ~= "" then
		local picture = Kit.image(face, icon)
		picture.Position, picture.Size = UDim2.fromScale(0.05, 0.12), UDim2.fromScale(0.3, 0.76)
		picture.ZIndex = 13
		local square = Instance.new("UIAspectRatioConstraint")
		square.Parent = picture
		left = 0.3
	end
	local t = Chunky.text(face, words, look.text, 5, look.stroke)
	t.Name = "Words"
	t.Position, t.Size = UDim2.fromScale(left, 0.16), UDim2.fromScale(0.92 - left, 0.66)
	local stroke = t:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = look.stroke ~= nil
	end
	pressable(holder, body, action)
	if colour == Chunky.gold then
		Chunky.gleam(face)
	end
	return holder
end

--[[ Repaints a `Chunky.button` in another colour and, with `words`, says
     something else on it: a button that greys out until it can be pressed
     (the draft's CHOOSE!), or counts something down (its REROLL). ]]
function Chunky.repaint(button: Frame, colour: Color3, words: string?)
	local look = Chunky.face(colour)
	local function edge(item: Instance?): UIStroke?
		local stroke = if item then item:FindFirstChildOfClass("UIStroke") else nil
		if stroke then
			stroke.Color = look.edge
		end
		return stroke
	end
	local lip = button:FindFirstChild("Lip", true)
	if lip and lip:IsA("Frame") then
		lip.BackgroundColor3 = look.bottom:Lerp(Color3.new(0, 0, 0), 0.2)
		edge(lip)
	end
	local face = button:FindFirstChild("Face", true)
	local light = if face then face:FindFirstChildOfClass("UIGradient") else nil
	if light then
		light.Color = ColorSequence.new(look.top, look.bottom)
	end
	edge(face)
	local label = button:FindFirstChild("Words", true)
	local round = edge(label)
	if round then
		round.Enabled = look.stroke ~= nil
	end
	if label and label:IsA("TextLabel") then
		label.TextColor3 = look.text
		if words then
			label.Text = words
		end
	end
end

--[[ The close orb (midnight cyan, 2026-12-04): a lit cyan ball with a
     white X, its glow breathing. With a header on the sheet it sits at the
     head's right end whatever box it was given; without one it hangs where
     it was told, `size` square at (`x`, `y`). ]]
function Chunky.close(sheet: Sheet, x: number, y: number, size: number, action: () -> ())
	local on, deep = sheet.panel, sheet.header
	if on and deep then
		size = deep * 0.84
		x = on.x + on.w - size - deep * 0.16
		y = on.y + (deep - size) / 2
	end
	local holder = Instance.new("Frame")
	holder.Name = "Close"
	holder.BackgroundTransparency = 1
	holder.ZIndex = 30
	Chunky.put(sheet, holder, x, y, size, size)
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.ZIndex = 30
	body.Parent = holder
	local halo = fill(body, Palette.glow, 30)
	halo.Name = "Glow"
	halo.BackgroundTransparency = 1
	local haloRound = Instance.new("UICorner")
	haloRound.CornerRadius = UDim.new(0.5, 0)
	haloRound.Parent = halo
	local glow = Chunky.outline(halo, 9, Palette.glow)
	Kit.animate(halo, function(t)
		glow.Transparency = 0.64 + (math.sin(t * 3) + 1) * 0.12
	end)
	local orb = fill(body, Color3.new(1, 1, 1), 31)
	orb.Name = "Orb"
	local orbRound = Instance.new("UICorner")
	orbRound.CornerRadius = UDim.new(0.5, 0)
	orbRound.Parent = orb
	local light = Instance.new("UIGradient")
	light.Rotation = 90
	light.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(201, 246, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(95, 214, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 134, 196)),
	})
	light.Parent = orb
	Chunky.outline(orb, 5)
	local cross = Chunky.text(body, "X", Chunky.white, 6, Chunky.edge)
	cross.Position, cross.Size = UDim2.fromScale(0.22, 0.2), UDim2.fromScale(0.56, 0.56)
	cross.ZIndex = 33
	--[[ In a header the X is drawn only as tall as the bar, about 24 points
	     on an upright phone, so the area that takes the press grows round
	     it to a finger's `MIN_TOUCH` (the 2026-11-11 loop and UI review). ]]
	local hit = pressable(holder, body, action)
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	hit.Position = UDim2.fromScale(0.5, 0.5)
	scaled(holder, function(unit)
		local grow = math.max(1, MIN_TOUCH / math.max(size * unit, 1))
		hit.Size = UDim2.fromScale(grow, grow)
	end)
	--[[ On a gamepad B is this X, and the sheet it is on is the screen the
	     selection stays on while it shows (`UI/PadFocus`). ]]
	PadFocus.cancel(sheet.canvas, holder, action)
	PadFocus.hint(holder, Enum.KeyCode.ButtonB, 0.6)
end

--[[ A tab: a pale piece with dark words, raised on a foot when chosen and
     sunk, paler and greyer when not (small words stand 4.5:1 on neither a
     coloured face nor a white-striped one, so a tab is not a button). ]]
function Chunky.tab(
	sheet: Sheet,
	words: string,
	on: boolean,
	x: number,
	y: number,
	w: number,
	h: number,
	action: () -> (),
	accent: Color3?
): Frame
	local holder = Instance.new("Frame")
	holder.Name = "ChunkyTab"
	holder.BackgroundTransparency = 1
	holder.ZIndex = 10
	Chunky.put(sheet, holder, x, if on then y else y + h * 0.08, w, if on then h else h * 0.92)
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.ZIndex = 10
	body.Parent = holder
	local radius = math.min(18, h * 0.22)
	local edge = if on then Chunky.edge else Palette.tabOff:Lerp(Chunky.edge, 0.45)
	if on then
		local lip = fill(body, Chunky.edge, 10)
		lip.Name = "Lip"
		lip.Position, lip.Size = UDim2.fromScale(0, 0.1), UDim2.fromScale(1, 0.9)
		Chunky.round(lip, radius)
		Chunky.outline(lip, 6, edge)
	end
	local face = fill(body, if on then Palette.tabOn else Palette.tabOff, 11)
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, if on then 0.88 else 1)
	Chunky.round(face, radius)
	Chunky.outline(face, if on then 6 else 5, edge)
	local t = Chunky.text(face, words, if on then Palette.tabOnText else Palette.tabOffText, 0)
	t.Name = "Words"
	t.Position, t.Size = UDim2.fromScale(0.08, 0.16), UDim2.fromScale(0.84, 0.66)
	--[[ A tab with a colour of its own carries it in a strip under its word,
	     lit full on the tab shown (`UI/RewardColours`). ]]
	if accent then
		local strip = fill(face, accent, 12)
		strip.Name = "Accent"
		strip.AnchorPoint = Vector2.new(0.5, 0)
		strip.Position, strip.Size = UDim2.fromScale(0.5, 0.83), UDim2.fromScale(0.56, 0.09)
		strip.BackgroundTransparency = if on then 0 else 0.25
		Chunky.round(strip, 6)
		Chunky.outline(strip, 2, Chunky.edge)
	end
	pressable(holder, body, action)
	return holder
end

--[[ A currency: its icon, larger than the dark pill and overlapping the
     pill's left end, and the amount in light ink. ]]
function Chunky.pill(
	sheet: Sheet,
	icon: string,
	amount: string,
	x: number,
	y: number,
	w: number,
	h: number
): Frame
	local holder = Instance.new("Frame")
	holder.Name = "ChunkyWallet"
	holder.BackgroundTransparency = 1
	holder.ZIndex = 20
	Chunky.put(sheet, holder, x, y, w, h)
	local pill = fill(holder, Palette.pill, 20)
	pill.Position, pill.Size =
		UDim2.fromScale(h * 0.45 / w, 0.14), UDim2.fromScale(1 - h * 0.45 / w, 0.72)
	Chunky.round(pill, h)
	Chunky.outline(pill, 4, Palette.glow).Transparency = 0.6
	local picture = Kit.image(holder, icon)
	picture.Position, picture.Size = UDim2.fromScale(0, 0), UDim2.fromScale(h / w, 1)
	picture.ZIndex = 22
	local t = Chunky.text(pill, amount, Palette.pillText, 0)
	t.Position, t.Size = UDim2.fromScale(0.36, 0.14), UDim2.fromScale(0.58, 0.72)
	t.TextXAlignment = Enum.TextXAlignment.Left
	return holder
end

--[[ The player's coins and gems. Each pill says what it `Holds`, so a
     purchase's price can be seen leaving it (`UI/PurchaseFx`); a price
     pill, drawn with `Chunky.pill` alone, does not. ]]
function Chunky.wallet(sheet: Sheet, coins: number, gems: number, x: number, y: number, h: number)
	local coin = Chunky.pill(sheet, ShopAssets.coin, Chunky.commas(coins), x, y, h * 3.4, h)
	coin:SetAttribute("Holds", "coins")
	local gem = Chunky.pill(sheet, ShopAssets.gem, Chunky.commas(gems), x + h * 3.6, y, h * 2.8, h)
	gem:SetAttribute("Holds", "gems")
end

function Chunky.commas(n: number): string
	local text = tostring(math.floor(n))
	repeat
		local formatted, changes = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = formatted
	until changes == 0
	return text
end

--[[ A progress bar: a dark trough with a lit fill. `rainbow` turns it into
     the pity bar's spectrum. ]]
function Chunky.bar(
	sheet: Sheet,
	fraction: number,
	colour: Color3,
	x: number,
	y: number,
	w: number,
	h: number,
	rainbow: boolean?
): Frame
	local trough = Instance.new("Frame")
	trough.BorderSizePixel = 0
	trough.BackgroundColor3 = Chunky.trough
	trough.ZIndex = 8
	Chunky.put(sheet, trough, x, y, w, h)
	Chunky.round(trough, h)
	Chunky.outline(trough, 4)
	local f = fill(trough, Color3.new(1, 1, 1), 9)
	f.Size = UDim2.fromScale(math.clamp(fraction, 0.03, 1), 1)
	Chunky.round(f, h)
	if rainbow then
		local stops = {}
		for n = 0, 6 do
			table.insert(stops, ColorSequenceKeypoint.new(n / 6, Color3.fromHSV(n / 7, 0.7, 1)))
		end
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(stops)
		g.Parent = f
	else
		local bright = Chunky.lit(colour)
		gradient(f, bright:Lerp(Chunky.white, 0.25), bright)
	end
	return trough
end

--[[
	One item in its rarity's frame, as the style sheet's tiles: a deep wash
	of the rarity's colour under the picture (a pet's is 2D like a weapon's,
	owner 2026-11-19), a thick frame in the colour, a small caption (the odds, a level)
	in light ink on a dark chip along the bottom, since small words do not
	stand 4.5:1 on a tile's wash. Legendary glows gold and Mythic's frame
	turns rainbow with a glow (owner's standing rule). `hidden` draws it
	black.
]]
function Chunky.tile(
	parent: GuiObject,
	rarity: string,
	art: string,
	caption: string?,
	hidden: boolean?,
	owned: boolean?
): Frame
	local wash = Chunky.rarityTile[rarity] or Chunky.rarityTile.Common
	local tone = wash.frame
	local t = fill(parent, Color3.new(1, 1, 1), 6)
	t.Name = "ChunkyTile"
	gradient(t, wash.top, wash.bottom)
	Chunky.round(t, 16)
	local edge = Chunky.outline(t, 6, tone)
	--[[ The picture's ground has some detail (owner, 2026-12-04: "the
	     background of the icon itself should have some detail"): a glow of
	     the rarity's colour, faint rays and a sheen over the top. ]]
	local bloom = Kit.image(t, GearAssets.fx.glow)
	bloom.Name = "Bloom"
	bloom.AnchorPoint = Vector2.new(0.5, 0.5)
	bloom.Position, bloom.Size = UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.95, 0.95)
	bloom.ImageColor3 = tone
	bloom.ImageTransparency = 0.56
	bloom.ZIndex = 7
	local rays = Kit.image(t, GearAssets.fx.rays)
	rays.Name = "Rays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position, rays.Size = UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.9, 0.9)
	rays.ImageTransparency = 0.89
	rays.ZIndex = 7
	local sheen = fill(t, Color3.new(1, 1, 1), 7)
	sheen.Name = "Sheen"
	sheen.BackgroundTransparency = 0.92
	sheen.Size = UDim2.fromScale(1, 0.42)
	Chunky.round(sheen, 16)
	if art ~= "" then
		local picture = Kit.image(t, art)
		picture.Name = "Picture"
		picture.Position, picture.Size = UDim2.fromScale(0.1, 0.06), UDim2.fromScale(0.8, 0.68)
		picture.ZIndex = 8
		if hidden then
			picture.ImageColor3 = Color3.new(0, 0, 0)
		end
	end
	if caption then
		local chip = fill(t, Palette.chip, 11)
		chip.Name = "Caption"
		chip.Position, chip.Size = UDim2.fromScale(0.08, 0.75), UDim2.fromScale(0.84, 0.2)
		local curve = Instance.new("UICorner")
		curve.CornerRadius = UDim.new(0.5, 0)
		curve.Parent = chip
		Chunky.outline(chip, 3, tone)
		local c = Chunky.text(chip, caption, Palette.chipText, 0)
		c.Position, c.Size = UDim2.fromScale(0.08, 0.1), UDim2.fromScale(0.84, 0.8)
		c.ZIndex = 12
	end
	if rarity == "Legendary" or rarity == "Mythic" then
		for ring, spread in { 16, 9, 4 } do
			local halo = Instance.new("Frame")
			halo.BackgroundTransparency = 1
			halo.Size = UDim2.fromScale(1, 1)
			halo.ZIndex = 5
			halo.Parent = t
			Chunky.round(halo, 18)
			local glow = Chunky.outline(halo, spread * 2 + 6, tone)
			glow.Transparency = ({ 0.81, 0.63, 0.39 })[ring]
		end
	end
	if rarity == "Mythic" then
		edge:Destroy()
		Kit.rainbowRing(t)
		local ring = t:FindFirstChildOfClass("UIStroke")
		if ring then
			scaled(t, function(unit)
				ring.Thickness = math.max(3, 9 * unit)
			end)
		end
	end
	if owned then
		Kit.owned(t)
	end
	return t
end

--[[ The tier ring's thickness in sheet pixels, by merge tier. ]]
local TIER_RING: { [string]: number } = { B = 4, A = 5, S = 6 }

--[[
	The merge tier of the weapon or pet on a tile (`Util/MergeRules`: C, B,
	A, S), as a letter on a square of the tier's own colour in the tile's
	bottom left (owner, 2026-11-12: "a letter at the bottom left that is
	colored as well that indicates which merge level the gear and pets
	are"). Every screen that shows a held weapon or pet calls this, so the
	badge is the same everywhere; the colours are `Config/UiPalette.tier`.
	The tile's caption, if it has one, moves over to make room. Nil for a
	tier there is no colour for.
]]
function Chunky.tier(tile: GuiObject, tier: string?): Frame?
	local badge = Chunky.badge(tile, tier)
	if not badge then
		return nil
	end
	badge.AnchorPoint = Vector2.new(0, 1)
	badge.Position, badge.Size = UDim2.fromScale(0.05, 0.95), UDim2.fromScale(0.3, 0.3)
	local chip = tile:FindFirstChild("Caption")
	if chip and chip:IsA("GuiObject") then
		chip.Position, chip.Size = UDim2.fromScale(0.38, 0.75), UDim2.fromScale(0.56, 0.2)
	end
	--[[ A merged-up tile shows it all round, not only in its corner (owner,
	     2026-12-05: "merge tiers don't show up differently in gear
	     screen"): B, A and S ring the tile inside its rarity frame in the
	     tier's own colour, thicker each step. C, every new copy, keeps the
	     plain frame. ]]
	local thick = TIER_RING[tier :: string]
	local look = Palette.tier[tier :: string]
	if thick and look then
		local ring = Instance.new("Frame")
		ring.Name = "TierRing"
		ring.BackgroundTransparency = 1
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position, ring.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.93, 0.93)
		ring.ZIndex = 13
		ring.Parent = tile
		Chunky.round(ring, 12)
		Chunky.outline(ring, thick, look.top)
	end
	return badge
end

--[[ A merge tier's badge by itself: the square with its letter, in the
     tier's own colour, filling its box (`Chunky.tier` puts one on a tile's
     corner; `Chunky.spell` sets one among a button's words). Nil for no
     tier. ]]
function Chunky.badge(parent: GuiObject, tier: string?): Frame?
	local look = if tier then Palette.tier[tier] else nil
	if not tier or not look then
		return nil
	end
	local badge = fill(parent, Color3.new(1, 1, 1), 14)
	badge.Name = "Tier"
	gradient(badge, look.top, look.bottom)
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = badge
	local curve = Instance.new("UICorner")
	curve.CornerRadius = UDim.new(0.28, 0)
	curve.Parent = badge
	Chunky.outline(badge, 4, look.edge)
	local letter = Chunky.text(badge, tier, look.text, if look.stroke then 3 else 0, look.stroke)
	letter.Name = "Letter"
	letter.Position, letter.Size = UDim2.fromScale(0.12, 0.04), UDim2.fromScale(0.76, 0.92)
	letter.ZIndex = 15
	--[[ A high tier shows it (owner, 2026-11-14: "it should feel more grand
	     to own a ... high merge tier"): A and S carry a shine that sweeps
	     them, and S swells and settles like a heartbeat. ]]
	if GearGlory.rank(nil, tier) >= 1 then
		Chunky.gleam(badge, 0.7)
	end
	if GearGlory.rank(nil, tier) >= 2 then
		local beat = Instance.new("UIScale")
		beat.Parent = badge
		Kit.animate(badge, function(t)
			beat.Scale = 1 + 0.1 * math.max(0, math.sin(t * 4)) ^ 3
		end)
	end
	return badge
end

--[[
	Says something on a `Chunky.button` of `colour` with tier badges among
	the words (owner, 2026-11-14, of Gear's MERGE button: "where it says
	merge c to b it should have the actual letter icons for c and b"): each
	part is words or `{ tier = "C" }`, set in one row in the middle of the
	button's face, the words as wide as they measure and each badge a
	square as tall as the row. Takes the place of the button's own words.
]]
function Chunky.spell(button: Frame, colour: Color3, parts: { Part })
	local face = button:FindFirstChild("Face", true)
	if not (face and face:IsA("GuiObject")) then
		return
	end
	local own = face:FindFirstChild("Words")
	if own and own:IsA("GuiObject") then
		own.Visible = false
	end
	local look = Chunky.face(colour)
	local GAP, TALL = 0.26, 0.9
	-- every width in row heights
	local widths: { number } = {}
	local total = 0
	for i, part in parts do
		local wide = 1
		if type(part) == "string" then
			local size = TextService:GetTextSize(part, 100, Chunky.font, Vector2.new(10000, 1000))
			wide = size.X / math.max(size.Y, 1) * TALL * 1.06
		end
		widths[i] = wide
		total += wide + (if i > 1 then GAP else 0)
	end
	local row = Instance.new("Frame")
	row.Name = "Spelled"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position, row.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.72)
	row.ZIndex = 13
	row.Parent = face
	local shape = Instance.new("UIAspectRatioConstraint")
	shape.AspectRatio = math.max(total, 0.1)
	shape.Parent = row
	local x = 0
	for i, part in parts do
		if i > 1 then
			x += GAP
		end
		local wide = widths[i]
		if type(part) == "string" then
			local t = Chunky.text(row, part, look.text, if look.stroke then 5 else 0, look.stroke)
			t.Position = UDim2.fromScale(x / total, (1 - TALL) / 2)
			t.Size = UDim2.fromScale(wide / total, TALL)
		elseif (part :: any).image then
			local picture = Instance.new("ImageLabel")
			picture.Name = "Picture"
			picture.BackgroundTransparency = 1
			picture.Image = (part :: any).image
			picture.ScaleType = Enum.ScaleType.Fit
			picture.Position, picture.Size =
				UDim2.fromScale(x / total, 0), UDim2.fromScale(wide / total, 1)
			picture.ZIndex = 13
			picture.Parent = row
		else
			local box = Instance.new("Frame")
			box.Name = "Badge"
			box.BackgroundTransparency = 1
			box.Position, box.Size = UDim2.fromScale(x / total, 0), UDim2.fromScale(wide / total, 1)
			box.ZIndex = 13
			box.Parent = row
			Chunky.badge(box, (part :: any).tier)
		end
		x += wide
	end
end

--[[
	The grand look of an owned Legendary, Mythic or high merge tier (owner,
	2026-11-14: "it should feel more grand to own a mythic, legendary or
	high merge tier"), by `Util/GearGlory.rank`: behind the picture, rays
	that turn and a glow that breathes, clipped to the tile's own shape;
	sparkles on its corners; and at the top rank, brighter and faster, with
	stars rising off it and the picture itself breathing. A Mythic's rays
	run round the rainbow; anything else takes its rarity's colour, or its
	tier's when the tier is what makes it grand. Does nothing for a plain
	item, so every tile may call it.
]]
function Chunky.grand(tile: GuiObject, rarity: string?, tier: string?)
	local rank = GearGlory.rank(rarity, tier)
	if rank < 1 then
		return
	end
	local strong = rank >= 2
	local byTier = GearGlory.rank(nil, tier) > GearGlory.rank(rarity, nil)
	local wash = Chunky.rarityTile[rarity or "Common"] or Chunky.rarityTile.Common
	local tierLook = if tier then Palette.tier[tier] else nil
	local tone = if byTier and tierLook then tierLook.top else wash.frame
	local bright = tone:Lerp(Color3.new(1, 1, 1), 0.4)
	local rainbow = rarity == "Mythic" and not byTier

	local back = Instance.new("CanvasGroup")
	back.Name = "Grand"
	back.BackgroundTransparency = 1
	back.Position, back.Size = UDim2.fromScale(0.03, 0.03), UDim2.fromScale(0.94, 0.94)
	back.ZIndex = 7
	back.Parent = tile
	Chunky.round(back, 14)
	local rays = Kit.image(back, GearAssets.fx.rays)
	rays.Name = "Rays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position, rays.Size = UDim2.fromScale(0.5, 0.42), UDim2.fromScale(1.8, 1.8)
	rays.ScaleType = Enum.ScaleType.Stretch
	rays.ImageColor3 = bright
	rays.ImageTransparency = if strong then 0.44 else 0.6
	local glow = Kit.image(back, GearAssets.fx.glow)
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position, glow.Size = UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.9, 0.9)
	glow.ScaleType = Enum.ScaleType.Stretch
	glow.ImageColor3 = bright

	Chunky.twinkle(tile)

	local stars: { ImageLabel } = {}
	if strong then
		for n = 1, 4 do
			local star = Kit.image(tile, GearAssets.fx.star)
			star.Name = "RisingStar"
			star.AnchorPoint = Vector2.new(0.5, 0.5)
			star.Size = UDim2.fromScale(0.16, 0.16)
			star.ImageColor3 = bright
			star.ZIndex = 16
			stars[n] = star
		end
	end
	--[[ The picture breathes from its middle, not from its corner. ]]
	local breath: UIScale? = nil
	local picture = tile:FindFirstChild("Picture")
	if strong and picture and picture:IsA("GuiObject") then
		local size = picture.Size
		local at = picture.Position
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position =
			UDim2.fromScale(at.X.Scale + size.X.Scale / 2, at.Y.Scale + size.Y.Scale / 2)
		local scale = Instance.new("UIScale")
		scale.Parent = picture
		breath = scale
	end

	-- out of step with its neighbours
	local phase = math.random() * 6.28
	local turn = if strong then 34 else 16
	local quick = if strong then 3.2 else 2
	Kit.animate(back, function(t)
		rays.Rotation = (t * turn + phase * 57) % 360
		local pulse = 0.5 + 0.5 * math.sin(t * quick + phase)
		glow.ImageTransparency = (if strong then 0.36 else 0.52) + 0.24 * (1 - pulse)
		local wide = 0.82 + 0.22 * pulse
		glow.Size = UDim2.fromScale(wide, wide)
		if rainbow then
			local hue = Color3.fromHSV((t * 0.15 + phase) % 1, 0.45, 1)
			rays.ImageColor3 = hue
			glow.ImageColor3 = hue
		end
		if breath then
			breath.Scale = 1 + 0.05 * pulse
		end
		for n, star in stars do
			local life = (t * 0.55 + n * 0.25 + phase) % 1
			star.Position =
				UDim2.fromScale(0.18 + 0.21 * n + 0.04 * math.sin(t * 2 + n), 0.86 - 0.8 * life)
			star.ImageTransparency = math.clamp(math.abs(life - 0.5) * 2, 0, 1) ^ 2
			star.Rotation = t * 60 + n * 40
		end
	end)
end

--[[ A gold ring round the piece the player has just pressed or is choosing
     for (owner, 2026-11-14: "when you click on the box in the gear screen
     it should highlight so the player knows which box they are
     clicking"): thick, and gently pulsing so it reads as live. ]]
function Chunky.select(item: GuiObject): Frame
	local ring = Instance.new("Frame")
	ring.Name = "Selected"
	ring.BackgroundTransparency = 1
	ring.Size = UDim2.fromScale(1, 1)
	ring.ZIndex = item.ZIndex + 25
	ring.Parent = item
	Chunky.round(ring, 18)
	local stroke = Chunky.outline(ring, 11, Chunky.gold)
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Position, inner.Size = UDim2.fromScale(0.03, 0.03), UDim2.fromScale(0.94, 0.94)
	inner.ZIndex = ring.ZIndex
	inner.Parent = ring
	Chunky.round(inner, 14)
	Chunky.outline(inner, 4, Color3.new(1, 1, 1))
	Kit.animate(ring, function(t)
		stroke.Transparency = 0.3 * (0.5 + 0.5 * math.sin(t * 5))
	end)
	return ring
end

--[[ Makes any piece pressable the way the kit's buttons are: it swells a
     touch under the pointer, squashes when pressed and springs back past
     full size on release (owner, 2026-11-05: "the bounce on click").
     `swell` for something big, which lifts less (`Kit.pressFx`). ]]
function Chunky.press(holder: GuiObject, action: () -> (), swell: number?)
	pressable(holder, holder, action, swell)
end

--[[ A bright slanted streak that sweeps across `item` every few seconds,
     the shine on something the player can equip (owner, 2026-11-05: "the
     gleam on equippables"). `phase` staggers neighbours so a row of tiles
     does not flash in step. ]]
function Chunky.gleam(item: GuiObject, phase: number?)
	local shine = fill(item, Color3.new(1, 1, 1), item.ZIndex + 7)
	shine.Name = "Gleam"
	shine.BackgroundTransparency = 0.35
	Chunky.round(shine, 18)
	local slant = Instance.new("UIGradient")
	slant.Rotation = 30
	slant.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	slant.Offset = Vector2.new(-1.5, 0)
	slant.Parent = shine
	local start = phase or 0
	Kit.animate(shine, function(t)
		local cycle = (t * 0.6 + start) % 2.4
		slant.Offset = Vector2.new(if cycle < 1 then -1.2 + cycle * 2.4 else 1.5, 0)
	end)
end

--[[ Pops a freshly opened panel in: from a little small, past full size,
     back to rest. ]]
--[[ The longest a panel is kept out of sight for its pictures, and the
     latest hold asked of each panel: an older one, still waiting, lets go
     of nothing. ]]
local HOLD_SECONDS = 1.5
local holding: { [GuiObject]: number } = setmetatable({} :: any, { __mode = "k" })

--[[ Keeps `item` out of sight until every picture it shows is in, then runs
     `shown` (owner, 2026-12-05: "make sure everything loads correctly
     before displaying"). Nothing is held where they are in already, which
     is nearly always: the lobby fetches every picture as it is entered
     (`Fx/LobbyPreload`), so this is for a screen opened in those first
     seconds, which used to come up with blank squares that filled in. The
     wait is `HOLD_SECONDS` at most; a slower picture comes in after.

     Out of sight is a scale of next to nothing on the item's own
     `PopScale`, so nothing a screen does with `Visible` is touched. ]]
function Chunky.hold(item: GuiObject, shown: (() -> ())?)
	local ticket = (holding[item] or 0) + 1
	holding[item] = ticket
	local scale = item:FindFirstChild("PopScale") :: UIScale?
	if Preload.pending(item) == 0 then
		if scale then
			scale.Scale = 1
		end
		if shown then
			shown()
		end
		return
	end
	local made: UIScale = scale or Instance.new("UIScale")
	made.Name = "PopScale"
	made.Scale = 0.001
	made.Parent = item
	task.spawn(function()
		Preload.awaitInstances({ item }, HOLD_SECONDS)
		if holding[item] ~= ticket or item.Parent == nil then
			return
		end
		made.Scale = 1
		if shown then
			shown()
		end
	end)
end

function Chunky.pop(item: GuiObject)
	Chunky.hold(item, function()
		local scale = item:FindFirstChild("PopScale") :: UIScale? or Instance.new("UIScale")
		scale.Name = "PopScale"
		scale.Scale = 0.82
		scale.Parent = item
		TweenService:Create(
			scale,
			TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
	end)
end

--[[ Blinking sparkles on the corners of whatever is selected or new, as
     the reference's chosen rail button carries: three small diamonds that
     swell and shrink out of step. ]]
function Chunky.twinkle(item: GuiObject)
	local spots = { { 0.08, 0.1, 0.2 }, { 0.92, 0.2, 0.14 }, { 0.84, 0.9, 0.17 } }
	local stars: { Frame } = {}
	for n, spot in spots do
		local star = Instance.new("Frame")
		star.Name = "Twinkle"
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		star.BorderSizePixel = 0
		star.BackgroundColor3 = Color3.new(1, 1, 1)
		star.Position = UDim2.fromScale(spot[1], spot[2])
		star.Size = UDim2.fromScale(spot[3], spot[3])
		star.SizeConstraint = Enum.SizeConstraint.RelativeYY
		star.Rotation = 45
		star.ZIndex = item.ZIndex + 20
		star.Parent = item
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.25, 0)
		corner.Parent = star
		local scale = Instance.new("UIScale")
		scale.Parent = star
		stars[n] = star
	end
	Kit.animate(stars[1], function(t)
		for n, star in stars do
			local scale = star:FindFirstChildOfClass("UIScale")
			if scale then
				scale.Scale = math.max(0, math.sin(t * 3.2 + n * 2.1))
			end
			star.Rotation = 45 + t * 40
		end
	end)
end

--[[ Runs a number on `label` from what it shows to `to`, quickly, so a
     currency that changes is seen to change. ]]
function Chunky.count(label: TextLabel, to: number)
	local from = tonumber((string.gsub(label.Text, "[^%d]", ""))) or 0
	if from == to then
		label.Text = Chunky.commas(to)
		return
	end
	label:SetAttribute("CountTo", to)
	local start = os.clock()
	local length = 0.45
	task.spawn(function()
		while label.Parent and label:GetAttribute("CountTo") == to do
			local share = math.min(1, (os.clock() - start) / length)
			local eased = 1 - (1 - share) ^ 3
			label.Text = Chunky.commas(math.floor(from + (to - from) * eased + 0.5))
			if share >= 1 then
				break
			end
			task.wait()
		end
	end)
end

return Chunky
