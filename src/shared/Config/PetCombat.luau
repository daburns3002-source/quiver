--!strict
--[[
	What each pet does in a run (docs/PETS-FOREST.md, Attacks), keyed by its
	`Config/PetModels` name. `Combat/PetCombat` runs it on the server; the
	look (the Attack clip and its pieces, `Config/PetAttacks`) plays on the
	clients in step with it.

	For scale, the player's arrow does 100 and the area 1 enemies have 150 to
	1,200 health; the player has 225.

	**The damage climbs with rarity, and `tests/PetPower.spec` holds it
	there.** It had quietly inverted: in both eggs the Epic was the hardest
	hitter, the Mythic did less than the Common and the Rare about a third of
	it (`docs/BALANCE-REPORT.md`, 2026-11-01; owner, 2026-11-02, asked for the
	pet rarity ladder first). What hid it is that no two of these pets are
	described in the same terms, so `Util/PetPower` puts them all on one
	number — damage a second against a full room — and these are the
	bands each rarity is aimed at:

		          area 1   area 2   area 3   area 4
		Common        16       18       20       22
		Rare          24       27       30       33
		Epic          34       38       43       47
		Legendary     44       50       55       61
		Mythic        56       64       70       77

	Area 2's are area 1's times `WeaponStats.areaScale[2]` (1.125), area
	3's times 1.25 and area 4's times 1.375, the same step a weapon of that
	area takes, because a pet has to keep up with that area's health the
	same way.

	Uncommon has no band: both eggs' Uncommon is a guard, which trades its
	damage for blocking a hit outright, and the Drowned Village's is a
	shelter. A pet that does no damage at all is off this scale rather than
	at the bottom of it, and so are the holds, heals, revives, hastes, marks,
	blinds and canopies the rest carry on top — which is why a pet can
	sit a little under its band and still be the right pick.

	A benched pet is held to its old egg's bands too, so putting its `egg`
	field back cannot re-invert the ladder.

	Which pet a player has is their `Pet` attribute. Until Phase 6 brings
	eggs and equipping, only the Studio sandbox sets it.

	A pet looks for enemies within `range` studs of its owner (60 covers a
	room; the Fern Frog's tongue is short), nearest first, every `every` seconds; with none in range it waits (a support
	pet's heal or pull goes off regardless). A guard is not on the clock:
	see `guard`.
]]

local Bleed = require(script.Parent.Parent.Combat.Bleed)
local DeepAccord = require(script.Parent.Parent.Util.DeepAccord)
local MudCoat = require(script.Parent.Parent.Util.MudCoat)
local PetCrowd = require(script.Parent.Parent.Util.PetCrowd)
local PetDash = require(script.Parent.Parent.Util.PetDash)
local PetWake = require(script.Parent.Parent.Util.PetWake)
local RootHold = require(script.Parent.Parent.Util.RootHold)
local Shelter = require(script.Parent.Parent.Util.Shelter)

export type Spec = {
	--[[ Seconds between attacks, and studs from the owner it reaches. ]]
	every: number,
	range: number,
	--[[ Damage a hit, how many hits land on each target, and how many
	     enemies it hits, nearest first. ]]
	damage: number?,
	hits: number?,
	targets: number?,
	--[[ Instead of `targets`: every enemy in a line this many studs wide
	     from the owner toward the nearest one, out to `range`. ]]
	beam: number?,
	--[[ Extra damage against a boss (the Slime Prince's crown shockwave). ]]
	bossDamage: number?,
	--[[ A hit enemy moves at `scale` of its speed for `duration` seconds. ]]
	slow: { scale: number, duration: number }?,
	--[[ A hit enemy is held where it stands for `duration` seconds (a boss
	     for `boss`): no walking, lunging, diving or sliding with a shove,
	     though it still attacks from there (`Shared/Util/RootHold`). ]]
	root: RootHold.Root?,
	--[[ A hit enemy burns at `rate` damage a second for `duration` (stacks
	     with Blaze the way two burns do: the stronger rate wins). ]]
	burn: { rate: number, duration: number }?,
	--[[ A hit enemy carries another thorn, and bleeds the harder for every
	     one it holds (the Bramble Wilf's Thorn Bite; `Shared/Combat/Bleed`).
	     Unlike `burn` these do sum, so the pet pays for staying on one
	     target. ]]
	bleed: Bleed.Bleed?,
	--[[ The nearest enemy takes `scale` times the damage for `duration`. ]]
	mark: { scale: number, duration: number }?,
	--[[ Health back to the owner per enemy hit. ]]
	healPerHit: number?,
	--[[ A patch under the owner healing `perSecond` while they stand within
	     `radius` of it, for `duration` seconds. ]]
	heal: { perSecond: number, duration: number, radius: number }?,
	--[[ Once a room: as each room or wave begins (and as the pet joins) its
	     shell is up, and it blocks the owner's next hit. The pet plays its
	     Attack, flying in front of the owner, when it blocks, not on a clock:
	     `every` is not used. ]]
	guard: boolean?,
	--[[ A guard that answers: as the shell blocks, thorns burst from the
	     owner for `damage` to every enemy within `radius` studs (the Thistle
	     Mole's Thorn Shell, owner 2026-10-31). Needs `guard`; it is the only
	     damage such a pet does, and it does it on the hit it blocks rather
	     than on a clock. ]]
	reflect: { damage: number, radius: number }?,
	--[[ Enemies beside the first target that take everything the attack
	     does except its damage — the hold, the slow, the bleed (the Briar
	     Beetle's Chain Snare). Counted on top of `targets`. ]]
	chain: number?,
	--[[ A ring that turns round the owner for `duration` seconds, hurting
	     every enemy within `radius` of them for `damage` every `every`
	     seconds (Thornwake's Wake). Raised afresh on the pet's own clock, so
	     it still plays an Attack; `damage` on the spec itself is not used. ]]
	aura: { damage: number, radius: number, every: number, duration: number }?,
	--[[ Pulls every XP crystal in the room to the owner. ]]
	magnet: boolean?,
	--[[ Every `every`th attack, the owner attacks `bonus` faster for
	     `duration` seconds (the Ember Wilf's howl). ]]
	haste: { bonus: number, duration: number, every: number }?,
	--[[ Once a run, a killing blow leaves the owner at this share of their
	     max health instead (the Glimmerhorn). ]]
	revive: number?,
	--[[ The pet runs to each target and strikes as it lands, then runs back
	     (the Glade Fox's Leaf Dash; `Shared/Util/PetDash`). ]]
	dash: PetDash.Dash?,
	--[[ Drowned Village (docs/PETS-DROWNED.md). Five behaviours that are
	     each a first for the game, which is why each one's rule is its own
	     pure module rather than a number read in the damage path. ]]
	--[[ The owner takes less from everything for a while (the Slate
	     Turtle's Roof Huddle; `Shared/Util/Shelter`). A cut, not a wall:
	     hits still land, nothing is blocked and nobody is untouchable. ]]
	shelter: Shelter.Shelter?,
	--[[ A pet that answers the owner being hurt rather than a clock (the
	     Buoy Puffer's Payback Puff): it arms when its owner takes damage
	     and its next attack, at most one every `every`, hits for `scale`
	     times what it otherwise would. With no damage taken it does
	     nothing at all. ]]
	payback: { scale: number }?,
	--[[ A hit enemy cannot pick a target further than `range` studs away
	     for `duration` seconds (the Inkpot's Ink Blink): it still walks,
	     and still attacks whatever comes close. No slow and no damage. ]]
	blind: { duration: number, range: number }?,
	--[[ Foam on one enemy that bites it for walking (the Tide Wilf's Wake
	     Chase; `Shared/Util/PetWake`). An enemy that stands still takes
	     nothing from it. ]]
	wake: PetWake.Wake?,
	--[[ A canopy joining a few enemies, which share out what any of them
	     takes (the Abyss Jelly's Deep Accord; `Shared/Util/DeepAccord`).
	     It never multiplies damage: the total is what the player dealt. ]]
	accord: DeepAccord.Accord?,
	--[[ Bogheart Caverns (docs/PETS-BOGHEART.md). The crowded area, so
	     most of these read the room as a crowd; every rule is in
	     `Shared/Util/PetCrowd` (or `Shared/Util/MudCoat`). ]]
	--[[ Picks the furthest enemy in reach instead of the nearest (the Cave
	     Cricket's Long Chirp). ]]
	farthest: boolean?,
	--[[ Every `every`th attack hits `scale` times as hard (the Lichen
	     Gecko's Fourth Lick). ]]
	combo: PetCrowd.Combo?,
	--[[ A pool of mud on the owner that soaks `amount` damage in all, for
	     at most `duration` seconds (the Bog Beaver's Mud Plaster). ]]
	coat: MudCoat.Coat?,
	--[[ The hit lands `fuse` seconds late, on the target and everything
	     near it then (the Lanternfin's Glow Mote). ]]
	burst: PetCrowd.Burst?,
	--[[ A bite that grows with the crowd round its target (the Olm's
	     Tremor Snap). ]]
	crowd: PetCrowd.Crowd?,
	--[[ Everything in a wedge toward the nearest enemy, out to `range`
	     (the Glowcap Wilf's Spore Sneeze). ]]
	cone: PetCrowd.Cone?,
	--[[ Lands on the biggest crowd in reach and hits all of it (the
	     Gulpling's Little Belly Flop). ]]
	flop: PetCrowd.Flop?,
	--[[ The bolt breaks into shards on the enemies beside its target (the
	     Prism Leviathan's Prism Split). ]]
	split: PetCrowd.Split?,
	--[[ The Windswept Cliffs' (docs/WINDSWEPT-CLIFFS.md, "The pets"). ]]
	--[[ The Whistle Marmot's Alarm Whistle: an enemy winding up an attack
	     has it cut short and takes `scale` times the blow. Bosses are not
	     cut short. ]]
	interrupt: { scale: number }?,
	--[[ The Drowned Village's last three (2026-12-06, docs/PETS-DROWNED.md).
	     The Dock Otter's First Crack: `scale` times on an enemy still at
	     full health, so its pebble opens a fight. ]]
	fresh: { scale: number }?,
	--[[ The Reed Duck's False Quack: the enemy it quacks at takes a spot
	     `offset` studs to its owner's side for its target for `duration`
	     seconds (`EnemyManager.decoy`): it walks there, and its shots and
	     throws land there. Bosses are never fooled. ]]
	decoy: { duration: number, offset: number }?,
	--[[ The Toll Prince's Quiet Toll: each enemy its note hits begins no
	     ranged attack for this many seconds (`EnemyManager.hush`); a boss
	     takes the note as a plain hit. ]]
	hush: number?,
	--[[ The Cliff Puffin's Pebble Drop: `scale` times on an enemy in the
	     air (a flyer, or one still sliding from a knockback). ]]
	aloft: { scale: number }?,
	--[[ The Woolly Alpaca's Wool Wall: for `duration` seconds every enemy
	     shot coming at its owner from the side of the nearest enemy, within
	     `angle` degrees, is stopped. No damage of its own. ]]
	wall: { duration: number, angle: number }?,
	--[[ The Gale Glider's Updraft: each enemy it hits is lifted off its
	     feet for this many seconds (no moving, no attacking). Bosses stand. ]]
	lift: number?,
	--[[ A line attack (`beam`) runs on this many studs past the nearest
	     enemy, rather than out to `range`. ]]
	past: number?,
	--[[ The Rocling's Little Thunder: the enemy with the most health is the
	     target, and the bolt lands `fuse` seconds after it is marked. ]]
	strongest: boolean?,
	fuse: number?,
	--[[ The Zephyr Whale's Tailwind: every enemy within `range` of its
	     owner is struck and blown back, `push` times its own knockback. ]]
	gust: { push: number }?,
	--[[ Frostpeak Pass's (docs/FROSTPEAK-PASS.md, "The pets"). ]]
	--[[ The Snow Stoat's Snowball Skip: from its target the snowball skips
	     on to `count` more, each within `reach` studs of the one before,
	     each blow `share` of the last. ]]
	skip: { count: number, share: number, reach: number }?,
	--[[ The Floe Pup's Ice Slick: a slick `radius` studs round its target
	     for `duration` seconds. Every enemy on it as it lands is hit; one
	     that stands on it while it lasts slips, carried on the way it was
	     facing, unable to turn or attack. Bosses do not slip. ]]
	slick: { radius: number, duration: number }?,
	--[[ Snowbud's Packed Snow: a patch `radius` studs round its owner for
	     `duration` seconds. Standing on it they do not slide on ice, are
	     not pushed or pulled by anything, and a chill wears off twice as
	     fast. No damage of its own. ]]
	footing: { radius: number, duration: number }?,
	--[[ The Tuskling's Tusk Jab: each jab on the same enemy as the last
	     hits `step` harder, up to `most` times the blow, until it changes
	     target. ]]
	ramp: { step: number, most: number }?,
	--[[ The Mini Mammoth's Trunk Vacuum: every enemy within `radius` studs
	     of its target is pulled onto the target's spot and hit. Bosses are
	     hit, not moved. ]]
	vacuum: { radius: number }?,
	--[[ The Frost Wilf's Snow Skid: a lap round its target that hits it
	     and everything within `radius` studs of it. ]]
	lap: { radius: number }?,
	--[[ What the Snow Skid leaves on each: its owner's next hit on it,
	     inside `duration` seconds, does `scale` times its damage. One hit,
	     then it is gone (a mark lasts its whole time, on every blow). ]]
	expose: { scale: number, duration: number }?,
	--[[ The Rimeling's Little Avalanche: along its line (`beam`) each enemy
	     after the first is hit this much harder again than the one before
	     it: the snowball grows as it rolls. ]]
	grow: number?,
	--[[ The Aurora Drake's Aurora Veil: every enemy within `range`, which
	     is the whole room. ]]
	sweep: boolean?,
}

local PetCombat: { damageScale: number, health: { [string]: number }, pets: { [string]: Spec } } = {
	--[[ The max health each pet in a slot adds to its owner, by rarity, as
	     a share (owner, 2026-12-04: "pets should give hp also"), times its
	     merge tier (`Util/MergeRules.petScale`, S is 2.16x): a Common at C
	     is +4%, a Mythic at S about +35% (`Util/PowerBoosts`). Starting
	     numbers. ]]
	health = {
		Common = 0.04,
		Uncommon = 0.06,
		Rare = 0.08,
		Epic = 0.10,
		Legendary = 0.13,
		Mythic = 0.16,
	},
	--[[ Every pet's damage, all of it, times this: its blows, burns,
	     bleeds and wake (`Combat/PetCombat`), what `Util/PetPower` credits
	     it with, and the numbers its card prints (`Util/PetBlurb`). The
	     numbers below stay as they were tuned against each other. Raised
	     from 1 (owner, 2026-11-13, approving balance review item 3): a
	     Common pet was 11% of the starting bow and a Mythic 37%, and the
	     run's cards grow the bow and never a pet, so late in a level a pet
	     was a few percent of the damage. ]]
	damageScale = 1.5,
	pets = {
		-- Slime Glob: a blob that slows
		Mosslet = { every = 2, range = 60, damage = 32, slow = { scale = 0.5, duration = 1.5 } },
		-- Acorn Flick: a burst of three pellets
		Babacorn = { every = 2.5, range = 60, damage = 14, hits = 3 },
		-- Tongue Snap: short and hard
		FernFrog = { every = 3, range = 14, damage = 48 },
		-- Spore Patch: a healing ring
		ToadstoolTot = { every = 20, range = 0, heal = { perSecond = 6, duration = 3, radius = 6 } },
		-- Shell Guard: blocks one hit a room
		MossbackSnail = { every = 0, range = 0, guard = true },
		-- Lantern Lure: pulls the crystals in, marks one enemy
		FireflyBun = { every = 6, range = 60, magnet = true, mark = { scale = 1.25, duration = 4 } },
		-- Root Snare: holds one enemy still (owner, 2026-10-26: "stumpy needs to
		-- hold enemies in place"). Held under half the time, so a room still
		-- has to be fought; bosses are not held: their moves are timelines
		Stumpy = { every = 4, range = 60, damage = 96, root = { duration = 1.75, boss = 0 } },
		-- Leaf Dash: slashes up to three
		GladeFox = {
			every = 3,
			range = 60,
			damage = 34,
			targets = 3,
			-- runs to each one (owner, 2026-10-25), timed to its Attack clip's
			-- own lunge: out at 0.17 s, landed at 0.37, back from 0.57 to 0.8
			dash = {
				speed = 70,
				windup = 0.17,
				slash = 0.2,
				shortest = 0.2,
				longest = 0.55,
				radius = 0.8,
				gap = 0.3,
				reach = 2,
				clip = {
					name = "Attack",
					root = "Rig",
					out = 0.167,
					hit = 0.367,
					back = 0.567,
					home = 0.8,
				},
			},
		},
		-- Feather Volley: homing feathers over walls and cover
		Hootmoss = { every = 3, range = 80, damage = 26, targets = 4 },
		-- Royal Court: two mini slimes, a crown shockwave against bosses
		SlimePrince = { every = 4, range = 60, damage = 88, targets = 2, bossDamage = 140 },
		-- Ember Bite: fire bolts that burn, and a howl that speeds attacks
		EmberWilfPet = {
			every = 3,
			range = 60,
			damage = 60,
			burn = { rate = 24, duration = 3 },
			haste = { bonus = 0.25, duration = 3, every = 3 },
		},
		-- Prism Beam: pierces a line, heals per hit, revives once a run
		Glimmerhorn = {
			every = 4,
			range = 60,
			damage = 112,
			beam = 3,
			healPerHit = 4,
			revive = 0.5,
		},

		--[[ Thornwood (area 2). Each one is its Mossy Glade counterpart's
		     trick at this area's strength: damage is the forest pet's times
		     `WeaponStats.areaScale[2]` (1.125), rounded, because area 2's
		     enemies carry 0.9 health against area 1's 0.8 and a pet has to
		     keep up the same way a weapon does.

		     The six Commons and the two Epics keep the forest's shapes on
		     purpose — a ram, a volley, a slow, a patch, a swipe, a dart
		     flight — so a player who learned one area knows the other.

		     The other six do not. The owner read them back as reskins
		     (2026-10-31) and each was given something the Mossy Glade has
		     no answer to: a guard that hits back, a hold that jumps, a bite
		     that feeds, thorns that stack, a cage that holds a boss, and a
		     ring instead of a beam. Those are the Thornwood egg's reason to
		     exist once a player owns the forest's eight. ]]

		-- Bark Charge: a short, hard ram
		BarkHoglet = { every = 3, range = 16, damage = 54 },
		-- Burr Toss: three burrs off its back
		Burrball = { every = 2.5, range = 60, damage = 14, hits = 3 },
		-- Spore Puff: a cloud that slows
		Budbulb = { every = 2, range = 60, damage = 36, slow = { scale = 0.5, duration = 1.5 } },
		-- Berry Cache: a patch that feeds whoever stands in it
		BerryMouse = { every = 18, range = 0, heal = { perSecond = 7, duration = 3, radius = 6 } },
		--[[ Thorn Shell: blocks one hit a room, and the block answers --
		     thorns burst off the shell into everything close. The Snail's
		     shell only ever absorbed (owner, 2026-10-31). ]]
		ThistleMole = {
			every = 0,
			range = 0,
			guard = true,
			reflect = { damage = 50, radius = 10 },
		},
		--[[ Chain Snare: the hold jumps from the enemy it hits to the one
		     beside it, so a pair is pinned instead of Stumpy's one (owner,
		     2026-10-31). Only the first takes the damage. ]]
		BriarBeetle = {
			every = 4,
			range = 60,
			damage = 108,
			root = { duration = 1.75, boss = 0 },
			chain = 1,
		},
		--[[ Blood Berry: it drinks. Nothing else in the Thornwood egg feeds
		     its owner on a hit, where the mark it used to carry was the
		     Firefly Bun's (owner, 2026-10-31). Bites far more often than the
		     mark did, since a mark lasts and a bite does not.

		     A Common since the owner moved it there, so the drain is a
		     trickle rather than a sustain: 1 a bite, 0.4 a second, against
		     the 2 it drank as a Rare. The bite itself is the egg's Common
		     band, as the Bark Hoglet's is: it was a third of that before,
		     on the reasoning that feeding its owner at all paid for the
		     difference, which is not a reason for a Common to be the egg's
		     weakest pet by a factor of three. ]]
		BerryBat = { every = 2.5, range = 70, damage = 45, healPerHit = 1 },
		-- Bramble Swipe: one blow across three
		BrambleBear = { every = 3, range = 60, damage = 38, targets = 3 },
		-- Thorn Darts: four that follow
		BriarLynx = { every = 3, range = 80, damage = 29, targets = 4 },
		--[[ Thorn Bite: thorns that stack, so the damage grows the longer
		     its owner stays on one enemy, and a howl that speeds attacks.
		     The Ember Wilf's burn paid the same on every hit; this one has
		     to be earned (owner, 2026-10-31). Nine seconds on one target for
		     a full stack, which only a boss or a brute lives to see.

		     The bleed carries it: 20 a second from the bites and up to 45
		     more from the thorns, which averages out to the Legendary band
		     over the ramp rather than only reaching it on a full stack. ]]
		BrambleWilf = {
			every = 3,
			range = 60,
			damage = 60,
			bleed = { rate = 15, stacks = 3, duration = 7 },
			haste = { bonus = 0.25, duration = 3, every = 3 },
		},
		--[[ Briar Cage: two spirits, and a cage that holds even a boss --
		     the one thing no other pet, weapon or card in the game can do
		     (owner, 2026-10-31). The Slime Prince's extra boss damage is
		     gone: she answers a boss by stopping it, not by hitting it
		     harder.

		     A caged boss stands between its moves rather than mid-move
		     (`Enemies/EnemyManager`), so the cage is a window, not a stun
		     lock: 1.25 of every 5 seconds. ]]
		ThornPrincess = {
			every = 5,
			range = 60,
			damage = 125,
			targets = 2,
			root = { duration = 1.5, boss = 1.25 },
		},
		--[[ The Wake: a ring of thorns turning round its owner that shreds
		     whatever comes near, raised afresh every few seconds so the pet
		     still plays its Attack. The Glimmerhorn's beam, its heal on hit
		     and the whole shape of it are gone (owner, 2026-10-31); the
		     revive stays, because that is a Mythic's promise.

		     `range` is the ring, so the pet only raises it with something
		     near enough to catch. It asks its owner to stand in the fight to
		     earn 32 a second an enemy, where the beam was safe at 60 studs.
		     No heal on hit: a ring over four enemies would never stop
		     healing. ]]
		Thornwake = {
			every = 3,
			range = 12,
			aura = { damage = 24, radius = 12, every = 0.75, duration = 3 },
			revive = 0.5,
		},

		--[[ Drowned Village (docs/PETS-DROWNED.md). PLACEHOLDER NUMBERS, as
		     everything here is, until the owner plays them. Area 3's enemies
		     are not built, so these are aimed at Thornwood's: the Bramble
		     Boar at 900 health hitting for 70.

		     Three of the five do no damage of their own at all. That is on
		     purpose and it is what makes this egg read differently from the
		     first two -- the glade is a pool of little damage dealers, and
		     the village answers with a pet that makes you harder to kill,
		     one that makes an archer useless up close, and one that makes
		     the whole room fall together. ]]
		--[[ Roof Huddle: it tucks in beside you and everything hurts less
		     for a moment. 3 s in every 14 is a fifth off for 21% of a
		     fight, which is worth about a tenth of the player's health
		     against area 2's rooms -- a real defensive pick without being
		     the Snail's flat "one hit did not happen". ]]
		SlateTurtle = {
			every = 14,
			range = 0,
			shelter = { reduction = 0.2, duration = 3 },
		},
		--[[ Payback Puff: nothing at all until its owner is hurt, then one
		     blunt spine at triple weight. Three times a Rare's ordinary 80
		     is 240, about a quarter of a Bramble Boar, and only ever once
		     every 8 s however often the player is hit -- a pet that
		     rewards taking a hit must not reward standing in a fire. ]]
		BuoyPuffer = {
			every = 8,
			range = 60,
			damage = 80,
			payback = { scale = 3 },
		},
		--[[ Ink Blink: ink in one enemy's face. For 3 s it cannot pick a
		     target more than 6 studs off, so a Spitter or a Burr Thistle
		     holding its distance simply stops firing; a melee enemy on top
		     of you is unaffected, which is the trade. No slow, no damage,
		     and a boss ignores it (`Combat/PetCombat`). ]]
		Inkpot = {
			every = 11,
			range = 60,
			blind = { duration = 3, range = 6 },
		},
		--[[ Wake Chase: foam that bites whatever wears it for moving. Four
		     splashes of 138 is 552 against something that runs the whole 3 s
		     and nothing against something that stands -- so it is worth
		     most against exactly the enemies a Legendary should answer,
		     the chargers and the lungers. ]]
		TideWilf = {
			every = 10,
			range = 60,
			wake = { damage = 138, perStud = 3, hits = 4, duration = 3 },
		},
		--[[ Deep Accord, and a curtain of stinging tentacles (owner,
		     2026-11-02: "do ... the mythic jellyfish attacks").

		     The canopy is unchanged and still adds no damage of its own --
		     a blow on a linked enemy is split, never copied
		     (`Shared/Util/DeepAccord`) -- and it is still what makes a room
		     fall together instead of one enemy at a time. But a Mythic that
		     deals nothing is the rarest pull in its egg and the weakest on
		     the one scale the game has (`Shared/Util/PetPower`;
		     `docs/BALANCE-REPORT.md`), which is what this fixes.

		     The sting lands on the same three the canopy goes over, on the
		     same 16 s clock: a flurry of three tentacle bites of 125 on
		     each. A pet's own blow is never shared out, only the player's
		     is (`Shared/Util/DeepAccord`), so all nine land in full. That
		     is 125 x 3 x 3 / 16 = 70.3 a second against a room on
		     `Shared/Util/PetPower`'s reckoning, which is area 3's Mythic
		     band of 70.

		     A ring round its owner would have read better for a jellyfish,
		     and it cannot have one: an `aura` must be drawn for as long as
		     it turns (`tests/PetAttacks.spec`), and the Abyss Jelly is a
		     single static Tripo mesh with no clips for the preview to play
		     and no `Config/PetAttacks` pieces of its own. That is the same
		     thing holding the other four Drowned pets' attacks back, and it
		     wants a rigged model, not a number. ]]
		AbyssJelly = {
			every = 16,
			range = 60,
			damage = 125,
			hits = 3,
			targets = 3,
			accord = { targets = 3, duration = 4 },
		},
		--[[ The egg's last three, on their Claude Design models (2026-12-06).
		     First Crack: a flat pebble clapped at one enemy every 4 s, twice
		     as hard on one nothing has touched yet. 80 / 4 is 20 a second,
		     30 with `damageScale`: area 3's Common band, before the
		     opener's bonus. ]]
		DockOtter = {
			every = 4,
			range = 60,
			damage = 80,
			fresh = { scale = 2 },
		},
		--[[ False Quack: every 9 s it quacks at the nearest enemy, which
		     for 2.5 s takes a spot 7 studs to its owner's side for its
		     target -- its shots and throws land on an empty puddle. No
		     damage of its own, like the Slate Turtle. ]]
		ReedDuck = {
			every = 9,
			range = 40,
			decoy = { duration = 2.5, offset = 7 },
		},
		--[[ Quiet Toll: every 12 s it rings its bell and three notes go
		     out; each enemy one finds is hit for 220 and begins no ranged
		     attack for 2 s. 220 x 3 / 12 is 55 a second, 82.5 with
		     `damageScale`: area 3's Legendary band. ]]
		TollPrince = {
			every = 12,
			range = 60,
			damage = 220,
			targets = 3,
			hush = 2,
		},

		--[[ Bogheart Caverns (docs/PETS-BOGHEART.md, Attacks). PLACEHOLDER
		     NUMBERS until the owner plays them; area 4's enemies are not
		     built. Each sits on area 4's band (1.375x area 1's) by
		     `Shared/Util/PetPower`'s reckoning, where a crowd, a sneeze, a
		     flop, a burst or a split is credited with two enemies -- what
		     a room tends to put in front of a player at once.

		     Bogheart leans crowded (docs/ENEMIES-AND-ARENAS.md), so five of
		     the eight answer a pack rather than one enemy. None of them
		     repeats an attack from areas 1-3. ]]
		--[[ Long Chirp: the enemy furthest off, the one the player is least
		     likely to be dealing with. 55 every 2.5 s is 22 a second. ]]
		CaveCricket = { every = 2.5, range = 60, damage = 55, farthest = true },
		--[[ Fourth Lick: short nips, every fourth one triple. Short reach,
		     so it skitters in close. 30 x 1.5 / 2 is 22.5 a second. ]]
		LichenGecko = { every = 2, range = 16, damage = 30, combo = { every = 4, scale = 3 } },
		--[[ Mud Plaster: the egg's shelter. Soaks 60 in all over at most 6
		     s, every 15 s -- small hits vanish, a big one breaks through.
		     No damage of its own. ]]
		BogBeaver = { every = 15, range = 0, coat = { amount = 60, duration = 6 } },
		--[[ Glow Mote: the light sticks to the nearest enemy and bursts 1.5
		     s later on it and all within 6 studs of where it has walked.
		     66 x 2 / 4 is 33 a second. ]]
		Lanternfin = { every = 4, range = 60, damage = 66, burst = { radius = 6, fuse = 1.5 } },
		--[[ Tremor Snap: blind, it feels the crowd's footsteps. A quarter
		     harder for each other enemy within 8 studs of its target, up to
		     double. 94 x 1.5 / 3 is 47 a second. ]]
		Olm = { every = 3, range = 60, damage = 94, crowd = { radius = 8, per = 0.25, most = 4 } },
		--[[ Spore Sneeze (docs/PETS-WILFS.md, #4): a 60-degree wedge of
		     spores, 16 studs long, toward the nearest enemy. Everything in
		     it is hit. 121 x 2 / 4 is 60.5 a second. ]]
		GlowcapWilf = { every = 4, range = 16, damage = 121, cone = { angle = 60 } },
		--[[ Little Belly Flop: Grandmother Gulp's leap, small. Lands on
		     the enemy with the most others round it and hits everything
		     within 7 studs. 151 x 2 / 5 is 60.4 a second. ]]
		Gulpling = { every = 5, range = 60, damage = 151, flop = { radius = 7 } },
		--[[ Prism Split: a crystal bolt that breaks as it lands into three
		     shards, each at half weight, on the three nearest others within
		     12 studs. 116 x 2 / 3 is 77.3 a second. ]]
		PrismLeviathan = {
			every = 3,
			range = 60,
			damage = 116,
			split = { shards = 3, share = 0.5, radius = 12 },
		},
		--[[ The Windswept Cliffs (docs/WINDSWEPT-CLIFFS.md, 2026-11-26), on
		     area 5's bands (1.5x area 1's: Common 24, Rare 36, Epic 51,
		     Legendary 66, Mythic 84 a second; `Util/PetPower`). PLACEHOLDER
		     NUMBERS until the owner plays them. The area is about where a hit
		     leaves you, so most of these are about position too. ]]
		-- Alarm Whistle: an enemy winding up is cut short and takes double. 72 / 3 is 24.
		WhistleMarmot = { every = 3, range = 60, damage = 72, interrupt = { scale = 2 } },
		-- Pebble Drop: double on anything in the air. 60 / 2.5 is 24.
		CliffPuffin = { every = 2.5, range = 60, damage = 60, aloft = { scale = 2 } },
		--[[ Wool Wall: the egg's shelter, a wall this time: shots from the
		     nearest enemy's side stop at the wool for 3 s every 12. ]]
		WoollyAlpaca = { every = 12, range = 60, wall = { duration = 3, angle = 120 } },
		--[[ Updraft: glides through the line toward the nearest and 10
		     studs on, lifting each it passes. Credited two on the line:
		     72 x 2 / 4 is 36. ]]
		GaleGlider = { every = 4, range = 40, damage = 72, beam = 3, past = 10, lift = 0.6 },
		-- Flag Spin: three flags out to the three nearest within 14. 52 x 3 / 3 is 52.
		FlagtailPanda = { every = 3, range = 14, damage = 52, targets = 3 },
		--[[ Glide (docs/PETS-WILFS.md #5): through the first three on a line
		     toward the nearest. Credited two: 132 x 2 / 4 is 66. ]]
		GaleWilf = { every = 4, range = 40, damage = 132, beam = 4, targets = 3 },
		--[[ Little Thunder (heir to the Tempest Roc's storm): the enemy with
		     the most health is marked, and struck 0.6 s later. 330 / 5 is 66. ]]
		Rocling = { every = 5, range = 60, damage = 330, strongest = true, fuse = 0.6 },
		--[[ Tailwind: everything within 12 of its owner struck and blown
		     back. Credited two: 126 x 2 / 3 is 84. ]]
		ZephyrWhale = { every = 3, range = 12, damage = 126, gust = { push = 2 } },

		--[[ Frostpeak Pass (docs/FROSTPEAK-PASS.md, 2026-11-28), on area 6's
		     bands (1.625x area 1's: Common 26, Rare 39, Epic 55, Legendary
		     72, Mythic 91 a second; `Util/PetPower`). PLACEHOLDER NUMBERS
		     until the owner plays them. The area is about footing, so the
		     pets turn it on the enemies: they are the ones who slip. ]]
		--[[ Snowball Skip: 45, then half, then half again, on up to three.
		     45 x 1.75 / 3 is 26. ]]
		SnowStoat = {
			every = 3,
			range = 60,
			damage = 45,
			skip = { count = 2, share = 0.5, reach = 8 },
		},
		--[[ Ice Slick: everything on the slick as it lands, and for three
		     seconds whoever steps on it slips. Credited two: 52 x 2 / 4 is
		     26. ]]
		FloePup = { every = 4, range = 60, damage = 52, slick = { radius = 5, duration = 3 } },
		--[[ Packed Snow: the egg's footing pet. No sliding, no being pushed
		     or pulled, and half the chill, for 4 s every 10. ]]
		Snowbud = { every = 10, range = 0, footing = { radius = 6, duration = 4 } },
		--[[ Tusk Jab: an eighth harder each jab on the same enemy, up to
		     half as much again. Credited at the middle of that: 62 x 1.25
		     / 2 is 39. ]]
		Tuskling = { every = 2, range = 60, damage = 62, ramp = { step = 0.125, most = 1.5 } },
		--[[ Trunk Vacuum: everything within 10 of the nearest pulled onto
		     it and hit. Credited two: 138 x 2 / 5 is 55. ]]
		MiniMammoth = { every = 5, range = 60, damage = 138, vacuum = { radius = 10 } },
		--[[ Snow Skid (docs/PETS-WILFS.md #6): a lap round the nearest, and
		     its owner's next hit on each does 30% more. Credited two: 143 x
		     2 / 4 is 72. ]]
		FrostWilf = {
			every = 4,
			range = 60,
			damage = 143,
			lap = { radius = 4 },
			expose = { scale = 1.3, duration = 4 },
		},
		--[[ Little Avalanche (heir to Rimeheart's Snowball Roll): down a
		     line to the wall, 30% harder for each enemy it has rolled over.
		     Credited two: 156 x 2.3 / 5 is 72. ]]
		Rimeling = { every = 5, range = 60, damage = 156, beam = 4, grow = 0.3 },
		--[[ Aurora Veil: every enemy in the room. Credited two: 182 x 2 / 4
		     is 91. ]]
		AuroraDrake = { every = 4, range = 90, damage = 182, sweep = true },
	},
}

return table.freeze(PetCombat)
