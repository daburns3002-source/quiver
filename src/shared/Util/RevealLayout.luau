--!strict
--[[
	Where the eggs or chests of a hatch stand on the reveal's 1920 x 1080
	canvas (`UI/Reveal`), and how far the canvas is zoomed for the screen.

	The canvas is fitted to the screen at 16:9. On a phone held upright that
	made it a strip across the middle, a quarter of the screen tall: one egg
	about 100 points across, three about 70 (owner, 2026-12-02: "make the
	models on the phone bigger", "the icons and the eggs and chests
	themselves"). On a screen taller than wide the canvas is now zoomed in
	until what a hatch shows (each egg or chest with its banner, name and
	odds) fills the screen's width or height, and three stand in a column
	rather than a row. Only confetti and the edges of the light rays fall
	outside the screen. Wider screens are as they were: zoom 1, the spots
	of the 1920 x 1080 layout.
]]

local RevealLayout = {}

export type Spot = { x: number, y: number }

export type Box = { left: number, top: number, right: number, bottom: number }

export type Layout = {
	--[[ The canvas's width over the screen's: 1, or more on an upright
	     screen. The canvas stays 16:9 and centred. ]]
	zoom: number,
	--[[ Each egg's or chest's centre, canvas pixels. ]]
	spots: { Spot },
	--[[ An egg's or chest's size, canvas pixels. ]]
	size: number,
	--[[ The part of the canvas the screen shows, canvas pixels. ]]
	view: Box,
	--[[ The line a Mythic says while it builds: its centre and width. ]]
	special: { x: number, y: number, w: number },
}

local W, H = 1920, 1080

--[[ What one egg or chest shows, in canvas pixels from its centre: as wide
     as its name, from the top of the egg to its odds under the banner
     (`UI/Reveal`'s banner and name sizes; one alone is bigger). ]]
RevealLayout.reach = table.freeze({
	one = table.freeze({ size = 480, half = 360, above = 240, below = 565 }),
	many = table.freeze({ size = 330, half = 250, above = 165, below = 385 }),
})

--[[ Room kept round what is shown on an upright screen, canvas pixels, and
     between eggs in a column. The Mythic's line takes `line` under them. ]]
local PAD = 40
local GAP = 40
local LINE = 110

--[[ The layout for `count` eggs or chests on a screen `w` x `h` (any units). ]]
function RevealLayout.place(count: number, w: number, h: number): Layout
	local single = count <= 1
	local reach = if single then RevealLayout.reach.one else RevealLayout.reach.many
	if w <= 0 or h <= w then
		local spots: { Spot } = {}
		for index = 1, math.max(count, 1) do
			table.insert(spots, {
				x = if single then 960 else 960 + (index - 2) * 560,
				y = if single then 470 else 450,
			})
		end
		local tall = W * h / math.max(w, 1)
		return {
			zoom = 1,
			spots = spots,
			size = reach.size,
			view = {
				left = 0,
				top = 540 - math.max(tall, H) / 2,
				right = W,
				bottom = 540 + math.max(tall, H) / 2,
			},
			special = { x = 960, y = 960, w = 1300 },
		}
	end
	-- upright: one, or a column
	local n = math.max(count, 1)
	local each = reach.above + reach.below
	local step = each + GAP
	local wide = 2 * reach.half + 2 * PAD
	local high = (n - 1) * step + each + LINE + 2 * PAD
	local aspect = h / w
	--[[ The zoom that fits the width, unless that would run past the
	     screen's height; never less than 1. ]]
	local zoom = math.max(1, math.min(W / wide, W * aspect / high))
	-- centred on the canvas's middle, the Mythic's line included
	local first = 540 - ((n - 1) * step + reach.below + LINE - reach.above) / 2
	local spots: { Spot } = {}
	for index = 1, n do
		table.insert(spots, { x = 960, y = first + (index - 1) * step })
	end
	local viewW, viewH = W / zoom, W * aspect / zoom
	return {
		zoom = zoom,
		spots = spots,
		size = reach.size,
		view = {
			left = 960 - viewW / 2,
			top = 540 - viewH / 2,
			right = 960 + viewW / 2,
			bottom = 540 + viewH / 2,
		},
		special = {
			x = 960,
			y = spots[n].y + reach.below + LINE / 2,
			w = math.min(1300, viewW - 2 * PAD),
		},
	}
end

return RevealLayout
