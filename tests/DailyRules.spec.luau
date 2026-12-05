--!strict
--[[
	The Daily Run's rules (`Util/DailyRules`), driven by a fake clock: Unix
	seconds and day numbers handed in, never read.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Daily = require(ReplicatedStorage.Shared.Config.Daily)
local DailyRules = require(ReplicatedStorage.Shared.Util.DailyRules)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)
local TestRunner = require(script.Parent.TestRunner)

local DAY = 86400
--[[ Saturday 2026-12-05 00:00 UTC. ]]
local SATURDAY = 1796428800

return function(t: TestRunner.Helper)
	t.test("a day runs 00:00 UTC to the next, named by its date", function()
		local day = DailyRules.day(SATURDAY)
		t.equal(DailyRules.scope(day), "2026-12-05")
		t.equal(DailyRules.day(SATURDAY - 1), day - 1, "23:59:59 is yesterday")
		t.equal(DailyRules.day(SATURDAY + DAY - 1), day)
		t.equal(DailyRules.scope(day + 27), "2027-01-01", "across the new year")
		t.equal(DailyRules.resetsIn(SATURDAY), DAY)
		t.equal(DailyRules.resetsIn(SATURDAY + DAY - 30), 30)
		t.equal(DailyRules.newIn(5 * 3600 + 12 * 60 + 40), "NEW IN 5H 12M")
		t.equal(DailyRules.newIn(30), "NEW IN 1M", "never 0M")
	end)

	t.test("every twist comes round once in ten days, never two days running", function()
		local first = DailyRules.day(SATURDAY) - 400
		local before: string? = nil
		for day = first, first + 400 do
			local key = DailyRules.twistOf(day).key
			t.isTrue(key ~= before, `day {day} repeats {key}`)
			before = key
		end
		local block = (first // #Daily.twists + 1) * #Daily.twists
		local seen: { [string]: boolean } = {}
		for day = block, block + #Daily.twists - 1 do
			seen[DailyRules.twistOf(day).key] = true
		end
		for _, twist in Daily.twists do
			t.isTrue(seen[twist.key], `{twist.key} missing from a block`)
		end
		t.equal(
			DailyRules.twistOf(first).key,
			DailyRules.twistOf(first).key,
			"the same day, the same"
		)
	end)

	t.test("the day's area is a daily stage, every area in turn, never twice running", function()
		local stages = DailyRules.stages(Balance.Stages)
		t.isTrue(#stages >= 2, "daily stages exist")
		local first = DailyRules.day(SATURDAY)
		local before: number? = nil
		local seen: { [number]: boolean } = {}
		for day = first, first + 120 do
			local index = DailyRules.stageFor(day, Balance.Stages)
			t.isTrue(Balance.Stages[index].daily == true)
			t.isTrue(index ~= before, `day {day} repeats stage {index}`)
			before = index
			seen[index] = true
		end
		for _, index in stages do
			t.isTrue(seen[index], `stage {index} never comes`)
		end
	end)

	t.test("a day's rooms are its area's fights in order, its Angel, then its boss", function()
		local first = DailyRules.day(SATURDAY)
		for _, index in DailyRules.stages(Balance.Stages) do
			local stage = Balance.Stages[index]
			local own: { [number]: boolean } = {}
			for _, other in Balance.Stages do
				if other.area == stage.area and other.level ~= nil and not other.daily then
					local list: { number } = other.rooms or {}
					for _, room in list do
						own[room] = true
					end
				end
			end
			local shapes: { [string]: boolean } = {}
			for day = first, first + 6 do
				local rooms = DailyRules.rooms(day, index, Balance.Stages, Balance.Rooms)
				t.isTrue(#rooms >= 2 and #rooms <= Daily.fights + 2, `{stage.area}: {#rooms} rooms`)
				t.equal(#rooms, #(stage.rooms or {}), `{stage.area}: the stand-in's length`)
				local seen: { [number]: boolean } = {}
				for position, room in rooms do
					t.isTrue(own[room], `{stage.area}: room {room} is not the area's`)
					t.isFalse(seen[room], `{stage.area}: room {room} twice`)
					seen[room] = true
					local config = Balance.Rooms[room]
					local boss = false
					for _, enemy in config.roster do
						if enemy.boss then
							boss = true
						end
					end
					if position == #rooms then
						t.isTrue(boss, `{stage.area}: the last room has the boss`)
					else
						t.isFalse(boss, `{stage.area}: a boss before the end`)
					end
				end
				t.equal(
					table.concat(rooms, ","),
					table.concat(DailyRules.rooms(day, index, Balance.Stages, Balance.Rooms), ","),
					"the same day, the same rooms"
				)
				shapes[table.concat(rooms, ",")] = true
				local played = DailyRules.config(day, index, Balance.Stages, Balance.Rooms)
				t.equal(table.concat((played :: any).rooms, ","), table.concat(rooms, ","))
			end
			local kinds = 0
			for _ in shapes do
				kinds += 1
			end
			t.isTrue(kinds >= 3, `{stage.area}: the rooms change with the day`)
		end
		t.equal(DailyRules.config(1, 7, Balance.Stages, Balance.Rooms), Balance.Stages[7])
	end)

	t.test("more rooms always win; the same rooms, the faster run", function()
		t.isTrue(DailyRules.score(5, 900) > DailyRules.score(4, 10))
		t.isTrue(DailyRules.score(12, 300) > DailyRules.score(12, 301))
		t.equal(DailyRules.roomsOf(DailyRules.score(12, 247.5)), 12)
		t.equal(DailyRules.clock(DailyRules.score(12, 247.5)), "4:07")
		t.equal(DailyRules.describe(DailyRules.score(1, 61)), "1 ROOM  1:01")
	end)

	t.test("the save keeps the day's best and pays a day's clear once", function()
		local state = DailyRules.new()
		local day = DailyRules.day(SATURDAY)
		t.isTrue(DailyRules.note(state, day, DailyRules.score(3, 100)))
		t.isFalse(DailyRules.note(state, day, DailyRules.score(2, 10)), "a worse run")
		t.equal(DailyRules.bestOn(state, day), DailyRules.score(3, 100))
		t.equal(DailyRules.bestOn(state, day + 1), 0, "tomorrow starts at nothing")
		t.isTrue(DailyRules.note(state, day + 1, DailyRules.score(1, 100)), "a new day")
		t.equal(DailyRules.bestOn(state, day), 0, "yesterday's is let go")
		t.isFalse(DailyRules.clearedOn(state, day))
		t.isTrue(DailyRules.claim(state, day), "the first clear pays")
		t.isFalse(DailyRules.claim(state, day), "the second does not")
		t.isTrue(DailyRules.clearedOn(state, day))
		t.isTrue(DailyRules.claim(state, day + 1), "tomorrow's pays again")

		local read = DailyRules.read({ day = day, best = -4, cleared = 0 / 0 })
		t.equal(read.best, 0)
		t.equal(read.day, 0)
		t.equal(read.cleared, 0)
		t.equal(DailyRules.read("nonsense").best, 0)
		local kept = DailyRules.read({ day = day, best = DailyRules.score(7, 70), cleared = day })
		t.equal(DailyRules.bestOn(kept, day), DailyRules.score(7, 70))
		t.isTrue(DailyRules.clearedOn(kept, day))
	end)

	t.test("MYTHIC LOAN lends a Mythic of the class, the day's area's first", function()
		local catalog = ShopRules.catalog()
		local day = DailyRules.day(SATURDAY)
		for _, class in { "Ranger", "Arcanist", "Warden" } do
			local weapon = DailyRules.mythicFor(day, class, catalog, 2)
			if weapon then
				local found = false
				for _, entry in catalog do
					if entry.weapon == weapon then
						found = true
						t.equal(entry.class, class)
						t.equal(entry.rarity, "Mythic")
						t.isNil(entry.set)
					end
				end
				t.isTrue(found)
			end
		end
		t.isNil(DailyRules.mythicFor(day, "Nobody", catalog, 1))
	end)
end
