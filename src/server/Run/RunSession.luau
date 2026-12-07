--!strict
--[[
	Per-player run state.

	There is deliberately no "the current run" singleton anywhere in this
	project. Even in Phase 1, where exactly one player exists, every piece of run
	state hangs off a session keyed by Player. Co-op in Phase 9 is then a
	scheduling problem rather than a rewrite.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Abilities = require(ReplicatedStorage.Shared.Config.Abilities)
local AbilityEffects = require(ReplicatedStorage.Shared.Combat.AbilityEffects)
local Analytics = require(script.Parent.Parent.Data.Analytics)
local Arena = require(script.Parent.Parent.Arena.Arena)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Boosts = require(script.Parent.Parent.Data.Boosts)
local Classes = require(ReplicatedStorage.Shared.Config.Classes)
local CombatTuning = require(ReplicatedStorage.Shared.Config.CombatTuning)
local Coop = require(ReplicatedStorage.Shared.Util.Coop)
local CurrentStage = require(ReplicatedStorage.Shared.Util.CurrentStage)
local Daily = require(ReplicatedStorage.Shared.Config.Daily)
local DailyRules = require(ReplicatedStorage.Shared.Util.DailyRules)
local DailyTwist = require(ReplicatedStorage.Shared.Util.DailyTwist)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local EnemyCards = require(ReplicatedStorage.Shared.Util.EnemyCards)
local FireRhythm = require(ReplicatedStorage.Shared.Combat.FireRhythm)
local Hatchery = require(script.Parent.Parent.Data.Hatchery)
local HeldWeaponChoice = require(ReplicatedStorage.Shared.Combat.HeldWeaponChoice)
local IdlePick = require(ReplicatedStorage.Shared.Util.IdlePick)
local Loadout = require(script.Parent.Loadout)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.Lobby)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local MenuHold = require(ReplicatedStorage.Shared.Util.MenuHold)
local MergeRules = require(ReplicatedStorage.Shared.Util.MergeRules)
local MudCoat = require(ReplicatedStorage.Shared.Util.MudCoat)
local NewEnemies = require(ReplicatedStorage.Shared.Config.NewEnemies)
local Passes = require(script.Parent.Parent.Data.Passes)
local PetCombat = require(ReplicatedStorage.Shared.Config.PetCombat)
local Pickups = require(script.Parent.Pickups)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local PowerBoosts = require(ReplicatedStorage.Shared.Util.PowerBoosts)
local Premium = require(script.Parent.Parent.Data.Premium)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Rewards = require(script.Parent.Parent.Data.Rewards)
local RunBonus = require(ReplicatedStorage.Shared.Util.RunBonus)
local Shelter = require(ReplicatedStorage.Shared.Util.Shelter)
local ShopRules = require(ReplicatedStorage.Shared.Util.ShopRules)
local ShotPipeline = require(ReplicatedStorage.Shared.Combat.ShotPipeline)
local Stillness = require(ReplicatedStorage.Shared.Combat.Stillness)
local StoreRules = require(ReplicatedStorage.Shared.Util.StoreRules)
local Tips = require(ReplicatedStorage.Shared.Config.Tips)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local TutorialHands = require(ReplicatedStorage.Shared.Util.TutorialHands)
local Wallet = require(script.Parent.Parent.Data.Wallet)

local log = Log.forTag("RunSession")

export type Session = {
	player: Player,
	character: Model?,
	humanoid: Humanoid?,
	root: BasePart?,

	health: number,
	maxHealth: number,
	damage: number,

	--[[
		This player's own shot pipeline. Phase 3 abilities are added here, which
		is why it can never be shared or global.
	]]
	pipeline: ShotPipeline.ShotPipeline,

	--[[ What this run has drafted. Per-session, never shared — two players
	     drawing from one pool is the first thing that breaks in co-op. ]]
	loadout: Loadout.State,
	--[[ Recomputed from the loadout on every grant rather than nudged, so a
	     stat cannot drift out of step with the abilities that produced it. ]]
	attackCooldown: number,
	--[[ The class's shot speed and lifetime. ]]
	projectileSpeed: number,
	projectileLifetime: number,
	--[[ What the drafted abilities pay out, recomputed from the loadout on
	     every grant like everything else. Shares of max health for the
	     heals; fractions for the rest. ]]
	healPerKill: number,
	regenPerSecond: number,
	dodgeChance: number,
	overdrawBonus: number,
	momentumBonus: number,
	--[[ Multiplier on damage taken (Iron Skin), and a melee class's swing
	     as its cards change it (`AbilityEffects.MeleeStats`). ]]
	damageTaken: number,
	melee: AbilityEffects.MeleeStats,
	--[[ The area-attack Mythics held (`AbilityEffects.ServerStats`); the
	     casts counted towards the next meteor; and when the last dash the
	     server accepted began, which Earthbreaker's cooldown counts from. ]]
	meteor: number,
	earthbreaker: number,
	--[[ The class upgrades beside the shot (`Combat/ClassUpgrades`, which
	     keeps their counters and timers). ]]
	upgrades: AbilityEffects.UpgradeStats,
	--[[ Windrunner: move speed per stack, as a fraction. The stacks
	     themselves live in `Combat/ClassUpgrades` and are published on the
	     player's `Windrunner` attribute, which the client reads. ]]
	windrunner: number,
	--[[ Mana Surge: a kill has charged the next cast (spent by
	     `ClassUpgrades.spendSurge`). Arcane Shield: when the shield is up
	     again (os.clock); up now when it is past. ]]
	surgeReady: boolean,
	shieldUpAt: number,
	casts: number,
	lastDashAt: number,
	--[[ Share of max health Second Wind revives with (0 without it), and
	     whether it has been spent. The ability is held; the charge is spent. ]]
	secondWind: number,
	secondWindUsed: boolean,
	--[[ The pet's part in the fight (`Combat/PetCombat`): the Mossback
	     Snail's shell is up and blocks the next hit; the Glimmerhorn's
	     revive is spent for this run; the Ember Wilf's howl has the player
	     attacking `petHaste` faster until `petHasteUntil` (os.clock). ]]
	petGuard: boolean,
	petReviveUsed: boolean,
	--[[ The run's one Robux revive (`Data/Purchases`) is spent. ]]
	paidReviveUsed: boolean,
	--[[ What the passes' coin bonus has left over, under a whole coin, carried
	     to the next kill or clear (`Util/StoreRules.scaleCoins`). ]]
	coinCarry: number,
	--[[ The win streak this run began with (`Util/RunBonus`): 0 outside a
	     campaign level. Set by `RoomController` as the level starts. ]]
	streak: number,
	petHaste: number,
	petHasteUntil: number,
	--[[ The Slate Turtle's Roof Huddle (`Shared/Util/Shelter`): while
	     `petShelterUntil` (os.clock) is ahead, every hit is cut by
	     `petShelterCut`. A cut, not a block: see `Util/Shelter`. ]]
	petShelterCut: number,
	petShelterUntil: number,
	--[[ The Bog Beaver's Mud Plaster (`Shared/Util/MudCoat`): while
	     `petCoatUntil` (os.clock) is ahead, hits drain `petCoat` before
	     they reach health. A pool, not a cut or a block. ]]
	petCoat: number,
	petCoatUntil: number,
	--[[ The Woolly Alpaca's Wool Wall (`Config/PetCombat` `wall`): until
	     `woolWallUntil` (os.clock) an enemy shot coming from within
	     `woolWallAngle` degrees of `woolWallDir` (flat, from the owner
	     toward the enemy it faced) stops at the wool (`Combat/ProjectileSystem`). ]]
	woolWallUntil: number,
	woolWallDir: Vector3,
	woolWallAngle: number,
	--[[ Snowbud's Packed Snow (`Config/PetCombat` `footing`): until
	     `footingUntil` (os.clock) the floor within `footingRadius` of
	     `footingAt` is packed snow. On it the owner is not pushed or pulled
	     (`RunSession.footed`) and a chill lasts half as long; the client
	     does not slide there (the `PackedSnow` attributes). ]]
	footingAt: Vector3,
	footingRadius: number,
	footingUntil: number,
	--[[ `os.clock()` the owner last actually lost health, which is what
	     arms the Buoy Puffer's Payback Puff (`Combat/PetCombat`). Set only
	     where damage landed: a dodge, a guard and a shelter that took it
	     all to nothing never arm it, because nothing hit. ]]
	lastHurtAt: number,
	--[[ The health a body was lost at while its player was alive (Reset
	     Character, an exploit, a fall out of the world): the next body
	     carries on from it (`bindCharacter`). ]]
	carried: number?,
	--[[ Swings started this run, for Whirlwind's every-nth spin. ]]
	swingCount: number,
	--[[ Battle Cry: kill stacks, and when they lapse (os.clock). ]]
	battleCryStacks: number,
	battleCryUntil: number,
	--[[ This stage's kills and when it began, for the end screen. ]]
	stageKills: number,
	--[[ This stage's payouts so far, for the end screen's REWARDS box. ]]
	stageCoins: number,
	stageGems: number,
	--[[ Rooms, waves or floors cleared that the class's own level has not
	     been paid for yet (`Config/ClassLevels`; `Run/RoomController` pays
	     as the run ends). ]]
	classClears: number,
	--[[ The boss item this stage paid (`payBoss`), shown on Victory. ]]
	stageItem: string?,
	stageStartedAt: number,
	--[[ Still on the intro's title screen: the run holds until they press
	     BEGIN ADVENTURE (`Remotes.IntroBegin`). ]]
	atTitle: boolean,
	--[[ The kinds of enemy (`EnemyConfig.displayName`) this player has met
	     since joining, and the NEW ENEMY! screens open on their client, in
	     order (`Config/NewEnemies`). The run holds while any is open. Kept
	     across runs: once per server visit until there is a save (owner,
	     2026-10-25). ]]
	seenEnemies: { [string]: boolean },
	meeting: { string },
	--[[ One card a room (`Util/EnemyCards`): how many came up for this
	     player in the room they are in, and the kinds met there that got
	     only a name tag, their cards still owed. Both start again with
	     each room (`freshCards`). ]]
	roomCards: number,
	cardLater: { [string]: boolean },
	--[[ Until when a first-time tip holds the run for this player
	     (`anyReadingTip`), nil when none is up. ]]
	tipUntil: number?,
	--[[ Co-op: `os.clock()` at which the open card screen is answered for
	     this player (`stepIdlePicks`), nil while nothing is timed. ]]
	pickBy: number?,
	--[[ MENU's panel's hold on the world (`Util/MenuHold`), on os.clock. ]]
	menu: MenuHold.State,
	--[[ The tutorial's fixed hands dealt to this player so far this stage
	     (`Util/TutorialHands`). ]]
	tutorialProgress: TutorialHands.Progress,
	--[[ Regen accrues every frame but is only told to the client a few
	     times a second. ]]
	healthSentAt: number,
	--[[ XP crystals flying in to this player: what each batch carries and
	     when it arrives, when it is credited (`landXp`). ]]
	xpArriving: { { amount: number, at: number } },
	--[[ Revives left this stage, and `os.clock()` until which nothing hurts
	     the player — set by a revive. ]]
	revivesLeft: number,
	--[[ Co-op (`Shared/Util/Coop`): down at zero health, waiting on a
	     teammate (`downedAt` is when, `reviveProgress` how far a revive has
	     come, seconds), or `out` once the bleed-out ran down, until the
	     next room. Either way `alive` is false, so nothing targets them,
	     they fire nothing and heal nothing. ]]
	downed: boolean,
	out: boolean,
	downedAt: number,
	reviveProgress: number,
	invulnerableUntil: number,
	--[[ The untargetable window (`RunSession.untargetable`): until then
	     (os.clock) no enemy picks this player out and nothing hurts them.
	     Skyfall's leap. ]]
	untargetableUntil: number,
	--[[ Stone Skin: when its guard last took a hit (os.clock), which its
	     stillness charge starts again from (`Shared/Combat/Stillness`). ]]
	stoneSpentAt: number,
	--[[ How much faster the next attack comes, spent when it starts (1 for
	     none): Reaper's Harvest's kill. Read in `FiringSystem.haste`, so it
	     reaches the client as `AttackHaste` like every other haste. ]]
	nextAttackHaste: number,
	--[[ A melee class's guard: untouchable from `guardFrom` until
	     `guardUntil`, while its blade is moving (`Combat/MeleeSystem`). ]]
	guardFrom: number,
	guardUntil: number,
	--[[ Its own Random, so one player's draft cannot shift another's rolls,
	     and a run is reproducible from a seed if that is ever wanted (a
	     Daily Run's is: `dailyStart`). ]]
	random: Random,
	--[[ MYTHIC LOAN (a Daily Run): the weapon held before the loan, to give
	     back when the daily run ends; nil with no loan out. ]]
	dailyLoan: { weapon: string? }?,

	lastFiredAt: number,
	--[[ A melee class's combo: the blow it swung last (0 for none yet), and
	     when that swing's clip ends (`Combat/MeleeSystem`). ]]
	swingIndex: number,
	swingEndsAt: number,
	--[[
		`os.clock()` at which the player last became stationary, or nil while
		moving. The firing system uses it to enforce the settle delay.
	]]
	stationarySince: number?,
	--[[ When the player started moving, while they are; and how long their
	     last stretch of moving lasted. Momentum reads both. ]]
	movingSince: number?,
	movedFor: number,

	alive: boolean,
}

local RunSession = {}

local sessions: { [Player]: Session } = {}

--[[ Whether level-up hands are held back: once a stage's last room or wave
     is cleared, the area is done and a card would only stand between the
     player and the end screen (owner, 2026-10-24: "no longer prompt the
     player after the last boss of any area is defeated"). The levels are
     kept, owed, and dealt in the next stage. Set by `RoomController`. ]]
local offersHeld = false
--[[ What a kill's coins and XP are multiplied by: 2 in a fight under the
     Cursed Altar's curse (`Run/SpecialRooms`), 1 otherwise. ]]
local rewardScale = 1
--[[ Whether the stage being played is the tutorial (`Config/Tutorial`), and
     which of its rooms the run is in: its hands are fixed, not rolled. ]]
local tutorial = false
local tutorialRoom = 1

--[[
	Called when a player's run health reaches zero.

	A hook rather than a require, because the run controller already requires
	this module and the two calling each other would be a cycle. Set once at
	boot; nothing else should reach for it.
]]
RunSession.onDeath = nil :: ((Session) -> ())?

--[[ Called when a player is revived, with where they stand. A hook for the
     same reason as `onDeath`: the projectile system requires this module. ]]
RunSession.onRevive = nil :: ((Session, Vector3) -> ())?

--[[ Called as a guarding pet's shell blocks a hit, with the pet that
     blocked: the Thistle Mole's thorns burst from the shell
     (`Combat/PetCombat`, `reflect`). A hook for the same reason as the
     others — hurting an enemy means the enemy manager, which requires this
     module. ]]
RunSession.onShellBlock = nil :: ((Session, string) -> ())?

--[[ Called when a hit really lands on a player (not dodged, guarded or
     blocked), after their health has dropped: Counter Strike charges on it
     (`Combat/ClassUpgrades`). A hook for the same reason as `onDeath`. ]]
RunSession.onHurt = nil :: ((Session) -> ())?

--[[ Called when an enemy this player killed fell at that spot: Thornfall's
     arrows, Prismatic Burst's shards and Vengeful Spirit's sword all rise
     out of the body (`Combat/ClassUpgrades`). A hook for the same reason as
     `onHurt`: acting on a kill means inventing shots, which means the
     projectile system, which requires this module. ]]
RunSession.onKillAt = nil :: ((Session, Vector3) -> ())?

local healthChanged = Remotes.event(Remotes.HealthChanged)
local xpChanged = Remotes.event(Remotes.XpChanged)
local newEnemy = Remotes.event(Remotes.NewEnemy)
local abilityOffer = Remotes.event(Remotes.AbilityOffer)
local idlePick = Remotes.event(Remotes.IdlePick)
local playerStats = Remotes.event(Remotes.PlayerStats)
local playerDamaged = Remotes.event(Remotes.PlayerDamaged)
local playerRevived = Remotes.event(Remotes.PlayerRevived)
local playerDodged = Remotes.event(Remotes.PlayerDodged)
local petAttack = Remotes.event(Remotes.PetAttack)

--[[ Seconds between health updates sent for regeneration alone. ]]
local REGEN_SEND_INTERVAL = 0.25

--[[ Whether `player` came here by the game's own teleport (a party portal
     to a run server, or a run server back to a lobby, `Run/Party`), and so
     has already been through the title screen. ]]
function RunSession.arrivedByTeleport(player: Player): boolean
	local ok, data = pcall(function()
		return player:GetJoinData().TeleportData
	end)
	return ok
		and type(data) == "table"
		and (data :: any).arrowborne == true
		-- sent to the tutorial on join, before the title: it plays here
		and (data :: any).story ~= true
end

function RunSession.create(player: Player): Session
	local session: Session = {
		player = player,
		character = nil,
		humanoid = nil,
		root = nil,

		health = Balance.Player.maxHealth,
		maxHealth = Balance.Player.maxHealth,
		damage = Balance.Player.baseDamage,

		pipeline = ShotPipeline.new(),
		loadout = Loadout.new(),
		attackCooldown = Balance.Player.attackCooldown,
		projectileSpeed = Balance.Projectile.speed,
		projectileLifetime = Balance.Projectile.lifetime,
		healPerKill = 0,
		regenPerSecond = 0,
		dodgeChance = 0,
		overdrawBonus = 0,
		momentumBonus = 0,
		damageTaken = 1,
		meteor = 0,
		earthbreaker = 0,
		upgrades = {
			phoenix = 0,
			arrowRain = 0,
			blackHole = 0,
			elemental = 0,
			turret = 0,
			sniper = 0,
			splitShot = 0,
			manaSurge = 0,
			shieldThrow = 0,
			bladeStorm = 0,
			wind = 0,
			frost = 0,
			webSnare = 0,
			thornBurst = 0,
			rootHold = 0,
			burrBlight = 0,
			arcaneShield = 0,
			quickstep = 0,
			poisonTrail = 0,
			fanOfKnives = 0,
			deathMark = 0,
			phantomBlades = 0,
			thousandCuts = 0,
			wishingStar = 0,
			spurRowel = 0,
			splashWave = 0,
			comboCounter = 0,
			cometCrash = 0,
			bellChime = 0,
			lavaBurst = 0,
			splitOrb = 0,
			gravityWell = 0,
			orbitingOrb = 0,
			thornfall = 0,
			headhunterEvery = 0,
			ghostQuiver = 0,
			twinElements = 0,
			timeDilation = 0,
			prismaticBurst = 0,
			vengefulSpirit = 0,
			huntersMark = 0,
			pinDown = 0,
			serpentArrow = 0,
			trickShot = 0,
			barrage = 0,
			skyfall = 0,
			siphon = 0,
			overcharge = 0,
			manaBurn = 0,
			runeCircle = 0,
			arcaneTether = 0,
			starfallEvery = 0,
			singularity = 0,
			sunfire = 0,
			eventHorizon = 0,
			deepFreeze = 0,
			steelTempest = 0,
			bladeHalo = 0,
			arrowStorm = 0,
			spectralLegion = 0,
			twinTurrets = 0,
			stasisField = 0,
			spiritLegion = 0,
			soulReaper = 0,
		},
		windrunner = 0,
		surgeReady = false,
		shieldUpAt = 0,
		casts = 0,
		lastDashAt = -math.huge,
		melee = {
			widthScale = 1,
			reachBonus = 0,
			guardLinger = 0,
			slamBonus = 0,
			lifesteal = 0,
			executeBonus = 0,
			whirlwindEvery = 0,
			shockwaveLength = 0,
			battleCry = 0,
			parry = 0,
			reachScale = 1,
			counterStrike = 0,
			sunder = 0,
			boarRush = 0,
			ruinCracks = 0,
			backstab = 0,
			serrated = 0,
			bleed = 0,
			echoSlash = 0,
			riposte = 0,
			guardBreak = 0,
			bullRush = 0,
			bloodPact = 0,
			bellow = 0,
			stoneSkin = 0,
			graveChains = 0,
			bladeCyclone = 0,
			reapersHarvest = 0,
			colossus = 0,
			earthsplitter = 0,
			hemorrhage = 0,
			mirrorGuard = 0,
			guillotine = 0,
			warFrenzy = 0,
			assassinate = 0,
		},
		secondWind = 0,
		secondWindUsed = false,
		petGuard = false,
		petReviveUsed = false,
		paidReviveUsed = false,
		coinCarry = 0,
		streak = 0,
		petHaste = 0,
		petHasteUntil = 0,
		petShelterCut = 0,
		petShelterUntil = 0,
		petCoat = 0,
		petCoatUntil = 0,
		woolWallUntil = 0,
		woolWallDir = Vector3.zAxis,
		woolWallAngle = 0,
		footingAt = Vector3.zero,
		footingRadius = 0,
		footingUntil = 0,
		lastHurtAt = 0,
		swingCount = 0,
		battleCryStacks = 0,
		battleCryUntil = 0,
		stageKills = 0,
		stageCoins = 0,
		stageGems = 0,
		classClears = 0,
		stageItem = nil,
		stageStartedAt = os.clock(),
		-- in Studio, `SkipIntro` on Workspace starts without the title (`Config/Intro`)
		-- and a player teleported here by a party portal or back from a run
		-- has already been through it (`Run/Party`)
		atTitle = not (RunService:IsStudio() and Workspace:GetAttribute("SkipIntro") == true)
			and not RunSession.arrivedByTeleport(player),
		seenEnemies = {},
		meeting = {},
		roomCards = 0,
		cardLater = {},
		tipUntil = nil,
		pickBy = nil,
		menu = MenuHold.new(CombatTuning.menuHold),
		tutorialProgress = TutorialHands.newProgress(),
		healthSentAt = 0,
		xpArriving = {},
		revivesLeft = Balance.Revive.perStage,
		downed = false,
		out = false,
		downedAt = 0,
		reviveProgress = 0,
		invulnerableUntil = 0,
		untargetableUntil = 0,
		stoneSpentAt = -math.huge,
		nextAttackHaste = 1,
		guardFrom = 0,
		guardUntil = 0,
		random = Random.new(),

		lastFiredAt = 0,
		swingIndex = 0,
		swingEndsAt = 0,
		stationarySince = nil,
		movingSince = nil,
		movedFor = 0,

		alive = false,
	}

	sessions[player] = session
	RunSession.applyLoadout(session)
	log.info("session created for %s", player.Name)

	return session
end

--[[
	Rebuilds everything the loadout decides, from the stack counts alone.

	Called after every grant and on session creation. A full rebuild rather
	than an incremental nudge, because the failure mode of nudging is a stat
	that is subtly wrong after the fourth copy of something and no way to tell
	which copy did it.

	`keepRatio` carries health across a max-health change instead of topping
	the player up: gaining Vitality should not be a full heal, or it would be
	strictly better than the card that *is* a heal.
]]
function RunSession.applyLoadout(session: Session)
	local counts = session.loadout.counts
	local class = session.loadout.class
	--[[ The weapon in hand when not the class's own: its rarity's damage
	     and a Legendary's or Mythic's built-in effect (`Config/WeaponStats`). ]]
	local equipped = session.loadout.weapon
	local stats = AbilityEffects.serverStats(counts, class, equipped)

	local ratio = if session.maxHealth > 0 then session.health / session.maxHealth else 1

	-- the held weapon's merge tier (`Util/MergeRules`, owner 2026-10-28)
	local own = Classes[class]
	local tier = Wallet.weaponTier(session.player, equipped or (own and own.weapon))
	--[[ The class's level and the pets in its slots, carried into every
	     run (`Util/PowerBoosts`; owner, 2026-12-04). ]]
	local boost = PowerBoosts.of(PlayerData.get(session.player), class)
	local maxHealth = stats.maxHealth * (1 + boost.health)
	session.damage = stats.damage * (MergeRules.weaponScale[tier] or 1) * (1 + boost.damage)
	session.maxHealth = maxHealth
	session.health = math.clamp(maxHealth * ratio, 1, maxHealth)
	session.attackCooldown = stats.attackCooldown
	session.projectileSpeed = stats.projectileSpeed
	session.projectileLifetime = stats.projectileLifetime
	session.healPerKill = stats.healPerKill
	session.regenPerSecond = stats.regenPerSecond
	session.dodgeChance = stats.dodgeChance
	session.overdrawBonus = stats.overdrawBonus
	session.momentumBonus = stats.momentumBonus
	session.secondWind = stats.secondWind
	session.damageTaken = stats.damageTaken
	session.meteor = stats.meteor
	session.earthbreaker = stats.earthbreaker
	session.upgrades = stats.upgrades
	session.windrunner = stats.windrunner
	session.melee = stats.melee
	--[[ The Daily Run's twist (`Config/Daily`, `Util/DailyTwist`): FAST
	     FORWARD's quicker attacks and shots, GLASS CANNON's damage,
	     BLOODTHIRST's kill heal in place of every other. ]]
	local pace = DailyTwist.pace()
	session.attackCooldown /= pace
	session.projectileSpeed *= pace
	session.projectileLifetime /= pace
	if DailyTwist.is("Glass") then
		session.damage *= Daily.glassDamage
	end
	if DailyTwist.is("Bloodthirst") then
		session.healPerKill = Daily.bloodthirst
		session.regenPerSecond = 0
	end
	--[[ Colossus: the body grows (or shrinks back once the card is gone,
	     as at a new run). ]]
	RunSession.scaleBody(session)

	session.pipeline:clear()
	for _, stage in AbilityEffects.stages(counts, class, equipped) do
		session.pipeline:addStage(stage)
	end

	local shown = AbilityEffects.clientStats(counts, class, equipped)
	-- FAST FORWARD: the client walks, fires and draws its shots as fast
	shown.moveSpeed *= pace
	shown.attackCooldown /= pace
	shown.projectileSpeed *= pace
	shown.projectileLifetime /= pace
	playerStats:FireClient(session.player, shown)
	--[[ The weapon in hand: the class's own, unless a drafted card puts
	     another there (`Ability.weapon`, the Dual Bows Mythic, as a pair
	     of the bow in hand: `Combat/HeldWeaponChoice`). `Main` re-equips
	     when it changes, and the client poses whatever it is. ]]
	local cardWeapon: string? = nil
	for id, level in counts do
		local ability = Abilities.byId[id]
		if level > 0 and ability and ability.weapon then
			cardWeapon = ability.weapon
		end
	end
	local weapon =
		HeldWeaponChoice.pick(session.loadout.weapon or Classes[class].weapon, cardWeapon)
	session.player:SetAttribute("Weapon", weapon)
	session.player:SetAttribute("Class", class)
	healthChanged:FireClient(session.player, session.health, session.maxHealth)
end

--[[ Whether a card screen is open for this player. The run pauses while it
     is, so this is read every frame by the server loop. ]]
function RunSession.isChoosing(session: Session): boolean
	return session.loadout.offer ~= nil
end

--[[
	Whether anyone is mid-draft.

	The run pauses for everybody, which is the honest single-player answer and
	a deliberate placeholder for co-op: freezing the world for four players
	because one is reading three cards will not survive Phase 9. The decision
	of what to do instead — per-player time, or a draft that does not stop the
	fight — belongs with co-op rather than ahead of it.

	What co-op has for now is a clock: a hand left open is picked for its
	player (`stepIdlePicks`), so the hold is never longer than that.
]]
function RunSession.anyChoosing(): boolean
	for _, session in sessions do
		if session.loadout.offer ~= nil then
			return true
		end
	end

	return false
end

--[[ Whether anyone is still on the intro's title screen. The run holds for
     them as it does for a draft (`anyChoosing`), with the same co-op caveat. ]]
function RunSession.anyAtTitle(): boolean
	for _, session in sessions do
		if session.atTitle then
			return true
		end
	end

	return false
end

--[[ The player pressed BEGIN ADVENTURE. The stage's clock starts now, so
     the end screen's time leaves out the title. Only ever clears the hold. ]]
function RunSession.leaveTitle(session: Session)
	if not session.atTitle then
		return
	end
	session.atTitle = false
	session.stageStartedAt = os.clock()
end

--[[ The Player attribute that says this player really stands in the lobby,
     or has: off the title and the story, and not on the way into the
     tutorial. The Workspace's `InLobby` alone cannot say it: it is true
     under the title, and still true in the moment between the story's end
     and the tutorial starting, which is when the daily REWARDS screen once
     opened itself over the tutorial's first room (`docs/FIXES.md`). Set by
     whoever puts the player there (`Main` on a join that skips the title
     and at the title's end, `RoomController.toLobby` after a run) and never
     cleared: from then on `InLobby` tells the truth for them. ]]
RunSession.ARRIVED = "Arrived"

function RunSession.arrive(session: Session)
	session.player:SetAttribute(RunSession.ARRIVED, true)
end

--[[ A kind of enemy has landed (`EnemyManager`): everyone who has never
     met it is told (`Remotes.NewEnemy`). With `NewEnemies.card` on, that is
     the NEW ENEMY! screen and the run holds until they close it (owner,
     2026-10-25: pause until GOT IT!; on again 2026-12-06); off (2026-11-14
     to 2026-12-06), it is a name tag over the enemy and nothing holds.
     Kinds without a screen (bosses, summons, the old archetypes) pass.

     Card owed is the save's word (`Wallet.meetEnemy`, `enemyCards`): the
     session's own `seenEnemies` only stops a second asking in one visit.
     It was the only record once, so on a server of its own for every run
     a card would have come up again each run. Studio's profile is new
     every Play, so each card shows once a Play there. ]]
function RunSession.meetEnemy(kind: string)
	--[[ Never in the lobby (`InLobby`, `RoomController.broadcast`): an enemy
	     landing there is a run's straggler, and its card or tag would show
	     over the lobby (owner's checklist, `rg-newenemy`). ]]
	if not NewEnemies.enemies[kind] or workspace:GetAttribute("InLobby") == true then
		return
	end
	for _, session in sessions do
		if not session.seenEnemies[kind] and not session.cardLater[kind] then
			--[[ One card a room (`Util/EnemyCards`, owner 2026-12-06): a
			     second new kind in the same room gets a name tag, its card
			     stays owed and is asked for again in the next room. ]]
			local later = EnemyCards.way(NewEnemies.card, session.roomCards) == "later"
			--[[ The lasting record, for the dex and for "once ever": the
			     profile is written here and not when the player presses
			     GOT IT! -- they have met the thing whether or not they
			     read the card, and closing the game on an open card should
			     still fill in the dex (`Util/DexBook`, save version 7). ]]
			local owed = Wallet.meetEnemy(session.player, kind, not later)
			if owed and later then
				session.cardLater[kind] = true
				newEnemy:FireClient(session.player, kind, true)
			else
				session.seenEnemies[kind] = true
				if owed then
					if NewEnemies.card then
						session.roomCards += 1
						table.insert(session.meeting, kind)
					end
					newEnemy:FireClient(session.player, kind)
				end
			end
		end
	end
end

--[[ A new room, wave or floor: each may bring one card again, and a kind
     that only got its name tag in the last is asked for afresh. ]]
function RunSession.freshCards()
	for _, session in sessions do
		session.roomCards = 0
		table.clear(session.cardLater)
	end
end

--[[ Whether anyone has a NEW ENEMY! screen open. The run holds for them as
     it does for a draft (`anyChoosing`). ]]
function RunSession.anyMeeting(): boolean
	for _, session in sessions do
		if #session.meeting > 0 then
			return true
		end
	end

	return false
end

--[[ MENU's panel opened or shut (`Remotes.RunMenu`). A client's say-so, so
     it holds the run only within a budget (`Util/MenuHold`): at most
     `CombatTuning.menuHold` at a time, earned back while the run plays, and
     sending "open" again does not stretch it. ]]
function RunSession.setInMenu(session: Session, open: unknown)
	if type(open) ~= "boolean" then
		return
	end
	local now = os.clock()
	if open then
		MenuHold.open(session.menu, now, CombatTuning.menuHold, CombatTuning.menuRefill)
	else
		MenuHold.close(session.menu, now, CombatTuning.menuHold, CombatTuning.menuRefill)
	end
end

--[[ Whether anyone has MENU's panel open, as `anyMeeting` for a screen. ]]
function RunSession.anyInMenu(): boolean
	local now = os.clock()
	for _, session in sessions do
		if MenuHold.holding(session.menu, now) then
			return true
		end
	end

	return false
end

--[[ A `hold` first-time tip came up for this player in a run (owner, 2026-11-13:
     "pause the game and have an ok button to dismiss the tip and resume the
     game"): the run holds until OK, `Tips.holdMax` at most. Only a tip the
     save had never seen holds (`Main` asks `Wallet.sawTip` first), so a
     client can hold a run at most once per tip, ever. ]]
function RunSession.holdForTip(session: Session)
	session.tipUntil = os.clock() + Tips.holdMax
end

--[[ OK on the tip: the hold is let go. ]]
function RunSession.tipClosed(session: Session)
	session.tipUntil = nil
end

--[[ Whether anyone is reading a first-time tip, as `anyMeeting`. ]]
function RunSession.anyReadingTip(): boolean
	local now = os.clock()
	for _, session in sessions do
		if session.tipUntil and now < session.tipUntil then
			return true
		end
	end

	return false
end

--[[ The player pressed GOT IT! on a kind's screen. Only clears a screen the
     server opened, so a stray or repeated press changes nothing. ]]
function RunSession.metEnemy(session: Session, kind: unknown)
	if type(kind) ~= "string" then
		return
	end
	local at = table.find(session.meeting, kind)
	if at then
		table.remove(session.meeting, at)
	end
end

local function sendXp(session: Session)
	local loadout = session.loadout
	xpChanged:FireClient(session.player, loadout.xp, loadout.xpToNext, loadout.level)
end

--[[ The idle clock off for this player: nothing of theirs is being timed. ]]
local function clearIdle(session: Session)
	if session.pickBy then
		session.pickBy = nil
		session.player:SetAttribute(IdlePick.DRAFT, nil)
	end
end

local function cardTier(id: string): number
	local ability = Abilities.byId[id]
	local rarity = ability and Rarities.byName[ability.rarity]
	return if rarity then rarity.tier else 0
end

--[[
	Co-op's idle clock on a card screen (`Util/IdlePick`, `docs/COOP.md`).

	A card screen holds the world for everybody (`anyChoosing`), and one
	left open by a player away from the keyboard held it for good. With
	somebody else in the run, a hand left open `Coop.idle.draft` seconds is
	picked from here: the rarest card, through `chooseAbility` like any
	other pick. The clock starts the first frame the hand is seen open,
	and again for a redeal or for the next hand. Alone, nothing is timed.

	Called every frame by `Main`, held or not: it is also what takes the
	clock off a hand that was closed any other way.
]]
function RunSession.stepIdlePicks(now: number)
	local present = 0
	for _ in sessions do
		present += 1
	end
	--[[ Testing only, Studio: `IdlePickSolo` on Workspace times a lone
	     player's screens too, since Studio's Play has one player. ]]
	local timed = IdlePick.applies(present)
		or (RunService:IsStudio() and Workspace:GetAttribute("IdlePickSolo") == true)

	for _, session in sessions do
		local offer = session.loadout.offer
		if not offer or not timed then
			clearIdle(session)
		elseif not session.pickBy then
			session.pickBy = now + Coop.idle.draft
			session.player:SetAttribute(
				IdlePick.DRAFT,
				Workspace:GetServerTimeNow() + Coop.idle.draft
			)
		elseif now >= session.pickBy then
			local index = IdlePick.card(offer, cardTier)
			local ability = Abilities.byId[offer[index]]
			clearIdle(session)
			--[[ A hand with nothing to take is left as it is, on a new clock:
			     the client is told only of a pick that will be made. ]]
			if ability then
				log.info("%s left a card screen open: picked for them", session.player.Name)
				--[[ Told first, so the screen is shut before a hand owed
				     straight after this one opens (`chooseAbility` deals it). ]]
				idlePick:FireClient(session.player, "Card", ability.name)
				RunSession.chooseAbility(session, index)
			end
		end
	end
end

--[[ Opens a card screen if one is owed and none is open. Safe to call every
     frame; it does nothing until there is something to show. ]]
function RunSession.offerIfOwed(session: Session)
	if not session.alive or offersHeld then
		return
	end

	local atFullHealth = session.health >= session.maxHealth - 1e-3
	--[[ The tutorial deals its fixed hand for this level-up; a nil hand (the
	     list ran out) rolls from the pool its banned rarities keep clean. ]]
	local hand: { string }?, kind: TutorialHands.Kind? = nil, nil
	if tutorial then
		hand, kind = TutorialHands.handFor(Tutorial :: any, session.tutorialProgress, tutorialRoom)
	end
	local offer = Loadout.openOffer(session.loadout, atFullHealth, session.random, hand)
	if offer and hand and kind then
		TutorialHands.dealt(session.tutorialProgress, kind, tutorialRoom)
	end

	if offer then
		abilityOffer:FireClient(
			session.player,
			offer,
			session.loadout.level,
			"Level",
			session.loadout.rerolls
		)
	end
end

--[[ A stage is starting: whether it is the tutorial. In it every player is
     the tutorial's class, can never be dealt its banned rarities, has no
     rerolls, and is dealt the fixed hands from the first. Called after the
     run's loadouts are fresh (`resetRun`, `newStage`). ]]
function RunSession.setTutorial(on: boolean)
	tutorial = on
	tutorialRoom = 1
	if not on then
		return
	end
	for _, session in sessions do
		session.tutorialProgress = TutorialHands.newProgress()
		local loadout = session.loadout
		loadout.class = Tutorial.class
		-- the class's own weapon, not one the sandbox put in hand
		loadout.weapon = nil
		loadout.banned = table.clone(Tutorial.bannedRarities)
		loadout.rerolls = Tutorial.rerolls
		RunSession.applyLoadout(session)
		sendXp(session)
	end
end

--[[ The run has entered room `room` of the stage. ]]
function RunSession.setRoom(room: number)
	tutorialRoom = room
	RunSession.freshCards()
end

--[[ The tutorial's room has been cleared and its crystals collected: a room
     that must level up (`Tutorial.levelUpIn`) and has not is granted the XP
     still owed, so its fixed hand is dealt before the gate opens. ]]
function RunSession.levelUpIfOwed()
	if not tutorial then
		return
	end
	for _, session in sessions do
		local loadout = session.loadout
		if
			session.alive
			and not loadout.offer
			and loadout.pendingLevels <= 0
			and TutorialHands.owesLevel(Tutorial :: any, session.tutorialProgress, tutorialRoom)
		then
			--[[ Topped up with the crystals still flying in, landing with the
			     last of them, so the level comes as they arrive. ]]
			local landsAt = os.clock()
			local arriving = 0
			for _, batch in session.xpArriving do
				arriving += batch.amount
				landsAt = math.max(landsAt, batch.at)
			end
			local owed = loadout.xpToNext - loadout.xp - arriving
			if owed > 0 then
				table.insert(session.xpArriving, { amount = owed, at = landsAt })
			end
		end
	end
end

--[[ Holds level-up hands back, or lets them through again (`offersHeld`). ]]
function RunSession.holdOffers(held: boolean)
	offersHeld = held
end

--[[
	A Valkyrie or an Angel, from a Waves stage. Pauses the run exactly as a
	level-up does — the offer being open is what `anyChoosing` reads — and
	is chosen through the same validated `chooseAbility`.
]]
function RunSession.offerEncounter(session: Session, source: "Valkyrie" | "Angel")
	if not session.alive then
		return
	end

	local offer = if source == "Valkyrie"
		then Loadout.openValkyrie(
			session.loadout,
			session.health >= session.maxHealth - 1e-3,
			session.random,
			Balance.Waves.valkyrieOffer
		)
		else Loadout.openAngel(session.loadout, session.random)

	if offer then
		abilityOffer:FireClient(
			session.player,
			offer,
			session.loadout.level,
			source,
			session.loadout.rerolls
		)
	end
end

--[[ What kills pay in coins and XP from now on, times the usual: a cursed
     fight's double (`Run/SpecialRooms`), or 1. ]]
function RunSession.setRewardScale(scale: number)
	rewardScale = scale
end

--[[
	A special room's free skill (`Run/SpecialRooms`): `size` cards from the
	ordinary pool, as a Valkyrie deals, under the room's own title. Returns
	whether a hand opened; nothing does while another is up.
]]
function RunSession.offerGift(session: Session, source: string, size: number): boolean
	if not session.alive then
		return false
	end
	local offer = Loadout.openValkyrie(
		session.loadout,
		session.health >= session.maxHealth - 1e-3,
		session.random,
		size,
		source :: any
	)
	if not offer then
		return false
	end
	abilityOffer:FireClient(
		session.player,
		offer,
		session.loadout.level,
		source,
		session.loadout.rerolls
	)
	return true
end

--[[
	An Endless floor's draft (`docs/ENDLESS.md`): dealt on clearing every
	third floor, and once more for each extra card a checkpoint grants.
	Pauses the run exactly as a level-up does — the offer being open is what
	`anyChoosing` reads — and is chosen through the same validated
	`chooseAbility`, so the client picks one of the cards the server already
	decided to allow and nothing else.
]]
function RunSession.offerEndlessDraft(session: Session)
	if not session.alive then
		return
	end

	local offer = Loadout.openEndlessDraft(
		session.loadout,
		session.health >= session.maxHealth - 1e-3,
		session.random,
		Balance.Endless.draftOffer
	)

	if offer then
		abilityOffer:FireClient(
			session.player,
			offer,
			session.loadout.level,
			"Endless",
			session.loadout.rerolls
		)
	end
end

--[[
	Credits XP for something this player killed.

	Takes the session rather than the player so a caller has already had to
	answer "whose kill was it", which is the question that quietly becomes
	wrong in co-op.
]]
function RunSession.awardXp(session: Session, amount: number)
	if amount <= 0 or not session.alive then
		return
	end

	Loadout.addXp(session.loadout, amount)
	sendXp(session)
	RunSession.offerIfOwed(session)
end

--[[ Health back, drawn on the bar with `shown`: every heal, `heal` and
     the kill heal below. ]]
local function restore(session: Session, amount: number, shown: boolean?)
	if not session.alive or amount <= 0 then
		return
	end

	session.health = math.min(session.maxHealth, session.health + amount)
	healthChanged:FireClient(
		session.player,
		session.health,
		session.maxHealth,
		if shown then amount else nil
	)
end

--[[
	Everything a kill is worth beyond the XP.

	Separate from `awardXp` because they answer different questions — one is
	progression, the other is a drafted ability paying out — and folding the
	heal into the XP call would make a future "XP without a kill" source heal
	the player for no reason.
]]

function RunSession.onEnemyKilled(session: Session, position: Vector3?)
	session.stageKills += 1
	Rewards.note(session.player, "kills", 1)
	RunSession.payEarned(session, RunSession.areaPay().killCoins * rewardScale, position)
	--[[ Battle Cry: a stack per kill, up to the cap; they lapse together
	     `duration` seconds after the last kill. The attribute tells the
	     client to play its cry. ]]
	if session.alive and session.melee.battleCry > 0 then
		local now = os.clock()
		local config = Balance.Player.battleCry
		if now > session.battleCryUntil then
			session.battleCryStacks = 0
		end
		--[[ War Frenzy: higher, and for longer. ]]
		local frenzy = if session.melee.warFrenzy > 0
			then Balance.Player.evolutions.warFrenzy
			else config
		session.battleCryStacks = math.min(session.battleCryStacks + 1, frenzy.maxStacks)
		session.battleCryUntil = now + frenzy.duration
	end
	--[[ Mana Surge: the kill charges the next cast (`ClassUpgrades.spendSurge`);
	     the attribute lights the staff and swells the orb the client draws. ]]
	if session.alive and session.upgrades.manaSurge > 0 and not session.surgeReady then
		session.surgeReady = true
		session.player:SetAttribute("ManaSurge", true)
	end
	--[[ Quickstep: the kill takes time off the dash's wait. The server
	     holds a dash to its cooldown from `lastDashAt`, so that moves back;
	     the attribute (a count, and the seconds) tells the client's own
	     dash to come back as much sooner (`Input/Dash.refund`). ]]
	if session.alive and session.upgrades.quickstep > 0 then
		session.lastDashAt -= session.upgrades.quickstep
		session.player:SetAttribute("DashRefund", session.upgrades.quickstep)
		local refunds = session.player:GetAttribute("DashRefunds")
		session.player:SetAttribute(
			"DashRefunds",
			(if type(refunds) == "number" then refunds else 0) + 1
		)
	end
	--[[ The cards that raise something out of the body want to know where
	     it fell, so this runs before the heal's early return. ]]
	local onKillAt = RunSession.onKillAt
	if session.alive and position and onKillAt then
		onKillAt(session, position)
	end
	if not session.alive or session.healPerKill <= 0 then
		return
	end

	if session.health >= session.maxHealth then
		return
	end

	-- through `restore`: BLOODTHIRST's kill heal is the one heal it allows
	restore(session, session.healPerKill * session.maxHealth)
end

--[[ Mending: a share of max health back every second, while alive and
     hurt. Sent to the client a few times a second, not every frame. ]]
function RunSession.regenerate(deltaTime: number, now: number)
	for _, session in sessions do
		if not session.alive or session.regenPerSecond <= 0 then
			continue
		end

		if session.health >= session.maxHealth then
			continue
		end

		session.health = math.min(
			session.maxHealth,
			session.health + session.regenPerSecond * session.maxHealth * deltaTime
		)

		if now - session.healthSentAt >= REGEN_SEND_INTERVAL then
			session.healthSentAt = now
			healthChanged:FireClient(session.player, session.health, session.maxHealth)
		end
	end
end

--[[ The current stage's payouts (`Config/Economy`), all zero for a stage
     with no area (the courtyards, the Moonlit Arena). ]]
local NO_PAY: Economy.Area =
	{ killCoins = 0, clearCoins = 0, bossItem = "", firstBossGems = 0, bossGems = 0 }

function RunSession.areaPay(): Economy.Area
	local area = CurrentStage.config().area
	return area and Economy.areas[area] or NO_PAY
end

--[[ Coins into the player's saved wallet, counted for this stage's
     summary, and told to the player (`Remotes.CoinsGained`: how many, and
     where they dropped, for a kill), so the coins can fly to the run's coin
     counter (`Fx/CoinDrops`). ]]
local coinsGained = Remotes.event(Remotes.CoinsGained)
function RunSession.payCoins(session: Session, amount: number, position: Vector3?)
	if amount <= 0 then
		return
	end
	session.stageCoins += amount
	Rewards.note(session.player, "coins", amount)
	Wallet.addCoins(session.player, amount, "Run")
	coinsGained:FireClient(session.player, amount, position)
end

--[[ Coins a run earns, a kill's or a clear's: `base` at the player's passes'
     scale (2x Coins, VIP; `Util/StoreRules.coinScale`) with a coin event's
     share (a 2x Coins weekend or live event, `Data/Boosts`), the run's win
     streak, its party's friend bonus, hard mode and Roblox Premium's tenth
     added (`Util/RunBonus`, `Data/Premium`), the part under a whole coin
     carried to the next. Anything else paid in a run (the tutorial's top-up
     to the first egg) goes through `payCoins` as it is. ]]
function RunSession.payEarned(session: Session, base: number, position: Vector3?)
	local scale = RunBonus.scale(
		StoreRules.coinScale(Passes.owned(session.player)) + Boosts.coinShare(),
		session.streak,
		Coop.partySize(),
		CurrentStage.hard(),
		Premium.has(session.player)
	)
	local whole, carry = StoreRules.scaleCoins(base, scale, session.coinCarry)
	session.coinCarry = carry
	RunSession.payCoins(session, whole, position)
end

--[[ This stage's boss is beaten: every player in the run gets its item and
     its gems (`Wallet.beatBoss`). ]]
function RunSession.payBoss()
	local area = CurrentStage.config().area
	if not area then
		return
	end
	for _, session in sessions do
		local gems, item = Wallet.beatBoss(session.player, area)
		Rewards.note(session.player, "bosses", 1)
		session.stageGems += gems
		session.stageItem = item
	end
end

--[[
	Credits a kill to the run of the player who made it, which may no longer
	be that player's current one — an arrow or a burn can outlive the run it
	came from. A session replaced since simply does not get it.

	The XP does not arrive here. It drops at `position` as crystals, which
	the player can walk over (`pickUpFloor`) and which are otherwise drawn
	in when the fight clears (`collectCrystals`); either way it is credited
	as they reach the player (`landXp`). Without a position there is nowhere
	to drop them, and the XP is credited at once.
]]
function RunSession.creditKill(owner: Player?, xp: number, position: Vector3?)
	if xp <= 0 or not owner then
		return
	end
	xp *= rewardScale

	local session = RunSession.get(owner)
	if not session then
		return
	end

	RunSession.onEnemyKilled(session, position)
	--[[ Co-op: the rest of the party is paid the kill's coins too. The kill
	     count and what a kill triggers (Battle Cry, healing) stay the
	     killer's. ]]
	if Coop.partySize() > 1 then
		for _, other in sessions do
			if other ~= session then
				RunSession.payEarned(other, RunSession.areaPay().killCoins * rewardScale)
			end
		end
	end

	if position then
		Pickups.dropForKill(owner, position, xp, session.random, function(point)
			return Arena.clampToWalls(Arena.resolve(point, 0.6), 0.6)
		end)
	else
		RunSession.awardXp(session, xp)
	end
end

--[[ Crystals carrying `amount` XP have set off for this player: it is
     credited when they arrive, a flight's time from now, so the XP bar and
     any level-up rise as they reach the player (owner, 2026-10-26). ]]
local function xpSetOff(session: Session, amount: number)
	table.insert(
		session.xpArriving,
		{ amount = amount, at = os.clock() + Balance.Pickups.collectFlight }
	)
end

--[[ XP taken from the floor: to the taker solo, and to every player in a
     co-op run, whoever's kill it was (`docs/COOP.md`). ]]
local function shareXp(session: Session, amount: number)
	if Coop.partySize() <= 1 then
		xpSetOff(session, amount)
		return
	end
	for _, other in sessions do
		xpSetOff(other, amount)
	end
end

--[[ Credits every batch of crystals that has reached its player by `now`.
     Called every frame the run is moving, so a card screen holds the rest
     until it closes. ]]
function RunSession.landXp(now: number)
	for _, session in sessions do
		local arriving = session.xpArriving
		local i = 1
		while i <= #arriving do
			local batch = arriving[i]
			if now >= batch.at then
				table.remove(arriving, i)
				RunSession.awardXp(session, batch.amount)
			else
				i += 1
			end
		end
	end
end

--[[ Draws in every crystal on the floor; each player is credited the XP of
     their own as it arrives. Called when a wave or a room clears. ]]
function RunSession.collectCrystals()
	for player, xp in Pickups.collectCrystals() do
		local session = RunSession.get(player)
		if session then
			shareXp(session, xp)
		end
	end
end

--[[ Restores a share of max health. Server-only, like damage. `shown`
     puts the amount up by the health bar as a "+N" (a heart's). Nothing
     heals on a BLOODTHIRST Daily Run but the twist's own kill heal
     (`onEnemyKilled`). ]]
function RunSession.heal(session: Session, amount: number, shown: boolean?)
	if DailyTwist.is("Bloodthirst") then
		return
	end
	restore(session, amount, shown)
end

--[[
	Hands each living player what they are standing on: their own crystals
	and any heart. Read from the server's own copy of where the player is,
	so a pickup is taken by being walked over and by nothing a client says.

	Hearts before crystals, because crystals can level the player up, and a
	card screen opening pauses the run before a heal would land.
]]
function RunSession.pickUpFloor()
	for _, session in sessions do
		local root = session.root
		if not root or not session.alive then
			continue
		end

		local taken = Pickups.takeHearts(session.player, root.Position)
		if taken > 0 then
			--[[ Shown as what the hearts are worth, even at full health. ]]
			RunSession.heal(session, taken * Balance.Pickups.heartHeal * session.maxHealth, true)
		end

		local xp = Pickups.takeCrystals(session.player, root.Position, nil, Coop.partySize() > 1)
		if xp > 0 then
			shareXp(session, xp)
		end
	end
end

--[[
	Redeals the open hand, if a reroll is left. The client asks; whether it
	may is decided here, by `Loadout.reroll`.
]]
function RunSession.reroll(session: Session): boolean
	local atFullHealth = session.health >= session.maxHealth - 1e-3
	local offer = Loadout.reroll(session.loadout, atFullHealth, session.random)
	if not offer then
		return false
	end
	-- a new hand to read: the idle clock starts over (`stepIdlePicks`)
	clearIdle(session)

	abilityOffer:FireClient(
		session.player,
		offer,
		session.loadout.level,
		session.loadout.offerSource or "Level",
		session.loadout.rerolls
	)
	return true
end

--[[
	Applies the player's choice of card.

	Returns whether it was legal. Everything about trusting the client stops
	here: `Loadout.choose` validates the index against the offer the server
	itself sent, and an invalid one changes nothing at all.
]]
function RunSession.chooseAbility(session: Session, index: number): boolean
	local source = session.loadout.offerSource or "Level"
	local ability = Loadout.choose(session.loadout, index)
	if not ability then
		return false
	end
	-- this hand's idle clock ends with it; one dealt below gets its own
	clearIdle(session)
	-- the tutorial's hands are fixed: its picks say nothing about the cards
	if not tutorial then
		Analytics.cardPicked(
			session.player,
			ability.id,
			ability.rarity,
			source,
			session.loadout.level
		)
	end

	RunSession.applyLoadout(session)

	--[[ After the rebuild, so a heal measured as a fraction of max health uses
	     the max health the card itself may have just raised. ]]
	local heal = AbilityEffects.instantHeal(ability.id, session.maxHealth)
	if heal > 0 and not DailyTwist.is("Bloodthirst") then
		session.health = math.min(session.maxHealth, session.health + heal)
		healthChanged:FireClient(session.player, session.health, session.maxHealth)
	end

	log.info("%s drafted %s (level %d)", session.player.Name, ability.id, session.loadout.level)

	sendXp(session)
	--[[ A player can level twice from one kill, so the next card opens as soon
	     as this one closes rather than waiting for another kill. ]]
	RunSession.offerIfOwed(session)
	return true
end

--[[ Clears the draft for a fresh run. Levels and abilities are run-local by
     design: the meta loop is Phase 6, and until then a death costs the build
     and nothing else. ]]
function RunSession.resetRun(session: Session)
	--[[ A Studio test request for a rarity outlives the run it was made in,
	     so dying before the next hand does not swallow it. ]]
	local forced = session.loadout.forceRarity
	local class = session.loadout.class
	local weapon = session.loadout.weapon
	session.loadout = Loadout.new()
	session.loadout.forceRarity = forced
	-- A new run is the same class.
	session.loadout.class = class
	-- and holds the same weapon (one the sandbox put in hand)
	session.loadout.weapon = weapon
	session.secondWindUsed = false
	session.petReviveUsed = false
	-- a new run may be revived once again (`Data/Purchases`)
	session.paidReviveUsed = false
	-- a screen left open when the run ended holds nothing now
	table.clear(session.meeting)
	session.roomCards = 0
	table.clear(session.cardLater)
	session.tipUntil = nil
	MenuHold.close(session.menu, os.clock(), CombatTuning.menuHold, CombatTuning.menuRefill)
	-- nor do crystals still flying in from it
	table.clear(session.xpArriving)
	RunSession.newStage(session)
	RunSession.applyLoadout(session)
	session.health = session.maxHealth
	sendXp(session)
	healthChanged:FireClient(session.player, session.health, session.maxHealth)
end

--[[ Defined with the damage path below; the co-op revive uses it too. ]]
local revive: (session: Session, health: number, kind: string) -> ()

--[[ Who sits in this server's run: a player off the title. ]]
local function inRun(session: Session): boolean
	return not session.atTitle and session.character ~= nil
end

--[[ Whether any player in the run other than `except` is up and fighting. ]]
function RunSession.anyStanding(except: Session?): boolean
	for _, other in sessions do
		if other ~= except and other.alive and inRun(other) then
			return true
		end
	end
	return false
end

--[[ Whether anyone in the run is down or out (co-op). ]]
function RunSession.anyDowned(): boolean
	for _, session in sessions do
		if session.downed or session.out then
			return true
		end
	end
	return false
end

local function publishDowned(session: Session)
	local player = session.player
	player:SetAttribute(
		"Downed",
		if session.downed then true elseif session.out then false else nil
	)
	player:SetAttribute(
		"ReviveProgress",
		if session.downed then session.reviveProgress / Coop.revive.hold else nil
	)
	player:SetAttribute(
		"DownedEndsAt",
		if session.downed
			then Workspace:GetServerTimeNow() + Coop.revive.bleedOut - (os.clock() - session.downedAt)
			else nil
	)
end

--[[ At zero health in a party with someone still standing. ]]
function RunSession.goDown(session: Session)
	session.alive = false
	session.downed = true
	session.out = false
	session.downedAt = os.clock()
	session.reviveProgress = 0
	session.stationarySince = nil
	log.info("%s is down", session.player.Name)
	publishDowned(session)
	healthChanged:FireClient(session.player, 0, session.maxHealth)
end

local function standUp(session: Session, share: number, kind: string)
	session.downed = false
	session.out = false
	session.reviveProgress = 0
	session.alive = session.character ~= nil
	publishDowned(session)
	revive(session, session.maxHealth * share, kind)
	healthChanged:FireClient(session.player, session.health, session.maxHealth)
end

--[[
	Every frame the run moves (co-op): a teammate in range fills a downed
	player's revive, leaving drains it, and the bleed-out puts them out for
	the room. Then, if nobody is standing any more, the run is lost — the
	last player standing going down, or leaving, is a wipe.
]]
function RunSession.stepDowned(deltaTime: number, now: number)
	local any = false
	for _, session in sessions do
		if not session.downed then
			if session.out then
				any = true
			end
			continue
		end
		any = true
		local root = session.root
		local inRange = false
		if root then
			for _, other in sessions do
				local helper = other.root
				if other ~= session and other.alive and helper then
					local flat = (helper.Position - root.Position) * Vector3.new(1, 0, 1)
					if flat.Magnitude <= Coop.revive.radius then
						inRange = true
						break
					end
				end
			end
		end
		local before = session.reviveProgress
		session.reviveProgress = Coop.reviveStep(before, deltaTime, inRange)
		if session.reviveProgress >= Coop.revive.hold then
			log.info("%s was stood up by a teammate", session.player.Name)
			standUp(session, Coop.revive.health, "Revive")
		elseif now - session.downedAt >= Coop.revive.bleedOut and not inRange then
			session.downed = false
			session.out = true
			session.reviveProgress = 0
			log.info("%s bled out: out until the next room", session.player.Name)
			publishDowned(session)
		elseif session.reviveProgress ~= before then
			publishDowned(session)
		end
	end
	if any and not RunSession.anyStanding() then
		log.info("nobody standing: the run is lost")
		local handler = RunSession.onDeath
		for _, session in sessions do
			if session.downed or session.out then
				session.downed = false
				session.out = false
				publishDowned(session)
				local humanoid = session.humanoid
				if humanoid then
					humanoid.Health = 0
				end
			end
		end
		if handler then
			handler(nil :: any)
		end
	end
end

--[[ A new room (co-op): everyone down or out comes back into it, at the
     share of health the out ones return at. ]]
function RunSession.returnTheDowned()
	for _, session in sessions do
		if session.downed or session.out then
			standUp(session, Coop.revive.returnHealth, "Revive")
		end
	end
end

--[[ The Robux revive (`Data/Purchases`, through `RoomController.revive`):
     back up at full health behind the revive's shield, with the run's one
     paid revive spent. Called once the room has been entered again, so the
     shield and the call-out are where the player now stands. ]]
function RunSession.paidRevive(session: Session)
	session.paidReviveUsed = true
	session.downed = false
	session.out = false
	session.reviveProgress = 0
	session.alive = session.character ~= nil
	publishDowned(session)
	revive(session, session.maxHealth, "Revive")
	healthChanged:FireClient(session.player, session.health, session.maxHealth)
end

--[[ The boss's free retry (`Util/BossRetry`, through
     `RoomController.requestRestart`): back up at full health behind the
     revive's shield, as `paidRevive` is, with the paid revive left as it
     was. Called once the boss's room has been entered again. ]]
function RunSession.freeRevive(session: Session)
	session.downed = false
	session.out = false
	session.reviveProgress = 0
	session.alive = session.character ~= nil
	publishDowned(session)
	revive(session, session.maxHealth, "Revive")
	healthChanged:FireClient(session.player, session.health, session.maxHealth)
end

--[[ Co-op, a revive bought by someone else: this player sits the room out,
     as one who bled out does, and is back for the next room
     (`returnTheDowned`). ]]
function RunSession.sitOut(session: Session)
	session.alive = false
	session.downed = false
	session.out = true
	session.reviveProgress = 0
	session.stationarySince = nil
	publishDowned(session)
	healthChanged:FireClient(session.player, 0, session.maxHealth)
end

--[[ Clears down and out without a revive: a run reset. ]]
local function clearDowned(session: Session)
	if session.downed or session.out then
		session.downed = false
		session.out = false
		session.reviveProgress = 0
		session.alive = session.character ~= nil
		publishDowned(session)
	end
end

--[[ A stage is starting: its revives are full again. ]]
function RunSession.newStage(session: Session)
	clearDowned(session)
	session.revivesLeft = Balance.Revive.perStage
	session.stageKills = 0
	session.stageCoins = 0
	session.stageGems = 0
	session.classClears = 0
	session.stageItem = nil
	session.stageStartedAt = os.clock()
	session.invulnerableUntil = 0
	session.untargetableUntil = 0
	-- no chill is carried into a new stage, and no packed snow
	session.player:SetAttribute("ChilledUntil", nil)
	session.footingUntil = 0
	session.player:SetAttribute("PackedSnowUntil", nil)
	session.nextAttackHaste = 1
	-- no streak rides on a stage until `RoomController` says one does
	session.streak = 0
end

--[[
	A Daily Run's stage starts for this player (`Config/Daily`), or (`day`
	nil) a run that is not one, or the lobby. Called by `RoomController`
	after the run's loadouts are fresh, as the twist is published.

	The day's card draws: this player's Random seeded by the day, so the
	same picks are dealt the same cards. The day's twist: NO CHOICE's
	one-card hands and no redeals, LUCKY DRAFT's rarities, MYTHIC LOAN's
	weapon (the one held before goes back when the daily run ends), HEAD
	START's three cards, the day's own. The rest of the twists are read
	where they act (`Util/DailyTwist`).
]]
function RunSession.dailyStart(session: Session, day: number?)
	local loadout = session.loadout
	local loan = session.dailyLoan
	if loan then
		loadout.weapon = loan.weapon
		session.dailyLoan = nil
	end
	loadout.offerSize = nil
	loadout.lucky = nil
	-- the pets in their slots again (LONE WOLF took them off)
	Hatchery.apply(session.player)
	if day then
		session.random = Random.new(DailyRules.seed(day))
		local twist = DailyRules.twistOf(day).key
		if twist == "OneCard" then
			loadout.offerSize = Daily.oneCard
			loadout.rerolls = 0
		elseif twist == "Lucky" then
			loadout.lucky = Daily.lucky
		elseif twist == "Mythic" then
			local stage = CurrentStage.config()
			local area = 1
			for index, key in Daily.areaOrder do
				if key == stage.area then
					area = index
				end
			end
			local weapon = DailyRules.mythicFor(day, loadout.class, ShopRules.catalog(), area)
			if weapon then
				session.dailyLoan = { weapon = loadout.weapon }
				loadout.weapon = weapon
			end
		elseif twist == "LoneWolf" then
			-- no pet at heel, none fighting (`Combat/PetCombat` reads these)
			for _, attribute in Eggs.slots do
				session.player:SetAttribute(attribute, nil)
			end
		elseif twist == "HeadStart" then
			local deal = Random.new(DailyRules.seed(day) + 1)
			for _, id in Loadout.rollOffer(loadout, true, deal, Daily.headStart) do
				local ability = Abilities.byId[id]
				if ability and not ability.instant then
					loadout.counts[id] = (loadout.counts[id] or 0) + 1
				end
			end
		end
	end
	RunSession.applyLoadout(session)
	session.health = session.maxHealth
	healthChanged:FireClient(session.player, session.health, session.maxHealth)
	sendXp(session)
end

--[[ Snowbud's Packed Snow goes down under this player (`Config/PetCombat`
     `footing`): for `seconds` the floor within `radius` of where they stand
     is sure footing. The client is told where and until when (server
     time), since the sliding is its own (`Input/IceSlide`). ]]
function RunSession.packSnow(session: Session, radius: number, seconds: number)
	local root = session.root
	if not root or not session.alive then
		return
	end
	session.footingAt = Vector3.new(root.Position.X, 0, root.Position.Z)
	session.footingRadius = radius
	session.footingUntil = os.clock() + seconds
	session.player:SetAttribute("PackedSnow", Vector3.new(root.Position.X, radius, root.Position.Z))
	session.player:SetAttribute("PackedSnowUntil", Workspace:GetServerTimeNow() + seconds)
end

--[[ Whether this player stands on their Snowbud's packed snow now: nothing
     pushes or pulls them there. ]]
function RunSession.footed(session: Session): boolean
	local root = session.root
	if not root or os.clock() >= session.footingUntil then
		return false
	end
	local away =
		Vector3.new(root.Position.X - session.footingAt.X, 0, root.Position.Z - session.footingAt.Z)
	return away.Magnitude <= session.footingRadius
end

--[[ A chill (`Balance.Chill`; the Snow Sprite's snowflake, the Yeti's
     snowball, Rimeheart's fist): this player walks slower for `seconds`.
     The client does the walking, so it is told when the chill ends
     (`ChilledUntil`, server time, on the player), as Windrunner's stacks
     are. A new chill starts the time again and never stacks; a shorter one
     never cuts a longer one short. ]]
function RunSession.chill(session: Session, seconds: number)
	if not session.alive or seconds <= 0 then
		return
	end
	-- on Snowbud's packed snow a chill lasts half as long
	if RunSession.footed(session) then
		seconds /= 2
	end
	local untilTime = Workspace:GetServerTimeNow() + seconds
	local current = session.player:GetAttribute("ChilledUntil")
	if type(current) ~= "number" or untilTime > current then
		session.player:SetAttribute("ChilledUntil", untilTime)
	end
end

--[[ Whether nothing can hurt this player right now: a revive's shield, or
     a melee class mid-swing. ]]
function RunSession.isInvulnerable(session: Session): boolean
	local now = os.clock()
	return now < session.invulnerableUntil
		or now < session.untargetableUntil
		or (now >= session.guardFrom and now < session.guardUntil)
end

--[[ The untargetable window (docs/CARD-IDEAS.md, "build these once"): for
     `seconds` no enemy picks this player out (`EnemyManager`'s nearest
     player skips them) and nothing hurts them. Skyfall's leap. The later of
     two windows holds. `UntargetableUntil` (server time) on the player, for
     every client to draw it. ]]
function RunSession.untargetable(session: Session, seconds: number)
	if seconds <= 0 then
		return
	end
	local now = os.clock()
	session.untargetableUntil = math.max(session.untargetableUntil, now + seconds)
	session.player:SetAttribute(
		"UntargetableUntil",
		Workspace:GetServerTimeNow() + (session.untargetableUntil - now)
	)
end

--[[ Whether enemies should look past this player right now. ]]
function RunSession.isUntargetable(session: Session): boolean
	return os.clock() < session.untargetableUntil
end

--[[ Health a player spends on purpose (Overcharge's cast): never the last
     point of it, and never through anything that answers a hit -- no dodge,
     no shield, no Counter Strike, no pet. Whether it was paid. ]]
function RunSession.spendHealth(session: Session, amount: number): boolean
	if not session.alive or amount <= 0 or session.health - amount < 1 then
		return false
	end
	session.health -= amount
	healthChanged:FireClient(session.player, session.health, session.maxHealth)
	return true
end

--[[ Whether a melee class's guard is what keeps it safe right now (mid-swing,
     not a revive's grace): Steadfast's plates flash on it, and Riposte
     throws a shot it caught back (`Combat/ProjectileSystem`). ]]
function RunSession.guarding(session: Session): boolean
	local now = os.clock()
	return now >= session.invulnerableUntil
		and now >= session.guardFrom
		and now < session.guardUntil
end

function RunSession.get(player: Player): Session?
	return sessions[player]
end

--[[ Iterating sessions rather than Players keeps callers co-op-shaped. ]]
function RunSession.all(): { [Player]: Session }
	return sessions
end

function RunSession.destroy(player: Player)
	local session = sessions[player]
	if not session then
		return
	end

	session.pipeline:clear()
	sessions[player] = nil
	log.info("session destroyed for %s", player.Name)
end

--[[
	Binds a freshly spawned character. Called from the server bootstrap, never
	from the client.
]]
function RunSession.bindCharacter(session: Session, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?

	if not humanoid or not root then
		--[[ A character that was swapped out while we waited is not a failure.
		     The title hold and the class screen both replace the body before
		     the player reaches the lobby, and `WaitForChild` on a model that
		     has left the DataModel only ever times out. The next
		     `CharacterAdded` binds the real one, so only a character still
		     standing as the player's own is worth warning about — warning on
		     the rest sends whoever reads the log chasing a bug that is not
		     there (owner's playtest, 2026-10-30). ]]
		if character.Parent == nil or session.player.Character ~= character then
			return
		end
		log.warn("character for %s never produced a Humanoid/root", session.player.Name)
		return
	end

	humanoid.WalkSpeed = Balance.Player.moveSpeed
	--[[
		The archer faces its target while shooting and its direction while
		moving, so the default "face the way you walk" behaviour is off and the
		client drives facing instead.
	]]
	humanoid.AutoRotate = false
	--[[
		Health is tracked on the session, not on the Humanoid, so that run rules
		(Extra Life, Devil-room max-HP costs) have one owner. The Humanoid is
		kept at full so Roblox never kills the character out from under us.
	]]
	humanoid.MaxHealth = math.huge
	humanoid.Health = math.huge

	--[[
		No jumping inside a run.

		Walking is the only defensive verb this game has — no dodge, no dash,
		no block (docs/RESEARCH-archero.md §1). A jump is a dodge that costs no
		ground, so it would answer the one question move-or-shoot exists to
		ask: can you afford to stop where you are? Letting a player hop a
		telegraphed line without giving up their firing position deletes the
		decision rather than testing it.

		Set three ways on purpose. `UseJumpPower` decides which of the two
		height properties the engine reads, so zeroing only one leaves the
		other live, and disabling the state stops the jump animation and the
		freefall transition firing from anything that bypasses both.

		The lobby is not a run and re-enables all of this (`allowJump`).
	]]
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)

	session.character = character
	session.humanoid = humanoid
	session.root = root
	--[[ A body lost while its player was alive is the player's own doing
	     (Reset Character, or an exploit killing the Humanoid). The new one
	     came back at full health mid-run, a free heal on demand, and a
	     downed player stood themselves up (found 2026-11-28, the
	     speedrunner pass). It carries on with what the old one had. ]]
	local carried = session.carried
	session.carried = nil
	session.health = if carried
		then math.clamp(carried, 1, session.maxHealth)
		else session.maxHealth
	--[[ A body back while sitting a room out (a teammate's revive,
	     `sitOut`) stays out until the next room stands it up, and one back
	     while down is still down. ]]
	session.alive = not session.out and not session.downed
	session.lastFiredAt = 0
	session.swingIndex = 0
	session.player:SetAttribute("Combo", nil)
	session.stationarySince = nil
	RunSession.scaleBody(session)

	healthChanged:FireClient(session.player, session.health, session.maxHealth)
end

--[[ Colossus (`Config/Abilities`): the body at the card's size while it is
     held, its own size otherwise. `Model:ScaleTo` grows every part, joint
     and the weapon in hand together, so the sword stays in the hand; the
     server's rules never read the body's size (shots leave from
     `Aim.shotOrigin`, blows from `SwingBox`), so this is how he looks, not
     what he hits. ]]
function RunSession.scaleBody(session: Session)
	local character = session.character
	if not character or not character.PrimaryPart or not character.Parent then
		return
	end
	local want = if session.melee.colossus > 0 then Balance.Player.colossus.scale else 1
	if math.abs(character:GetScale() - want) > 0.01 then
		character:ScaleTo(want)
	end
end

--[[ Jumping on in the lobby (owner, 2026-10-26: "let players sprint and
     jump in the lobby"), off again for a run, the same three ways
     `bindCharacter` takes it away. The client, which owns the character's
     physics, enables the state on its side too (`Input/MoveController`). ]]
function RunSession.allowJump(session: Session, allowed: boolean)
	local humanoid = session.humanoid
	if not humanoid then
		return
	end
	local height = if allowed then LobbyConfig.jumpHeight else 0
	humanoid.JumpHeight = height
	-- the same jump in JumpPower's terms, v = sqrt(2 g h)
	humanoid.JumpPower = math.sqrt(2 * Workspace.Gravity * height)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, allowed)
end

function RunSession.unbindCharacter(session: Session)
	--[[ Lost while alive, in a run: the next body has this much, not a full
	     bar. In the lobby a body is swapped for a new look and nothing is at
	     stake, so there it comes back whole as it always did. ]]
	if session.alive and Workspace:GetAttribute("InLobby") ~= true then
		session.carried = session.health
	end
	session.character = nil
	session.humanoid = nil
	session.root = nil
	session.alive = false
	session.stationarySince = nil
end

--[[ Brings a player back from a killing blow at `health`, untouchable for
     a moment, with the enemy shots around them cleared. ]]
--[[ The share of max health the player's pet revives them at (the
     Glimmerhorn, `Config/PetCombat`), or nil. ]]
local function petRevive(session: Session): number?
	for _, attribute in Eggs.slots do
		local pet = session.player:GetAttribute(attribute)
		local spec = if type(pet) == "string" then PetCombat.pets[pet] else nil
		if spec and spec.revive then
			return spec.revive
		end
	end
	return nil
end

--[[ The player's pet that guards (the Mossback Snail), for its Attack. ]]
local function guardPet(session: Session): string?
	for _, attribute in Eggs.slots do
		local pet = session.player:GetAttribute(attribute)
		local spec = if type(pet) == "string" then PetCombat.pets[pet] else nil
		if spec and spec.guard then
			return pet :: string
		end
	end
	return nil
end

function revive(session: Session, health: number, kind: string)
	session.health = math.max(1, health)
	session.invulnerableUntil = os.clock() + Balance.Revive.invulnerable

	local position = if session.root then session.root.Position else Vector3.zero
	local handler = RunSession.onRevive
	if handler then
		handler(session, position)
	end

	-- which save it was, so Second Wind can be drawn as itself
	playerRevived:FireAllClients(session.player, position, Balance.Revive.invulnerable, kind)
end

--[[
	Applies damage. Server-only: there is no client path into this function, and
	the amount is never supplied by a client.
]]
function RunSession.applyDamage(session: Session, amount: number)
	if not session.alive or amount <= 0 then
		return
	end
	if RunSession.isInvulnerable(session) then
		--[[ A swing's guard caught it (Steadfast's plates flash); a revive's
		     grace says nothing. ]]
		if RunSession.guarding(session) then
			playerDodged:FireClient(session.player, "Guard")
		end
		return
	end

	--[[ The first levels' breath after a hit (`StageConfig.hitGrace`): the
	     one that just landed is the only one for that long. ]]
	local grace = CurrentStage.config().hitGrace
	if grace and os.clock() - session.lastHurtAt < grace then
		return
	end

	--[[ Agility: rolled on the session's own Random, by the server. ]]
	if session.dodgeChance > 0 and session.random:NextNumber() < session.dodgeChance then
		playerDodged:FireClient(session.player, "Agility")
		return
	end

	--[[ Arcane Shield: up, it takes the whole hit and goes, back after the
	     card's seconds (its level is shields a second). `ArcaneShieldAt` is
	     when (server time), for every client to shatter the ring and raise
	     it again (`Fx/Upgrades/ClassCardFx`). ]]
	local shieldRate = session.upgrades.arcaneShield
	if shieldRate > 0 and os.clock() >= session.shieldUpAt then
		local shieldEvery = 1 / shieldRate
		session.shieldUpAt = os.clock() + shieldEvery
		session.player:SetAttribute("ArcaneShieldAt", Workspace:GetServerTimeNow() + shieldEvery)
		return
	end

	--[[ The Mossback Snail's shell takes it (`Combat/PetCombat`), and the
	     snail flies in front of its owner to show it (its Attack). ]]
	if session.petGuard then
		session.petGuard = false
		playerDodged:FireClient(session.player, "Guard")
		local shell = guardPet(session)
		petAttack:FireAllClients(session.player, shell)
		--[[ A shell that answers: the Thistle Mole's thorns go out into
		     whatever was close enough to hit its owner (`reflect`). ]]
		local blocked = RunSession.onShellBlock
		if shell and blocked then
			blocked(session, shell)
		end
		return
	end

	amount *= session.damageTaken
	--[[ Stone Skin: stood still long enough, a stone guard takes the sting
	     out of this hit, then charges again from now
	     (`Shared/Combat/Stillness`). `StoneSkinAt` (server time) tells every
	     client it broke. ]]
	local stone = session.melee.stoneSkin
	if
		stone > 0
		and Stillness.ready(
			session.stationarySince,
			session.stoneSpentAt,
			Balance.Player.stoneSkin.charge,
			os.clock()
		)
	then
		amount = Shelter.reduce(amount, stone)
		session.stoneSpentAt = os.clock()
		session.player:SetAttribute("StoneSkinAt", Workspace:GetServerTimeNow())
	end
	--[[ The Slate Turtle is tucked in beside its owner: everything is
	     smaller while it lasts (`Shared/Util/Shelter`). After every other
	     reduction, so it cuts what would actually have landed. ]]
	if os.clock() < session.petShelterUntil then
		amount = Shelter.reduce(amount, session.petShelterCut)
	end
	--[[ The Bog Beaver's mud soaks what is left, until it is spent
	     (`Shared/Util/MudCoat`). Last, so it pays out only for damage that
	     would really have landed. ]]
	if session.petCoat > 0 and os.clock() < session.petCoatUntil then
		local through, left = MudCoat.soak(session.petCoat, amount)
		session.petCoat = left
		amount = through
	end
	if amount <= 0 then
		return
	end
	--[[ GLASS CANNON (the Daily Run's twist): whatever lands is all of it. ]]
	if DailyTwist.is("Glass") then
		amount = math.max(amount, session.health)
	end
	--[[ The tutorial cannot be lost (owner, 2026-11-14, the kid playtest:
	     two deaths in it lost the player before the lobby): health stops at
	     `Tutorial.healthFloor` there. ]]
	local floor = if tutorial then Tutorial.healthFloor else 0
	session.health = math.max(math.min(floor, session.health), session.health - amount)
	--[[ Arms the Buoy Puffer: it answers damage that landed, nothing else. ]]
	session.lastHurtAt = os.clock()
	playerDamaged:FireClient(session.player, amount)
	local hurt = RunSession.onHurt
	if hurt then
		hurt(session)
	end

	--[[
		A killing blow is undone, if anything can: Second Wind first — a
		drafted ability is the player's own save — at its share of max
		health, once a run; then the stage's revive, at full health. Either
		way a moment untouchable and the shots around them cleared, or the
		volley that killed them would kill them again.
	]]
	if session.health <= 0 then
		if session.secondWind > 0 and not session.secondWindUsed then
			session.secondWindUsed = true
			revive(session, session.maxHealth * session.secondWind, "SecondWind")
			log.info("%s survived on Second Wind", session.player.Name)
		elseif not session.petReviveUsed and petRevive(session) then
			-- the Glimmerhorn's, once a run
			session.petReviveUsed = true
			revive(session, session.maxHealth * (petRevive(session) or 0), "Revive")
			log.info("%s revived by their pet", session.player.Name)
		elseif session.revivesLeft > 0 then
			session.revivesLeft -= 1
			revive(session, session.maxHealth, "Revive")
			log.info("%s revived (%d left)", session.player.Name, session.revivesLeft)
		end
	end

	healthChanged:FireClient(session.player, session.health, session.maxHealth)

	if session.health > 0 then
		return
	end

	--[[ Co-op: down rather than dead while a teammate still stands, who
	     can stand them up (`Coop.revive`). The run ends only when nobody
	     does. ]]
	if Coop.partySize() > 1 and RunSession.anyStanding(session) then
		RunSession.goDown(session)
		return
	end

	session.alive = false
	log.info("%s died", session.player.Name)

	--[[
		Phase 1 has no run structure to fail out of, so death is just a respawn.
		Phase 2 replaces this with the real run-end flow.
	]]
	local humanoid = session.humanoid
	if humanoid then
		humanoid.Health = 0
	end

	local handler = RunSession.onDeath
	if handler then
		handler(session)
	end
end

function RunSession.isStationary(session: Session, now: number): boolean
	local humanoid = session.humanoid
	if not humanoid or not session.alive then
		return false
	end

	local moving = humanoid.MoveDirection.Magnitude > Balance.Player.stationaryThreshold
	return FireRhythm.settle(session, moving, now)
end

--[[ The world moves again after standing still (a card screen, a boss's
     banner, a NEW ENEMY! screen): every player's attack starts over, a full
     settle and cooldown from now, as the client's prediction does on its own
     resume. Without it the first frame back fired at once, and the hit landed
     before the client had drawn the shot or played the attack. ]]
function RunSession.resumeAttacks(now: number)
	for _, session in sessions do
		FireRhythm.resume(session, now)
	end
end

Players.PlayerRemoving:Connect(RunSession.destroy)

return RunSession
