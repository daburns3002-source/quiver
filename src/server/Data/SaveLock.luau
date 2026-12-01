--!strict
--[[
	The session lock on a player's stored record (`Data/PlayerData`): which
	server may load it, and which may write over it.

	A server takes the lock as it loads the record, keeps it fresh with every
	save, and lets it go (writes it empty) as the player leaves. Another
	server loads only a record nobody holds, or one whose lock has gone
	stale (`STALE` seconds without a save: its server died).

	A save writes only over a record this server holds. An empty lock is
	not this server's: it let it go, and a save that lands after that must
	not take it back. On live 2026-11-25 a run server's autosave, queued
	behind the release as the player went back to the lobby, landed after
	it and took the lock again with nobody left to let it go; the lobby
	waited, then sent the player away ("Your progress is still saving
	from your last server").

	A held record is looked at again soon (`waits`, 2026-11-30). Every
	teleport hands a save from one server to the next: the server left
	writes its last save as the player goes, and the server joined asks in
	that same moment and finds the lock held. The second look used to come
	a flat 4 s later, which was most of the wait between a portal and its
	first room on a run's own server (`docs/PERFORMANCE.md`). The rules
	above are untouched; only how soon the next look comes.
]]

local SaveLock = {}

--[[ Seconds after a lock's last save that another server may take it. ]]
SaveLock.STALE = 600

export type Lock = { job: string, time: number }

--[[ Whether server `job` may load the record (taking its lock) at `now`. ]]
function SaveLock.mayTake(lock: Lock?, job: string, now: number): boolean
	return lock == nil or lock.job == job or now - (lock.time or 0) >= SaveLock.STALE
end

--[[ Whether server `job` may write its profile over the record: only while
     it holds the lock. ]]
function SaveLock.mayWrite(lock: Lock?, job: string): boolean
	return lock ~= nil and lock.job == job
end

--[[ Seconds a server keeps asking for a record another server holds before
     the player is asked to rejoin: a last server still letting go behind a
     queue of saves. ]]
SaveLock.PATIENCE = 40
--[[ The waits after the first tries, for a hand-over that is a moment
     late, and the wait after every later try, for one that is stuck. Each
     try is one `UpdateAsync`, so a player held the whole `PATIENCE` costs
     14 calls, where a server may make 60 a minute and 40 more for each
     player (Roblox's data store limits, read 2026-11-30). ]]
local QUICK = { 0.5, 1, 2 }
SaveLock.SLOW = 4

--[[ The seconds to wait after each try that found the record held, in
     order: `waits()[n]` follows try `n`, and one more try follows the last
     wait, `PATIENCE` seconds after the first. ]]
function SaveLock.waits(): { number }
	local out: { number } = {}
	local total = 0
	while total < SaveLock.PATIENCE do
		local pause = math.min(QUICK[#out + 1] or SaveLock.SLOW, SaveLock.PATIENCE - total)
		table.insert(out, pause)
		total += pause
	end
	return out
end

--[[ Calls `attempt` until it says there is nothing left to try (true: the
     record was loaded, or the player has gone) or the waits run out, with
     `pause(seconds)` between tries (`task.wait`, or a spec's own clock).
     Returns whether it stopped, on which try, and the seconds waited. ]]
function SaveLock.keepTrying(
	attempt: () -> boolean,
	pause: (number) -> ()
): (boolean, number, number)
	local waits = SaveLock.waits()
	local waited = 0
	for try = 1, #waits + 1 do
		if attempt() then
			return true, try, waited
		end
		local seconds = waits[try]
		if seconds then
			pause(seconds)
			waited += seconds
		end
	end
	return false, #waits + 1, waited
end

return SaveLock
