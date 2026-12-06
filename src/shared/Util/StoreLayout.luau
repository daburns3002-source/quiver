--!strict
--[[
	Where everything stands on the Robux STORE (`UI/RobuxStore`; owner,
	2026-12-06, with a shop they liked open: "it should look like the shop
	from the game", "make everything more readable"): one panel, and down it
	a wide banner for each kind of thing sold. A banner has its picture at
	the left, its name across the top, and a row of what can be bought, each
	over its own green button: the STARTER PACK with what it gives, GEMS with
	a column a pack, PASSES with a column a pass. Everything is on show at
	once, with no tabs to look behind.

	The boxes are in sheet pixels, two to a point (`UI/Chunky.pointSheet`):
	1500 wide, or 760 on a phone held upright, where the gem packs stand
	three to a row. The panel is as tall as what it holds. Nothing here
	draws: it is checked on its own (`tests/StoreLayout.spec`).
]]

local StoreLayout = {}

export type Rect = { x: number, y: number, w: number, h: number }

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
export type Pack = { flag: Rect, amount: Rect, buy: Rect }
export type Gems = { box: Rect, picture: Rect?, title: Rect, cells: { Pack } }
export type Pass = { icon: Rect, name: Rect, gives: Rect, line: Rect, buy: Rect }
export type Passes = { box: Rect, title: Rect, cells: { Pass } }

export type Layout = {
	w: number,
	h: number,
	header: number,
	starter: Starter?,
	gems: Gems?,
	passes: Passes?,
}

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
end

local function wide(starter: boolean, packs: number, passes: number): Layout
	local W, pad, header, gap = 1500, 30, 104, 20
	local inner = W - 2 * pad
	local x, y = pad, header + 24
	local out: Layout = { w = W, h = 0, header = header, starter = nil, gems = nil, passes = nil }
	if starter then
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
	if packs > 0 then
		local cells: { Pack } = {}
		local left, room, between = x + 250, inner - 250 - 24, 14
		local cw = (room - (packs - 1) * between) / packs
		for i = 1, packs do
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
	if passes > 0 then
		local cells: { Pass } = {}
		local left, room, between = x + 24, inner - 48, 16
		local cw = (room - (passes - 1) * between) / passes
		for i = 1, passes do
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
	out.h = y - gap + 30
	return out
end

local function tall(starter: boolean, packs: number, passes: number): Layout
	local W, pad, header, gap = 760, 24, 96, 16
	local inner = W - 2 * pad
	local x, y = pad, header + 20
	local out: Layout = { w = W, h = 0, header = header, starter = nil, gems = nil, passes = nil }
	if starter then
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
	if packs > 0 then
		-- three to a row, a short last row in the middle
		local per, between, rowH = 3, 12, 196
		local room = inner - 32
		local cw = (room - (per - 1) * between) / per
		local rows = math.ceil(packs / per)
		local cells: { Pack } = {}
		for i = 1, packs do
			local line, col = (i - 1) // per, (i - 1) % per
			local onLine = math.min(per, packs - line * per)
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
	if passes > 0 then
		local cells: { Pass } = {}
		local room, between = inner - 32, 12
		local cw = (room - (passes - 1) * between) / passes
		for i = 1, passes do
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
	out.h = y - gap + 26
	return out
end

--[[ The STORE for a screen held `upright` or not, with the starter pack on
     the shelf or not, `packs` gem packs and `passes` passes. ]]
function StoreLayout.place(
	upright: boolean,
	starter: boolean,
	packs: number,
	passes: number
): Layout
	return if upright then tall(starter, packs, passes) else wide(starter, packs, passes)
end

return table.freeze(StoreLayout)
