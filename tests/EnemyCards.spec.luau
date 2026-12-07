--!strict
--[[
	One NEW ENEMY! card a room (`Util/EnemyCards`): the first new kind in a
	room gets its card, a second gets a name tag and its card another room.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EnemyCards = require(ReplicatedStorage.Shared.Util.EnemyCards)
local NewEnemies = require(ReplicatedStorage.Shared.Config.NewEnemies)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	t.test("the cards are on, one a room", function()
		t.isTrue(NewEnemies.card, "the owner turned the cards back on (2026-12-06)")
		t.equal(EnemyCards.perRoom, 1)
	end)

	t.test("a room's first new kind gets its card, the next a tag and its card later", function()
		t.equal(EnemyCards.way(true, 0), "card")
		t.equal(EnemyCards.way(true, EnemyCards.perRoom), "later")
		t.equal(EnemyCards.way(true, EnemyCards.perRoom + 3), "later")
	end)

	t.test("with the cards off every meeting is a name tag", function()
		t.equal(EnemyCards.way(false, 0), "tag")
		t.equal(EnemyCards.way(false, 5), "tag")
	end)
end
