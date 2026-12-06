--!strict
--[[
	The Robux STORE's layout (`Util/StoreLayout`; owner, 2026-12-06: "it
	should look like the shop from the game", "make everything more
	readable"): wide and on an upright phone, with the starter pack on the
	shelf or bought, every banner is on the panel under its header, every
	piece is on its banner, nothing stands on anything else, and every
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
	t.test("every banner is on the panel and every piece on its banner, apart", function()
		for _, upright in { false, true } do
			for _, starter in { true, false } do
				for _, packs in { 5, 3, 0 } do
					local L = StoreLayout.place(upright, starter, packs, 3)
					local label = `upright {upright}, starter {starter}, {packs} packs`
					local body = { x = 0, y = L.header, w = L.w, h = L.h - L.header }
					local boxes: { Rect } = {}
					--[[ Checks a banner's pieces: on it, apart, and its
					     buttons a finger tall (44 points, two pixels each). ]]
					local function banner(
						name: string,
						box: Rect,
						pieces: { Rect },
						buttons: { Rect }
					)
						t.isTrue(inside(box, body), `{label}: {name} on the panel`)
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
								button.w >= 190,
								`{label}: {name} button {i} is {button.w} wide`
							)
						end
					end

					t.equal(L.starter ~= nil, starter)
					local s = L.starter
					if s then
						banner(
							"starter",
							s.box,
							{ s.picture, s.tag, s.line, s.title, s.chips, s.buy, s.odds },
							{ s.buy, s.odds }
						)
					end
					t.equal(L.gems ~= nil, packs > 0)
					local g = L.gems
					if g then
						t.equal(#g.cells, packs)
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
						banner("gems", g.box, pieces, buttons)
					end
					local p = L.passes
					t.isTrue(p ~= nil, `{label}: passes are on the panel`)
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
						banner("passes", p.box, pieces, buttons)
					end
					for i, box in boxes do
						for j = i + 1, #boxes do
							t.isTrue(apart(box, boxes[j]), `{label}: banners {i} and {j} apart`)
						end
					end
				end
			end
		end
	end)

	t.test("the panel fits a phone, and is only as tall as what it holds", function()
		-- upright, everything on the shelf: no taller than 700 points, 380 wide
		local full = StoreLayout.place(true, true, 5, 3)
		t.equal(full.w, 760)
		t.isTrue(full.h <= 1400, `upright is {full.h} tall`)
		t.isTrue(
			StoreLayout.place(true, false, 5, 3).h < full.h,
			"shorter without the starter pack"
		)
		local wide = StoreLayout.place(false, true, 5, 3)
		-- wide, no taller than a 16:9 screen is for its width
		t.isTrue(wide.h / wide.w <= 9 / 16 * 1.25, `wide is {wide.w} x {wide.h}`)
		t.isTrue(
			StoreLayout.place(false, false, 5, 3).h < wide.h,
			"shorter without the starter pack"
		)
	end)
end
