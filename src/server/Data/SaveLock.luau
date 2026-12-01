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

	A held record is read again every half second (`keepTrying`). Every
	teleport hands a save from one server to the next: the server left
	writes its last save as the player goes, and the server joined asks in
	that same moment and finds the lock held. Its next try used to come a
	flat 4 s later, which was most of the wait between a portal and its
	first room on a run's own server (`docs/PERFORMANCE.md`).

	Trying sooner did not help by itself, and made it worse. A try is one
	`UpdateAsync`, and Roblox answers a key's reads from a cache each
	server keeps for 4 s: a try inside those 4 s is shown the same held
	lock again, whatever the other server has written since. Live on
	2026-12-01 (version 1251, tries 0.5 s, 1.5 s and 3.5 s in, then 7.5 s)
	two portals of two loaded their save on try 5, 7.5 s in, where the
	flat wait had loaded it at 4 s. The cache is documented for `GetAsync`;
	that a try's own read comes from it is what those timings show, not
	what the documentation says. So between tries the record is read past
	the cache (`peek`), and a try follows as soon as a read shows it free.
	The old try every 4 s still comes whatever the reads say.

	The rules above are untouched; only when the next try comes.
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
--[[ Seconds from one full try (an `UpdateAsync`) to the next when no fresh
     read asks for one sooner: as long as Roblox's cache of a key lives, so
     the try reads the record as it is. ]]
SaveLock.SLOW = 4
--[[ Seconds between fresh reads of a held record: `QUICK` for the first
     `QUICK_FOR` seconds, the hand-over a teleport makes, then `STEADY`
     for a record that is stuck. A player held the whole `PATIENCE` costs
     29 reads and 11 tries, where a server may make 60 reads a minute and
     40 more for each player (Roblox's data store limits, read 2026-11-30). ]]
SaveLock.QUICK = 0.5
SaveLock.QUICK_FOR = 6
SaveLock.STEADY = 2
--[[ Seconds between tries that a fresh read asked for, once one of them
     has found the record held after all. ]]
SaveLock.AGAIN = 1

--[[ The wait that follows `waited` seconds of waiting. ]]
function SaveLock.step(waited: number): number
	local step = if waited < SaveLock.QUICK_FOR then SaveLock.QUICK else SaveLock.STEADY
	return math.min(step, SaveLock.PATIENCE - waited)
end

--[[ Calls `attempt` (a full try) until it says there is nothing left to try
     (true: the record was loaded, or the player has gone) or `PATIENCE`
     runs out. Between tries it waits `pause(seconds)` (`task.wait`, or a
     spec's own clock) and asks `peek` how the record reads now: true
     brings the next try at once; false, nil (the read failed) or no `peek`
     leaves it to come `SLOW` seconds after the last one. Returns whether
     it stopped, on which try, and the seconds waited. ]]
function SaveLock.keepTrying(
	attempt: () -> boolean,
	pause: (number) -> (),
	peek: (() -> boolean?)?
): (boolean, number, number)
	local tries = 1
	if attempt() then
		return true, tries, 0
	end
	local waited = 0
	local sinceTry = 0
	-- a try that a read asked for found the record held: ask less often
	local misled = false
	while waited < SaveLock.PATIENCE do
		local seconds = SaveLock.step(waited)
		pause(seconds)
		waited += seconds
		sinceTry += seconds
		local asked = false
		if peek and (not misled or sinceTry >= SaveLock.AGAIN) then
			asked = peek() == true
		end
		if asked or sinceTry >= SaveLock.SLOW then
			tries += 1
			sinceTry = 0
			if attempt() then
				return true, tries, waited
			end
			misled = misled or asked
		end
	end
	return false, tries, waited
end

return SaveLock
