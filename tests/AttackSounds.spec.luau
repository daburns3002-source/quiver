--!strict
--[[
	Every pet and every enemy makes a sound when it attacks (the 2026-11-26
	sweep found areas 2-4's pets and a dozen enemies silent; round 35 filled
	them in): each pet has a cue in `Config/PetSounds`, each enemy a sound in
	`Config/EnemySounds`, and every name there is a sound that exists in
	`Config/Sounds`. A sound whose id is still empty is silent, which is
	fine; a missing one is not.

	Round 36 (2026-11-29) gave the Windswept Cliffs and Frostpeak Pass
	their own, in place of the stand-ins both opened on: no pet borrows
	another's sound, and the areas' own rules (a Wind Tunnel's gust, an edge
	fall, a chill) sound too. Every area's floor got its footsteps with
	them (`ArenaModels.steps`, `Fx/Footsteps`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaModels = require(ReplicatedStorage.Shared.Config.ArenaModels)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local EnemySounds = require(ReplicatedStorage.Shared.Config.EnemySounds)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local PetAttacks = require(ReplicatedStorage.Shared.Config.PetAttacks)
local PetSounds = require(ReplicatedStorage.Shared.Config.PetSounds)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local TestRunner = require(script.Parent.TestRunner)

--[[ Enemies that are not in the game, so need no sound: the Bulwark
     (`Tank`) stands in no room (owner, 2026-11-26: "bulwark isnt in the
     game"). ]]
local NOT_IN_GAME: { [string]: boolean } = { Tank = true }

--[[ An enemy by model name (its `displayName`, `Enemies/EnemyModel`), from
     the roster or the bench, with its `Balance` key. A fallen body is its
     enemy's name with "Fallen" after it. ]]
local function enemy(name: string): (Balance.EnemyConfig?, string?)
	local base = string.gsub(name, "Fallen$", "")
	for _, list in { Balance.Enemies, Balance.Benched } :: { { [string]: Balance.EnemyConfig } } do
		for key, config in list do
			if config.displayName == base then
				return config, key
			end
		end
	end
	return nil, nil
end

return function(t: TestRunner.Helper)
	t.test("every pet sounds as it attacks, on a sound that exists", function()
		for key in Pets do
			local cues = (PetSounds :: any)[key]
			t.isTrue(cues ~= nil and #cues > 0, `{key} has no attack sound in Config/PetSounds`)
		end
		for key, cues in PetSounds do
			t.notNil((Pets :: any)[key], `PetSounds names {key}, which is not a pet`)
			for _, cue in cues do
				t.notNil(Sounds[cue.sound], `{key}'s cue plays unknown sound {cue.sound}`)
				t.isTrue(cue.at >= 0 and cue.at < 3, `{key}'s {cue.sound} plays at {cue.at} s`)
			end
		end
	end)

	t.test("each pet's sound plays with its attack's first piece", function()
		for key, cues in PetSounds do
			local shots = (PetAttacks :: any)[key]
			if shots and shots[1] then
				t.near(cues[1].at, shots[1].at, 0.25, `{key}'s sound is far from its first piece`)
			end
		end
	end)

	t.test("every enemy and boss has a sound, and each one exists", function()
		local heard: { [string]: boolean } = {}
		local function check(model: string, sound: string)
			local config, key = enemy(model)
			t.notNil(config, `EnemySounds names {model}, which is no enemy's model name`)
			t.notNil(Sounds[sound], `{model} plays unknown sound {sound}`)
			if key then
				heard[key] = true
			end
		end
		for model, clips in EnemySounds.clips do
			for _, sound in clips do
				check(model, sound)
			end
		end
		for _, list in
			{ EnemySounds.attacks, EnemySounds.shots, EnemySounds.arrive, EnemySounds.dive }
		do
			for model, sound in list do
				check(model, sound)
			end
		end
		for kind, tells in EnemySounds.tells do
			t.isTrue(#tells > 0, `the {kind} telegraph lists no sound`)
			for _, tell in tells do
				local name = tell.boss
				if name then
					local boss = enemy(name)
					t.isTrue(
						boss ~= nil and boss.boss ~= nil,
						`the {kind} telegraph's {name} is not a boss`
					)
					check(name, tell.sound)
				else
					-- heard whoever shows it: a Yeti's throw, ice forming
					t.notNil(Sounds[tell.sound], `{kind} plays unknown sound {tell.sound}`)
				end
			end
		end
		for name in Balance.Enemies :: { [string]: any } do
			t.isTrue(
				heard[name] == true or NOT_IN_GAME[name] == true,
				`{name} makes no sound when it attacks`
			)
		end
		for name in Balance.Benched :: { [string]: any } do
			t.isTrue(heard[name] == true, `benched {name} makes no sound when it attacks`)
		end
	end)

	t.test("the Tollcrab's dash sounds as it starts, not as its lane is drawn", function()
		local lane = EnemySounds.tells.Lane[1]
		local speed = lane.dashSpeed :: number
		local boss = Balance.Enemies.OldTollcrab.boss :: Balance.EnemyBoss
		local scuttle = boss.scuttle :: Balance.BossScuttle
		t.equal(speed, scuttle.speed, "the dash speed is the Tollcrab's own")
		-- a 0.9 s warning, then a dash of a second at his speed
		t.near(EnemySounds.tellDelay(lane, 0.9 + 1, speed), 0.9, 1e-6)
		t.equal(EnemySounds.tellDelay(lane, 0.2, speed * 5), 0)
		t.equal(EnemySounds.tellDelay(EnemySounds.tells.TollRing[1], 2, 10), 0)
	end)

	t.test("no pet borrows another pet's sound", function()
		-- areas 5 and 6 opened on stand-ins (round 36 gave them their own)
		local owner: { [string]: string } = {}
		for key, cues in PetSounds do
			for _, cue in cues do
				local other = owner[cue.sound]
				t.isTrue(
					other == nil or other == key,
					`{key} plays {cue.sound}, which is {other}'s`
				)
				owner[cue.sound] = key
			end
		end
	end)

	t.test("a telegraph two bosses share sounds for the one in the room", function()
		local swipe: { [string]: string } = {}
		for _, tell in EnemySounds.tells.SwipeHit do
			swipe[tell.boss :: string] = tell.sound
		end
		t.equal(swipe.TempestRoc, "boss_roc_swipe")
		t.equal(swipe.Rimeheart, "boss_rime_fist")
		t.isTrue(swipe.TempestRoc ~= swipe.Rimeheart, "each boss has its own blow")
	end)

	t.test("the Heights' own rules have their sounds, timed to them", function()
		local arena = EnemySounds.arena
		for _, sound in { arena.windGust, arena.edgeFall, arena.chill } do
			t.notNil(Sounds[sound], `unknown sound {sound}`)
		end
		-- the gust's take swells to its push
		t.equal(arena.windGustPeak, Balance.WindGust.warn)
		-- a chill landing again inside a moment is one sound, not a stutter
		t.isTrue(Sounds[arena.chill].minGap >= 0.5, "the chill's minGap")
	end)

	t.test("the Rocling's bolt and the Mini Mammoth's stomp land in their takes", function()
		-- one take each holds both halves, so the cue leads the second piece
		local rocling = (PetAttacks :: any).Rocling
		t.near(
			rocling[2].at - rocling[1].at,
			0.6,
			1e-6,
			"the Rocling's take lands its bolt 0.6 s in"
		)
		t.near((PetSounds :: any).Rocling[1].at, rocling[1].at, 1e-6)
		local mammoth = (PetAttacks :: any).MiniMammoth
		t.near(
			(PetSounds :: any).MiniMammoth[1].at + 0.24,
			mammoth[1].at,
			1e-6,
			"the Mini Mammoth's take lands its stomp 0.24 s in"
		)
	end)

	t.test("the Storm Roc plays the Harpy's two sounds, deeper", function()
		for _, pair in
			{
				{ "enemy_storm_roc_screech", "enemy_harpy_screech" },
				{ "enemy_storm_roc_dive", "enemy_harpy_dive" },
			}
		do
			local roc, harpy = Sounds[pair[1]], Sounds[pair[2]]
			t.equal(roc.id, harpy.id)
			t.equal((roc.region :: { number })[1], (harpy.region :: { number })[1])
			t.isTrue((roc.speed or 1) < (harpy.speed or 1), `{pair[1]} is not deeper`)
		end
	end)

	t.test("every area's floor has its three footsteps", function()
		local floors: { [string]: boolean } = {}
		for name, model in ArenaModels :: { [string]: ArenaModels.ArenaModel } do
			local steps = model.steps
			t.isTrue(steps ~= nil, `{name}'s floor has no footsteps`)
			if steps then
				floors[steps] = true
				for index = 1, 3 do
					t.isTrue(
						(Sounds :: { [string]: Sounds.Sound })[`{steps}_step_{index}`] ~= nil,
						`{name}: {steps}_step_{index} is not a sound`
					)
				end
			end
		end
		-- one floor an area: glade, wood, flood, bog, rock, snow
		local count = 0
		for _ in floors do
			count += 1
		end
		t.equal(count, 6)
	end)

	t.test("the lobby's floor has its own three footsteps", function()
		for index = 1, 3 do
			t.isTrue(
				(Sounds :: { [string]: Sounds.Sound })[`{LobbyConfig.steps}_step_{index}`] ~= nil,
				`lobby: {LobbyConfig.steps}_step_{index} is not a sound`
			)
		end
	end)

	t.test("a sprite's sounds do not run into each other", function()
		local bySprite: { [string]: { { number } } } = {}
		for _, sound in Sounds :: { [string]: Sounds.Sound } do
			local region = sound.region
			if region and sound.id ~= "" then
				bySprite[sound.id] = bySprite[sound.id] or {}
				table.insert(bySprite[sound.id], region)
			end
		end
		for id, regions in bySprite do
			table.sort(regions, function(a, b)
				return a[1] < b[1]
			end)
			for index = 2, #regions do
				local before, after = regions[index - 1], regions[index]
				-- the same slice may be shared (the Storm Roc's two)
				t.isTrue(
					after[1] == before[1] or after[1] >= before[1] + before[2] - 1e-6,
					`{id}: the slice at {after[1]} starts inside the one at {before[1]}`
				)
			end
		end
	end)
end
