--!strict
--[[
	The hatch reveal's layout (`Util/RevealLayout`): on a phone held upright
	the eggs and chests fill the screen (owner, 2026-12-02: "make the models
	on the phone bigger"), and nothing they show falls off it; a wider screen
	is as it was.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RevealLayout = require(ReplicatedStorage.Shared.Util.RevealLayout)
local TestRunner = require(script.Parent.TestRunner)

-- whole screens in points, held upright: iPhone 17 Pro, Galaxy A06, iPhone SE, an iPad
local UPRIGHT = { { 402, 874 }, { 360, 800 }, { 375, 667 }, { 768, 1024 } }

return function(t: TestRunner.Helper)
	t.test("a wider screen keeps the computer's layout", function()
		for _, size in { { 1920, 1080 }, { 1280, 720 }, { 874, 402 }, { 1024, 768 } } do
			local one = RevealLayout.place(1, size[1], size[2])
			t.equal(one.zoom, 1)
			t.equal(one.spots[1].x, 960)
			t.equal(one.spots[1].y, 470)
			local three = RevealLayout.place(3, size[1], size[2])
			t.equal(three.zoom, 1)
			t.equal(three.spots[1].x, 400)
			t.equal(three.spots[3].x, 1520)
			t.equal(three.spots[2].y, 450)
			t.equal(three.special.w, 1300)
		end
	end)

	t.test("upright, every egg with its banner, name and odds is on screen", function()
		for _, size in UPRIGHT do
			for _, count in { 1, 3 } do
				local layout = RevealLayout.place(count, size[1], size[2])
				local reach = if count == 1 then RevealLayout.reach.one else RevealLayout.reach.many
				local view = layout.view
				local label = `{count} on {size[1]}x{size[2]}`
				t.isTrue(layout.zoom >= 1, `{label}: zoomed out`)
				t.equal(#layout.spots, count, label)
				-- the canvas's view has the screen's shape
				t.near(
					(view.bottom - view.top) / (view.right - view.left),
					size[2] / size[1],
					1e-6,
					label
				)
				for i, spot in layout.spots do
					t.isTrue(
						spot.x - reach.half >= view.left - 1e-6,
						`{label}: egg {i} past the left`
					)
					t.isTrue(
						spot.x + reach.half <= view.right + 1e-6,
						`{label}: egg {i} past the right`
					)
					t.isTrue(
						spot.y - reach.above >= view.top - 1e-6,
						`{label}: egg {i} past the top`
					)
					t.isTrue(
						spot.y + reach.below <= view.bottom + 1e-6,
						`{label}: egg {i} past the bottom`
					)
					local next_ = layout.spots[i + 1]
					if next_ then
						t.isTrue(
							spot.y + reach.below < next_.y - reach.above,
							`{label}: eggs {i} and {i + 1} overlap`
						)
					end
				end
				local line = layout.special
				t.isTrue(
					line.x - line.w / 2 >= view.left and line.x + line.w / 2 <= view.right,
					`{label}: line too wide`
				)
				t.isTrue(
					line.y <= view.bottom and line.y >= layout.spots[count].y + reach.below,
					`{label}: line misplaced`
				)
			end
		end
	end)

	t.test(
		"upright, one egg is over twice as big as the strip made it, three about twice",
		function()
			for _, size in UPRIGHT do
				local w = size[1]
				if size[2] / w > 1.6 then
					local one = RevealLayout.place(1, w, size[2])
					local three = RevealLayout.place(3, w, size[2])
					-- points across: the egg's share of the canvas times the canvas's width
					local oneBefore = 480 / 1920 * w
					local threeBefore = 330 / 1920 * w
					t.isTrue(
						one.size / 1920 * one.zoom * w >= 2 * oneBefore,
						`one on {w}: {one.zoom}`
					)
					t.isTrue(
						three.size / 1920 * three.zoom * w >= 1.7 * threeBefore,
						`three on {w}: {three.zoom}`
					)
				end
			end
		end
	)
end
