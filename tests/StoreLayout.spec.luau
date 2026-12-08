--!strict
--[[
	The Robux STORE's layout (`Util/StoreLayout`; owner, 2026-12-06: "it
	should look like the shop from the game", "make everything more
	readable"): wide and on an upright phone, with the starter pack on the
	shelf or bought and any number of deals and class bundles left, every
	banner is on the strip that scrolls under the header, every piece is on
	its banner or its card, nothing stands on anything else, and every
	button is big enough for a finger.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoreLayout = require(ReplicatedStorage.Shared.Util.StoreLayout)
local TestRunner = require(script.Parent.TestRunner)

type Rect = StoreLayout.Rect

local function inside(a: Rect, b: Rect): boolean
	return a.x >= b.x and a.y >= b.y and a.x + a.w <= b.x + b.w and a.y + a.h <= b.y + b.h
end

local function apart(a: Rect, b: Rect): boolean
	return a.x + a.w <= b.x or b.x + b.w <= a.x or a.y + a.h <= b.y or b.y + b.h <= a.y
end

return function(t: TestRunner.Helper)
	t.test("every banner is on the strip and every piece on its banner, apart", function()
		for _, upright in { false, true } do
			for _, starter in { true, false } do
				for _, shelf in
					{
						{ deals = 5, classes = 4, packs = 5, free = true },
						{ deals = 2, classes = 3, packs = 3, free = false },
						{ deals = 4, classes = 1, packs = 5, free = true },
						{ deals = 0, classes = 0, packs = 0, free = true },
					}
				do
					local L = StoreLayout.place(upright, {
						free = shelf.free,
						starter = starter,
						deals = shelf.deals,
						classes = shelf.classes,
						packs = shelf.packs,
						passes = 3,
					})
					local label =
						`upright {upright}, starter {starter}, {shelf.deals} deals, {shelf.classes} classes, {shelf.packs} packs`
					-- the strip the banners stand on, in its own pixels
					local body = { x = 0, y = 0, w = L.w, h = L.content }
					local boxes: { Rect } = {}
					--[[ Checks a banner's pieces: on it, apart, and its
					     buttons a finger tall (44 points, two pixels each)
					     and `wide` across. ]]
					local function banner(
						name: string,
						box: Rect,
						pieces: { Rect },
						buttons: { Rect },
						wide: number
					)
						t.isTrue(inside(box, body), `{label}: {name} on the strip`)
						table.insert(boxes, box)
						for i, piece in pieces do
							t.isTrue(inside(piece, box), `{label}: {name} piece {i} on its banner`)
							for j = i + 1, #pieces do
								t.isTrue(
									apart(piece, pieces[j]),
									`{label}: {name} pieces {i} and {j} apart`
								)
							end
						end
						for i, button in buttons do
							t.isTrue(
								button.h >= 60,
								`{label}: {name} button {i} is {button.h} tall`
							)
							t.isTrue(
								button.w >= wide,
								`{label}: {name} button {i} is {button.w} wide`
							)
						end
					end

					t.equal(L.free ~= nil, shelf.free)
					local f = L.free
					if f then
						t.equal(#f.steps, 3, "LIKE, FAVORITE and JOIN")
						local pieces: { Rect } = { f.picture, f.title, f.line, f.gives, f.claim }
						local buttons: { Rect } = { f.claim }
						for _, step in f.steps do
							table.insert(pieces, step)
							table.insert(buttons, step)
						end
						banner("free chest", f.box, pieces, buttons, 190)
						-- over everything else on the strip
						t.equal(f.box.y, 16, `{label}: the free chest is first`)
					end
					t.equal(L.deals ~= nil, shelf.deals > 0)
					local d = L.deals
					if d then
						t.equal(#d.cells, shelf.deals)
						local cards: { Rect } = { d.title, d.line, d.eggOdds, d.crateOdds }
						for i, cell in d.cells do
							table.insert(cards, cell.box)
							-- a card is a banner of its own pieces
							banner(
								`deal {i}`,
								cell.box,
								{ cell.picture, cell.flag, cell.name, cell.gives, cell.buy },
								{ cell.buy },
								190
							)
							table.remove(boxes)
						end
						banner("deals", d.box, cards, { d.eggOdds, d.crateOdds }, 170)
					end
					t.equal(L.starter ~= nil, starter)
					local s = L.starter
					if s then
						banner(
							"starter",
							s.box,
							{ s.picture, s.tag, s.line, s.title, s.chips, s.buy, s.odds },
							{ s.buy, s.odds },
							190
						)
					end
					t.equal(L.classes ~= nil, shelf.classes > 0)
					local c = L.classes
					if c then
						t.equal(#c.cells, shelf.classes)
						local cards: { Rect } = { c.title, c.line }
						for i, cell in c.cells do
							table.insert(cards, cell.box)
							banner(`class {i}`, cell.box, {
								cell.tile,
								cell.name,
								cell.weapon,
								cell.flag,
								cell.gives,
								cell.buy,
							}, { cell.buy }, 190)
							table.remove(boxes)
							t.equal(cell.tile.w, cell.tile.h, "a Mythic's tile is square")
						end
						banner("classes", c.box, cards, {}, 0)
					end
					t.equal(L.gems ~= nil, shelf.packs > 0)
					local g = L.gems
					if g then
						t.equal(#g.cells, shelf.packs)
						local pieces: { Rect } = { g.title }
						local buttons: { Rect } = {}
						if g.picture then
							table.insert(pieces, g.picture)
						end
						for _, cell in g.cells do
							table.insert(pieces, cell.flag)
							table.insert(pieces, cell.amount)
							table.insert(pieces, cell.buy)
							table.insert(buttons, cell.buy)
						end
						banner("gems", g.box, pieces, buttons, 190)
					end
					local p = L.passes
					t.isTrue(p ~= nil, `{label}: passes are on the strip`)
					if p then
						t.equal(#p.cells, 3)
						local pieces: { Rect } = { p.title }
						local buttons: { Rect } = {}
						for _, cell in p.cells do
							table.insert(pieces, cell.icon)
							table.insert(pieces, cell.name)
							table.insert(pieces, cell.gives)
							table.insert(pieces, cell.line)
							table.insert(pieces, cell.buy)
							table.insert(buttons, cell.buy)
						end
						banner("passes", p.box, pieces, buttons, 190)
					end
					for i, box in boxes do
						for j = i + 1, #boxes do
							t.isTrue(apart(box, boxes[j]), `{label}: banners {i} and {j} apart`)
						end
					end
					-- the window is on the panel under its header, and no taller than the strip
					local panel = { x = 0, y = L.header, w = L.w, h = L.h - L.header }
					t.isTrue(inside(L.view, panel), `{label}: the window is on the panel`)
					t.isTrue(L.content >= L.view.h, `{label}: the strip fills its window`)
				end
			end
		end
	end)

	t.test("the panel fits a phone, and scrolls what does not fit", function()
		local everything = { starter = true, deals = 5, classes = 4, packs = 5, passes = 3 }
		-- upright, everything on the shelf: no taller than 700 points, 380 wide
		local full = StoreLayout.place(true, everything)
		t.equal(full.w, 760)
		t.isTrue(full.h <= 1400, `upright is {full.h} tall`)
		t.isTrue(full.content > full.view.h, "upright scrolls")
		local wide = StoreLayout.place(false, everything)
		-- wide, no taller than a 16:9 screen is for its width
		t.isTrue(wide.h / wide.w <= 9 / 16 * 1.25, `wide is {wide.w} x {wide.h}`)
		t.isTrue(wide.content > wide.view.h, "wide scrolls")
		for _, upright in { false, true } do
			local without = StoreLayout.place(
				upright,
				{ starter = false, deals = 5, classes = 4, packs = 5, passes = 3 }
			)
			t.isTrue(
				without.content < StoreLayout.place(upright, everything).content,
				"a shorter strip without the starter pack"
			)
			-- little enough on the shelf needs no scrolling, and the panel shrinks to it
			local few = StoreLayout.place(
				upright,
				{ starter = false, deals = 0, classes = 0, packs = 0, passes = 3 }
			)
			t.equal(few.content, few.view.h)
			t.isTrue(few.h < StoreLayout.place(upright, everything).h, "a shorter panel")
			-- the free chest is one banner more, until it is opened
			local withFree = StoreLayout.place(
				upright,
				{ free = true, starter = false, deals = 5, classes = 4, packs = 5, passes = 3 }
			)
			t.isTrue(withFree.content > without.content, "a longer strip with the free chest")
		end
	end)
end
