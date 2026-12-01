--!strict
--[[
	The session lock on a player's record (`Server/Data/SaveLock`): a server
	loads only a record nobody else holds, and writes only over one it
	holds, never over one it has let go (2026-11-25: a run server's late
	autosave took the lock back after the player left, and the lobby sent
	them away).
]]

local ServerScriptService = game:GetService("ServerScriptService")

local SaveLock = require(ServerScriptService.Server.Data.SaveLock)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	local now = 1_000_000

	t.test("a record nobody holds can be loaded", function()
		t.isTrue(SaveLock.mayTake(nil, "lobby", now))
	end)

	t.test("a record another live server holds cannot be loaded", function()
		t.isFalse(SaveLock.mayTake({ job = "run", time = now - 5 }, "lobby", now))
	end)

	t.test("a lock gone stale can be taken; this server's own always can", function()
		t.isTrue(SaveLock.mayTake({ job = "run", time = now - SaveLock.STALE }, "lobby", now))
		t.isTrue(SaveLock.mayTake({ job = "lobby", time = now - 5 }, "lobby", now))
	end)

	t.test("a save writes only over a record this server holds", function()
		t.isTrue(SaveLock.mayWrite({ job = "run", time = now }, "run"))
		t.isFalse(SaveLock.mayWrite({ job = "lobby", time = now }, "run"), "another server's")
		t.isFalse(
			SaveLock.mayWrite({ job = "lobby", time = now - SaveLock.STALE * 2 }, "run"),
			"another server's, even stale"
		)
	end)

	t.test("a save that lands after the release does not take the lock back", function()
		-- the run server let go as the player left; its queued autosave lands now
		t.isFalse(SaveLock.mayWrite(nil, "run"))
		-- and the lobby can load straight away
		t.isTrue(SaveLock.mayTake(nil, "lobby", now))
	end)

	--[[ Every teleport finds the save held for a moment by the server just
	     left. The next look used to come a flat 4 s later: most of the wait
	     between a portal and its first room (2026-11-30). ]]
	t.test("a held record is looked at again soon, then every few seconds", function()
		local waits = SaveLock.waits()
		t.equal(waits[1], 0.5)
		t.equal(waits[2], 1)
		t.equal(waits[3], 2)
		local total = 0
		for index, seconds in waits do
			t.isTrue(seconds > 0, `wait {index} is no wait`)
			t.isTrue(seconds <= SaveLock.SLOW, `wait {index} is {seconds} s`)
			total += seconds
		end
		-- the patience before the rejoin message is what it was
		t.equal(SaveLock.PATIENCE, 40)
		t.equal(total, SaveLock.PATIENCE)
		-- one UpdateAsync a try: far inside a server's 60 a minute
		t.isTrue(#waits + 1 <= 15, `{#waits + 1} tries`)
	end)

	t.test("a hand-over a moment late is loaded on the second try, half a second in", function()
		local clock = 0
		local freeAt = 0.3 -- the last server's leaving save lands here
		local calls = 0
		local done, tries, waited = SaveLock.keepTrying(function(): boolean
			calls += 1
			return clock >= freeAt
		end, function(seconds: number)
			clock += seconds
		end)
		t.isTrue(done, "loaded")
		t.equal(tries, 2)
		t.equal(calls, 2)
		t.equal(waited, 0.5)
	end)

	t.test("a record nobody holds is loaded on the first try with no wait", function()
		local paused = 0
		local done, tries, waited = SaveLock.keepTrying(function(): boolean
			return true
		end, function(seconds: number)
			paused += seconds
		end)
		t.isTrue(done, "loaded")
		t.equal(tries, 1)
		t.equal(waited, 0)
		t.equal(paused, 0)
	end)

	t.test("a record that stays held is given up on after the whole patience", function()
		local clock = 0
		local calls = 0
		local lastAt = -1
		local done, tries, waited = SaveLock.keepTrying(function(): boolean
			calls += 1
			lastAt = clock
			return false
		end, function(seconds: number)
			clock += seconds
		end)
		t.isFalse(done)
		t.equal(tries, calls)
		t.equal(waited, SaveLock.PATIENCE)
		-- the last look comes as the patience ends, not before it
		t.equal(lastAt, SaveLock.PATIENCE)
	end)
end
