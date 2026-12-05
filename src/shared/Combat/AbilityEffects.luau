--!strict
--[[
	What an ability actually does.

	The only place in the project that knows what an ability id means. Config
	owns *how much*, this owns *what*, and the firing code owns neither — so
	adding an ability is a row in `Config/Abilities` plus a case here, and
	never a branch in `FiringSystem`. See CLAUDE.md, non-negotiable 1.

	**Everything is derived from the stack counts, every time.** There is no
	incremental state: `Loadout` hands over "you have two Front Arrow and one
	Piercing Shot" and gets back the whole pipeline and the whole stat block.
	That costs a rebuild per level-up, which is nothing, and it buys the thing
	that matters — a loadout cannot drift out of step with the abilities that
	produced it, however many times it is changed, removed or replayed.

	Stats are split by who needs them. Damage and health are outcomes, so the
	server owns them outright. Move speed and dash cooldown are *inputs to
	client prediction* — the client pins `WalkSpeed` every frame and runs the
	dash timer locally — so those are replicated to the client rather than
	being applied server-side where the client would immediately overwrite
	them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Config.Abilities)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Classes = require(ReplicatedStorage.Shared.Config.Classes)
local CombatTuning = require(ReplicatedStorage.Shared.Config.CombatTuning)
local DashCut = require(ReplicatedStorage.Shared.Combat.DashCut)
local Evolutions = require(ReplicatedStorage.Shared.Combat.Evolutions)
local ShotPipeline = require(ReplicatedStorage.Shared.Combat.ShotPipeline)
local Stages = require(ReplicatedStorage.Shared.Combat.Stages)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponStats = require(ReplicatedStorage.Shared.Config.WeaponStats)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

type ShotStage = Types.ShotStage

local AbilityEffects = {}

export type Counts = { [string]: number }

--[[ A melee class's swing, as its cards change it (`Combat/MeleeSystem`). ]]
export type MeleeStats = {
	--[[ Multiplier on the swing box's width. Cleave. ]]
	widthScale: number,
	--[[ Studs added to reach and to the box's depth. Long Reach. ]]
	reachBonus: number,
	--[[ Seconds the guard lasts past the end of a swing. Steadfast. ]]
	guardLinger: number,
	--[[ Extra damage on the combo's last blow, as a fraction. Heavy Blade. ]]
	slamBonus: number,
	--[[ Share of a blow's damage healed. Bloodletting. ]]
	lifesteal: number,
	--[[ Extra damage to enemies under `Balance.Player.executeBelow` of their
	     health, as a fraction. Execute. ]]
	executeBonus: number,
	--[[ Every this many swings is a spin that hits all round (0 never).
	     Whirlwind. ]]
	whirlwindEvery: number,
	--[[ Studs a slam's ground wave runs (0 none). Shockwave. ]]
	shockwaveLength: number,
	--[[ Attack speed per kill stack, as a fraction. Battle Cry. ]]
	battleCry: number,
	--[[ 1: side blows destroy enemy shots in their arc; 2: the slam too.
	     Parry. ]]
	parry: number,
	--[[ Multiplier on the whole swing: its reach, depth and the slam's
	     size. Titan's Grip. ]]
	reachScale: number,
	--[[ Damage multiplier on the first swing after being hit (0 none).
	     Counter Strike. ]]
	counterStrike: number,
	--[[ Extra damage a struck enemy takes from everything for a while, as a
	     fraction (0 none). Sunder. ]]
	sunder: number,
	--[[ Thornwood's, on the slam alone: Boar Rush, extra shove in shares of
	     a hit's own; Ruin Cracks, extra damage taken, as Sunder's. ]]
	boarRush: number,
	ruinCracks: number,
	--[[ Extra damage on a strike from behind, as a fraction. Backstab. ]]
	backstab: number,
	--[[ Extra damage an enemy takes from everything after a crit on it, as
	     a fraction (0 none). Serrated Edge. ]]
	serrated: number,
	--[[ A strike's share dealt each second by every cut an enemy carries
	     (0 none). Bleed. ]]
	bleed: number,
	--[[ Wave 2's (2026-11-26): Echo Slash, the echo's share of each blow;
	     Riposte, a thrown-back shot's damage times the Warden's. 0 none. ]]
	echoSlash: number,
	riposte: number,
	--[[ Studs the slam throws what it hits, on top of a blow's own
	     knockback (0 none). Guard Break. ]]
	guardBreak: number,
	--[[ Damage multiplier on enemies the dash runs through (0 none).
	     Bull Rush. ]]
	bullRush: number,
	--[[ Extra damage as a fraction while under
	     `Balance.Player.bloodPact.below` of health (0 none). Blood Pact. ]]
	bloodPact: number,
	--[[ The nineteen of 2026-11-27 (docs/CARD-IDEAS.md), both melee
	     classes'. Each 0 without its card. ]]
	--[[ A shout's share of a blow, every `Balance.Player.bellow.every`th
	     blow. Bellow. ]]
	bellow: number,
	--[[ The share of the next hit a stone guard takes off once he has
	     stood still long enough. Stone Skin. ]]
	stoneSkin: number,
	--[[ Seconds the combo's last blow holds what it hits. Grave Chains. ]]
	graveChains: number,
	--[[ Blades whirling round him while he stands still. Blade Cyclone. ]]
	bladeCyclone: number,
	--[[ How much sooner a kill brings the next swing, as a share of its
	     wait. Reaper's Harvest. ]]
	reapersHarvest: number,
	--[[ 1 while he is a giant. Colossus. ]]
	colossus: number,
	--[[ The Warden's and the Assassin's evolutions (docs/EVOLUTIONS.md):
	     1 while held, 0 not. Earthsplitter, the slam's wave twice as wide
	     and its crack erupting; Hemorrhage, a crit tearing the bleed open. ]]
	earthsplitter: number,
	hemorrhage: number,
	--[[ The Legendary evolutions on a swing (docs/EVOLUTIONS.md): 1 while
	     held. Mirror Guard, parried shots thrown back; Guillotine, the badly
	     hurt finished; War Frenzy, Battle Cry's stacks higher and longer;
	     Assassinate, the marked enemy backstabbed from any side. ]]
	mirrorGuard: number,
	guillotine: number,
	warFrenzy: number,
	assassinate: number,
}

--[[ The class upgrades of 2026-10-27 that act beside the shot rather than
     in it (`Combat/ClassUpgrades`): 1 when held, 0 when not. ]]
export type UpgradeStats = {
	phoenix: number,
	arrowRain: number,
	blackHole: number,
	elemental: number,
	turret: number,
	--[[ The class cards of 2026-11-13: 1 when held, but for these three,
	     which are their card's level. ]]
	sniper: number,
	splitShot: number,
	manaSurge: number,
	shieldThrow: number,
	bladeStorm: number,
	--[[ Wind Arrows: extra knockback, as a share of a hit's own. ]]
	wind: number,
	--[[ Frost Orb: how much slower a chilled enemy moves (0 none). ]]
	frost: number,
	--[[ Thornwood's (`Balance.Player.thornwood`): Web Snare, how much
	     slower a webbed enemy moves; Thorn Burst, the burst's share of the
	     hit; Root Hold, seconds held; Burr Blight, a stack's share of the
	     hit. 0 without the card. ]]
	webSnare: number,
	thornBurst: number,
	rootHold: number,
	burrBlight: number,
	--[[ Arcane Shield: how fast a spent shield is back, in shields a second
	     (0 none). ]]
	arcaneShield: number,
	--[[ The Assassin's (`Combat/AssassinUpgrades`): Quickstep, seconds off
	     the dash's wait a kill; Poison Trail, seconds its cloud stays; Fan
	     of Knives, how many knives; Death Mark, the extra the marked enemy
	     takes; Phantom Blades, how many circle; Thousand Cuts, 1 when held. ]]
	quickstep: number,
	poisonTrail: number,
	fanOfKnives: number,
	deathMark: number,
	phantomBlades: number,
	thousandCuts: number,
	--[[ The themed daggers' own (`Balance.Player.daggers`), each its card's
	     level's worth, 0 without it: Wishing Star, the star's share of a
	     strike; Spur Rowel, how many enemies the rowel strikes; Splash Wave,
	     the splash's share; Combo Counter, the most the count adds; Comet
	     Crash, the comet's share of the strike; Bell Chime, seconds held;
	     Lava Burst, the lava's share of the stab. ]]
	wishingStar: number,
	spurRowel: number,
	splashWave: number,
	comboCounter: number,
	cometCrash: number,
	bellChime: number,
	lavaBurst: number,
	--[[ Wave 2's (2026-11-26), 0 without the card: Split Orb, how many
	     shards an orb bursts into; Gravity Well, studs a blast pulls in;
	     Orbiting Orb, how many orbs circle. ]]
	splitOrb: number,
	gravityWell: number,
	orbitingOrb: number,
	--[[ The owner's picks of 2026-11-03. Each is 0 when the card is not
	     held; the ones with levels carry the level's own number. ]]
	--[[ Arrows a kill plants in the ground, to fire outward. Thornfall. ]]
	thornfall: number,
	--[[ Every this many shots is a guaranteed crit (0 never).
	     Headhunter. ]]
	headhunterEvery: number,
	--[[ 1 when a spectral archer copies the volley. Ghost Quiver. ]]
	ghostQuiver: number,
	--[[ 1 when each cast is a fire orb and an ice orb. Twin Elements. ]]
	twinElements: number,
	--[[ Seconds a blast's crawling field lasts (0 none). Time
	     Dilation. ]]
	timeDilation: number,
	--[[ Shards an orb that kills bursts into (0 none). Prismatic
	     Burst. ]]
	prismaticBurst: number,
	--[[ 1 when a kill raises a sword that fights for the player.
	     Vengeful Spirit. ]]
	vengefulSpirit: number,
	--[[ The nineteen of 2026-11-27 (docs/CARD-IDEAS.md). Each 0 without
	     its card; with it, its level's own number. ]]
	--[[ Extra damage the enemy being aimed at takes. Hunter's Mark. ]]
	huntersMark: number,
	--[[ Seconds a hit roots an enemy (once in a while each). Pin Down. ]]
	pinDown: number,
	--[[ A poison stack's share of the hit, on a weaving arrow. Serpent
	     Arrow (its weave is a stage). ]]
	serpentArrow: number,
	--[[ Extra damage after a bounce off a wall. Trick Shot. ]]
	trickShot: number,
	--[[ Arrows in a charged fan. Barrage. ]]
	barrage: number,
	--[[ 1 when held. Skyfall. ]]
	skyfall: number,
	--[[ Share of max health a third landed cast heals. Siphon. ]]
	siphon: number,
	--[[ The every-fourth cast's damage multiplier. Overcharge. ]]
	overcharge: number,
	--[[ Extra damage against a full-health enemy. Mana Burn. ]]
	manaBurn: number,
	--[[ Runes burning at once. Rune Circle. ]]
	runeCircle: number,
	--[[ Share of a blow passed along a tether. Arcane Tether. ]]
	arcaneTether: number,
	--[[ Seconds between falls of meteors (0 never), inverted from the
	     card's falls a second as Headhunter's is. Starfall. ]]
	starfallEvery: number,
	--[[ 1 when held. Singularity. ]]
	singularity: number,
	--[[ The evolutions on a volley, a cast, a spin or a strike
	     (docs/EVOLUTIONS.md): 1 while held, 0 not. Their numbers are
	     `Balance.Player.evolutions`. ]]
	sunfire: number,
	eventHorizon: number,
	deepFreeze: number,
	steelTempest: number,
	bladeHalo: number,
	--[[ The Legendary ones that need a flag of their own (the rest change
	     their Legendary's own number here): 1 while held. ]]
	arrowStorm: number,
	spectralLegion: number,
	twinTurrets: number,
	stasisField: number,
	spiritLegion: number,
	soulReaper: number,
}

--[[ What the server applies. ]]
export type ServerStats = {
	damage: number,
	maxHealth: number,
	attackCooldown: number,
	--[[ Share of max health restored per enemy killed. Bloodthirst. ]]
	healPerKill: number,
	--[[ Share of max health restored each second. Mending. ]]
	regenPerSecond: number,
	--[[ Chance, 0 to 1, that a hit on the player misses. Agility. ]]
	dodgeChance: number,
	--[[ Share of max health Second Wind revives with, or 0 without it. ]]
	secondWind: number,
	--[[ Extra damage at full Overdraw charge, as a fraction. ]]
	overdrawBonus: number,
	--[[ Extra attack speed, as a fraction, while Momentum is paying out. ]]
	momentumBonus: number,
	--[[ Move speed per Windrunner stack, as a fraction (0 none). The server
	     counts the stacks; the client applies them. ]]
	windrunner: number,
	--[[ The class's shot speed and lifetime (`Config/Classes`). ]]
	projectileSpeed: number,
	projectileLifetime: number,
	--[[ Multiplier on damage the player takes. Iron Skin. ]]
	damageTaken: number,
	melee: MeleeStats,
	--[[ The Mythics that add an area attack (`Combat/AreaStrikes`): Meteor
	     on the Arcanist's casts, Earthbreaker on the Warden's dash. 1 when
	     held. ]]
	meteor: number,
	earthbreaker: number,
	upgrades: UpgradeStats,
}

--[[
	What the client needs in order to predict correctly.

	Still not "the player's stats" — nothing that decides an outcome is here.
	But prediction is not only movement: the client draws its own volley and
	skips the server's copy to avoid double-drawing, so if it does not know
	the loadout it draws one unbuffed arrow for ever while the server fires
	the real ones somewhere else.

	`abilities` is the stack counts, not a stage list. Stages are functions
	and do not replicate; counts do, and `AbilityEffects.stages` rebuilds the
	identical pipeline from them on either side. `momentumBonus` is here
	because Momentum changes *when* the archer fires, which the client
	predicts.
]]
export type ClientStats = {
	moveSpeed: number,
	dashCooldown: number,
	attackCooldown: number,
	momentumBonus: number,
	projectileSpeed: number,
	projectileLifetime: number,
	--[[ Studs added to a melee class's reach, so the client picks the same
	     targets the server does. Long Reach. ]]
	reachBonus: number,
	--[[ Multiplier on a melee swing's width, so the swing drawn is the box
	     the server checks. Cleave. ]]
	widthScale: number,
	--[[ Multiplier on the whole swing, as the server's. Titan's Grip. ]]
	reachScale: number,
	--[[ Move speed per Windrunner stack, as a fraction (0 none). The live
	     stack count rides on the player's `Windrunner` attribute, which the
	     server owns, because the server decides when a volley goes. ]]
	windrunner: number,
	--[[ The player's class, so the client builds the same pipeline. ]]
	class: string,
	--[[ The weapon in hand when not the class's own, for its built-in
	     effect (`Config/WeaponStats.innate`). ]]
	weapon: string?,
	abilities: Counts,
}

--[[ The ability's total at the level held, or 0 when it is not held. The
     cards say what each level is worth, so a level is looked up rather
     than multiplied. ]]
--[[ The class's innate skills added to the drafted ones, so a drafted copy
     of an innate skill raises its level. `class` nil is the Ranger. ]]
local function withClass(counts: Counts, class: string?): Counts
	local innate = Classes[class or "Ranger"].innate
	if next(innate) == nil then
		return counts
	end
	local merged = table.clone(counts)
	for id, level in innate do
		merged[id] = (merged[id] or 0) + level
	end
	return merged
end

--[[ The weapon in hand's stats (`Config/WeaponStats`): a pair of bows is
     its single bow's. nil (the class's own weapon) is a Common. ]]
local function weaponStats(weapon: string?): WeaponStats.Stats?
	if not weapon then
		return nil
	end
	local held = (Weapons :: any)[weapon]
	local key = if held and held.dualOf then held.dualOf else weapon
	return WeaponStats.weapons[key]
end

--[[ The class's innate skills and the weapon's (a Legendary's or Mythic's
     extra effect) added to the drafted ones. ]]
local function withGear(counts: Counts, class: string?, weapon: string?): Counts
	--[[ An evolution held counts as its pair at their cap
	     (`Combat/Evolutions`). ]]
	local merged = withClass(Evolutions.expand(counts), class)
	local stats = weaponStats(weapon)
	local innate = stats and stats.innate
	if not innate then
		return merged
	end
	if merged == counts then
		merged = table.clone(counts)
	end
	for id, level in innate do
		merged[id] = (merged[id] or 0) + level
	end
	return merged
end

--[[ The weapon's damage multiplier: its rarity's bonus, scaled to its
     area's enemies. ]]
function AbilityEffects.weaponDamage(weapon: string?): number
	local stats = weaponStats(weapon)
	if not stats then
		return 1
	end
	return (1 + WeaponStats.bonus[stats.rarity]) * (WeaponStats.areaScale[stats.area] or 1)
end

local function classOf(class: string?): Classes.Class
	return Classes[class or "Ranger"]
end

local function at(counts: Counts, id: string): number
	local level = counts[id] or 0
	if level <= 0 then
		return 0
	end

	local levels = Abilities.byId[id].levels
	return levels[math.min(level, #levels)]
end

--[[ `count` offsets `step` apart, centred on `base` — how a second Rear or
     Side arrow joins the first. ]]
local function around(base: number, count: number, step: number): { number }
	local out: { number } = {}
	local first = -(count - 1) / 2 * step
	for index = 0, count - 1 do
		table.insert(out, base + first + index * step)
	end
	return out
end

--[[
	The stages this loadout contributes, in no particular order — the pipeline
	sorts them into buckets itself; within a bucket they run in the order
	they are added here.
]]
function AbilityEffects.stages(drafted: Counts, class: string?, weapon: string?): { ShotStage }
	local counts = withGear(drafted, class, weapon)
	local out: { ShotStage } = {}
	local projectile = Balance.Projectile
	local player = Balance.Player

	--[[ Front Arrow puts extra arrows *beside* the first rather than fanning
	     them, so the whole volley lands in the enemy the player aimed at. ]]
	--[[ Twin Cast is the Arcanist's Front Arrow: orbs side by side. Twin
	     Elements adds a lane the same way — its pair *is* a parallel orb —
	     and `ClassUpgrades.dress` is what makes one of them fire and the
	     other ice. ]]
	local front = at(counts, "FrontArrow") + at(counts, "TwinCast") + at(counts, "TwinElements")
	if front > 0 then
		table.insert(
			out,
			Stages.parallel(
				1 + front,
				projectile.parallelSpacing,
				CombatTuning.extraProjectileDamage
			)
		)
	end

	--[[ After Front Arrow, so a lane is repeated as a lane; and Count, so
	     every Pattern stage copies the repeats too. ]]
	local multishot = at(counts, "Multishot")
	if multishot > 0 then
		table.insert(
			out,
			Stages.repeatVolley(
				multishot,
				projectile.multishotInterval,
				CombatTuning.multishotDamage
			)
		)
	end

	--[[ Arcane Echo: the cast again, a moment later, as Multishot repeats
	     an arrow. ]]
	local echo = at(counts, "ArcaneEcho")
	if echo > 0 then
		table.insert(
			out,
			Stages.repeatVolley(echo, projectile.echoInterval, CombatTuning.extraProjectileDamage)
		)
	end

	--[[ The narrow fan goes first in Pattern, so the rear, side and
	     diagonal copies are fans as well. ]]
	local double = at(counts, "DoubleShot")
	if double > 0 then
		table.insert(
			out,
			Stages.spread(double, projectile.doubleShotSpread, CombatTuning.extraProjectileDamage)
		)
	end

	local rear = at(counts, "RearArrow")
	if rear > 0 then
		table.insert(
			out,
			Stages.mirror("RearArrow", around(math.pi, rear, projectile.extraArrowSpread))
		)
	end

	local side = at(counts, "SideArrows")
	if side > 0 then
		local offsets = around(math.pi / 2, side, projectile.extraArrowSpread)
		for _, offset in around(-math.pi / 2, side, projectile.extraArrowSpread) do
			table.insert(offsets, offset)
		end
		table.insert(out, Stages.mirror("SideArrows", offsets))
	end

	local diagonal = at(counts, "DiagonalArrows") + at(counts, "DiagonalOrbs")
	if diagonal > 0 then
		local angle = projectile.diagonalAngle
		local offsets = { angle, -angle }
		if diagonal >= 4 then
			table.insert(offsets, projectile.wideDiagonalAngle)
			table.insert(offsets, -projectile.wideDiagonalAngle)
		end
		table.insert(
			out,
			Stages.mirror(
				"DiagonalArrows",
				offsets,
				--[[ Starburst Volley: the diagonal arrows hit in full. ]]
				if at(counts, "StarburstVolley") > 0
					then player.evolutions.starburst.diagonalDamage
					else CombatTuning.extraProjectileDamage
			)
		)
	end

	local pierce = at(counts, "PiercingShot") + at(counts, "SpellPierce")
	if pierce > 0 then
		table.insert(out, Stages.pierce(pierce))
	end

	local swift = at(counts, "SwiftArrows")
	if swift > 0 then
		table.insert(out, Stages.scale("SwiftArrows", "speed", 1 + swift))
	end

	local far = at(counts, "LongShot")
	if far > 0 then
		table.insert(out, Stages.farDamage(far))
	end

	--[[ Radius grows with the level; the share does not. A splash that also
	     scaled its damage would overtake the arrow that delivered it. ]]
	local blast = at(counts, "BlastArrows")
		* (1 + at(counts, "BiggerOrbs"))
		-- Starburst Volley: every blast half again as big
		* (if at(counts, "StarburstVolley") > 0 then player.evolutions.starburst.blastScale else 1)
	if blast > 0 then
		table.insert(out, Stages.splash(blast, 0.4))
	end

	--[[ Chain Lightning arcs an orb on as Ricochet bounces an arrow, but as
	     lightning: its arcs leave at a bolt's speed
	     (`Balance.Projectile.arcSpeed`). ]]
	--[[ Storm Seeker: every hit arcs on further. ]]
	local arcs = at(counts, "ChainLightning")
		+ (if at(counts, "StormSeeker") > 0 then player.evolutions.stormSeeker.arcs else 0)
	local ricochet = at(counts, "Ricochet") + arcs
	if ricochet > 0 then
		table.insert(
			out,
			Stages.ricochet(ricochet, if arcs > 0 then Balance.Projectile.arcSpeed else nil)
		)
	end

	local homing = at(counts, "TrackingEye")
	if homing > 0 then
		table.insert(out, Stages.homing(math.rad(homing)))
	end

	--[[ Serpent Arrow: the arrows weave (its poison is put on each shot
	     by `ClassUpgrades.dress`). ]]
	if at(counts, "SerpentArrow") > 0 then
		table.insert(out, Stages.weave(player.serpent.amplitude))
	end

	--[[ Trick Shot brings a bounce of its own, so the card pays without
	     Bouncy Wall; its harder hit after the bounce is put on each shot by
	     `ClassUpgrades.dress`. ]]
	local bouncyWall = at(counts, "BouncyWall")
		+ (if at(counts, "TrickShot") > 0 then player.trickShot.bounces else 0)
	if bouncyWall > 0 then
		table.insert(out, Stages.bounce(bouncyWall))
	end

	local blaze = at(counts, "Blaze")
	if blaze > 0 then
		table.insert(out, Stages.burn(Balance.Burn.rate, blaze))
	end

	--[[ The link counts the enemy hit; the stage wants the others. ]]
	local link = at(counts, "SoulChain")
	if link > 0 then
		--[[ Soul Web: twice the others linked. ]]
		local web = if at(counts, "SoulWeb") > 0 then player.evolutions.soulWeb.times else 1
		table.insert(out, Stages.link((link - 1) * web))
	end

	--[[ Every archer crits a little; Precision raises the chance and Deadly
	     Strike the payoff. One stage carrying both, because chance and
	     multiplier are resolved together on contact. ]]
	local chance = player.critChance + at(counts, "Precision")
	if chance > 0 then
		local multiplier = player.critMultiplier + at(counts, "DeadlyStrike")
		table.insert(out, Stages.crit(chance, multiplier))
	end

	return out
end

--[[ Extra attack speed from every card that gives it, as a fraction: Dual
     Bows (the Ranger's), Quick Hands (the Warden's), Mana Flow (the
     Arcanist's). Server and client must agree, or prediction attacks on a
     different beat from the attacks that count. ]]
local function attackSpeed(counts: Counts): number
	return at(counts, "DualBows") + at(counts, "QuickHands") + at(counts, "ManaFlow")
end

function AbilityEffects.serverStats(drafted: Counts, class: string?, weapon: string?): ServerStats
	local player = Balance.Player
	local counts = withGear(drafted, class, weapon)
	local kind = classOf(class)

	return {
		--[[ Additive across levels, as the cards read: "+30% ATK" is thirty
		     percent of the base, not of the last level. ]]
		damage = player.baseDamage * kind.damageScale * (1 + at(counts, "Strength") + at(
			counts,
			"Intellect"
		)) * AbilityEffects.weaponDamage(weapon),
		--[[ Colossus: the giant's health on top, a share of the whole. ]]
		maxHealth = player.maxHealth
			* kind.healthScale
			* (1 + at(counts, "Vitality"))
			* (1 + (if at(counts, "Colossus") > 0 then player.colossus.health else 0)),
		--[[ Dual Bows: attack speed ×(1 + level), so its 1 halves the
		     cooldown. Server and client must agree, or prediction fires
		     on a different beat from the shots that count. ]]
		attackCooldown = player.attackCooldown * kind.cooldownScale / (1 + attackSpeed(counts)),
		projectileSpeed = Balance.Projectile.speed * kind.speedScale,
		projectileLifetime = Balance.Projectile.lifetime / kind.speedScale,
		damageTaken = 1 - at(counts, "IronSkin"),
		meteor = at(counts, "Meteor"),
		earthbreaker = at(counts, "Earthbreaker"),
		upgrades = {
			phoenix = at(counts, "PhoenixArrow"),
			arrowRain = at(counts, "RainOfArrows"),
			blackHole = at(counts, "BlackHole"),
			elemental = at(counts, "ElementalOrbs"),
			turret = at(counts, "ArcaneTurret"),
			sniper = at(counts, "SniperShot"),
			splitShot = at(counts, "SplitShot"),
			manaSurge = at(counts, "ManaSurge"),
			shieldThrow = at(counts, "ShieldThrow"),
			bladeStorm = at(counts, "BladeStorm"),
			wind = at(counts, "WindArrows"),
			frost = at(counts, "FrostOrb"),
			webSnare = at(counts, "WebSnare"),
			thornBurst = at(counts, "ThornBurst"),
			rootHold = at(counts, "RootHold"),
			burrBlight = at(counts, "BurrBlight"),
			arcaneShield = at(counts, "ArcaneShield"),
			quickstep = at(counts, "Quickstep"),
			poisonTrail = at(counts, "PoisonTrail"),
			fanOfKnives = at(counts, "FanOfKnives"),
			--[[ Assassinate: the mark is worth more. ]]
			deathMark = at(counts, "DeathMark") * (if at(counts, "Assassinate") > 0
				then player.evolutions.assassinate.markScale
				else 1),
			--[[ Blade Halo: twice as many circle. ]]
			phantomBlades = at(counts, "PhantomBlades")
				* (if at(counts, "BladeHalo") > 0 then player.evolutions.bladeHalo.blades else 1),
			thousandCuts = at(counts, "ThousandCuts"),
			wishingStar = at(counts, "WishingStar"),
			spurRowel = at(counts, "SpurRowel"),
			splashWave = at(counts, "SplashWave"),
			comboCounter = at(counts, "ComboCounter"),
			cometCrash = at(counts, "CometCrash"),
			bellChime = at(counts, "BellChime"),
			lavaBurst = at(counts, "LavaBurst"),
			splitOrb = at(counts, "SplitOrb"),
			gravityWell = at(counts, "GravityWell"),
			--[[ Orbit Nova: more circle. ]]
			orbitingOrb = at(counts, "OrbitingOrb")
				* (if at(counts, "OrbitNova") > 0 then player.evolutions.orbitNova.times else 1),
			thornfall = at(counts, "Thornfall"),
			--[[ Inverted as Whirlwind's is: the card's levels are the share
			     of shots that crit, so they rise as a card's levels must.
			     Deadeye: every few shots. ]]
			headhunterEvery = if at(counts, "Deadeye") > 0
				then player.evolutions.deadeye.every
				elseif at(counts, "Headhunter") > 0 then math.round(
					1 / at(counts, "Headhunter")
				)
				else 0,
			ghostQuiver = at(counts, "GhostQuiver"),
			twinElements = at(counts, "TwinElements"),
			--[[ Stasis Field: the fields last longer (and reach further,
			     `stasisField`). ]]
			timeDilation = at(counts, "TimeDilation") * (if at(counts, "StasisField") > 0
				then player.evolutions.stasisField.durationScale
				else 1),
			--[[ Prism Cascade: more shards. ]]
			prismaticBurst = at(counts, "PrismaticBurst") * (if at(counts, "PrismCascade") > 0
				then player.evolutions.prismCascade.times
				else 1),
			vengefulSpirit = at(counts, "VengefulSpirit"),
			huntersMark = at(counts, "HuntersMark"),
			pinDown = at(counts, "PinDown"),
			serpentArrow = at(counts, "SerpentArrow"),
			trickShot = at(counts, "TrickShot"),
			barrage = at(counts, "Barrage"),
			skyfall = at(counts, "Skyfall"),
			siphon = at(counts, "Siphon"),
			overcharge = at(counts, "Overcharge"),
			manaBurn = at(counts, "ManaBurn"),
			runeCircle = at(counts, "RuneCircle"),
			arcaneTether = at(counts, "ArcaneTether"),
			--[[ Meteor Shower: the falls come sooner. ]]
			starfallEvery = if at(counts, "Starfall") > 0
				then math.max(
					1,
					math.round(
						1
							/ at(counts, "Starfall")
							* (
								if at(counts, "MeteorShower") > 0
									then player.evolutions.meteorShower.waitScale
									else 1
							)
					)
				)
				else 0,
			singularity = at(counts, "Singularity"),
			sunfire = at(counts, "SunfirePhoenix"),
			eventHorizon = at(counts, "EventHorizon"),
			deepFreeze = at(counts, "DeepFreeze"),
			steelTempest = at(counts, "SteelTempest"),
			bladeHalo = at(counts, "BladeHalo"),
			arrowStorm = at(counts, "ArrowStorm"),
			spectralLegion = at(counts, "SpectralLegion"),
			twinTurrets = at(counts, "TwinTurrets"),
			stasisField = at(counts, "StasisField"),
			spiritLegion = at(counts, "SpiritLegion"),
			soulReaper = at(counts, "SoulReaper"),
		},
		melee = {
			widthScale = 1 + at(counts, "Cleave"),
			reachBonus = at(counts, "LongReach"),
			guardLinger = at(counts, "Steadfast"),
			--[[ Twin Fangs is the Assassin's Heavy Blade: its combo's last
			     blow, the double stab. ]]
			slamBonus = at(counts, "HeavyBlade") + at(counts, "TwinFangs"),
			lifesteal = at(counts, "Bloodletting"),
			executeBonus = at(counts, "Execute"),
			whirlwindEvery = if at(counts, "Whirlwind") > 0
				then math.round(1 / at(counts, "Whirlwind"))
				else 0,
			shockwaveLength = at(counts, "Shockwave"),
			battleCry = at(counts, "BattleCry"),
			parry = at(counts, "Parry"),
			reachScale = math.max(at(counts, "TitansGrip"), 1),
			counterStrike = at(counts, "CounterStrike"),
			sunder = at(counts, "Sunder"),
			boarRush = at(counts, "BoarRush"),
			ruinCracks = at(counts, "RuinCracks"),
			backstab = at(counts, "Backstab"),
			serrated = at(counts, "SerratedEdge"),
			bleed = at(counts, "Bleed"),
			echoSlash = at(counts, "EchoSlash"),
			riposte = at(counts, "Riposte"),
			guardBreak = at(counts, "GuardBreak"),
			bullRush = at(counts, "BullRush"),
			bloodPact = at(counts, "BloodPact"),
			bellow = at(counts, "Bellow"),
			stoneSkin = at(counts, "StoneSkin"),
			graveChains = at(counts, "GraveChains"),
			bladeCyclone = at(counts, "BladeCyclone"),
			--[[ Soul Reaper: a kill brings the next swing all but at once. ]]
			reapersHarvest = if at(counts, "SoulReaper") > 0
				then player.evolutions.soulReaper.haste
				else at(counts, "ReapersHarvest"),
			colossus = at(counts, "Colossus"),
			earthsplitter = at(counts, "Earthsplitter"),
			hemorrhage = at(counts, "Hemorrhage"),
			mirrorGuard = at(counts, "MirrorGuard"),
			guillotine = at(counts, "Guillotine"),
			warFrenzy = at(counts, "WarFrenzy"),
			assassinate = at(counts, "Assassinate"),
		},
		healPerKill = at(counts, "Bloodthirst"),
		regenPerSecond = at(counts, "Mending"),
		dodgeChance = at(counts, "Agility"),
		secondWind = at(counts, "SecondWind"),
		overdrawBonus = at(counts, "Overdraw"),
		momentumBonus = at(counts, "Momentum"),
		windrunner = at(counts, "Windrunner"),
	}
end

--[[
	The gap between volleys right now, with Momentum: shorter for a while
	after the player stops, if they had moved for long enough first.

	One function for both sides. The server decides when the archer fires;
	the client predicts it, and the two only agree if they ask the same
	question of the same numbers.
]]
function AbilityEffects.cooldownAt(
	cooldown: number,
	momentumBonus: number,
	movedFor: number,
	stoppedFor: number
): number
	local momentum = Balance.Player.momentum
	if momentumBonus <= 0 or movedFor < momentum.windup or stoppedFor > momentum.duration then
		return cooldown
	end

	return cooldown / (1 + momentumBonus)
end

function AbilityEffects.clientStats(counts: Counts, class: string?, weapon: string?): ClientStats
	local player = Balance.Player
	local merged = withGear(counts, class, weapon)
	local kind = classOf(class)

	--[[ Copied rather than passed by reference: the server goes on mutating
	     its own counts, and a client-side pipeline rebuilt from a table that
	     changes underneath it would be a very hard bug to see. The drafted
	     counts only: the client adds the class's innate skills itself, from
	     `class`, so the skill bar never shows a skill nobody drafted. ]]
	local copy: Counts = table.clone(counts)

	return {
		moveSpeed = player.moveSpeed * (1 + at(merged, "Lightfoot")),
		dashCooldown = DashCut.cooldown(class),
		attackCooldown = player.attackCooldown * kind.cooldownScale / (1 + attackSpeed(merged)),
		momentumBonus = at(merged, "Momentum"),
		projectileSpeed = Balance.Projectile.speed * kind.speedScale,
		projectileLifetime = Balance.Projectile.lifetime / kind.speedScale,
		reachBonus = at(merged, "LongReach"),
		widthScale = 1 + at(merged, "Cleave"),
		reachScale = math.max(at(merged, "TitansGrip"), 1),
		windrunner = at(merged, "Windrunner"),
		class = class or "Ranger",
		weapon = weapon,
		abilities = copy,
	}
end

--[[
	Move speed right now, with Windrunner: faster the more volleys have gone
	recently, up to the cap.

	One function for both sides, as `cooldownAt` is. The server counts the
	stacks (it decides when a volley goes) and publishes them on the
	player's `Windrunner` attribute; the client pins `WalkSpeed` from this
	every frame. Both read the same number from the same place, so the speed
	the player feels is the speed the server believes.
]]
function AbilityEffects.moveSpeedAt(moveSpeed: number, windrunner: number, stacks: number): number
	if windrunner <= 0 or stacks <= 0 then
		return moveSpeed
	end

	local capped = math.min(stacks, Balance.Player.windrunner.maxStacks)
	return moveSpeed * (1 + windrunner * capped)
end

--[[
	How much an instant ability heals, or 0 if it does not heal.

	Instant abilities are resolved once at the moment they are drafted and
	never stored, so they cannot be expressed as a level like everything
	else here. Keeping them in the same module anyway means there is still
	exactly one place that knows what an id does.
]]
function AbilityEffects.instantHeal(id: string, maxHealth: number): number
	if id ~= "Heal" then
		return 0
	end

	return maxHealth * Abilities.byId.Heal.levels[1]
end

--[[ Exposed for the tests, which assert the bucket ordering holds for the
     stages above rather than trusting that they were given the right one. ]]
AbilityEffects.Stage = ShotPipeline.Stage

return AbilityEffects
