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

	Pure where it can be: `enemies` and `arenas` read `Balance` only, so
	`tests/StageAssets.spec` checks that no wave or room of any stage brings
	an enemy this does not name.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Arena = require(script.Parent.Parent.Arena.Arena)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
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

--[[ Fetches what stage `index` (a `Balance.Stages` entry) is built from, and
     the party's pets, and waits for them, `LIMIT` seconds at most. Nothing
     to wait for once the server has everything. Yields. ]]
function StageAssets.ensure(index: number)
	local stage = Balance.Stages[index]
	if not stage then
		return
	end
	local began = os.clock()
	local before = MeshTemplates.started()
	local names = StageAssets.enemies(stage)
	local arenas = StageAssets.arenas(stage)

	local jobs: { () -> () } = {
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
		function()
			PetPreview.buildFor(partyPets(), LIMIT)
		end,
		--[[ The pieces those pets strike with (`Fx/UpgradeEffects`): a pet's
		     first strike is seconds into the first room. The cards' and the
		     bosses' effects come after (`Main`). ]]
		function()
			UpgradeEffects.buildFor(StageAssets.petEffects(partyPets()), LIMIT)
		end,
	}
	local left = #jobs
	for _, job in jobs do
		task.spawn(function()
			local ok, problem = pcall(function()
				job()
			end)
			if not ok then
				log.warn("stage %d: %s", index, tostring(problem))
			end
			left -= 1
		end)
	end
	local deadline = began + LIMIT
	while left > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
	ensured = true
	local fetched = MeshTemplates.started() - before
	if left > 0 then
		log.warn("stage %d starts without all its meshes (%d s)", index, LIMIT)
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
