--!strict
--[[
	Where everything stands on the Robux STORE (`UI/RobuxStore`; owner,
	2026-12-06, with a shop they liked open: "it should look like the shop
	from the game", "make everything more readable"): one panel, and down it
	a wide banner for each kind of thing sold. A banner has its name across
	the top and what can be bought under it, each over its own green button:
	DEALS with a card a bundle, the STARTER PACK with what it gives, CLASS
	BUNDLES with a card a class, GEMS with a column a pack, PASSES with a
	column a pass. There are no tabs to look behind. Over them all, until it
	is opened, stands the FREE CHEST (`Config/FreeChest`; owner, 2026-12-07):
	its picture, its three steps side by side, what it gives and its button.

	Since the deals and the class bundles (same day) the banners are taller
	than a screen, so they stand on a strip that scrolls inside the panel:
	`view` is the window on the panel, `content` the strip's height, and
	every banner's boxes are in the strip's own pixels, from its top.

	The boxes are in sheet pixels, two to a point (`UI/Chunky.pointSheet`):
	1500 wide, or 760 on a phone held upright, where the gem packs stand
	three to a row, the class bundles two and the deals one. The panel is as
	tall as what it holds and no taller than a screen. Nothing here draws:
	it is checked on its own (`tests/StoreLayout.spec`).
]]

local StoreLayout = {}

export type Rect = { x: number, y: number, w: number, h: number }

--[[ What is on the shelf, to lay out. ]]
export type Shelf = {
	--[[ The FREE CHEST, until it is opened. ]]
	free: boolean?,
	starter: boolean,
	deals: number,
	classes: number,
	packs: number,
	passes: number,
}

--[[ The FREE CHEST: `steps` are LIKE, FAVORITE and JOIN, left to right. ]]
export type Free = {
	box: Rect,
	picture: Rect,
	title: Rect,
	line: Rect,
	steps: { Rect },
	gives: Rect,
	claim: Rect,
}
export type Deal = { box: Rect, picture: Rect, flag: Rect, name: Rect, gives: Rect, buy: Rect }
export type Deals = {
	box: Rect,
	title: Rect,
	line: Rect,
	eggOdds: Rect,
	crateOdds: Rect,
	cells: { Deal },
}
export type Starter = {
	box: Rect,
	picture: Rect,
	tag: Rect,
	line: Rect,
	title: Rect,
	chips: Rect,
	buy: Rect,
	odds: Rect,
}
export type Class = {
	box: Rect,
	tile: Rect,
	name: Rect,
	weapon: Rect,
	flag: Rect,
	gives: Rect,
	buy: Rect,
}
export type Classes = { box: Rect, title: Rect, line: Rect, cells: { Class } }
export type Pack = { flag: Rect, amount: Rect, buy: Rect }
export type Gems = { box: Rect, picture: Rect?, title: Rect, cells: { Pack } }
export type Pass = { icon: Rect, name: Rect, gives: Rect, line: Rect, buy: Rect }
export type Passes = { box: Rect, title: Rect, cells: { Pass } }

export type Layout = {
	w: number,
	h: number,
	header: number,
	--[[ The scrolling window on the panel, and the height of the strip of
	     banners inside it (never less than the window's). ]]
	view: Rect,
	content: number,
	free: Free?,
	deals: Deals?,
	starter: Starter?,
	classes: Classes?,
	gems: Gems?,
	passes: Passes?,
}

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
end

--[[ A class bundle's card, the same wide and upright: its Mythic's tile
     with the class named beside it (clear of the tile's glow), the weapon's
     name across the card under them, what else it gives, and its button. ]]
local CLASS_CARD = 322
local function classCard(cx: number, cy: number, cw: number): Class
	return {
		box = rect(cx, cy, cw, CLASS_CARD),
		tile = rect(cx + 14, cy + 14, 116, 116),
		name = rect(cx + 152, cy + 20, cw - 164, 48),
		flag = rect(cx + 152, cy + 78, math.min(cw - 164, 170), 36),
		weapon = rect(cx + 12, cy + 138, cw - 24, 34),
		gives = rect(cx + 12, cy + 178, cw - 24, 50),
		buy = rect(cx + 12, cy + 236, cw - 24, 76),
	}
end

--[[ Finishes a layout whose banners end at `y` on the strip: the window
     is as tall as the strip, up to `most` for the whole panel. ]]
local function finish(out: Layout, y: number, gap: number, foot: number, most: number): Layout
	out.content = y - gap + 16
	local window = math.min(out.content, most - out.header - foot)
	out.view = rect(0, out.header, out.w, window)
	out.h = out.header + window + foot
	return out
end

local function blank(w: number, header: number): Layout
	return {
		w = w,
		h = 0,
		header = header,
		view = rect(0, header, w, 0),
		content = 0,
		free = nil,
		deals = nil,
		starter = nil,
		classes = nil,
		gems = nil,
		passes = nil,
	}
end

local function wide(on: Shelf): Layout
	local W, pad, header, gap = 1500, 30, 104, 20
	local inner = W - 2 * pad
	local x, y = pad, 16
	local out = blank(W, header)
	if on.free then
		-- its three steps across the middle, its button where the starter's is
		local left, room, between = x + 250, 790, 14
		local sw = (room - 2 * between) / 3
		local steps: { Rect } = {}
		for i = 1, 3 do
			table.insert(steps, rect(left + (i - 1) * (sw + between), y + 82, sw, 66))
		end
		out.free = {
			box = rect(x, y, inner, 236),
			picture = rect(x + 24, y + 18, 200, 200),
			title = rect(x + 250, y + 12, 400, 60),
			line = rect(x + 666, y + 22, 700, 40),
			steps = steps,
			gives = rect(x + 250, y + 160, 790, 60),
			claim = rect(x + 1070, y + 92, 346, 124),
		}
		y += 236 + gap
	end
	if on.deals > 0 then
		-- three to a row; a short last row's cards fill it
		local per, between, cardH, rowGap = 3, 14, 232, 12
		local left, room = x + 24, inner - 48
		local rows = math.ceil(on.deals / per)
		local cells: { Deal } = {}
		for i = 1, on.deals do
			local line, col = (i - 1) // per, (i - 1) % per
			local onLine = math.min(per, on.deals - line * per)
			local cw = (room - (onLine - 1) * between) / onLine
			local cx, cy = left + col * (cw + between), y + 84 + line * (cardH + rowGap)
			table.insert(cells, {
				box = rect(cx, cy, cw, cardH),
				picture = rect(cx + 12, cy + 12, 116, 116),
				flag = rect(cx + 140, cy + 12, 180, 30),
				name = rect(cx + 140, cy + 46, cw - 152, 40),
				gives = rect(cx + 140, cy + 90, cw - 152, 44),
				buy = rect(cx + 12, cy + 140, cw - 24, 80),
			})
		end
		local h = 84 + rows * cardH + (rows - 1) * rowGap + 16
		out.deals = {
			box = rect(x, y, inner, h),
			title = rect(x + 24, y + 12, 300, 60),
			line = rect(x + 340, y + 22, 580, 40),
			eggOdds = rect(x + inner - 24 - 230 - 14 - 230, y + 12, 230, 60),
			crateOdds = rect(x + inner - 24 - 230, y + 12, 230, 60),
			cells = cells,
		}
		y += h + gap
	end
	if on.starter then
		out.starter = {
			box = rect(x, y, inner, 236),
			picture = rect(x + 24, y + 18, 200, 200),
			tag = rect(x + 250, y + 14, 230, 42),
			line = rect(x + 496, y + 16, 420, 38),
			title = rect(x + 250, y + 60, 780, 64),
			chips = rect(x + 250, y + 136, 780, 82),
			buy = rect(x + 1070, y + 92, 346, 124),
			odds = rect(x + 1196, y + 18, 220, 60),
		}
		y += 236 + gap
	end
	if on.classes > 0 then
		-- a card a class, no wider than four across would be generous
		local between = 16
		local left, room = x + 24, inner - 48
		local cw = math.min((room - (on.classes - 1) * between) / on.classes, 460)
		local cells: { Class } = {}
		for i = 1, on.classes do
			table.insert(cells, classCard(left + (i - 1) * (cw + between), y + 84, cw))
		end
		local h = 84 + CLASS_CARD + 16
		out.classes = {
			box = rect(x, y, inner, h),
			title = rect(x + 24, y + 12, 560, 60),
			line = rect(x + 600, y + 22, 760, 40),
			cells = cells,
		}
		y += h + gap
	end
	if on.packs > 0 then
		local cells: { Pack } = {}
		local left, room, between = x + 250, inner - 250 - 24, 14
		local cw = (room - (on.packs - 1) * between) / on.packs
		for i = 1, on.packs do
			local cx = left + (i - 1) * (cw + between)
			table.insert(cells, {
				flag = rect(cx, y + 78, cw, 34),
				amount = rect(cx, y + 116, cw, 64),
				buy = rect(cx, y + 188, cw, 92),
			})
		end
		out.gems = {
			box = rect(x, y, inner, 292),
			picture = rect(x + 24, y + 46, 200, 200),
			title = rect(x + 250, y + 12, 600, 60),
			cells = cells,
		}
		y += 292 + gap
	end
	if on.passes > 0 then
		local cells: { Pass } = {}
		local left, room, between = x + 24, inner - 48, 16
		local cw = (room - (on.passes - 1) * between) / on.passes
		for i = 1, on.passes do
			local cx = left + (i - 1) * (cw + between)
			table.insert(cells, {
				icon = rect(cx + 8, y + 78, 108, 108),
				name = rect(cx + 126, y + 76, cw - 134, 46),
				gives = rect(cx + 126, y + 124, math.min(cw - 134, 240), 36),
				line = rect(cx + 126, y + 160, cw - 134, 30),
				buy = rect(cx, y + 196, cw, 84),
			})
		end
		out.passes = {
			box = rect(x, y, inner, 292),
			title = rect(x + 24, y + 12, 600, 60),
			cells = cells,
		}
		y += 292 + gap
	end
	-- no taller than a 16:9 screen is for its width
	return finish(out, y, gap, 30, 1040)
end

local function tall(on: Shelf): Layout
	local W, pad, header, gap = 760, 24, 96, 16
	local inner = W - 2 * pad
	local x, y = pad, 16
	local out = blank(W, header)
	if on.free then
		-- its steps in a row under what it gives, its button across the foot
		local left, room, between = x + 16, inner - 32, 10
		local sw = (room - 2 * between) / 3
		local steps: { Rect } = {}
		for i = 1, 3 do
			table.insert(steps, rect(left + (i - 1) * (sw + between), y + 180, sw, 72))
		end
		out.free = {
			box = rect(x, y, inner, 372),
			picture = rect(x + 16, y + 14, 156, 156),
			title = rect(x + 186, y + 12, 510, 56),
			line = rect(x + 186, y + 70, 510, 32),
			steps = steps,
			gives = rect(x + 186, y + 110, 510, 58),
			claim = rect(x + 16, y + 264, inner - 32, 92),
		}
		y += 372 + gap
	end
	if on.deals > 0 then
		-- one to a row: its picture, what it gives, and its button at the right
		local cardH, rowGap = 140, 10
		local cw = inner - 32
		local cells: { Deal } = {}
		for i = 1, on.deals do
			local cx, cy = x + 16, y + 112 + (i - 1) * (cardH + rowGap)
			table.insert(cells, {
				box = rect(cx, cy, cw, cardH),
				picture = rect(cx + 10, cy + 10, 120, 120),
				flag = rect(cx + 140, cy + 8, 180, 28),
				name = rect(cx + 140, cy + 38, 300, 40),
				gives = rect(cx + 140, cy + 84, 300, 46),
				buy = rect(cx + 452, cy + 30, cw - 464, 84),
			})
		end
		local h = 112 + on.deals * cardH + (on.deals - 1) * rowGap + 14
		out.deals = {
			box = rect(x, y, inner, h),
			title = rect(x + 16, y + 10, 280, 56),
			line = rect(x + 16, y + 68, 440, 32),
			eggOdds = rect(x + inner - 16 - 180 - 10 - 180, y + 8, 180, 60),
			crateOdds = rect(x + inner - 16 - 180, y + 8, 180, 60),
			cells = cells,
		}
		y += h + gap
	end
	if on.starter then
		out.starter = {
			box = rect(x, y, inner, 300),
			picture = rect(x + 16, y + 16, 170, 170),
			tag = rect(x + 200, y + 14, 220, 40),
			line = rect(x + 430, y + 16, 266, 36),
			title = rect(x + 200, y + 58, 496, 60),
			chips = rect(x + 200, y + 124, 496, 62),
			buy = rect(x + 16, y + 198, 470, 90),
			odds = rect(x + 500, y + 206, 196, 74),
		}
		y += 300 + gap
	end
	if on.classes > 0 then
		-- two to a row, a last one alone in the middle
		local per, between, cardH, rowGap = 2, 12, CLASS_CARD, 12
		local room = inner - 32
		local cw = (room - (per - 1) * between) / per
		local rows = math.ceil(on.classes / per)
		local cells: { Class } = {}
		for i = 1, on.classes do
			local line, col = (i - 1) // per, (i - 1) % per
			local onLine = math.min(per, on.classes - line * per)
			local start = x + 16 + (room - (onLine * cw + (onLine - 1) * between)) / 2
			table.insert(
				cells,
				classCard(start + col * (cw + between), y + 112 + line * (cardH + rowGap), cw)
			)
		end
		local h = 112 + rows * cardH + (rows - 1) * rowGap + 14
		out.classes = {
			box = rect(x, y, inner, h),
			title = rect(x + 16, y + 10, 560, 56),
			line = rect(x + 16, y + 68, 680, 32),
			cells = cells,
		}
		y += h + gap
	end
	if on.packs > 0 then
		-- three to a row, a short last row in the middle
		local per, between, rowH = 3, 12, 196
		local room = inner - 32
		local cw = (room - (per - 1) * between) / per
		local rows = math.ceil(on.packs / per)
		local cells: { Pack } = {}
		for i = 1, on.packs do
			local line, col = (i - 1) // per, (i - 1) % per
			local onLine = math.min(per, on.packs - line * per)
			local start = x + 16 + (room - (onLine * cw + (onLine - 1) * between)) / 2
			local cx, cy = start + col * (cw + between), y + 72 + line * rowH
			table.insert(cells, {
				flag = rect(cx, cy, cw, 30),
				amount = rect(cx, cy + 32, cw, 60),
				buy = rect(cx, cy + 96, cw, 88),
			})
		end
		local h = 72 + rows * rowH + 8
		out.gems = {
			box = rect(x, y, inner, h),
			picture = nil,
			title = rect(x + 16, y + 10, 500, 56),
			cells = cells,
		}
		y += h + gap
	end
	if on.passes > 0 then
		local cells: { Pass } = {}
		local room, between = inner - 32, 12
		local cw = (room - (on.passes - 1) * between) / on.passes
		for i = 1, on.passes do
			local cx = x + 16 + (i - 1) * (cw + between)
			table.insert(cells, {
				icon = rect(cx + (cw - 110) / 2, y + 72, 110, 110),
				name = rect(cx, y + 186, cw, 40),
				gives = rect(cx + (cw - math.min(cw, 200)) / 2, y + 228, math.min(cw, 200), 36),
				line = rect(cx, y + 266, cw, 52),
				buy = rect(cx, y + 324, cw, 84),
			})
		end
		out.passes = {
			box = rect(x, y, inner, 420),
			title = rect(x + 16, y + 10, 500, 56),
			cells = cells,
		}
		y += 420 + gap
	end
	-- no taller than a phone held upright: 700 points
	return finish(out, y, gap, 26, 1400)
end

--[[ The STORE for a screen held `upright` or not, with what is on its
     shelf. ]]
function StoreLayout.place(upright: boolean, on: Shelf): Layout
	return if upright then tall(on) else wide(on)
end

return table.freeze(StoreLayout)
