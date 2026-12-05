--!strict
--[[
	Card evolutions (docs/EVOLUTIONS.md; the owner's eight, 2026-12-05).

	The rule is the thing to pin: an evolution is never dealt by rarity, is
	dealt in the middle of every hand once its pair is held (the first at
	its cap, the second at any level), and taking it takes the pair out of
	the loadout while it goes on counting as both at their cap. Get any of
	that wrong and a player loses a card, or is dealt the same card twice.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Abilities = require(ReplicatedStorage.Shared.Config.Abilities)
local AbilityEffects = require(ReplicatedStorage.Shared.Combat.AbilityEffects)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local ClassList = require(ReplicatedStorage.Shared.Util.ClassList)
local Evolutions = require(ReplicatedStorage.Shared.Combat.Evolutions)
local Loadout = require(ServerScriptService.Server.Run.Loadout)
local TestRunner = require(script.Parent.TestRunner)

local function dice(): Random
	return Random.new(20261205)
end

--[[ A loadout of `class` holding `evolution`'s pair as it asks. ]]
local function holding(evolution: Abilities.Ability): Loadout.State
	local state = Loadout.new()
	state.class = if evolution.classes then evolution.classes[1] else "Ranger"
	local from = evolution.evolvesFrom :: { string }
	state.counts[from[1]] = #Abilities.byId[from[1]].levels
	state.counts[from[2]] = 1
	return state
end

--[[ Whether `class` can be dealt `ability`. ]]
local function dealt(ability: Abilities.Ability, class: string): boolean
	return ability.classes == nil or table.find(ability.classes, class) ~= nil
end

return function(t: TestRunner.Helper)
	--[[ The owner's eight, then every Legendary the draft deals ("as many
	     as possible", 2026-12-05). ]]
	t.test("every class has evolutions, and every dealt Legendary is in one", function()
		t.equal(#Evolutions.all, 24)
		for _, class in ClassList.all() do
			local mine = 0
			for _, evolution in Evolutions.all do
				if dealt(evolution, class) then
					mine += 1
				end
			end
			t.isTrue(mine >= 5, `{class} has {mine} evolutions`)
		end
		for _, ability in Abilities.all do
			if
				ability.rarity == "Legendary"
				and not ability.evolvesFrom
				and not ability.benched
				and not ability.weaponOnly
				and not ability.filler
			then
				local used = false
				for _, evolution in Evolutions.all do
					if table.find(evolution.evolvesFrom :: { string }, ability.id) then
						used = true
					end
				end
				t.isTrue(used, `{ability.id} evolves into nothing`)
			end
		end
	end)

	--[[ Taking one evolution takes its pair away, so a card in two that one
	     class can be dealt would quietly lock the other out. ]]
	t.test("no card is in two evolutions one class can be dealt", function()
		for _, class in ClassList.all() do
			local owner: { [string]: string } = {}
			for _, evolution in Evolutions.all do
				if not dealt(evolution, class) then
					continue
				end
				for _, id in evolution.evolvesFrom :: { string } do
					t.isNil(owner[id], `{class}: {id} is in {owner[id]} and {evolution.id}`)
					owner[id] = evolution.id
				end
			end
		end
	end)

	t.test("every pair is two dealable cards of the evolution's class", function()
		for _, evolution in Evolutions.all do
			local from = evolution.evolvesFrom :: { string }
			t.equal(#from, 2, `{evolution.id} is made of two`)
			t.equal(#evolution.levels, 1, `{evolution.id} has one level`)
			for _, id in from do
				local parent = Abilities.byId[id]
				t.notNil(parent, `{evolution.id}'s {id} is no card`)
				if parent then
					t.isFalse(parent.benched == true, `{id} is benched`)
					t.isFalse(parent.weaponOnly == true, `{id} is a weapon's own`)
					t.isNil(parent.evolvesFrom, `{id} is an evolution itself`)
					for _, class in ClassList.all() do
						if dealt(evolution, class) then
							t.isTrue(dealt(parent, class), `{class} is never dealt {id}`)
						end
					end
				end
			end
		end
	end)

	t.test("never dealt by rarity, and not before its pair is held", function()
		for _, evolution in Evolutions.all do
			local state = Loadout.new()
			state.class = if evolution.classes then evolution.classes[1] else "Ranger"
			local from = evolution.evolvesFrom :: { string }
			local cap = #Abilities.byId[from[1]].levels
			-- the first below its cap, or the second missing: not yet
			if cap > 1 then
				state.counts[from[1]] = cap - 1
				state.counts[from[2]] = 1
				t.equal(#Loadout.evolutionsReady(state), 0, `{evolution.id} came early`)
			end
			state.counts[from[1]] = cap
			state.counts[from[2]] = nil
			t.equal(#Loadout.evolutionsReady(state), 0, `{evolution.id} came without its partner`)
			for _ = 1, 40 do
				local hand = Loadout.rollOffer(state, true, dice())
				t.isNil(table.find(hand, evolution.id), `{evolution.id} was dealt by rarity`)
			end
		end
	end)

	t.test("once its pair is held, it takes the middle of every hand", function()
		for _, evolution in Evolutions.all do
			local state = holding(evolution)
			local random = dice()
			for _ = 1, 5 do
				local hand = Loadout.rollOffer(state, true, random)
				t.equal(hand[2], evolution.id, `{evolution.id} is not in the middle`)
				t.equal(#hand, 3)
			end
		end
	end)

	t.test("another class is never dealt it", function()
		for _, evolution in Evolutions.all do
			for _, class in ClassList.all() do
				if not dealt(evolution, class) then
					local state = holding(evolution)
					state.class = class
					t.equal(#Loadout.evolutionsReady(state), 0, `{evolution.id} offered to {class}`)
				end
			end
		end
	end)

	t.test("taking it replaces the pair, and the pair is never dealt again", function()
		for _, evolution in Evolutions.all do
			local state = holding(evolution)
			state.pendingLevels = 1
			local hand = Loadout.openOffer(state, true, dice()) :: { string }
			local index = table.find(hand, evolution.id) :: number
			t.notNil(index)
			local taken = Loadout.choose(state, index)
			t.equal(taken and taken.id, evolution.id)
			local from = evolution.evolvesFrom :: { string }
			t.isNil(state.counts[from[1]], `{from[1]} is still held`)
			t.isNil(state.counts[from[2]], `{from[2]} is still held`)
			t.equal(state.counts[evolution.id], 1)
			-- the run goes on: neither half, nor the evolution, comes back
			for _ = 1, 30 do
				local next = Loadout.rollOffer(state, true, dice())
				for _, id in { from[1], from[2], evolution.id } do
					t.isNil(table.find(next, id), `{id} dealt after {evolution.id}`)
				end
			end
			-- and it counts as both at their cap
			for _, id in from do
				t.equal(Evolutions.level(state.counts, id), #Abilities.byId[id].levels)
			end
		end
	end)

	t.test("an evolution is at least its pair at their cap", function()
		for _, evolution in Evolutions.all do
			local class = if evolution.classes then evolution.classes[1] else "Ranger"
			local from = evolution.evolvesFrom :: { string }
			local pair = {
				[from[1]] = #Abilities.byId[from[1]].levels,
				[from[2]] = #Abilities.byId[from[2]].levels,
			}
			local evolved = { [evolution.id] = 1 }
			local before = AbilityEffects.serverStats(pair, class)
			local after = AbilityEffects.serverStats(evolved, class)
			t.equal(
				#AbilityEffects.stages(evolved, class) >= #AbilityEffects.stages(pair, class),
				true
			)
			t.isTrue(after.damage >= before.damage, `{evolution.id} hits softer than its pair`)
			--[[ A clock ("every so many") is stronger lower; the rest higher. ]]
			local clocks = { whirlwindEvery = true, headhunterEvery = true, starfallEvery = true }
			for _, block in { "upgrades", "melee" } do
				for key, value in (before :: any)[block] do
					local now = (after :: any)[block][key] or 0
					if clocks[key] then
						t.isTrue(
							(value == 0) == (now == 0) and now <= value,
							`{evolution.id} slows {key}`
						)
					else
						t.isTrue(now >= value, `{evolution.id} loses {key}`)
					end
				end
			end
		end
	end)

	t.test("each one changes what it says", function()
		local evolutions = Balance.Player.evolutions
		local ranger = AbilityEffects.serverStats({ SunfirePhoenix = 1 }, "Ranger")
		t.equal(ranger.upgrades.sunfire, 1)
		t.equal(ranger.upgrades.phoenix, 1)
		t.isTrue(evolutions.sunfire.every < Balance.Player.phoenix.every)
		local arcanist =
			AbilityEffects.serverStats({ EventHorizon = 1, DeepFreeze = 1 }, "Arcanist")
		t.equal(arcanist.upgrades.eventHorizon, 1)
		t.equal(arcanist.upgrades.deepFreeze, 1)
		t.isTrue(evolutions.eventHorizon.pullRadius > Balance.Player.blackHole.pullRadius)
		local warden = AbilityEffects.serverStats({ SteelTempest = 1, Earthsplitter = 1 }, "Warden")
		t.equal(warden.upgrades.steelTempest, 1)
		t.equal(warden.melee.earthsplitter, 1)
		t.isTrue(warden.melee.whirlwindEvery > 0)
		t.isTrue(warden.melee.shockwaveLength > 0)
		local assassin = AbilityEffects.serverStats({ Hemorrhage = 1, BladeHalo = 1 }, "Assassin")
		t.equal(assassin.melee.hemorrhage, 1)
		t.equal(assassin.upgrades.bladeHalo, 1)
		-- the Legendary ones
		t.equal(
			AbilityEffects.serverStats({ Deadeye = 1 }, "Ranger").upgrades.headhunterEvery,
			evolutions.deadeye.every
		)
		local nova = AbilityEffects.serverStats({ OrbitNova = 1, PrismCascade = 1 }, "Arcanist")
		local orbit =
			AbilityEffects.serverStats({ OrbitingOrb = 2, PrismaticBurst = 1 }, "Arcanist")
		t.equal(nova.upgrades.orbitingOrb, orbit.upgrades.orbitingOrb * evolutions.orbitNova.times)
		t.equal(
			nova.upgrades.prismaticBurst,
			orbit.upgrades.prismaticBurst * evolutions.prismCascade.times
		)
		local shower = AbilityEffects.serverStats({ MeteorShower = 1 }, "Arcanist")
		local fall = AbilityEffects.serverStats({ Starfall = 2 }, "Arcanist")
		t.isTrue(shower.upgrades.starfallEvery < fall.upgrades.starfallEvery)
		local melee = AbilityEffects.serverStats(
			{ MirrorGuard = 1, WarFrenzy = 1, Guillotine = 1, SoulReaper = 1 },
			"Warden"
		)
		t.equal(melee.melee.mirrorGuard, 1)
		t.equal(melee.melee.guillotine, 1)
		t.equal(melee.melee.warFrenzy, 1)
		t.equal(melee.melee.reapersHarvest, evolutions.soulReaper.haste)
		t.isTrue(melee.melee.parry >= 2 and melee.melee.riposte > 0)
		local mark = AbilityEffects.serverStats({ Assassinate = 1 }, "Assassin")
		t.equal(mark.melee.assassinate, 1)
		t.isTrue(mark.melee.backstab > 0 and mark.upgrades.deathMark > 0)
		local plain = AbilityEffects.serverStats({ PhantomBlades = 2 }, "Assassin")
		t.equal(
			assassin.upgrades.phantomBlades,
			plain.upgrades.phantomBlades * evolutions.bladeHalo.blades
		)
	end)
end
