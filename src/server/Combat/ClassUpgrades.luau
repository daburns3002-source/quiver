--!strict
--[[
	The class upgrades the owner picked on 2026-10-27
	(docs/UPGRADES-BRAINSTORM.md, `Config/Abilities`): the build-defining
	cards that act beside the shot rather than inside it.

	- Phoenix Arrow (Ranger, Mythic): every 8th volley a phoenix flies
	  through every enemy to the wall, leaving burning ground behind it.
	- Rain of Arrows (Ranger, Legendary): every 6th volley an arrow goes up
	  and a rain of them falls on the target's area.
	- Black Hole (Arcanist, Mythic): every 7th cast a black orb opens a hole
	  at the target that drags enemies in, then implodes.
	- Elemental Orbs (Arcanist, Epic): casts cycle fire, ice and lightning.
	- Arcane Turret (Arcanist, Legendary): every 10 s a crystal hovers beside
	  the Arcanist and casts orbs of its own.
	- Titan's Grip (Warden, Mythic): the swing itself is grown in
	  `Combat/MeleeSystem` (`MeleeStats.reachScale`); here, the slam's shake.
	- Counter Strike (Warden, Epic): a hit taken charges the next blow.

	The class cards of 2026-11-13 (owner's pick C):
	- Sniper Shot (Ranger, Rare): standing still readies a sniper arrow,
	  fired with the next volley, through everything, always a crit.
	- Split Shot (Ranger, Epic) and Wind Arrows (Ranger, Uncommon): put on
	  each arrow here (`dress`), resolved in `Combat/ProjectileSystem`.
	- Mana Surge (Arcanist, Rare): a kill (`RunSession.onEnemyKilled`)
	  charges the next cast, spent here (`spendSurge`).
	- Frost Orb (Arcanist, Uncommon): put on each orb here (`dress`).
	- Shield Throw (Warden, Rare): the dash throws a shield that hops
	  enemy to enemy (`onDash`).
	- Blade Storm (Warden, Legendary): every 5th blow that lands throws the
	  sword out and back (`afterBlow`).
	Wave 2's last five (2026-11-26):
	- Split Orb and Gravity Well (Arcanist, Epic and Legendary): put on each
	  orb here (`dress`), resolved in `Combat/ProjectileSystem`.
	- Orbiting Orb (Arcanist, Legendary): orbs circle the Arcanist and
	  strike what they touch (`step`, through `orbitCuts`, which the
	  Assassin's Phantom Blades share).
	Echo Slash and Riposte (Warden) live where they act
	(`Combat/MeleeSystem`, `Combat/ProjectileSystem`).
	Arcane Shield and Sunder live where they act (`RunSession.applyDamage`,
	`EnemyManager.sunder`).
	And the owner's picks of 2026-11-03 (`docs/CARD-IDEAS.md`):

	- Windrunner (Ranger, Rare): volleys bank move speed, which lapses.
	- Thornfall (Ranger, Epic): a kill plants arrows that fire outward.
	- Headhunter (Ranger, Legendary): every Nth shot is a guaranteed crit.
	- Ghost Quiver (Ranger, Legendary): an archer behind copies the volley.
	- Twin Elements (Arcanist, Epic): the cast's orbs alternate fire and ice
	  (the extra orb itself is a lane in `AbilityEffects.stages`).
	- Time Dilation (Arcanist, Legendary): a hit leaves a crawling field.
	- Prismatic Burst (Arcanist, Legendary): a kill bursts into shards.
	- Bull Rush (Warden, Rare): the dash runs enemies down.
	- Vengeful Spirit (Warden, Legendary): a kill raises a sword.

	Guard Break and Blood Pact are blows, so they live in
	`Combat/MeleeSystem` with the rest of the swing.

	And the nineteen left of that doc's forty (2026-11-27, owner: "Build all
	nineteen"), each on machinery already here or one of the shared pieces
	the doc asked for: the stillness channel (`Shared/Combat/Stillness`), the
	untargetable window (`RunSession.untargetable`), the orbiting hitter
	(`orbitCuts`) and a landing hook (`onShotLanded`, where a shot of the
	player's own volley struck).

	- Hunter's Mark (Ranger, Assassin): the nearest enemy is marked (`step`).
	- Pin Down, Serpent Arrow's bite, Siphon, Rune Circle, Arcane Tether: a
	  shot landed (`onShotLanded`).
	- Trick Shot and Mana Burn: put on each shot (`dress`), resolved in
	  `Combat/ProjectileSystem`; Serpent Arrow's weave is a stage.
	- Barrage, Skyfall, Singularity: after a volley (`afterVolley`).
	- Overcharge: on the cast going now (`castScale`).
	- Starfall (Arcanist, Assassin): on a clock while fighting (`step`).
	- Bellow: every few blows (`afterBlow`). Blade Cyclone: blades while he
	  stands still (`step`). Reaper's Harvest: a kill (`onKillAt`).
	  Colossus: every few slams (`slammed`; his size and health are
	  `RunSession.scaleBody` and `AbilityEffects`). Stone Skin is the hit
	  (`RunSession.applyDamage`) and Grave Chains the slam
	  (`Combat/MeleeSystem`); only what they show is published here.

	Each reads its level from the session (`AbilityEffects.ServerStats`), so
	nothing here asks for a card by name; the counters and timers live here,
	per session. Server-authoritative like every other hit: damage goes
	through `EnemyManager.damage` and kills are credited to the owner. The
	clients only draw: `Remotes.UpgradeFx` and the player's attributes
	(`OrbElement`, `TurretUntil`, `CounterReady`, `CounterAt`) feed
	`Fx/Upgrades/*BuildFx`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Aim = require(ReplicatedStorage.Shared.Combat.Aim)
local AreaStrikes = require(script.Parent.AreaStrikes)
local Arena = require(script.Parent.Parent.Arena.Arena)
local AssassinRules = require(ReplicatedStorage.Shared.Combat.AssassinRules)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Classes = require(ReplicatedStorage.Shared.Config.Classes)
local EnemyManager = require(script.Parent.Parent.Enemies.EnemyManager)
local ProjectileSystem = require(script.Parent.ProjectileSystem)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RunSession = require(script.Parent.Parent.Run.RunSession)
local ShotPipeline = require(ReplicatedStorage.Shared.Combat.ShotPipeline)
local Stillness = require(ReplicatedStorage.Shared.Combat.Stillness)
local Targeting = require(script.Parent.Targeting)
local Types = require(ReplicatedStorage.Shared.Types)

type Session = RunSession.Session

local ClassUpgrades = {}

local upgradeFx = Remotes.event(Remotes.UpgradeFx)
local shotFired = Remotes.event(Remotes.ShotFired)

--[[ Elemental Orbs' cycle, in the order the owner named it. ]]
local ELEMENTS = { "Fire", "Ice", "Lightning" }

--[[ A gap between steps longer than this is the world standing still
     behind a card screen; none of it may count (as `AreaStrikes`). ]]
local PAUSE = 0.25

type State = {
	--[[ Volleys (casts) fired this run, for the every-nth cards. ]]
	volleys: number,
	--[[ Elemental Orbs: the next cast's place in `ELEMENTS`, and the one
	     last published on the player. ]]
	element: number,
	shownElement: string?,
	--[[ Counter Strike: a hit has charged the next blow. ]]
	counterReady: boolean,
	--[[ Arcane Turret: when the next crystal appears, when the one up goes,
	     and when it casts next (os.clock); nil before the first fight. ]]
	turretNextAt: number?,
	turretUntil: number,
	turretCastAt: number,
	--[[ Sniper Shot: when the last sniper arrow left (os.clock), and
	     whether one is ready, as last published. ]]
	sniperAt: number,
	sniperShown: boolean,
	--[[ Blade Storm: blows landed this run. ]]
	blows: number,
	--[[ Orbiting Orb: when each enemy may be struck again (os.clock), and
	     how many orbs were last published on the player. ]]
	orbAgain: { [Model]: number },
	shownOrbs: number,
	--[[ Windrunner: stacks banked, and when they all lapse (os.clock). ]]
	windStacks: number,
	windUntil: number,
	--[[ Headhunter and Twin Elements: shots dressed this run. One counter
	     serves both — "every Nth shot" and "alternate fire and ice" are
	     both questions about which shot this is. ]]
	shots: number,
	--[[ Bull Rush: while the dash is running, and what it has already run
	     through, so one dash hits an enemy once. ]]
	rushUntil: number,
	rushHit: { [Model]: true },
	--[[ Blood Pact: whether it is paying out, so the client is told the
	     moment it engages and not every frame it stays engaged. ]]
	pactOn: boolean,
	--[[ The nineteen (2026-11-27). Hunter's Mark: the enemy marked last
	     (nil none) and when the mark is refreshed next. ]]
	marked: Model?,
	markAt: number,
	--[[ Pin Down: when each enemy may be rooted again (os.clock). Serpent
	     Arrow: when a bite was last shown. ]]
	pinned: { [Model]: number },
	bitAt: number,
	--[[ Barrage and Singularity: when each charge was last spent, for the
	     stillness channel; what was last published of each. ]]
	barrageAt: number,
	barrageShown: boolean,
	singularAt: number,
	singularShown: number?,
	--[[ Siphon: the last volley counted, and casts that landed. ]]
	siphonVolley: number?,
	siphonLanded: number,
	--[[ Overcharge: casts made this run. ]]
	casts: number,
	--[[ Rune Circle: no new rune before this. ]]
	runeAt: number,
	--[[ Arcane Tether: this player's ties, while they last. ]]
	tethers: { { a: Model, endsAt: number } },
	--[[ Starfall: when the next meteors fall; nil before the first fight. ]]
	starNextAt: number?,
	--[[ Bellow: blows this run. Colossus: slams this run. ]]
	bellows: number,
	slams: number,
	--[[ Stone Skin's guard as last published. ]]
	stoneShown: boolean,
	--[[ Blade Cyclone: when each enemy may be cut again, and how many
	     blades were last published. ]]
	cycloneAgain: { [Model]: number },
	cycloneShown: number,
}

local states: { [Session]: State } = setmetatable({}, { __mode = "k" }) :: any

--[[ A black hole on its way or open. ]]
type Hole = {
	session: Session,
	at: Vector3,
	--[[ Its reach and its implosion: Black Hole's, or Event Horizon's
	     (`Balance.Player.evolutions.eventHorizon`). ]]
	pullRadius: number,
	implodeRadius: number,
	implodeDamage: number,
	opensAt: number,
	endsAt: number,
	tickAt: number,
}
local holes: { Hole } = {}

--[[ A patch of the phoenix's fire, dropped as the phoenix passes. ]]
type Ember = {
	session: Session,
	at: Vector3,
	dropAt: number,
	--[[ The patch: the phoenix's, or Sunfire Phoenix's wider, longer one. ]]
	radius: number,
	duration: number,
}
local embers: { Ember } = {}

--[[ One hop of a thrown shield: the enemy it was sent at, where the
     shield came from, and when it arrives. ]]
type Hop = {
	session: Session,
	model: Model,
	from: Vector3,
	hitAt: number,
	--[[ What the hop deals as it lands. ]]
	damage: number,
}
local hops: { Hop } = {}

--[[ A sword thrown by Blade Storm: where from, which way, how far, when,
     and what each pass has already struck. ]]
type Blade = {
	session: Session,
	origin: Vector3,
	direction: Vector3,
	length: number,
	startsAt: number,
	struckOut: { [Model]: boolean },
	struckBack: { [Model]: boolean },
}
local blades: { Blade } = {}
--[[ Vengeful Spirit: a sword risen from a kill, hovering by its Warden
     until `endsAt` and striking at `strikeAt` (os.clock). `slot` is which
     side of him it hangs on, so two do not sit in the same place. ]]
type Spirit = { session: Session, endsAt: number, strikeAt: number, slot: number }
local spirits: { Spirit } = {}

--[[ Time Dilation: a patch of crawling ground, left where a shot landed. ]]
type Field = { session: Session, at: Vector3, endsAt: number, radius: number }
local fields: { Field } = {}

--[[ Singularity: the great orb rolling out, dragging what is near it along
     its line (the orb itself is an invented shot that pierces all). ]]
type Roll = {
	session: Session,
	origin: Vector3,
	direction: Vector3,
	speed: number,
	length: number,
	startsAt: number,
}
local rolls: { Roll } = {}

--[[ Pin Down roots as Root Hold does, drawn as Stumpy's roots. ]]
local ROOT_LOOK = "Stumpy"

local lastStep: number? = nil

local function state(session: Session): State
	local existing = states[session]
	if existing then
		return existing
	end
	local fresh: State = {
		volleys = 0,
		element = 1,
		shownElement = nil,
		counterReady = false,
		turretNextAt = nil,
		turretUntil = 0,
		turretCastAt = 0,
		sniperAt = -math.huge,
		sniperShown = false,
		blows = 0,
		orbAgain = {},
		shownOrbs = 0,
		windStacks = 0,
		windUntil = 0,
		shots = 0,
		rushUntil = 0,
		rushHit = {},
		pactOn = false,
		marked = nil,
		markAt = 0,
		pinned = {},
		bitAt = -math.huge,
		barrageAt = -math.huge,
		barrageShown = false,
		singularAt = -math.huge,
		singularShown = nil,
		siphonVolley = nil,
		siphonLanded = 0,
		casts = 0,
		runeAt = 0,
		tethers = {},
		starNextAt = nil,
		bellows = 0,
		slams = 0,
		stoneShown = false,
		cycloneAgain = {},
		cycloneShown = 0,
	}
	states[session] = fresh
	return fresh
end

--[[ What circles a player and strikes as it passes, on the clock every
     client shares (`Shared/Combat/AssassinRules.orbit`), so each draws them
     where the server strikes: the Assassin's Phantom Blades, the Arcanist's
     Orbiting Orb. ]]
export type Orbit = {
	radius: number,
	turn: number,
	reach: number,
	again: number,
	damage: number,
	knock: number,
}

--[[ `count` of them round `session`'s player, each striking what comes
     within `reach` of it, the same enemy no sooner than `again` seconds
     (`cutAgain`, os.clock, kept by the caller). An enemy is pushed away
     from the one that struck it, not from the player: a ring must not
     sweep the room clear of what the player is trying to reach. ]]
function ClassUpgrades.orbitCuts(
	session: Session,
	count: number,
	config: Orbit,
	cutAgain: { [Model]: number },
	now: number
)
	local root = session.root
	if count <= 0 or not root then
		return
	end
	local clock = Workspace:GetServerTimeNow()
	for model, position in EnemyManager.positions() do
		if (cutAgain[model] or 0) > now then
			continue
		end
		local body = model.PrimaryPart
		local half = if body then math.max(body.Size.X, body.Size.Z) / 2 else 1
		for index = 1, count do
			local at =
				AssassinRules.orbit(root.Position, config.radius, config.turn, clock, index, count)
			local away = Vector3.new(position.X - at.X, 0, position.Z - at.Z).Magnitude
			if away <= config.reach + half then
				cutAgain[model] = now + config.again
				local _, xp, fell = EnemyManager.damage(
					model,
					session.damage * config.damage,
					at,
					"Hit",
					session.player,
					config.knock
				)
				RunSession.creditKill(session.player, xp, fell)
				break
			end
		end
	end
	--[[ Forget the fallen, so the table never outgrows the room. ]]
	for model, again in cutAgain do
		if again <= now and not model.Parent then
			cutAgain[model] = nil
		end
	end
end

local function serverIn(seconds: number): number
	return Workspace:GetServerTimeNow() + seconds
end

--[[ A plain projectile's spec, for a shot the server invents and the
     clients draw from `ShotFired`. ]]
local function plainSpec(speed: number, lifetime: number, pierce: number): Types.ShotSpec
	return {
		angleOffset = 0,
		lateralOffset = 0,
		damageScale = 1,
		speed = speed,
		lifetime = lifetime,
		pierce = pierce,
		critChance = 0,
		critMultiplier = 1,
		splashRadius = 0,
		splashScale = 0,
		bounces = 0,
		ricochet = 0,
		homing = 0,
		delay = 0,
		burn = 0,
		burnDuration = 0,
		farBonus = 0,
		link = 0,
	}
end

--[[ Fires one invented shot for `session` and tells every client to draw
     it (not predicted: no client drew it already). ]]
local function invent(
	session: Session,
	origin: Vector3,
	direction: Vector3,
	spec: Types.ShotSpec,
	damage: number,
	look: string,
	now: number
)
	ProjectileSystem.spawn({
		faction = "Player" :: Types.Faction,
		origin = origin,
		direction = direction,
		speed = spec.speed,
		lifetime = spec.lifetime,
		damage = damage,
		pierce = spec.pierce,
		critChance = spec.critChance,
		critMultiplier = spec.critMultiplier,
		splashRadius = 0,
		splashScale = 0,
		bounces = 0,
		ricochet = 0,
		homing = 0,
		look = look,
		owner = session.player,
		now = now,
	})
	shotFired:FireAllClients({
		faction = "Player" :: Types.Faction,
		shooterId = session.player.UserId,
		origin = origin,
		direction = direction,
		specs = { spec },
		firedAt = now,
		look = look,
		predicted = false,
	} :: Types.ShotEvent)
end

--[[ For the cards kept in a module of their own (`Combat/AssassinUpgrades`). ]]
ClassUpgrades.plainSpec = plainSpec
ClassUpgrades.invent = invent

--[[ Several invented shots from one point, each `offsets[i]` radians off
     `direction`, told to every client in one event: Barrage's fan and
     Skyfall's ring. ]]
local function inventSpread(
	session: Session,
	origin: Vector3,
	direction: Vector3,
	offsets: { number },
	speed: number,
	lifetime: number,
	damage: number,
	now: number
)
	local specs: { Types.ShotSpec } = {}
	for _, offset in offsets do
		local spec = plainSpec(speed, lifetime, 0)
		spec.angleOffset = offset
		table.insert(specs, spec)
		ProjectileSystem.spawn({
			faction = "Player" :: Types.Faction,
			origin = origin,
			direction = ShotPipeline.aim(direction, spec),
			speed = speed,
			lifetime = lifetime,
			damage = damage,
			pierce = 0,
			critChance = 0,
			critMultiplier = 1,
			splashRadius = 0,
			splashScale = 0,
			bounces = 0,
			ricochet = 0,
			homing = 0,
			look = "Arrow",
			owner = session.player,
			now = now,
		})
	end
	shotFired:FireAllClients({
		faction = "Player" :: Types.Faction,
		shooterId = session.player.UserId,
		origin = origin,
		direction = direction,
		specs = specs,
		firedAt = now,
		look = "Arrow",
		predicted = false,
	} :: Types.ShotEvent)
end

--[[ Everything within `radius` of `at` (to the edge of each body) takes
     `damage`, knocked away from `from` when given. ]]
local function hitWithin(
	session: Session,
	at: Vector3,
	radius: number,
	damage: number,
	from: Vector3?,
	knock: number?
)
	for model, position in EnemyManager.positions() do
		local body = model.PrimaryPart
		local half = if body then math.max(body.Size.X, body.Size.Z) / 2 else 1
		local away = Vector3.new(position.X - at.X, 0, position.Z - at.Z).Magnitude
		if away <= radius + half then
			local _, xp, fell = EnemyManager.damage(model, damage, from, nil, nil, knock)
			RunSession.creditKill(session.player, xp, fell)
		end
	end
end

--[[ How far a shot from `origin` along `direction` flies before a wall or
     the arena's cover stops it, up to `most` studs. ]]
local function flightLength(origin: Vector3, direction: Vector3, most: number): number
	local half = Arena.halfSize()
	local length = most
	-- the room's outer walls (the arena is centred on the origin)
	if math.abs(direction.X) > 1e-4 then
		local edge = if direction.X > 0 then half.X else -half.X
		length = math.min(length, math.max(0, (edge - origin.X) / direction.X))
	end
	if math.abs(direction.Z) > 1e-4 then
		local edge = if direction.Z > 0 then half.Y else -half.Y
		length = math.min(length, math.max(0, (edge - origin.Z) / direction.Z))
	end
	-- the cover arrows stop at
	local blockers = Arena.blockers()
	if blockers then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { blockers }
		local hit = Workspace:Raycast(origin, direction * length, params)
		if hit then
			length = math.min(length, hit.Distance)
		end
	end
	return length
end

--[[ For a dash that cuts (`Combat/MeleeSystem.dash`): how far it got. ]]
ClassUpgrades.flightLength = flightLength

--[[ Phoenix Arrow: the phoenix itself, and its fire dropped along its
     path as it passes. ]]
local function phoenix(session: Session, origin: Vector3, direction: Vector3, now: number)
	local config = Balance.Player.phoenix
	local length = flightLength(origin, direction, Balance.Player.attackRange * 2)
	if length < 1 then
		return
	end
	local spec = plainSpec(config.speed, length / config.speed, math.huge)
	--[[ Sunfire Phoenix: a bigger, white-gold bird and wider, longer fire
	     (`RangerBuildFx` draws the "Sunfire" look). ]]
	local sunfire = session.upgrades.sunfire > 0
	local evolved = Balance.Player.evolutions.sunfire
	invent(
		session,
		origin,
		direction,
		spec,
		session.damage * config.damage,
		if sunfire then "Sunfire" else "Phoenix",
		now
	)
	local along = config.trailStep / 2
	while along <= length do
		table.insert(embers, {
			session = session,
			at = origin + direction * along,
			dropAt = now + along / config.speed,
			radius = if sunfire then evolved.trailRadius else config.trailRadius,
			duration = if sunfire then evolved.trailDuration else config.trailDuration,
		})
		along += config.trailStep
	end
end

--[[ Sniper Shot: ready once the player has stood still `charge` seconds
     and as long again since the last sniper arrow. ]]
local function sniperReady(session: Session, own: State, now: number): boolean
	if session.upgrades.sniper <= 0 then
		return false
	end
	return Stillness.ready(session.stationarySince, own.sniperAt, Balance.Player.sniper.charge, now)
end

--[[ Sniper Shot: a fast arrow through every enemy to the wall, always a
     crit, drawn by every client in its own look. ]]
local function sniper(
	session: Session,
	own: State,
	origin: Vector3,
	direction: Vector3,
	now: number
)
	local config = Balance.Player.sniper
	own.sniperAt = now
	local speed = session.projectileSpeed * config.speedScale
	local length = flightLength(origin, direction, Balance.Player.attackRange * 2)
	if length < 1 then
		return
	end
	local spec = plainSpec(speed, length / speed, math.huge)
	spec.critChance = 1
	spec.critMultiplier = Balance.Player.critMultiplier
	invent(session, origin, direction, spec, session.damage * config.damage, "Sniper", now)
end

--[[ Rain of Arrows: one arrow up from the bow, and a rain on the target's
     area, each arrow its own small blast. The clients draw the whole rain
     from one event. ]]
local function rain(session: Session, origin: Vector3, target: Vector3, now: number)
	local config = Balance.Player.arrowRain
	--[[ Arrow Storm: more arrows over a wider circle. ]]
	local storm = session.upgrades.arrowStorm > 0
	local evolved = Balance.Player.evolutions.arrowStorm
	local arrows = if storm then evolved.arrows else config.arrows
	local radius = if storm then evolved.radius else config.radius
	local points: { Vector3 } = {}
	for index = 1, arrows do
		local angle = session.random:NextNumber() * math.pi * 2
		local distance = radius * math.sqrt(session.random:NextNumber())
		local point = Arena.clampToWalls(
			Vector3.new(
				target.X + math.cos(angle) * distance,
				0,
				target.Z + math.sin(angle) * distance
			),
			0.5
		)
		table.insert(points, point)
		AreaStrikes.strike({
			owner = session.player,
			at = point,
			radius = config.arrowRadius,
			damage = session.damage * config.damage,
			delay = config.delay + (index - 1) * config.stagger,
			now = now,
		})
	end
	upgradeFx:FireAllClients(
		"ArrowRain",
		session.player,
		origin,
		Vector3.new(target.X, 0, target.Z),
		points,
		config.delay,
		config.stagger,
		radius
	)
end

--[[ Black Hole: the black orb flies to the target at the cast's speed and
     the hole opens where it arrives. ]]
local function blackHole(session: Session, origin: Vector3, target: Vector3, now: number)
	local config = Balance.Player.blackHole
	--[[ Event Horizon: further reach, a harder implosion. ]]
	local horizon = if session.upgrades.eventHorizon > 0
		then Balance.Player.evolutions.eventHorizon
		else nil
	local pullRadius = if horizon then horizon.pullRadius else config.pullRadius
	local at = Vector3.new(target.X, 0, target.Z)
	local flight = Vector3.new(at.X - origin.X, 0, at.Z - origin.Z).Magnitude
		/ math.max(session.projectileSpeed, 1)
	table.insert(holes, {
		session = session,
		at = at,
		pullRadius = pullRadius,
		implodeRadius = if horizon then horizon.implodeRadius else config.implodeRadius,
		implodeDamage = if horizon then horizon.implodeDamage else config.implodeDamage,
		opensAt = now + flight,
		endsAt = now + flight + config.duration,
		tickAt = now + flight + config.tickEvery,
	})
	upgradeFx:FireAllClients(
		"BlackHole",
		session.player,
		origin,
		at,
		flight,
		config.duration,
		pullRadius
	)
end

--[[ Barrage: a charged fan of arrows along the volley's aim, evenly across
     `spread`. ]]
local function barrage(
	session: Session,
	origin: Vector3,
	direction: Vector3,
	count: number,
	now: number
)
	local config = Balance.Player.barrage
	local offsets: { number } = {}
	for index = 1, count do
		table.insert(
			offsets,
			if count > 1 then -config.spread / 2 + (index - 1) * config.spread / (count - 1) else 0
		)
	end
	inventSpread(
		session,
		origin,
		direction,
		offsets,
		session.projectileSpeed,
		session.projectileLifetime,
		session.damage * config.damage,
		now
	)
	upgradeFx:FireAllClients("Barrage", session.player, origin)
end

--[[ Skyfall: the archer leaps, untargetable for the whole leap (the
     shared untargetable window), and lands in a ring of arrows. Every
     client draws the leap from one event. ]]
local function skyfall(session: Session)
	local config = Balance.Player.skyfall
	if not session.root then
		return
	end
	RunSession.untargetable(session, config.airborne)
	upgradeFx:FireAllClients("Skyfall", session.player, config.airborne)
	task.delay(config.airborne, function()
		local root = session.root
		if not (session.alive and root) then
			return
		end
		local offsets: { number } = {}
		for index = 1, config.arrows do
			table.insert(offsets, (index - 1) / config.arrows * math.pi * 2)
		end
		inventSpread(
			session,
			Aim.shotOrigin(root.Position),
			Vector3.xAxis,
			offsets,
			config.speed,
			config.lifetime,
			session.damage * config.damage,
			os.clock()
		)
		upgradeFx:FireAllClients(
			"SkyfallLand",
			session.player,
			Vector3.new(root.Position.X, 0, root.Position.Z)
		)
	end)
end

--[[ Singularity: the grown orb rolls out along the aim through everything
     to the wall, and drags what is near its line along with it (`step`). ]]
local function singularity(session: Session, origin: Vector3, direction: Vector3, now: number)
	local config = Balance.Player.singularity
	local speed = session.projectileSpeed * config.speedScale
	local length = flightLength(origin, direction, Balance.Player.attackRange * 2)
	if length < 1 then
		return
	end
	local spec = plainSpec(speed, length / speed, math.huge)
	--[[ Drawn as a plain orb, inside the great one every client draws from
	     the event below. ]]
	invent(session, origin, direction, spec, session.damage * config.damage, "Orb", now)
	table.insert(rolls, {
		session = session,
		origin = origin,
		direction = direction,
		speed = speed,
		length = length,
		startsAt = now,
	})
	upgradeFx:FireAllClients("Singularity", session.player, origin, direction, speed, length)
end

--[[ Thornfall: the arrows a kill plants in the ground, which fire outward
     a moment later, spread evenly round the circle. ]]
local function thornfall(session: Session, at: Vector3, count: number)
	local config = Balance.Player.thornfall
	local damage = session.damage * config.damage
	local spec = plainSpec(config.speed, config.lifetime, 0)
	local origin = Vector3.new(at.X, Balance.Projectile.height, at.Z)
	upgradeFx:FireAllClients("Thornfall", session.player, origin, count)
	task.delay(config.delay, function()
		if not session.alive then
			return
		end
		local fired = os.clock()
		for index = 1, count do
			local angle = (index - 1) / count * math.pi * 2
			invent(
				session,
				origin,
				Vector3.new(math.cos(angle), 0, math.sin(angle)),
				spec,
				damage,
				"Arrow",
				fired
			)
		end
	end)
end

--[[ Prismatic Burst: the shards an orb's kill throws out, each seeking
     whatever is nearest from where the body fell. ]]
local function prismatic(session: Session, at: Vector3, count: number, now: number)
	local config = Balance.Player.prismaticBurst
	local damage = session.damage * config.damage
	local spec = plainSpec(config.speed, config.lifetime, 0)
	spec.homing = math.rad(config.homing)
	local origin = Vector3.new(at.X, Balance.Projectile.height, at.Z)
	upgradeFx:FireAllClients("PrismaticBurst", session.player, origin, count)
	for index = 1, count do
		local angle = (index - 1) / count * math.pi * 2
		invent(
			session,
			origin,
			Vector3.new(math.cos(angle), 0, math.sin(angle)),
			spec,
			damage,
			"Orb",
			now
		)
	end
end

--[[ Vengeful Spirit: a kill raises a sword, or refreshes the oldest when
     the Warden already has all he may have at once. ]]
local function raiseSpirit(session: Session, now: number)
	local config = Balance.Player.vengefulSpirit
	--[[ Spirit Legion: more at once. ]]
	local most = if session.upgrades.spiritLegion > 0
		then Balance.Player.evolutions.spiritLegion.most
		else config.most
	local mine, oldest = 0, nil :: Spirit?
	for _, spirit in spirits do
		if spirit.session == session then
			mine += 1
			if not oldest or spirit.endsAt < oldest.endsAt then
				oldest = spirit
			end
		end
	end
	if mine >= most and oldest then
		oldest.endsAt = now + config.duration
		return
	end
	table.insert(spirits, {
		session = session,
		endsAt = now + config.duration,
		strikeAt = now + config.strikeEvery,
		slot = mine,
	})
	session.player:SetAttribute("SpiritsUntil", serverIn(config.duration))
	session.player:SetAttribute("Spirits", mine + 1)
end

--[[
	An enemy this player killed fell here (`RunSession.onKillAt`).

	Each card is its own class's, so what killed the enemy never has to be
	asked: a Warden cannot hold Thornfall and a Ranger cannot raise a
	spirit. The card held is the question, as everywhere else here.
]]
function ClassUpgrades.onKillAt(session: Session, at: Vector3)
	local held = session.upgrades
	local now = os.clock()
	if held.thornfall > 0 then
		thornfall(session, at, math.round(held.thornfall))
	end
	if held.prismaticBurst > 0 then
		prismatic(session, at, math.round(held.prismaticBurst), now)
	end
	if held.vengefulSpirit > 0 then
		raiseSpirit(session, now)
		-- Spirit Legion: two a kill
		if held.spiritLegion > 0 then
			for _ = 2, Balance.Player.evolutions.spiritLegion.perKill do
				raiseSpirit(session, now)
			end
		end
	end
	--[[ Reaper's Harvest: the next swing comes sooner (spent as it starts,
	     `FiringSystem`), and a little health comes back. ]]
	local harvest = session.melee.reapersHarvest
	if harvest > 0 then
		session.nextAttackHaste = 1 / (1 - harvest)
		--[[ Soul Reaper: more health back. ]]
		local scale = if held.soulReaper > 0
			then Balance.Player.evolutions.soulReaper.healScale
			else 1
		RunSession.heal(session, session.maxHealth * Balance.Player.reapersHarvest.heal * scale)
		upgradeFx:FireAllClients("ReapersHarvest", session.player, at)
	end
	if held.timeDilation > 0 then
		--[[ Stasis Field: wider (and longer, in `held.timeDilation`). ]]
		local radius = Balance.Player.timeDilation.radius
			* (
				if held.stasisField > 0
					then Balance.Player.evolutions.stasisField.radiusScale
					else 1
			)
		table.insert(fields, {
			session = session,
			at = Vector3.new(at.X, 0, at.Z),
			endsAt = now + held.timeDilation,
			radius = radius,
		})
		upgradeFx:FireAllClients(
			"TimeField",
			session.player,
			Vector3.new(at.X, 0, at.Z),
			radius,
			held.timeDilation
		)
	end
end

--[[ Bull Rush: the dash has begun, so for its length the Warden runs down
     whatever he passes through (`Remotes.DashStarted`, `Main.server`), and
     nothing can hurt him until `immune` has passed (owner, 2026-11-04: "there
     needs to be immunity frames in the bull rush"). The later of the two, so
     a charge can never cut a revive's longer shield short. ]]
function ClassUpgrades.beginRush(session: Session, now: number)
	if session.melee.bullRush <= 0 then
		return
	end
	local own = state(session)
	own.rushUntil = now + Balance.Player.dash.duration
	own.rushHit = {}
	session.invulnerableUntil =
		math.max(session.invulnerableUntil, now + Balance.Player.bullRush.immune)
	session.player:SetAttribute("BullRushAt", Workspace:GetServerTimeNow())
end

--[[
	After a ranged volley (`FiringSystem`): counts it, and fires whichever
	every-nth upgrades it completes. `origin` is where the shot left from,
	`direction` its flat aim, `target` the enemy's position.
]]
function ClassUpgrades.afterVolley(
	session: Session,
	origin: Vector3,
	direction: Vector3,
	target: Vector3,
	now: number,
	specs: { Types.ShotSpec }?
)
	local held = session.upgrades
	if
		held.phoenix <= 0
		and held.arrowRain <= 0
		and held.blackHole <= 0
		and held.elemental <= 0
		and held.ghostQuiver <= 0
		and session.windrunner <= 0
		and held.sniper <= 0
		and held.thornBurst <= 0
		and held.rootHold <= 0
		and held.barrage <= 0
		and held.skyfall <= 0
		and held.singularity <= 0
	then
		return
	end
	local own = state(session)
	own.volleys += 1

	--[[ Windrunner: a stack a volley, up to the cap, all of them lapsing
	     together a moment after the last one. Published on the player
	     because move speed is the client's to apply
	     (`AbilityEffects.moveSpeedAt`). ]]
	if session.windrunner > 0 then
		local wind = Balance.Player.windrunner
		if now > own.windUntil then
			own.windStacks = 0
		end
		own.windStacks = math.min(own.windStacks + 1, wind.maxStacks)
		own.windUntil = now + wind.duration
		session.player:SetAttribute("Windrunner", own.windStacks)
	end

	--[[ Ghost Quiver: the same volley again from behind the player, at a
	     share of its damage. The specs the pipeline just built are passed
	     in, so this is the volley the player fired and not an invention of
	     its own: every card that shaped it shapes the ghost's too. ]]
	if held.ghostQuiver > 0 and specs then
		local ghost = Balance.Player.ghostQuiver
		local behind = origin - direction * ghost.behind
		--[[ Spectral Legion: two ghosts, one each side of where the one
		     would stand. ]]
		local spots = { behind }
		if held.spectralLegion > 0 then
			local across = Vector3.new(-direction.Z, 0, direction.X)
			local side = Balance.Player.evolutions.spectralLegion.side
			spots = { behind + across * side, behind - across * side }
		end
		for _, spot in spots do
			upgradeFx:FireAllClients("GhostQuiver", session.player, spot, ghost.behind)
			for _, spec in specs do
				local copy = table.clone(spec)
				copy.delay = (copy.delay or 0) + ghost.delay
				invent(
					session,
					spot,
					direction,
					copy,
					session.damage * copy.damageScale * ghost.damage,
					"Arrow",
					now
				)
			end
		end
	end
	if sniperReady(session, own, now) then
		sniper(session, own, origin, direction, now)
	end
	--[[ The stillness channel's two on a volley: Barrage's fan, and
	     Singularity's grown orb. ]]
	local still = session.stationarySince
	if
		held.barrage > 0
		and Stillness.ready(still, own.barrageAt, Balance.Player.barrage.charge, now)
	then
		own.barrageAt = now
		barrage(session, origin, direction, math.round(held.barrage), now)
	end
	if
		held.singularity > 0
		and Stillness.ready(still, own.singularAt, Balance.Player.singularity.charge, now)
	then
		own.singularAt = now
		singularity(session, origin, direction, now)
	end
	if held.skyfall > 0 and own.volleys % Balance.Player.skyfall.every == 0 then
		skyfall(session)
	end
	local phoenixEvery = if held.sunfire > 0
		then Balance.Player.evolutions.sunfire.every
		else Balance.Player.phoenix.every
	if held.phoenix > 0 and own.volleys % phoenixEvery == 0 then
		phoenix(session, origin, direction, now)
	end
	local rainEvery = if held.arrowStorm > 0
		then Balance.Player.evolutions.arrowStorm.every
		else Balance.Player.arrowRain.every
	if held.arrowRain > 0 and own.volleys % rainEvery == 0 then
		rain(session, origin, target, now)
	end
	local holeEvery = if held.eventHorizon > 0
		then Balance.Player.evolutions.eventHorizon.every
		else Balance.Player.blackHole.every
	if held.blackHole > 0 and own.volleys % holeEvery == 0 then
		blackHole(session, origin, target, now)
	end
	if held.elemental > 0 then
		own.element = own.element % #ELEMENTS + 1
		own.shownElement = ELEMENTS[own.element]
		session.player:SetAttribute("OrbElement", own.shownElement)
	end
end

--[[ What an element does to an orb about to be spawned. Fire burns, ice
     slows, and lightning chains on as arcs: bolts between the enemies, as
     Chain Lightning's are, not an orb bouncing on (owner, 2026-11-12). Apart
     from `dress` so `tests/ChainSoulFx.spec` can hold each element to its
     own. ]]
function ClassUpgrades.dressAs(element: string, params: ProjectileSystem.SpawnParams)
	local config = Balance.Player.elemental
	if element == "Fire" then
		params.burn = math.max(params.burn or 0, config.burn)
		params.burnDuration = math.max(params.burnDuration or 0, config.burnDuration)
	elseif element == "Ice" then
		params.slow = math.min(params.slow or 1, config.slow)
		params.slowDuration = math.max(params.slowDuration or 0, config.slowDuration)
	else
		params.ricochet += config.chain
		params.arcSpeed = Balance.Projectile.arcSpeed
	end
end

--[[ What the cards put on each projectile of a volley before it is
     spawned: Split Shot's splinters, Wind Arrows' gust, Frost Orb's chill,
     Thornwood's Web Snare, Thorn Burst, Root Hold and Burr Blight,
     Headhunter's marked shot, Twin Elements' pair, then Elemental Orbs'
     element. Nothing without the cards. This is the per-projectile hook,
     so `FiringSystem` calls it for every shot and never asks which card
     did what (CLAUDE.md non-negotiable 1). ]]
function ClassUpgrades.dress(session: Session, params: ProjectileSystem.SpawnParams)
	local held = session.upgrades
	if held.splitShot > 0 then
		params.split = Balance.Player.splitShot.count
	end
	if held.wind > 0 then
		params.gust = held.wind
	end
	if held.frost > 0 then
		params.slow = math.min(params.slow or 1, 1 - held.frost)
		params.slowDuration = math.max(params.slowDuration or 0, Balance.Player.frost.duration)
		--[[ Deep Freeze: and a chilled enemy it hits freezes solid. ]]
		if held.deepFreeze > 0 then
			params.freeze = Balance.Player.evolutions.deepFreeze.seconds
		end
	end
	--[[ Thornwood's four on a shot. `afterVolley` counts a volley once it
	     has left, so the one being dressed now is the next. ]]
	local thornwood = Balance.Player.thornwood
	local volley = if held.thornBurst > 0 or held.rootHold > 0
		then state(session).volleys + 1
		else 0
	if held.webSnare > 0 then
		params.slow = math.min(params.slow or 1, 1 - held.webSnare)
		params.slowDuration = math.max(params.slowDuration or 0, thornwood.web.duration)
		params.web = true
	end
	if held.thornBurst > 0 and volley % thornwood.thorn.every == 0 then
		params.splashRadius = math.max(params.splashRadius or 0, thornwood.thorn.radius)
		params.splashScale = math.max(params.splashScale or 0, held.thornBurst)
		params.thorn = true
	end
	if held.rootHold > 0 and volley % thornwood.root.every == 0 then
		params.root = held.rootHold
	end
	if held.burrBlight > 0 then
		params.blight = held.burrBlight
	end
	--[[ The nineteen's on a shot: Serpent Arrow's poison (its weave is a
	     stage), Trick Shot's harder hit after a bounce, Mana Burn's against
	     a healthy enemy. ]]
	if held.serpentArrow > 0 then
		params.blight = math.max(params.blight or 0, held.serpentArrow)
	end
	if held.trickShot > 0 then
		params.trick = held.trickShot
	end
	if held.manaBurn > 0 then
		params.healthy = held.manaBurn
	end
	--[[ Wave 2's two on an orb: Split Orb's shards, Gravity Well's pull. ]]
	if held.splitOrb > 0 then
		params.shards = held.splitOrb
	end
	if held.gravityWell > 0 then
		params.well = held.gravityWell
	end
	--[[ Headhunter: every Nth shot crits for certain, and for more than a
	     crit would have been — it multiplies whatever Deadly Strike and the
	     weapon have already built up rather than replacing it. Twin
	     Elements: the orbs alternate fire and ice. One count of shots
	     serves both, across casts rather than reset each one, which comes
	     to the same thing while the card's own lane makes the pair. ]]
	if held.headhunterEvery > 0 or held.twinElements > 0 then
		local own = state(session)
		own.shots += 1
		if held.headhunterEvery > 0 and own.shots % held.headhunterEvery == 0 then
			params.critChance = 1
			params.critMultiplier = params.critMultiplier * Balance.Player.headhunter.multiplier
			--[[ Which shot was marked, so the clients can mark it too. Only
			     on the one shot in ten, so this is not chatter. ]]
			upgradeFx:FireAllClients("Headhunter", session.player, params.origin)
		end
		if held.twinElements > 0 then
			if own.shots % 2 == 1 then
				ClassUpgrades.dressAs("Fire", params)
			else
				local twin = Balance.Player.twinElements
				params.slow = math.min(params.slow or 1, twin.slow)
				params.slowDuration = math.max(params.slowDuration or 0, twin.slowDuration)
			end
		end
	end
	if held.elemental > 0 then
		ClassUpgrades.dressAs(ELEMENTS[state(session).element], params)
	end
end

--[[ Mana Surge: the charge a kill left, spent on the cast going now. The
     cast's damage and blast scales; 1, 1 with no charge. ]]
function ClassUpgrades.spendSurge(session: Session): (number, number)
	if not session.surgeReady then
		return 1, 1
	end
	session.surgeReady = false
	session.player:SetAttribute("ManaSurge", false)
	if session.upgrades.manaSurge <= 0 then
		return 1, 1
	end
	local config = Balance.Player.manaSurge
	return config.damage, config.size
end

--[[ What the cards make of the cast going now (`FiringSystem`): its damage
     and blast multipliers. Mana Surge's kill charge, and Overcharge's every
     fourth cast, which costs health first (never the last point; no health
     to spend, no overcharge). ]]
function ClassUpgrades.castScale(session: Session, origin: Vector3): (number, number)
	local damage, size = ClassUpgrades.spendSurge(session)
	local overcharge = session.upgrades.overcharge
	if overcharge > 0 then
		local config = Balance.Player.overcharge
		local own = state(session)
		own.casts += 1
		if
			own.casts % config.every == 0
			and RunSession.spendHealth(session, session.maxHealth * config.cost)
		then
			damage *= overcharge
			upgradeFx:FireAllClients("Overcharge", session.player, origin)
		end
	end
	return damage, size
end

--[[ Arcane Tether: ties `model` to the nearest enemy not already tied,
     while this player has fewer than `most` ties. ]]
local function tether(session: Session, own: State, model: Model, at: Vector3, now: number)
	local config = Balance.Player.arcaneTether
	for index = #own.tethers, 1, -1 do
		local tie = own.tethers[index]
		if tie.endsAt <= now or not EnemyManager.tethered(tie.a) then
			table.remove(own.tethers, index)
		end
	end
	if #own.tethers >= config.most then
		return
	end
	local candidates: { [Model]: Vector3 } = {}
	for other, position in EnemyManager.positions() do
		if other ~= model and not EnemyManager.tethered(other) then
			candidates[other] = position
		end
	end
	local nearest = Targeting.nearest(at, candidates, config.reach)
	if not nearest then
		return
	end
	local endsAt = now + config.duration
	if EnemyManager.tether(model, nearest.model, session.upgrades.arcaneTether, endsAt) then
		table.insert(own.tethers, { a = model, endsAt = endsAt })
		upgradeFx:FireAllClients(
			"ArcaneTether",
			session.player,
			model,
			nearest.model,
			config.duration
		)
	end
end

--[[
	A shot of this player's own volley landed on `model` at `at`
	(`ProjectileSystem.onPlayerHit`; `volley` is when it was fired, which
	tells one cast from the next). Pin Down, Serpent Arrow's bite, Siphon,
	Rune Circle and Arcane Tether. As everywhere here, the card held is the
	question: a Ranger cannot hold Siphon.
]]
function ClassUpgrades.onShotLanded(player: Player, model: Model, at: Vector3, volley: number)
	local session = RunSession.get(player)
	if not session or not session.alive then
		return
	end
	local held = session.upgrades
	if
		held.pinDown <= 0
		and held.serpentArrow <= 0
		and held.siphon <= 0
		and held.runeCircle <= 0
		and held.arcaneTether <= 0
	then
		return
	end
	local own = state(session)
	local now = os.clock()

	--[[ Pin Down: rooted, each enemy no sooner than every `again`. ]]
	if held.pinDown > 0 and (own.pinned[model] or 0) <= now then
		local pin = Balance.Player.pinDown
		own.pinned[model] = now + pin.again
		if EnemyManager.isBoss(model) then
			EnemyManager.slow(model, pin.boss, now + held.pinDown)
		else
			EnemyManager.root(model, held.pinDown, ROOT_LOOK)
		end
		upgradeFx:FireAllClients("PinDown", player, at)
	end

	--[[ Serpent Arrow: the poison is the shot's own; the bite is shown now
	     and then, not on every arrow. ]]
	if held.serpentArrow > 0 and now - own.bitAt >= Balance.Player.serpent.shown then
		own.bitAt = now
		upgradeFx:FireAllClients("SerpentBite", player, at)
	end

	--[[ Siphon: a cast counts once, however many of its orbs land. ]]
	if held.siphon > 0 and own.siphonVolley ~= volley then
		own.siphonVolley = volley
		own.siphonLanded += 1
		if own.siphonLanded % Balance.Player.siphon.every == 0 then
			RunSession.heal(session, session.maxHealth * held.siphon)
			upgradeFx:FireAllClients("Siphon", player, at)
		end
	end

	--[[ Rune Circle: a rune burns where the orb burst, no faster than its
	     duration over the runes the card allows, so no more than that many
	     ever burn at once. ]]
	if held.runeCircle > 0 and now >= own.runeAt then
		local rune = Balance.Player.runeCircle
		own.runeAt = now + rune.duration / held.runeCircle
		local floor = Vector3.new(at.X, 0, at.Z)
		AreaStrikes.zone(
			player,
			floor,
			rune.radius,
			session.damage * rune.damage,
			rune.every,
			rune.duration,
			now,
			nil,
			false
		)
		upgradeFx:FireAllClients("RuneCircle", player, floor, rune.radius, rune.duration)
	end

	if held.arcaneTether > 0 and not EnemyManager.tethered(model) then
		tether(session, own, model, at, now)
	end
end

--[[ Something thrown from `start` that hops between enemies: to the
     nearest within `range`, then on to the nearest not yet struck within
     `hopRange`, `hits` in all, flying `speed` studs a second, each hop
     dealing `damage` as it lands. Every client draws the whole flight from
     one `look` event: the start, each point, when it gets there and the
     speed. Shield Throw's shield, and the Spur Daggers' rowel
     (`Combat/AssassinUpgrades`). Returns how many it will strike. ]]
export type HopThrow = {
	hits: number,
	range: number,
	hopRange: number,
	speed: number,
	damage: number,
}

local function throwHops(
	session: Session,
	start: Vector3,
	now: number,
	throw: HopThrow,
	look: string
): number
	local from = Vector3.new(start.X, 0, start.Z)
	local origin = from
	local struck: { [Model]: boolean } = {}
	local points: { Vector3 } = {}
	local times: { number } = {}
	local elapsed = 0
	for index = 1, throw.hits do
		local candidates: { [Model]: Vector3 } = {}
		for model, position in EnemyManager.positions() do
			if not struck[model] then
				candidates[model] = position
			end
		end
		local reach = if index == 1 then throw.range else throw.hopRange
		local target = Targeting.nearest(from, candidates, reach)
		if not target then
			break
		end
		local at = Vector3.new(target.position.X, 0, target.position.Z)
		elapsed += (at - from).Magnitude / throw.speed
		struck[target.model] = true
		table.insert(hops, {
			session = session,
			model = target.model,
			from = from,
			hitAt = now + elapsed,
			damage = throw.damage,
		})
		table.insert(points, at)
		table.insert(times, elapsed)
		from = at
	end
	if #points > 0 then
		upgradeFx:FireAllClients(look, session.player, origin, points, times, throw.speed)
	end
	return #points
end

ClassUpgrades.throwHops = throwHops

--[[ Shield Throw: a dash the server accepted (`Main`'s `DashStarted`).
     The shield goes to the nearest enemy in range, then on to the nearest
     not yet struck, each hop landing as it arrives; every client draws the
     whole flight, and the shield home, from one event. ]]
function ClassUpgrades.onDash(session: Session, root: BasePart, now: number)
	if session.upgrades.shieldThrow <= 0 then
		return
	end
	local config = Balance.Player.shieldThrow
	throwHops(session, root.Position, now, {
		hits = config.hits,
		range = config.range,
		hopRange = config.hopRange,
		speed = config.speed,
		damage = session.damage * config.damage,
	}, "ShieldThrow")
end

--[[ Blade Storm: a blow landed (`Combat/MeleeSystem`); every `every`th
     throws the sword along the swing and back. ]]
--[[ One sword thrown by Blade Storm (or Steel Tempest) along `flat`. ]]
local function throwBlade(session: Session, origin: Vector3, flat: Vector3, now: number)
	local config = Balance.Player.bladeStorm
	local start = Vector3.new(origin.X, 0, origin.Z)
	local length = flightLength(Aim.shotOrigin(origin), flat, config.length)
	if length < 2 then
		return
	end
	table.insert(blades, {
		session = session,
		origin = start,
		direction = flat,
		length = length,
		startsAt = now,
		struckOut = {},
		struckBack = {},
	})
	upgradeFx:FireAllClients("BladeStorm", session.player, start, flat, length, config.duration)
end

function ClassUpgrades.afterBlow(
	session: Session,
	origin: Vector3,
	direction: Vector3,
	now: number,
	spin: boolean?
)
	--[[ Bellow: every few blows a shout hurts and shoves everything round
	     him, away from him. ]]
	local shout = session.melee.bellow
	if shout > 0 then
		local config = Balance.Player.bellow
		local own = state(session)
		own.bellows += 1
		if own.bellows % config.every == 0 then
			local centre = Vector3.new(origin.X, 0, origin.Z)
			for model, position in EnemyManager.positions() do
				local body = model.PrimaryPart
				local half = if body then math.max(body.Size.X, body.Size.Z) / 2 else 1
				local away = Vector3.new(position.X - centre.X, 0, position.Z - centre.Z).Magnitude
				if away <= config.radius + half then
					local _, xp, fell = EnemyManager.damage(
						model,
						session.damage * shout,
						centre,
						"Hit",
						session.player
					)
					RunSession.creditKill(session.player, xp, fell)
					EnemyManager.shove(model, centre, config.shove, config.stagger)
				end
			end
			upgradeFx:FireAllClients("Bellow", session.player, centre, config.radius)
		end
	end
	if session.upgrades.bladeStorm <= 0 then
		return
	end
	local config = Balance.Player.bladeStorm
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	flat = flat.Unit
	--[[ Steel Tempest: every spin flings swords out in a star, the first
	     along the swing. ]]
	local swords = Balance.Player.evolutions.steelTempest.swords
	if spin and session.upgrades.steelTempest > 0 then
		upgradeFx:FireAllClients("SteelTempest", session.player, origin)
		for index = 0, swords - 1 do
			local turn = CFrame.Angles(0, index * 2 * math.pi / swords, 0)
			throwBlade(session, origin, turn:VectorToWorldSpace(flat), now)
		end
	end
	local own = state(session)
	own.blows += 1
	if own.blows % config.every ~= 0 then
		return
	end
	throwBlade(session, origin, flat, now)
end

--[[ Counter Strike and Blood Pact: a hit really landed on the player
     (`RunSession.onHurt`). ]]
function ClassUpgrades.onHurt(session: Session)
	--[[ Blood Pact is watched in `step`, which walks the states: a hit
	     taken is the only way under the threshold, so the state is made
	     here, or a player holding nothing else of this module never sees
	     the pact engage (seen in Studio, 2026-11-27). ]]
	if session.melee.bloodPact > 0 then
		state(session)
	end
	if session.melee.counterStrike <= 0 then
		return
	end
	state(session).counterReady = true
	session.player:SetAttribute("CounterReady", true)
end

--[[ Counter Strike: the multiplier on the blow landing now, spending the
     charge; 1 when there is none. ]]
function ClassUpgrades.spendCounter(session: Session): number
	local own = states[session]
	if not own or not own.counterReady or session.melee.counterStrike <= 0 then
		return 1
	end
	own.counterReady = false
	session.player:SetAttribute("CounterReady", false)
	session.player:SetAttribute("CounterAt", Workspace:GetServerTimeNow())
	return session.melee.counterStrike
end

--[[ Titan's Grip: a slam landed `radius` wide at `centre`; with the giant
     sword, every client shakes and draws it. ]]
function ClassUpgrades.slammed(session: Session, centre: Vector3, radius: number)
	if session.melee.reachScale > 1 then
		upgradeFx:FireAllClients(
			"TitanSlam",
			session.player,
			Vector3.new(centre.X, 0, centre.Z),
			radius
		)
	end
	--[[ Colossus: every few slams the giant quakes the ground all round him,
	     and every client shakes. ]]
	local root = session.root
	if session.melee.colossus > 0 and root then
		local quake = Balance.Player.colossus
		local own = state(session)
		own.slams += 1
		if own.slams % quake.every == 0 then
			local at = Vector3.new(root.Position.X, 0, root.Position.Z)
			hitWithin(session, at, quake.radius, session.damage * quake.damage, at)
			upgradeFx:FireAllClients("ColossusQuake", session.player, at, quake.radius)
		end
	end
end

--[[ Starfall: on a clock while there is something to fight, meteors on the
     enemies nearest the player, a moment apart, each warned as Meteor's is. ]]
local function starfall(session: Session, own: State, now: number)
	local every = session.upgrades.starfallEvery
	local root = session.root
	local fighting = root ~= nil and session.alive and EnemyManager.aliveCount() > 0
	if every <= 0 or not fighting or not root then
		own.starNextAt = nil
		return
	end
	local nextAt = own.starNextAt
	if not nextAt then
		-- the first fall comes a little into a fight
		own.starNextAt = now + math.min(every, 2)
		return
	end
	if now < nextAt then
		return
	end
	own.starNextAt = now + every
	local config = Balance.Player.starfall
	local near: { { at: Vector3, away: number } } = {}
	for _, position in EnemyManager.positions() do
		local away =
			Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z).Magnitude
		if away <= config.range then
			table.insert(near, { at = position, away = away })
		end
	end
	table.sort(near, function(a, b)
		return a.away < b.away
	end)
	local count = math.min(config.meteors, #near)
	for index = 1, count do
		AreaStrikes.strike({
			owner = session.player,
			at = near[index].at,
			radius = config.radius,
			damage = session.damage * config.damage,
			delay = config.delay + (index - 1) * config.stagger,
			now = now,
			warning = "Meteor",
			impact = "MeteorImpact",
		})
	end
	if count > 0 then
		upgradeFx:FireAllClients("Starfall", session.player, count)
	end
end

--[[ Arcane Turret: one session's crystal, appearing, casting, going. Its
     clock only runs while there is something to fight. ]]
local function turret(session: Session, own: State, now: number)
	local config = Balance.Player.turret
	local player = session.player
	local root = session.root
	local fighting = root ~= nil and session.alive and EnemyManager.aliveCount() > 0
	if session.upgrades.turret <= 0 or not fighting then
		if own.turretUntil > now then
			own.turretUntil = 0
			player:SetAttribute("TurretUntil", 0)
		end
		-- the first crystal of a fight comes a moment into it
		own.turretNextAt = nil
		return
	end
	local nextAt = own.turretNextAt
	if not nextAt then
		own.turretNextAt = now + 1
		return
	end
	if now >= nextAt and own.turretUntil <= now then
		own.turretUntil = now + config.duration
		own.turretNextAt = now + config.every
		own.turretCastAt = now + config.castEvery
		player:SetAttribute("TurretUntil", serverIn(config.duration))
		-- whether its mirror rises with it (`ArcanistBuildFx`)
		player:SetAttribute("TwinTurrets", session.upgrades.twinTurrets > 0)
	end
	if own.turretUntil <= now or now < own.turretCastAt or not root then
		return
	end
	own.turretCastAt = now + config.castEvery
	--[[ Twin Turrets: a second crystal, the first's mirror across the
	     Arcanist, and each casts a pair side by side. ]]
	local twin = session.upgrades.twinTurrets > 0
	local offsets = { config.offset }
	if twin then
		table.insert(offsets, Vector3.new(-config.offset.X, config.offset.Y, config.offset.Z))
	end
	local spec = plainSpec(session.projectileSpeed, session.projectileLifetime, 0)
	local apart = Balance.Player.evolutions.twinTurrets.apart
	for _, offset in offsets do
		local origin = Aim.shotOrigin(root.Position + offset)
		local target =
			Targeting.nearest(origin, EnemyManager.positions(), Balance.Player.attackRange)
		local direction = target and Targeting.flatDirection(origin, target.position)
		if not direction then
			continue
		end
		local across = Vector3.new(-direction.Z, 0, direction.X)
		for _, side in (if twin then { -apart, apart } else { 0 }) :: { number } do
			invent(
				session,
				origin + across * side,
				direction,
				spec,
				session.damage * config.damage,
				"TurretOrb",
				now
			)
		end
	end
end

--[[ The nineteen's per-player clocks and what they show, every step:
     Hunter's Mark, Starfall, Blade Cyclone, and the stillness channel's
     charges published for every client to draw (`BarrageReady`,
     `SingularityFrom`, `StoneSkin`, `CycloneBlades`). Each published only
     when it changes. ]]
local function nineteen(session: Session, own: State, now: number, moving: boolean)
	local held = session.upgrades
	local player = session.player
	local still = session.stationarySince
	local alive = session.alive and session.root ~= nil

	--[[ Hunter's Mark: the nearest enemy in reach takes more, for a moment
	     at a time, refreshed while it stays the one. ]]
	local root = session.root
	if held.huntersMark > 0 and alive and moving and root and now >= own.markAt then
		local mark = Balance.Player.huntersMark
		own.markAt = now + mark.refresh
		local target =
			Targeting.nearest(root.Position, EnemyManager.positions(), Balance.Player.attackRange)
		if target then
			EnemyManager.sunder(target.model, held.huntersMark, now + mark.hold)
		end
		local marked = if target then target.model else nil
		if marked ~= own.marked then
			own.marked = marked
			upgradeFx:FireAllClients("HuntersMark", player, marked)
		end
	end

	starfall(session, own, now)

	--[[ Blade Cyclone: while he has stood still long enough, the blades
	     whirl and cut (Orbiting Orb's machinery, closer and faster). ]]
	local cyclone = Balance.Player.bladeCyclone
	local cycloneBlades = session.melee.bladeCyclone
	local whirling = cycloneBlades > 0 and alive and Stillness.heldFor(still, now) >= cyclone.charge
	local shownBlades = if whirling then math.round(cycloneBlades) else 0
	if shownBlades ~= own.cycloneShown then
		own.cycloneShown = shownBlades
		player:SetAttribute("CycloneBlades", if shownBlades > 0 then shownBlades else nil)
	end
	if whirling and moving then
		ClassUpgrades.orbitCuts(session, shownBlades, cyclone.orbit, own.cycloneAgain, now)
	end

	--[[ Barrage: a ready fan glints over the bow. ]]
	local barrageReady = held.barrage > 0
		and alive
		and Stillness.ready(still, own.barrageAt, Balance.Player.barrage.charge, now)
	if barrageReady ~= own.barrageShown then
		own.barrageShown = barrageReady
		player:SetAttribute("BarrageReady", barrageReady)
	end

	--[[ Singularity: when (server time) the orb began to grow, while it
	     grows; nil while moving. ]]
	local growing: number? = nil
	if held.singularity > 0 and alive and still then
		growing = serverIn(math.max(still, own.singularAt) - now)
	end
	local shownGrowth = own.singularShown
	if
		(growing == nil) ~= (shownGrowth == nil)
		or (growing and shownGrowth and math.abs(growing - shownGrowth) > 0.05)
	then
		own.singularShown = growing
		player:SetAttribute("SingularityFrom", growing)
	end

	--[[ Stone Skin: the guard is up. ]]
	local stoneUp = session.melee.stoneSkin > 0
		and alive
		and Stillness.ready(still, session.stoneSpentAt, Balance.Player.stoneSkin.charge, now)
	if stoneUp ~= own.stoneShown then
		own.stoneShown = stoneUp
		player:SetAttribute("StoneSkin", stoneUp)
	end
end

function ClassUpgrades.step(deltaTime: number, now: number)
	--[[ A card screen held the world: push every clock on by the time it
	     stood, so nothing fires what it missed at once. ]]
	local last = lastStep
	lastStep = now
	local moving = true
	if last and now - last > PAUSE then
		moving = false
		local stood = now - last
		for _, hole in holes do
			hole.opensAt += stood
			hole.endsAt += stood
			hole.tickAt += stood
		end
		for _, ember in embers do
			ember.dropAt += stood
		end
		for _, spirit in spirits do
			spirit.endsAt += stood
			spirit.strikeAt += stood
		end
		for _, field in fields do
			field.endsAt += stood
		end
		for _, hop in hops do
			hop.hitAt += stood
		end
		for _, blade in blades do
			blade.startsAt += stood
		end
		for _, roll in rolls do
			roll.startsAt += stood
		end
		for session, own in states do
			if own.turretUntil > now - stood then
				own.turretUntil += stood
				own.turretCastAt += stood
				session.player:SetAttribute("TurretUntil", serverIn(own.turretUntil - now))
			end
			if own.turretNextAt then
				own.turretNextAt = (own.turretNextAt :: number) + stood
			end
			if own.windUntil > now - stood then
				own.windUntil += stood
			end
			if own.rushUntil > now - stood then
				own.rushUntil += stood
			end
			own.sniperAt += stood
			own.barrageAt += stood
			own.singularAt += stood
			if own.starNextAt then
				own.starNextAt = (own.starNextAt :: number) + stood
			end
		end
	end

	--[[ Shield Throw: each hop lands as the shield arrives (and the Spur
	     Daggers' rowel). ]]
	for index = #hops, 1, -1 do
		local hop = hops[index]
		if now >= hop.hitAt then
			table.remove(hops, index)
			local session = hop.session
			if session.alive and EnemyManager.healthFraction(hop.model) then
				local _, xp, fell =
					EnemyManager.damage(hop.model, hop.damage, hop.from, "Hit", session.player)
				RunSession.creditKill(session.player, xp, fell)
			end
		end
	end

	--[[ Blade Storm: the sword out and back, each pass striking each enemy
	     it meets once. ]]
	local storm = Balance.Player.bladeStorm
	for index = #blades, 1, -1 do
		local blade = blades[index]
		local t = (now - blade.startsAt) / storm.duration
		local session = blade.session
		if t >= 1 or not session.alive then
			table.remove(blades, index)
			continue
		end
		local at = blade.origin + blade.direction * (blade.length * math.sin(math.pi * t))
		local struck = if t < 0.5 then blade.struckOut else blade.struckBack
		for model, position in EnemyManager.positions() do
			if struck[model] then
				continue
			end
			local body = model.PrimaryPart
			local half = if body then math.max(body.Size.X, body.Size.Z) / 2 else 1
			local away = Vector3.new(position.X - at.X, 0, position.Z - at.Z).Magnitude
			if away <= storm.radius + half then
				struck[model] = true
				local _, xp, fell = EnemyManager.damage(
					model,
					session.damage * storm.damage,
					at,
					"Hit",
					session.player
				)
				RunSession.creditKill(session.player, xp, fell)
			end
		end
	end

	--[[ Windrunner: the stacks lapse together, and the player is told once
	     rather than every frame. ]]
	for session, own in states do
		if own.windStacks > 0 and now > own.windUntil then
			own.windStacks = 0
			session.player:SetAttribute("Windrunner", 0)
		end
	end

	--[[ Bull Rush: while the dash runs, everything the Warden passes
	     through is run down, once each. Measured against the root as it
	     moves, so it needs no direction from the client. ]]
	local rush = Balance.Player.bullRush
	for session, own in states do
		if own.rushUntil <= now then
			continue
		end
		local root = session.root
		if not (root and session.alive) then
			own.rushUntil = 0
			continue
		end
		local centre = root.Position
		for model, position in EnemyManager.positions() do
			if own.rushHit[model] then
				continue
			end
			local body = model.PrimaryPart
			local half = if body then math.max(body.Size.X, body.Size.Z) / 2 else 1
			local away = Vector3.new(position.X - centre.X, 0, position.Z - centre.Z).Magnitude
			if away > rush.width + half then
				continue
			end
			own.rushHit[model] = true
			local _, xp, fell = EnemyManager.damage(
				model,
				session.damage * session.melee.bullRush,
				centre,
				"Hit",
				session.player
			)
			RunSession.creditKill(session.player, xp, fell)
			EnemyManager.shove(model, centre, rush.shove, rush.stagger)
		end
	end

	--[[ Blood Pact: on while he is under the threshold, off above it. Pushed
	     to the player as a boolean rather than a time, because the client
	     holds an aura for as long as it is true, and the moment it turns on
	     is when the sound plays. ]]
	local pact = Balance.Player.bloodPact
	for session, own in states do
		local wants = session.melee.bloodPact > 0
			and session.alive
			and session.health < session.maxHealth * pact.below
		if wants ~= own.pactOn then
			own.pactOn = wants
			session.player:SetAttribute("BloodPact", wants)
		end
	end

	--[[ Time Dilation: everything standing in a field crawls, and so do the
	     shots crossing it. Re-applied every step rather than set once, so an
	     enemy that walks in afterwards is caught too. ]]
	local dilation = Balance.Player.timeDilation
	for index = #fields, 1, -1 do
		local field = fields[index]
		if now >= field.endsAt then
			table.remove(fields, index)
			continue
		end
		for model, position in EnemyManager.positions() do
			local away = Vector3.new(position.X - field.at.X, 0, position.Z - field.at.Z).Magnitude
			if away <= field.radius then
				EnemyManager.slow(model, dilation.slow, now + 0.2)
			end
		end
	end

	--[[ Vengeful Spirit: each sword strikes what is nearest it, then goes
	     when its time is up. ]]
	local sword = Balance.Player.vengefulSpirit
	for index = #spirits, 1, -1 do
		local spirit = spirits[index]
		local session = spirit.session
		local root = session.root
		if now >= spirit.endsAt or not (root and session.alive) then
			table.remove(spirits, index)
			local left = 0
			for _, other in spirits do
				if other.session == session then
					left += 1
				end
			end
			session.player:SetAttribute("Spirits", left)
			continue
		end
		if now < spirit.strikeAt then
			continue
		end
		spirit.strikeAt = now + sword.strikeEvery
		local at = root.Position
		local target = Targeting.nearest(at, EnemyManager.positions(), sword.reach)
		if not target then
			continue
		end
		--[[ It shoves as its owner's own first blow does: all the way for
		     the Warden, a third for the Assassin, whose daggers would
		     otherwise lose what the sword pushed off (`Classes.swing.knock`). ]]
		local class = Classes[session.loadout.class]
		local swing = class and class.swing
		local knock = if swing and swing.knock then swing.knock[1] else nil
		hitWithin(session, target.position, 1.2, session.damage * sword.damage, at, knock)
		upgradeFx:FireAllClients("SpiritStrike", session.player, target.position, spirit.slot)
	end

	--[[ Singularity: the orb rolls on, dragging what is near it in to its
	     line, where it strikes (a boss stands). ]]
	local grown = Balance.Player.singularity
	for index = #rolls, 1, -1 do
		local roll = rolls[index]
		local along = (now - roll.startsAt) * roll.speed
		if along >= roll.length or not roll.session.alive then
			table.remove(rolls, index)
			continue
		end
		local at = roll.origin + roll.direction * along
		for model, position in EnemyManager.positions() do
			local away = Vector3.new(position.X - at.X, 0, position.Z - at.Z).Magnitude
			if away <= grown.pullRadius then
				EnemyManager.pull(model, at, grown.pullSpeed * deltaTime, 0.4)
			end
		end
	end

	--[[ The phoenix's fire, patch by patch behind it. ]]
	local fire = Balance.Player.phoenix
	for index = #embers, 1, -1 do
		local ember = embers[index]
		if now >= ember.dropAt then
			table.remove(embers, index)
			if ember.session.alive then
				AreaStrikes.zone(
					ember.session.player,
					ember.at,
					ember.radius,
					ember.session.damage * fire.trailDamage,
					fire.trailEvery,
					ember.duration,
					now,
					nil,
					false
				)
			end
		end
	end

	--[[ Black holes: drag, tick, implode. ]]
	local hole = Balance.Player.blackHole
	for index = #holes, 1, -1 do
		local open = holes[index]
		if now < open.opensAt then
			continue
		end
		local session = open.session
		if now >= open.endsAt then
			table.remove(holes, index)
			if session.alive then
				hitWithin(
					session,
					open.at,
					open.implodeRadius,
					session.damage * open.implodeDamage,
					open.at
				)
			end
			upgradeFx:FireAllClients(
				"BlackHoleImplode",
				session.player,
				open.at,
				open.implodeRadius
			)
			continue
		end
		for model, position in EnemyManager.positions() do
			local away = Vector3.new(position.X - open.at.X, 0, position.Z - open.at.Z).Magnitude
			if away <= open.pullRadius then
				-- harder the nearer the middle, as a well pulls
				local pull = hole.pullSpeed * (0.5 + 0.5 * (1 - away / open.pullRadius))
				EnemyManager.pull(model, open.at, pull * deltaTime, 0.6)
			end
		end
		if now >= open.tickAt then
			open.tickAt += hole.tickEvery
			if session.alive then
				hitWithin(
					session,
					open.at,
					open.pullRadius * 0.5,
					session.damage * hole.tickDamage,
					nil
				)
			end
		end
	end

	for _, session in RunSession.all() do
		local own = state(session)
		turret(session, own, now)
		--[[ Orbiting Orb: how many circle is on the player
		     (`OrbitingOrbs`) for every client to draw; they strike only
		     while the world moves. ]]
		local orbs = session.upgrades.orbitingOrb
		if orbs ~= own.shownOrbs then
			own.shownOrbs = orbs
			session.player:SetAttribute("OrbitingOrbs", if orbs > 0 then orbs else nil)
		end
		if orbs > 0 and moving and session.alive then
			ClassUpgrades.orbitCuts(session, orbs, Balance.Player.waveTwo.orbit, own.orbAgain, now)
		end
		--[[ Elemental Orbs: the next cast's element is always on the player,
		     for their client to colour the orb it predicts. ]]
		local element = if session.upgrades.elemental > 0 then ELEMENTS[own.element] else nil
		if element ~= own.shownElement then
			own.shownElement = element
			session.player:SetAttribute("OrbElement", element)
		end
		--[[ Sniper Shot: a ready sniper arrow glints on the bow
		     (`Fx/Upgrades/RangerBuildFx`). ]]
		local ready = sniperReady(session, own, now)
		if ready ~= own.sniperShown then
			own.sniperShown = ready
			session.player:SetAttribute("SniperReady", ready)
		end
		nineteen(session, own, now, moving)
	end
end

--[[ A new room: nothing pending carries over, and a crystal up goes. ]]
function ClassUpgrades.clear()
	table.clear(holes)
	table.clear(embers)
	table.clear(spirits)
	table.clear(fields)
	table.clear(hops)
	table.clear(blades)
	table.clear(rolls)
	lastStep = nil
	for session, own in states do
		table.clear(own.orbAgain)
		table.clear(own.pinned)
		table.clear(own.tethers)
		table.clear(own.cycloneAgain)
		own.marked = nil
		own.starNextAt = nil
		own.turretNextAt = nil
		own.rushUntil = 0
		table.clear(own.rushHit)
		if own.windStacks > 0 then
			own.windStacks = 0
			own.windUntil = 0
			session.player:SetAttribute("Windrunner", 0)
		end
		session.player:SetAttribute("Spirits", 0)
		if own.pactOn then
			own.pactOn = false
			session.player:SetAttribute("BloodPact", false)
		end
		if own.turretUntil > 0 then
			own.turretUntil = 0
			session.player:SetAttribute("TurretUntil", 0)
		end
	end
end

return ClassUpgrades
