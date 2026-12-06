--!strict
--[[
	The Daily Run's scores and prize (`docs/DAILY.md`, `Config/Daily`,
	`Util/DailyRules`): each player's best of the day (rooms cleared, then
	time), and the day's prize for the first clear.

	**No board stands in the lobby** since 2026-12-06 (owner: "There should
	be farthest adventurer, and highest endless room reached. only 2
	leaderboards"). TODAY'S RUNNERS is not built; the day's bests are still
	recorded and written, the prize still pays, and `attach` still draws
	the board on any face it is given, should it come back. With no board
	the minute's read of the top is not spent.

	**The store** is the weekly tournament's shape (`Run/WeeklyTournament`,
	`docs/LEADERBOARD.md`): one OrderedDataStore, `Daily.storeName`, scoped
	by the day's date, keyed by user id, holding the day's best score. A
	best is written only when it improves, at most every
	`Leaderboard.flushEvery` per player, when they leave and as the server
	closes; `UpdateAsync` keeps the better of it and what is stored. The top
	is read every `Leaderboard.refreshEvery`. A player's own best today comes
	from their save on join (`SaveSchema` `daily`), so joining costs no read.

	**Runs are played on servers of their own** (`Run/Party`): the run's
	server records (`record`, `clear`) and writes; the lobby's reads and
	draws. Both start this module.

	**The prize** is paid on the run's server as the run is won
	(`RoomController`), once a UTC day: marked in the save and paid in one
	step with nothing yielding between (`DailyRules.claim`), so a clear sent
	twice pays once.

	**Studio** never writes the store (`Leaderboard.writeFromStudio`).
	`Remotes.DebugDaily` (Studio only): `("shift", s)` moves the day's clock
	on (with no seconds, to the next day), `("rooms", n, s)` records a run as
	a room clear would, `("clear", n, s)` a win of n rooms (the prize as a
	won run pays it), `("rival", n)` puts n made-up players on today's
	board.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BoardRank = require(ReplicatedStorage.Shared.Util.BoardRank)
local Daily = require(ReplicatedStorage.Shared.Config.Daily)
local DailyRules = require(ReplicatedStorage.Shared.Util.DailyRules)
local LaunchLocks = require(ReplicatedStorage.Shared.Util.LaunchLocks)
local Leaderboard = require(ReplicatedStorage.Shared.Config.Leaderboard)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RewardRules = require(ReplicatedStorage.Shared.Util.RewardRules)

local BoardYou = require(script.Parent.BoardYou)
local Inbound = require(script.Parent.Parent.Net.Inbound)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Rewards = require(script.Parent.Parent.Data.Rewards)

local log = Log.forTag("Daily")

local DailyRun = {}

export type Entry = { userId: number, name: string, score: number }

type Row = { rank: TextLabel, name: TextLabel, rooms: TextLabel, time: TextLabel }
type Board = { gui: SurfaceGui, rows: { Row }, countdown: TextLabel }

local started = false
--[[ No store calls at all: Studio without API access. ]]
local apiOff = false
local writes = false
local warned = false
--[[ Studio's fake clock: seconds added to the real one. ]]
local shift = 0

local stores: { [number]: OrderedDataStore } = {}
local day = 0
--[[ Today's bests, by user id. ]]
local best: { [number]: number } = {}
--[[ Bests to write, by "day:userId", with the score to write. ]]
local dirty: { [string]: { day: number, userId: number, score: number } } = {}
local lastFlush: { [number]: number } = {}
local names: { [number]: string } = {}
local inFlight = 0

local fetched: { Entry } = {}
local current: { Entry } = {}
local signature = ""
local boards: { Board } = {}
local shownCountdown = ""

--[[ The Unix second this server goes by: the real one, plus Studio's shift. ]]
function DailyRun.now(): number
	return os.time() + shift
end

--[[ Today, as this server reckons it. ]]
function DailyRun.today(): number
	return DailyRules.day(DailyRun.now())
end

--[[ The stage today's run is played on (`Util/DailyRules.stageFor`). ]]
function DailyRun.stageToday(): number
	return DailyRules.stageFor(DailyRun.today(), Balance.Stages)
end

--[[ The Endless portal: the Daily Run has its gate (beat 1-10 at launch). ]]
local function endlessPortal(): LobbyConfig.Portal?
	for _, portal in LobbyConfig.portals do
		if portal.levels and portal.levels[1] == Balance.endlessStage then
			return portal
		end
	end
	return nil
end

--[[ Whether this player may start today's run: their save is in and the
     Endless portal's gate is open to them (`Util/LaunchLocks`). ]]
function DailyRun.open(player: Player): boolean
	local profile = PlayerData.get(player)
	local portal = endlessPortal()
	if not profile or not portal then
		return false
	end
	return LaunchLocks.portalOpen(portal, profile.levelsBeaten, profile.bossesBeaten)
end

local function fallBack(reason: string)
	if warned then
		return
	end
	warned = true
	log.warn("the daily board shows this server's players only: %s", reason)
end

local function noteFailure(err: any)
	local message = tostring(err)
	if
		string.find(message, "StudioAccessToApisNotAllowed", 1, true)
		or string.find(message, "API Services", 1, true)
	then
		apiOff = true
	end
	fallBack(message)
end

local function storeFor(d: number): OrderedDataStore?
	if apiOff then
		return nil
	end
	local open = stores[d]
	if open then
		return open
	end
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(Daily.storeName, DailyRules.scope(d))
	end)
	if not ok then
		noteFailure(result)
		return nil
	end
	stores[d] = result
	return result
end

local function nameOf(userId: number): string
	local found = names[userId]
	if found then
		return found
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.Name
		return player.Name
	end
	if userId <= 0 then
		return `#{userId}`
	end
	local ok, result = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(result) == "string" then
		names[userId] = result
		return result
	end
	return `#{userId}`
end

--[[ The store's top with this server's bests folded in, best first; ties to
     the lower user id, so the order holds still between redraws. ]]
local function merge(): { Entry }
	local scores: { [number]: number } = {}
	for _, entry in fetched do
		scores[entry.userId] = entry.score
	end
	for userId, score in best do
		if score > (scores[userId] or 0) then
			scores[userId] = score
		end
	end
	local list: { Entry } = {}
	for userId, score in scores do
		table.insert(list, { userId = userId, name = names[userId] or `#{userId}`, score = score })
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.userId < b.userId
	end)
	return list
end

local function medal(rank: number): Color3?
	local colors = Leaderboard.colors
	if rank == 1 then
		return colors.gold
	elseif rank == 2 then
		return colors.silver
	elseif rank == 3 then
		return colors.bronze
	end
	return nil
end

local function draw(board: Board)
	local colors = Leaderboard.colors
	local place = 0
	for rank, row in board.rows do
		local entry = current[rank]
		if entry then
			-- a tie shares the better place
			local above = current[rank - 1]
			if not above or above.score ~= entry.score then
				place = rank
			end
			local color = medal(place) or colors.text
			local rooms = DailyRules.roomsOf(entry.score)
			row.rank.Text = `{place}.`
			row.rank.TextColor3 = color
			row.name.TextColor3 = color
			row.name.Text = entry.name
			row.rooms.Text = `{rooms} {if rooms == 1 then "ROOM" else "ROOMS"}`
			row.time.Text = DailyRules.clock(entry.score)
		else
			row.rank.Text = `{rank}.`
			row.rank.TextColor3 = colors.empty
			row.name.TextColor3 = colors.empty
			row.name.Text = Leaderboard.emptyName
			row.rooms.Text = ""
			row.time.Text = ""
		end
	end
	board.countdown.Text = shownCountdown
end

local function eachBoard(action: (Board) -> ())
	for index = #boards, 1, -1 do
		local board = boards[index]
		if board.gui.Parent then
			action(board)
		else
			table.remove(boards, index)
		end
	end
end

local function refreshBoards()
	local all = merge()
	local scored: { BoardRank.Scored } = {}
	for _, entry in all do
		table.insert(scored, { userId = entry.userId, score = entry.score })
	end
	local read: { BoardRank.Scored } = {}
	for _, entry in fetched do
		table.insert(read, { userId = entry.userId, score = entry.score })
	end
	BoardYou.publish(
		"Daily",
		scored,
		BoardRank.cutoff(read, Leaderboard.rankDepth),
		DailyRules.describe
	)
	local top = table.move(all, 1, math.min(#all, Leaderboard.rows), 1, {})
	local parts = {}
	for _, entry in top do
		table.insert(parts, `{entry.userId}:{entry.score}:{entry.name}`)
	end
	local drawn = table.concat(parts, ",")
	if drawn == signature then
		return
	end
	signature = drawn
	current = top
	eachBoard(draw)
end

local function tickCountdown()
	--[[ For the PLAY card (`UI/AreaScreen`): the day this server reckons
	     it is, and in Studio how far its clock is shifted. ]]
	workspace:SetAttribute(Daily.todayAttribute, day)
	workspace:SetAttribute(Daily.shiftAttribute, if shift ~= 0 then shift else nil)
	local words = DailyRules.countdown(DailyRules.resetsIn(DailyRun.now()))
	if words == shownCountdown then
		return
	end
	shownCountdown = words
	eachBoard(function(board)
		board.countdown.Text = words
	end)
end

--[[ Writes one best, keeping the better of it and what is stored, and
     writing nothing when the stored one is as good. ]]
local function flush(key: string)
	local entry = dirty[key]
	if not entry then
		return
	end
	dirty[key] = nil
	lastFlush[entry.userId] = os.clock()
	local value = entry.score
	local target = storeFor(entry.day)
	if not target or not writes then
		return
	end
	local stored = 0
	inFlight += 1
	local ok, err = pcall(function()
		local keepBetter: any = function(old: any): number?
			stored = if DailyRules.valid(old) then old else 0
			if value <= stored then
				return nil
			end
			return value
		end
		target:UpdateAsync(tostring(entry.userId), keepBetter)
	end)
	inFlight -= 1
	if not ok then
		dirty[key] = entry
		noteFailure(err)
		return
	end
	if entry.day == day and stored > (best[entry.userId] or 0) then
		best[entry.userId] = stored
	end
end

local function readTop()
	local d = day
	local target = storeFor(d)
	if not target then
		return
	end
	local ok, result = pcall(function()
		return target:GetSortedAsync(false, Leaderboard.rankDepth):GetCurrentPage()
	end)
	if not ok then
		noteFailure(result)
		return
	end
	local list: { Entry } = {}
	for _, item in result :: { any } do
		local userId = tonumber(item.key)
		if userId and DailyRules.valid(item.value) then
			local name = if #list < Leaderboard.rows
				then nameOf(userId)
				else names[userId] or `#{userId}`
			table.insert(list, { userId = userId, name = name, score = item.value })
		end
	end
	-- the day turned while the read was out: it belongs to the old one
	if d == day then
		fetched = list
	end
end

--[[ Publishes whether this player has cleared today's run, for the PLAY
     card's tick (`UI/AreaScreen`). ]]
local function publishCleared(player: Player)
	local profile = PlayerData.get(player)
	local state = profile and profile.daily
	player:SetAttribute(
		Daily.clearedAttribute,
		if state and DailyRules.clearedOn(state, day) then day else nil
	)
end

--[[ The day has turned: the board starts empty. ]]
local function roll(to: number)
	log.info("day %s is over; %s begins", DailyRules.scope(day), DailyRules.scope(to))
	best = {}
	fetched = {}
	day = to
	signature = "-"
	for _, player in Players:GetPlayers() do
		local profile = PlayerData.get(player)
		local saved = if profile then DailyRules.bestOn(profile.daily, day) else 0
		if saved > 0 then
			best[player.UserId] = saved
		end
		publishCleared(player)
	end
	refreshBoards()
	eachBoard(draw)
end

local function checkDay()
	local d = DailyRun.today()
	if d ~= day then
		roll(d)
	end
end

local function welcome(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	names[player.UserId] = player.Name
	local saved = DailyRules.bestOn(profile.daily, day)
	if saved > (best[player.UserId] or 0) then
		best[player.UserId] = saved
	end
	publishCleared(player)
	refreshBoards()
end

--[[ This player has cleared `rooms` rooms of `onDay`'s run, `seconds` into
     it. Only a better score than their best that day changes anything; a
     run of a day that is over is not counted. ]]
function DailyRun.record(player: Player, onDay: number, rooms: number, seconds: number)
	if type(rooms) ~= "number" or rooms ~= math.floor(rooms) or rooms < 1 then
		return
	end
	if type(seconds) ~= "number" or seconds ~= seconds then
		return
	end
	checkDay()
	if onDay ~= day then
		return
	end
	local userId = player.UserId
	local score = DailyRules.score(rooms, seconds)
	names[userId] = player.Name
	local profile = PlayerData.get(player)
	if profile and DailyRules.note(profile.daily, day, score) then
		PlayerData.touch(player)
	end
	if score <= (best[userId] or 0) then
		return
	end
	best[userId] = score
	dirty[`{day}:{userId}`] = { day = day, userId = userId, score = score }
	refreshBoards()
end

--[[ This player has won `onDay`'s run, `rooms` long, `seconds` into it: the
     board is told, and the day's prize is paid if this is their first
     clear that day (and the day is still today). True when it paid. ]]
function DailyRun.clear(player: Player, onDay: number, rooms: number, seconds: number): boolean
	DailyRun.record(player, onDay, rooms, seconds)
	local profile = PlayerData.get(player)
	if not profile or onDay ~= day then
		return false
	end
	-- marked and paid in one step: nothing yields between
	if not DailyRules.claim(profile.daily, onDay) then
		return false
	end
	local prize = Daily.prize
	local kind = RewardRules.bonusKind(onDay)
	log.info("%s clears the daily run of %s: paid", player.Name, DailyRules.scope(onDay))
	Rewards.pay(player, {
		gems = prize.gems,
		coins = prize.coins,
		eggs = if kind == "Egg" then 1 else 0,
		crates = if kind == "Crate" then 1 else 0,
	}, "Daily", DailyRules.scope(onDay))
	publishCleared(player)
	return true
end

local function debugHandler(player: Player, action: unknown, a: unknown, b: unknown)
	local n = if type(a) == "number" and a == a then a else nil
	if action == "shift" then
		shift += if n then math.floor(n) else DailyRules.resetsIn(DailyRun.now()) + 1
		log.info(
			"Studio: the daily clock is now %s (shifted %d s)",
			os.date("!%c", DailyRun.now()),
			shift
		)
		checkDay()
		tickCountdown()
	elseif action == "rooms" and n then
		DailyRun.record(player, day, n, if type(b) == "number" and b == b then b else 60)
	elseif action == "clear" then
		-- a win of today's run as `RoomController` reports one
		DailyRun.clear(
			player,
			day,
			if n then math.floor(n) else 12,
			if type(b) == "number" and b == b then b else 300
		)
	elseif action == "rival" then
		for i = 1, math.clamp(if n then math.floor(n) else 9, 1, 120) do
			local id = -i
			names[id] = `RIVAL {i}`
			best[id] = DailyRules.score(math.random(1, 12), math.random(60, 900))
		end
		refreshBoards()
	end
end

--[[ Studio's clock shift, for the clients' PLAY card to match. ]]
function DailyRun.shift(): number
	return shift
end

--[[ Opens today's store and starts the loops. Once. ]]
function DailyRun.start()
	if started then
		return
	end
	started = true
	day = DailyRun.today()
	writes = not RunService:IsStudio() or Leaderboard.writeFromStudio
	if not writes then
		log.info("Studio: daily runs are kept in memory, not written to %s", Daily.storeName)
	end
	storeFor(day)
	tickCountdown()

	-- every second: the day, the countdown, writes due
	task.spawn(function()
		while true do
			task.wait(1)
			checkDay()
			tickCountdown()
			local clock = os.clock()
			for key, entry in dirty do
				if clock - (lastFlush[entry.userId] or -math.huge) >= Leaderboard.flushEvery then
					task.spawn(flush, key)
				end
			end
		end
	end)

	task.spawn(function()
		while true do
			--[[ The top is read for a board to draw, and none stands in the
			     lobby since 2026-12-06, so the read is not spent. ]]
			if #boards > 0 then
				readTop()
			end
			refreshBoards()
			task.wait(Leaderboard.refreshEvery)
		end
	end)

	PlayerData.onLoaded(welcome)

	Players.PlayerRemoving:Connect(function(player)
		local userId = player.UserId
		for key, entry in dirty do
			if entry.userId == userId then
				task.spawn(flush, key)
			end
		end
		lastFlush[userId] = nil
	end)

	game:BindToClose(function()
		for key in dirty do
			task.spawn(flush, key)
		end
		local deadline = os.clock() + Leaderboard.closeWait
		while inFlight > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	if RunService:IsStudio() then
		Inbound.debug(Remotes.DebugDaily, debugHandler)
	end
end

local function label(
	parent: Instance,
	x: number,
	width: number,
	align: Enum.TextXAlignment
): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromScale(x, 0.12)
	text.Size = UDim2.fromScale(width, 0.76)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextXAlignment = align
	text.TextColor3 = Leaderboard.colors.text
	text.Text = ""
	text.Parent = parent
	return text
end

--[[ Draws the board on `face`'s front: the heading and the countdown,
     `Leaderboard.rows` rows of rank, name, rooms and time, and the YOU
     row, kept up to date. The weekly board's build. ]]
function DailyRun.attach(face: BasePart)
	local existing = face:FindFirstChild("Today")
	if existing then
		existing:Destroy()
	end
	local colors = Leaderboard.colors
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Today"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = Leaderboard.pixelsPerStud
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false

	local back = Instance.new("Frame")
	back.Name = "Board"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = colors.board
	back.BorderSizePixel = 0
	back.Parent = gui

	local count = Leaderboard.rows
	local pad = Leaderboard.padding
	local gap = Leaderboard.gap
	-- the heading, the rows, then the YOU row (`Run/BoardYou`)
	local height = (1 - pad * 2 - gap * (count + 1)) / (count + 2)

	local head = Instance.new("Frame")
	head.Name = "Heading"
	head.BackgroundTransparency = 1
	head.Position = UDim2.fromScale(pad, pad)
	head.Size = UDim2.fromScale(1 - pad * 2, height)
	head.Parent = back
	local title = label(head, 0.02, 0.56, Enum.TextXAlignment.Left)
	title.Name = "Title"
	title.Text = Daily.heading
	title.TextColor3 = Daily.colors.heading
	local countdown = label(head, 0.58, 0.4, Enum.TextXAlignment.Right)
	countdown.Name = "Countdown"
	countdown.TextColor3 = Daily.colors.countdown

	local columns = Daily.columns
	local rows: { Row } = {}
	for rank = 1, count do
		local frame = Instance.new("Frame")
		frame.Name = `Row{rank}`
		frame.Position = UDim2.fromScale(pad, pad + rank * (height + gap))
		frame.Size = UDim2.fromScale(1 - pad * 2, height)
		frame.BackgroundColor3 = colors.row
		frame.BorderSizePixel = 0
		frame.Parent = back
		local stroke = Instance.new("UIStroke")
		stroke.Color = colors.rowOutline
		stroke.Thickness = 2
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = frame

		local x = 0.02
		local inner = 0.96
		local rankLabel = label(frame, x, columns.rank * inner, Enum.TextXAlignment.Left)
		x += columns.rank * inner
		local nameLabel = label(frame, x, columns.name * inner, Enum.TextXAlignment.Left)
		x += columns.name * inner
		local roomsLabel = label(frame, x, columns.rooms * inner, Enum.TextXAlignment.Right)
		roomsLabel.TextColor3 = colors.area
		x += columns.rooms * inner
		local timeLabel = label(frame, x, columns.time * inner, Enum.TextXAlignment.Right)
		timeLabel.TextColor3 = Daily.colors.time
		rows[rank] = { rank = rankLabel, name = nameLabel, rooms = roomsLabel, time = timeLabel }
	end

	BoardYou.row(back, "Daily", pad + (count + 1) * (height + gap), height)
	local board: Board = { gui = gui, rows = rows, countdown = countdown }
	table.insert(boards, board)
	draw(board)
	refreshBoards()
	gui.Parent = face
end

return DailyRun
