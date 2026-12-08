--!strict
--[[
	The Windswept Cliffs' moving sky (`Fx/SkyDrift`: drifting clouds and
	wind streaks) never passes through the scenery (`Shared/Util/SkyLanes`).
	Until 2026-12-07 the clouds blew straight across the sky: nine in ten
	went through the slate of a spire or the plateau's cliff, and they sat
	inside the cloud sea's banks 43% of the time; 37% of the streaks went
	through a spire, a flag or a floating rock (owner, on a phone: "there is
	still major clipping on the arena and outer arena").

	Held here: every stretch a cloud is given is clear of every piece, the
	room included, along its whole length; there is plenty of such air; and
	a streak is only ever started where its whole run is clear.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AmbienceVolumes = require(ReplicatedStorage.Shared.Util.AmbienceVolumes)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local SkyLanes = require(ReplicatedStorage.Shared.Util.SkyLanes)
local TestRunner = require(script.Parent.TestRunner)
local WindsweptForest = require(ReplicatedStorage.Shared.Config.WindsweptForest)

return function(t: TestRunner.Helper)
	local c = (Balance.Ambience :: any).Windswept
	local boxes = SkyLanes.scenery(WindsweptForest :: any, Balance.Arena)

	t.test("clear air is found between boxes, and only there", function()
		local wall: { SkyLanes.Box } = {
			{ min = Vector3.new(-2, -5, -5), max = Vector3.new(2, 5, 5) },
			{ min = Vector3.new(10, -5, -5), max = Vector3.new(12, 5, 5) },
			-- too high to matter
			{ min = Vector3.new(4, 20, -5), max = Vector3.new(6, 30, 5) },
		}
		local runs = SkyLanes.runs(wall, -20, 20, Vector3.new(0, -1, -1), Vector3.new(0, 1, 1))
		t.equal(#runs, 3)
		t.equal(runs[1].from, -20)
		t.equal(runs[1].to, -2)
		t.equal(runs[2].from, 2)
		t.equal(runs[2].to, 10)
		t.equal(runs[3].from, 12)
		t.equal(runs[3].to, 20)
		-- Drawn in by 1 at each end, at least 7 long: the middle one (6) goes.
		local travel =
			SkyLanes.travel(wall, -20, 24, Vector3.new(0, -1, -1), Vector3.new(0, 1, 1), 1, 7)
		t.equal(#travel, 2)
		t.equal(travel[1].to, -3)
		t.isTrue(
			SkyLanes.clear(wall, Vector3.new(2, -1, -1), Vector3.new(10, 1, 1)),
			"touching is clear"
		)
		t.isTrue(
			not SkyLanes.clear(wall, Vector3.new(1.9, -1, -1), Vector3.new(3, 1, 1)),
			"a box inside another is not clear"
		)
	end)

	t.test("a drifting cloud never meets the scenery or the room", function()
		local found, tried = 0, 0
		local longest = 0
		for _, size in { c.driftSize[1], (c.driftSize[1] + c.driftSize[2]) / 2, c.driftSize[2] } do
			for _, y in c.driftHeight do
				for z = -c.driftSpan[2], c.driftSpan[2], 1.5 do
					tried += 1
					local runs = SkyLanes.cloudRuns(boxes, c, size, y, z)
					if #runs > 0 then
						found += 1
					end
					for _, run in runs do
						t.isTrue(
							run.to - run.from >= c.driftRun,
							"a stretch too short to drift along"
						)
						longest = math.max(longest, run.to - run.from)
						--[[ The cloud's own box at steps along its stretch,
						     against every piece. ]]
						for x = run.from, run.to, 2 do
							local min, max = SkyLanes.cloudBox(size, Vector3.new(x, y, z))
							if not SkyLanes.clear(boxes, min, max) then
								t.isTrue(false, `a cloud at {x}, {y}, {z} is inside a piece`)
								return
							end
						end
						local min, max = SkyLanes.cloudBox(size, Vector3.new(run.to, y, z))
						t.isTrue(SkyLanes.clear(boxes, min, max), "a cloud ends inside a piece")
					end
				end
			end
		end
		--[[ Plenty of sky left: most depths have somewhere to drift, and
		     some stretches are long. ]]
		t.isTrue(found >= tried * 0.75, `only {found} of {tried} depths have clear air`)
		t.isTrue(longest >= 60, "no long stretch of clear air")
		--[[ A fade at each end fits inside the shortest stretch. ]]
		t.isTrue(c.driftFade * 2 <= c.driftRun, "a cloud would never be fully drawn")
	end)

	t.test("the clouds drift over the cloud sea, under the room's floor", function()
		local top = -math.huge
		for _, piece in WindsweptForest do
			if piece.matte then
				top = math.max(top, piece.offset.Y + piece.size.Y / 2)
			end
		end
		t.isTrue(top > -math.huge, "the cloud sea's banks are not marked matte")
		for _, y in c.driftHeight do
			t.isTrue(y - SkyLanes.cloudUnder >= top, "a cloud's underside sinks into a bank")
			t.isTrue(y + SkyLanes.cloudOver < 0, "a cloud stands over the room's floor")
		end
	end)

	t.test("a wind streak that passes the check meets nothing on its run", function()
		local strips = AmbienceVolumes.strips(Balance.Arena, c)
		local clear, tried = 0, 0
		for _, strip in strips do
			for _, length in c.streakLength do
				local run = c.streakTravel + length
				for _, y in c.streakHeight do
					for fx = 0, 1, 0.125 do
						for fz = -0.5, 0.5, 0.125 do
							local from = Vector3.new(
								strip.centre.X
									- strip.size.X / 2
									+ fx * math.max(0, strip.size.X - run),
								y,
								strip.centre.Z + fz * strip.size.Z
							)
							tried += 1
							local min, max = SkyLanes.streakBox(from, length, c.streakTravel)
							if SkyLanes.clear(boxes, min, max) then
								clear += 1
								--[[ Both lines, wherever they are along it. ]]
								for along = 0, 1, 0.1 do
									local head = from + Vector3.new(c.streakTravel * along, 0, 0)
									for line = 1, 2 do
										local lift = if line == 1 then 0 else 0.6
										local lag = if line == 1 then 0 else 1.2
										local long = length * (if line == 1 then 1 else 0.7)
										local low = head
											+ Vector3.new(-lag, lift - 0.25 - 0.07, lift - 0.14)
										local high = head
											+ Vector3.new(
												long - lag,
												lift + 0.25 + 0.07,
												lift + 0.14
											)
										t.isTrue(
											SkyLanes.clear(boxes, low, high),
											"a streak passes through a piece"
										)
									end
								end
							end
						end
					end
				end
			end
		end
		--[[ Still room for them: one start in three, at the least. ]]
		t.isTrue(clear >= tried / 3, `only {clear} of {tried} streak starts are clear`)
	end)
end
