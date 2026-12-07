--!strict
--[[
	The boss's free retry (`Util/BossRetry`): once a level, only for a fall
	in a boss's room, and what the defeat screen says then.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossRetry = require(ReplicatedStorage.Shared.Util.BossRetry)
local EndScreenRules = require(ReplicatedStorage.Shared.Util.EndScreenRules)
local EndScreenTheme = require(ReplicatedStorage.Shared.Config.EndScreenTheme)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	t.test("a fall to a boss is taken back once a level", function()
		t.isTrue(BossRetry.perLevel >= 1)
		t.isTrue(BossRetry.owed({ dead = true, bossRoom = true, used = 0 }))
		t.isFalse(
			BossRetry.owed({ dead = true, bossRoom = true, used = BossRetry.perLevel }),
			"a second fall was taken back too"
		)
		t.isFalse(
			BossRetry.owed({ dead = true, bossRoom = false, used = 0 }),
			"a fall in a plain room was taken back"
		)
		t.isFalse(
			BossRetry.owed({ dead = false, bossRoom = true, used = 0 }),
			"a run still going was restarted"
		)
	end)

	t.test("the defeat screen says so", function()
		local look = EndScreenTheme.defeat
		t.equal(EndScreenRules.buttonWords(false, 1, nil, true), look.retryText)
		t.equal(EndScreenRules.buttonWords(false, 1, nil, nil), look.buttonText)
		t.equal(EndScreenRules.defeatLine(nil, nil, true), look.retryLine)
		t.equal(EndScreenRules.defeatLine(nil, true, true), look.retryLine)
		t.equal(EndScreenRules.defeatLine(nil, nil, nil), look.subText)
		t.isTrue(look.retryText ~= look.buttonText)
		-- the line has the room the line it replaces has
		t.isTrue(#look.retryLine <= 36, "the retry's line is too long for the ribbon")
		-- a win's button is never the retry
		t.isTrue(EndScreenRules.buttonWords(true, 1, nil, true) ~= look.retryText)
	end)
end
