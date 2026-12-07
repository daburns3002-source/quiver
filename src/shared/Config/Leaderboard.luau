--!strict
--[[
	The FARTHEST ADVENTURER board in the lobby (owner, 2026-10-25: "add a
	leaderboard for farthest story completion"; the look is
	`assets/concepts/blocky/lobby/lobby_v3.png`): the players who have come
	furthest through `Balance.campaign`, scored by `Util/StoryProgress`,
	kept by `Run/StoryLeaderboard`. The store is described in
	`docs/LEADERBOARD.md`.

	The HIGHEST ENDLESS FLOOR REACHED board beside it (`Run/EndlessLeaderboard`,
	`docs/ENDLESS.md`) shares every budget and colour here and has its own
	store and columns.

	These two are the lobby's only boards (owner, 2026-12-06: "There should
	be farthest adventurer, and highest endless room reached. only 2
	leaderboards"). The weekly tournament and the Daily Run still run and
	pay; they no longer have a board.
]]

local Leaderboard = {
	--[[ The OrderedDataStore. Versioned: a change to what the score means
	     (a new area before Thornwood, say) gets a new name and a fresh
	     board, never a rewrite of this one. ]]
	--[[ `_v2` since 2026-10-26: Mossy Glade's ten levels (175 rooms and
	     waves) now come before Thornwood, so a `_v1` score (out of 40) no
	     longer means the same place in the story. ]]
	--[[ `_v3` since 2026-12-06. The campaign was reshaped on 2026-11-13
	     and again on 2026-12-05 (PR #759: 5, 5, 7, 7, 10 and 10 levels of
	     ten rooms, fifteen for a boss level) while the name stayed `_v2`,
	     so every stored score read as a place the player had not reached,
	     and a player whose old score was short of their level's first room
	     could never raise it. `_v2` is left as it was. The new board is
	     filled from each player's save as they join
	     (`StoryProgress.fromBeaten`), so nobody starts again. ]]
	storeName = "FarthestStory_v3",
	--[[ The rooms of each campaign stage, in order, that `storeName`'s
	     scores were counted along. `tests/StoryProgress.spec` holds the
	     game's campaign to it: when the story's shape changes, change this
	     AND give `storeName` its next number in the same commit. ]]
	storyShape = "10,10,10,10,15,10,10,10,10,15,10,10,10,10,10,10,15,10,10,10,10,10,10,15,"
		.. "10,10,10,10,10,10,10,10,10,15,10,10,10,10,10,10,10,10,10,15",
	--[[ What each board is called, written across its top: the owner's
	     own words (2026-12-06, "farthest adventurer, and highest endless
	     room reached", then "Use my wording" and "use floor"). So the story
	     board's is the singular, not the layout sheet's FARTHEST
	     ADVENTURERS, and the Endless board's says floor, as every Endless
	     screen does. ]]
	heading = "FARTHEST ADVENTURER",
	endlessHeading = "HIGHEST ENDLESS FLOOR REACHED",
	--[[ The HIGHEST ENDLESS FLOOR REACHED board (`Run/EndlessLeaderboard`,
	     `docs/ENDLESS.md`): each player's best Endless floor. Its own store,
	     not a column of the story's, because a floor means the same thing
	     for ever while a story score moves whenever an area is inserted —
	     so this one never needs a `_v2`. ]]
	endlessStoreName = "EndlessBest_v1",
	--[[ Seconds: the least time between two writes of one player's best,
	     and between two reads of the top. ]]
	flushEvery = 30,
	refreshEvery = 60,
	--[[ Seconds the server's close waits for the last writes (Roblox
	     allows 30 in all). ]]
	closeWait = 25,
	--[[ Whether a Studio playtest writes the store. Off: its debug keys
	     (room jumps, granted cards) make runs that are not real, so Studio
	     reads the board but keeps its own scores in memory. ]]
	writeFromStudio = false,
	--[[ Rows on the board. ]]
	rows = 10,
	--[[ How many of the store's best are read (one page, the same one call
	     the top ten cost), so the "YOU: #N" row under each board
	     (`Run/BoardYou`) can place a player down to this rank; past it the
	     row says "#100+". ]]
	rankDepth = 100,
	--[[ What the YOU row shows for a best that does not exist yet. ]]
	youEmpty = "NO RUN YET",
	--[[ The SurfaceGui's pixels per stud of the part's face. ]]
	pixelsPerStud = 50,
	--[[ Shares of a row's width: rank, name, area, room. ]]
	columns = { rank = 0.1, name = 0.36, area = 0.36, room = 0.18 },
	--[[ The Endless board's own shares: rank, name, floor. ]]
	endlessColumns = { rank = 0.12, name = 0.5, floor = 0.38 },
	--[[ Shares of the board's height round the rows, and between them. ]]
	padding = 0.04,
	gap = 0.012,
	--[[ What an empty row shows. ]]
	emptyName = "---",
	colors = {
		board = Color3.fromRGB(22, 24, 38),
		row = Color3.fromRGB(34, 38, 58),
		rowOutline = Color3.fromRGB(12, 12, 20),
		text = Color3.fromRGB(240, 236, 220),
		area = Color3.fromRGB(232, 214, 140),
		room = Color3.fromRGB(240, 236, 220),
		--[[ The top three's rank and name. ]]
		gold = Color3.fromRGB(255, 204, 64),
		silver = Color3.fromRGB(204, 212, 224),
		bronze = Color3.fromRGB(222, 136, 64),
		empty = Color3.fromRGB(110, 112, 130),
		--[[ The board's name across its top. ]]
		heading = Color3.fromRGB(255, 204, 64),
		--[[ The YOU row under the top ten. ]]
		you = Color3.fromRGB(52, 44, 96),
		youOutline = Color3.fromRGB(255, 204, 64),
	},
}

return table.freeze(Leaderboard)
