--!strict
--[[
	The run loop, in either of Archero 2's two stage shapes.

	- **Rooms:** fight → clear → the door opens → walk onto it → the next room
	  is built. The Phase 2 loop, unchanged.
	- **Waves:** one arena for the whole stage. A wave clears, a beat passes,
	  the next arrives in place. Some waves are not fights: a Valkyrie offers
	  one of two skills, an Angel a stat or a heal, and a boss wave closes each
	  block of ten. See `Waves` for the schedule.
	- **Endless:** the Waves loop with no last wave (`docs/ENDLESS.md`). A
	  floor clears, a beat passes, the next arrives; every tenth floor the
	  rotation moves on and the arena is rebuilt for the new area; every
	  tenth floor is also a boss, and after it a checkpoint beat with no
	  fight in it. The schedule, the curve and the rotation are all
	  `Waves`'s pure functions over `Balance.Endless` — this module decides
	  nothing about a floor but when to play it.

	Which shape a run takes is the current stage's `mode` — data,
	because it depends on where in the game a stage sits, not on anything the
	code should decide.

	Die, and the run goes back to the start of the stage. Win, and the
	level is saved as beaten (`Wallet.beatLevel`, which opens the next one),
	and NEXT LEVEL starts the next level of its portal (Mossy Glade 1-3, then
	1-4), upgrades reset, or goes back to the lobby after the last; a stage
	behind no portal follows `Balance.campaign`. The server owns all
	of it: the client is told where it is and what state the run is in, and
	never reports either. Stage progress is what areas unlock on in Phase 5,
	so a client that could claim a wave could claim an area.

	**Endless Soulstones vest at each boss floor** and are written to the
	profile there, not at the end of the run (`vestFloor`): a death or a
	disconnect costs the run but never what is already banked. Banking at a
	checkpoint keeps the block just cleared as well. The one-time milestones
	go with the best floor instead, every floor — see `clearedFloor`. The
	floor is the
	server's throughout — the client is told which floor it is on and never
	reports one, because the floor is what the board and the milestones pay
	on, and a client that could claim a floor could claim a Mythic.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Analytics = require(script.Parent.Parent.Data.Analytics)
local AngelProp = require(script.Parent.AngelProp)
local AreaStrikes = require(script.Parent.Parent.Combat.AreaStrikes)
local Arena = require(script.Parent.Parent.Arena.Arena)
local AssassinUpgrades = require(script.Parent.Parent.Combat.AssassinUpgrades)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BossRetry = require(ReplicatedStorage.Shared.Util.BossRetry)
local Burning = require(script.Parent.Parent.Combat.Burning)
local ClassLevelRules = require(ReplicatedStorage.Shared.Util.ClassLevelRules)
local ClassLevels = require(ReplicatedStorage.Shared.Config.ClassLevels)
local ClassUpgrades = require(script.Parent.Parent.Combat.ClassUpgrades)
local Coop = require(ReplicatedStorage.Shared.Util.Coop)
local CurrentStage = require(ReplicatedStorage.Shared.Util.CurrentStage)
local Daily = require(ReplicatedStorage.Shared.Config.Daily)
local DailyRules = require(ReplicatedStorage.Shared.Util.DailyRules)
local DailyRun = require(script.Parent.DailyRun)
local DailyTwist = require(ReplicatedStorage.Shared.Util.DailyTwist)
local EndlessLeaderboard = require(script.Parent.EndlessLeaderboard)
local EndlessPrizes = require(script.Parent.Parent.Data.EndlessPrizes)
local EnemyManager = require(script.Parent.Parent.Enemies.EnemyManager)
local EnemyModel = require(script.Parent.Parent.Enemies.EnemyModel)
local FallRescue = require(script.Parent.FallRescue)
local FirstEgg = require(ReplicatedStorage.Shared.Util.FirstEgg)
local HardRules = require(ReplicatedStorage.Shared.Util.HardRules)
local Hatchery = require(script.Parent.Parent.Data.Hatchery)
local IcePatches = require(script.Parent.Parent.Arena.IcePatches)
local Icefall = require(script.Parent.Parent.Arena.Icefall)
local IdlePick = require(ReplicatedStorage.Shared.Util.IdlePick)
local LaunchLocks = require(ReplicatedStorage.Shared.Util.LaunchLocks)
local LevelUnlocks = require(ReplicatedStorage.Shared.Util.LevelUnlocks)
local Lobby = require(script.Parent.Lobby)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local MeleeSystem = require(script.Parent.Parent.Combat.MeleeSystem)
local MiniBossRules = require(ReplicatedStorage.Shared.Util.MiniBossRules)
local MiniBosses = require(ReplicatedStorage.Shared.Config.MiniBosses)
local Passes = require(script.Parent.Parent.Data.Passes)
local PetCombat = require(script.Parent.Parent.Combat.PetCombat)
local Pickups = require(script.Parent.Pickups)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local PrizeRules = require(ReplicatedStorage.Shared.Util.PrizeRules)
local ProjectileSystem = require(script.Parent.Parent.Combat.ProjectileSystem)
local Purchases = require(script.Parent.Parent.Data.Purchases)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Rewards = require(script.Parent.Parent.Data.Rewards)
local RobuxStore = require(ReplicatedStorage.Shared.Config.RobuxStore)
local RunBonus = require(ReplicatedStorage.Shared.Util.RunBonus)
local RunSession = require(script.Parent.RunSession)
local Sandbox = require(ReplicatedStorage.Shared.Config.Sandbox)
local SoulLink = require(script.Parent.Parent.Combat.SoulLink)
local SpecialRooms = require(script.Parent.SpecialRooms)
local StageAssets = require(script.Parent.StageAssets)
local StarRules = require(ReplicatedStorage.Shared.Util.StarRules)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)
local StoryBeatRules = require(ReplicatedStorage.Shared.Util.StoryBeatRules)
local StoryLeaderboard = require(script.Parent.StoryLeaderboard)
local StoryProgress = require(ReplicatedStorage.Shared.Util.StoryProgress)
local Thorns = require(script.Parent.Parent.Arena.Thorns)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local VictoryChests = require(script.Parent.VictoryChests)
local Wallet = require(script.Parent.Parent.Data.Wallet)
local Waves = require(script.Parent.Waves)
local WeeklyTournament = require(script.Parent.WeeklyTournament)
local WindGusts = require(script.Parent.Parent.Arena.WindGusts)

--[[ Seconds into a level before its coin bonuses are said (`Util/RunBonus`):
     past the loading screen. ]]
local BONUS_SAID_AFTER = 3

local log = Log.forTag("Run")

local RoomController = {}

--[[ Run, with the stage's index, before a level is started from a Victory
     (NEXT LEVEL): `Run/Party` sends its first room ahead and holds everyone
     on the loading screen until they have it. Yields. `holding` while it
     runs, when a second NEXT LEVEL is not taken. ]]
RoomController.beforeNext = nil :: ((number) -> ())?
local holding = false

--[[ Set on a party's run server (`Run/Party`): leaving the run leaves the
     server, back to a public lobby. ]]
RoomController.leaveServer = nil :: (() -> boolean)?

--[[ `Lobby`: before a run, everyone in the lobby (`Run/Lobby`), nothing
     fighting; a portal starts the next run (`beginStage`).
     `Checkpoint`: an Endless boss floor is cleared and the screen is up,
     waiting on every living player to pick (`docs/ENDLESS.md`). ]]
export type State =
	"Lobby"
	| "Fighting"
	| "Cleared"
	| "Choosing"
	| "Checkpoint"
	| "Dead"
	| "Complete"

local runStateChanged = Remotes.event(Remotes.RunStateChanged)
local runSummary = Remotes.event(Remotes.RunSummary)
local classLevelUp = Remotes.event(Remotes.ClassLevelUp)
local endlessCheckpoint = Remotes.event(Remotes.EndlessCheckpoint)
local idlePick = Remotes.event(Remotes.IdlePick)
local shotsParried = Remotes.event(Remotes.ShotsParried)

--[[ The stage being played, published for the clients and the enemies
     (`Util/CurrentStage`). ]]
local stageIndex = Balance.stage
--[[ Whether the stage is being played on hard (`Util/HardRules`), published
     as the Workspace's `Hard` (`CurrentStage.hard`) for the enemies, the
     coins and the clients. Set by `beginStage`, kept by TRY AGAIN and NEXT
     LEVEL, and dropped in the lobby. ]]
local hard = false

local function setHard(on: boolean)
	hard = on
	workspace:SetAttribute(HardRules.ATTRIBUTE, if on then true else nil)
end

--[[ A Daily Run's stage as its day plays it (`Util/DailyRules.config`: the
     day's rooms), nil on any other run. Set by `setDaily`. ]]
local daily: Balance.StageConfig? = nil

local function stage(): Balance.StageConfig
	return daily or Balance.Stages[stageIndex]
end

--[[ A Daily Run's day starts, or (nil) no daily run is played: the day's
     stage, and its day and twist published on Workspace for the enemies,
     the players' stats and the clients (`Util/DailyTwist`). Kept by TRY
     AGAIN, dropped in the lobby. ]]
local function setDaily(day: number?)
	local base = Balance.Stages[stageIndex]
	if day and base and base.daily then
		daily = DailyRules.config(day, stageIndex, Balance.Stages, Balance.Rooms)
		workspace:SetAttribute(Daily.dayAttribute, day)
		workspace:SetAttribute(Daily.twistAttribute, DailyRules.twistOf(day).key)
	else
		daily = nil
		workspace:SetAttribute(Daily.dayAttribute, nil)
		workspace:SetAttribute(Daily.twistAttribute, nil)
	end
end

--[[ How far through the stage the run is: a position in its room list, or a
     wave number. One counter for both, because the HUD, the summary and the
     death message all only ever want "how far, out of how many". ]]
local progress = 1
--[[ The Studio sandbox (`enterSandbox`): the run stands still around
     training dummies until it is left. ]]
local sandbox = false
--[[ The stage was started part-way through, in Studio (`Sandbox.startRoom`,
     `debugEnterRoom`): its clears are not a real run, so the leaderboard
     is not told of them. ]]
local jumped = false
local state: State = "Lobby"
--[[ `os.clock()` at which the pending transition fires, or nil when the run is
     waiting on the player rather than on a clock. ]]
local resumeAt: number? = nil
--[[ `os.clock()` at which the crystals on the floor are drawn in, set when a
     fight clears. ]]
local collectAt: number? = nil

--[[
	Endless (`docs/ENDLESS.md`). All of it is cleared by `startStage`, so a
	new run never inherits a lap, a debt or a banked total from the last.
]]
--[[ Which `Balance.Endless.areas` entry the arena standing was built for,
     so it is rebuilt when the rotation moves on and not every floor. 0
     before the first floor of a run. ]]
local endlessArea = 0
--[[ `os.clock()` until which TRY AGAIN waits on a revive's prompt
     (`RoomController.holdForRevive`), 0 for no wait. ]]
local reviveHeldUntil = 0
--[[ `os.clock()` of the death TRY AGAIN now waits behind: revive prompts
     may hold it only so long after that (`holdForRevive`). ]]
local diedAt = 0
--[[ Soulstones this run has paid each player, for the per-run cap. Per
     player rather than one number, because the cap is each player's
     (co-op-shaped from day one, non-negotiable 3). ]]
local endlessBanked: { [Player]: number } = {}
--[[ Each player's best floor as this Endless run began, so its DEFEAT can
     say whether the run beat it. ]]
local endlessBestBefore: { [Player]: number } = {}
--[[ The cleared floor owes a draft (every third floor). Kept apart from
     `checkpointOwed` because the two are orthogonal: floor 30 owes both,
     and the draft is never displaced by the checkpoint or deferred past
     it. ]]
local draftOwed = false
--[[ The cleared floor was a boss floor, so a checkpoint beat is owed. ]]
local checkpointOwed = false
--[[ The boss's free retries taken in this level (`Util/BossRetry`), and
     whether one is being set up now (it waits on bodies). ]]
local bossRetries = 0
local retrying = false
--[[ A checkpoint's EXTRA CARD, owed once its screen has closed. ]]
local extraDraftOwed = false
--[[ Which pick each player has made at the checkpoint now open; a living
     player missing from it is still being waited on. ]]
local picked: { [Player]: boolean } = {}
--[[ Co-op: `os.clock()` at which the open checkpoint is answered for
     whoever has not picked (`stepIdlePicks`), nil while none is timed. ]]
local checkpointBy: number? = nil
--[[ The place (`progress`) whose clear was last counted towards the class
     levels (`noteClear`), 0 at the start of a stage. ]]
local clearCounted = 0

local function total(): number
	local current = stage()
	if current.mode == "Endless" then
		--[[ The hard cap. Endless has no last floor the player is working
		     towards, but the counter and the summary still want a total, and
		     the cap is the honest one. ]]
		return Waves.floorsTotal()
	end
	if current.mode == "Waves" then
		return current.waves or 1
	end
	return #(current.rooms or {})
end

local function unit(): string
	local mode = stage().mode
	if mode == "Endless" then
		return "Floor"
	end
	return if mode == "Waves" then "Wave" else "Room"
end

--[[ What the HUD prints beside the counter: the room's name, or what kind
     of wave this is. ]]
local function label(): string
	local current = stage()
	if current.mode == "Endless" then
		--[[ The area on a fight floor (the rotation is the thing worth
		     knowing), the kind of fight otherwise. ]]
		local kind = Waves.floorKind(progress)
		if kind == "Boss" then
			return "Boss"
		elseif kind == "Elite" then
			return "Mini-Boss"
		end
		return Balance.Endless.areas[Waves.floorArea(progress)].name
	end
	if current.mode == "Waves" then
		local kind = Waves.kindIn(current, progress, total())
		return if kind == "Fight" then SpecialRooms.decorate(progress, current.name) else kind
	end
	local rooms = current.rooms or {}
	-- the level's mini boss (`Config/MiniBosses`)
	if MiniBossRules.at(current, progress, total()) then
		return MiniBosses.label
	end
	-- a special room's own name, or a cursed fight's (`Run/SpecialRooms`)
	return SpecialRooms.decorate(progress, Balance.Rooms[rooms[progress]].name)
end

local function broadcast()
	--[[ For the client's camera, music and HUD (`Camera/TopDownCamera`). ]]
	workspace:SetAttribute("InLobby", state == "Lobby")
	if state == "Lobby" then
		runStateChanged:FireAllClients(0, 0, "Lobby", "Lobby", "Lobby")
		return
	end
	runStateChanged:FireAllClients(progress, total(), state, label(), unit())
end

--[[ Lights or puts out the exit gate, and tells every client whether it is
     open: while it is, players walk at `Balance.Player.exitRush` times
     their speed, so the walk to the gate after a clear is quick. ]]
--[[ How far through the story everyone in the run now is, for the
     FARTHEST ADVENTURER board (`Run/StoryLeaderboard`): the campaign's
     earlier stages and this one's rooms up to the one just cleared. A stage
     outside the campaign, the sandbox and a Studio jump record nothing. ]]
local function recordStory()
	if sandbox or jumped then
		return
	end
	local score = StoryProgress.score(Balance.campaign, Balance.Stages, stageIndex, progress)
	if not score then
		return
	end
	--[[ A later area's portal can be walked into straight from the lobby:
	     its rooms count only for a player who has already come that far,
	     so nobody is credited with areas they skipped. ]]
	local start = StoryProgress.score(Balance.campaign, Balance.Stages, stageIndex, 0) or 0
	for _, session in RunSession.all() do
		StoryLeaderboard.record(session.player, score, start)
	end
end

--[[ A Daily Run: each player's rooms cleared so far and the time, for the
     day's board (`Run/DailyRun`). A death still counts the rooms reached. ]]
local function recordDaily()
	local day = if daily then DailyTwist.day() else nil
	if not day or sandbox or jumped or progress < 1 then
		return
	end
	for _, session in RunSession.all() do
		DailyRun.record(session.player, day, progress, os.clock() - session.stageStartedAt)
	end
end

local function setDoorOpen(open: boolean)
	Arena.setDoorOpen(open)
	workspace:SetAttribute("ExitOpen", open)
end

--[[
	Tears the arena down and builds `layout` in its place.

	Rebuilt rather than edited, so a room can never inherit a pillar from the
	last one, and the raycast filters are refreshed because both of them point
	at folders that no longer exist after this. Nothing in flight survives:
	an arrow fired at the last enemy of the old room would otherwise arrive in
	the new one.
]]
local function clearFight()
	--[[ A new room's gate is shut, and so is the last one's when leaving. ]]
	workspace:SetAttribute("ExitOpen", false)
	EnemyManager.init(workspace)

	ProjectileSystem.clear()
	MeleeSystem.clear()
	Burning.clear()
	SoulLink.clear()
	AreaStrikes.clear()
	ClassUpgrades.clear()
	AssassinUpgrades.clear()
	Pickups.clear()
	WindGusts.stop()
	IcePatches.stop()
	Icefall.stop()
	Thorns.stop()
	collectAt = nil
end

local function buildArena(layout: Balance.RoomConfig)
	Arena.build(workspace, layout.obstacles, layout.arena, layout.ice)
	clearFight()
	-- its ice floor, if it is a Frostpeak room (`RoomConfig.ice`)
	IcePatches.start(layout.ice)
	ProjectileSystem.refreshFilters()

	--[[ Players are put back at the start. Without this they would begin the
	     next fight standing on what used to be the door, the far end of the
	     room from where its enemies spawn. ]]
	for _, session in RunSession.all() do
		local root = session.root
		if root then
			root.CFrame = CFrame.new(Balance.Arena.spawnPosition)
		end
	end
end

--[[ The kinds of enemy a room brings, by `EnemyConfig.displayName`: its
     roster and what they split into or summon. ]]
local function rosterNames(room: Balance.RoomConfig): { string }
	local names: { string } = {}
	local seen: { [string]: boolean } = {}
	local function add(config: Balance.EnemyConfig?)
		if not config or seen[config.displayName] then
			return
		end
		seen[config.displayName] = true
		table.insert(names, config.displayName)
		add(config.split and config.split.into)
		local boss = config.boss
		add(boss and boss.summon and boss.summon.into)
	end
	for _, config in room.roster do
		add(config)
	end
	return names
end

--[[ Bumped on every room entered, so a preparation scheduled for a room
     left early (a death, a debug jump) never runs. ]]
local entered = 0

--[[ Builds the next room in the background while this one is played
     (`Arena.prepare`), after `Balance.Run.prepareDelay`, so the work and its
     replication land mid-fight rather than on the room's first frames or on
     the door. ]]
local function prepareNext(position: number)
	entered += 1
	local ticket = entered
	local rooms = stage().rooms or {}
	local nextRoom = Balance.Rooms[rooms[position + 1]]
	if not nextRoom then
		return
	end
	task.delay(Balance.Run.prepareDelay, function()
		if ticket ~= entered or progress ~= position then
			return
		end
		local began = os.clock()
		local names = rosterNames(nextRoom)
		Arena.prepare(
			nextRoom.obstacles,
			nextRoom.arena,
			names,
			nil,
			EnemyModel.meshesFor(names),
			nextRoom.ice
		)
		log.info(
			"prepared room %d (%s) in %.1f ms",
			position + 1,
			nextRoom.name,
			(os.clock() - began) * 1000
		)
	end)
end

--[[ Publish the combat ordinal before spawning, so rewards do not raise HP
     and direct Studio jumps receive the same scaling as normal progression.

     An encounter is not a fight and does not count: a Waves stage's
     Valkyries and Angels are skipped, and so are a Rooms stage's Angel
     rooms (`RoomConfig.encounter`), or the room after one would be scaled
     as though a fight had happened in it. ]]
local function setCombatEncounter(position: number)
	local ordinal = 0
	if stage().mode == "Waves" then
		for wave = 1, position do
			local kind = Waves.kindIn(stage(), wave, total())
			if kind ~= "Angel" and kind ~= "Valkyrie" then
				ordinal += 1
			end
		end
	else
		local rooms: { number } = stage().rooms or {}
		for index = 1, position do
			local room = Balance.Rooms[rooms[index]]
			if room and room.encounter == nil then
				ordinal += 1
			end
		end
	end
	workspace:SetAttribute("CombatEncounter", ordinal)
end

--[[ Where the run has got, for a death's or a quit's event (`Data/Analytics`). ]]
local function noteReach()
	local place = `{unit()} {progress}`
	for _, session in RunSession.all() do
		Analytics.reach(session.player, progress, place)
	end
end

local function enterRoom(position: number)
	-- co-op: whoever is down or out comes back into the next fight
	RunSession.returnTheDowned()
	progress = position
	noteReach()
	state = "Fighting"
	resumeAt = nil

	local rooms = stage().rooms or {}
	local room = Balance.Rooms[rooms[position]]

	local began = os.clock()
	SpecialRooms.leave()
	buildArena(room)
	WindGusts.start(room.gust == true, began)
	Icefall.start(room.icefall == true, began)
	-- Thornwood's brambles prick (`Arena/Thorns`)
	Thorns.start(room.arena)
	RunSession.setRoom(position)
	Arena.setDoorLabel(if position < total() then tostring(position + 1) else "")
	setCombatEncounter(position)

	--[[ An Angel room: nothing spawns, and the offer opens to everyone the
	     way a Waves stage's Angel wave does (`startWave`). The world is
	     frozen while anyone is choosing, and the update loop's "Choosing"
	     branch clears the room once nobody is, so the door opens from there
	     rather than from a kill count. ]]
	local special = SpecialRooms.kindAt(position)
	local encounter = room.encounter
	if special == "Wheel" or special == "Altar" then
		--[[ A fortune wheel or a cursed altar in place of this fight
		     (`Run/SpecialRooms`): nothing spawns, and the room counts as
		     cleared at once (the update loop's "Choosing" branch), so the
		     exit opens and it can be walked past. ]]
		state = "Choosing"
		SpecialRooms.enter(special, room.obstacles, false, began)
	elseif encounter then
		state = "Choosing"
		--[[ The Angel itself, beside the line from the spawn to the door
		     (she stood on it, and the way out ran through her) and facing
		     whoever walked in: on the side with no cover near her spot, or
		     in the middle if both have. Into the arena folder, so the next
		     room tears it down with everything else. ]]
		local arena = workspace:FindFirstChild("Arena")
		if arena and encounter == "Angel" then
			local aside = Balance.encounterLane + 3
			local at = Vector3.new(0, 0, 0)
			for _, x in { aside, -aside } do
				local free = true
				for _, obstacle in room.obstacles do
					if
						math.abs(obstacle.offset.X - x) < obstacle.size.X / 2 + 3
						and math.abs(obstacle.offset.Y) < obstacle.size.Z / 2 + 3
					then
						free = false
					end
				end
				if free then
					at = Vector3.new(x, 0, 0)
					break
				end
			end
			AngelProp.build(arena, at, Balance.Arena.spawnPosition - at)
		end
		for _, session in RunSession.all() do
			RunSession.offerEncounter(session, encounter :: any)
		end
	else
		-- the Treasure Vault: its chest, and its guard alone (`Run/SpecialRooms`)
		if special == "Vault" then
			SpecialRooms.enter(special, room.obstacles, false, began)
		end
		local roster, count, elite = SpecialRooms.fight(position, room.enemyCount, room.roster)
		SpecialRooms.fightStarting(roster)
		--[[ The middle level's last room is led by the area's mini boss
		     (`Config/MiniBosses`); a special room never takes that place. ]]
		local mini = if special == nil then MiniBossRules.at(stage(), position, total()) else nil
		EnemyManager.spawnWave(count, roster, elite, mini)
		--[[ An area's own elite is met here for the first time, and its NEW
		     ENEMY! card is its announcement: the toast would lie over it. ]]
		if mini and not mini.own and MiniBossRules.slot(roster, count, mini.kind) then
			for _, session in RunSession.all() do
				Rewards.say(session.player, MiniBosses.line)
			end
		end
		-- the Mossback Snail's shell is up once a room
		PetCombat.newRoom()
	end

	log.info(
		"entered room %d/%d — %s%s (%.1f ms)",
		position,
		total(),
		room.name,
		if special then ` ({special})` elseif encounter then ` ({encounter})` else "",
		(os.clock() - began) * 1000
	)
	broadcast()
	prepareNext(position)
end

--[[
	Starts wave `wave` in the arena already standing. A fight spawns its
	roster behind the usual markers; a Valkyrie or an Angel opens its offer to
	every player and the run waits on their choice, paused like a level-up.
]]
local function startWave(wave: number)
	-- co-op: whoever is down or out comes back into the next fight
	RunSession.returnTheDowned()
	RunSession.freshCards()
	progress = wave
	noteReach()
	resumeAt = nil

	SpecialRooms.leave()
	local description = Waves.describe(wave, total(), stage())
	local special = if description.kind == "Fight" then SpecialRooms.kindAt(wave) else nil
	local obstacles = Balance.Rooms[stage().arena or 1].obstacles

	if special == "Wheel" or special == "Altar" then
		--[[ As in a Rooms level, cleared at once; the next wave waits on its
		     players a while (`SpecialRooms.holding`). Counted as the fight
		     it replaces, so the waves after it are as hard as ever. ]]
		state = "Choosing"
		setCombatEncounter(wave)
		SpecialRooms.enter(special, obstacles, true, os.clock())
	elseif description.kind == "Valkyrie" or description.kind == "Angel" then
		state = "Choosing"
		for _, session in RunSession.all() do
			RunSession.offerEncounter(session, description.kind)
		end

		--[[ A Valkyrie leaves hearts behind, in the middle of the arena where
		     whoever wants one has to go and get it. ]]
		if description.kind == "Valkyrie" then
			for index = 1, Balance.Waves.valkyrieHearts do
				local offset = Vector3.new((index - 1) * 3, 0, 0)
				Pickups.dropHeart(Arena.resolve(offset, 1))
			end
		end
	else
		state = "Fighting"
		setCombatEncounter(wave)
		if special == "Vault" then
			SpecialRooms.enter(special, obstacles, true, os.clock())
		end
		local roster, count, elite = SpecialRooms.fight(wave, description.count, description.roster)
		SpecialRooms.fightStarting(roster)
		EnemyManager.spawnWave(count, roster, elite)
		PetCombat.newRoom()
	end

	log.info("wave %d/%d — %s", wave, total(), description.kind)
	broadcast()
end

--[[
	Starts floor `floor` of an Endless run.

	The arena is rebuilt only when the rotation moves on to another area —
	through `Arena.build` (inside `buildArena`), which is the one path that
	tears a room down and bumps `layoutVersion` so the pathing grids
	rebuild. There is deliberately no second way to change the arena.

	The floor is published before anything spawns, because the enemies read
	the floor's curve as they are built (`EnemyManager`'s `difficulty`).
]]
local function startFloor(floor: number)
	-- co-op: whoever is down or out comes back into the next fight
	RunSession.returnTheDowned()
	RunSession.freshCards()
	progress = floor
	noteReach()
	resumeAt = nil
	state = "Fighting"
	workspace:SetAttribute(CurrentStage.FLOOR_ATTRIBUTE, floor)

	local index = Waves.floorArea(floor)
	if index ~= endlessArea then
		endlessArea = index
		local area = Balance.Endless.areas[index]
		buildArena(Balance.Rooms[area.arena])
		--[[ Endless has no door to walk through, so its gate stays shut and
		     unnumbered for the whole run. ]]
		Arena.setDoorLabel("")
	end

	local description = Waves.describeFloor(floor)
	EnemyManager.spawnWave(description.count, description.roster)
	-- the Mossback Snail's shell is up once a floor
	PetCombat.newRoom()

	log.info(
		"floor %d — %s in %s, lap %d (%d enemies)",
		floor,
		description.kind,
		Balance.Endless.areas[index].name,
		Waves.floorLap(floor),
		description.count
	)
	broadcast()
end

local function startStage()
	local current = stage()
	clearCounted = 0
	bossRetries = 0
	workspace:SetAttribute("CombatEncounter", 0)
	RunSession.holdOffers(false)
	-- no Victory is up any more, so nothing is owed on one
	Purchases.forgetStarter()

	for _, session in RunSession.all() do
		RunSession.newStage(session)
	end
	--[[ A campaign level: each player's win streak goes on the line, out
	     of the save and into the run, which pays more coins for it and
	     writes it back one longer only on the win (`Util/RunBonus`). ]]
	local counts = current.level ~= nil and not current.tutorial
	for _, session in RunSession.all() do
		session.streak = if counts then Wallet.riskStreak(session.player) else 0
		local lines = RunBonus.lines(session.streak, Coop.partySize(), hard)
		-- said once the room is up, not under the loading screen
		task.delay(BONUS_SAID_AFTER, function()
			for _, line in lines do
				Rewards.say(session.player, line)
			end
		end)
	end
	-- the tutorial's fixed hands, class and pool (`Config/Tutorial`)
	RunSession.setTutorial(current.tutorial == true)

	--[[ This run's special room, if its level has one (`Run/SpecialRooms`):
	     in place of a plain fight, never an encounter or a boss's. ]]
	SpecialRooms.plan(current, total(), function(at: number): boolean
		if current.mode == "Waves" then
			return Waves.kindIn(current, at, total()) == "Fight"
		elseif current.mode == "Endless" then
			return false
		end
		local room = Balance.Rooms[(current.rooms or {})[at]]
		if not room or room.encounter ~= nil then
			return false
		end
		for _, config in room.roster do
			if config.boss ~= nil then
				return false
			end
		end
		return true
	end)
	--[[ A Daily Run: the day's card draws and the twist's own start on
	     every player (`RunSession.dailyStart`); any other run gives back a
	     weapon a daily one lent. ]]
	local dailyDay = if daily then DailyTwist.day() else nil
	for _, session in RunSession.all() do
		RunSession.dailyStart(session, dailyDay)
	end
	if dailyDay then
		-- the day's twist, said once the room is up
		local twist = DailyRules.twistOf(dailyDay)
		task.delay(BONUS_SAID_AFTER, function()
			for _, session in RunSession.all() do
				Rewards.say(session.player, `DAILY RUN: {twist.name}! {twist.line}`)
			end
		end)
	end
	for _, session in RunSession.all() do
		Analytics.runStarted(session.player, stageIndex, session.loadout.class)
		Analytics.step(session.player, if current.tutorial then "Tutorial" else "FirstRun")
	end

	if current.mode == "Endless" then
		jumped = false
		endlessArea = 0
		table.clear(endlessBanked)
		table.clear(endlessBestBefore)
		for _, session in RunSession.all() do
			local profile = PlayerData.get(session.player)
			endlessBestBefore[session.player] = if profile then profile.endlessBest else 0
		end
		table.clear(picked)
		draftOwed = false
		checkpointOwed = false
		extraDraftOwed = false
		startFloor(1)
	elseif current.mode == "Waves" then
		jumped = false
		buildArena(Balance.Rooms[current.arena or 1])
		startWave(1)
	else
		--[[ In Studio, the room `Sandbox.startRoom` names, to test a late
		     room straight from Play. ]]
		local first = if RunService:IsStudio() and Sandbox.startRoom
			then math.clamp(Sandbox.startRoom, 1, total())
			else 1
		jumped = first > 1
		enterRoom(first)
	end
end

--[[ At boot: the lobby, until a portal starts a run. ]]
function RoomController.start()
	workspace:SetAttribute("CombatEncounter", 0)
	workspace:SetAttribute(CurrentStage.ATTRIBUTE, stageIndex)
	state = "Lobby"
	broadcast()
end

--[[ A portal: run stage `index` (a `Balance.Stages` entry), published as
     the Workspace's `Stage` so both sides read it (`Util/CurrentStage`),
     on hard with `onHard` (already checked by `Run/Lobby.hardOpen`). From
     there NEXT LEVEL follows `Balance.campaign` as before. ]]
function RoomController.beginStage(index: number, onHard: boolean?)
	if state ~= "Lobby" or not Balance.Stages[index] then
		return
	end
	stageIndex = index
	setHard(onHard == true and Balance.Stages[index].level ~= nil)
	--[[ A Daily Run: the day `Run/Party` published as it started it, or
	     today's. ]]
	setDaily(if Balance.Stages[index].daily then DailyTwist.day() or DailyRun.today() else nil)
	workspace:SetAttribute(CurrentStage.ATTRIBUTE, stageIndex)
	for _, session in RunSession.all() do
		RunSession.resetRun(session)
	end
	startStage()
end

--[[ Builds stage `index`'s first room ahead and parks it where clients fetch it
     (`Fx/RoomPreload`), from the lobby or from a run that is over (NEXT
     LEVEL), with every enemy that room can bring (`StageAssets.firstRoom`).
     False for a stage with no first room to send ahead.

     Before 2026-12-05 a waves stage sent its arena's own roster, which is
     not what its waves bring, and Endless sent nothing. ]]
function RoomController.prepareFirstRoom(index: number): boolean
	-- a daily stage's own first room, not its stand-in's
	local target = DailyTwist.stage(index)
	if not target or (state ~= "Lobby" and not RoomController.isOver()) then
		return false
	end
	local room, names = StageAssets.firstRoom(target)
	if not room then
		return false
	end
	Arena.prepare(room.obstacles, room.arena, names, nil, EnemyModel.meshesFor(names), room.ice)
	return true
end

--[[ Everyone in the lobby, before a run. ]]
function RoomController.inLobby(): boolean
	return state == "Lobby"
end

--[[ For `Run/Secrets`, read each step: the run's state ("Fighting",
     "Cleared", ...), the fight it is on, and whether it is a real run's
     (the sandbox's is not). ]]
function RoomController.phase(): (string, number, boolean)
	return state, progress, not sandbox
end

--[[ Testing only, from `Remotes.DebugRoom` in Studio: straight into room
     `position` of a Rooms stage, so a late room (the boss) can be tested
     without fighting through the rest. ]]
function RoomController.debugEnterRoom(position: number)
	if state == "Lobby" or state == "Dead" or state == "Complete" then
		return
	end
	if position ~= math.floor(position) or position < 1 or position > total() then
		return
	end
	RunSession.holdOffers(false)
	jumped = true
	if stage().mode == "Endless" then
		--[[ Straight to a floor, so a lap's modifiers and a deep curve can
		     be tested without playing twenty minutes up to them. Its clears
		     record nothing (`jumped`). ]]
		endlessArea = 0
		draftOwed = false
		checkpointOwed = false
		extraDraftOwed = false
		startFloor(position)
		return
	end
	if stage().mode == "Waves" then
		-- the arena built afresh (whatever is fighting goes), then that wave
		buildArena(Balance.Rooms[stage().arena or 1])
		startWave(position)
		return
	end
	enterRoom(position)
end

--[[
	Tells each player how the stage went, for the end screen: won or lost,
	which stage, this stage's kills and time, health left, and how far
	through it they got. Sent at the moment the run ends, so the time and
	health are the ones the player finished with.
]]
--[[ The area key of the story beat a win owes this player, if any. ]]
local function storyOwed(player: Player, beatBoss: boolean): string?
	local profile = PlayerData.get(player)
	local area = CurrentStage.config().area
	if
		beatBoss
		and profile
		and StoryBeatRules.due(area, profile.bossesBeaten, profile.storySeen)
	then
		return area
	end
	return nil
end

--[[ The area whose cutscene a win over this stage's boss owes this player:
     the next area's, to get them ready for its boss (`CutsceneRules.after`). ]]
local function cutsceneOwed(player: Player, beatBoss: boolean): string?
	return if beatBoss then Wallet.cutsceneAfter(player, CurrentStage.config().area) else nil
end

--[[ A fight or an encounter is cleared: one more room, wave or floor each
     player's class is owed XP for (`Config/ClassLevels`). Not the
     tutorial's, whose class is the tutorial's own pick. Each place counts
     once: a room whose arena was still loading when the run looked (a
     Studio jump to an unprepared room) reads as cleared, then is entered
     and cleared again (`clearCounted`). ]]
local function noteClear()
	if stage().tutorial or progress == clearCounted then
		return
	end
	clearCounted = progress
	-- a campaign room's season XP; an Endless floor's is `clearedFloor`'s
	local room = stage().mode ~= "Endless" and not sandbox
	for _, session in RunSession.all() do
		session.classClears += 1
		if room then
			Rewards.note(session.player, "rooms", 1)
		end
	end
end

--[[ The run has ended for `session`: its class is paid for what it cleared
     since it was last paid, and for the win (`ClassLevelRules.runXp`).
     Decided here from the server's own count, never asked for. A revive
     and a second death pays only the rooms cleared in between. ]]
--[[ Opens the free eggs and weapon crates a class's new levels gave
     (`Config/ClassLevels.gifts`): the best egg open to the player and the
     best crate with a weapon for the class that levelled, as an Endless
     milestone's are (`Util/PrizeRules`). Granted here; what came out is
     returned for the end screen to reveal. What cannot be given is paid in
     gems. ]]
local function openClassGifts(session: RunSession.Session, eggs: number, crates: number): { any }
	local player = session.player
	local prizes: { any } = {}
	local missed = 0
	if eggs > 0 then
		local profile = PlayerData.get(player)
		local key = if profile then PrizeRules.eggKey(profile.bossesBeaten) else nil
		local pets = if key then Hatchery.grantMany(player, key, eggs) else {}
		if key and #pets > 0 then
			table.insert(prizes, { kind = "Egg", key = key, results = pets })
		else
			missed += eggs
		end
	end
	if crates > 0 then
		local index = EndlessPrizes.bestCrate(player)
		local weapons = if index then EndlessPrizes.crates(player, index, crates) else {}
		if index and #weapons > 0 then
			table.insert(prizes, { kind = "Crate", key = index, results = weapons })
		else
			missed += crates
		end
	end
	if missed > 0 then
		Wallet.addGems(player, missed * ClassLevels.insteadGems, "Swap", "ClassLevel")
	end
	return prizes
end

local function payClassXp(session: RunSession.Session, won: boolean): ClassLevelRules.Gain?
	local cleared = session.classClears
	session.classClears = 0
	if stage().tutorial then
		return nil
	end
	local xp = ClassLevelRules.runXp(cleared, won)
	if xp <= 0 then
		return nil
	end
	local gain = Wallet.addClassXp(session.player, session.loadout.class, xp)
	if gain and gain.eggs + gain.crates > 0 then
		gain.prizes = openClassGifts(session, gain.eggs, gain.crates)
	end
	--[[ A golden weapon that went on by itself (`Wallet.settleClassWeapons`)
	     is in hand from the next run or the lobby: `RunSession.resetRun`
	     carries the session's weapon over and applies it. ]]
	local profile = if gain and gain.weapon then PlayerData.get(session.player) else nil
	if gain and profile and profile.equipped == gain.weapon then
		session.loadout.weapon = gain.weapon
	end
	return gain
end

--[[ Whether the room, or wave, the run is in holds a boss. Never the
     tutorial's or an Endless floor's (its boss floors have their own beat). ]]
local function inBossRoom(): boolean
	local current = stage()
	if current.tutorial or current.mode == "Endless" then
		return false
	end
	local roster: { Balance.EnemyConfig }
	if current.mode == "Waves" then
		roster = Waves.describe(progress, total(), current).roster
	else
		local room = Balance.Rooms[(current.rooms or {})[progress]]
		roster = if room then room.roster else {}
	end
	for _, config in roster do
		if config.boss then
			return true
		end
	end
	return false
end

--[[ Whether TRY AGAIN now goes back to the boss (`Util/BossRetry`). ]]
local function bossRetryOwed(): boolean
	return BossRetry.owed({
		dead = state == "Dead",
		bossRoom = not sandbox and inBossRoom(),
		used = bossRetries,
	})
end

--[[ What an Endless run's end screen says: the floor it died on, the best
     floor before this run and whether the floors it cleared beat it, and
     the Soulstones it banked. Nil in any other mode. ]]
local function endlessSummary(player: Player): any?
	if stage().mode ~= "Endless" then
		return nil
	end
	local profile = PlayerData.get(player)
	local before = endlessBestBefore[player] or (if profile then profile.endlessBest else 0)
	local cleared = math.max(progress - 1, 0)
	return {
		floor = progress,
		best = math.max(before, cleared),
		newBest = cleared > before,
		soulstones = endlessBanked[player] or 0,
	}
end

--[[ Whether every pet slot the player has open holds a pet, so DEFEAT does
     not tell them to hatch one more. ]]
local function petsFull(player: Player): boolean
	local profile = PlayerData.get(player)
	if not profile then
		return false
	end
	for slot = 1, StoreRules.petSlots(Passes.owned(player)) do
		local pet = profile.equippedPets[slot]
		if pet == nil or pet == "" then
			return false
		end
	end
	return true
end

local function sendSummary(
	won: boolean,
	eggs: { [Player]: any }?,
	starters: { [Player]: boolean }?,
	streaks: { [Player]: number }?,
	stars: { [Player]: any }?
)
	local finished = if won then progress else progress - 1
	local bossRetry = not won and bossRetryOwed()
	local progressPercent =
		math.clamp(math.floor(finished / math.max(total(), 1) * 100 + 0.5), 0, 100)

	for _, session in RunSession.all() do
		local healthPercent = if session.maxHealth > 0
			then math.clamp(math.floor(session.health / session.maxHealth * 100 + 0.5), 0, 100)
			else 0
		-- alive with a sliver (the tutorial's floor of 1) is 1%, never 0%
		if session.alive and session.health > 0 then
			healthPercent = math.max(healthPercent, 1)
		end

		runSummary:FireClient(session.player, {
			--[[ The class's own level (`Config/ClassLevels`): the XP this
			     run paid, the standing before and after, the levels reached
			     with their gifts, and the golden weapon if it was given. ]]
			classXp = payClassXp(session, won),
			won = won,
			stage = stageIndex,
			--[[ Played on hard (`Util/HardRules`): the tab says HARD, and an
			     area's last level is won into the lobby. ]]
			hard = if hard then true else nil,
			kills = session.stageKills,
			seconds = math.floor(os.clock() - session.stageStartedAt),
			healthPercent = healthPercent,
			progressPercent = progressPercent,
			coins = session.stageCoins,
			gems = session.stageGems,
			--[[ Victory's chest slot: the first clear's free egg (its key,
			     pet and whether new, for the reveal), and the boss item. ]]
			egg = eggs and eggs[session.player],
			item = if won then session.stageItem else nil,
			--[[ The area whose story beat this win owes (`Config/StoryBeats`):
			     its boss fell in this run and the beat has not been watched.
			     The client plays it as the player leaves Victory. ]]
			story = storyOwed(session.player, won and session.stageItem ~= nil),
			--[[ The next area's cutscene, owed by this win over the boss
			     before it (`Config/AreaCutscenes`): it plays after the beat,
			     as the player leaves Victory. ]]
			cutscene = cutsceneOwed(session.player, won and session.stageItem ~= nil),
			--[[ The end screen's nudge: Victory says so when the coins buy
			     an egg. ]]
			canHatch = Hatchery.canHatch(session.player),
			--[[ DEFEAT's line: with every pet slot full it says to merge,
			     not to hatch. ]]
			petsFull = if won then nil else petsFull(session.player),
			--[[ An Endless run: its floor, best and Soulstones, in place
			     of the campaign's level and progress. ]]
			endless = endlessSummary(session.player),
			--[[ DEFEAT's revive (`Config/RobuxStore`): "buy" for 15 Robux,
			     "use" for one already held, nil for none. ]]
			revive = if won or bossRetry then nil else Purchases.reviveOffer(session.player),
			--[[ DEFEAT in a boss's room with the level's free retry
			     unspent (`Util/BossRetry`): the button goes back to the
			     boss with the build kept, so no revive is sold over it. ]]
			bossRetry = if bossRetry then true else nil,
			--[[ The starter pack's one offer is owed (`Purchases.offerStarter`):
			     the client shows it if the player leaves Victory for the
			     lobby. ]]
			starter = if starters and starters[session.player] then true else nil,
			--[[ A campaign level won: three chests wait for a pick
			     (`Run/VictoryChests`; nothing of what is in them is sent),
			     and the win streak as it now stands (`Util/RunBonus`). ]]
			streak = streaks and streaks[session.player],
			--[[ The level's stars (`Util/StarRules`): what it held before
			     this win and holds now, one bit a star, and its time. ]]
			stars = stars and stars[session.player],
		})
	end
end

--[[ Called when a player dies. The run ends; it does not continue without
     them, because a run that carries on after death has no stakes. ]]
function RoomController.onPlayerDied()
	if state == "Dead" then
		return
	end

	state = "Dead"
	diedAt = os.clock()
	resumeAt = os.clock() + Balance.Run.deathPause
	setDoorOpen(false)
	for _, session in RunSession.all() do
		Analytics.runEnded(session.player, "Died")
	end

	log.info("run ended at %s %d/%d", unit():lower(), progress, total())
	broadcast()
	sendSummary(false)
end

--[[ Seconds a clear is held before the run moves on, so a clear reads as
     its own moment: the stage's own beat, and a longer one after an Endless
     boss floor, whose checkpoint should not arrive on top of the boss
     falling. ]]
local function clearPause(): number
	local mode = stage().mode
	if mode == "Endless" then
		return if checkpointOwed then Balance.Endless.checkpoint.pause else Balance.Endless.pause
	end
	return if mode == "Waves" then Balance.Waves.pause else Balance.Run.clearPause
end

local function anyPlayerAtDoor(): boolean
	for _, session in RunSession.all() do
		local root = session.root
		if root and session.alive and Arena.isAtDoor(root.Position) then
			return true
		end
	end

	return false
end

--[[ Whether the stage's last fight has a boss in it: its last room, or a
     Waves stage's last wave. The tutorial pays no boss. ]]
local function endsInBoss(): boolean
	local current = stage()
	if current.tutorial then
		return false
	end
	--[[ Nor a Daily Run: its boss is any area's, met before the story gets
	     there, and `Wallet.beatBoss` would mark it beaten in the save, which
	     opens the next area, hard mode and crates. Its prize is its own
	     (`Run/DailyRun.clear`). ]]
	if current.daily then
		return false
	end
	--[[ Endless never pays a boss this way: it has no `area`, so there is
	     no boss item or gems to pay, and its depth pays Soulstones at every
	     boss floor instead (`vestFloor`). ]]
	if current.mode == "Endless" then
		return false
	end
	local roster: { Balance.EnemyConfig }
	if current.mode == "Waves" then
		roster = Waves.describe(total(), total(), current).roster
	else
		local rooms = current.rooms or {}
		local last = Balance.Rooms[rooms[#rooms]]
		roster = if last then last.roster else {}
	end
	for _, config in roster do
		if config.boss then
			return true
		end
	end
	return false
end

local function complete(now: number)
	state = "Complete"
	local level = stage().level
	local eggKey = RunSession.areaPay().firstClearEgg
	local eggs: { [Player]: any } = {}
	local starters: { [Player]: boolean } = {}
	local streaks: { [Player]: number } = {}
	local stars: { [Player]: any } = {}
	-- the area's clear bonus, before the summary that shows it
	for _, session in RunSession.all() do
		RunSession.payEarned(session, RunSession.areaPay().clearCoins)
		--[[ The tutorial's first win pays for the first egg
		     (`Util/FirstEgg`): what the player is still short of it, so the
		     lobby opens on a hatch. Once only (`tutorialDone`): the tutorial
		     is owed until 1-1 is won, and replaying it must farm nothing. ]]
		local profile = if stage().tutorial then PlayerData.get(session.player) else nil
		if profile and not profile.tutorialDone then
			RunSession.payCoins(session, FirstEgg.topUp(profile.coins))
		end
		if stage().tutorial then
			-- won once: later joins may skip it (SKIP TUTORIAL)
			Wallet.finishTutorial(session.player)
		end
		--[[ The level is won, for everyone in the run: saved, and the next
		     one opens. Decided here, never asked for. A Studio jump
		     (`debugEnterRoom`) counts, so unlocking can be tested there.
		     The first time, the area's egg is given free (review item 5),
		     rolled here and revealed on Victory. ]]
		if level then
			-- every win counts for the daily quests, not only the first
			Rewards.note(session.player, "levels", 1)
			-- and for the class's own goal (`Config/Goals`)
			Rewards.note(session.player, "levels" .. session.loadout.class, 1)
		end
		if level and not stage().tutorial then
			--[[ The level's stars (`Util/StarRules`): from the health this
			     server holds and the time it measured, never from a client. ]]
			local health = if session.maxHealth > 0
				then session.health / session.maxHealth * 100
				else 0
			local seconds = os.clock() - session.stageStartedAt
			--[[ A hard win fills the level's own stars: hard has none of
			     its own (`HardRules.starLevel`). ]]
			local had, held = Wallet.addStars(
				session.player,
				HardRules.starLevel(stage()) or level,
				StarRules.earned(stage(), health, seconds)
			)
			stars[session.player] = { had = had, now = held, par = StarRules.par(stage()) }
			-- the streak comes back one longer, and three chests are rolled
			streaks[session.player] = Wallet.bankStreak(session.player, session.streak)
			VictoryChests.offer(
				session.player,
				stage().area,
				eggKey,
				RunSession.areaPay().clearCoins
			)
		end
		--[[ On hard the level was beaten long since: its first hard clear
		     is saved instead and pays gems, more for an area's last level,
		     whose hard win also earns the area's name-tag frame
		     (`Util/HardRules`, `Wallet.beatHard`). The free egg stays the
		     normal first clear's. ]]
		local firstClear = level ~= nil and not hard and Wallet.beatLevel(session.player, level)
		if hard and level and not stage().tutorial then
			local levels, at = HardRules.find(LobbyConfig.portals, stageIndex)
			if levels and at and Wallet.beatHard(session.player, level) then
				local gems = HardRules.gems(levels, at)
				Wallet.addGems(session.player, gems, "HardClear", level)
				session.stageGems += gems
				Rewards.say(session.player, `FIRST HARD CLEAR: +{gems} GEMS`)
			end
		end
		if firstClear and level == Tutorial.untilBeaten then
			Analytics.step(session.player, "Cleared1-1")
		end
		starters[session.player] = Purchases.offerStarter(session.player)
		Analytics.runEnded(session.player, "Won")
		if firstClear and eggKey then
			local pet = Hatchery.grantFree(session.player, eggKey)
			if pet then
				eggs[session.player] = { key = eggKey, pet = pet.pet, new = pet.new }
			end
		end
	end
	--[[ A Daily Run won: the day's board, and the day's prize for each
	     player's first clear of it (`Run/DailyRun.clear`). ]]
	local dailyDay = if daily then DailyTwist.day() else nil
	if dailyDay and not sandbox and not jumped then
		for _, session in RunSession.all() do
			local seconds = os.clock() - session.stageStartedAt
			if DailyRun.clear(session.player, dailyDay, total(), seconds) then
				local prize = Daily.prize
				session.stageGems += prize.gems
				Rewards.say(
					session.player,
					`DAILY RUN CLEARED: +{prize.gems} GEMS, +{prize.coins} COINS`
				)
			end
		end
	end
	resumeAt = now + Balance.Run.deathPause
	setDoorOpen(false)
	recordStory()
	log.info("run complete")
	broadcast()
	sendSummary(true, eggs, starters, streaks, stars)
end

--[[ Rooms: hold the pause after a clear, light the door, wait for a player
     to step on it. ]]
local function stepRooms(now: number)
	if resumeAt then
		if now < resumeAt then
			return
		end

		resumeAt = nil
		setDoorOpen(true)
	end

	-- not while a fortune wheel turns or a special room's skill is owed
	if SpecialRooms.busy() then
		return
	end

	-- the door, or a cursed altar's time running out (`Run/SpecialRooms`)
	if not anyPlayerAtDoor() and not SpecialRooms.timeUp(now) then
		return
	end

	if progress >= total() then
		complete(now)
		return
	end

	enterRoom(progress + 1)
end

--[[
	An Endless boss floor is cleared: the block's Soulstones are written to
	the profile **here**, at the checkpoint, and not at the end of the run
	(`docs/ENDLESS.md`, "Bank or push").

	Lose it all on death and nobody pushes; lose nothing and there is no
	tension. Vesting every ten floors is the middle, and writing it at the
	checkpoint means a disconnect costs the run but never the rewards.

	Paid through `Data/Wallet`, which keeps each player's total under the
	run cap (non-negotiable 2). A Studio jump pays nothing — its clears are
	not a real run.
]]
local function vestFloor(floor: number)
	if jumped or sandbox then
		return
	end
	local pay = Waves.floorPay(floor)
	for _, session in RunSession.all() do
		local player = session.player
		local banked = endlessBanked[player] or 0
		endlessBanked[player] = banked + Wallet.addSoulstones(player, pay, banked, "Endless")
	end
	log.info(
		"floor %d vested: %d Soulstones each (capped at %d a run)",
		floor,
		pay,
		Balance.Endless.runCap
	)
end

--[[
	An Endless floor is cleared: its best is recorded for every player and
	the board, any milestone it reached is claimed, what the floor owes is
	noted (a draft, a checkpoint), and a boss floor's Soulstones vest.
	Nothing here reads a client.

	**A milestone is claimed on reaching its floor, not at the next boss
	floor.** `docs/ENDLESS.md` lists one at floor 75 and also vests rewards
	at boss floors — but 75 is a mini-boss floor, so vesting them together
	would quietly hold that reward back to floor 80. The doc is inconsistent
	there, so the two are split: the one-time milestones go with the best
	floor, which is already written every floor and already survives a
	death, and the repeatable Soulstones keep the boss-floor vesting that
	the bank-or-push decision needs.
]]
local function clearedFloor(floor: number)
	draftOwed = Waves.floorDrafts(floor)
	checkpointOwed = Waves.floorKind(floor) == "Boss"

	if not jumped and not sandbox then
		for _, session in RunSession.all() do
			local player = session.player
			-- a little for every floor (`Balance.Endless.floorCoins`)
			RunSession.payEarned(session, Balance.Endless.floorCoins)
			Wallet.recordEndlessFloor(player, floor)
			-- the floor's season XP (`Config/Season.xp`)
			Rewards.note(player, "floors", 1)
			-- each class's own deepest, for Starfall (`Config/Trails.endless`)
			Wallet.recordClassFloor(player, session.loadout.class, floor)
			EndlessLeaderboard.record(player, floor)
			-- this week's board, the time since the run began breaking ties
			WeeklyTournament.record(player, floor, os.clock() - session.stageStartedAt)
			for _, milestone in Wallet.claimEndlessMilestones(player, floor) do
				log.info(
					"floor %d milestone for %s: %s",
					milestone.floor,
					player.Name,
					milestone.name
				)
				--[[ Its eggs and crates, opened on the spot. Guarded: the
				     floor's own bookkeeping below must run whatever
				     happens to a prize. ]]
				local granted, problem = pcall(function()
					EndlessPrizes.grant(player, milestone)
					return nil
				end)
				if not granted then
					log.warn("floor %d prize failed: %s", milestone.floor, tostring(problem))
				end
			end
		end
	end

	if checkpointOwed then
		vestFloor(floor)
	end
end

--[[ The three a checkpoint offers, and a bank-and-leave beside them. The
     world holds still while it is up (`atCheckpoint`, read by `Main`'s
     loop), exactly as it does for a card screen. ]]
local function openCheckpoint()
	state = "Checkpoint"
	resumeAt = nil
	table.clear(picked)
	--[[ The area the next floor is in goes with it: the floor schedule is
	     this side's (`Waves`), so the screen is told rather than asked to
	     work it out. ]]
	local ahead = math.min(progress + 1, total())
	local area = Balance.Endless.areas[Waves.floorArea(ahead)].name
	for _, session in RunSession.all() do
		endlessCheckpoint:FireClient(
			session.player,
			progress,
			endlessBanked[session.player] or 0,
			area
		)
	end
	log.info("checkpoint after floor %d", progress)
	broadcast()
end

--[[ Endless: hold the pause after a clear, then settle what the floor owes
     before the next one arrives.

	The order is the contract: **the draft first**, because a draft is never
	displaced and never deferred (floor 30 is a boss that drafts); then the
	checkpoint; then the extra card a checkpoint granted; then the next
	floor, or the hard cap, which ends the run as a win.
]]
local function stepEndless(now: number)
	if resumeAt and now < resumeAt then
		return
	end

	if draftOwed then
		draftOwed = false
		state = "Choosing"
		for _, session in RunSession.all() do
			RunSession.offerEndlessDraft(session)
		end
		broadcast()
		return
	end

	if checkpointOwed then
		checkpointOwed = false
		openCheckpoint()
		return
	end

	if extraDraftOwed then
		extraDraftOwed = false
		state = "Choosing"
		for _, session in RunSession.all() do
			RunSession.offerEndlessDraft(session)
		end
		broadcast()
		return
	end

	--[[ The hard cap (`Balance.Endless.maxFloor`): nothing overflows and the
	     board stays bounded, and reaching it is a win rather than a stop. ]]
	if progress >= total() then
		complete(now)
		return
	end

	startFloor(progress + 1)
end

--[[ Waves: hold the pause after a clear, then bring the next wave in place —
     or finish, after the last. ]]
local function stepWaves(now: number)
	if resumeAt and now < resumeAt then
		return
	end
	-- a special wave waits on its players a while (`Run/SpecialRooms`)
	if SpecialRooms.holding(now) then
		return
	end

	if progress >= total() then
		complete(now)
		return
	end

	startWave(progress + 1)
end

--[[
	A player pressed the end screen's button. Honoured only once the run has
	ended and the end screen's guard time has passed, so a request sent at
	any other moment — or by a client that never showed the screen — does
	nothing. A loss costs the build; a win keeps it into the next run.
]]
--[[ Whether the run has ended and is waiting on the end screen. ]]
function RoomController.isOver(): boolean
	return state == "Dead" or state == "Complete"
end

--[[ Whether an Endless checkpoint is open. `Main`'s loop holds the world
     still while it is, as it does for a card screen: nothing moves, nothing
     fires, and the run only goes on once every living player has picked. ]]
function RoomController.atCheckpoint(): boolean
	return state == "Checkpoint"
end

--[[ Whether everyone the open checkpoint waits on has picked: every living
     player but `gone`, who is leaving. A dead player is not waited on — the
     run is over for them anyway. ]]
local function checkpointAnswered(gone: Player?): boolean
	for _, other in RunSession.all() do
		if other.player ~= gone and other.alive and not picked[other.player] then
			return false
		end
	end
	return true
end

--[[ Everybody has picked: on with the run, through `stepEndless`, so the
     extra card a pick granted is dealt in the one place that deals them. ]]
local function closeCheckpoint()
	table.clear(picked)
	state = "Cleared"
	resumeAt = nil
	broadcast()
end

--[[
	A player picked at the checkpoint: `choice` is an index into
	`Balance.Endless.checkpoint.picks`, or 0 to bank and leave.

	Everything about it is checked here, because it all comes from a client
	(non-negotiable 2): that a checkpoint is actually open, that this player
	is in the run and has not picked already, and that the index is one of
	the picks. A client that lies can only take a different one of the three
	it was already going to be allowed to take — it can never name a floor,
	a payout or an amount.

	Banking ends the run as a win, with everything already vested kept: it
	is the "leave at a checkpoint" half of the mode's one real decision.
	The run goes on once every living player has picked.
]]
function RoomController.endlessPick(player: Player, choice: unknown): boolean
	if state ~= "Checkpoint" then
		return false
	end
	local session = RunSession.get(player)
	if not session or picked[player] then
		return false
	end
	if type(choice) ~= "number" or choice ~= math.floor(choice) then
		return false
	end
	local picks = Balance.Endless.checkpoint.picks
	if choice ~= 0 and not picks[choice] then
		return false
	end

	--[[ BANK & LEAVE: the run ends here, a win, and everything vested at
	     this and every earlier boss floor is already in the profile. ]]
	player:SetAttribute(IdlePick.CHECKPOINT, nil)
	if choice == 0 then
		picked[player] = true
		log.info("%s banks at floor %d", player.Name, progress)
		complete(os.clock())
		return true
	end

	picked[player] = true
	local pick = picks[choice]
	if pick.key == "Heal" then
		RunSession.heal(session, session.maxHealth, true)
	elseif pick.key == "Card" then
		extraDraftOwed = true
	elseif pick.key == "Shop" then
		--[[ **The Endless shop is not built yet** (`Balance.Endless.checkpoint`):
		     this pays its stand-in bundle, still under the run's cap, and is
		     the one place to swap when the shop lands. ]]
		local banked = endlessBanked[player] or 0
		local paid = Wallet.addSoulstones(
			player,
			Balance.Endless.checkpoint.shopBundle,
			banked,
			"Endless",
			"Checkpoint"
		)
		endlessBanked[player] = banked + paid
	end
	log.info("%s takes %s at floor %d", player.Name, pick.name, progress)

	-- still waiting on somebody
	if not checkpointAnswered(nil) then
		return true
	end
	closeCheckpoint()
	return true
end

--[[
	Co-op's idle clock on an Endless checkpoint (`Util/IdlePick`,
	`docs/COOP.md`). The checkpoint holds the world until every living
	player has picked, and one away from the keyboard held it for good.
	With somebody else in the run, whoever has not picked
	`Coop.idle.checkpoint` seconds after it opened is given the heal,
	through `endlessPick` like any other pick: never BANK & LEAVE, which
	ends the run for everybody. Alone, nothing is timed.

	Called every frame by `Main`, held or not.
]]
function RoomController.stepIdlePicks(now: number)
	local present = 0
	for _ in RunSession.all() do
		present += 1
	end
	-- testing only, Studio: as `RunSession.stepIdlePicks`
	local timed = IdlePick.applies(present)
		or (RunService:IsStudio() and workspace:GetAttribute("IdlePickSolo") == true)

	if state ~= "Checkpoint" or not timed then
		if checkpointBy then
			checkpointBy = nil
			for player in RunSession.all() do
				player:SetAttribute(IdlePick.CHECKPOINT, nil)
			end
		end
		return
	end

	if not checkpointBy then
		checkpointBy = now + Coop.idle.checkpoint
		local by = workspace:GetServerTimeNow() + Coop.idle.checkpoint
		for player, session in RunSession.all() do
			if session.alive and not picked[player] then
				player:SetAttribute(IdlePick.CHECKPOINT, by)
			end
		end
		return
	end
	if now < checkpointBy then
		return
	end

	local picks = Balance.Endless.checkpoint.picks
	local gift = IdlePick.gift(picks)
	for player, session in RunSession.all() do
		-- the last of these picks closes the checkpoint
		if state == "Checkpoint" and session.alive and not picked[player] then
			log.info("%s left the checkpoint open: picked for them", player.Name)
			idlePick:FireClient(player, "Gift", picks[gift].name)
			RoomController.endlessPick(player, gift)
		end
	end
	--[[ Done with this clock either way: a checkpoint somehow still open
	     starts a new one next frame, and nobody is told twice. ]]
	checkpointBy = nil
end

--[[ A player who leaves at an open checkpoint is no longer waited on. With
     their teammate's pick already in, nothing was left to move the run on,
     and it stood at the checkpoint for good (found 2026-11-28, the
     bored-player pass). Their own Endless bookkeeping goes with them. ]]
Players.PlayerRemoving:Connect(function(player)
	picked[player] = nil
	endlessBanked[player] = nil
	endlessBestBefore[player] = nil
	if state == "Checkpoint" and next(picked) ~= nil and checkpointAnswered(player) then
		log.info("%s left at the checkpoint: on with the run", player.Name)
		closeCheckpoint()
	end
end)

--[[
	Testing only, Studio: the playtest sandbox (`Config/Sandbox`). The room
	is rebuilt as the stage's first, with training dummies where its fight
	would be (`dummy` built from `Sandbox.dummy` by the caller), every player
	untouchable, and the run standing still: no clear, no next room, no
	wave. Leaving starts the stage again from the top.
]]
function RoomController.enterSandbox(dummy: Balance.EnemyConfig, spots: { Vector3 })
	sandbox = true
	progress = 1
	state = "Fighting"
	resumeAt = nil
	RunSession.holdOffers(true)

	local current = stage()
	local layout
	if current.mode == "Endless" then
		layout = Balance.Rooms[Balance.Endless.areas[1].arena]
	elseif current.mode == "Waves" then
		layout = Balance.Rooms[current.arena or 1]
	else
		layout = Balance.Rooms[(current.rooms or {})[1]]
	end
	buildArena(layout)
	Arena.setDoorLabel("")

	local radius = math.max(dummy.hitboxSize.X, dummy.hitboxSize.Z) / 2
	for _, spot in spots do
		local at = Arena.resolve(Vector3.new(spot.X, dummy.hitboxSize.Y / 2, spot.Z), radius)
		EnemyManager.spawn(dummy, 0, at)
	end
	for _, session in RunSession.all() do
		session.invulnerableUntil = math.huge
	end
	workspace:SetAttribute("Sandbox", true)
	log.info("sandbox: %d training dummies", #spots)
	broadcast()
end

function RoomController.leaveSandbox()
	if not sandbox then
		return
	end
	sandbox = false
	workspace:SetAttribute("Sandbox", false)
	startStage()
	log.info("left the sandbox")
end

function RoomController.inSandbox(): boolean
	return sandbox
end

--[[ Everyone back to the lobby's campfire, the run put away: after the
     tutorial, and after an area's last level. ]]
local function toLobby()
	--[[ A party's run server sends everyone back to a public lobby
	     (`Run/Party`); the lobby here stands in until they land. ]]
	local leave = RoomController.leaveServer
	if leave then
		leave()
	end
	workspace:SetAttribute(Coop.ATTRIBUTE, nil)
	setHard(false)
	setDaily(nil)
	for _, session in RunSession.all() do
		-- a run still under way is given up (nothing if it already ended)
		Analytics.runEnded(session.player, "Left")
		--[[ What was cleared before leaving still counts for the class's
		     level (nothing if the run ended: it was paid with its summary). ]]
		local gain = payClassXp(session, false)
		--[[ No end screen follows to show a level reached here, so the
		     lobby says it (`UI/LevelUpNotice`; owner, 2026-12-06: "every
		     time that the player levels up they need a reward and
		     notification"). It levelled without a word before, its free
		     crate or egg opened unseen. ]]
		if gain and ClassLevelRules.notice(gain) then
			classLevelUp:FireClient(session.player, gain)
		end
		RunSession.resetRun(session)
		-- a weapon a Daily Run lent goes back
		RunSession.dailyStart(session, nil)
	end
	RunSession.setTutorial(false)
	--[[ Nothing of the fight comes along: a boss left alive here kept its
	     health bar on screen in the lobby. ]]
	clearFight()
	resumeAt = nil
	state = "Lobby"
	broadcast()
	for _, session in RunSession.all() do
		local character = session.character
		if character then
			Lobby.place(character)
		end
		--[[ They stand in the lobby now (`RunSession.ARRIVED`): everyone who
		     was in the run, never someone still on the title, and not on a
		     run server, whose lobby only stands in until the teleport. ]]
		if not leave and not session.atTitle then
			RunSession.arrive(session)
		end
	end
end

--[[ The level after stage `index`, by the portal whose levels hold it
     (`Config/Lobby`): its next, nil after its last, and whether any portal
     holds it (a stage behind none follows `Balance.campaign`). ]]
local function nextLevel(index: number): (number?, boolean)
	for _, portal in LobbyConfig.portals do
		local levels = portal.levels
		if levels then
			local after, found = LevelUnlocks.nextAfter(levels, index)
			if found then
				return after, true
			end
		end
	end
	return nil, false
end

--[[ The first level of the area after the one whose last level is stage
     `index` (`LevelUnlocks.nextArea`), if everybody in the run may enter
     that area: its portal's own gate, as the lobby asks before it starts a
     level there (`Util/LaunchLocks`). The win that ends an area is what
     opens the next, so this is nil only after the last area built. ]]
local function nextAreaLevel(index: number): number?
	local first, at = LevelUnlocks.nextArea(LobbyConfig.portals, Balance.Stages, index)
	local portal = if at then LobbyConfig.portals[at] else nil
	if not first or not portal then
		return nil
	end
	for _, session in RunSession.all() do
		local profile = PlayerData.get(session.player)
		if
			not profile
			or not LaunchLocks.portalOpen(portal, profile.levelsBeaten, profile.bossesBeaten)
		then
			return nil
		end
	end
	return first
end

--[[ Leave the run for the lobby (`Remotes.RunLobby`). Unlike `toLobby`'s
     other callers -- the tutorial ending, an area's last level -- this one
     is the player giving up, so nothing is credited: no `beatLevel`, no
     payout, and the stage is not marked beaten. Refused when there is no
     run to leave. ]]
--[[ A death takes the body (`humanoid.Health = 0`) until Roblox brings a
     new one; bring it now and wait for it to be bound. ]]
local function bringBody(session: RunSession.Session)
	local player = session.player
	local humanoid = session.humanoid
	if session.character ~= player.Character or not humanoid or humanoid.Health <= 0 then
		local loaded = pcall(function()
			player:LoadCharacterAsync()
		end)
		local deadline = os.clock() + 5
		while
			loaded
			and player.Parent
			and (session.character == nil or session.character ~= player.Character)
			and os.clock() < deadline
		do
			task.wait()
		end
	end
end

--[[
	The boss's free retry (`Util/BossRetry`; owner, 2026-12-06, on "a retry
	at the boss": "All of them"): the party fell in a boss's room, and TRY
	AGAIN puts everyone back at that room's door with their level and cards
	kept and full health, the boss whole again. Once a level; the next fall
	there is an ordinary defeat, back to room 1. The room starts over as it
	does for the Robux revive (`revive`), which this leaves unspent.
]]
local function retryBoss(): boolean
	retrying = true
	bossRetries += 1
	local waiting = 0
	for _, session in RunSession.all() do
		if not session.atTitle then
			waiting += 1
			task.spawn(function()
				bringBody(session)
				waiting -= 1
			end)
		end
	end
	while waiting > 0 do
		task.wait()
	end
	retrying = false
	-- somebody left for the lobby while the bodies came
	if state ~= "Dead" then
		log.warn("the boss retry could not be applied: the run moved on")
		return false
	end
	reviveHeldUntil = 0
	resumeAt = nil
	if stage().mode == "Waves" then
		buildArena(Balance.Rooms[stage().arena or 1])
		startWave(progress)
	else
		enterRoom(progress)
	end
	for _, session in RunSession.all() do
		if not session.atTitle and session.character then
			RunSession.freeRevive(session)
		end
	end
	log.info("boss retry: back into %s %d", unit():lower(), progress)
	return true
end

function RoomController.requestLobby(): boolean
	if state == "Lobby" or sandbox then
		return false
	end
	-- a teammate's chests still shut are opened for them, not lost
	task.spawn(VictoryChests.settle)
	toLobby()
	log.info("left the run for the lobby")
	return true
end

function RoomController.requestRestart(): boolean
	if not RoomController.isOver() or holding then
		return false
	end
	if resumeAt and os.clock() < resumeAt then
		return false
	end
	-- a teammate's revive prompt is open (co-op): the run waits on it
	if state == "Dead" and os.clock() < reviveHeldUntil then
		return false
	end
	--[[ Fallen to a boss with the level's free retry unspent: back to the
	     boss, not to room 1 (`Util/BossRetry`). ]]
	if retrying then
		return false
	end
	if bossRetryOwed() then
		return retryBoss()
	end
	-- a teammate's chests still shut are opened for them, not lost
	task.spawn(VictoryChests.settle)

	--[[ The tutorial won: on to the lobby, where the portals start the
	     campaign's runs (`Config/Tutorial`). ]]
	if state == "Complete" and stage().tutorial then
		toLobby()
		log.info("tutorial won: to the lobby")
		return true
	end
	--[[ A Daily Run won: there is no next level, only tomorrow's run
	     (`EndScreenRules.goesOn` says LOBBY). ]]
	if state == "Complete" and daily then
		toLobby()
		log.info("daily run won: to the lobby")
		return true
	end

	if state == "Complete" then
		--[[ NEXT LEVEL: the portal's next level (owner, 2026-10-26: Mossy
		     Glade 1-1 to 1-10); after its last, the first level of the area
		     that win opened (the every-class run-through, 2026-11-16: the
		     button said NEXT LEVEL and led to the lobby); the lobby after
		     the last area built, where the button says CONTINUE
		     (`EndScreenRules.goesOn`). ]]
		local nextIndex, behindPortal = nextLevel(stageIndex)
		--[[ On hard: the area's next level, still on hard (everyone here
		     just won this one on hard, which opens it); after the area's
		     last, the lobby, never the next area (`HardRules.nextIndex`). ]]
		if hard then
			nextIndex = HardRules.nextIndex(LobbyConfig.portals, stageIndex)
			if not nextIndex then
				toLobby()
				log.info("%s won on hard, the area's last level: to the lobby", stage().name)
				return true
			end
		end
		if behindPortal and not nextIndex then
			nextIndex = nextAreaLevel(stageIndex)
			if not nextIndex then
				toLobby()
				log.info("%s won, the last level there is: to the lobby", stage().name)
				return true
			end
		end
		local target = nextIndex or CurrentStage.nextAfter(Balance.campaign, stageIndex)
		--[[ The next level's first room reaches everyone before it is shown
		     (`beforeNext`, `Run/Party`): the Victory stays up under the
		     loading screen meanwhile. Somebody may leave for the lobby while
		     this waits; then there is no level to start. ]]
		local hold = RoomController.beforeNext
		if hold then
			holding = true
			local ok, problem = pcall(function()
				hold(target)
			end)
			holding = false
			if not ok then
				log.warn("the next level's hold failed: %s", tostring(problem))
			end
			if state ~= "Complete" then
				return false
			end
		end
		stageIndex = target
		workspace:SetAttribute(CurrentStage.ATTRIBUTE, stageIndex)
		log.info("on to stage %d, %s", stageIndex, stage().name)
	end

	log.info("restarting the run")

	--[[ Levels and abilities are run-local by design: a death costs the
	     build and nothing else, because the meta loop that would soften
	     that is Phase 6, and a new area starts from level one too (owner,
	     2026-10-25: "reset upgrades and go into thornwood"). Reset before
	     the stage is built, so the first wave meets a level-one archer. ]]
	for _, session in RunSession.all() do
		RunSession.resetRun(session)
	end

	resumeAt = nil
	startStage()
	return true
end

--[[ Whether the run is still in the rooms (waves, floors) a revive is not
     sold in (`RobuxStore.reviveFromRoom`). ]]
function RoomController.reviveEarly(): boolean
	return StoreRules.reviveEarly(progress, RobuxStore.reviveFromRoom)
end

--[[ Whether `player` may be revived now (`Config/RobuxStore`): the run is
     lost, it is not the tutorial or the sandbox, and their one revive this
     run is not spent (`Util/StoreRules.reviveAllowed`). ]]
function RoomController.canRevive(player: Player): boolean
	local session = RunSession.get(player)
	return session ~= nil
		and not sandbox
		and not session.atTitle
		and StoreRules.reviveAllowed(state, stage().tutorial == true, session.paidReviveUsed)
end

--[[ A revive's prompt is open: TRY AGAIN waits `seconds` for it, or until
     it is answered (`releaseRevive`), so a teammate cannot restart the run
     from under it. BACK TO LOBBY is anyone's to press. ]]
function RoomController.holdForRevive(seconds: number)
	if state == "Dead" then
		--[[ Never past two prompts' worth after the death: asked for again
		     and again, the hold kept a teammate's TRY AGAIN shut for as
		     long as the asker liked (found 2026-11-28, the hacker pass). ]]
		local limit = diedAt + 2 * seconds
		reviveHeldUntil = math.min(limit, math.max(reviveHeldUntil, os.clock() + seconds))
	end
end

function RoomController.releaseRevive()
	reviveHeldUntil = 0
end

--[[
	The Robux revive (`Data/Purchases`): `player` goes back into the room,
	wave or floor they fell in, which starts over, with their level and
	cards kept and full health behind the revive's shield. In co-op only the
	buyer comes back: everyone else sits that room out and returns for the
	next, as a teammate who bled out does (`RunSession.sitOut`). Returns
	false, spending nothing, when the run can no longer take it.
]]
function RoomController.revive(player: Player): boolean
	local session = RunSession.get(player)
	if not session or not RoomController.canRevive(player) then
		return false
	end
	-- claimed before anything yields, so a second ask cannot slip in
	session.paidReviveUsed = true
	bringBody(session)
	if state ~= "Dead" or not player.Parent or session.character == nil then
		session.paidReviveUsed = false
		log.warn("revive for %s could not be applied: the run moved on", player.Name)
		return false
	end
	reviveHeldUntil = 0
	local current = stage()
	if current.mode == "Endless" then
		-- the floor's arena is built afresh, as a Studio jump does
		endlessArea = 0
		startFloor(progress)
	elseif current.mode == "Waves" then
		buildArena(Balance.Rooms[current.arena or 1])
		startWave(progress)
	else
		enterRoom(progress)
	end
	for _, other in RunSession.all() do
		if other ~= session and not other.atTitle then
			RunSession.sitOut(other)
		end
	end
	RunSession.paidRevive(session)
	Analytics.runRevived(player)
	log.info("%s revived into %s %d", player.Name, unit():lower(), progress)
	return true
end

function RoomController.step(now: number)
	--[[ The sandbox holds the run where it is: its dummies never die. ]]
	if sandbox then
		return
	end
	--[[ Nothing runs in the lobby. ]]
	if state == "Lobby" then
		return
	end

	--[[ A body that went through the floor goes back on the start
	     (`Run/FallRescue`): its own client moves it, and can drop it
	     through a floor it has not been sent yet. ]]
	for _, session in RunSession.all() do
		local root = session.root
		if root and root.Parent and FallRescue.fallen(root.Position.Y) then
			log.info(
				"%s was under the floor (y %.1f): back on the start",
				session.player.Name,
				root.Position.Y
			)
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(Balance.Arena.spawnPosition)
		end
	end

	--[[ Over: the end screen is up, and the next run starts when a player
	     asks for it (`requestRestart`), not on a timer. ]]
	if state == "Dead" or state == "Complete" then
		return
	end

	--[[ A Wind Tunnel room's gusts, while its fight is on. ]]
	WindGusts.step(now, state == "Fighting")
	Icefall.step(now, state == "Fighting")
	Thorns.step(now, state == "Fighting")

	--[[ And an Endless checkpoint waits on its screen, not on a clock, so
	     the run stands still until every living player has picked
	     (`endlessPick`). `Main`'s loop already holds for it; this is the
	     backstop, so nothing here can advance a floor under the screen. ]]
	if state == "Checkpoint" then
		return
	end

	--[[ A special room's pad, its wheel stopping and the skills it owes
	     (`Run/SpecialRooms`). ]]
	SpecialRooms.step(now)

	--[[ A Valkyrie or an Angel. The world is already frozen while anyone is
	     choosing; once nobody is, the encounter counts as cleared. ]]
	if state == "Choosing" then
		if RunSession.anyChoosing() then
			return
		end

		state = "Cleared"
		--[[ An encounter room or wave is one cleared; an Endless draft
		     comes between floors and is not one. ]]
		if stage().mode ~= "Endless" then
			noteClear()
		end
		resumeAt = now + clearPause()
		recordStory()
		recordDaily()
		broadcast()
		return
	end

	if state == "Fighting" then
		if EnemyManager.aliveCount() > 0 then
			return
		end

		state = "Cleared"
		noteClear()
		-- the Treasure Vault's chest opens as its guard falls
		SpecialRooms.cleared()
		--[[ A won fight cannot hurt (2026-11-14, the kid playtest: dead half
		     a second after CLEARED, from seeds already in the air): every
		     enemy shot goes, here and on every client's screen. ]]
		local everywhere = Balance.Arena.size.Magnitude
		ProjectileSystem.clearEnemyShotsNear(Vector3.zero, everywhere)
		shotsParried:FireAllClients(Vector3.zero, everywhere)
		recordStory()
		recordDaily()
		--[[ Endless: the floor's best, what it owes, and a boss floor's
		     rewards, before anything moves the run on. ]]
		if stage().mode == "Endless" then
			clearedFloor(progress)
		end
		--[[ The area's last fight (its boss) is won: no card for the levels
		     its crystals bring; they are dealt in the next stage. ]]
		if progress >= total() then
			RunSession.holdOffers(true)
			--[[ Its item and gems, as the boss falls (owner, 2026-10-25:
			     "the boss drop is guaranteed every time"): only a stage
			     whose last fight is a boss (Thornwood's, Mossy Glade
			     1-10's), never 1-5's elite fights. ]]
			if endsInBoss() then
				RunSession.payBoss()
			end
		end
		--[[ Held for a beat after the last kill, so a clear reads as its own
		     moment rather than being swallowed by what comes next. ]]
		resumeAt = now + clearPause()
		collectAt = now + Balance.Pickups.collectDelay
		broadcast()

		return
	end

	--[[ The fight's crystals, drawn in during the pause after it. Ahead of
	     everything that moves the run on, because the level-up they may bring
	     opens a card screen and pauses the world, and the next wave must wait
	     for it rather than arrive under it. ]]
	if collectAt then
		if now < collectAt then
			return
		end

		collectAt = nil
		RunSession.collectCrystals()
		-- a tutorial room that must level up does, before its gate opens
		RunSession.levelUpIfOwed()
		return
	end

	local mode = stage().mode
	if mode == "Endless" then
		stepEndless(now)
	elseif mode == "Waves" then
		stepWaves(now)
	else
		stepRooms(now)
	end
end

--[[ So a client joining mid-run is not left with an empty HUD. ]]
function RoomController.sendStateTo(player: Player)
	if state == "Lobby" then
		runStateChanged:FireClient(player, 0, 0, "Lobby", "Lobby", "Lobby")
		return
	end
	runStateChanged:FireClient(player, progress, total(), state, label(), unit())
end

Players.PlayerAdded:Connect(RoomController.sendStateTo)

return RoomController
