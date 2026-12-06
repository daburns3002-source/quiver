--!strict
--[[
	Every ability a run can draft.

	Pure data, and deliberately so: an ability is a row in this table plus one
	entry in `Combat/AbilityEffects`, never a branch anywhere in the firing
	code. See CLAUDE.md, non-negotiable 1. If an ability needs an `if` in
	`FiringSystem` to work, the pipeline is missing a stage and that is the
	thing to fix.

	**The cards are the spec.** Names, descriptions, rarities, level counts and
	the stat line for each level come from the upgrade card design
	(design_handoff_upgrade_cards, data/skills.json), which the owner chose
	over the game's earlier abilities on 2026-10-22. `levels[n]` is the
	number that stat line describes — the *total* at level n, not the step —
	and the effect is the only thing that knows its units.

	`category` is the pipeline bucket an ability acts on, or `Stats` and
	`Defensive` for those that change the player rather than the shot. `group`
	is the card's own category ("arrow skill", "vital skill"), for display.

	An ability's cap is its last level: at the top it stops being dealt.
	`excludes` is for two abilities that fight each other rather than stack —
	holding either stops the other being dealt. It is read both ways.

	`filler` marks a card that is not a skill: never dealt by rarity, only to
	fill an Angel's offer or a hand the pool cannot fill. `instant` ones are
	resolved on the spot and never held.

	`benched` takes a card out of rotation: never dealt, its effect left in
	place so un-benching brings it back whole.

	`weaponOnly` marks a weapon's own effect: a card no draft or Angel ever
	deals, carried only by the weapon whose `innate` names it
	(`Config/WeaponStats`; the themed sets' daggers, owner 2026-11-18). It is
	in no class's pool, so it never tips the pools out of step
	(`tests/ClassCards.spec`).
]]

local Rarities = require(script.Parent.Rarities)

export type Category = "Count" | "Pattern" | "Flight" | "OnHit" | "OnKill" | "Stats" | "Defensive"
export type Group =
	"arrow"
	| "power"
	| "element"
	| "mobility"
	| "vital"
	| "blade"
	| "spell"
	| "dagger"

export type Ability = {
	id: string,
	name: string,
	description: string,
	category: Category,
	group: Group,
	rarity: Rarities.Name,
	--[[ The effect's total at each level; `#levels` is the cap. ]]
	levels: { number },
	--[[ What each level says on the card. ]]
	stats: { string },
	--[[ The icon's file name in the design's icon set. ]]
	icon: string,
	instant: boolean?,
	filler: boolean?,
	benched: boolean?,
	weaponOnly: boolean?,
	excludes: { string }?,
	--[[ The classes that can be dealt it; every class when absent. Each
	     class has its own Mythic (owner, 2026-10-22): the Ranger's is Dual
	     Bows, the Arcanist's homing (Tracking Eye, to become Homing Orbs
	     with the class). ]]
	classes: { string }?,
	--[[ A `Config/Weapons` entry held in place of the class's own while this
	     is drafted: the Dual Bows Mythic puts a bow in each hand. ]]
	weapon: string?,
	--[[ An evolution (docs/EVOLUTIONS.md; the owner's eight, 2026-12-05):
	     the pair it is made of, the first at its cap and the second held at
	     any level. Never dealt by rarity: once the pair is held it takes a
	     slot in every hand until taken (`Loadout.rollOffer`), and taking it
	     takes the pair out of the loadout. From then on it counts as both
	     at their cap (`Combat/Evolutions.expand`) plus its own effect. ]]
	evolvesFrom: { string }?,
}

--[[ Who a class card belongs to (`Ability.classes`). ]]
local RANGER = { "Ranger" }
local WARDEN = { "Warden" }
local ARCANIST = { "Arcanist" }
local ASSASSIN = { "Assassin" }
--[[ The blade cards that are true of any swing (faster, wider, further,
     harder on the badly hurt, and opening what it strikes): both melee
     classes draw them. The rest of the blade cards speak of the Warden's
     sword, slam or guard and stay his. ]]
local MELEE = { "Warden", "Assassin" }

local abilities: { Ability } = {
	--[[ Arrow skills: how many arrows, where they go, how they fly. ]]
	{
		id = "Multishot",
		name = "Multishot",
		description = "Fire extra arrows after each shot. Repeats deal 50% damage.",
		category = "Count",
		group = "arrow",
		rarity = "Legendary",
		--[[ Extra volleys, each a beat behind the last along the same aim. ]]
		levels = { 1, 2, 3 },
		stats = { "+1 arrow", "+2 arrows", "+3 arrows" },
		icon = "multishot",
		classes = RANGER,
	},
	{
		id = "Ricochet",
		name = "Ricochet",
		description = "Arrows bounce to a nearby enemy.",
		category = "OnHit",
		group = "arrow",
		rarity = "Epic",
		levels = { 2, 3, 4 },
		stats = { "2 bounces", "3 bounces", "4 bounces" },
		icon = "ricochet",
		classes = RANGER,
	},
	{
		id = "FrontArrow",
		name = "Front Arrow",
		description = "Fire extra arrows beside the first. Extras deal 40% damage.",
		category = "Count",
		group = "arrow",
		rarity = "Epic",
		--[[ Extra arrows beside the first, in a lane. ]]
		levels = { 1, 2, 3 },
		stats = { "+1 front", "+2 front", "+3 front" },
		icon = "front-arrow",
		classes = RANGER,
	},
	{
		id = "DoubleShot",
		name = "Double Shot",
		description = "Fire a narrow spread. Extra arrows deal 40% damage.",
		category = "Pattern",
		group = "arrow",
		rarity = "Rare",
		--[[ Arrows in the fan. ]]
		levels = { 2, 3 },
		stats = { "2-way spread", "3-way spread" },
		icon = "double-shot",
		classes = RANGER,
	},
	{
		id = "RearArrow",
		name = "Rear Arrow",
		description = "Also fire an arrow behind you.",
		category = "Pattern",
		group = "arrow",
		rarity = "Uncommon",
		levels = { 1, 2 },
		stats = { "+1 rear", "+2 rear" },
		icon = "rear-arrow",
		classes = RANGER,
	},
	{
		id = "SideArrows",
		name = "Side Arrow",
		description = "Also fire arrows to your left and right.",
		category = "Pattern",
		group = "arrow",
		rarity = "Uncommon",
		--[[ Arrows to each side. ]]
		levels = { 1, 2 },
		stats = { "+1 each side", "+2 each side" },
		icon = "side-arrow",
		classes = RANGER,
	},
	{
		id = "DiagonalArrows",
		name = "Diagonal Arrows",
		--[[ The design says 45°. The first pair stays at the footage's
		     measured 30° (`Balance.Projectile.diagonalAngle`); the second
		     level's pair flies at 45°. ]]
		description = "Also fire diagonally. Diagonal arrows deal 40% damage.",
		category = "Pattern",
		group = "arrow",
		rarity = "Rare",
		levels = { 2, 4 },
		stats = { "+2 diagonal", "+4 diagonal" },
		icon = "diagonal-arrows",
		classes = RANGER,
	},
	{
		--[[ The Arcanist's Diagonal Arrows (owner, 2026-10-25): its level adds
		     to Diagonal Arrows' in `AbilityEffects`. ]]
		id = "DiagonalOrbs",
		name = "Diagonal Orbs",
		description = "Also cast diagonally. Diagonal orbs deal 40% damage.",
		category = "Pattern",
		group = "spell",
		rarity = "Rare",
		levels = { 2, 4 },
		stats = { "+2 diagonal", "+4 diagonal" },
		icon = "diagonal-orbs",
		classes = ARCANIST,
	},
	{
		id = "PiercingShot",
		name = "Piercing Shot",
		description = "Arrows pass through enemies.",
		category = "Flight",
		group = "arrow",
		rarity = "Epic",
		--[[ Enemies passed through. "All" is any number a room can hold. ]]
		levels = { 1, 2, 99 },
		stats = { "Pierce 1", "Pierce 2", "Pierce all" },
		icon = "piercing-shot",
		classes = RANGER,
	},
	{
		id = "SwiftArrows",
		name = "Swift Arrows",
		description = "Arrows travel faster.",
		category = "Flight",
		group = "arrow",
		rarity = "Common",
		levels = { 0.12, 0.24, 0.36, 0.48, 0.6 },
		stats = { "+12% speed", "+24% speed", "+36% speed", "+48% speed", "+60% speed" },
		icon = "swift-arrows",
		classes = RANGER,
		--[[ Out of rotation (owner, 2026-10-25: cut after the class run-throughs). ]]
		benched = true,
	},
	{
		id = "LongShot",
		name = "Long Shot",
		description = "Damage rises with distance travelled.",
		category = "OnHit",
		group = "arrow",
		rarity = "Uncommon",
		--[[ Extra damage at `Balance.Projectile.farRange` and beyond, rising
		     evenly from nothing at point blank. ]]
		levels = { 0.06, 0.13, 0.19 },
		stats = { "+6% far dmg", "+13% far dmg", "+19% far dmg" },
		icon = "long-shot",
		classes = RANGER,
		--[[ Out of rotation (owner, 2026-10-25: cut after the class run-throughs). ]]
		benched = true,
	},
	{
		id = "BouncyWall",
		name = "Bouncy Wall",
		description = "Arrows bounce off walls.",
		category = "Flight",
		group = "arrow",
		rarity = "Uncommon",
		levels = { 1, 2 },
		stats = { "1 wall bounce", "2 wall bounces" },
		icon = "bouncy-wall",
		classes = RANGER,
	},
	--[[ Turn rate in degrees a second: enough to bend a shot onto a target
	     that stepped aside, not enough to turn one round. Excludes Bouncy
	     Wall — a homing arrow curves back at the wall it just left. ]]
	{
		id = "TrackingEye",
		name = "Homing Orbs",
		description = "Orbs curve toward the nearest enemy.",
		category = "Flight",
		group = "spell",
		rarity = "Legendary",
		levels = { 540 },
		stats = { "Homing" },
		icon = "homing-orbs",
		excludes = { "BouncyWall" },
		--[[ The Arcanist's, as "Homing Orbs" (2026-10-23); its id stays
		     Tracking Eye's, the mechanic it always was. Legendary since
		     Meteor became his Mythic. ]]
		classes = { "Arcanist" },
	},
	--[[ The Ranger's Mythic: a second bow, so twice the shots. The level is
	     the extra attack speed as a fraction — 1 halves the cooldown. ]]
	{
		id = "DualBows",
		name = "Dual Bows",
		description = "A second bow. Twice the attack speed.",
		category = "Stats",
		group = "arrow",
		rarity = "Mythic",
		levels = { 1 },
		stats = { "x2 atk spd" },
		icon = "dual-bows",
		classes = { "Ranger" },
		--[[ A Twig Bow in each hand, firing in turn, from the owner's Dual
		     Bows kit (2026-10-23). ]]
		weapon = "TwigBowDual",
	},

	--[[ Power skills. ]]
	{
		id = "DeadlyStrike",
		name = "Deadly Strike",
		description = "Critical hits deal more damage.",
		category = "OnHit",
		group = "power",
		rarity = "Rare",
		--[[ Added to the crit multiplier, `Balance.Player.critMultiplier`. ]]
		levels = { 2, 4, 6 },
		stats = { "+200% crit dmg", "+400% crit dmg", "+600% crit dmg" },
		icon = "deadly-strike",
		--[[ Out of rotation (owner, 2026-12-05: "take out the crit cards", then
		     "Just remove the crit cards"): every hit still has the base crit
		     chance and damage (`Balance.Player.critChance`). ]]
		benched = true,
	},
	{
		id = "Overdraw",
		name = "Overdraw",
		description = "Stand still to charge a stronger shot.",
		category = "Stats",
		group = "power",
		rarity = "Epic",
		--[[ Extra damage once fully charged; the charge builds over
		     `Balance.Player.overdrawRamp` seconds of standing still. ]]
		levels = { 0.28, 0.56, 0.84 },
		stats = { "+28% charged", "+56% charged", "+84% charged" },
		icon = "overdraw",
		classes = RANGER,
		--[[ Sniper Shot took its place (owner, 2026-11-13: "sniper shot
		     should replace overdraw"). ]]
		benched = true,
	},
	{
		id = "Strength",
		name = "Strength",
		description = "Raise attack damage.",
		category = "Stats",
		group = "power",
		rarity = "Common",
		levels = { 0.08, 0.16, 0.24, 0.32, 0.4 },
		stats = { "+8% ATK", "+16% ATK", "+24% ATK", "+32% ATK", "+40% ATK" },
		icon = "strength",
		--[[ The Arcanist draws Intellect, the same card under its own name. ]]
		classes = { "Ranger", "Warden", "Assassin" },
	},
	{
		--[[ The Arcanist's Strength (owner, 2026-10-25: "make the arcanist
		     class have intellect instead of strength, it will function the
		     same way"): its level adds to Strength's in `AbilityEffects`. ]]
		id = "Intellect",
		name = "Intellect",
		description = "Raise spell damage.",
		category = "Stats",
		group = "power",
		rarity = "Common",
		levels = { 0.08, 0.16, 0.24, 0.32, 0.4 },
		stats = { "+8% ATK", "+16% ATK", "+24% ATK", "+32% ATK", "+40% ATK" },
		icon = "intellect",
		classes = ARCANIST,
	},
	{
		id = "Precision",
		name = "Precision",
		description = "Raise critical hit chance.",
		category = "Stats",
		group = "power",
		rarity = "Uncommon",
		--[[ Added to the base crit chance, `Balance.Player.critChance`. ]]
		levels = { 0.04, 0.08, 0.12, 0.16, 0.2 },
		stats = { "+4% crit", "+8% crit", "+12% crit", "+16% crit", "+20% crit" },
		icon = "precision",
		--[[ Out of rotation (owner, 2026-12-05: "take out the crit cards", then
		     "Just remove the crit cards"): every hit still has the base crit
		     chance and damage (`Balance.Player.critChance`). ]]
		benched = true,
	},

	--[[ Element skills: what a hit does beyond its damage. ]]
	{
		id = "Blaze",
		name = "Blaze",
		description = "Your hits set enemies on fire.",
		category = "OnHit",
		group = "element",
		rarity = "Rare",
		--[[ Seconds a burn lasts. How hard it burns is `Balance.Burn.rate`. ]]
		levels = { 2, 3, 4 },
		stats = { "Burn 2s", "Burn 3s", "Burn 4s" },
		icon = "blaze",
	},
	{
		id = "BlastArrows",
		name = "Blast Arrows",
		description = "Arrows explode on impact.",
		category = "OnHit",
		group = "element",
		rarity = "Epic",
		--[[ Blast radius in studs, at half the arrow's damage. ]]
		levels = { 3, 4.5, 6 },
		stats = { "Small blast", "Medium blast", "Large blast" },
		icon = "blast-arrows",
		classes = RANGER,
	},
	{
		id = "SoulChain",
		name = "Soul Chain",
		description = "Hits link nearby enemies to share damage.",
		category = "OnHit",
		group = "element",
		rarity = "Legendary",
		--[[ Enemies in the link, counting the one hit. The others take
		     `Balance.Projectile.linkShare` of the hit. ]]
		levels = { 2, 3, 4 },
		stats = { "Link 2", "Link 3", "Link 4" },
		icon = "soul-chain",
		--[[ Every class (owner, 2026-10-25): a melee blow links as an arrow does
		     (`Combat/SoulLink`). ]]
	},

	--[[ Mobility skills. ]]
	{
		id = "Momentum",
		name = "Momentum",
		--[[ Move-or-shoot means nothing fires on the move, so the speed is
		     banked by moving and spent on the shots after you stop: see
		     `Balance.Player.momentum`. ]]
		description = "Attack speed rises while moving.",
		category = "Stats",
		group = "mobility",
		rarity = "Rare",
		levels = { 0.08, 0.16, 0.24 },
		stats = { "+8% atk spd", "+16% atk spd", "+24% atk spd" },
		icon = "momentum",
		--[[ Out of rotation (owner, 2026-10-24: "take the momentum upgrade
		     out of rotation"). ]]
		benched = true,
	},
	{
		id = "Agility",
		name = "Agility",
		description = "Chance to dodge attacks.",
		category = "Defensive",
		group = "mobility",
		rarity = "Uncommon",
		levels = { 0.03, 0.06, 0.1, 0.13, 0.16 },
		stats = { "+3% dodge", "+6% dodge", "+10% dodge", "+13% dodge", "+16% dodge" },
		icon = "agility",
		--[[ Out of rotation (owner, 2026-10-25: cut after the class run-throughs). ]]
		benched = true,
	},
	{
		id = "Lightfoot",
		name = "Lightfoot",
		description = "Move faster.",
		category = "Defensive",
		group = "mobility",
		rarity = "Common",
		levels = { 0.06, 0.13, 0.19 },
		stats = { "+6% move spd", "+13% move spd", "+19% move spd" },
		icon = "lightfoot",
	},

	--[[ Vital skills. ]]
	{
		id = "Vitality",
		name = "Vitality",
		description = "Raise max HP.",
		category = "Defensive",
		group = "vital",
		rarity = "Common",
		levels = { 0.08, 0.16, 0.24, 0.32, 0.4 },
		stats = { "+8% max HP", "+16% max HP", "+24% max HP", "+32% max HP", "+40% max HP" },
		icon = "vitality",
	},
	{
		id = "Mending",
		name = "Mending",
		description = "Regenerate HP over time.",
		category = "Defensive",
		group = "vital",
		rarity = "Uncommon",
		--[[ Share of max health a second. ]]
		levels = { 0.008, 0.016, 0.024 },
		stats = { "0.8% HP/s", "1.6% HP/s", "2.4% HP/s" },
		icon = "mending",
		--[[ Out of rotation (owner, 2026-10-25: cut after the class run-throughs). ]]
		benched = true,
	},
	{
		id = "Bloodthirst",
		name = "Bloodthirst",
		description = "Heal a little on every kill.",
		category = "Defensive",
		group = "vital",
		rarity = "Rare",
		--[[ Share of max health per kill. ]]
		levels = { 0.016, 0.032, 0.048 },
		stats = { "Heal 1.6%", "Heal 3.2%", "Heal 4.8%" },
		icon = "bloodthirst",
	},
	{
		id = "SecondWind",
		name = "Second Wind",
		description = "Revive once with 40% of your max HP.",
		category = "Defensive",
		group = "vital",
		rarity = "Mythic",
		--[[ Share of max health it revives with. Once per run; a second copy
		     would make death optional. ]]
		levels = { 0.4 },
		stats = { "1 revive" },
		icon = "second-wind",
		--[[ Out of the cards (owner, 2026-12-05: "take second wind out of the
		     cards"); its revive stays in place. ]]
		benched = true,
	},

	--[[ Not a skill: the heal an Angel offers, and what fills a hand when
	     the pool runs short. Never dealt by rarity. ]]
	{
		id = "Heal",
		name = "Heal",
		description = "Restore some of your health now.",
		category = "Defensive",
		group = "vital",
		rarity = "Common",
		levels = { 0.24 },
		stats = { "Heal 24%" },
		icon = "heal",
		instant = true,
		filler = true,
	},

	--[[ The Warden's cards (docs/CLASS-CARDS.md, 2026-10-23): its greatsword
	     and its guard. Built on `Combat/MeleeSystem`. ]]
	{
		id = "QuickHands",
		name = "Quick Hands",
		description = "Swing faster.",
		category = "Stats",
		group = "blade",
		rarity = "Common",
		levels = { 0.08, 0.16, 0.24 },
		stats = { "+8% atk spd", "+16% atk spd", "+24% atk spd" },
		icon = "quick-hands",
		classes = MELEE,
	},
	{
		id = "IronSkin",
		name = "Iron Skin",
		description = "Take less damage.",
		category = "Defensive",
		group = "vital",
		rarity = "Common",
		levels = { 0.06, 0.13, 0.19 },
		stats = { "-6% dmg taken", "-13% dmg taken", "-19% dmg taken" },
		icon = "iron-skin",
		classes = WARDEN,
		--[[ Out of rotation (owner, 2026-10-25: cut after the class run-throughs). ]]
		benched = true,
	},
	{
		id = "Cleave",
		name = "Cleave",
		description = "Your swing is wider.",
		category = "Stats",
		group = "blade",
		rarity = "Uncommon",
		levels = { 0.12, 0.24, 0.36 },
		stats = { "+12% width", "+24% width", "+36% width" },
		icon = "cleave",
		classes = MELEE,
	},
	{
		id = "LongReach",
		name = "Long Reach",
		description = "Strike from further away.",
		category = "Stats",
		group = "blade",
		rarity = "Uncommon",
		levels = { 1.2, 2.4, 3.6 },
		stats = { "+1.2 reach", "+2.4 reach", "+3.6 reach" },
		icon = "long-reach",
		classes = MELEE,
	},
	{
		id = "Steadfast",
		name = "Steadfast",
		description = "Your guard lingers after each swing.",
		category = "Defensive",
		group = "vital",
		rarity = "Uncommon",
		levels = { 0.25, 0.5 },
		stats = { "+0.25s guard", "+0.5s guard" },
		icon = "steadfast",
		classes = WARDEN,
		--[[ Out of rotation (owner, 2026-10-25: cut after the class run-throughs). ]]
		benched = true,
	},
	{
		id = "HeavyBlade",
		name = "Heavy Blade",
		description = "Your slam, the third blow, hits harder.",
		category = "Stats",
		group = "blade",
		rarity = "Rare",
		levels = { 0.32, 0.64, 0.96 },
		stats = { "+32% slam", "+64% slam", "+96% slam" },
		icon = "heavy-blade",
		classes = WARDEN,
	},
	{
		id = "Bloodletting",
		name = "Bloodletting",
		description = "Your blows heal you.",
		category = "Defensive",
		group = "vital",
		rarity = "Rare",
		levels = { 0.024, 0.048, 0.072 },
		stats = { "2.4% lifesteal", "4.8% lifesteal", "7.2% lifesteal" },
		icon = "bloodletting",
		classes = WARDEN,
		--[[ Out of rotation (owner, 2026-10-25: cut after the class run-throughs). ]]
		benched = true,
	},
	{
		id = "Execute",
		name = "Execute",
		description = "Blows hit harder on badly hurt enemies.",
		category = "Stats",
		group = "blade",
		rarity = "Legendary",
		levels = { 0.4, 0.8 },
		stats = { "+40% under 30% HP", "+80% under 30% HP" },
		icon = "execute",
		classes = MELEE,
	},
	--[[ The Warden's new cards (owner, 2026-10-25, from the ideas offered
	     after Iron Skin, Steadfast and Bloodletting were benched). ]]
	{
		id = "Whirlwind",
		name = "Whirlwind",
		description = "Every few swings, spin and hit everything around you.",
		category = "Pattern",
		group = "blade",
		rarity = "Epic",
		--[[ The share of swings that spin, so the levels rise as the cards
		     must: one in 4, then one in 3 (`Balance.Player.whirlwind`). ]]
		levels = { 0.25, 0.34 },
		stats = { "Every 4th swing", "Every 3rd swing" },
		icon = "whirlwind",
		classes = WARDEN,
	},
	{
		id = "Shockwave",
		name = "Shockwave",
		description = "Your slam sends a wave rolling forward along the ground.",
		category = "OnHit",
		group = "blade",
		rarity = "Rare",
		--[[ Studs the wave runs past the slam (`Balance.Player.shockwave`). ]]
		levels = { 8, 12, 16 },
		stats = { "Short wave", "Medium wave", "Long wave" },
		icon = "shockwave",
		classes = WARDEN,
	},
	{
		id = "BattleCry",
		name = "Battle Cry",
		description = "Each kill quickens your swings for a few seconds, stacking.",
		category = "OnKill",
		group = "blade",
		rarity = "Legendary",
		--[[ Attack speed per stack (`Balance.Player.battleCry`). ]]
		levels = { 0.04, 0.08 },
		stats = { "+4% atk spd per kill", "+8% atk spd per kill" },
		icon = "battle-cry",
		classes = WARDEN,
	},
	{
		id = "Parry",
		name = "Parry",
		description = "Your swings knock enemy shots out of the air.",
		category = "Defensive",
		group = "blade",
		rarity = "Epic",
		--[[ 1: the side blows parry; 2: the slam too. ]]
		levels = { 1, 2 },
		stats = { "Swings parry", "Slam parries too" },
		icon = "parry",
		classes = WARDEN,
	},

	--[[ The Arcanist's cards (docs/CLASS-CARDS.md, 2026-10-23): its orbs.
	     Several are a Ranger mechanic under a spell's name. ]]
	{
		id = "BiggerOrbs",
		name = "Bigger Orbs",
		description = "Your orbs' blast is larger.",
		category = "OnHit",
		group = "spell",
		rarity = "Common",
		levels = { 0.12, 0.24, 0.36 },
		stats = { "+12% blast", "+24% blast", "+36% blast" },
		icon = "bigger-orbs",
		classes = ARCANIST,
	},
	{
		id = "ManaFlow",
		name = "Mana Flow",
		description = "Cast faster.",
		category = "Stats",
		group = "spell",
		rarity = "Common",
		levels = { 0.1, 0.2, 0.3 },
		stats = { "+10% atk spd", "+20% atk spd", "+30% atk spd" },
		icon = "mana-flow",
		classes = ARCANIST,
	},
	{
		id = "TwinCast",
		name = "Twin Cast",
		description = "Cast extra orbs beside the first. Extras deal 40% damage.",
		category = "Count",
		group = "spell",
		rarity = "Rare",
		levels = { 1, 2 },
		stats = { "+1 orb", "+2 orbs" },
		icon = "twin-cast",
		classes = ARCANIST,
	},
	{
		id = "ArcaneEcho",
		name = "Arcane Echo",
		description = "Repeat each cast. Echoes deal 40% damage.",
		category = "Count",
		group = "spell",
		rarity = "Rare",
		levels = { 1, 2 },
		stats = { "+1 echo", "+2 echoes" },
		icon = "arcane-echo",
		classes = ARCANIST,
	},
	{
		id = "SpellPierce",
		name = "Spell Pierce",
		description = "Orbs pass through enemies.",
		category = "Flight",
		group = "spell",
		rarity = "Rare",
		levels = { 1, 2 },
		stats = { "Pierce 1", "Pierce 2" },
		icon = "spell-pierce",
		classes = ARCANIST,
	},
	{
		id = "ChainLightning",
		name = "Chain Lightning",
		description = "A hit arcs on to the next enemy.",
		category = "OnHit",
		group = "spell",
		rarity = "Epic",
		levels = { 2, 3 },
		stats = { "Arcs to 2", "Arcs to 3" },
		icon = "chain-lightning",
		classes = ARCANIST,
	},
	--[[ The Arcanist's Mythic (owner, 2026-10-23): every fifth cast also
	     calls a meteor down on its target (`Balance.Player.meteor`,
	     `Combat/AreaStrikes`). ]]
	{
		id = "Meteor",
		name = "Meteor",
		description = "Every 5th cast calls down a meteor on the target.",
		category = "OnHit",
		group = "spell",
		rarity = "Mythic",
		levels = { 1 },
		stats = { "Meteor every 5th cast" },
		icon = "meteor",
		classes = ARCANIST,
	},
	--[[ The Warden's Mythic (owner, 2026-10-23: "Your dash ends in a
	     leaping slam that leaves cracked ground, which erupts for damage
	     for 3s"; `Balance.Player.earthbreaker`). ]]
	{
		id = "Earthbreaker",
		name = "Earthbreaker",
		description = "Your dash ends in a leaping slam; the cracked ground erupts for 3s.",
		category = "Defensive",
		group = "blade",
		rarity = "Mythic",
		levels = { 1 },
		stats = { "Dash slam + cracks" },
		icon = "earthbreaker",
		classes = WARDEN,
	},

	--[[ The class upgrades the owner picked from docs/UPGRADES-BRAINSTORM.md
	     (2026-10-27): build-defining cards, each drawn big in the game
	     (`Combat/ClassUpgrades`, `Fx/Upgrades/*BuildFx`). Numbers in
	     `Balance.Player` and kept modest: pets and weapons carry the power. ]]
	{
		id = "PhoenixArrow",
		name = "Phoenix Arrow",
		description = "Every 8th arrow is a phoenix that burns through everything.",
		category = "OnHit",
		group = "arrow",
		rarity = "Mythic",
		levels = { 1 },
		stats = { "Phoenix every 8th shot" },
		icon = "phoenix-arrow",
		classes = RANGER,
	},
	{
		id = "RainOfArrows",
		name = "Rain of Arrows",
		description = "Every 6th shot calls a rain of arrows on the target.",
		category = "OnHit",
		group = "arrow",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "12 arrows every 6th shot" },
		icon = "rain-of-arrows",
		classes = RANGER,
	},
	{
		id = "BlackHole",
		name = "Black Hole",
		description = "Every 7th orb becomes a black hole that drags, then implodes.",
		category = "OnHit",
		group = "spell",
		rarity = "Mythic",
		levels = { 1 },
		stats = { "Black hole every 7th cast" },
		icon = "black-hole",
		classes = ARCANIST,
	},
	{
		id = "ElementalOrbs",
		name = "Elemental Orbs",
		description = "Orbs cycle fire, ice and lightning: burn, slow, chain.",
		category = "OnHit",
		group = "spell",
		rarity = "Epic",
		levels = { 1 },
		stats = { "Burn, slow, chain" },
		icon = "elemental-orbs",
		classes = ARCANIST,
	},
	{
		id = "ArcaneTurret",
		name = "Arcane Turret",
		description = "Every 10s a crystal appears beside you and casts orbs.",
		category = "Count",
		group = "spell",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Crystal for 6s every 10s" },
		icon = "arcane-turret",
		classes = ARCANIST,
	},
	{
		id = "TitansGrip",
		name = "Titan's Grip",
		description = "Your sword doubles in size; every slam shakes the room.",
		category = "Pattern",
		group = "blade",
		rarity = "Mythic",
		--[[ The swing's reach and the slam's size, as a multiplier. ]]
		levels = { 2 },
		stats = { "2x sword size" },
		icon = "titans-grip",
		classes = WARDEN,
	},
	{
		id = "CounterStrike",
		name = "Counter Strike",
		description = "Getting hit makes your next swing deal triple damage.",
		category = "Defensive",
		group = "blade",
		rarity = "Epic",
		--[[ The charged swing's damage, as a multiplier. ]]
		levels = { 3 },
		stats = { "3x next swing" },
		icon = "counter-strike",
		classes = WARDEN,
	},

	--[[ The class cards of 2026-11-13 (owner's pick C, docs/CLASS-CARDS.md):
	     every class a ladder of four class upgrades, Rare to Mythic, and the
	     pools evened out. Numbers in `Balance.Player`, kept small. ]]
	{
		id = "SniperShot",
		name = "Sniper Shot",
		description = "Standing still readies a sniper arrow that pierces all and crits.",
		category = "OnHit",
		group = "arrow",
		rarity = "Rare",
		levels = { 1 },
		stats = { "Sniper arrow every 3s" },
		icon = "sniper-shot",
		classes = RANGER,
	},
	{
		id = "SplitShot",
		name = "Split Shot",
		description = "An arrow that kills splits into 3. Splinters deal 40% damage.",
		category = "OnKill",
		group = "arrow",
		rarity = "Epic",
		levels = { 1 },
		stats = { "Kills split into 3" },
		icon = "split-shot",
		classes = RANGER,
	},
	{
		id = "WindArrows",
		name = "Wind Arrows",
		description = "Arrows knock enemies back twice as far and blow shots away.",
		category = "OnHit",
		group = "arrow",
		rarity = "Uncommon",
		--[[ Extra knockback, as a share of a hit's own. ]]
		levels = { 1 },
		stats = { "2x knockback" },
		icon = "wind-arrows",
		classes = RANGER,
	},
	{
		id = "ManaSurge",
		name = "Mana Surge",
		description = "A kill charges your staff: the next cast is bigger, +50% damage.",
		category = "OnKill",
		group = "spell",
		rarity = "Rare",
		levels = { 1 },
		stats = { "Kill: next cast +50%" },
		icon = "mana-surge",
		classes = ARCANIST,
	},
	{
		id = "FrostOrb",
		name = "Frost Orb",
		description = "Your orbs chill what they hit, slowing it for 2s.",
		category = "OnHit",
		group = "spell",
		rarity = "Uncommon",
		--[[ How much slower a chilled enemy moves. ]]
		levels = { 0.25, 0.4 },
		stats = { "25% slow", "40% slow" },
		icon = "frost-orb",
		classes = ARCANIST,
	},
	{
		id = "ArcaneShield",
		name = "Arcane Shield",
		description = "A shield blocks one hit, then comes back.",
		category = "Defensive",
		group = "spell",
		rarity = "Uncommon",
		--[[ How fast a spent shield comes back: shields a second, so a level
		     up is a bigger number (10 s, then about 7). ]]
		levels = { 0.1, 0.15 },
		stats = { "Back every 10s", "Back every 7s" },
		icon = "arcane-shield",
		classes = ARCANIST,
	},
	{
		id = "ShieldThrow",
		name = "Shield Throw",
		description = "Your dash throws a shield that bounces between 3 enemies (50%).",
		category = "Defensive",
		group = "blade",
		rarity = "Rare",
		levels = { 1 },
		stats = { "Dash: shield hits 3" },
		icon = "shield-throw",
		classes = WARDEN,
	},
	{
		id = "BladeStorm",
		name = "Blade Storm",
		description = "Every 5th swing throws a spinning sword out and back (70%).",
		category = "Pattern",
		group = "blade",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Sword every 5th swing" },
		icon = "blade-storm",
		classes = WARDEN,
	},
	{
		id = "Sunder",
		name = "Sunder",
		description = "Enemies you strike take more damage from everything for 3s.",
		category = "OnHit",
		group = "blade",
		rarity = "Rare",
		levels = { 0.1, 0.2 },
		stats = { "+10% damage taken", "+20% damage taken" },
		icon = "sunder",
		classes = MELEE,
	},
	--[[ Wave 2's last five (docs/CLASS-CARDS.md; owner, 2026-11-26: "As
	     written (B)"): the Warden's Echo Slash and Riposte, the Arcanist's
	     Split Orb, Gravity Well and Orbiting Orb. The doc's numbers, at
	     the 2026-10-25 cut (x0.8). The rest in `Balance.Player.waveTwo`. ]]
	{
		id = "EchoSlash",
		name = "Echo Slash",
		description = "Every blow strikes again a moment later.",
		category = "OnHit",
		group = "blade",
		rarity = "Epic",
		--[[ The echo's share of the blow. ]]
		levels = { 0.32, 0.48 },
		stats = { "Echo at 32%", "Echo at 48%" },
		icon = "echo-slash",
		classes = WARDEN,
	},
	{
		id = "Riposte",
		name = "Riposte",
		description = "Shots that hit you mid-swing fly back at their shooter.",
		category = "Defensive",
		group = "blade",
		rarity = "Legendary",
		--[[ The thrown-back shot's damage, times the Warden's. ]]
		levels = { 0.8 },
		stats = { "Shots back at 80%" },
		icon = "riposte",
		classes = WARDEN,
	},
	{
		id = "SplitOrb",
		name = "Split Orb",
		description = "Orbs burst into shards on hit. Shards deal 24% damage.",
		category = "OnHit",
		group = "spell",
		rarity = "Epic",
		--[[ How many shards. ]]
		levels = { 3, 5 },
		stats = { "3 shards", "5 shards" },
		icon = "split-orb",
		classes = ARCANIST,
	},
	{
		id = "GravityWell",
		name = "Gravity Well",
		description = "Your orbs' blasts pull nearby enemies in.",
		category = "OnHit",
		group = "spell",
		rarity = "Legendary",
		--[[ Studs a blast pulls an enemy in. ]]
		levels = { 3.5 },
		stats = { "Blasts pull enemies in" },
		icon = "gravity-well",
		classes = ARCANIST,
	},
	{
		id = "OrbitingOrb",
		name = "Orbiting Orb",
		description = "Orbs circle you and strike what they touch (30%).",
		category = "Pattern",
		group = "spell",
		rarity = "Legendary",
		--[[ How many orbs circle. ]]
		levels = { 1, 2 },
		stats = { "1 orb", "2 orbs" },
		icon = "orbiting-orb",
		classes = ARCANIST,
	},
	--[[ Thornwood's six (owner, 2026-11-18: "Build the six new"; the effects
	     Codex wrote for Thornwood's Legendaries and Mythics in October,
	     docs/WEAPONS-THORNWOOD.md). Cards like any other: drafted by their
	     class, and carried by a Thornwood weapon as its `innate`. Each rides
	     machinery that was already there (`Combat/ClassUpgrades.dress`,
	     `Combat/ProjectileSystem`, `Combat/MeleeSystem`); numbers in
	     `Balance.Player.thornwood`. ]]
	{
		id = "WebSnare",
		name = "Web Snare",
		description = "Arrows tangle what they hit in web, slowing it for 2s.",
		category = "OnHit",
		group = "arrow",
		rarity = "Uncommon",
		--[[ How much slower a webbed enemy moves. ]]
		levels = { 0.3, 0.4 },
		stats = { "30% slow", "40% slow" },
		icon = "web-snare",
		classes = RANGER,
	},
	{
		id = "ThornBurst",
		name = "Thorn Burst",
		description = "Every 3rd shot bursts into thorns where it lands, hitting all nearby.",
		category = "OnHit",
		group = "arrow",
		rarity = "Epic",
		--[[ The burst's damage to everything round the mark, as a share of
		     the hit. ]]
		levels = { 0.6, 0.8 },
		stats = { "60% burst", "80% burst" },
		icon = "thorn-burst",
		classes = RANGER,
	},
	{
		id = "RootHold",
		name = "Root Hold",
		description = "Every 4th cast roots what its orbs hit in place.",
		category = "OnHit",
		group = "spell",
		rarity = "Rare",
		--[[ Seconds held. ]]
		levels = { 1, 1.5 },
		stats = { "Root 1s", "Root 1.5s" },
		icon = "root-hold",
		classes = ARCANIST,
	},
	{
		id = "BurrBlight",
		name = "Burr Blight",
		description = "Orbs poison what they hit. The poison stacks, up to 5 deep.",
		category = "OnHit",
		group = "spell",
		rarity = "Epic",
		--[[ One stack's damage over its three seconds, as a share of the
		     hit. ]]
		levels = { 0.3, 0.4 },
		stats = { "30% poison a stack", "40% poison a stack" },
		icon = "burr-blight",
		classes = ARCANIST,
	},
	{
		id = "BoarRush",
		name = "Boar Rush",
		description = "Your combo's last blow shoves everything it hits far back.",
		category = "OnHit",
		group = "blade",
		rarity = "Uncommon",
		--[[ Extra shove, in shares of a hit's own knockback. Both melee
		     classes': the Warden's slam and the Assassin's double stab,
		     which also keeps the four classes' pools level
		     (`tests/ClassCards.spec`). ]]
		levels = { 1.5, 2.5 },
		stats = { "+150% shove", "+250% shove" },
		icon = "boar-rush",
		classes = MELEE,
	},
	{
		id = "RuinCracks",
		name = "Ruin Cracks",
		description = "Your combo's last blow cracks what it hits: it takes more damage for 4s.",
		category = "OnHit",
		group = "blade",
		rarity = "Epic",
		levels = { 0.3, 0.4 },
		stats = { "+30% damage taken", "+40% damage taken" },
		icon = "ruin-cracks",
		classes = MELEE,
	},
	--[[ The Assassin's own (owner, 2026-11-15: yes to the ten of
	     docs/CARD-IDEAS.md as put to them; docs/CLASS-CARDS.md). Dagger
	     cards: they speak of the double stab, the dash that cuts and the
	     strikes of a class that fights at arm's length. Numbers in
	     `Balance.Player.assassin`. ]]
	{
		id = "TwinFangs",
		name = "Twin Fangs",
		description = "Your double stab hits harder.",
		category = "Stats",
		group = "dagger",
		rarity = "Common",
		levels = { 0.3, 0.6, 0.9 },
		stats = { "+30% stab", "+60% stab", "+90% stab" },
		icon = "twin-fangs",
		classes = ASSASSIN,
	},
	{
		id = "Backstab",
		name = "Backstab",
		description = "Hit harder from behind an enemy.",
		category = "OnHit",
		group = "dagger",
		rarity = "Uncommon",
		levels = { 0.3, 0.55, 0.8 },
		stats = { "+30% from behind", "+55% from behind", "+80% from behind" },
		icon = "backstab",
		classes = ASSASSIN,
	},
	{
		id = "Quickstep",
		name = "Quickstep",
		description = "A kill brings your dash back sooner.",
		category = "OnKill",
		group = "dagger",
		rarity = "Uncommon",
		--[[ Seconds off the wait, a kill. ]]
		levels = { 0.5, 1 },
		stats = { "-0.5s a kill", "-1s a kill" },
		icon = "quickstep",
		classes = ASSASSIN,
	},
	{
		id = "SerratedEdge",
		name = "Serrated Edge",
		description = "A crit makes the enemy take more damage for 3s.",
		category = "OnHit",
		group = "dagger",
		rarity = "Rare",
		levels = { 0.15, 0.25 },
		stats = { "+15% damage taken", "+25% damage taken" },
		icon = "serrated-edge",
		classes = ASSASSIN,
	},
	{
		id = "Bleed",
		name = "Bleed",
		description = "Your strikes stack a bleed, up to 5 deep.",
		category = "OnHit",
		group = "dagger",
		rarity = "Rare",
		--[[ A strike's share dealt each second, for each cut held. ]]
		levels = { 0.03, 0.05, 0.07 },
		stats = { "3% a second", "5% a second", "7% a second" },
		icon = "bleed",
		classes = ASSASSIN,
	},
	{
		id = "PoisonTrail",
		name = "Poison Trail",
		description = "Your dash leaves a cloud of poison behind.",
		category = "Pattern",
		group = "dagger",
		rarity = "Rare",
		--[[ Seconds the cloud stays. ]]
		levels = { 1.5, 2.5 },
		stats = { "1.5s cloud", "2.5s cloud" },
		icon = "poison-trail",
		classes = ASSASSIN,
	},
	{
		id = "FanOfKnives",
		name = "Fan of Knives",
		description = "Every 4th strike throws a fan of knives (35%).",
		category = "Pattern",
		group = "dagger",
		rarity = "Epic",
		levels = { 5, 7 },
		stats = { "5 knives", "7 knives" },
		icon = "fan-of-knives",
		classes = ASSASSIN,
	},
	{
		id = "DeathMark",
		name = "Death Mark",
		description = "One enemy is marked and takes more. Kill it and the mark jumps.",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 0.35 },
		stats = { "+35% to the marked" },
		icon = "death-mark",
		classes = ASSASSIN,
	},
	{
		id = "PhantomBlades",
		name = "Phantom Blades",
		description = "Ghost daggers circle you and cut what they touch (30%).",
		category = "Pattern",
		group = "dagger",
		rarity = "Legendary",
		levels = { 2, 3 },
		stats = { "2 blades", "3 blades" },
		icon = "phantom-blades",
		classes = ASSASSIN,
	},
	{
		id = "ThousandCuts",
		name = "Thousand Cuts",
		description = "Every 10s shadows strike up to 8 enemies in turn (120%).",
		category = "Pattern",
		group = "dagger",
		rarity = "Mythic",
		levels = { 1 },
		stats = { "Shadows every 10s" },
		icon = "thousand-cuts",
		classes = ASSASSIN,
	},
	--[[ The themed sets' daggers' own effects (owner, 2026-11-18;
	     docs/CLASS-CARDS.md "The themed daggers' seven"): each carried by
	     its dagger alone and never dealt. Numbers past the card's are in
	     `Balance.Player.daggers`. ]]
	{
		id = "WishingStar",
		name = "Wishing Star",
		description = "Every 5th strike drops a wishing star that bursts round the enemy (80%).",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 0.8 },
		stats = { "80% star burst" },
		icon = "wishing-star",
		classes = ASSASSIN,
		weaponOnly = true,
	},
	{
		id = "SpurRowel",
		name = "Spur Rowel",
		description = "The double stab flings a spur that bounces between 3 enemies (50%).",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 3 },
		stats = { "3 bounces" },
		icon = "spur-rowel",
		classes = ASSASSIN,
		weaponOnly = true,
	},
	{
		id = "SplashWave",
		name = "Splash Wave",
		description = "Every 3rd strike splashes the enemies round it (40%) and slows them.",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 0.4 },
		stats = { "40% splash, slows" },
		icon = "splash-wave",
		classes = ASSASSIN,
		weaponOnly = true,
	},
	{
		id = "ComboCounter",
		name = "Combo Counter",
		description = "Each strike that lands adds +3% damage, up to +30%. Getting hit resets it.",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 0.3 },
		stats = { "Up to +30% ATK" },
		icon = "combo-counter",
		classes = ASSASSIN,
		weaponOnly = true,
	},
	{
		id = "CometCrash",
		name = "Comet Crash",
		description = "A strike calls a comet that crashes on the enemy 1.5s later (60%).",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 0.6 },
		stats = { "60% comet" },
		icon = "comet-crash",
		classes = ASSASSIN,
		weaponOnly = true,
	},
	{
		id = "BellChime",
		name = "Bell Chime",
		description = "Every 6th strike rings a bell that holds the enemies near you (40%).",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 0.8 },
		stats = { "Holds 0.8s" },
		icon = "bell-chime",
		classes = ASSASSIN,
		weaponOnly = true,
	},
	{
		id = "LavaBurst",
		name = "Lava Burst",
		description = "The double stab sends lava bursting along the ground, burning enemies (50%).",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 0.5 },
		stats = { "50% lava, burns" },
		icon = "lava-burst",
		classes = ASSASSIN,
		weaponOnly = true,
	},
	--[[ The owner's picks from `docs/CARD-IDEAS.md` (2026-11-03): "i like
	     thornfall, headhunter, ghost quiver, windrunner, twin elements, time
	     dilation, prismatic burst, guard break, bull rush, blood pact,
	     vengeful spirit". Numbers in `Balance.Player`. Guard Break, Blood
	     Pact and Vengeful Spirit are both melee classes' (2026-11-27), as
	     Boar Rush and Ruin Cracks are, which keeps the pools within three. ]]
	{
		id = "Windrunner",
		name = "Windrunner",
		description = "Every shot makes you faster for a moment, stacking up.",
		category = "Stats",
		group = "mobility",
		rarity = "Rare",
		--[[ Move speed per stack, up to `Balance.Player.windrunner`. ]]
		levels = { 0.04, 0.07, 0.1 },
		stats = { "+4% speed a stack", "+7% speed a stack", "+10% speed a stack" },
		icon = "windrunner",
		classes = RANGER,
	},
	{
		id = "Thornfall",
		name = "Thornfall",
		description = "A kill plants arrows that fire out of the body.",
		category = "OnKill",
		group = "arrow",
		rarity = "Epic",
		--[[ Arrows planted. ]]
		levels = { 3, 5 },
		stats = { "3 arrows on a kill", "5 arrows on a kill" },
		icon = "thornfall",
		classes = RANGER,
	},
	{
		id = "Headhunter",
		name = "Headhunter",
		description = "Every so often a shot is a guaranteed critical hit.",
		category = "OnHit",
		group = "power",
		rarity = "Legendary",
		--[[ The share of shots that crit, so the levels rise as a card's
		     must, inverted to "every Nth" as Whirlwind's is. ]]
		levels = { 0.1, 0.143 },
		stats = { "Every 10th shot crits", "Every 7th shot crits" },
		icon = "headhunter",
		classes = RANGER,
	},
	{
		id = "GhostQuiver",
		name = "Ghost Quiver",
		description = "A ghost archer behind you copies every shot.",
		category = "Count",
		group = "arrow",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "A ghost archer" },
		icon = "ghost-quiver",
		classes = RANGER,
	},
	{
		id = "TwinElements",
		name = "Twin Elements",
		description = "Every cast is two orbs: one burns, one chills.",
		category = "Count",
		group = "spell",
		rarity = "Epic",
		levels = { 1 },
		stats = { "A fire and an ice orb" },
		icon = "twin-elements",
		classes = ARCANIST,
	},
	{
		id = "TimeDilation",
		name = "Time Dilation",
		description = "Kills leave a field where enemies crawl.",
		category = "OnHit",
		group = "spell",
		rarity = "Legendary",
		--[[ Seconds the field lasts. ]]
		levels = { 2, 3 },
		stats = { "A slow field for 2s", "A slow field for 3s" },
		icon = "time-dilation",
		classes = ARCANIST,
	},
	{
		id = "PrismaticBurst",
		name = "Prismatic Burst",
		description = "An orb that kills bursts into seeking shards.",
		category = "OnKill",
		group = "spell",
		rarity = "Legendary",
		--[[ Shards. ]]
		levels = { 6 },
		stats = { "6 shards on a kill" },
		icon = "prismatic-burst",
		classes = ARCANIST,
	},
	{
		id = "GuardBreak",
		name = "Guard Break",
		description = "Your combo's last blow throws enemies back and leaves them reeling.",
		category = "Pattern",
		group = "blade",
		rarity = "Uncommon",
		--[[ Studs the slam throws what it hits. ]]
		levels = { 6, 9, 12 },
		stats = { "Throws 6 studs", "Throws 9 studs", "Throws 12 studs" },
		icon = "guard-break",
		classes = MELEE,
	},
	{
		id = "BullRush",
		name = "Bull Rush",
		description = "Your dash runs enemies down and scatters them.",
		category = "Pattern",
		group = "blade",
		rarity = "Rare",
		--[[ Damage multiplier on what the dash runs through. ]]
		levels = { 1, 1.5 },
		stats = { "Dash deals 100%", "Dash deals 150%" },
		icon = "bull-rush",
		classes = WARDEN,
	},
	{
		id = "BloodPact",
		name = "Blood Pact",
		description = "Badly hurt, your blows land far harder.",
		category = "Stats",
		group = "power",
		rarity = "Epic",
		--[[ Extra damage under `Balance.Player.bloodPact.below`. ]]
		levels = { 0.3, 0.5 },
		stats = { "+30% under half HP", "+50% under half HP" },
		icon = "blood-pact",
		classes = MELEE,
	},
	{
		id = "VengefulSpirit",
		name = "Vengeful Spirit",
		description = "An enemy you kill rises as a sword that fights for you.",
		category = "OnKill",
		group = "blade",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "A spirit sword" },
		icon = "vengeful-spirit",
		classes = MELEE,
	},
	--[[ The nineteen left of `docs/CARD-IDEAS.md`'s forty (owner, 2026-11-27:
	     "Build all nineteen"). Numbers in `Balance.Player`. The Warden's are
	     both melee classes' but Colossus (a class Mythic is one class's), and
	     Hunter's Mark and Starfall are the Assassin's too: that keeps the four
	     pools within three (Ranger 37, Arcanist 39, Warden 38, Assassin 36). ]]
	{
		id = "HuntersMark",
		name = "Hunter's Mark",
		description = "The enemy you are aiming at takes more damage from everything.",
		category = "OnHit",
		group = "power",
		rarity = "Uncommon",
		--[[ Extra damage the nearest enemy takes, as Sunder's mark. The Assassin's too:
		     it aims at the nearest enemy just as the Ranger does. ]]
		levels = { 0.1, 0.15, 0.2 },
		stats = { "+10% on your target", "+15% on your target", "+20% on your target" },
		icon = "hunters-mark",
		classes = { "Ranger", "Assassin" },
	},
	{
		id = "PinDown",
		name = "Pin Down",
		description = "Arrows root what they hit, each enemy once every 3s.",
		category = "OnHit",
		group = "arrow",
		rarity = "Rare",
		--[[ Seconds held; a boss is slowed instead. ]]
		levels = { 0.5, 0.8 },
		stats = { "Roots 0.5s", "Roots 0.8s" },
		icon = "pin-down",
		classes = RANGER,
	},
	{
		id = "SerpentArrow",
		name = "Serpent Arrow",
		description = "Arrows weave like a snake and poison what they bite.",
		category = "Flight",
		group = "arrow",
		rarity = "Rare",
		--[[ A poison stack's share of the hit (Burr Blight's); the weave is
		     `Balance.Player.serpent`. ]]
		levels = { 0.15, 0.25 },
		stats = { "15% poison", "25% poison" },
		icon = "serpent-arrow",
		classes = RANGER,
	},
	{
		id = "TrickShot",
		name = "Trick Shot",
		description = "Arrows bounce off a wall and hit harder after it.",
		category = "Flight",
		group = "arrow",
		rarity = "Epic",
		--[[ Extra damage from the first bounce on; it brings a bounce of its own. ]]
		levels = { 0.5, 0.8 },
		stats = { "+50% after a bounce", "+80% after a bounce" },
		icon = "trick-shot",
		classes = RANGER,
	},
	{
		id = "Barrage",
		name = "Barrage",
		description = "Stand still a moment and your next shot fires a fan of arrows too.",
		category = "Pattern",
		group = "arrow",
		rarity = "Epic",
		--[[ Arrows in the fan. ]]
		levels = { 3, 5 },
		stats = { "A fan of 3", "A fan of 5" },
		icon = "barrage",
		classes = RANGER,
	},
	{
		id = "Skyfall",
		name = "Skyfall",
		description = "Every 12th shot you leap out of reach and land in a ring of arrows.",
		category = "Pattern",
		group = "arrow",
		rarity = "Mythic",
		levels = { 1 },
		stats = { "Ring of 16 arrows" },
		icon = "skyfall",
		classes = RANGER,
	},
	{
		id = "Siphon",
		name = "Siphon",
		description = "Every third cast that hits heals you.",
		category = "OnHit",
		group = "vital",
		rarity = "Rare",
		--[[ Share of max health healed. ]]
		levels = { 0.01, 0.015, 0.02 },
		stats = { "Heals 1% HP", "Heals 1.5% HP", "Heals 2% HP" },
		icon = "siphon",
		classes = ARCANIST,
	},
	{
		id = "Overcharge",
		name = "Overcharge",
		description = "Every fourth cast costs a little health and hits much harder.",
		category = "Stats",
		group = "spell",
		rarity = "Rare",
		--[[ The fourth cast's damage multiplier. ]]
		levels = { 1.6, 2 },
		stats = { "4th cast x1.6", "4th cast x2" },
		icon = "overcharge",
		classes = ARCANIST,
	},
	{
		id = "ManaBurn",
		name = "Mana Burn",
		description = "Orbs hit harder the more health an enemy has left.",
		category = "OnHit",
		group = "spell",
		rarity = "Rare",
		--[[ Extra damage against an enemy at full health, less as it falls. ]]
		levels = { 0.25, 0.4 },
		stats = { "Up to +25%", "Up to +40%" },
		icon = "mana-burn",
		classes = ARCANIST,
	},
	{
		id = "RuneCircle",
		name = "Rune Circle",
		description = "Where an orb bursts, a burning rune stays for a moment.",
		category = "OnHit",
		group = "spell",
		rarity = "Epic",
		--[[ Runes burning at once. ]]
		levels = { 2, 3 },
		stats = { "2 runes at once", "3 runes at once" },
		icon = "rune-circle",
		classes = ARCANIST,
	},
	{
		id = "ArcaneTether",
		name = "Arcane Tether",
		description = "An orb ties its target to the nearest enemy: hurt one, hurt both.",
		category = "OnHit",
		group = "spell",
		rarity = "Epic",
		--[[ Share of a blow passed along the tie. ]]
		levels = { 0.3, 0.45 },
		stats = { "30% shared", "45% shared" },
		icon = "arcane-tether",
		classes = ARCANIST,
	},
	{
		id = "Starfall",
		name = "Starfall",
		description = "Meteors fall on the enemies nearest you, on their own.",
		category = "Pattern",
		--[[ "power", not "spell": a spell card is the Arcanist's alone
		     (`tests/ClassCards.spec`), and this one falls for the Assassin
		     too. ]]
		group = "power",
		rarity = "Legendary",
		--[[ Falls a second, so the levels rise, inverted to "every N s" as
		     Headhunter's are. The Assassin's too, which keeps the pools within three. ]]
		levels = { 0.111, 0.143 },
		stats = { "Every 9s", "Every 7s" },
		icon = "starfall",
		classes = { "Arcanist", "Assassin" },
	},
	{
		id = "Singularity",
		name = "Singularity",
		description = "Stand still and a great orb grows; your next cast rolls it out.",
		category = "Pattern",
		group = "spell",
		rarity = "Mythic",
		levels = { 1 },
		stats = { "A rolling orb, 200%" },
		icon = "singularity",
		classes = ARCANIST,
	},
	{
		id = "Bellow",
		name = "Bellow",
		description = "Every fifth blow is a shout that hurts and pushes enemies away.",
		category = "Pattern",
		group = "blade",
		rarity = "Rare",
		--[[ The shout's share of a blow. ]]
		levels = { 0.4, 0.6 },
		stats = { "Shout for 40%", "Shout for 60%" },
		icon = "bellow",
		classes = MELEE,
	},
	{
		id = "StoneSkin",
		name = "Stone Skin",
		description = "Stand still a moment and stone takes the sting out of the next hit.",
		category = "Defensive",
		group = "vital",
		rarity = "Rare",
		--[[ The share of the hit the guard takes off. ]]
		levels = { 0.25, 0.4, 0.55 },
		stats = { "Next hit -25%", "Next hit -40%", "Next hit -55%" },
		icon = "stone-skin",
		classes = MELEE,
	},
	{
		id = "GraveChains",
		name = "Grave Chains",
		description = "Your combo's last blow chains what it hits to the ground.",
		category = "Pattern",
		group = "blade",
		rarity = "Epic",
		--[[ Seconds held; a boss is slowed instead. ]]
		levels = { 1, 1.5 },
		stats = { "Holds 1s", "Holds 1.5s" },
		icon = "grave-chains",
		classes = MELEE,
	},
	{
		id = "BladeCyclone",
		name = "Blade Cyclone",
		description = "Stand still and blades whirl around you, cutting what comes close.",
		category = "Pattern",
		group = "blade",
		rarity = "Epic",
		--[[ Blades whirling. ]]
		levels = { 2, 3 },
		stats = { "2 blades", "3 blades" },
		icon = "blade-cyclone",
		classes = MELEE,
	},
	{
		id = "ReapersHarvest",
		name = "Reaper's Harvest",
		description = "A kill brings your next swing sooner and heals you a little.",
		category = "OnKill",
		group = "blade",
		rarity = "Legendary",
		--[[ How much of the next swing's wait a kill takes off. ]]
		levels = { 0.35, 0.55 },
		stats = { "Swing 35% sooner", "Swing 55% sooner" },
		icon = "reapers-harvest",
		classes = MELEE,
	},
	{
		id = "Colossus",
		name = "Colossus",
		description = "You grow huge and unmovable, and every third slam quakes the room.",
		category = "Stats",
		group = "vital",
		rarity = "Mythic",
		levels = { 1 },
		stats = { "Giant, +40% HP" },
		icon = "colossus",
		classes = WARDEN,
	},
	--[[ The evolutions (docs/EVOLUTIONS.md, the owner's pick of all eight
	     and a gold card dealt face down, 2026-12-05). Two a class. Each is
	     dealt once its pair is held (`evolvesFrom`: the first at its cap)
	     and counts as the pair at their cap plus what it says. ]]
	{
		id = "StarburstVolley",
		name = "Starburst Volley",
		description = "Diagonal arrows hit in full, and every blast is half again as big.",
		category = "OnHit",
		group = "arrow",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Blast + Diagonal" },
		icon = "starburst-volley",
		classes = RANGER,
		evolvesFrom = { "BlastArrows", "DiagonalArrows" },
	},
	{
		id = "SunfirePhoenix",
		name = "Sunfire Phoenix",
		description = "A phoenix every 4th arrow, leaving a wide trail of white fire.",
		category = "OnKill",
		group = "arrow",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Blaze + Phoenix" },
		icon = "sunfire-phoenix",
		classes = RANGER,
		evolvesFrom = { "Blaze", "PhoenixArrow" },
	},
	{
		id = "EventHorizon",
		name = "Event Horizon",
		description = "A black hole every 4th orb, dragging from twice as far.",
		category = "OnHit",
		group = "spell",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Black Hole + Well" },
		icon = "event-horizon",
		classes = ARCANIST,
		evolvesFrom = { "BlackHole", "GravityWell" },
	},
	{
		id = "DeepFreeze",
		name = "Deep Freeze",
		description = "Hit a chilled enemy to freeze it solid. Frozen enemies take +25%.",
		category = "OnHit",
		group = "spell",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Frost + Root" },
		icon = "deep-freeze",
		classes = ARCANIST,
		evolvesFrom = { "FrostOrb", "RootHold" },
	},
	{
		id = "SteelTempest",
		name = "Steel Tempest",
		description = "Every spin flings three swords out in a star, and back.",
		category = "OnHit",
		group = "blade",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Whirlwind + Storm" },
		icon = "steel-tempest",
		classes = WARDEN,
		evolvesFrom = { "Whirlwind", "BladeStorm" },
	},
	{
		id = "Earthsplitter",
		name = "Earthsplitter",
		description = "Your slam's wave is twice as wide, and its crack erupts behind it.",
		category = "OnHit",
		group = "blade",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Shockwave + Heavy" },
		icon = "earthsplitter",
		classes = WARDEN,
		evolvesFrom = { "Shockwave", "HeavyBlade" },
	},
	{
		id = "Hemorrhage",
		name = "Hemorrhage",
		description = "A crit rips every bleed open, dealing all that is left at once.",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Bleed + Serrated" },
		icon = "hemorrhage",
		classes = ASSASSIN,
		evolvesFrom = { "Bleed", "SerratedEdge" },
	},
	{
		id = "BladeHalo",
		name = "Blade Halo",
		description = "Twice the ghost daggers. Every 4th strike flings them out too.",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Phantom + Knives" },
		icon = "blade-halo",
		classes = ASSASSIN,
		evolvesFrom = { "PhantomBlades", "FanOfKnives" },
	},

	--[[ The Legendary evolutions (owner, 2026-12-05: "card evolutions should
	     also work with legendary cards", then "as many as possible"): every
	     Legendary card the draft deals that was not yet in one, each with a
	     partner at its cap. No card is in two evolutions one class can be
	     dealt (`tests/Evolutions.spec`). ]]
	{
		id = "ArrowStorm",
		name = "Arrow Storm",
		description = "A rain of arrows every 3rd shot: twenty, over a wider circle.",
		category = "OnHit",
		group = "arrow",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Multishot + Rain" },
		icon = "arrow-storm",
		classes = RANGER,
		evolvesFrom = { "Multishot", "RainOfArrows" },
	},
	{
		id = "Deadeye",
		name = "Deadeye",
		description = "Every 3rd shot is a guaranteed critical hit.",
		category = "OnHit",
		group = "power",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Sniper + Hunter" },
		icon = "deadeye",
		classes = RANGER,
		--[[ Sniper Shot since Precision was benched (2026-12-05): the two
		     sure hits, made every third shot. ]]
		evolvesFrom = { "SniperShot", "Headhunter" },
	},
	{
		id = "SpectralLegion",
		name = "Spectral Legion",
		description = "Two ghost archers, one each side, copy every shot.",
		category = "OnHit",
		group = "arrow",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Front + Ghost" },
		icon = "spectral-legion",
		classes = RANGER,
		evolvesFrom = { "FrontArrow", "GhostQuiver" },
	},
	{
		id = "TwinTurrets",
		name = "Twin Turrets",
		description = "Two crystals rise at once, one each side, casting twin orbs.",
		category = "OnHit",
		group = "spell",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Twin Cast + Turret" },
		icon = "twin-turrets",
		classes = ARCANIST,
		evolvesFrom = { "TwinCast", "ArcaneTurret" },
	},
	{
		id = "StormSeeker",
		name = "Storm Seeker",
		description = "Orbs seek their target, and every hit arcs on twice more.",
		category = "OnHit",
		group = "spell",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Lightning + Eye" },
		icon = "storm-seeker",
		classes = ARCANIST,
		evolvesFrom = { "ChainLightning", "TrackingEye" },
	},
	{
		id = "OrbitNova",
		name = "Orbit Nova",
		description = "Twice as many orbs circle you, cutting what they touch.",
		category = "OnHit",
		group = "spell",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Bigger + Orbit" },
		icon = "orbit-nova",
		classes = ARCANIST,
		evolvesFrom = { "BiggerOrbs", "OrbitingOrb" },
	},
	{
		id = "StasisField",
		name = "Stasis Field",
		description = "Kills leave crawling fields half again as wide, twice as long.",
		category = "OnHit",
		group = "spell",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Mana + Time" },
		icon = "stasis-field",
		classes = ARCANIST,
		evolvesFrom = { "ManaFlow", "TimeDilation" },
	},
	{
		id = "PrismCascade",
		name = "Prism Cascade",
		description = "An orb that kills bursts into twice as many seeking shards.",
		category = "OnHit",
		group = "spell",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Split + Prism" },
		icon = "prism-cascade",
		classes = ARCANIST,
		evolvesFrom = { "SplitOrb", "PrismaticBurst" },
	},
	{
		id = "MeteorShower",
		name = "Meteor Shower",
		description = "Meteors fall on the enemies near you twice as often.",
		category = "OnHit",
		group = "power",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Lightfoot + Starfall" },
		icon = "meteor-shower",
		classes = { "Arcanist", "Assassin" },
		--[[ Lightfoot since Precision was benched (2026-12-05): a card both
		     its classes draw that no other evolution uses. ]]
		evolvesFrom = { "Lightfoot", "Starfall" },
	},
	{
		id = "WarFrenzy",
		name = "War Frenzy",
		description = "Kills quicken your swings up to twice as far, for longer.",
		category = "OnHit",
		group = "blade",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Quick + Battle Cry" },
		icon = "war-frenzy",
		classes = WARDEN,
		evolvesFrom = { "QuickHands", "BattleCry" },
	},
	{
		id = "MirrorGuard",
		name = "Mirror Guard",
		description = "Every shot your swings knock down flies back at its shooter.",
		category = "OnHit",
		group = "blade",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Parry + Riposte" },
		icon = "mirror-guard",
		classes = WARDEN,
		evolvesFrom = { "Parry", "Riposte" },
	},
	{
		id = "Guillotine",
		name = "Guillotine",
		description = "A blow on a badly hurt enemy finishes it. Not a boss.",
		category = "OnHit",
		group = "blade",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Sunder + Execute" },
		icon = "guillotine",
		classes = MELEE,
		evolvesFrom = { "Sunder", "Execute" },
	},
	{
		id = "SpiritLegion",
		name = "Spirit Legion",
		description = "A kill raises two swords, and up to four fight for you.",
		category = "OnHit",
		group = "blade",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Reach + Spirit" },
		icon = "spirit-legion",
		classes = MELEE,
		evolvesFrom = { "LongReach", "VengefulSpirit" },
	},
	{
		id = "SoulReaper",
		name = "Soul Reaper",
		description = "A kill brings the next swing at once and heals three times more.",
		category = "OnHit",
		group = "blade",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Thirst + Harvest" },
		icon = "soul-reaper",
		classes = MELEE,
		evolvesFrom = { "Bloodthirst", "ReapersHarvest" },
	},
	{
		id = "Assassinate",
		name = "Assassinate",
		description = "The marked enemy takes double, and your backstab from any side.",
		category = "OnHit",
		group = "dagger",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Backstab + Mark" },
		icon = "assassinate",
		classes = ASSASSIN,
		evolvesFrom = { "Backstab", "DeathMark" },
	},
	{
		id = "SoulWeb",
		name = "Soul Web",
		description = "Your hits link twice as many enemies to share the damage.",
		category = "OnHit",
		group = "element",
		rarity = "Legendary",
		levels = { 1 },
		stats = { "Vitality + Soul" },
		icon = "soul-web",
		evolvesFrom = { "Vitality", "SoulChain" },
	},
}

--[[ Indexed as well as listed: dealing wants the list, and validating a
     client's choice wants the lookup. ]]
local byId: { [string]: Ability } = {}
for _, ability in abilities do
	byId[ability.id] = ability
end

local Abilities = {
	all = abilities,
	byId = byId,
}

return table.freeze(Abilities)
