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
	     left. The next try used to come a flat 4 s later: most of the wait
	     between a portal and its first room (2026-11-30). Trying sooner
	     was worse: Roblox answers a try made within 4 s of the last read
	     from its cache, so tries at 0.5 s, 1.5 s and 3.5 s all saw the old
	     lock and the save loaded at 7.5 s (live 2026-12-01). So the record
	     is read past the cache between tries. ]]
	t.test("a held record is read again every half second, then every two", function()
		t.equal(SaveLock.step(0), 0.5)
		t.equal(SaveLock.step(5.5), 0.5)
		t.equal(SaveLock.step(6), 2)
		-- never past the patience, which is what it was
		t.equal(SaveLock.PATIENCE, 40)
		t.equal(SaveLock.step(39), 1)
		-- a try no read asked for waits out the cache
		t.equal(SaveLock.SLOW, 4)
	end)

	--[[ A hand-over on a clock of its own: the record is free from `freeAt`,
	     a read sees it as it is, and a try sees it free from `tryFrom` (a try
	     can be shown an older record than a read is). ]]
	local function handOver(freeAt: number, peeking: string, tryFrom: number?)
		local clock = 0
		local reads = 0
		local tryTimes: { number } = {}
		local peek: (() -> boolean?)? = nil
		if peeking == "true" then
			peek = function(): boolean?
				reads += 1
				return clock >= freeAt
			end
		elseif peeking == "failing" then
			peek = function(): boolean?
				reads += 1
				return nil
			end
		end
		local done, tries, waited = SaveLock.keepTrying(function(): boolean
			table.insert(tryTimes, clock)
			return clock >= (tryFrom or freeAt)
		end, function(seconds: number)
			clock += seconds
		end, peek)
		return { done = done, tries = tries, waited = waited, reads = reads, tryTimes = tryTimes }
	end

	t.test("a record nobody holds is loaded on the first try: no wait, no read", function()
		local run = handOver(0, "true")
		t.isTrue(run.done, "loaded")
		t.equal(run.tries, 1)
		t.equal(run.waited, 0)
		t.equal(run.reads, 0)
	end)

	t.test("a hand-over a moment late is loaded half a second in", function()
		local run = handOver(0.3, "true")
		t.isTrue(run.done, "loaded")
		t.equal(run.tries, 2)
		t.equal(run.waited, 0.5)
		t.equal(run.reads, 1)
	end)

	t.test("a release seen 1.2 s in is taken at 1.5 s, not at the 4 s try", function()
		local run = handOver(1.2, "true")
		t.isTrue(run.done, "loaded")
		t.equal(run.tries, 2) -- no try while the reads said held
		t.equal(run.waited, 1.5)
		t.equal(run.reads, 3)
	end)

	t.test("with no read, or one that fails, the tries come 4 s apart as before", function()
		for _, peeking in { "none", "failing" } do
			local run = handOver(5, peeking)
			t.isTrue(run.done, `{peeking}: loaded`)
			t.equal(run.tries, 3, `{peeking}: tries`)
			t.equal(run.tryTimes[2], 4, `{peeking}: second try`)
			t.equal(run.waited, 8, `{peeking}: waited`)
		end
	end)

	t.test("a read that says free too soon asks for a try once a second, no more", function()
		-- the reads see it free from the start; the tries only from 3 s
		local run = handOver(0, "true", 3)
		t.isTrue(run.done, "loaded")
		t.equal(run.tryTimes[2], 0.5)
		t.equal(run.tryTimes[3], 1.5)
		t.equal(run.tryTimes[4], 2.5)
		t.equal(run.waited, 3.5)
		t.equal(run.tries, 5)
	end)

	t.test("a record that stays held is given up on after the whole patience", function()
		local run = handOver(math.huge, "true")
		t.isFalse(run.done)
		t.equal(run.waited, SaveLock.PATIENCE)
		-- the tries nobody asked for: every 4 s, the last as the patience ends
		t.equal(run.tries, 11)
		t.equal(run.tryTimes[2], 4)
		t.equal(run.tryTimes[#run.tryTimes], SaveLock.PATIENCE)
		-- inside a server's 60 reads a minute, a try's own read counted
		t.equal(run.reads, 29)
		t.isTrue(run.reads + run.tries <= 60, `{run.reads + run.tries} reads`)
	end)
end
