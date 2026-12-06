--!strict
--[[
	The leaderboard's score (`Shared/Util/StoryProgress`): earlier stages'
	rooms plus this stage's cleared ones, nothing for a stage outside the
	campaign, and back again into the area and room the board prints.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Leaderboard = require(ReplicatedStorage.Shared.Config.Leaderboard)
local StoryProgress = require(ReplicatedStorage.Shared.Util.StoryProgress)
local TestRunner = require(script.Parent.TestRunner)

local function rooms(count: number): { number }
	local list = {}
	for index = 1, count do
		table.insert(list, index)
	end
	return list
end

-- stage 5 then stage 4, twenty rooms each, as the game has it; 2 is outside
local stages: { [number]: StoryProgress.Stage } = {
	[2] = { name = "Waves", mode = "Waves", waves = 30 },
	[4] = { name = "Level 2", mode = "Rooms", rooms = rooms(20) },
	[5] = { name = "Mossy Glade Run", mode = "Rooms", rooms = rooms(20) },
}
local campaign = { 5, 4 }
local names = { [5] = "Mossy Glade", [4] = "Thornwood" }

return function(t: TestRunner.Helper)
	t.test("the first stage's rooms count from nought", function()
		t.equal(StoryProgress.score(campaign, stages, 5, 0), 0)
		t.equal(StoryProgress.score(campaign, stages, 5, 7), 7)
		t.equal(StoryProgress.score(campaign, stages, 5, 20), 20)
	end)

	t.test("a later stage adds every room before it", function()
		t.equal(StoryProgress.score(campaign, stages, 4, 1), 21)
		t.equal(StoryProgress.score(campaign, stages, 4, 12), 32)
		t.equal(StoryProgress.score(campaign, stages, 4, 20), 40)
	end)

	t.test("rooms cleared are held within the stage", function()
		t.equal(StoryProgress.score(campaign, stages, 4, 99), 40)
		t.equal(StoryProgress.score(campaign, stages, 4, -3), 20)
	end)

	t.test("a stage outside the campaign scores nothing", function()
		t.isNil(StoryProgress.score(campaign, stages, 2, 10))
		t.isNil(StoryProgress.score(campaign, stages, 9, 1))
	end)

	t.test("a score reads back as its area and room", function()
		local d = StoryProgress.describe(32, campaign, stages, names)
		t.equal(d.area, "Thornwood")
		t.equal(d.room, 12)
		t.equal(d.total, 20)
		t.isFalse(d.complete)

		d = StoryProgress.describe(7, campaign, stages, names)
		t.equal(d.area, "Mossy Glade")
		t.equal(d.room, 7)
	end)

	t.test("a stage's end reads as that stage finished", function()
		local d = StoryProgress.describe(20, campaign, stages, names)
		t.equal(d.area, "Mossy Glade")
		t.equal(d.room, 20)
		t.equal(d.total, 20)
		t.isFalse(d.complete)
	end)

	t.test("the whole campaign reads as complete, past it too", function()
		for _, score in { 40, 55 } do
			local d = StoryProgress.describe(score, campaign, stages, names)
			t.equal(d.area, "Thornwood")
			t.equal(d.room, 20)
			t.isTrue(d.complete)
		end
	end)

	t.test("a stage without an area name shows its own", function()
		local d = StoryProgress.describe(3, campaign, stages, {})
		t.equal(d.area, "Mossy Glade Run")
	end)

	t.test("every score of the game's own campaign round-trips", function()
		local best = StoryProgress.best(Balance.campaign, Balance.Stages)
		t.isTrue(best > 0, "the campaign has rooms")
		for position, index in Balance.campaign do
			local stage = Balance.Stages[index]
			local count = if stage.rooms then #stage.rooms else stage.waves or 0
			for cleared = 1, count do
				local score = StoryProgress.score(Balance.campaign, Balance.Stages, index, cleared)
				t.notNil(score, `stage {index}`)
				local d =
					StoryProgress.describe(score :: number, Balance.campaign, Balance.Stages, {})
				t.equal(d.area, stage.name, `stage {index} room {cleared}`)
				t.equal(d.room, cleared, `stage {index} room {cleared}`)
				t.equal(d.complete, position == #Balance.campaign and cleared == count)
			end
		end
	end)

	--[[ 2026-12-06: the campaign was reshaped twice under one store name,
	     so the board read every stored score as the wrong place. ]]
	t.test("the store's name is tied to the campaign its scores count along", function()
		t.equal(
			StoryProgress.shape(Balance.campaign, Balance.Stages),
			Leaderboard.storyShape,
			"the story's shape changed: set Leaderboard.storyShape and give storeName its next number"
		)
		t.equal(Leaderboard.storeName, "FarthestStory_v3", "and pin the new name here")
	end)

	t.test("a save's beaten levels are worth every room up to the first gap", function()
		local levelled: { [number]: StoryProgress.Stage } = {
			[1] = { name = "A", level = "1-1", mode = "Rooms", rooms = rooms(10) },
			[2] = { name = "B", level = "1-2", mode = "Rooms", rooms = rooms(15) },
			[3] = { name = "C", level = "2-1", mode = "Rooms", rooms = rooms(10) },
		}
		local order = { 1, 2, 3 }
		t.equal(StoryProgress.fromBeaten(order, levelled, nil), 0)
		t.equal(StoryProgress.fromBeaten(order, levelled, {}), 0)
		t.equal(StoryProgress.fromBeaten(order, levelled, { ["1-1"] = true }), 10)
		t.equal(StoryProgress.fromBeaten(order, levelled, { ["1-1"] = true, ["1-2"] = true }), 25)
		-- 2-1 without 1-2 is past a gap
		t.equal(StoryProgress.fromBeaten(order, levelled, { ["1-1"] = true, ["2-1"] = true }), 10)
		t.equal(
			StoryProgress.fromBeaten(
				order,
				levelled,
				{ ["1-1"] = true, ["1-2"] = true, ["2-1"] = true }
			),
			StoryProgress.best(order, levelled)
		)
		-- the next level's first room is then the player's to claim
		t.equal(
			StoryProgress.fromBeaten(order, levelled, { ["1-1"] = true }),
			StoryProgress.score(order, levelled, 2, 0)
		)
	end)

	t.test("every level of the game's campaign can be beaten in a save", function()
		local beaten: { [string]: boolean } = {}
		for _, index in Balance.campaign do
			local level = Balance.Stages[index].level
			t.notNil(level, `stage {index} has no level, so a save cannot say it is beaten`)
			beaten[level :: string] = true
		end
		t.equal(
			StoryProgress.fromBeaten(Balance.campaign, Balance.Stages, beaten),
			StoryProgress.best(Balance.campaign, Balance.Stages)
		)
	end)
end
