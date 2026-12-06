--!strict
--[[
	What a stage needs before its first room (`Run/StageAssets`): a run's own
	server fetches only that, so an enemy a room or wave brings and this does
	not name would be drawn as a bare shape there. Checked for every stage in
	the game, with what those enemies split into and summon.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local EnemyModel = require(ServerScriptService.Server.Enemies.EnemyModel)
local StageAssets = require(ServerScriptService.Server.Run.StageAssets)
local TestRunner = require(script.Parent.TestRunner)
local Waves = require(ServerScriptService.Server.Run.Waves)

--[[ Every roster `stage` fights, room by room or wave by wave. ]]
local function rostersOf(stage: Balance.StageConfig): { { Balance.EnemyConfig } }
	local out: { { Balance.EnemyConfig } } = {}
	if stage.mode == "Waves" then
		local total = stage.waves or 0
		for wave = 1, total do
			table.insert(out, Waves.describe(wave, total, stage).roster)
		end
	else
		for _, index in stage.rooms or ({} :: { number }) do
			local room = Balance.Rooms[index]
			if room and room.roster then
				table.insert(out, room.roster)
			end
		end
	end
	return out
end

--[[ How many different meshes the enemies called `names` are drawn with. ]]
local function meshCount(names: { string }): number
	local seen: { [string]: boolean } = {}
	local count = 0
	for _, name in names do
		for _, id in EnemyModel.meshIds(name) do
			if not seen[id] then
				seen[id] = true
				count += 1
			end
		end
	end
	return count
end

return function(t: TestRunner.Helper)
	t.test("a stage names every enemy its rooms and waves bring", function()
		local checked = 0
		for index, stage in Balance.Stages do
			local names = StageAssets.enemies(stage)
			if stage.mode == "Endless" then
				t.isNil(names, `stage {index} (Endless) asks for every enemy`)
				continue
			end
			t.notNil(names, `stage {index}`)
			local has: { [string]: boolean } = {}
			for _, name in names :: { string } do
				t.isTrue(not has[name], `stage {index} names {name} twice`)
				has[name] = true
			end
			for _, roster in rostersOf(stage) do
				for _, config in roster do
					checked += 1
					t.isTrue(has[config.displayName], `stage {index}: {config.displayName}`)
					local split = config.split
					if split then
						t.isTrue(
							has[split.into.displayName],
							`stage {index}: {config.displayName} splits into {split.into.displayName}`
						)
					end
					local boss = config.boss
					local summon = boss and boss.summon
					if summon then
						t.isTrue(
							has[summon.into.displayName],
							`stage {index}: {config.displayName} summons {summon.into.displayName}`
						)
					end
				end
			end
		end
		t.isTrue(checked > 100, "the stages' rosters were read")
	end)

	--[[ What rides ahead with a stage's first room, for the clients to fetch
	     behind the loading screen (`StageAssets.firstRoom`,
	     `RoomController.prepareFirstRoom`; owner, 2026-12-05: "make sure
	     everything loads correctly before displaying"). A stage of waves
	     never sends another room, so an enemy of any wave that is not named
	     here is first fetched as it spawns: seen as nothing, then there. ]]
	t.test("a stage's first room brings every enemy met before the next is sent", function()
		local function holds(names: { string }, roster: { Balance.EnemyConfig }, what: string)
			for _, config in roster do
				t.isTrue(
					table.find(names, config.displayName) ~= nil,
					`{what}: {config.displayName}`
				)
				local split = config.split
				if split then
					t.isTrue(
						table.find(names, split.into.displayName) ~= nil,
						`{what}: {config.displayName} splits into {split.into.displayName}`
					)
				end
				local summon = config.boss and config.boss.summon
				if summon then
					t.isTrue(
						table.find(names, summon.into.displayName) ~= nil,
						`{what}: {config.displayName} summons {summon.into.displayName}`
					)
				end
			end
		end
		local waves, rooms, endless = 0, 0, 0
		for index, stage in Balance.Stages do
			local room, names = StageAssets.firstRoom(stage)
			if stage.mode == "Endless" then
				endless += 1
				local first = Waves.floorArea(1)
				t.isTrue(room == Balance.Rooms[Balance.Endless.areas[first].arena], `stage {index}`)
				local floor = 1
				while Waves.floorArea(floor) == first and floor <= 60 do
					holds(names, Waves.describeFloor(floor).roster, `Endless floor {floor}`)
					floor += 1
				end
				t.isTrue(floor > 1, "Endless's first floors were read")
			elseif stage.mode == "Waves" then
				waves += 1
				t.isTrue(room == Balance.Rooms[stage.arena or 1], `stage {index}: its arena`)
				for wave, roster in rostersOf(stage) do
					holds(names, roster, `stage {index} wave {wave}`)
				end
			else
				local first = Balance.Rooms[(stage.rooms or ({} :: { number }))[1]]
				t.isTrue(room == first, `stage {index}: its first room`)
				if first and first.roster then
					rooms += 1
					holds(names, first.roster, `stage {index} room 1`)
				end
			end
		end
		--[[ No campaign level is fought in waves since the areas were cut to
		     rooms-only levels (2026-12-05); any Waves stage left is read
		     all the same. ]]
		t.isTrue(waves >= 0 and rooms >= 5 and endless >= 1, "every kind of stage was read")
	end)

	t.test("a stage names the arena of every room it plays", function()
		for index, stage in Balance.Stages do
			local arenas = StageAssets.arenas(stage)
			if stage.mode == "Endless" then
				t.isNil(arenas, `stage {index} (Endless) asks for every arena`)
			elseif stage.mode == "Waves" then
				local room = Balance.Rooms[stage.arena or 1]
				if room.arena then
					t.isTrue(table.find(arenas :: { string }, room.arena) ~= nil, `stage {index}`)
				end
			else
				for _, roomIndex in stage.rooms or ({} :: { number }) do
					local arena = Balance.Rooms[roomIndex].arena
					if arena then
						t.isTrue(
							table.find(arenas :: { string }, arena) ~= nil,
							`stage {index}: {arena}`
						)
					end
				end
			end
		end
	end)

	t.test("a level's enemies are a small share of the game's meshes", function()
		--[[ The point of fetching by stage: every enemy in the game is
		     several hundred meshes, one level's a fraction of that. ]]
		local every: { string } = {}
		for _, config in Balance.Enemies :: { [string]: Balance.EnemyConfig } do
			table.insert(every, config.displayName)
		end
		local all = meshCount(every)
		t.isTrue(all > 300, `every enemy: {all} meshes`)
		for _, index in Balance.campaign do
			local names = StageAssets.enemies(Balance.Stages[index])
			if names then
				local own = meshCount(names)
				t.isTrue(own < all / 2, `stage {index} needs {own} of {all} enemy meshes`)
			end
		end
	end)

	--[[ A run's server asks for its level's meshes as the leader joins,
	     seconds before the run can start (`Run/Party`, 2026-11-30). That
	     must neither hold the join up nor let everything else in ahead of
	     the first stage (`Main` waits on `ensured`). ]]
	t.test("a stage asked for ahead returns at once and is not yet ensured", function()
		local index = Balance.tutorialStage
		local was = StageAssets.ensured()
		t.isTrue(not StageAssets.prefetched(index), "nothing asked for yet")
		local thread = coroutine.create(function()
			StageAssets.prefetch(index)
			-- asked for twice costs nothing
			StageAssets.prefetch(index)
		end)
		coroutine.resume(thread)
		t.equal(coroutine.status(thread), "dead")
		t.isTrue(StageAssets.prefetched(index), "the stage is on its way")
		t.equal(StageAssets.ensured(), was)
	end)

	t.test("a stage that is none is not asked for", function()
		for _, index in { 0, -1, #Balance.Stages + 1, 1.5 } do
			StageAssets.prefetch(index)
			t.isTrue(not StageAssets.prefetched(index), `stage {index}`)
		end
	end)
end
