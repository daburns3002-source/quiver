--!strict
--[[
	Co-op parties (`docs/COOP.md`): one party per server.

	The lobby is the public server. START at a portal takes the starter, the
	starter's lobby party if they lead one (`Run/Parties`, `Util/PartyRules`:
	every member free in the lobby with the level open; one who cannot come
	is told why), and whoever else stands in that portal and is in no other
	party (up to `Coop.maxParty`; a start from the lobby's PLAY screen, away
	from the portal, takes no one from the portal: `Util/PlayPortal.alone`).
	A party member who starts without the whole party leaves it. It reserves a
	private server of this same place (`TeleportService:ReserveServer`) and
	sends them there together. Solo runs go the same way, so a run never
	pulls in a stranger who happens to share the lobby.

	A **run server** (a reserved one) waits for its party to arrive, up to
	`Coop.arrivalWait`, then starts the stage they asked for, with the
	party's size locked at the players present (`Coop.ATTRIBUTE`). Nobody
	joins once it has started. LOBBY, or the end of an area, sends the whole
	party back to a public lobby together. A lobby party that went whole is
	carried both ways in the teleport's data (`groups`) and forms again where
	it lands (`Parties`).

	What a teleport carries passes through the client, so the run server
	checks the level again against the leader's own saved profile
	(`Lobby.levelOpen`) before playing it.

	**In Studio** there are no teleports: START plays the run in place, with
	every player in the server in it, which is what Studio's multi-client
	test exercises.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Coop = require(ReplicatedStorage.Shared.Util.Coop)
local Daily = require(ReplicatedStorage.Shared.Config.Daily)
local DailyRun = require(script.Parent.DailyRun)
local Inbound = require(script.Parent.Parent.Net.Inbound)
local Lobby = require(script.Parent.Lobby)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Parties = require(script.Parent.Parties)
local PartyRules = require(ReplicatedStorage.Shared.Util.PartyRules)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RoomController = require(script.Parent.RoomController)
local RunSession = require(script.Parent.RunSession)
local StageAssets = require(script.Parent.StageAssets)
local Wallet = require(script.Parent.Parent.Data.Wallet)

local log = Log.forTag("Party")

local Party = {}

--[[ The Player attribute that tells a client fresh from the join what comes
     after its loading screen (`Main.client`): "Tutorial" (it is on its way to
     the tutorial's server: the loading screen stays), "Story" (the title,
     then the story) or "Lobby" (a returning player: the title only, then
     whatever BEGIN ADVENTURE owes them). ]]
Party.ROUTE = "JoinRoute"

local notice = Remotes.event(Remotes.PartyNotice)

--[[ In Studio, which has no reserved servers: a `DevRunServer` attribute on
     Workspace, set in Edit before Play to "portal:level" ("1:1"), plays this
     server as the run server of that level with whoever joins as its party,
     so a run server's boot (no lobby, the stage's meshes first; `Main`,
     `Run/StageAssets`) can be played and measured. Studio plays a trip back
     to the lobby by starting the playtest again; "1:1:stay" refuses the trip
     instead, to test the lobby that then stands in (`Party.standIn`). Never
     read in a live server. ]]
Party.DEV_RUN = "DevRunServer"

local function devRun(): string?
	local value = if RunService:IsStudio() then Workspace:GetAttribute(Party.DEV_RUN) else nil
	return if type(value) == "string" then value else nil
end

--[[ Whether this server is a party's run server: a reserved server, which
     has a private id but no owner. ]]
function Party.isRunServer(): boolean
	return (game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0) or devRun() ~= nil
end

--[[ The Workspace attribute a run server sets as it sends its party back to
     a lobby: every client covers the wait with the travel screen
     (`first/Loading`), as the trip itself is covered. Cleared if the trip
     fails, once the lobby here stands in (`Party.standIn`). ]]
Party.LEAVING = "Leaving"

--[[ Set by `Main` on a run server, which builds no lobby until one is
     needed: builds it and puts everyone in it. ]]
Party.standIn = nil :: (() -> ())?

--[[ Whether START teleports: everywhere but Studio, which cannot. ]]
local function teleports(): boolean
	return not RunService:IsStudio()
end

--[[ The players a run in place takes in: everyone off the title. ]]
local function inPlace(): number
	local count = 0
	for _, session in RunSession.all() do
		if not session.atTitle and session.character then
			count += 1
		end
	end
	return math.clamp(count, 1, Coop.maxParty)
end

--[[ Locks the party size for the run about to start. ]]
local function lock(size: number)
	Workspace:SetAttribute(Coop.ATTRIBUTE, math.clamp(size, 1, Coop.maxParty))
end

--[[ The longest an area's loading screen holds the run for one slow client,
     and the longer it holds when someone is watching the area's cutscene
     (`Config/AreaCutscenes`: about 32 s, after up to 5 s for its frames). ]]
local AREA_LOAD_LIMIT = 20
local CUTSCENE_LOAD_LIMIT = 60
local areaLoading = false

--[[ Before any level: its first room is sent ahead and everyone holds on a
     loading screen until they have it, or until `AREA_LOAD_LIMIT`. Every
     level, since 2026-12-05 (owner: "make sure everything loads correctly
     before displaying and there is no missing models or textures"): it was
     an area's first only, so the tutorial, 1-2 to 1-10, Endless and NEXT
     LEVEL showed their first room as it loaded. With everything fetched
     already this costs the time the room takes to arrive, under a loading
     screen that is up anyway.

     A player who has not seen the area's cutscene (`Config/AreaCutscenes`)
     watches it over that loading screen; their `AreaLoaded` after it marks
     it seen (`Wallet.sawCutscene`). It plays first right after the boss
     before it falls (`UI/EndScreen`), so this is for a player who was past
     that boss already. ]]
local function loadArea(stage: number)
	local target = Balance.Stages[stage]
	local area = if target then target.area else nil
	local owed: { [Player]: boolean } = {}
	local anyOwed = false
	for _, player in Players:GetPlayers() do
		if Wallet.cutsceneOwed(player, area) then
			owed[player] = true
			anyOwed = true
		end
	end
	if not RoomController.prepareFirstRoom(stage) then
		return
	end
	local waiting: { [Player]: boolean } = {}
	for _, player in Players:GetPlayers() do
		waiting[player] = true
	end
	local connection = Inbound.on(Remotes.AreaLoaded, function(player, watched)
		waiting[player] = nil
		if owed[player] and watched == true then
			Wallet.sawCutscene(player, area)
		end
	end)
	for _, player in Players:GetPlayers() do
		Remotes.event(Remotes.AreaLoading):FireClient(player, if owed[player] then area else nil)
	end
	local deadline = os.clock() + (if anyOwed then CUTSCENE_LOAD_LIMIT else AREA_LOAD_LIMIT)
	while next(waiting) and os.clock() < deadline do
		task.wait(0.1)
		for player in waiting do
			if player.Parent == nil then
				waiting[player] = nil
			end
		end
	end
	connection:Disconnect()
end

--[[ Starts `stage` here, with the party size locked first so the first
     fight is built for it; on hard with `hard` (`Util/HardRules`). ]]
local function startHere(stage: number, size: number, hard: boolean?)
	if areaLoading then
		return
	end
	areaLoading = true
	lock(size)
	--[[ What the stage is built from, before its first room is: a run's own
	     server has fetched nothing else yet (`Run/StageAssets`). ]]
	local fetched, why = pcall(function()
		StageAssets.ensure(stage)
	end)
	if not fetched then
		log.warn("stage assets failed: %s", tostring(why))
	end
	local ok, problem = pcall(function()
		loadArea(stage)
	end)
	if not ok then
		log.warn("area load failed: %s", tostring(problem))
	end
	areaLoading = false
	RoomController.beginStage(stage, hard)
end

--[[ NEXT LEVEL, from a Victory (`RoomController.requestRestart`): the next
     level's meshes if this server has not fetched them yet, then its first
     room to everyone, as before a level started from the lobby. ]]
RoomController.beforeNext = function(stage: number)
	if areaLoading then
		return
	end
	areaLoading = true
	local fetched, why = pcall(function()
		StageAssets.ensure(stage)
	end)
	if not fetched then
		log.warn("stage assets failed: %s", tostring(why))
	end
	local ok, problem = pcall(function()
		loadArea(stage)
	end)
	if not ok then
		log.warn("area load failed: %s", tostring(problem))
	end
	areaLoading = false
end

local busy: { [Player]: boolean } = {}

--[[ Sends `members` to a fresh reserved server to play portal `index`'s
     level `level`, with the lobby party that goes whole (`carry`). A
     failure is told to each member. ]]
local function send(
	members: { Player },
	index: number,
	level: number,
	leader: Player,
	hard: boolean,
	carry: PartyRules.Party?,
	daily: boolean?
)
	local ids = {}
	for _, member in members do
		busy[member] = true
		table.insert(ids, member.UserId)
		notice:FireClient(member, "TRAVELLING...")
	end
	local ok, err = pcall(function()
		local code = TeleportService:ReserveServer(game.PlaceId)
		local options = Instance.new("TeleportOptions")
		-- through `any`: CI's type definitions predate this property
		local untyped: any = options
		untyped.ReservedServerAccessCode = code
		options:SetTeleportData({
			arrowborne = true,
			portal = index,
			level = level,
			hard = hard,
			leader = leader.UserId,
			party = ids,
			groups = if carry then { carry } else nil,
			-- the Daily Run: the run's server decides which day and stage
			daily = if daily then true else nil,
		})
		TeleportService:TeleportAsync(game.PlaceId, members, options)
	end)
	if not ok then
		log.warn("party teleport failed: %s", tostring(err))
		Parties.stay(members)
		for _, member in members do
			busy[member] = nil
			notice:FireClient(member, "COULD NOT START. TRY AGAIN")
		end
	end
end

--[[
	START at portal `index`, level `level`, from `starter` (already checked
	by `Lobby.levelOpen`, which gave `stage`). The run takes the starter,
	the lobby party they lead (`Parties.plan`: each member free in the lobby
	with the level open, wherever they stand), and whoever else stands at
	that portal and has the level open too; with `alone` (a start from the
	lobby's PLAY screen, away from the portal: `Util/PlayPortal.alone`) no
	one from the portal. On `hard` (already checked by `Lobby.hardOpen`)
	only those with it open on hard go along.
]]
function Party.start(
	starter: Player,
	index: number,
	level: number,
	stage: number,
	alone: boolean?,
	hard: boolean?
)
	if busy[starter] then
		return
	end
	local onHard = hard == true
	if not teleports() then
		startHere(stage, inPlace(), onHard)
		return
	end
	local standing: { number } = {}
	local byId: { [number]: Player } = {}
	for player in RunSession.all() do
		byId[player.UserId] = player
	end
	--[[ Why a member of the starter's party cannot come, or nil. ]]
	local function why(id: number): string?
		local player = byId[id]
		local session = player and RunSession.get(player)
		if not player or not session or session.atTitle then
			return "TITLE"
		end
		if
			busy[player]
			or not session.root
			or player:GetAttribute(RunSession.ARRIVED) ~= true
			or player:GetAttribute("ClassSelecting") == true
		then
			return "BUSY"
		end
		local profile = PlayerData.get(player)
		local beaten = if profile then profile.levelsBeaten else nil
		local bosses = if profile then profile.bossesBeaten else nil
		local open = if onHard
			then Lobby.hardOpen(
				index,
				level,
				beaten,
				bosses,
				if profile then profile.hardBeaten else nil
			)
			else Lobby.levelOpen(index, level, beaten, bosses)
		if open ~= stage then
			return if onHard then "LOCKED_HARD" else "LOCKED"
		end
		return nil
	end
	for player, session in RunSession.all() do
		local root = session.root
		if
			not alone
			and player ~= starter
			and root
			and not session.atTitle
			and not busy[player]
		then
			local profile = PlayerData.get(player)
			local beaten = if profile then profile.levelsBeaten else nil
			local bosses = if profile then profile.bossesBeaten else nil
			local hardBeaten = if profile then profile.hardBeaten else nil
			if
				Lobby.startFor(root.Position, index, level, beaten, bosses, onHard, hardBeaten)
				== stage
			then
				table.insert(standing, player.UserId)
			end
		end
	end
	byId[starter.UserId] = starter
	local plan = Parties.plan(starter, standing, why)
	local members: { Player } = {}
	for _, id in plan.going do
		table.insert(members, byId[id])
	end
	log.info("%s starts portal %d level %d with %d", starter.Name, index, level, #members)
	Parties.depart(starter, plan)
	task.spawn(send, members, index, level, starter, onHard, plan.carry)
end

--[[ DAILY RUN on the PLAY screen (`Remotes.DailyStart`, already checked by
     `Run/DailyRun.open`): today's Daily Run, alone. In place in Studio, the
     day published first so its rooms are the ones fetched; otherwise to a
     server of its own, which decides the day and the stage itself. ]]
function Party.startDaily(starter: Player)
	if busy[starter] then
		return
	end
	if not teleports() then
		Workspace:SetAttribute(Daily.dayAttribute, DailyRun.today())
		startHere(DailyRun.stageToday(), 1)
		return
	end
	log.info("%s starts the daily run", starter.Name)
	task.spawn(send, { starter }, 0, 0, starter, false, nil, true)
end

--[[ The tutorial: always solo. On BEGIN ADVENTURE's end, or with `story` on
     join, before the title (Fable's loop review, 2026-11-11: one loading
     screen fewer): the player goes while the join's loading screen is still
     up and plays the intro and the story on the tutorial's server
     (`story = true` in the teleport data). Whether it can go now is
     `Party.canTravel`. ]]
function Party.canTravel(): boolean
	return teleports()
end

function Party.startTutorial(player: Player, stage: number, story: boolean?, seen: boolean?)
	if not teleports() then
		startHere(stage, 1)
		return
	end
	if busy[player] then
		return
	end
	-- the tutorial is not behind a portal: portal 0 says so
	task.spawn(function()
		busy[player] = true
		local ok, err = pcall(function()
			local code = TeleportService:ReserveServer(game.PlaceId)
			local options = Instance.new("TeleportOptions")
			-- through `any`: CI's type definitions predate this property
			local untyped: any = options
			untyped.ReservedServerAccessCode = code
			options:SetTeleportData({
				arrowborne = true,
				tutorial = stage,
				story = story == true,
				-- the title only: this player has seen the story
				seen = seen == true,
				leader = player.UserId,
				party = { player.UserId },
			})
			TeleportService:TeleportAsync(game.PlaceId, { player }, options)
		end)
		if not ok then
			busy[player] = nil
			if story then
				-- on join: the title and the story play here, and their end
				-- tries again (`Main` IntroBegin)
				log.warn("tutorial teleport on join failed, story here: %s", tostring(err))
				player:SetAttribute(Party.ROUTE, if seen then "Lobby" else "Story")
				return
			end
			-- a tutorial that cannot travel plays here instead
			log.warn("tutorial teleport failed, playing in place: %s", tostring(err))
			startHere(stage, 1)
		end
	end)
end

--[[ Seconds a trip back to the lobby may take to carry everyone off before
     the lobby here stands in. A trip takes a few. ]]
local LEAVE_LIMIT = 20

--[[ The lobby here after all: a trip back that failed. ]]
local function standInHere()
	local build = Party.standIn
	if build then
		local ok, problem = pcall(function()
			build()
		end)
		if not ok then
			log.warn("the stand-in lobby failed: %s", tostring(problem))
		end
	end
	Workspace:SetAttribute(Party.LEAVING, nil)
end

--[[ Back to a public lobby, every player here together. ]]
local function sendToLobby(): boolean
	local everyone = Players:GetPlayers()
	if #everyone == 0 then
		return true
	end
	--[[ No lobby is built here (`Main`): the travel screen covers the wait
	     from this moment (`Party.LEAVING`), and only a trip that fails
	     builds one to stand in. ]]
	Workspace:SetAttribute(Party.LEAVING, true)
	local ok, err = pcall(function()
		local dev = devRun()
		if dev and string.find(dev, ":stay$") then
			error("DevRunServer refuses the trip")
		end
		local options = Instance.new("TeleportOptions")
		-- the lobby parties here, to form again in the lobby (`Parties`)
		options:SetTeleportData({ arrowborne = true, groups = Parties.groups() })
		TeleportService:TeleportAsync(game.PlaceId, everyone, options)
	end)
	if not ok then
		log.warn("teleport to the lobby failed: %s", tostring(err))
		standInHere()
	else
		--[[ A trip that neither leaves nor says it failed must not keep
		     anyone behind the cover: whoever is still here by then gets the
		     lobby after all. ]]
		task.delay(LEAVE_LIMIT, function()
			if #Players:GetPlayers() > 0 and Workspace:GetAttribute(Party.LEAVING) == true then
				log.warn("still here %d s after the trip to the lobby began", LEAVE_LIMIT)
				standInHere()
			end
		end)
	end
	return false
end

--[[ A run server: wait for the party, check the level, play it. ]]
local function runServer()
	local started = false
	local expected: { number }? = nil
	local leaderData: { [string]: any }? = nil
	local deadline = os.clock() + Coop.arrivalWait

	local function joinData(player: Player): { [string]: any }?
		-- Studio's stand-in for the teleport that brings a party (`DEV_RUN`)
		local dev = devRun()
		if dev then
			local portal, level = string.match(dev, "^(%d+):(%d+)")
			return {
				arrowborne = true,
				portal = tonumber(portal) or 1,
				level = tonumber(level) or 1,
				leader = player.UserId,
				party = { player.UserId },
			}
		end
		local ok, data = pcall(function()
			return player:GetJoinData().TeleportData
		end)
		return if ok and type(data) == "table" then data :: any else nil
	end

	local function onAdded(player: Player)
		if started then
			-- no joining a run already under way
			log.info("%s arrived after the run started: to the lobby", player.Name)
			pcall(function()
				local options = Instance.new("TeleportOptions")
				options:SetTeleportData({ arrowborne = true })
				TeleportService:TeleportAsync(game.PlaceId, { player }, options)
			end)
			return
		end
		local data = joinData(player)
		if data and type(data.party) == "table" and not expected then
			expected = data.party
		end
		if data and data.leader == player.UserId then
			leaderData = data
		end
		--[[ The tutorial's meshes while its player is still on the title and
		     the story (`story` in the data): nothing else says what this
		     server is for until they end, and the first room would wait
		     for the fetch then. A level's is asked for as it starts
		     (`startHere`), behind the loading screen. ]]
		if data and data.tutorial == Balance.tutorialStage then
			task.spawn(function()
				pcall(function()
					StageAssets.ensure(Balance.tutorialStage)
				end)
			end)
		end
		--[[ A level's meshes as its leader arrives (2026-11-30): the run
		     cannot start until every save and avatar is here, about 6 s
		     after the join live, and the fetch (1.3 s for 1-2, more for a
		     later area) used to begin only then. The level is still the
		     client's word here, so this only fetches: which stage is played
		     is decided below, from the leader's save (`Lobby.levelOpen`). ]]
		if data and data.leader == player.UserId and data.tutorial == nil then
			local asked = if data.daily == true
				then DailyRun.stageToday()
				else Lobby.levelStage(data.portal, data.level)
			if asked then
				StageAssets.prefetch(asked)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
	Players.PlayerAdded:Connect(onAdded)

	local function allHere(): boolean
		local list = expected
		if not list then
			return false
		end
		for _, id in list do
			if not Players:GetPlayerByUserId(id) then
				return false
			end
		end
		return true
	end

	local function ready(): boolean
		for _, player in Players:GetPlayers() do
			local session = RunSession.get(player)
			if not session or not session.character or not PlayerData.get(player) then
				return false
			end
		end
		--[[ A player sent to the tutorial on join is still on the title or
		     the story here (`story` in the teleport data): the run starts
		     as they leave it, as it does in place. ]]
		return #Players:GetPlayers() > 0 and not RunSession.anyAtTitle()
	end

	--[[ Whether everyone here has their save: their pets are known then
	     (`Data/Hatchery`), seconds before their avatars stand. ]]
	local function saved(): boolean
		for _, player in Players:GetPlayers() do
			if not PlayerData.get(player) then
				return false
			end
		end
		return #Players:GetPlayers() > 0
	end
	local petsAsked = false

	task.spawn(function()
		while not started do
			task.wait(0.25)
			if not petsAsked and allHere() and saved() then
				petsAsked = true
				StageAssets.prefetchPets()
			end
			if not (allHere() or os.clock() >= deadline) or not ready() then
				continue
			end
			local data = leaderData
			if not data then
				-- the leader never came: whoever did goes back
				if os.clock() >= deadline + 5 then
					started = true
					sendToLobby()
				end
				continue
			end
			local leader = Players:GetPlayerByUserId(data.leader)
			local profile = leader and PlayerData.get(leader)
			local beaten = if profile then profile.levelsBeaten else nil
			local bosses = if profile then profile.bossesBeaten else nil
			--[[ Only ever the tutorial: the number came through the client.
			     Hard is asked of the leader's own save again, as the level is. ]]
			local hard = data.hard == true and data.tutorial == nil
			--[[ The Daily Run: today's, as this server reckons it, if the
			     leader's save may play it. ]]
			local daily = data.daily == true and data.tutorial == nil
			if daily then
				hard = false
			end
			local stage = if daily
				then (if leader and DailyRun.open(leader) then DailyRun.stageToday() else nil)
				elseif data.tutorial ~= nil then (if data.tutorial
						== Balance.tutorialStage
					then Balance.tutorialStage
					else nil)
				elseif hard then Lobby.hardOpen(
					data.portal,
					data.level,
					beaten,
					bosses,
					if profile then profile.hardBeaten else nil
				)
				else Lobby.levelOpen(data.portal, data.level, beaten, bosses)
			started = true
			if not stage then
				log.warn("the leader may not play that level: to the lobby")
				sendToLobby()
				return
			end
			log.info("run server: %d of the party here, stage %d", #Players:GetPlayers(), stage)
			if daily then
				Workspace:SetAttribute(Daily.dayAttribute, DailyRun.today())
			end
			startHere(stage, #Players:GetPlayers(), hard)
		end
	end)
end

function Party.init()
	Parties.init(Party.isRunServer())
	if Party.isRunServer() then
		RoomController.leaveServer = sendToLobby
		runServer()
	end
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
	--[[ A teleport can fail after `TeleportAsync` returned. A player sent on
	     join is still behind the loading screen: let them see the title and
	     the story here instead, whose end tries again. ]]
	TeleportService.TeleportInitFailed:Connect(function(player, result, message)
		busy[player] = nil
		Parties.stay({ player })
		if player:GetAttribute(Party.ROUTE) == "Tutorial" then
			log.warn(
				"tutorial teleport on join failed (%s), story here: %s",
				tostring(result),
				message
			)
			player:SetAttribute(Party.ROUTE, "Story")
		else
			--[[ A portal's start: say so, or PLAY's screen stayed on
			     STARTING... with its way back shut (found 2026-11-28, the
			     little-kid pass; `UI/PortalScreen` listens for this). ]]
			notice:FireClient(player, "COULD NOT START. TRY AGAIN")
		end
		-- a run server's trip back to the lobby: the lobby here stands in
		if Party.isRunServer() and Workspace:GetAttribute(Party.LEAVING) == true then
			standInHere()
		end
	end)
end

return Party
