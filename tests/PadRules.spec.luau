--!strict
--[[
	Where a gamepad's selection may stand (`Shared/Util/PadRules`, used by
	`UI/PadFocus`). Found on a console run-through, 2026-12-01: on the title
	the selection sat on the SETTINGS gear hidden under the picture, so A
	never began the adventure.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PadRules = require(ReplicatedStorage.Shared.Util.PadRules)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	t.test("a gamepad press takes over, a mouse or a key gives it back", function()
		t.isTrue(PadRules.mode(false, "Gamepad1"))
		t.isTrue(PadRules.mode(false, "Gamepad3"))
		t.isFalse(PadRules.mode(true, "Keyboard"))
		t.isFalse(PadRules.mode(true, "MouseMovement"))
		t.isFalse(PadRules.mode(true, "Touch"))
	end)

	t.test("a window gaining focus is not a change of device", function()
		-- a console reports Focus as the last input when the game comes forward
		t.isTrue(PadRules.mode(true, "Focus"))
		t.isFalse(PadRules.mode(false, "Focus"))
		t.isTrue(PadRules.mode(true, "TextInput"))
		t.isTrue(PadRules.mode(true, "None"))
	end)

	t.test("a television starts on the controller whatever was touched last", function()
		t.isTrue(PadRules.startsOnPad(true, false, true, true, false, "Focus"))
		t.isTrue(PadRules.startsOnPad(false, true, false, false, false, "None"))
		t.isTrue(PadRules.startsOnPad(false, true, true, true, false, "Gamepad1"))
		-- a controller left plugged into a computer is not in use
		t.isFalse(PadRules.startsOnPad(false, true, true, true, false, "MouseMovement"))
		t.isFalse(PadRules.startsOnPad(false, false, false, false, true, "Touch"))
	end)

	t.test("the screen drawn on top has the controller", function()
		local open = {
			{ order = 115, depth = 0, seq = 1 },
			{ order = 205, depth = 0, seq = 2 },
			{ order = 45, depth = 0, seq = 3 },
		}
		t.equal(PadRules.top(open), 2)
		t.equal(PadRules.top({}), nil)
	end)

	t.test("on one layer the card inside wins, then the one put up last", function()
		t.equal(
			PadRules.top({
				{ order = 115, depth = 1, seq = 1 },
				{ order = 115, depth = 0, seq = 2 },
			}),
			1,
			"the item card over its grid"
		)
		t.equal(
			PadRules.top({
				{ order = 150, depth = 0, seq = 4 },
				{ order = 150, depth = 0, seq = 9 },
			}),
			2
		)
	end)

	t.test("the selection starts in reading order, never on the way out", function()
		local choices = {
			{ x = 24, y = 24, w = 136, h = 104, cancel = true },
			{ x = 900, y = 300, w = 200, h = 80, cancel = false },
			{ x = 300, y = 310, w = 200, h = 80, cancel = false },
			{ x = 300, y = 700, w = 200, h = 80, cancel = false },
		}
		t.equal(PadRules.first(choices, 60), 3, "leftmost of the top row")
		-- a first A must not close the screen that just opened
		t.isFalse(choices[PadRules.first(choices, 60) :: number].cancel)
	end)

	t.test("the way out is chosen only when it is all there is", function()
		t.equal(PadRules.first({ { x = 0, y = 0, w = 50, h = 50, cancel = true } }, 60), 1)
		t.equal(PadRules.first({}, 60), nil)
		t.equal(
			PadRules.first({ { x = 0, y = 0, w = 0, h = 0, cancel = false } }, 60),
			nil,
			"nothing with a size"
		)
	end)

	t.test("after a redraw the selection stays where it stood", function()
		local choices = {
			{ x = 250, y = 167, w = 229, h = 80, cancel = false },
			{ x = 263, y = 560, w = 167, h = 78, cancel = false },
			{ x = 1336, y = 848, w = 330, h = 77, cancel = false },
		}
		-- stood on the second (its middle), which was drawn again a little lower
		t.equal(PadRules.nearest(choices, 346, 590), 2)
		t.equal(PadRules.nearest(choices, 1500, 880), 3)
		t.equal(PadRules.nearest({}, 0, 0), nil)
	end)

	t.test("a dimmer that fills the screen is not a button to stand on", function()
		t.isTrue(PadRules.backdrop(1920, 1080, 1920, 1080))
		t.isTrue(PadRules.backdrop(1920, 600, 1920, 1080))
		t.isFalse(PadRules.backdrop(600, 110, 1920, 1080), "a wide button")
		t.isFalse(PadRules.backdrop(900, 500, 1920, 1080), "a card")
	end)

	t.test("B closes what is open, then leaves the lobby's buttons, else nothing", function()
		t.equal(PadRules.back(true, true, false), "close")
		-- a screen with no way out (a reward to take) is not closed by B
		t.equal(PadRules.back(true, false, false), "none")
		t.equal(PadRules.back(true, false, true), "none")
		t.equal(PadRules.back(false, false, true), "leave")
		t.equal(PadRules.back(false, false, false), "none")
	end)

	t.test("a PlayStation's buttons are called by their own names", function()
		t.equal(PadRules.word("ButtonA", "A"), "A")
		t.equal(PadRules.word("ButtonCross", "A"), "X")
		t.equal(PadRules.word("ButtonTriangle", "Y"), "TRIANGLE")
		-- a controller Roblox names some other way keeps the word it had
		t.equal(PadRules.word("", "A"), "A")
		t.equal(PadRules.word("Something", "Y"), "Y")
	end)

	t.test("a tap is not a hold", function()
		t.equal(PadRules.held(10, 10), 0)
		t.isTrue(PadRules.held(10, 10.15) < 1, "a tap of B, which closes screens")
		t.equal(PadRules.held(10, 10 + PadRules.HOLD), 1)
		t.equal(PadRules.held(10, 20), 1)
		-- long enough that a tap never skips, short enough to be worth holding
		t.isTrue(PadRules.HOLD >= 0.5 and PadRules.HOLD <= 1.5)
	end)

	t.test("a television's margin clears overscan and leaves the HUD its size", function()
		t.isTrue(PadRules.TV_MARGIN >= 0.02, "inside a set that cuts 2% off each edge")
		t.isTrue(PadRules.TV_MARGIN * 2 <= 0.1, "no more than a tenth smaller")
	end)

	t.test("the D-pad reaches the lobby's buttons only when the player is free", function()
		t.isTrue(PadRules.mayMenu(true, true, false, false))
		t.isFalse(PadRules.mayMenu(false, true, false, false), "a mouse player")
		t.isFalse(PadRules.mayMenu(true, false, false, false), "in a fight")
		t.isFalse(PadRules.mayMenu(true, true, true, false), "a screen is open")
		t.isFalse(PadRules.mayMenu(true, true, false, true), "the title or class select")
	end)
end
