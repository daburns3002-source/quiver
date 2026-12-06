--!strict
--[[
	Mossy Glade 1-1..1-10, the owner's level plan (2026-10-26): "level 1-1
	should have 10 rooms, 1-2 should have 10 rooms, 1-3 should have 15
	rooms, 1-4 should have 15 rooms. 1-5 should be 20 waves in 1 room ...
	1-10 should have 25 ending in king bloblin. each level should be harder
	than the last", King Bloblin nowhere before the end of 1-10, and "enemy
	health needs to be scaled up as well, the game is too easy currently".
	Relationships, not values: retuning the curve never fails this, but
	flattening it does.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local TestRunner = require(script.Parent.TestRunner)
local Waves = require(ServerScriptService.Server.Run.Waves)
local WeaponStats = require(ReplicatedStorage.Shared.Config.WeaponStats)

local KING = Balance.Enemies.SlimeKing
--[[ The old twenty-room Mossy Glade run, which 1-1 must be harder than. ]]
local OLD_RUN = 5

--[[ The owner's counts (2026-12-05: "for area one it should be 5 levels
     and each should have 10 rooms except the last one with king bloblin
     should have 15"). It was ten levels, five of them waves. ]]
local SHAPE: { { mode: string, size: number } } = {
	{ mode = "Rooms", size = 10 },
	{ mode = "Rooms", size = 10 },
	{ mode = "Rooms", size = 10 },
	{ mode = "Rooms", size = 10 },
	{ mode = "Rooms", size = 15 },
}

--[[ Thornwood's last level, 2-10, the Broodmother's (2026-11-13: the area
     became ten levels, `tools/area_levels.py`), and its first, 2-1. ]]
local function thornwood(position: number?): Balance.StageConfig
	local list = LobbyConfig.portals[2].levels :: { number }
	return Balance.Stages[list[position or #list]]
end

local function levels(): { Balance.StageConfig }
	local out = {}
	for _, index in LobbyConfig.portals[1].levels :: { number } do
		table.insert(out, Balance.Stages[index])
	end
	return out
end

--[[ Every fight a level holds, in order: its rooms' (an Angel room is no
     fight, as `Waves.damageRamp` counts them), or each wave's. ]]
local function fights(stage: Balance.StageConfig): { { count: number, roster: { any } } }
	local out = {}
	if stage.mode == "Waves" then
		local total = stage.waves or 0
		for wave = 1, total do
			local d = Waves.describe(wave, total, stage)
			if d.count > 0 then
				table.insert(out, { count = d.count, roster = d.roster })
			end
		end
	else
		for _, index in stage.rooms or ({} :: { number }) do
			local room = Balance.Rooms[index]
			if room.encounter == nil then
				table.insert(out, { count = room.enemyCount, roster = room.roster })
			end
		end
	end
	return out
end

--[[ The health a level asks the player to chew through: every enemy of
     every fight, at that level's own multiplier. Enemies are taken from a
     roster in turn (`EnemyManager.spawnWave`), so this is exact rather than
     an average. ]]
local function pool(stage: Balance.StageConfig): number
	local total = 0
	for _, fight in fights(stage) do
		for member = 1, fight.count do
			local config = fight.roster[(member - 1) % #fight.roster + 1]
			total += config.health
		end
	end
	return total * (stage.enemyHealth or 1)
end

local function hasKing(roster: { any }): boolean
	for _, config in roster do
		if config == KING then
			return true
		end
	end
	return false
end

return function(t: TestRunner.Helper)
	t.test("five levels, 1-1 to 1-5, all in the Mossy Glade", function()
		local all = levels()
		t.equal(#all, 5)
		for position, stage in all do
			t.equal(stage.level, `1-{position}`)
			t.equal(stage.name, `Mossy Glade 1-{position}`)
			t.equal(stage.area, "MossyGlade")
			t.isTrue(not stage.tutorial, stage.name)
		end
	end)

	--[[ Owner, 2026-11-05: "the levels should scale difficulty per room". ]]
	t.test("every fight of every level hits at least as hard as the one before", function()
		local all = levels()
		table.insert(all, thornwood())
		for _, stage in all do
			local list = fights(stage)
			local before = 0
			for ordinal, fight in list do
				local ramp = Waves.damageRamp(stage, ordinal)
				t.isTrue(ramp <= 1, `{stage.name} fight {ordinal} is over the stage's number`)
				local boss = false
				for _, config in fight.roster do
					boss = boss or config.boss ~= nil
				end
				if boss then
					t.equal(ramp, 1, `{stage.name}'s boss`)
				else
					t.isTrue(ramp >= before, `{stage.name} fight {ordinal}`)
				end
				before = ramp
			end
			t.isTrue(Waves.damageRamp(stage, 1) < 1, `{stage.name} starts at full damage`)
		end
	end)

	t.test("Thornwood's rooms never bring less health than the room before", function()
		local stage = thornwood()
		local before = 0
		for n, fight in fights(stage) do
			local total = 0
			for member = 1, fight.count do
				total += fight.roster[(member - 1) % #fight.roster + 1].health
			end
			--[[ The Broodmother alone closes it, on her own terms; an Angel
			     room (2-10 has two since 2026-11-13) holds nobody. ]]
			if fight.count > 0 and fight.roster[1].boss == nil then
				t.isTrue(total >= before, `Thornwood room {n} brings {total}, under {before}`)
				before = total
			end
		end
	end)

	t.test("rooms and waves as the owner counted them", function()
		for position, stage in levels() do
			local want = SHAPE[position]
			t.equal(stage.mode, want.mode, stage.name)
			if want.mode == "Rooms" then
				t.equal(#(stage.rooms or {}), want.size, stage.name)
			else
				t.equal(stage.waves, want.size, stage.name)
				-- one room: its arena, a glade one
				local arena = Balance.Rooms[stage.arena or 0]
				t.notNil(arena, `{stage.name} has no arena`)
				t.isTrue(string.sub(arena.arena or "", 1, 5) == "Glade", `{stage.name}'s arena`)
			end
		end
	end)

	t.test("the room levels' rooms are glade rooms, none used twice", function()
		local used: { [number]: string } = {}
		for _, stage in levels() do
			for _, index in stage.rooms or ({} :: { number }) do
				local room = Balance.Rooms[index]
				t.notNil(room, `{stage.name} names room {index}`)
				t.isTrue(string.sub(room.arena or "", 1, 5) == "Glade", `{room.name} is no glade`)
				t.isNil(used[index], `room {index} is in {used[index]} and {stage.name}`)
				used[index] = stage.name
			end
		end
	end)

	t.test("every level is harder than the last, 1-1 harder than the old run", function()
		local old = Balance.Stages[OLD_RUN]
		local health, damage = old.enemyHealth or 1, old.enemyDamage or 1
		local biggest = 0
		for _, stage in levels() do
			local h, d = stage.enemyHealth or 1, stage.enemyDamage or 1
			t.isTrue(h > health, `{stage.name}'s enemy health {h} is not above {health}`)
			t.isTrue(d > damage, `{stage.name}'s enemy damage {d} is not above {damage}`)
			-- damage rises more gently than health
			t.isTrue(d - damage <= h - health, `{stage.name}'s damage climbs faster than health`)
			health, damage = h, d
			-- and the fights never shrink
			local most = 0
			for _, fight in fights(stage) do
				most = math.max(most, fight.count)
			end
			t.isTrue(most >= biggest, `{stage.name}'s biggest fight is smaller than before`)
			biggest = most
		end
	end)

	--[[ The balance report's second finding (2026-11-01), as a rule rather
	     than a number: across area 1 the health pool climbed 7.9 times while
	     the best weapon the area can hold is 1.7 times the starting one, so
	     the late levels got long rather than hard. A level's enemies may not
	     get tougher faster than the player's weapons can. ]]
	t.test("enemies never toughen faster than area 1's weapons can keep up", function()
		local all = levels()
		local first = all[1].enemyHealth or 1
		local last = all[#all].enemyHealth or 1

		--[[ What the area's own ladder offers: its Mythic against the
		     Common the player starts with. Both are scaled by the same
		     `areaScale`, so it cancels. ]]
		local bonus = WeaponStats.bonus :: any
		local gear = (1 + bonus.Mythic) / (1 + bonus.Common)
		t.isTrue(
			last / first <= gear,
			`1-5's enemies are {last / first} times 1-1's, past the {gear} times a weapon can grow`
		)
	end)

	--[[ Within one mode, a later level asks for more than the one before it
	     — against the last level of that same mode, so 1-5 sitting in the
	     middle as the area's one wave level does not break the chain either
	     side of it. Not across the modes: a room with a walk between each
	     and a wave with none are not the same kind of minute. ]]
	t.test("inside one mode, each level asks more than the last", function()
		local last: { [string]: number } = {}
		for _, stage in levels() do
			local asks = pool(stage)
			local before = last[stage.mode] or 0
			t.isTrue(asks > before, `{stage.name} asks {asks}, under the {before} before it`)
			last[stage.mode] = asks
		end
	end)

	--[[ No level is suddenly much denser than the one before. Measured a
	     room or a wave at a time, not over the whole level: 1-3 and 1-10 are
	     each half again the length of the level before them, because that is
	     the shape the owner set (10, 10, 15, 15, then 20 x5 and 25), and
	     being longer is not a cliff. Being harder in every single fight is. ]]
	t.test("no level is a cliff", function()
		local function density(stage: Balance.StageConfig): number
			local parts = if stage.mode == "Waves"
				then stage.waves or 1
				else #(stage.rooms or ({} :: { number }))
			return pool(stage) / math.max(parts, 1)
		end
		--[[ Against the last level of the same mode, as above. ]]
		local last: { [string]: number } = {}
		for _, stage in levels() do
			local after = density(stage)
			local before = last[stage.mode]
			if before then
				t.isTrue(
					after <= before * 1.5,
					`{stage.name} asks {after} a room, over half again the {before} before it`
				)
			end
			last[stage.mode] = after
		end
	end)

	--[[ An Angel room, where a Waves level would have an Angel wave (owner,
	     2026-11-02: "add an angel room"). It restores what turning the
	     glade into rooms took away: a Waves level deals a card at its
	     Valkyrie and its Angel, and Rooms levels had no encounters at all.

	     The positions are the same schedule, read off `Balance.Waves`
	     rather than written twice """ + EM + """ `tools/glade_levels.py` hardcodes
	     them as BLOCK and ANGEL_AT, and this is what holds the two together. ]]
	t.test("every Rooms level has its Angel rooms where a Waves level would", function()
		local block = Balance.Waves.blockSize
		local at = Balance.Waves.angelAt
		local found = 0
		for _, stage in levels() do
			if stage.mode ~= "Rooms" then
				continue
			end
			local rooms: { number } = stage.rooms or {}
			for position, index in rooms do
				local room = Balance.Rooms[index]
				--[[ Never the last room: that is the level's Glade Heart
				     fight, and 1-10's is King Bloblin. ]]
				local wanted = position < #rooms and position % block == at
				t.equal(room.encounter ~= nil, wanted, `{stage.name} room {position} ({room.name})`)
				if wanted then
					found += 1
					t.equal(room.encounter, "Angel", `{stage.name} room {position}`)
				end
			end
		end
		t.isTrue(found > 0, "the glade has Angel rooms at all")
	end)

	--[[ Nothing is in one, and nothing can be: an encounter room that
	     spawned anything would freeze the run, since `RoomController` opens
	     the offer instead of a fight and the door waits on the choice. ]]
	--[[ The breath after a hit (`StageConfig.hitGrace`) is the first
	     levels' alone: later ones are tuned without it. Since 2026-11-27
	     it runs on through 1-4 and 1-5 (owner: "Soften 1-4 and 1-5") and
	     never grows on the way out, so 1-6 is a step, not a wall. ]]
	t.test("only the tutorial and 1-1 to 1-5 give a breath after a hit", function()
		local early = { ["1-1"] = 1, ["1-2"] = 2, ["1-3"] = 3, ["1-4"] = 4, ["1-5"] = 5 }
		local breath: { [number]: number } = {}
		for index, stage in Balance.Stages do
			if index == Balance.tutorialStage or (stage.level and early[stage.level]) then
				t.isTrue((stage.hitGrace or 0) > 0, `{stage.name} gives no breath`)
				t.isTrue((stage.hitGrace or 0) <= 1, `{stage.name}'s breath is over a second`)
				if stage.level then
					breath[early[stage.level]] = stage.hitGrace or 0
				end
			else
				t.isNil(stage.hitGrace, `{stage.name} gives a breath`)
			end
		end
		for n = 4, 5 do
			t.isTrue(
				breath[n] ~= nil and breath[n] <= breath[n - 1],
				`1-{n}'s breath is longer than 1-{n - 1}'s`
			)
		end
	end)

	t.test("an Angel room is empty, and still a room a player can walk", function()
		for _, stage in levels() do
			for _, index in stage.rooms or ({} :: { number }) do
				local room = Balance.Rooms[index]
				if room.encounter then
					t.equal(room.enemyCount, 0, room.name)
					t.equal(#room.roster, 0, room.name)
					t.notNil(room.arena, `{room.name} has no arena to dress it`)
				end
			end
		end
		--[[ And in every area: nothing stands on the straight line from
		     the spawn to the door, where a player walking up would stop
		     dead on it. ]]
		local rooms = 0
		for _, room in Balance.Rooms do
			if room.encounter then
				rooms += 1
				for _, obstacle in room.obstacles do
					t.isTrue(
						math.abs(obstacle.offset.X) - obstacle.size.X / 2 >= Balance.encounterLane,
						`{room.name} has cover on its door line`
					)
				end
			end
		end
		t.isTrue(rooms > 0)
	end)

	t.test("Thornwood, after the glade, is harder than all of it", function()
		local all = levels()
		local last = all[#all]
		local first = thornwood(1)
		t.equal(first.area, "Thornwood")
		t.isTrue((first.enemyHealth or 1) > (last.enemyHealth or 1))
		t.isTrue((first.enemyDamage or 1) >= (last.enemyDamage or 1))
	end)

	--[[ He closes the area as the Broodmother closes Thornwood: the last
	     room of the last level, alone, and nowhere else in the game (owner,
	     2026-10-26: "king bloblin will not appear until the end of level
	     10"). It was 1-10's twenty-fifth wave until the owner asked for the
	     levels to be rooms (2026-11-02). ]]
	t.test("King Bloblin only as 1-5's last fight, alone", function()
		local all = levels()
		for position, stage in all do
			local list = fights(stage)
			for n, fight in list do
				local last = position == #all and n == #list
				t.equal(hasKing(fight.roster), last, `{stage.name}, fight {n}`)
				if last then
					t.equal(fight.count, 1)
					t.equal(#fight.roster, 1)
				else
					for _, config in fight.roster do
						t.isTrue(config.boss == nil, `{stage.name} fight {n} has a boss`)
					end
				end
			end
		end

		--[[ And the run really ends on him: 1-10's last room is the one he
		     is in, which is what `RoomController.endsInBoss` reads to pay
		     the boss drop. ]]
		local final = all[#all]
		local rooms: { number } = final.rooms or {}
		local last = Balance.Rooms[rooms[#rooms]]
		t.notNil(last, "1-5 has a last room")
		if last then
			t.isTrue(hasKing(last.roster), "1-5's last room is King Bloblin's")
		end
	end)

	t.test("exactly one glade room holds King Bloblin, and it is 1-5's last", function()
		local all = levels()
		local rooms: { number } = all[#all].rooms or {}
		local his = rooms[#rooms]
		for index, room in Balance.Rooms do
			if string.sub(room.arena or "", 1, 5) == "Glade" then
				t.equal(hasKing(room.roster), index == his, `room {index} ({room.name})`)
			end
		end
	end)

	t.test("wave levels fight glade enemies only, no stand-in boss wave", function()
		local glade = {
			[Balance.Enemies.MeleeCharger] = true,
			[Balance.Enemies.BroodSlime] = true,
			[Balance.Enemies.SpreadShooter] = true,
			[KING] = true,
		}
		for _, stage in levels() do
			if stage.mode == "Waves" then
				local total = stage.waves or 0
				for wave = 1, total do
					local d = Waves.describe(wave, total, stage)
					if d.kind ~= "Valkyrie" and d.kind ~= "Angel" then
						t.isTrue(d.count > 0, `{stage.name} wave {wave} is empty`)
						for _, config in d.roster do
							t.isTrue(
								glade[config] == true,
								`{stage.name} wave {wave}: {config.displayName}`
							)
						end
					end
				end
			end
		end
	end)
end
