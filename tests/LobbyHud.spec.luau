--!strict
--[[
	The lobby HUD on a phone (`Config/LobbyHud`, `Util/LobbyBarRules`): its
	buttons are a finger's size, and the bottom bar, the station button over
	it and JUMP and SPRINT over that never touch one another or leave the
	screen, on every phone size (owner, 2026-12-02: "the buttons are
	overlapping on the phone").
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyBarRules = require(ReplicatedStorage.Shared.Util.LobbyBarRules)
local LobbyHud = require(ReplicatedStorage.Shared.Config.LobbyHud)
local TestRunner = require(script.Parent.TestRunner)

-- upright phones from the smallest Roblox runs on to a large one, and a tablet
local SIZES = {
	Vector2.new(320, 568),
	Vector2.new(360, 640),
	Vector2.new(360, 760),
	Vector2.new(375, 667),
	Vector2.new(390, 800),
	Vector2.new(402, 800),
	Vector2.new(440, 900),
	Vector2.new(768, 1000),
}

return function(t: TestRunner.Helper)
	t.test("PLAY and the station button are a finger's target", function()
		t.isTrue(LobbyHud.minTouch >= 56)
		t.isTrue(LobbyHud.playHeight >= LobbyHud.minTouch)
		t.isTrue(LobbyHud.stationHeight >= LobbyHud.minTouch)
		t.isTrue(LobbyHud.bar.disc >= 44)
	end)

	t.test("the bar's buttons are a finger wide and stay on the screen", function()
		for _, size in SIZES do
			local layout = LobbyBarRules.layout(size.X, size.Y)
			for _, name in LobbyBarRules.ORDER do
				local box = layout.slots[name]
				t.isTrue(box ~= nil, name)
				t.isTrue(box.w >= LobbyHud.minTouch, `{name} at {size}: {box.w} wide`)
				t.isTrue(box.x >= LobbyHud.bar.edge - 0.01, `{name} at {size}: left {box.x}`)
				t.isTrue(box.x + box.w <= size.X - LobbyHud.bar.edge + 0.01, `{name} at {size}`)
				t.isTrue(box.y + box.h <= size.Y, `{name} at {size}: under the bottom`)
			end
		end
	end)

	t.test("PLAY is the widest of the row", function()
		for _, size in SIZES do
			local layout = LobbyBarRules.layout(size.X, size.Y)
			t.isTrue(layout.slots.Play.w > layout.slots.Rewards.w, `at {size}`)
		end
	end)

	t.test("nothing in a phone's lobby touches anything else", function()
		for _, size in SIZES do
			local layout = LobbyBarRules.layout(size.X, size.Y)
			local jump, sprint = LobbyBarRules.jumpBoxes(layout, size.X, size.Y)
			local boxes: { { name: string, box: LobbyBarRules.Box } } = {
				{ name = "Prompt", box = layout.prompt },
				{ name = "Jump", box = jump },
				{ name = "Sprint", box = sprint },
			}
			for _, name in LobbyBarRules.ORDER do
				table.insert(boxes, { name = name, box = layout.slots[name] })
			end
			for i = 1, #boxes do
				for j = i + 1, #boxes do
					local a, b = boxes[i], boxes[j]
					t.isFalse(
						LobbyBarRules.touch(a.box, b.box, LobbyHud.bar.narrowGap - 1),
						`{a.name} and {b.name} at {size}`
					)
				end
			end
			-- clear of the coin pills and the boost banner under them
			t.isTrue(sprint.y > LobbyHud.gutter + LobbyHud.pillHeight * 2 + 40, `SPRINT at {size}`)
			t.isTrue(layout.prompt.y + layout.prompt.h < layout.top, `prompt at {size}`)
		end
	end)

	t.test("a phone, or any screen held upright, gets the bar", function()
		t.isTrue(LobbyBarRules.applies(402, 874, true))
		t.isTrue(LobbyBarRules.applies(874, 402, true))
		t.isTrue(LobbyBarRules.applies(768, 1024, false))
		t.isFalse(LobbyBarRules.applies(1920, 1080, false))
	end)
end
