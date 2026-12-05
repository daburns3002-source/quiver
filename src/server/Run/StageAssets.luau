--!strict
--[[
	What one stage needs before its first room can be built, fetched ahead
	of everything else (2026-11-29, `docs/PERFORMANCE.md`; owner: "only load
	in necessary items so everything runs and loads faster").

	Every server used to fetch all 3,228 of the game's meshes at boot, and a
	run's own server (`Run/Party`) made its party wait for them: every pet,
	every weapon and skin, six areas' enemies and arenas, the lobby. A level
	is drawn with one area's arena and its own enemies, a few hundred meshes
	at most. `ensure` asks for those, the party's pets and the pieces those
	pets strike with, and waits; the rest is fetched in the background once
	the run is under way (`Main`).

	A level's fetch begins before its run can (2026-11-30): live, a run's
	server had its leader's level 1 s after it booted and then waited about
	6 s for the save and the avatar before it asked for anything. `prefetch`
	asks as the leader joins and `prefetchPets` as the saves come in, so
	`ensure` finds most of it there (one cache, `Util/MeshTemplates`).

	Pure where it can be: `enemies` and `arenas` read `Balance` only, so
	`tests/StageAssets.spec` checks that no wave or room of any stage brings
	an enemy this does not name.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Arena = require(script.Parent.Parent.Arena.Arena)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local DailyTwist = require(ReplicatedStorage.Shared.Util.DailyTwist)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local EnemyModel = require(script.Parent.Parent.Enemies.EnemyModel)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local MeshTemplates = require(script.Parent.Parent.Util.MeshTemplates)
local PetAttacks = require(ReplicatedStorage.Shared.Config.PetAttacks)
local PetPreview = require(script.Parent.Parent.Dev.PetPreview)
local UpgradeEffects = require(script.Parent.Parent.Fx.UpgradeEffects)
local Waves = require(script.Parent.Waves)

local log = Log.forTag("StageAssets")

local StageAssets = {}

--[[ The longest a stage waits for its meshes. Past it the stage starts
     anyway and a mesh still missing is left out, as one that failed to load
     always was (`Util/MeshTemplates`). ]]
local LIMIT = 30
--[[ How deep an enemy's config is searched for the enemies it brings. ]]
local DEPTH = 5

--[[ Whether `value` is an enemy's config (`Balance.EnemyConfig`). ]]
local function isEnemy(value: any): boolean
	return type(value) == "table"
		and type(value.displayName) == "string"
		and value.hitboxSize ~= nil
end

--[[ Adds `config` and every enemy its config holds, however it holds it
     (what it splits into, what a boss summons, anything added later), to
     `names`. ]]
local function add(config: any, names: { string }, seen: { [any]: boolean })
	if seen[config] then
		return
	end
	seen[config] = true
	table.insert(names, config.displayName)
	local function search(value: any, depth: number)
		if type(value) ~= "table" or seen[value] then
			return
		end
		if isEnemy(value) then
			add(value, names, seen)
			return
		end
		if depth >= DEPTH then
			return
		end
		seen[value] = true
		for _, inner in value do
			search(inner, depth + 1)
		end
	end
	for _, inner in config do
		search(inner, 1)
	end
end

--[[ The enemies of `rosters`, by `EnemyConfig.displayName`, each once. ]]
local function namesOf(rosters: { { Balance.EnemyConfig } }): { string }
	local names: { string } = {}
	local seen: { [any]: boolean } = {}
	local named: { [string]: boolean } = {}
	local out: { string } = {}
	for _, roster in rosters do
		for _, config in roster do
			add(config, names, seen)
		end
	end
	for _, name in names do
		if not named[name] then
			named[name] = true
			table.insert(out, name)
		end
	end
	return out
end

--[[ Every kind of enemy `stage` can bring, by `EnemyConfig.displayName`:
     every room's or wave's roster, and what those split into or summon.
     Nil for a stage whose enemies are not its own to list (Endless, whose
     floors turn through the areas): every enemy, then. ]]
function StageAssets.enemies(stage: Balance.StageConfig): { string }?
	local rosters: { { Balance.EnemyConfig } } = {}
	if stage.mode == "Rooms" then
		for _, index in stage.rooms or ({} :: { number }) do
			local room = Balance.Rooms[index]
			if room and room.roster then
				table.insert(rosters, room.roster)
			end
		end
	elseif stage.mode == "Waves" then
		local total = stage.waves or 0
		for wave = 1, total do
			table.insert(rosters, Waves.describe(wave, total, stage).roster)
		end
	else
		return nil
	end
	return namesOf(rosters)
end

--[[ The arenas `stage`'s rooms are dressed in (`RoomConfig.arena`, an
     `ArenaModels` name), each once; nil, as `enemies`, for every arena. ]]
function StageAssets.arenas(stage: Balance.StageConfig): { string }?
	local out: { string } = {}
	local function take(room: Balance.RoomConfig?)
		local arena = room and room.arena
		if arena and not table.find(out, arena) then
			table.insert(out, arena)
		end
	end
	if stage.mode == "Rooms" then
		for _, index in stage.rooms or ({} :: { number }) do
			take(Balance.Rooms[index])
		end
	elseif stage.mode == "Waves" then
		take(Balance.Rooms[stage.arena or 1])
	else
		return nil
	end
	return out
end

--[[ The most of Endless's floors `firstRoom` reads for the enemies of its
     first arena, should that arena never change. ]]
local FIRST_AREA_FLOORS = 60

--[[ The room `stage` opens in, and every enemy that can be met in it
     before another room is sent ahead, by `EnemyConfig.displayName`: what a
     client must have fetched before the stage's first frame
     (`RoomController.prepareFirstRoom`, `UI/AreaLoading`).

     A stage of rooms sends each later room ahead as the one before it is
     played, so its first room's own enemies are enough. One of waves has
     only the one room: every wave's enemies. Endless changes arena as its
     floors turn through the areas: every floor's until the first change.
     Nil for a stage with no room. ]]
function StageAssets.firstRoom(stage: Balance.StageConfig): (Balance.RoomConfig?, { string })
	local rosters: { { Balance.EnemyConfig } } = {}
	local room: Balance.RoomConfig? = nil
	if stage.mode == "Endless" then
		local first = Waves.floorArea(1)
		local area = Balance.Endless.areas[first]
		room = if area then Balance.Rooms[area.arena] else nil
		local floor = 1
		while floor <= FIRST_AREA_FLOORS and Waves.floorArea(floor) == first do
			table.insert(rosters, Waves.describeFloor(floor).roster)
			floor += 1
		end
	elseif stage.mode == "Waves" then
		room = Balance.Rooms[stage.arena or 1]
		local total = stage.waves or 0
		for wave = 1, total do
			table.insert(rosters, Waves.describe(wave, total, stage).roster)
		end
	else
		room = Balance.Rooms[(stage.rooms or ({} :: { number }))[1]]
		if room and room.roster then
			table.insert(rosters, room.roster)
		end
	end
	return room, namesOf(rosters)
end

--[[ The pets everyone here has out (`Config/Eggs.slots`, the attributes
     `Data/Hatchery` sets from each save). ]]
local function partyPets(): { string }
	local keys: { string } = {}
	for _, player in Players:GetPlayers() do
		for _, attribute in Eggs.slots do
			local key = player:GetAttribute(attribute)
			if type(key) == "string" and not table.find(keys, key) then
				table.insert(keys, key)
			end
		end
	end
	return keys
end

--[[ The effect pieces the pets `keys` strike with (`Config/PetAttacks`:
     each shot's piece and what it leaves where it lands), each once. ]]
function StageAssets.petEffects(keys: { string }): { string }
	local out: { string } = {}
	local function take(effect: string?)
		if effect and not table.find(out, effect) then
			table.insert(out, effect)
		end
	end
	for _, key in keys do
		local shots: { PetAttacks.Shot } = PetAttacks[key] or {}
		for _, shot in shots do
			take(shot.effect)
			local impact = shot.impact
			take(if impact then impact.effect else nil)
		end
	end
	return out
end

--[[ Whether a stage has been made ready here: a run's own server fetches
     everything else only after its first (`Main`). ]]
local ensured = false

function StageAssets.ensured(): boolean
	return ensured
end

--[[ What draws `stage`: its arenas' meshes and its enemies', each a job
     that yields until they are in. ]]
local function sceneJobs(stage: Balance.StageConfig): { () -> () }
	local names = StageAssets.enemies(stage)
	local arenas = StageAssets.arenas(stage)
	return {
		function()
			if arenas then
				Arena.ensure(arenas)
			else
				Arena.preload()
			end
		end,
		function()
			if names then
				EnemyModel.ensure(names)
			else
				EnemyModel.preload()
			end
		end,
	}
end

--[[ The party's pets as their saves have them now, and the pieces those
     pets strike with (`Fx/UpgradeEffects`): a pet's first strike is seconds
     into the first room. The cards' and the bosses' effects come after
     (`Main`). ]]
local function petJobs(): { () -> () }
	return {
		function()
			PetPreview.buildFor(partyPets(), LIMIT)
		end,
		function()
			UpgradeEffects.buildFor(StageAssets.petEffects(partyPets()), LIMIT)
		end,
	}
end

--[[ Starts each of `jobs` on its own thread; `done`, if given, is called as
     each ends, failed or not. `what` names them in a warning. ]]
local function run(jobs: { () -> () }, what: string, done: (() -> ())?)
	for _, job in jobs do
		task.spawn(function()
			local ok, problem = pcall(function()
				job()
			end)
			if not ok then
				log.warn("%s: %s", what, tostring(problem))
			end
			if done then
				done()
			end
		end)
	end
end

--[[ When each stage's `prefetch` began (`os.clock`), for `ensure`'s log
     and the spec. ]]
local ahead: { [number]: number } = {}

--[[ Whether stage `index` has been asked for ahead (`prefetch`). ]]
function StageAssets.prefetched(index: number): boolean
	return ahead[index] ~= nil
end

--[[ Starts fetching what draws stage `index` (its arenas and its enemies)
     and returns at once: `ensure` then waits only for what is still on its
     way. A stage it is asked for again costs nothing. The stage does not
     count as `ensured` for it, so everything else still waits its turn
     behind the first stage's own (`Main`). Safe on a stage nobody may play:
     it fetches meshes and decides nothing (`Run/Party` asks with a level
     that came through the client). ]]
function StageAssets.prefetch(index: number)
	local stage = DailyTwist.stage(index)
	if not stage or ahead[index] then
		return
	end
	ahead[index] = os.clock()
	run(sceneJobs(stage), `stage {index} ahead`)
end

--[[ Starts building the pets everyone here has out, and the pieces they
     strike with, and returns at once: for a run's server to call once its
     party's saves are in and before the run can start (`Run/Party`). ]]
function StageAssets.prefetchPets()
	run(petJobs(), "pets ahead")
end

--[[ Fetches what stage `index` (a `Balance.Stages` entry) is built from, and
     the party's pets, and waits for them, `LIMIT` seconds at most. Nothing
     to wait for once the server has everything, or once `prefetch` and
     `prefetchPets` have had their time. Yields. ]]
function StageAssets.ensure(index: number)
	-- a daily stage's own rooms (`Util/DailyTwist`), not its stand-in
	local stage = DailyTwist.stage(index)
	if not stage then
		return
	end
	local began = os.clock()
	local before = MeshTemplates.started()
	local names = StageAssets.enemies(stage)

	local jobs = sceneJobs(stage)
	for _, job in petJobs() do
		table.insert(jobs, job)
	end
	local left = #jobs
	run(jobs, `stage {index}`, function()
		left -= 1
	end)
	local deadline = began + LIMIT
	while left > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
	ensured = true
	local fetched = MeshTemplates.started() - before
	local early = ahead[index]
	if left > 0 then
		log.warn("stage %d starts without all its meshes (%d s)", index, LIMIT)
	elseif early then
		-- the line a live server's log is read for (`docs/PERFORMANCE.md`)
		log.info(
			"stage %d: asked for %.1f s ahead, ready %.2f s after the run could start (%d more meshes)",
			index,
			began - early,
			os.clock() - began,
			fetched
		)
	elseif fetched > 0 then
		log.info(
			"stage %d: %d meshes fetched in %.2f s (%s enemies)",
			index,
			fetched,
			os.clock() - began,
			if names then tostring(#names) else "all"
		)
	end
end

return StageAssets
