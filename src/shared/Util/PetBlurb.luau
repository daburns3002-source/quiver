--!strict
--[[
	What a pet does, in words, read straight off `Config/PetCombat` (Codex's
	hatchery screen, 2026-10-29; owner, 2026-10-31: "codex made a good one a
	couple days ago that i want to use").

	The numbers are never written down twice: every sentence is formatted
	from the same spec the server fights with, so retuning a pet retunes
	what the hatchery says about it and the two can never drift. A pet with
	no combat spec says so rather than inventing a line.

	Pure, so `tests/PetBlurb.spec` pins it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bleed = require(ReplicatedStorage.Shared.Combat.Bleed)
local MudCoat = require(ReplicatedStorage.Shared.Util.MudCoat)
local PetCombat = require(ReplicatedStorage.Shared.Config.PetCombat)
local PetWake = require(ReplicatedStorage.Shared.Util.PetWake)
local Shelter = require(ReplicatedStorage.Shared.Util.Shelter)

local PetBlurb = {}

--[[ Said when a pet has no `Config/PetCombat` entry at all. ]]
PetBlurb.NONE = "This pet has no combat behaviour yet."

local function percent(n: number): string
	return string.format("%g%%", n)
end

--[[ `spec` as it hits: every damage number in it times every pet's
     `damageScale` (`Config/PetCombat`), so the card prints what the pet
     deals. A soak, a heal or a percentage is not damage and stays. ]]
local function hitting(spec: PetCombat.Spec): PetCombat.Spec
	local k = PetCombat.damageScale
	local out = table.clone(spec)
	if spec.damage then
		out.damage = spec.damage * k
	end
	if spec.bossDamage then
		out.bossDamage = spec.bossDamage * k
	end
	if spec.aura then
		local aura = table.clone(spec.aura)
		aura.damage *= k
		out.aura = aura
	end
	if spec.reflect then
		local reflect = table.clone(spec.reflect)
		reflect.damage *= k
		out.reflect = reflect
	end
	if spec.wake then
		local wake = table.clone(spec.wake)
		wake.damage *= k
		out.wake = wake
	end
	if spec.burn then
		local burn = table.clone(spec.burn)
		burn.rate *= k
		out.burn = burn
	end
	if spec.bleed then
		local bleed = table.clone(spec.bleed)
		bleed.rate *= k
		out.bleed = bleed
	end
	return out
end

--[[ The lines describing pet `key`, in the order they are shown: what it
     does on its clock first, then what it does to the enemy, then what it
     does for the player. Empty for a pet with no spec. ]]
function PetBlurb.lines(key: string): { string }
	local raw = PetCombat.pets[key]
	if not raw then
		return {}
	end
	local spec = hitting(raw)
	local out: { string } = {}
	local function add(line: string)
		table.insert(out, line)
	end

	if spec.guard then
		add("Shell Guard blocks the next hit you would take. The shell comes back each room.")
	end
	if spec.reflect then
		add(
			string.format(
				"Blocking bursts thorns for %g damage to every enemy within %g studs.",
				spec.reflect.damage,
				spec.reflect.radius
			)
		)
	end

	local aura = spec.aura
	if aura then
		add(
			string.format(
				"A ring of thorns turns around you, hitting everything within %g studs for %g damage every %g seconds.",
				aura.radius,
				aura.damage,
				aura.every
			)
		)
	end

	local damage = spec.damage
	if damage then
		local hits = spec.hits or 1
		local targets = spec.targets or 1
		if spec.beam then
			add(
				string.format(
					"Fires a piercing beam for %g damage every %g seconds, hitting everything along it.",
					damage,
					spec.every
				)
			)
		elseif spec.dash then
			add(
				string.format(
					"Dashes to up to %g enemies for %g damage each, %g seconds between attacks.",
					targets,
					damage,
					spec.every
				)
			)
		elseif hits > 1 and targets > 1 then
			--[[ A flurry on each of several enemies (the Abyss Jelly's
			     tentacles): the total has to count both or it reads as a
			     third of what it is. ]]
			add(
				string.format(
					"Hits up to %g enemies with %g strikes of %g damage each every %g seconds (%g in all if every one lands).",
					targets,
					hits,
					damage,
					spec.every,
					hits * damage * targets
				)
			)
		elseif hits > 1 then
			add(
				string.format(
					"Fires %g shots for %g damage each every %g seconds (%g in all if every one lands).",
					hits,
					damage,
					spec.every,
					hits * damage
				)
			)
		elseif targets > 1 then
			add(
				string.format(
					"Deals %g damage to up to %g enemies every %g seconds.",
					damage,
					targets,
					spec.every
				)
			)
		else
			add(string.format("Deals %g damage every %g seconds.", damage, spec.every))
		end
	end

	if spec.bossDamage then
		add(
			string.format(
				"Hits bosses for %g more, so %g a hit.",
				spec.bossDamage,
				(damage or 0) + spec.bossDamage
			)
		)
	end
	if spec.slow then
		add(
			string.format(
				"Slows what it hits by %s for %g seconds.",
				percent((1 - spec.slow.scale) * 100),
				spec.slow.duration
			)
		)
	end
	local hold = spec.root
	if hold then
		add(
			string.format(
				"Holds its target still for %g seconds.%s",
				hold.duration,
				if hold.boss > 0
					then string.format(" Even a boss, for %g.", hold.boss)
					else " Bosses cannot be held."
			)
		)
	end
	if spec.chain then
		add(
			string.format(
				"The hold jumps to %g more enemy beside it, which takes no damage.",
				spec.chain
			)
		)
	end
	if spec.burn then
		add(
			string.format(
				"Burns for %g a second over %g seconds.",
				spec.burn.rate,
				spec.burn.duration
			)
		)
	end
	local bleed = spec.bleed
	if bleed then
		add(
			string.format(
				"Every hit drives in a thorn, up to %g: %g a second each, so %g a second on a full stack. They lapse %g seconds after the last one.",
				bleed.stacks,
				bleed.rate,
				Bleed.rate(bleed, bleed.stacks),
				bleed.duration
			)
		)
	end
	if spec.mark then
		add(
			string.format(
				"Marks a target every %g seconds; it takes %s more damage for %g seconds.",
				spec.every,
				percent((spec.mark.scale - 1) * 100),
				spec.mark.duration
			)
		)
	end
	if spec.heal then
		add(
			string.format(
				"Lays a healing patch every %g seconds: %g HP a second for %g seconds to anyone standing in it.",
				spec.every,
				spec.heal.perSecond,
				spec.heal.duration
			)
		)
	end
	if spec.haste then
		add(
			string.format(
				"Every %g attacks, gives you %s attack speed for %g seconds.",
				spec.haste.every,
				percent(spec.haste.bonus * 100),
				spec.haste.duration
			)
		)
	end
	if spec.healPerHit then
		add(string.format("Heals you %g HP for every enemy it hits.", spec.healPerHit))
	end
	if spec.revive then
		add(
			string.format(
				"Once a run, saves you from a killing blow and brings you back on %s of your health.",
				percent(spec.revive * 100)
			)
		)
	end
	if spec.magnet then
		add("Pulls the room's XP crystals to you.")
	end
	--[[ Drowned Village (docs/PETS-DROWNED.md). Each says what it does
	     *not* do as well, because all four of these are easy to read as
	     something stronger than they are: a cut is not a shield, ink is
	     not a stun, foam on something standing still is nothing, and a
	     canopy adds no damage at all. ]]
	local shelter = spec.shelter
	if shelter then
		add(
			string.format(
				"Roof Huddle: every %g seconds it tucks in beside you for %g seconds, and you take %s less from everything. Hits still land -- nothing is blocked. About %s less damage over a fight.",
				spec.every,
				shelter.duration,
				percent(shelter.reduction * 100),
				percent(Shelter.averageCut(shelter, spec.every) * 100)
			)
		)
	end
	local payback = spec.payback
	if payback and spec.damage then
		add(
			string.format(
				"Payback Puff: it does nothing until you are hurt. Then it fires one spine for %g damage, %gx its usual, and no more often than every %g seconds.",
				spec.damage * payback.scale,
				payback.scale,
				spec.every
			)
		)
	end
	local blind = spec.blind
	if blind then
		add(
			string.format(
				"Ink Blink: every %g seconds it inks one enemy's face. For %g seconds it cannot pick a target more than %g studs away, so anything shooting from range stops. It still moves, and still swings up close. No damage, and bosses see through it.",
				spec.every,
				blind.duration,
				blind.range
			)
		)
	end
	local wake = spec.wake
	if wake then
		add(
			string.format(
				"Wake Chase: every %g seconds it splashes foam on one enemy for %g seconds. Every %g studs that enemy walks costs it %g, up to %g times -- %g in all if it keeps running. An enemy that stands still takes nothing.",
				spec.every,
				wake.duration,
				wake.perStud,
				wake.damage,
				wake.hits,
				PetWake.total(wake)
			)
		)
	end
	local accord = spec.accord
	if accord then
		add(
			string.format(
				"Deep Accord: every %g seconds it joins up to %g enemies under a canopy for %g seconds. Damage you deal to one is split evenly between them, so one shot chips them all. The canopy adds no damage of its own -- the total is exactly what you dealt.",
				spec.every,
				accord.targets,
				accord.duration
			)
		)
	end

	--[[ Bogheart Caverns (docs/PETS-BOGHEART.md, `Shared/Util/PetCrowd`). ]]
	if spec.farthest then
		add("Long Chirp: always goes for the enemy furthest away, not the nearest.")
	end
	local combo = spec.combo
	if combo then
		add(
			string.format(
				"Fourth Lick: every %s attack hits %gx as hard.",
				if combo.every == 4 then "fourth" else string.format("%gth", combo.every),
				combo.scale
			)
		)
	end
	local coat = spec.coat
	if coat then
		add(
			string.format(
				"Mud Plaster: every %g seconds it coats you in mud that soaks up %g damage in all, for up to %g seconds. Small hits vanish into it; a big one breaks through with whatever the mud cannot hold.",
				spec.every,
				coat.amount,
				coat.duration
			)
		)
		add(
			string.format(
				"Saves you up to %g damage a second over a long fight.",
				math.floor(MudCoat.perSecond(coat, spec.every) * 10 + 0.5) / 10
			)
		)
	end
	local burst = spec.burst
	if burst then
		add(
			string.format(
				"Glow Mote: the hit sticks to its target and bursts %g seconds later, on it and every enemy within %g studs of where it has walked.",
				burst.fuse,
				burst.radius
			)
		)
	end
	local crowd = spec.crowd
	if crowd then
		add(
			string.format(
				"Tremor Snap: %s harder for every other enemy within %g studs of its target, up to %s.",
				percent(crowd.per * 100),
				crowd.radius,
				percent(crowd.per * crowd.most * 100)
			)
		)
	end
	local cone = spec.cone
	if cone then
		add(
			string.format(
				"Spore Sneeze: hits everything in a %g-degree wedge, %g studs long, toward the nearest enemy.",
				cone.angle,
				spec.range
			)
		)
	end
	local flop = spec.flop
	if flop then
		add(
			string.format(
				"Little Belly Flop: lands on the biggest crowd in reach and hits everything within %g studs.",
				flop.radius
			)
		)
	end
	local split = spec.split
	if split and spec.damage then
		add(
			string.format(
				"Prism Split: as the bolt lands it breaks into %g shards of %g each, on the nearest other enemies within %g studs.",
				split.shards,
				spec.damage * split.share,
				split.radius
			)
		)
	end
	--[[ The Windswept Cliffs' (docs/WINDSWEPT-CLIFFS.md). ]]
	local interrupt = spec.interrupt
	if interrupt then
		add(
			string.format(
				"Alarm Whistle: an enemy winding up an attack has it cut short and takes %gx.",
				interrupt.scale
			)
		)
	end
	local aloft = spec.aloft
	if aloft then
		add(string.format("Pebble Drop: %gx on anything in the air.", aloft.scale))
	end
	--[[ The Drowned Village's last three (2026-12-06). ]]
	local fresh = spec.fresh
	if fresh then
		add(string.format("First Crack: %gx on an enemy nothing has hurt yet.", fresh.scale))
	end
	local decoy = spec.decoy
	if decoy then
		add(
			string.format(
				"False Quack: every %g seconds it quacks at the nearest enemy, which aims at an empty spot %g studs to your side for %g seconds. No damage, and bosses are not fooled.",
				spec.every,
				decoy.offset,
				decoy.duration
			)
		)
	end
	local hush = spec.hush
	if hush then
		add(
			string.format(
				"Quiet Toll: each enemy its notes find starts no ranged attack for %g seconds. It still walks and bites; bosses only take the hit.",
				hush
			)
		)
	end
	local wall = spec.wall
	if wall then
		add(
			string.format(
				"Wool Wall: every %g seconds, for %g seconds, enemy shots from the nearest enemy's side stop at the wool.",
				spec.every,
				wall.duration
			)
		)
	end
	if spec.lift then
		add(
			string.format(
				"Updraft: lifts each enemy it hits off its feet for %g seconds.",
				spec.lift
			)
		)
	end
	if spec.strongest and spec.fuse then
		add(
			string.format(
				"Little Thunder: marks the toughest enemy and strikes it %g seconds later.",
				spec.fuse
			)
		)
	end
	if spec.gust then
		add(
			string.format(
				"Tailwind: everything within %g studs is struck and blown back.",
				spec.range
			)
		)
	end
	--[[ Frostpeak Pass's (docs/FROSTPEAK-PASS.md). ]]
	local skip = spec.skip
	if skip then
		add(
			string.format(
				"Snowball Skip: skips on to %d more enemies, each blow %d%% of the last.",
				skip.count,
				math.floor(skip.share * 100 + 0.5)
			)
		)
	end
	local slick = spec.slick
	if slick then
		add(
			string.format(
				"Ice Slick: a slick for %g seconds. Enemies on it slip: they cannot turn or attack.",
				slick.duration
			)
		)
	end
	local footing = spec.footing
	if footing then
		add(
			string.format(
				"Packed Snow: every %g seconds, %g seconds of sure footing under you: no sliding, no being pushed, and chills wear off twice as fast.",
				spec.every,
				footing.duration
			)
		)
	end
	local ramp = spec.ramp
	if ramp then
		add(
			string.format("Tusk Jab: each jab on the same enemy hits harder, up to %gx.", ramp.most)
		)
	end
	if spec.vacuum then
		add(
			string.format(
				"Trunk Vacuum: pulls every enemy within %g studs of its target together.",
				spec.vacuum.radius
			)
		)
	end
	local expose = spec.expose
	if spec.lap and expose then
		add(
			string.format(
				"Snow Skid: skids a lap round its target, and your next hit on each enemy it struck does %d%% more.",
				math.floor((expose.scale - 1) * 100 + 0.5)
			)
		)
	end
	if spec.grow then
		add(
			string.format(
				"Little Avalanche: a snowball down a line, %d%% harder for each enemy it rolls over.",
				math.floor(spec.grow * 100 + 0.5)
			)
		)
	end
	if spec.sweep then
		add("Aurora Veil: a curtain of light sweeps the room and strikes every enemy in it.")
	end

	return out
end

--[[ The same, as one block of text for a detail card. ]]
function PetBlurb.text(key: string): string
	local lines = PetBlurb.lines(key)
	if #lines == 0 then
		return PetBlurb.NONE
	end
	return table.concat(lines, "\n\n")
end

return PetBlurb
