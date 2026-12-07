--!strict
--[[
	The boss's free retry (owner, 2026-12-06: "All of them", to a list whose
	first item was "a retry at the boss"). Losing to a boss sent the party
	back to room 1 of the level, fifteen rooms for an area's last, which the
	kid playtest named as a place a player closes the game
	(`docs/PLAYTEST-KID.md`: "Losing to the King and seeing room 1").

	Once a level, a fall in a boss's room is taken back: TRY AGAIN, which
	says RETRY BOSS then, starts that room over with everyone's level and
	cards kept and full health. The next fall there is an ordinary defeat.
	The server decides (`Run/RoomController.requestRestart`); this is the
	rule both it and the specs read.
]]

local BossRetry = {}

--[[ Free retries a level gives. ]]
BossRetry.perLevel = 1

export type Ask = {
	--[[ The run is lost and its end screen is up. ]]
	dead: boolean,
	--[[ The room the party fell in holds a boss. ]]
	bossRoom: boolean,
	--[[ Retries already taken in this level. ]]
	used: number,
}

--[[ Whether TRY AGAIN goes back to the boss. ]]
function BossRetry.owed(ask: Ask): boolean
	return ask.dead and ask.bossRoom and ask.used < BossRetry.perLevel
end

return BossRetry
