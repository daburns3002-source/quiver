--!strict
--[[
	The UI's colours: **Midnight cyan** (owner, 2026-12-04, of four looks
	drawn from a store screen he pointed at, "i like b", then "make the
	other screens also match that").

	Navy panels with a glowing cyan edge, a blue title plate, a cyan close
	orb, blue and purple buttons beside leaf-green PLAY and sunny gold,
	light words on dark grounds, rarity tiles in deep washes of their
	colour. It replaced Lagoon (2026-11-12: mint-white panels, a sea-blue
	header, teal and coral buttons).
	`UI/Chunky` and `UI/Kit` draw from this file, so every screen built on
	them moves together; a screen takes its colours from the kit, never from
	a hex of its own.

	**Readable is a rule, not a taste**: small words stand 4.5:1 against
	their ground and big ones (headers, button words, the X) 3:1.
	`Util/UiContrast` lists every words-on-ground pair the kit draws and
	`tests/UiPalette.spec` holds each to its number. Three things follow
	from that and must stay:

	- a button's face is lit only between its two listed colours and striped
	  with a faint *dark* wash (`stripe`, `stripeStrength`); a lighter top or
	  a white stripe drops white words under 3:1;
	- words on a panel, a card, a tab, a pill or a chip are light (`ink`) on
	  a dark ground; dark words (`inkDark`) only on sunny gold and the TIP tag;
	- the two tip highlights differ by hue, not brightness.

	Data only: what a colour needs worked out (a face for a colour that is
	not the kit's own, a contrast) is `Util/UiContrast`'s.
]]

local UiPalette = {}

--[[ A coloured piece with words on it: lit from `top` to `bottom`, the
     words in `text` with `stroke` round them (none when nil), the piece
     itself outlined in `edge`. ]]
export type Face = {
	top: Color3,
	bottom: Color3,
	text: Color3,
	stroke: Color3?,
	edge: Color3,
}

--[[ A rarity's tile: a deep wash from `top` to `bottom` in a bright `frame`. ]]
export type Tile = { top: Color3, bottom: Color3, frame: Color3 }

local function hex(code: string): Color3
	return Color3.fromRGB(
		tonumber(string.sub(code, 2, 3), 16) :: number,
		tonumber(string.sub(code, 4, 5), 16) :: number,
		tonumber(string.sub(code, 6, 7), 16) :: number
	)
end

local WHITE = hex("#FFFFFF")

--[[ Outlines, and the stroke round the kit's white words. ]]
UiPalette.edge = hex("#08142B")
--[[ Words on a panel or a card, unstroked; `inkSoft` for the small grey ones. ]]
UiPalette.ink = hex("#EAF6FF")
UiPalette.inkSoft = hex("#A9CBE3")
--[[ Dark words, on the few light pieces left: sunny gold, the TIP tag. ]]
UiPalette.inkDark = hex("#123A52")
UiPalette.white = WHITE
UiPalette.panelTop = hex("#1C3561")
UiPalette.panelBottom = hex("#0E1B36")
UiPalette.card = hex("#14284D")
--[[ The glow round a panel's edge, a well's rim and the close orb. ]]
UiPalette.glow = hex("#53D8FF")
--[[ The diagonal stripes on a header or a button: this colour, this solid
     at a band's middle. ]]
UiPalette.stripe = hex("#08142B")
UiPalette.stripeStrength = 0.10

local function face(top: string, bottom: string, text: Color3, stroke: string?): Face
	return {
		top = hex(top),
		bottom = hex(bottom),
		text = text,
		stroke = if stroke then hex(stroke) else nil,
		edge = if stroke then hex(stroke) else UiPalette.edge,
	}
end

UiPalette.header = face("#3F8FE0", "#2463A8", WHITE, "#08142B")
--[[ Green means go: PLAY, EQUIP, CLAIM. ]]
UiPalette.go = face("#35A345", "#2A8F3B", WHITE, "#114A1C")
--[[ A screen's main action: sunny, with dark words and no stroke. ]]
UiPalette.primary = face("#FFD95E", "#FFC53A", UiPalette.inkDark, nil)
--[[ The second button (CLOSE, an arrow): teal. ]]
UiPalette.secondary = face("#3A86D6", "#2463A8", WHITE, "#0B2A52")
--[[ A station's button: coral. ]]
UiPalette.action = face("#8A63E6", "#6A45C8", WHITE, "#2A145E")
--[[ The X, a badge's number, a way out. ]]
UiPalette.danger = face("#E5536B", "#D03F5A", WHITE, "#6E1426")
--[[ Gems and Soulstones (not on the owner's sheet; made to the same rules). ]]
UiPalette.gems = face("#8B6FD6", "#7A5CC8", WHITE, "#33206E")
--[[ A button that cannot be pressed yet (the same). ]]
UiPalette.off = face("#5A6E8C", "#4A5D7A", WHITE, "#1C2A40")

UiPalette.tabOn = hex("#2B72C0")
UiPalette.tabOnText = WHITE
UiPalette.tabOff = hex("#1A3054")
UiPalette.tabOffText = UiPalette.inkSoft
UiPalette.pill = hex("#0B1830")
UiPalette.pillText = UiPalette.ink
UiPalette.chip = hex("#0B1830")
UiPalette.chipText = UiPalette.ink
--[[ A tip's two highlights on a panel: the thing to press, and what it does. ]]
UiPalette.tipControl = hex("#FFC070")
UiPalette.tipAction = hex("#D9C2FF")
--[[ The TIP tag on the loading screen's plate. ]]
UiPalette.tag = hex("#FFC53A")
UiPalette.tagText = UiPalette.inkDark
--[[ The dark inside of a bar, and the bright fill that reads on it. ]]
UiPalette.trough = hex("#050C1C")
UiPalette.barFill = hex("#5FD6FF")

local function tile(top: string, bottom: string, frame: string): Tile
	return { top = hex(top), bottom = hex(bottom), frame = hex(frame) }
end

UiPalette.rarity = {
	Common = tile("#3B4C68", "#222E45", "#8FA2BF"),
	Uncommon = tile("#1E7A42", "#0F4426", "#5EE07A"),
	Rare = tile("#1E62AE", "#0F3466", "#4FB4FF"),
	Epic = tile("#6038B4", "#331A73", "#A66CF2"),
	Legendary = tile("#A8731A", "#5E3B06", "#FFC23A"),
	Mythic = tile("#A6307E", "#4C1452", "#FF4FB0"),
} :: { [string]: Tile }

--[[ The merge tiers' badge, a letter in the bottom left of a weapon's or a
     pet's tile (owner, 2026-11-12: "a letter at the bottom left that is
     colored as well that indicates which merge level the gear and pets
     are"), one colour a tier: bronze, steel, gold and ruby, the order of a
     podium with S above it. None is a rarity's frame colour, so the letter
     is never read as the rarity. Small words: each stands 4.5:1. ]]
UiPalette.tier = {
	C = face("#A35F2B", "#8F4F22", WHITE, "#4A260C"),
	B = face("#527391", "#456480", WHITE, "#1D3246"),
	A = face("#FFD95E", "#FFC53A", UiPalette.inkDark, nil),
	S = face("#D2315A", "#BC2550", WHITE, "#5C0F25"),
} :: { [string]: Face }

return table.freeze(UiPalette)
