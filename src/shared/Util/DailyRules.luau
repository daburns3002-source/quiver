--!strict
--[[
	The Daily Run's rules (`Config/Daily`, `docs/DAILY.md`), pure, so the
	server decides with them, the PLAY card draws with them, and
	`tests/DailyRules.spec` pins them with a fake clock.

	**The day** runs from 00:00 UTC to the next: day `n` is the `n`th since
	1970-01-01, named by its date ("2026-12-05").

	**Everything is the date's.** Its twist and its area come from a shuffle
	of the list for each block of days (ten days for the ten twists, six for
	the six areas), so every twist comes round once in ten days and never on
	two days running, even across a block's edge (`cycle`). Its rooms are
	drawn from all of that area's levels by the date (`rooms`), and the order
	cards are dealt in is the date's too (`seed`, the server's `Random`). Two
	players on the same day play the same run.

	**The score** is the weekly tournament's shape (`Util/TournamentRules`):
	the rooms cleared times `Tournament.timeSpan`, plus the tenths of a
	second the run was faster than that span. More rooms always win; the
	same rooms, the faster run.

	**The save** (`SaveSchema` `daily`): the day of the player's best, that
	best, and the last day they cleared, which pays the day's prize once.
]]

local Balance = require(script.Parent.Parent.Config.Balance)
local Daily = require(script.Parent.Parent.Config.Daily)
local TournamentRules = require(script.Parent.TournamentRules)

local DailyRules = {}

DailyRules.DAY = 86400

export type State = {
	--[[ The day `best` was set, 0 for none. ]]
	day: number,
	--[[ That day's best score, 0 for none. ]]
	best: number,
	--[[ The last day the run was cleared (its prize paid), 0 for never. ]]
	cleared: number,
}

type Stages = { [number]: Balance.StageConfig }
type Rooms = { [number]: Balance.RoomConfig }

--[[ The day `now` (Unix seconds) falls in. ]]
function DailyRules.day(now: number): number
	return math.floor(now) // DailyRules.DAY
end

--[[ Seconds from `now` to the next day. ]]
function DailyRules.resetsIn(now: number): number
	return (DailyRules.day(now) + 1) * DailyRules.DAY - math.floor(now)
end

--[[ "NEW IN 5H 12M", "NEW IN 12M"; never "0M". ]]
function DailyRules.newIn(seconds: number): string
	local s = math.max(math.floor(seconds), 0)
	local hours = s // 3600
	local minutes = (s % 3600) // 60
	if hours >= 1 then
		return `NEW IN {hours}H {minutes}M`
	end
	return `NEW IN {math.max(math.ceil(s / 60), 1)}M`
end

--[[ The board's countdown, as the weekly board words it. ]]
function DailyRules.countdown(seconds: number): string
	return TournamentRules.countdown(seconds)
end

--[[ The store's scope for day `day`: its date, "2026-12-05". ]]
function DailyRules.scope(day: number): string
	return os.date("!%Y-%m-%d", day * DailyRules.DAY) :: string
end

--[[ A whole number in 1 .. 2^31 - 2 from `a` and `b`, the same on every
     machine (Park and Miller's generator, whose products stay inside a
     double's exact integers). ]]
local MODULUS = 2147483647
local function mix(a: number, b: number): number
	local state = (math.abs(math.floor(a)) * 7919 + math.abs(math.floor(b)) * 104729) % MODULUS
	if state == 0 then
		state = 1
	end
	for _ = 1, 4 do
		state = (state * 48271) % MODULUS
	end
	return state
end

--[[ A shuffle of 1..n for block `block`, salted, so two lists never move
     together. ]]
local function shuffle(n: number, block: number, salt: number): { number }
	local order = {}
	for i = 1, n do
		order[i] = i
	end
	local state = mix(block, salt)
	for i = n, 2, -1 do
		state = (state * 48271) % MODULUS
		local j = state % i + 1
		order[i], order[j] = order[j], order[i]
	end
	return order
end

--[[ Day `day`'s entry of a list of `n`: each block of `n` days a shuffle of
     the whole list, so each comes round once a block. A block whose first
     would repeat the last day of the block before starts with its second
     instead (the two swapped), so no entry falls on two days running.
     With `n` of 2 or less nothing can be kept apart; one is one. ]]
local function cycle(day: number, n: number, salt: number): number
	if n <= 1 then
		return 1
	end
	local block = day // n
	local order = shuffle(n, block, salt)
	if n > 2 then
		local before = shuffle(n, block - 1, salt)
		if order[1] == before[n] then
			order[1], order[2] = order[2], order[1]
		end
	end
	return order[day % n + 1]
end

--[[ The twist of day `day`. ]]
function DailyRules.twistOf(day: number): Daily.Twist
	return Daily.twists[cycle(day, #Daily.twists, 11)]
end

--[[ A twist by its key, nil for none. ]]
function DailyRules.twist(key: unknown): Daily.Twist?
	for _, twist in Daily.twists do
		if twist.key == key then
			return twist
		end
	end
	return nil
end

--[[ The Daily Run stages (`StageConfig.daily`), in their order. ]]
function DailyRules.stages(stages: Stages): { number }
	local out = {}
	for index, stage in stages do
		if stage.daily then
			table.insert(out, index)
		end
	end
	table.sort(out)
	return out
end

--[[ The stage day `day` is played on: one of the daily stages, by its own
     shuffle, so the area comes round once every so many days and never two
     days running. ]]
function DailyRules.stageFor(day: number, stages: Stages): number
	local list = DailyRules.stages(stages)
	return list[cycle(day, #list, 23)]
end

--[[ Whether a roster holds a boss or mini-boss: a room the day's fights
     leave to the boss at the end. ]]
local function hasBoss(room: Balance.RoomConfig): boolean
	for _, enemy in room.roster do
		if enemy.boss then
			return true
		end
	end
	return false
end

--[[ The rooms of day `day` on daily stage `index`: `Daily.fights` fight
     rooms drawn by the date from every Rooms level of the stage's area
     (no encounter, no boss, nothing empty), kept in the order the levels
     have them so the run climbs; then the area's first Angel after
     `Daily.angelAfter` of them, if it has one; then the room the area's
     last level ends on, its boss. A stage that is not a daily stage keeps
     its own rooms. ]]
function DailyRules.rooms(day: number, index: number, stages: Stages, rooms: Rooms): { number }
	local stage = stages[index]
	if not stage or not stage.daily or not stage.area then
		return if stage then table.clone(stage.rooms or {}) else {}
	end
	local pool: { number } = {}
	local angel: number? = nil
	local bossRoom: number? = nil
	local seen: { [number]: boolean } = {}
	for _, other in stages do
		if
			other.area ~= stage.area
			or other.level == nil
			or other.daily
			or other.mode ~= "Rooms"
		then
			continue
		end
		local list: { number } = other.rooms or {}
		for _, room in list do
			local config = rooms[room]
			if not config or seen[room] then
				continue
			end
			seen[room] = true
			if config.encounter then
				angel = if angel then math.min(angel, room) else room
			elseif config.enemyCount > 0 and not hasBoss(config) then
				table.insert(pool, room)
			end
		end
		local last = list[#list]
		if last and (not bossRoom or last > bossRoom) then
			bossRoom = last
		end
	end
	table.sort(pool)
	--[[ The date's draw: a shuffle of the pool, its first few kept. ]]
	local state = mix(day, index * 31 + 5)
	for i = #pool, 2, -1 do
		state = (state * 48271) % MODULUS
		local j = state % i + 1
		pool[i], pool[j] = pool[j], pool[i]
	end
	local picked = table.move(pool, 1, math.min(Daily.fights, #pool), 1, {})
	table.sort(picked)
	local out: { number } = {}
	for position, room in picked do
		table.insert(out, room)
		if position == Daily.angelAfter and angel then
			table.insert(out, angel)
		end
	end
	if bossRoom then
		table.insert(out, bossRoom)
	end
	return out
end

--[[ Stage `index` as day `day` plays it: a daily stage with the day's rooms
     in place of its stand-in, any other as it is. ]]
function DailyRules.config(
	day: number,
	index: number,
	stages: Stages,
	rooms: Rooms
): Balance.StageConfig?
	local stage = stages[index]
	if not stage or not stage.daily then
		return stage
	end
	local copy = table.clone(stage)
	copy.rooms = DailyRules.rooms(day, index, stages, rooms)
	return copy
end

--[[ The seed of the day's card draws: the same day deals the same cards to
     the same picks. ]]
function DailyRules.seed(day: number): number
	return mix(day, 97)
end

--[[ The day's Mythic for a class (MYTHIC LOAN): one of `catalog`'s Mythics
     of that class that is an area's (not a set's, not earned), the one of
     `area` if there is one, else the date's pick of them. Nil with none. ]]
export type Weapon = {
	weapon: string,
	class: string,
	rarity: string,
	area: number,
	set: string?,
	earned: boolean?,
}
function DailyRules.mythicFor(day: number, class: string, catalog: { any }, area: number): string?
	local mythics: { Weapon } = {}
	-- any: `ShopRules.catalog`'s entries carry more than these fields
	for _, item in catalog do
		local entry = item :: Weapon
		if
			entry.class == class
			and entry.rarity == "Mythic"
			and entry.set == nil
			and not entry.earned
		then
			if entry.area == area then
				return entry.weapon
			end
			table.insert(mythics, entry)
		end
	end
	if #mythics == 0 then
		return nil
	end
	return mythics[mix(day, 61) % #mythics + 1].weapon
end

--[[ The score of clearing `rooms` rooms `seconds` into the run. ]]
function DailyRules.score(rooms: number, seconds: number): number
	return TournamentRules.score(rooms, seconds)
end

function DailyRules.roomsOf(score: number): number
	return TournamentRules.floorOf(score)
end

function DailyRules.tenthsOf(score: number): number
	return TournamentRules.tenthsOf(score)
end

function DailyRules.valid(score: unknown): boolean
	return TournamentRules.valid(score)
end

--[[ A score's time as the board writes it: "4:07". ]]
function DailyRules.clock(score: number): string
	return TournamentRules.clock(DailyRules.tenthsOf(score))
end

--[[ A board's line for a score: "12 ROOMS  4:07". ]]
function DailyRules.describe(score: number): string
	local rooms = DailyRules.roomsOf(score)
	return `{rooms} {if rooms == 1 then "ROOM" else "ROOMS"}  {TournamentRules.clock(
		DailyRules.tenthsOf(score)
	)}`
end

--[[ A fresh state: nothing played. ]]
function DailyRules.new(): State
	return { day = 0, best = 0, cleared = 0 }
end

local function whole(value: unknown): number
	if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return math.floor(value)
end

--[[ A stored state as one to trust, field by field. ]]
function DailyRules.read(raw: unknown): State
	local state = DailyRules.new()
	if type(raw) ~= "table" then
		return state
	end
	local data = raw :: { [string]: unknown }
	state.day = whole(data.day)
	state.best = if DailyRules.valid(data.best) then data.best :: number else 0
	if state.best == 0 then
		state.day = 0
	end
	state.cleared = whole(data.cleared)
	return state
end

--[[ The player's best on day `day`, 0 for none. ]]
function DailyRules.bestOn(state: State, day: number): number
	return if state.day == day then state.best else 0
end

--[[ Notes `score` on day `day`: true when it is a new best for that day
     (an older day's best is let go). ]]
function DailyRules.note(state: State, day: number, score: number): boolean
	if not DailyRules.valid(score) then
		return false
	end
	if state.day ~= day then
		state.day = day
		state.best = 0
	end
	if score <= state.best then
		return false
	end
	state.best = score
	return true
end

--[[ Whether day `day`'s run has been cleared. ]]
function DailyRules.clearedOn(state: State, day: number): boolean
	return state.cleared == day
end

--[[ The day's clear: marked, and true the first time that day (its prize
     owed), false after. ]]
function DailyRules.claim(state: State, day: number): boolean
	if state.cleared == day then
		return false
	end
	state.cleared = day
	return true
end

return DailyRules
