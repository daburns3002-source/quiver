--!strict
--[[
	Enemies.

	Phase 1 ships one archetype, the melee charger, but the shape here is the
	one all five will use: a config-driven record plus a behaviour step. Phase 2
	splits the step into behaviour modules; nothing else should need to change.

	Enemies are anchored Models moved by CFrame rather than Humanoids. A
	Humanoid each costs far more than this game can afford once rooms hold
	twenty of them, and it hands movement to the physics solver when what we
	want is readable, deterministic charging.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Arena = require(script.Parent.Parent.Arena.Arena)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BossBanners = require(ReplicatedStorage.Shared.Config.BossBanners)
local BossBody = require(script.Parent.BossBody)
local BossMoves = require(script.Parent.BossMoves)
local BossThresholds = require(ReplicatedStorage.Shared.Util.BossThresholds)
local CliffFalls = require(script.Parent.Parent.Arena.CliffFalls)
local CombatTuning = require(ReplicatedStorage.Shared.Config.CombatTuning)
local Coop = require(ReplicatedStorage.Shared.Util.Coop)
local CurrentStage = require(ReplicatedStorage.Shared.Util.CurrentStage)
local Daily = require(ReplicatedStorage.Shared.Config.Daily)
local DailyTwist = require(ReplicatedStorage.Shared.Util.DailyTwist)
local DeepAccord = require(ReplicatedStorage.Shared.Util.DeepAccord)
local EnemyDesigns = require(ReplicatedStorage.Shared.Config.EnemyDesigns)
local EnemyModel = require(script.Parent.EnemyModel)
local HardRules = require(ReplicatedStorage.Shared.Util.HardRules)
local IcePatches = require(script.Parent.Parent.Arena.IcePatches)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local MiniBossRules = require(ReplicatedStorage.Shared.Util.MiniBossRules)
local MiniBosses = require(ReplicatedStorage.Shared.Config.MiniBosses)
local ModelClip = require(ReplicatedStorage.Shared.Util.ModelClip)
local Pathing = require(script.Parent.Pathing)
local PetWake = require(ReplicatedStorage.Shared.Util.PetWake)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RimeMoves = require(script.Parent.RimeMoves)
local RocMoves = require(script.Parent.RocMoves)
local RootHold = require(ReplicatedStorage.Shared.Util.RootHold)
local RunSession = require(script.Parent.Parent.Run.RunSession)
local TollcrabMoves = require(script.Parent.TollcrabMoves)
local Types = require(ReplicatedStorage.Shared.Types)
local Waves = require(script.Parent.Parent.Run.Waves)
local WebWheel = require(ReplicatedStorage.Shared.Util.WebWheel)

local log = Log.forTag("Enemies")

type EnemyConfig = Balance.EnemyConfig

--[[
	A volley an enemy has decided to fire. Queued rather than fired here
	because spawning a projectile needs ProjectileSystem, and ProjectileSystem
	needs this module to resolve damage — requiring each other would be a
	cycle. EnemyFiring drains these, exactly as FiringSystem sits beside
	RunSession rather than inside it.
]]
export type Volley = {
	origin: Vector3,
	direction: Vector3,
	damage: number,
	shot: Balance.EnemyShot,
}

--[[ A boss's own state (`EnemyConfig.boss`): the move it is playing, or
     when it may start the next, which one that is, its posed body, and
     whom it is holding. ]]
type BossState = {
	move: BossMoves.Move?,
	restUntil: number,
	next: number,
	body: BossBody.Body,
	holding: Player?,
	airborne: boolean,
	--[[ The clip its body is playing, for a body that plays its own
	     (`EnemyBoss.clips`), and the time it began on `os.clock()`. ]]
	clip: string?,
	clipAt: number,
	--[[ Moves finished, for `EnemyBoss.summon`, and when the clutch it is
	     summoning drops (`os.clock()`), or nil. ]]
	moves: number,
	summonAt: number?,
	--[[ For a health-driven summon (`BossSummon.atFractions`): how many of
	     its thresholds this boss has already fallen through, and how many
	     clutches it therefore owes but has not dropped yet. Per boss, so
	     two kings on an Endless floor each count their own thirds. ]]
	thresholdsPassed: number,
	summonOwed: number,
	--[[ A spinning web (`EnemyBoss.spin`): when each player may next be
	     hit by it (`os.clock()`). ]]
	wheelHitAt: { [Player]: number },
	--[[ When it last stepped (`os.clock()`), for a chase's stride. ]]
	steppedAt: number,
	--[[ Its notches (`EnemyBoss.notches`) fallen through, how many roars
	     it owes for them, and when the roar it is giving began and ends
	     (`os.clock()`), or 0. ]]
	notchesPassed: number,
	roarsOwed: number,
	roarAt: number,
	roarUntil: number,
	--[[ Belly Slide: who it has already hit this slide. ]]
	slideHit: { [Player]: boolean },
	--[[ Big Gulp: whether the clients are being told to drag. ]]
	dragging: boolean,
	--[[ How many times its damage a hit on it does now (Rimeheart's open
	     heart while his icicles fall, `RimeMoves.open`); 1 otherwise. ]]
	open: number,
}

type Enemy = {
	model: Model,
	hitbox: BasePart,
	--[[ Everything drawn for this enemy. Separate from `hitbox` on purpose:
	     the hitbox is what the server sweeps and the skin is what the player
	     sees, and only the first of those is allowed to matter to combat. ]]
	skin: EnemyModel.Skin,
	config: EnemyConfig,
	--[[ Radians about Y that the body currently faces, or nil before its first
	     step. Turned towards the target at the archetype's `turnRate` rather
	     than snapped, so a big enemy comes round slowly. ]]
	yaw: number?,
	--[[ `os.clock()` at which this enemy finishes arriving, or nil once it
	     has. Until then it is marked on the floor, cannot be seen, hit or
	     targeted, and does nothing — Archero 2 shows where a wave will appear
	     before it does. ]]
	arrivesAt: number?,
	--[[ Waypoints round the cover to its target (`Pathing`), and when they
	     were found; nil while it can walk straight at it. ]]
	route: { Vector3 }?,
	routeAt: number,
	--[[ The room the current route was planned with. ]]
	routeClearance: number?,
	health: number,
	maxHealth: number,
	position: Vector3,
	--[[ Studs a second this enemy is being shoved, by hits. Decays to rest
	     over `Balance.Knockback.slideTime`, so a hit reads as a push rather
	     than the one-frame jump it used to be. ]]
	knockbackVelocity: Vector3,
	--[[ `os.clock()` until which a hit's shove is all it does
	     (`Balance.Knockback.stagger`). ]]
	staggerUntil: number,
	lastAttackAt: number,
	--[[ `os.clock()` at which a telegraphed volley actually leaves, or nil
	     when this enemy is not winding one up. ]]
	volleyAt: number?,
	--[[ The direction a locked shot committed to when its wind-up began. Nil
	     for shots that re-aim as they fire. ]]
	volleyDirection: Vector3?,
	--[[ `os.clock()` at which a burrowed enemy comes up, or nil while it is
	     above ground. ]]
	surfacesAt: number?,
	--[[ Whether the ground marker for the current dive has gone out. One per
	     dive, not one per frame. ]]
	surfaceTold: boolean,
	--[[ `os.clock()` it last came up, which the burrow cooldown counts from. ]]
	lastSurfacedAt: number,
	--[[ Mirrors `surfacesAt ~= nil`, kept as its own field so the movement
	     code can skip republishing a position for something that is not
	     currently a target. ]]
	submerged: boolean,
	--[[ A body that gets back up (`EnemyConfig.rise`, the Drowned Zombie):
	     until `downUntil` it lies where it fell, out of reach; `risen` once
	     it has, so its next fall is its last. ]]
	downUntil: number?,
	risen: boolean,
	--[[
		Which way round an obstacle this enemy committed to, or nil when it has
		a clear path. Held rather than recomputed: see the steering block in
		`stepEnemy` for why re-deciding every frame deadlocks.
	]]
	slideSign: number?,
	boss: BossState?,
	--[[ A pet's hold on it (`Combat/PetCombat`): it moves at `slowScale` of
	     its speed until `slowUntil` (0 is rooted), and takes `markScale`
	     times the damage until `markUntil` (os.clock). ]]
	slowScale: number?,
	slowUntil: number?,
	--[[ `os.clock()` until which a pet's root holds it where it stands
	     (`EnemyManager.root`). ]]
	rootedUntil: number,
	markScale: number?,
	markUntil: number?,
	--[[ Sunder (the Warden's card): takes `1 + sunder` times the damage
	     until `sunderUntil` (os.clock), beside any pet's mark. ]]
	sunder: number?,
	sunderUntil: number?,
	--[[ Deep Freeze (docs/EVOLUTIONS.md): frozen until `frozenUntil`
	     (os.clock), taking `1 + frozenExtra` times the damage meanwhile, and
	     not frozen again before `freezeAgainAt`. ]]
	frozenUntil: number?,
	frozenExtra: number?,
	freezeAgainAt: number?,
	--[[ The Inkpot's Ink Blink: until `blindUntil` (os.clock) this enemy
	     cannot pick a target further than `blindRange` studs away. It
	     still walks and still swings at whatever is close. ]]
	blindUntil: number?,
	blindRange: number?,
	--[[ The Reed Duck's False Quack (`EnemyManager.decoy`): until
	     `decoyUntil` it aims, walks and throws at `decoyPart`, the spot the
	     duck quacked from, instead of at a player. ]]
	decoyUntil: number?,
	decoyPart: BasePart?,
	--[[ The Toll Prince's Quiet Toll (`EnemyManager.hush`): until
	     `hushUntil` it begins no ranged attack -- no volley, no thrown
	     spot. One already wound up still goes. ]]
	hushUntil: number?,
	--[[ The Tide Wilf's Wake Chase (`Shared/Util/PetWake`): foam on this
	     enemy until `wakeUntil` that bites it for walking. `wakeFrom` is
	     where it stood when travel was last counted, `wakeTravelled` the
	     studs it has walked under the foam and `wakeLanded` the splashes
	     already paid; `wakeOwner` is credited for the kill. ]]
	wake: PetWake.Wake?,
	wakeUntil: number?,
	wakeFrom: Vector3?,
	wakeTravelled: number,
	wakeLanded: number,
	wakeOwner: Player?,
	--[[ The Abyss Jelly's Deep Accord (`Shared/Util/DeepAccord`): until
	     `accordUntil` a blow the player lands on this enemy is shared out
	     among those of `accordWith` still alive. ]]
	accordWith: { Model }?,
	accordUntil: number?,
	--[[ Arcane Tether (`EnemyManager.tether`): until `tetherUntil`
	     (os.clock) a player's own blow on this enemy also lands
	     `tetherShare` of itself on `tetherTo`. ]]
	tetherTo: Model?,
	tetherShare: number?,
	tetherUntil: number?,
	--[[ The lunge under way (`EnemyConfig.lunges`), by index, or nil. It
	     winds up until `lungeGoesAt`, then travels `lungeDirection`, locked
	     when the wind-up began, until it has covered its distance or cover
	     stops it. `lungeHit` holds the players it has already struck, once
	     each per lunge. ]]
	lungeIndex: number?,
	lungeGoesAt: number,
	lungeDirection: Vector3,
	lungeTravelled: number,
	lungeMoving: boolean,
	lungeHit: { [Player]: boolean },
	--[[ A flyer's dive (`EnemyLunge.spot`): the marked spot it is diving
	     at, nil for a lunge down a line. ]]
	lungeSpot: Vector3?,
	--[[ When a thrown `spot` lands (`EnemyLunge.lob`, the Yeti's snowball),
	     nil until the throw leaves its hand. ]]
	lungeLandsAt: number?,
	--[[ Its `shot` is only ever thrown by a lunge landing
	     (`EnemyLunge.volley`). ]]
	shotOnLanding: boolean,
	--[[ The Floe Pup's Ice Slick (`EnemyManager.slip`): until `slipUntil`
	     it is carried along `slipHeading` at its own pace and does nothing
	     else. ]]
	slipUntil: number,
	slipHeading: Vector3,
	--[[ The Frost Wilf's Snow Skid (`EnemyManager.expose`): the next hit a
	     player lands on it before `exposeUntil` does `exposeScale` times
	     its damage, once. ]]
	exposeUntil: number,
	exposeScale: number,
	--[[ An imported model that plays its own clips without a boss's moves
	     (Thornwood's enemies): its clip data, the clip it is showing, and
	     where it stood last step, to tell walking from standing. ]]
	clips: ModelClip.Model?,
	clip: string?,
	lastPosition: Vector3?,
	--[[ Its design's own strike and swoop clips (`EnemyDesigns` `strike`,
	     `dive`), and when the strike showing now ends. ]]
	strike: { clip: string, hit: number }?,
	diveClip: string?,
	strikeUntil: number?,
	--[[ A spinning turret's (`EnemyShot.spin`) aim: radians round from +Z,
	     turned on by `spin` with every volley. ]]
	spinAim: number?,
}

--[[ A cloud of spores where an enemy died (`EnemyConfig.burst`): it hurts
     whoever is within `radius` of `at` on each tick from `nextAt` until
     `endsAt`, every `every` seconds, for `damage`. ]]
type Cloud = {
	at: Vector3,
	radius: number,
	damage: number,
	every: number,
	nextAt: number,
	endsAt: number,
}

local EnemyManager = {}

--[[ A special room's curse on this fight (`Run/SpecialRooms`): enemy
     health and damage times these, 1 when there is none. ]]
local curseScale = { health = 1, damage = 1 }

--[[
	Half the room an enemy's hitbox covers along X and along Z, at its current
	turn. The hitbox turns with the enemy, and a square turned 45° is 1.41
	times as wide across as it is square-on; resolving it as if it never
	turned is what let its corners into pillars. Exact against the arena's
	axis-aligned faces; at a pillar's corner it is a little generous, which
	errs on the side of a gap rather than an overlap.
]]
local function footprint(config: Balance.EnemyConfig, yaw: number?): Vector2
	local half = config.hitboxSize / 2
	local angle = yaw or 0
	local c = math.abs(math.cos(angle))
	local s = math.abs(math.sin(angle))

	return Vector2.new(half.X * c + half.Z * s, half.X * s + half.Z * c)
end

--[[ Where an enemy that wants to be at `position` can be: pushed out of
     cover, or, for a flyer (`EnemyConfig.flies`), only kept inside the
     room's walls, since it hovers over cover and gaps. ]]
local function settle(config: Balance.EnemyConfig, position: Vector3, yaw: number?): Vector3
	if config.flies then
		return Arena.clampToWalls(position, math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2)
	end
	return Arena.resolveBox(position, footprint(config, yaw))
end

local enemies: { [Model]: Enemy } = {}
--[[
	Mirror of enemy positions for Targeting, kept in step with `enemies` so the
	firing system never has to touch a BasePart property per shot.
]]
local positions: { [Model]: Vector3 } = {}

local folder: Folder? = nil
local aliveCount = 0

local enemyHit = Remotes.event(Remotes.EnemyHit)
local enemyDied = Remotes.event(Remotes.EnemyDied)
local enemyTelegraph = Remotes.event(Remotes.EnemyTelegraph)
local playerShoved = Remotes.event(Remotes.PlayerShoved)
local playerGrabbed = Remotes.event(Remotes.PlayerGrabbed)
local playerDragged = Remotes.event(Remotes.PlayerDragged)

--[[ Studs enemies try to keep between each other, so a wave reads as a group
     rather than one overlapping blob. ]]
--[[ How many time constants fit in `Balance.Knockback.slideTime`: three, so
     a shove is 95% spent by the end of it. ]]
local KNOCKBACK_SETTLE = 3

--[[ Set on an enemy's model while it winds up a shot, for the client's "!"
     warning — Archero 2's tell above an enemy about to attack. Presentation
     only; the wind-up itself is decided here as before. ]]
local WINDING_UP = "WindingUp"

local SEPARATION_DISTANCE = 3.5
local SEPARATION_STRENGTH = 6

--[[ Studs ahead of itself an enemy checks for a pillar before committing to a
     step. A charger has no pathfinding, so without this it walks into an
     obstacle face and Arena.resolve pins it there for ever. ]]
local OBSTACLE_PROBE = 1.25

--[[ Pathing: studs of room left round a body when planning its route, so
     it does not graze every corner; seconds between fresh routes as the
     target moves; and how near a waypoint counts as reached. ]]
local PATH_CLEARANCE = 0.3
local REPATH_INTERVAL = 0.4
local WAYPOINT_REACHED = 0.75

--[[ Fraction of its attackRange a ranged enemy backs away below, so it keeps a
     shooting lane instead of being walked over and turned into a melee enemy
     with a worse attack. ]]
local HOLD_FRACTION = 0.6

--[[ Studs between candidate spawn points when scanning the floor. Fine enough
     that a valid gap is never missed, coarse enough that the whole scan is a
     few hundred box tests. ]]
local SPAWN_GRID_STEP = 2

--[[
	The multipliers on enemy damage, health and fire rate.

	The stage's own (`StageConfig.enemyDamage` / `enemyHealth`) for a Rooms
	or Waves stage. An Endless run has neither, and takes the floor's curve
	instead (`Run/Waves.floorCurve`, `docs/ENDLESS.md`), compounding from
	floor 1, with the lap modifiers' fire rate on top. The floor comes from
	the server's own published attribute, never from a client
	(`Util/CurrentStage.endlessFloor`).
]]
--[[ How often the stage's area's enemies attack (`Balance.AreaAttackPace`):
     below 1, every gap between attacks is that much longer. An area not
     listed, a stage with none (the Mossy Glade's) and Endless's are 1. ]]
local function areaPace(): number
	if CurrentStage.endlessFloor() then
		return 1
	end
	local stage = CurrentStage.config()
	local area = stage and stage.area
	return if area then Balance.AreaAttackPace[area] or 1 else 1
end

local function difficulty(): { damage: number, health: number, fireRate: number }
	local stage = CurrentStage.config()
	local floor = CurrentStage.endlessFloor()
	if floor then
		local curve = Waves.floorCurve(floor)
		return {
			damage = curve.damage,
			health = curve.health,
			fireRate = Waves.floorFireRate(floor),
		}
	end
	--[[ The within-level ramp (`Config/CombatTuning`, `docs/DIFFICULTY.md`):
	     every area now, not only the Mossy Glade, because the flat-difficulty
	     problem was every level's. A boss keeps the stage's own number: it
	     sits at the end of the ramp, and 1-10's King Bloblin at 2.0 x 1.30
	     would be a 30% buff nobody asked for. ]]
	local healthScale = 1
	local damageScale = 1
	if stage and not workspace:GetAttribute("Sandbox") then
		local encounter = workspace:GetAttribute("CombatEncounter")
		local ordinal = if type(encounter) == "number" then math.max(1, encounter) else 1
		local total = stage.waves
		local boss = total ~= nil and Waves.kindIn(stage, ordinal, total) == "Boss"
		if not boss then
			healthScale = CombatTuning.roomHealthStart
				+ (ordinal - 1) * CombatTuning.roomHealthPerEncounter
		end
		damageScale = Waves.damageRamp(stage, ordinal)
	end
	--[[ Hard mode on top (`Util/HardRules`), bosses too; co-op's health
	     comes on top of this as on normal (`partyHealth`). ]]
	local tough = HardRules.scale(CurrentStage.hard())
	return {
		damage = (stage and stage.enemyDamage or 1)
			* damageScale
			* tough.damage
			* curseScale.damage,
		health = (stage and stage.enemyHealth or 1)
			* healthScale
			* tough.health
			* curseScale.health,
		-- FAST FORWARD (a Daily Run's twist) attacks as much sooner; the
		-- later areas' enemies attack less often (`areaPace`)
		fireRate = DailyTwist.pace() * areaPace(),
	}
end

--[[ GIANTS (a Daily Run's twist, `Config/Daily.giant`): an archetype grown,
     one copy each, kept. Its body is fitted to its hitbox
     (`EnemyModel.importedDesign`), so a bigger box is a bigger enemy; it is
     tougher and a little slower. A boss grows less: its moves are measured
     for its own body. ]]
local giants: { [EnemyConfig]: EnemyConfig } = {}
local function giant(config: EnemyConfig): EnemyConfig
	local made = giants[config]
	if made then
		return made
	end
	local spec = Daily.giant
	local grown = table.clone(config)
	grown.hitboxSize = config.hitboxSize * (if config.boss then spec.bossSize else spec.size)
	grown.health = config.health * spec.health
	grown.moveSpeed = config.moveSpeed * spec.speed
	giants[config] = grown
	return grown
end

--[[ A level's mini boss (`Config/MiniBosses`): the enemy grown, one copy
     each, kept, as the giants are. ]]
local miniBosses: { [EnemyConfig]: EnemyConfig } = {}
local function miniBoss(config: EnemyConfig, spec: MiniBosses.Spec): EnemyConfig
	local made = miniBosses[config]
	if not made then
		made = MiniBossRules.grown(config, spec)
		miniBosses[config] = made
	end
	return made
end

--[[ Makes `model` its fight's elite on hard (`Util/HardRules.eliteSlot`):
     `Balance.Hard.eliteHealth` times its health, and marked for the
     clients, which draw a gold ELITE plate over it (`Fx/EnemyHealthBars`). ]]
local function makeElite(model: Model)
	local enemy = enemies[model]
	if not enemy then
		return
	end
	local scale = Balance.Hard.eliteHealth
	enemy.health *= scale
	enemy.maxHealth *= scale
	model:SetAttribute("MaxHealth", enemy.maxHealth)
	model:SetAttribute("Health", enemy.health)
	model:SetAttribute(HardRules.ELITE, true)
end

--[[ Co-op's health on top (`Shared/Util/Coop`): a boss takes the party's
     whole scaling, since a boss fight's count never scales; the rest a
     little, since their count does. A boss also takes
     `CombatTuning.bossHealth`. ]]
local function partyHealth(config: EnemyConfig): number
	local boss = config.boss ~= nil
	return Coop.healthScale(Coop.partySize(), boss) * (if boss then CombatTuning.bossHealth else 1)
end

--[[ Volleys decided this step, drained by EnemyFiring. ]]
local pendingVolleys: { Volley } = {}

--[[ Spore clouds still hanging where their enemies died, and poison
     puddles where a Toxic Toad's spit came down. ]]
local clouds: { Cloud } = {}

--[[ Lays a cloud (`EnemyBurst`) at `at` and tells the clients to draw it
     as `tell` ("SporeCloud" for a body's, "PoisonPuddle" for a spit's). ]]
local function addCloud(config: EnemyConfig, burst: Balance.EnemyBurst, at: Vector3, tell: string)
	local now = os.clock()
	table.insert(clouds, {
		at = at,
		radius = burst.radius,
		damage = config.attackDamage * burst.damageScale * difficulty().damage,
		every = burst.every,
		nextAt = now + burst.delay,
		endsAt = now + burst.linger,
	})
	enemyTelegraph:FireAllClients(at, Vector3.zAxis, burst.linger, tell, burst.radius)
end

--[[ Grandmother Gulp's slime trails (`BossSlide`): each hurts whoever
     stands on it, every `every` seconds until `endsAt`, but only as far
     along as she has slid (`speed` from `startAt`). ]]
type Strip = {
	from: Vector3,
	direction: Vector3,
	length: number,
	width: number,
	startAt: number,
	speed: number,
	damage: number,
	every: number,
	nextAt: number,
	endsAt: number,
}
local strips: { Strip } = {}

--[[ The Bog Rises (`BossFlood`): the poison creeping in from the walls
     from `startAt` over `rise` seconds to `inset`, then staying, until the
     boss who raised it dies. ]]
type Flood = {
	owner: Model,
	inset: Vector2,
	startAt: number,
	rise: number,
	damage: number,
	every: number,
	nextAt: number,
}
local flood: Flood? = nil

--[[ Until when (os.clock) the run holds still for a boss's entry banner. ]]
local introUntil = 0

--[[ Rimeheart's ice pillars (docs/FROSTPEAK-PASS.md): the ring of his
     Icefall left standing as cover (`Arena.addCover`) until each melts or
     his snowball rolls through it. ]]
type Pillar = { handle: number, at: Vector3, half: number, meltsAt: number }
local pillars: { Pillar } = {}
local PILLAR_HEIGHT = 6
local PILLAR_ICE = Color3.fromRGB(120, 200, 255)
local PILLAR_SNOW = Color3.fromRGB(246, 250, 255)

function EnemyManager.init(parent: Instance)
	local existing = parent:FindFirstChild("Enemies")
	if existing then
		existing:Destroy()
	end

	local created = Instance.new("Folder")
	created.Name = "Enemies"
	created.Parent = parent
	folder = created

	table.clear(enemies)
	table.clear(positions)
	table.clear(clouds)
	-- a new room: the last one's pillars went with its arena
	table.clear(pillars)
	table.clear(strips)
	flood = nil
	aliveCount = 0
	introUntil = 0
end

--[[
	Whether the run is holding still for a boss's entry: its banner and the
	music's battle intro (`Config/BossBanners`, owner 2026-10-24: "make sure
	that the player and boss are frozen and not attacking until the intro
	banner is fully stopped"). The server loop skips its step meanwhile, as
	it does for a card screen; the client stops its own input from the same
	banner (`UI/BossBanner`, `RunPaused`).
]]
function EnemyManager.introHolding(now: number): boolean
	return now < introUntil
end

function EnemyManager.positions(): { [Model]: Vector3 }
	return positions
end

function EnemyManager.aliveCount(): number
	return aliveCount
end

--[[ How much of its health a live enemy has left, 0 to 1, or nil for
     anything that is not one. For damage that cares (Execute). ]]
--[[ Slows a live enemy to `scale` of its speed (0 roots it) until
     `untilTime` (os.clock). The stronger and longer of two holds wins. ]]
--[[ `frost` marks a chill (Frost Orb, Elemental Orbs' ice): `FrostUntil`
     (server time) on the model, for the ice round its feet
     (`Fx/Upgrades/ArcanistBuildFx`). ]]
function EnemyManager.slow(model: Model, scale: number, untilTime: number, frost: boolean?)
	local enemy = enemies[model]
	if not enemy then
		return
	end
	local now = os.clock()
	local held = (enemy.slowUntil or 0) > now
	enemy.slowScale = if held then math.min(enemy.slowScale or 1, scale) else scale
	local slowUntil = math.max(enemy.slowUntil or 0, untilTime)
	enemy.slowUntil = slowUntil
	if frost then
		model:SetAttribute("FrostUntil", Workspace:GetServerTimeNow() + (slowUntil - now))
	end
end

--[[ Sunder: a live enemy takes `1 + extra` times the damage from
     everything until `untilTime` (os.clock); the stronger of two holds
     wins, the later end is kept. Published as `SunderedUntil` (server time)
     for the cracks over it (`Fx/Upgrades/WardenBuildFx`). ]]
function EnemyManager.sunder(model: Model, extra: number, untilTime: number)
	local enemy = enemies[model]
	if not enemy or extra <= 0 then
		return
	end
	local now = os.clock()
	local held = (enemy.sunderUntil or 0) > now
	enemy.sunder = if held then math.max(enemy.sunder or 0, extra) else extra
	local sunderUntil = math.max(enemy.sunderUntil or 0, untilTime)
	enemy.sunderUntil = sunderUntil
	model:SetAttribute("SunderedUntil", Workspace:GetServerTimeNow() + (sunderUntil - now))
end

--[[ Wind Arrows: a live enemy just hit from `from` is shoved `extra` times
     its own knockback more, on top of the hit's, and the cap on a pile of
     shoves is raised by as much. Nothing an enemy that takes no knockback
     (a boss) would feel. ]]
function EnemyManager.knock(model: Model, from: Vector3, extra: number)
	local enemy = enemies[model]
	if not enemy or extra <= 0 then
		return
	end
	local away = Vector3.new(enemy.position.X - from.X, 0, enemy.position.Z - from.Z)
	if away.Magnitude < 1e-3 then
		return
	end
	local impulse = enemy.config.knockback * KNOCKBACK_SETTLE / Balance.Knockback.slideTime
	if impulse <= 0 then
		return
	end
	local combined = enemy.knockbackVelocity + away.Unit * impulse * extra
	local most = impulse * (2 + extra)
	if combined.Magnitude > most then
		combined = combined.Unit * most
	end
	enemy.knockbackVelocity = combined
	enemy.staggerUntil = os.clock() + Balance.Knockback.stagger
end

--[[ Holds a live enemy where it stands for `seconds` (a pet's root,
     `Shared/Util/RootHold`): a longer hold already on it is kept. Published
     as `RootedUntil` (server time, for the roots round its feet,
     `Fx/RootHoldFx`) and `RootedBy` (the pet, whose attack's `Hold` piece
     they are). Returns whether it is held. ]]
function EnemyManager.root(model: Model, seconds: number, by: string): boolean
	local enemy = enemies[model]
	if not enemy or seconds <= 0 then
		return false
	end
	local now = os.clock()
	local untilTime = RootHold.extend(enemy.rootedUntil, now, seconds)
	enemy.rootedUntil = untilTime
	model:SetAttribute("RootedUntil", Workspace:GetServerTimeNow() + (untilTime - now))
	model:SetAttribute("RootedBy", by)
	return true
end

--[[ Whether a live enemy is chilled: a Frost Orb's or an ice orb's slow
     still on it (`FrostUntil`). ]]
function EnemyManager.chilled(model: Model): boolean
	if not enemies[model] then
		return false
	end
	local frost = model:GetAttribute("FrostUntil")
	return type(frost) == "number" and frost > Workspace:GetServerTimeNow()
end

--[[ Deep Freeze (docs/EVOLUTIONS.md): a live enemy frozen solid for
     `seconds`, taking `1 + extra` times the damage while it is, and not
     frozen again for `again` seconds after. A boss is slowed to `bossSlow`
     instead of held. Published as `FrozenUntil` (server time) for the ice
     round it (`Fx/Upgrades/EvolutionFx`). Returns whether it froze. ]]
function EnemyManager.freeze(
	model: Model,
	seconds: number,
	extra: number,
	again: number,
	bossSlow: number
): boolean
	local enemy = enemies[model]
	local now = os.clock()
	if not enemy or seconds <= 0 or (enemy.freezeAgainAt or 0) > now then
		return false
	end
	enemy.frozenUntil = now + seconds
	enemy.frozenExtra = extra
	enemy.freezeAgainAt = now + again
	if enemy.boss then
		EnemyManager.slow(model, bossSlow, now + seconds)
	else
		EnemyManager.root(model, seconds, "Ice")
	end
	model:SetAttribute("FrozenUntil", Workspace:GetServerTimeNow() + seconds)
	return true
end

--[[ The way a live enemy faces, flat and unit length; nil for one that is
     gone. One that has not turned to anyone yet (a training dummy never
     does) faces the way it is drawn, down -Z. Backstab asks it
     (`Combat/MeleeSystem`). ]]
function EnemyManager.facing(model: Model): Vector3?
	local enemy = enemies[model]
	if not enemy then
		return nil
	end
	local yaw = enemy.yaw or 0
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

--[[ A live enemy takes `scale` times the damage until `untilTime`. ]]
function EnemyManager.mark(model: Model, scale: number, untilTime: number)
	local enemy = enemies[model]
	if not enemy then
		return
	end
	enemy.markScale = scale
	enemy.markUntil = untilTime
end

--[[ Ink in a live enemy's face (the Inkpot's Ink Blink): for `seconds` it
     cannot pick a target more than `range` studs off. The shorter sight
     and the longer blinding both win, so a second squirt never makes an
     enemy see further than the first left it. ]]
function EnemyManager.blind(model: Model, range: number, seconds: number)
	local enemy = enemies[model]
	if not enemy or seconds <= 0 then
		return
	end
	local now = os.clock()
	local blinded = (enemy.blindUntil or 0) > now
	enemy.blindRange = if blinded then math.min(enemy.blindRange or range, range) else range
	enemy.blindUntil = math.max(enemy.blindUntil or 0, now + seconds)
end

--[[ The Reed Duck's False Quack (docs/PETS-DROWNED.md): for `seconds`
     this enemy takes the spot `at` for its target -- it walks there, and
     its next shots and throws go there -- so whatever it fires lands on
     the duck's empty puddle. A melee bite on the spot hits nobody. A boss
     is never fooled. ]]
function EnemyManager.decoy(model: Model, at: Vector3, seconds: number)
	local enemy = enemies[model]
	if not enemy or enemy.boss or seconds <= 0 then
		return
	end
	local part = enemy.decoyPart
	if not part then
		--[[ Kept on the server (ServerStorage), out of the Enemies folder
		     the clients read every child of: only its place is wanted. ]]
		local made = Instance.new("Part")
		made.Name = "Decoy"
		made.Anchored = true
		made.CanCollide = false
		made.CanQuery = false
		made.CanTouch = false
		made.Transparency = 1
		made.Size = Vector3.one
		made.Parent = game:GetService("ServerStorage")
		part = made
		enemy.decoyPart = made
	end
	(part :: BasePart).Position = Vector3.new(at.X, 2.5, at.Z)
	enemy.decoyUntil = os.clock() + seconds
end

--[[ The Toll Prince's Quiet Toll (docs/PETS-DROWNED.md): for `seconds` it
     begins no ranged attack. It still walks and bites, and a shot already
     wound up still leaves. A boss takes the note as a plain hit instead
     (`Combat/PetCombat`). ]]
function EnemyManager.hush(model: Model, seconds: number)
	local enemy = enemies[model]
	if not enemy or enemy.boss or seconds <= 0 then
		return
	end
	enemy.hushUntil = math.max(enemy.hushUntil or 0, os.clock() + seconds)
end

--[[ Foam on a live enemy (the Tide Wilf's Wake Chase, `Shared/Util/PetWake`):
     for `wake.duration` it owes a splash for every `wake.perStud` studs it
     walks, up to `wake.hits`. A fresh wake starts its count again rather
     than adding to one already on it -- the splashes a wake has are its
     own, and two overlapping wakes must not pay each other's. ]]
function EnemyManager.wake(model: Model, wake: PetWake.Wake, owner: Player?)
	local enemy = enemies[model]
	if not enemy or wake.duration <= 0 then
		return
	end
	enemy.wake = wake
	enemy.wakeUntil = os.clock() + wake.duration
	enemy.wakeFrom = enemy.position
	enemy.wakeTravelled = 0
	enemy.wakeLanded = 0
	enemy.wakeOwner = owner
end

--[[ A canopy over live enemies (the Abyss Jelly's Deep Accord): for
     `seconds`, a blow the player lands on any of them is shared out among
     those still alive (`Shared/Util/DeepAccord`). Each one holds the whole
     group, itself included, so the split is the same whichever is struck. ]]
function EnemyManager.accord(models: { Model }, seconds: number)
	local live: { Model } = {}
	for _, model in models do
		if enemies[model] then
			table.insert(live, model)
		end
	end
	if #live < 2 or seconds <= 0 then
		return
	end
	local untilTime = os.clock() + seconds
	for _, model in live do
		local enemy = enemies[model]
		if enemy then
			enemy.accordWith = live
			enemy.accordUntil = untilTime
		end
	end
end

--[[ Arcane Tether: ties two live enemies together until `untilTime`
     (os.clock): a blow a player lands on either also lands `share` of
     itself on the other (`damage`). Both ways, so whichever is struck the
     other feels it. Returns whether they were tied. ]]
function EnemyManager.tether(a: Model, b: Model, share: number, untilTime: number): boolean
	local first, second = enemies[a], enemies[b]
	if not first or not second or a == b or share <= 0 then
		return false
	end
	first.tetherTo, first.tetherShare, first.tetherUntil = b, share, untilTime
	second.tetherTo, second.tetherShare, second.tetherUntil = a, share, untilTime
	return true
end

--[[ Whether a live enemy is tied to another live one right now. ]]
function EnemyManager.tethered(model: Model): boolean
	local enemy = enemies[model]
	local partner = enemy and enemy.tetherTo
	return enemy ~= nil
		and partner ~= nil
		and enemies[partner] ~= nil
		and (enemy.tetherUntil or 0) > os.clock()
end

--[[ Whether a live enemy is a boss (`EnemyConfig.boss`). ]]
function EnemyManager.isBoss(model: Model): boolean
	local enemy = enemies[model]
	return enemy ~= nil and enemy.config.boss ~= nil
end

--[[ The Whistle Marmot's Alarm Whistle (`Config/PetCombat` `interrupt`):
     an enemy winding up a shot or a lunge has it cut short, its cooldown
     starting again from now. Whether it was. A boss's moves are timelines,
     never cut. ]]
function EnemyManager.interrupt(model: Model): boolean
	local enemy = enemies[model]
	if not enemy or enemy.boss then
		return false
	end
	local winding = enemy.volleyAt ~= nil or (enemy.lungeIndex ~= nil and not enemy.lungeMoving)
	if not winding then
		return false
	end
	enemy.volleyAt = nil
	enemy.volleyDirection = nil
	enemy.lungeIndex = nil
	enemy.lungeSpot = nil
	enemy.lungeLandsAt = nil
	enemy.lungeMoving = false
	enemy.lastAttackAt = os.clock()
	EnemyModel.restore(enemy.skin, enemy.config)
	enemy.model:SetAttribute(WINDING_UP, nil)
	return true
end

--[[ Whether an enemy is in the air (the Cliff Puffin's Pebble Drop,
     `aloft`): a flyer, or one still sliding from a knockback. ]]
function EnemyManager.aloft(model: Model): boolean
	local enemy = enemies[model]
	if not enemy then
		return false
	end
	return enemy.config.flies == true or enemy.knockbackVelocity.Magnitude > 2
end

--[[ The Gale Glider's Updraft (`lift`): lifted off its feet for `seconds`,
     no moving and no attacking, held as a root holds it but without the
     roots (`LiftedUntil`, server time, for the client). Bosses stand. ]]
function EnemyManager.lift(model: Model, seconds: number)
	local enemy = enemies[model]
	if not enemy or enemy.boss or seconds <= 0 then
		return
	end
	local now = os.clock()
	enemy.rootedUntil = RootHold.extend(enemy.rootedUntil, now, seconds)
	model:SetAttribute("LiftedUntil", Workspace:GetServerTimeNow() + seconds)
end

--[[ The Floe Pup's Ice Slick (`Config/PetCombat` `slick`): it slips for
     `seconds`, carried on the way it was facing when it first lost its
     feet, unable to turn or attack until it is off. Bosses, flyers and
     anything that never walks do not slip. ]]
function EnemyManager.slip(model: Model, seconds: number)
	local enemy = enemies[model]
	if
		not enemy
		or enemy.boss
		or enemy.submerged
		or enemy.config.flies
		or enemy.config.moveSpeed <= 0
		or seconds <= 0
	then
		return
	end
	local now = os.clock()
	if now >= enemy.slipUntil then
		local yaw = enemy.yaw or 0
		enemy.slipHeading = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	end
	enemy.slipUntil = math.max(enemy.slipUntil, now + seconds)
end

--[[ Whether it is slipping now (for the specs). ]]
function EnemyManager.slipping(model: Model): boolean
	local enemy = enemies[model]
	return enemy ~= nil and os.clock() < enemy.slipUntil
end

--[[ The Frost Wilf's Snow Skid (`expose`): the next hit a player lands on
     it before `untilTime` does `scale` times its damage, and that is the
     end of it. ]]
function EnemyManager.expose(model: Model, scale: number, untilTime: number)
	local enemy = enemies[model]
	if not enemy then
		return
	end
	enemy.exposeScale = scale
	enemy.exposeUntil = untilTime
end

--[[ An enemy's health now (the Rocling picks the most). ]]
function EnemyManager.healthOf(model: Model): number
	local enemy = enemies[model]
	return if enemy then enemy.health else 0
end

function EnemyManager.healthFraction(model: Model): number?
	local enemy = enemies[model]
	if not enemy or enemy.maxHealth <= 0 then
		return nil
	end
	return enemy.health / enemy.maxHealth
end

--[[ A live enemy's health left, 0 for anything that is not one (Guillotine,
     `Combat/MeleeSystem`). ]]
function EnemyManager.health(model: Model): number
	local enemy = enemies[model]
	return if enemy then math.max(enemy.health, 0) else 0
end

function EnemyManager.folder(): Folder?
	return folder
end

--[[
	Everything a spawn has to keep its distance from.

	Live players, and — when there are none yet — the place players arrive at.
	That fallback is not a nicety: a room is built and populated before anyone
	has a character, so measuring only against live roots meant the first wave
	of every run measured against nothing and could spawn on top of the player.
]]
local function spawnKeepAwayPoints(): { Vector3 }
	local points: { Vector3 } = {}

	for _, session in RunSession.all() do
		local root = session.root
		if root and session.alive then
			table.insert(points, root.Position)
		end
	end

	if #points == 0 then
		table.insert(points, Balance.Arena.spawnPosition)
	end

	return points
end

--[[ Flat distance from `candidate` to the nearest thing it must avoid. ]]
local function distanceToNearest(candidate: Vector3, points: { Vector3 }): number
	local nearest = math.huge

	for _, point in points do
		local flat = Vector3.new(candidate.X - point.X, 0, candidate.Z - point.Z)
		nearest = math.min(nearest, flat.Magnitude)
	end

	return nearest
end

--[[ A spawn point inside the arena, clear of geometry and away from players. ]]
--[[
	Whether a body of `radius` standing at `candidate` would overlap any enemy
	already in the room.

	The spawn scan kept new enemies away from *players* and nothing else, so
	two members of one wave could be picked from neighbouring cells and arrive
	standing inside each other. In the original ninety-stud room that was rare
	enough to go unnoticed; at Archero's proportions the floor is a third the
	width and it happened constantly — 102 overlapping pair-frames in one
	playtest, with the separation pass spending its first few frames of every
	wave prising bodies apart.
]]
local SPAWN_BODY_GAP = 0.75

local function clearOfEnemies(candidate: Vector3, radius: number): boolean
	for _, enemy in enemies do
		local other = math.max(enemy.config.hitboxSize.X, enemy.config.hitboxSize.Z) / 2
		local flat = Vector3.new(candidate.X - enemy.position.X, 0, candidate.Z - enemy.position.Z)
		if flat.Magnitude < radius + other + SPAWN_BODY_GAP then
			return false
		end
	end

	return true
end

local function findSpawnPosition(config: EnemyConfig): Vector3
	local arena = Balance.Arena
	local radius = math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2
	local limitX = arena.size.X / 2 - radius - 2
	local limitZ = arena.size.Z / 2 - radius - 2
	local y = config.hitboxSize.Y / 2

	local keepAway = spawnKeepAwayPoints()
	local minimum = Balance.Spawning.minSpawnDistance

	--[[
		Every cell of a coarse grid over the floor, rather than a run of random
		guesses.

		Random sampling cannot promise anything. Two versions of it failed
		here: uniform sampling checked the distance last, so in a room with
		heavy cover the attempts ran out and the fallback handed back something
		near the player; sampling on a ring instead put most candidates outside
		the arena, where clamping them back inside destroyed the very distance
		they were placed to have. A 56-stud exclusion was still producing
		25-stud spawns.

		A scan is exhaustive, so if any valid cell exists it is found, and the
		cost is bounded and paid once per enemy at room entry rather than
		scaling with how awkward the room is.
	]]
	local viable: { Vector3 } = {}
	local bestPosition: Vector3? = nil
	local bestDistance = -1

	local x = -limitX
	while x <= limitX do
		local z = -limitZ
		while z <= limitZ do
			local candidate = Vector3.new(x, y, z)

			if Arena.isClear(candidate, radius) and clearOfEnemies(candidate, radius) then
				local distance = distanceToNearest(candidate, keepAway)

				if distance >= minimum then
					table.insert(viable, candidate)
				elseif distance > bestDistance then
					bestPosition = candidate
					bestDistance = distance
				end
			end

			z += SPAWN_GRID_STEP
		end

		x += SPAWN_GRID_STEP
	end

	if #viable > 0 then
		local chosen = viable[math.random(#viable)]

		--[[ Nudged off the lattice so a wave does not visibly line up, by less
		     than half a cell so it cannot cross into a neighbour that was
		     rejected. ]]
		local jitter = SPAWN_GRID_STEP / 2 - 0.5
		local nudged = Vector3.new(
			chosen.X + (math.random() * 2 - 1) * jitter,
			y,
			chosen.Z + (math.random() * 2 - 1) * jitter
		)

		if
			Arena.isClear(nudged, radius)
			and clearOfEnemies(nudged, radius)
			and distanceToNearest(nudged, keepAway) >= minimum
		then
			return nudged
		end

		return chosen
	end

	--[[ No cell anywhere satisfies the minimum — too many players spread
	     across a small room. Take the furthest clear spot rather than refusing
	     to spawn, and accept that this wave starts closer than it should. ]]
	return bestPosition or Vector3.new(limitX, y, limitZ)
end

local function nearestAlivePlayerRoot(position: Vector3): (BasePart?, number)
	local bestRoot: BasePart? = nil
	local bestDistance = math.huge

	for _, session in RunSession.all() do
		local root = session.root
		--[[ The untargetable window (Skyfall's leap): looked past. ]]
		if not root or not session.alive or RunSession.isUntargetable(session) then
			continue
		end

		local flat = Vector3.new(root.Position.X - position.X, 0, root.Position.Z - position.Z)
		local distance = flat.Magnitude

		if distance < bestDistance then
			bestRoot = root
			bestDistance = distance
		end
	end

	return bestRoot, bestDistance
end

--[[
	Takes an enemy out of play while its spawn marker is up, or puts it in.

	The same four things `setSubmerged` keeps in agreement — query, skin,
	targeting attribute and `positions` — for the same reason: an enemy the
	player can see but not hit, or hit but not see, reads as a bug. Kept as
	its own flag rather than reusing `submerged`, because an arriving Lurker
	must not trip the burrow logic into thinking it is mid-dive.
]]
local function setArriving(enemy: Enemy, arriving: boolean)
	enemy.hitbox.CanQuery = not arriving
	EnemyModel.setHidden(enemy.skin, arriving)
	enemy.model:SetAttribute("Targetable", not arriving)

	if arriving then
		positions[enemy.model] = nil
	else
		positions[enemy.model] = enemy.position
	end
end

--[[
	Where the members of a triangle stand, given its tip.

	The tip is the member nearest the player; the others stand in a row
	behind it, away from the player, so a cluster reads as a group arriving
	together and pointing at you. Spacing is from the widest member, so no
	two bodies in a cluster can touch.

	Returns spots for every member after the first. `turn` swings the row
	round the tip, in radians, for when the floor behind it is blocked — a
	tip found far from the player is often against the far wall.
]]
function EnemyManager.triangle(
	tip: Vector3,
	toward: Vector3,
	widest: number,
	count: number,
	turn: number?
): { Vector3 }
	local flat = Vector3.new(tip.X - toward.X, 0, tip.Z - toward.Z)
	local back = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis * -1
	back = CFrame.Angles(0, turn or 0, 0):VectorToWorldSpace(back)
	local across = Vector3.new(-back.Z, 0, back.X)

	local spacing = widest * 2 + Balance.Spawning.clusterGap
	--[[ An even row has no member straight behind the tip, so it can sit at
	     the height that makes equilateral triangles; an odd one has, and
	     must sit a full spacing back. ]]
	local rowIsOdd = (count - 1) % 2 == 1
	local height = if rowIsOdd then spacing else spacing * math.sqrt(3) / 2

	local spots: { Vector3 } = {}
	local rowCount = count - 1
	for index = 1, rowCount do
		local side = (index - 1) - (rowCount - 1) / 2
		table.insert(spots, tip + back * height + across * side * spacing)
	end
	return spots
end

--[[ `spot`, if an enemy of `config` may stand there: inside the walls, off
     the obstacles, clear of every other enemy, and not on top of a player. ]]
local function clusterSpot(config: EnemyConfig, spot: Vector3): Vector3?
	local arena = Balance.Arena
	local radius = math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2
	local limitX = arena.size.X / 2 - radius - 2
	local limitZ = arena.size.Z / 2 - radius - 2
	local position = Vector3.new(spot.X, config.hitboxSize.Y / 2, spot.Z)

	if math.abs(position.X) > limitX or math.abs(position.Z) > limitZ then
		return nil
	end

	if not Arena.isClear(position, radius) or not clearOfEnemies(position, radius) then
		return nil
	end

	if distanceToNearest(position, spawnKeepAwayPoints()) < Balance.Spawning.minSpawnDistance then
		return nil
	end

	return position
end

--[[ The player nearest `point`, or the room's start when nobody is in it. ]]
local function nearestKeepAway(point: Vector3): Vector3
	local best = Balance.Arena.spawnPosition
	local bestDistance = math.huge
	for _, candidate in spawnKeepAwayPoints() do
		local distance = (Vector3.new(candidate.X, 0, candidate.Z) - Vector3.new(
			point.X,
			0,
			point.Z
		)).Magnitude
		if distance < bestDistance then
			best = candidate
			bestDistance = distance
		end
	end
	return best
end

--[[ The turns a cluster's row tries, in order: straight behind the tip
     first, then swung further and further round it. ]]
local CLUSTER_TURNS = { 0, math.rad(60), math.rad(-60), math.rad(120), math.rad(-120), math.pi }

--[[
	The spots for a cluster's members after its tip: the first turn of the
	row where every one of them fits, or failing that the turn that fits the
	most. A member whose spot does not fit gets nil, and an ordinary spawn
	search.
]]
local function arrange(members: { EnemyConfig }, tip: Vector3, widest: number): { Vector3? }
	local toward = nearestKeepAway(tip)
	local best: { Vector3? } = {}
	local bestFits = -1

	for _, turn in CLUSTER_TURNS do
		local spots: { Vector3? } = {}
		local fits = 0
		for index, spot in EnemyManager.triangle(tip, toward, widest, #members, turn) do
			local placed = clusterSpot(members[index + 1], spot)
			spots[index] = placed
			if placed then
				fits += 1
			end
		end

		if fits == #members - 1 then
			return spots
		elseif fits > bestFits then
			best = spots
			bestFits = fits
		end
	end

	return best
end

--[[ `at` places the enemy there instead of searching; the caller has
     already checked the spot (see `clusterSpot`). ]]
--[[ `splitFrom` is where the enemy this one split out of fell: it arrives
     when its piece lands (`Balance.Split`) instead of after a spawn marker. ]]
local clipCache: { [string]: ModelClip.Model } = {}

--[[ The clip data (`Config/ModelClips/<key>`), or nil when there is none. ]]
local function clipData(key: string): ModelClip.Model?
	local cached = clipCache[key]
	if cached then
		return cached
	end
	local clipsFolder = ReplicatedStorage.Shared.Config:FindFirstChild("ModelClips")
	local module = if clipsFolder then clipsFolder:FindFirstChild(key) else nil
	if not module or not module:IsA("ModuleScript") then
		return nil
	end
	local data = (require :: any)(module) :: ModelClip.Model
	clipCache[key] = data
	return data
end

--[[ How many of `model`'s parts ride `data`'s clips, told to the clients
     (`ModelClipParts`) so none fits the model while only half of it has
     reached them (`Fx/ModelAnimator`). Counted here, where it is whole. ]]
local function clipParts(model: Model, data: ModelClip.Model): number
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and data.parts[d.Name] then
			n += 1
		end
	end
	return n
end

--[[ Shows `clip` on an enemy that plays its own, from the start, if its
     model has it and it is not already showing. ]]
local function play(enemy: Enemy, clip: string)
	local data = enemy.clips
	if not data or enemy.clip == clip or not data.clips[clip] then
		return
	end
	enemy.clip = clip
	enemy.model:SetAttribute("ModelClipAt", Workspace:GetServerTimeNow())
	enemy.model:SetAttribute("ModelClip", clip)
end

--[[
	The clip an enemy with its own shows this step: under the floor it
	burrows (Move); just up, it emerges; winding up a shot or a lunge, its
	wind-up; mid-lunge, its charge; else it walks or stands.
]]
local function animate(enemy: Enemy, deltaTime: number, now: number)
	local data = enemy.clips
	if not data then
		return
	end
	local moved = if enemy.lastPosition
		then Vector3.new(
			enemy.position.X - enemy.lastPosition.X,
			0,
			enemy.position.Z - enemy.lastPosition.Z
		).Magnitude
		else 0
	enemy.lastPosition = enemy.position
	local emerge = data.clips.Emerge
	local rise = data.clips.Rise
	local downUntil = enemy.downUntil
	--[[ A strike of its own (the Mossmaul's Slam) starts inside the
	     wind-up, so that its hit falls as the lunge lands, and plays out. ]]
	local strike = enemy.strike
	local strikeClip = if strike then data.clips[strike.clip] else nil
	if strike and strikeClip and enemy.lungeIndex and not enemy.lungeMoving then
		local startsAt = enemy.lungeGoesAt - strike.hit
		if now >= startsAt then
			enemy.strikeUntil = startsAt + strikeClip.length
		end
	end
	local striking = strike ~= nil and enemy.strikeUntil ~= nil and now < enemy.strikeUntil
	local travel = if data.clips.Charge then "Charge" else enemy.diveClip
	local clip = if downUntil
		then (if rise and now >= downUntil - rise.length then "Rise" else "Death")
		elseif enemy.submerged then "Move"
		elseif
			emerge
			and enemy.lastSurfacedAt > 0
			and now - enemy.lastSurfacedAt < emerge.length
		then "Emerge"
		elseif striking and strike then strike.clip
		elseif enemy.volleyAt or (enemy.lungeIndex and not enemy.lungeMoving) then "Attack wind-up"
		elseif enemy.lungeIndex and travel and data.clips[travel] then travel
		elseif moved > enemy.config.moveSpeed * deltaTime * 0.25 then "Move"
		else "Idle"
	play(enemy, clip)
end

--[[ A body left to play its Death clip where it fell, then cleared: a
     copy, so the enemy itself goes at once and nothing can target or hit
     what is left. A body that splits falls with its split's clip instead,
     if its model has it. ]]
local function fall(enemy: Enemy)
	local key = enemy.model:GetAttribute("ModelClips")
	local data = if type(key) == "string" then clipData(key) else nil
	local split = enemy.config.split
	local clip = if split
			and split.clip
			and data
			and data.clips[split.clip]
		then split.clip
		else "Death"
	local death = data and data.clips[clip]
	local parent = folder and folder.Parent
	if not death or not parent then
		return
	end
	local body = enemy.model:Clone()
	body.Name = `{enemy.model.Name}Fallen`
	for _, name in { "Health", "MaxHealth", "Boss", "WindingUp", "LungeWindup", "LungeStopped" } do
		body:SetAttribute(name, nil)
	end
	for _, part in body:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	local root = body.PrimaryPart
	if root then
		root.Anchored = true
	end
	body:SetAttribute("ModelClipSpan", nil)
	body:SetAttribute("ModelClipAt", Workspace:GetServerTimeNow())
	body:SetAttribute("ModelClip", clip)
	body.Parent = parent
	task.delay(death.length + 0.4, function()
		body:Destroy()
	end)
end

--[[ Whether one of its lunges throws its shot as it lands
     (`EnemyLunge.volley`): the shot is then that lunge's alone. ]]
local function throwsOnLanding(config: EnemyConfig): boolean
	--[[ A flyer already keeps its shot for its dives, and hovers at its
	     range as a ranged body does (the Storm Roc). ]]
	if config.flies then
		return false
	end
	for _, lunge in config.lunges or {} :: { Balance.EnemyLunge } do
		if lunge.volley then
			return true
		end
	end
	return false
end

function EnemyManager.spawn(
	config: EnemyConfig,
	extraDelay: number?,
	at: Vector3?,
	splitFrom: Vector3?
): Model?
	local parent = folder
	if not parent then
		log.warn("spawn before init")
		return nil
	end

	local position = at or findSpawnPosition(config)
	local model, hitbox, skin = EnemyModel.build(config, position)

	enemies[model] = {
		model = model,
		hitbox = hitbox,
		skin = skin,
		config = config,
		health = config.health * difficulty().health * partyHealth(config),
		maxHealth = config.health * difficulty().health * partyHealth(config),
		position = position,
		knockbackVelocity = Vector3.zero,
		staggerUntil = 0,
		lastAttackAt = 0,
		volleyAt = nil,
		volleyDirection = nil,
		surfacesAt = nil,
		surfaceTold = false,
		lastSurfacedAt = 0,
		submerged = false,
		risen = false,
		lungeIndex = nil,
		lungeGoesAt = 0,
		lungeDirection = Vector3.zAxis,
		lungeTravelled = 0,
		lungeMoving = false,
		lungeHit = {},
		lungeLandsAt = nil,
		shotOnLanding = throwsOnLanding(config),
		slipUntil = 0,
		slipHeading = Vector3.zAxis,
		exposeUntil = 0,
		exposeScale = 1,
		slideSign = nil,
		rootedUntil = 0,
		wakeTravelled = 0,
		wakeLanded = 0,
		arrivesAt = nil,
		route = nil,
		routeAt = 0,
		routeClearance = nil,
	}
	positions[model] = position
	--[[ A secret (`EnemyConfig.secret`) is no part of its fight: the room
	     is won without it. ]]
	if not config.secret then
		aliveCount += 1
	end

	--[[ An imported model with its own clips and no boss's moves walks,
	     winds up and dies by them (`animate`), drawn by each client. ]]
	local own = (EnemyDesigns.Imported :: any)[config.displayName] :: EnemyDesigns.ImportedDesign?
	local ownClips = if own and not config.boss then clipData(own.clips) else nil
	if own and ownClips then
		model:SetAttribute("ModelClipParts", clipParts(model, ownClips))
		model:SetAttribute("ModelClips", own.clips)
		CollectionService:AddTag(model, "ModelClips")
		enemies[model].clips = ownClips
		enemies[model].strike = own.strike
		enemies[model].diveClip = own.dive
	end

	if config.boss then
		--[[ Facing whoever walked in (owner, 2026-10-24: "the bosses should
		     start facing the player when you walk into the room"); from here
		     its moves turn it. ]]
		local root = nearestAlivePlayerRoot(position)
		local toward = if root then root.Position - position else Vector3.zero
		if Vector3.new(toward.X, 0, toward.Z).Magnitude > 1e-3 then
			local yaw = math.atan2(-toward.X, -toward.Z)
			enemies[model].yaw = yaw
			model:PivotTo(CFrame.new(position) * CFrame.Angles(0, yaw, 0))
		end

		local parts: { BasePart } = {}
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(parts, child)
			end
		end
		--[[ A body that plays its own clips (King Bloblin's rig) is drawn by
		     each client (`Fx/ModelAnimator`), timed from here; only its
		     shadow is placed on the server. ]]
		local imported = (EnemyDesigns.Imported :: any)[config.displayName] :: EnemyDesigns.ImportedDesign?
		local clipped = config.boss.clips ~= nil and imported ~= nil
		if clipped and imported then
			local data = clipData(imported.clips)
			if data then
				model:SetAttribute("ModelClipParts", clipParts(model, data))
			end
			model:SetAttribute("ModelClips", imported.clips)
			local stretch = imported.stretch
			if stretch then
				model:SetAttribute("ModelClipStretchJoint", stretch.joint)
				model:SetAttribute("ModelClipStretchKeep", table.concat(stretch.keep, ","))
			end
			CollectionService:AddTag(model, "ModelClips")
		end
		enemies[model].boss = {
			move = nil,
			restUntil = 0,
			next = 1,
			body = BossBody.new(model, hitbox, parts, clipped),
			holding = nil,
			airborne = false,
			clip = if clipped then "" else nil,
			clipAt = 0,
			moves = 0,
			summonAt = nil,
			thresholdsPassed = 0,
			summonOwed = 0,
			wheelHitAt = {},
			steppedAt = 0,
			notchesPassed = 0,
			roarsOwed = 0,
			roarAt = 0,
			roarUntil = 0,
			slideHit = {},
			dragging = false,
			open = 1,
		}
		--[[ For the client: the boss bar, and no hit squash on a body the
		     server is posing. ]]
		model:SetAttribute("Boss", config.boss.title)
		--[[ For the boss bar, which segments itself rather than knowing
		     whose fight this is: one segment more than there are
		     thresholds, so King Bloblin's two give thirds. Drawing only —
		     the health above it is still the truth. ]]
		local summon = config.boss.summon
		local fractions = (summon and summon.atFractions) or config.boss.notches
		if fractions and #fractions > 0 then
			model:SetAttribute("HealthSegments", #fractions + 1)
		end
		if BossBanners.bosses[config.boss.title] then
			introUntil = os.clock() + BossBanners.hold
		end
	end

	--[[ Health travels as attributes so each client can draw the enemy's
	     bar. Read for drawing only; the server's own number is the truth. ]]
	model:SetAttribute("MaxHealth", config.health * difficulty().health * partyHealth(config))
	model:SetAttribute("Health", config.health * difficulty().health * partyHealth(config))

	model.Parent = parent

	--[[
		Marked on the floor before it exists, the way Archero 2 does it.

		Counted as alive from this moment, so a room cannot read as cleared
		during the warning. The marker carries the body's own radius, so a
		Bulwark's warning is visibly bigger than a Charger's — which is the
		first thing worth knowing about what is about to arrive.
	]]
	local enemy = enemies[model]
	local radius = math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2

	--[[ A secret has no marker and no wait: it is simply there
	     (`Run/Secrets` draws its own moment). ]]
	if config.secret then
		return model
	end

	if splitFrom then
		--[[ No marker: the piece flying out is the warning. The direction
		     carries the whole throw, landing minus origin, so the client can
		     draw the arc from where it fell. ]]
		local tell = Balance.Split.flight + Balance.Split.settle
		enemy.arrivesAt = os.clock() + tell
		setArriving(enemy, true)
		enemyTelegraph:FireAllClients(position, position - splitFrom, tell, "Split", radius)
		return model
	end

	local tell = Balance.Spawning.arrivalTell + (extraDelay or 0)
	enemy.arrivesAt = os.clock() + tell
	setArriving(enemy, true)

	enemyTelegraph:FireAllClients(position, Vector3.zAxis, tell, "Spawn", radius)

	return model
end

--[[
	Phase 1 shipped one archetype; this mixes two so both counterplays — keep
	your distance, and find the gap — are exercised in the same room. A fixed
	ratio is a placeholder: room-authored rosters replace it when the room
	system lands, which is where a biome's identity will actually live.
]]
--[[
	Fills a wave from the room's own roster, cycled in order.

	Cycled rather than randomised so a room is the same fight every run, which
	is what makes it teachable and what makes a playtest comparable. The roster
	comes from the room because the order archetypes appear in *is* the
	tutorial — one shared order for every room put three different mechanics in
	the opening fight.
]]
--[[ Lays a special room's curse on the fights that follow, or lifts it
     (1, 1): their enemies' health and damage times these. ]]
function EnemyManager.setCurse(health: number, damage: number)
	curseScale = { health = health, damage = damage }
end

--[[ `elite` makes the first of them an elite whatever the difficulty: the
     Treasure Vault's guard (`Run/SpecialRooms`). `mini` makes the first of
     its kind the level's mini boss (`Config/MiniBosses`). ]]
function EnemyManager.spawnWave(
	count: number,
	roster: { EnemyConfig },
	elite: boolean?,
	mini: MiniBosses.Spec?
)
	if #roster == 0 then
		log.warn("room has no roster, nothing to spawn")
		return
	end
	-- GIANTS (a Daily Run's twist): the fight's bodies grown
	if DailyTwist.is("Giants") then
		local grown = {}
		for index, config in roster do
			grown[index] = giant(config)
		end
		roster = grown
	end

	--[[ Co-op brings more of them (`Shared/Util/Coop`), but never a second
	     boss: a fight with a boss in it keeps its count. ]]
	local hasBoss = false
	for _, config in roster do
		if config.boss ~= nil then
			hasBoss = true
		end
	end
	if not hasBoss then
		count = Coop.enemyCount(count, Coop.partySize())
		-- DOUBLE TROUBLE (a Daily Run's twist): twice the fight
		if DailyTwist.is("Double") then
			count *= Daily.double
		end
	end

	local clusterSize = math.max(Balance.Spawning.clusterSize, 1)
	local index = 0
	--[[ On hard, one of a fight without a boss is its elite. ]]
	local eliteAt = if elite then 1 else HardRules.eliteSlot(count, hasBoss, CurrentStage.hard())
	--[[ The mini boss is the first of its kind, and never the elite too. ]]
	local miniAt = if mini and not hasBoss
		then MiniBossRules.slot(roster, count, mini.kind)
		else nil

	--[[ In triangles, as the footage shows. Members are spawned one at a
	     time, so each later spot is checked against the bodies already
	     placed — including the rest of its own cluster. ]]
	while index < count do
		local members: { EnemyConfig } = {}
		for offset = 1, math.min(clusterSize, count - index) do
			local config = roster[(index + offset - 1) % #roster + 1]
			if mini and index + offset == miniAt then
				config = miniBoss(config, mini)
			end
			members[offset] = config
		end

		local widest = 0
		for _, config in members do
			widest = math.max(widest, math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2)
		end

		local spots: { Vector3? } = {}
		for offset, config in members do
			--[[ Staggered by a beat each, as the footage shows: markers appear
			     a few at a time rather than all on one frame, which reads as a
			     wave arriving rather than a level loading. ]]
			local delay = (index + offset - 1) * Balance.Spawning.arrivalStagger
			--[[ Checked again at its turn, against the bodies placed since. ]]
			local spot = spots[offset - 1]
			local at = if spot then clusterSpot(config, spot) else nil
			local model = EnemyManager.spawn(config, delay, at)
			if model and index + offset == miniAt then
				model:SetAttribute(MiniBosses.ATTRIBUTE, true)
			elseif model and index + offset == eliteAt then
				makeElite(model)
			end

			if offset == 1 and model then
				spots = arrange(members, enemies[model].position, widest)
			end
		end

		index += #members
	end

	log.info("spawned wave of %d from %d archetypes", count, #roster)
end

--[[
	Where a piece of a split lands: `reach` out along `angle`, or nearer if
	that is in a wall, a pillar or another enemy. Unlike a wave's spawn it
	does not keep away from players — the pieces land where the body fell,
	and that is usually beside one. Falls back to the spot it fell on.
]]
local function splitSpot(config: EnemyConfig, origin: Vector3, angle: number): Vector3
	local arena = Balance.Arena
	local radius = math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2
	local limitX = arena.size.X / 2 - radius - 1
	local limitZ = arena.size.Z / 2 - radius - 1
	local y = config.hitboxSize.Y / 2
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))

	for _, share in { 1, 0.75, 0.5, 0.25 } do
		local spot = origin + direction * Balance.Split.reach * share
		local candidate =
			Vector3.new(math.clamp(spot.X, -limitX, limitX), y, math.clamp(spot.Z, -limitZ, limitZ))
		if Arena.isClear(candidate, radius) and clearOfEnemies(candidate, radius) then
			return candidate
		end
	end

	return Vector3.new(
		math.clamp(origin.X, -limitX, limitX),
		y,
		math.clamp(origin.Z, -limitZ, limitZ)
	)
end

--[[ Spawns what a dead enemy splits into, spread evenly round where it fell
     from a random first angle, so two splits never look the same. ]]
local function spawnSplit(split: Balance.EnemySplit, origin: Vector3)
	local first = math.random() * math.pi * 2
	for index = 1, split.count do
		local angle = first + (index - 1) / split.count * math.pi * 2
		local model =
			EnemyManager.spawn(split.into, nil, splitSpot(split.into, origin, angle), origin)
		local piece = model and enemies[model]
		if piece then
			piece.health *= split.health
			piece.maxHealth *= split.health
			piece.model:SetAttribute("MaxHealth", piece.maxHealth)
			piece.model:SetAttribute("Health", piece.health)
			--[[ Read by `Fx/SplitFx`, which throws a copy of this body
			     playing it, instead of a blob of jelly. ]]
			piece.model:SetAttribute("SplitClip", split.pieceClip)
		end
	end
end

--[[
	Banks the health thresholds a boss has just fallen through
	(`BossSummon.atFractions`): King Bloblin owes a clutch of Brood Slimes
	each time his health crosses a third. Called on every blow that leaves
	him standing, and counted off the health he has now rather than off the
	blow, so each threshold is owed exactly once however the damage lands
	(`Util/BossThresholds`).

	**A blow that crosses two thresholds at once owes two clutches** — a hit
	from 70% to 30% drops four slimes, not two. The owner has not said which
	it should be (PR for King Bloblin's thirds, 2026-10-28); for one clutch
	however many thresholds a blow crossed, clamp the line below to 1.

	The clutch is not dropped here: a boss mid-slam finishes its move first,
	and `stepBoss` picks the debt up when it is next idle.
]]
local function bankThresholds(enemy: Enemy)
	local state = enemy.boss
	local boss = enemy.config.boss
	local summon = boss and boss.summon
	local fractions = summon and summon.atFractions
	if not state or not fractions then
		return
	end
	local passed = BossThresholds.reached(fractions, enemy.health, enemy.maxHealth)
	if passed <= state.thresholdsPassed then
		return
	end
	--[[ The line: one clutch per threshold crossed. `1` here instead would
	     make a blow that crosses two owe only one. ]]
	state.summonOwed += passed - state.thresholdsPassed
	state.thresholdsPassed = passed
end

--[[
	Server-authoritative damage. Nothing on the client can reach this; the
	projectile system is the only caller.
]]
--[[
	Applies damage and reports whether it *landed* — not whether it killed.

	The caller needs one thing from this: did the projectile connect with a
	live enemy, and should it therefore stop. Reporting the kill instead made
	every non-fatal hit indistinguishable from a miss, which is the wrong
	question asked of the wrong function.

	The second return is the XP this hit earned, which is non-zero only on the
	blow that kills. It is returned rather than awarded here because this
	module has no idea whose arrow it was, and guessing is exactly how XP ends
	up credited to the wrong player the moment there are two of them. The
	third is where the enemy fell, on the killing blow only: it is where the
	kill's crystals drop, and the model is gone by the time anyone asks.
]]
--[[ `knock`, when given, is the share of the enemy's knockback this blow
     gives (0 to 1; all of it when omitted). ]]
--[[ A Drowned Zombie down or back up (`EnemyConfig.rise`): out of every
     target list and every shot's way, as a burrower under the floor is,
     but its body stays on the floor to be seen getting up. ]]
local function setDowned(enemy: Enemy, downUntil: number?)
	enemy.downUntil = downUntil
	local down = downUntil ~= nil
	enemy.hitbox.CanQuery = not down
	enemy.model:SetAttribute("Targetable", not down)
	if down then
		positions[enemy.model] = nil
	else
		positions[enemy.model] = enemy.position
	end
end

--[[ `fromPosition` is where the blow came from, for knockback; nil for
     damage that does not push, like a burn ticking. `kind` is how the
     number is drawn; omitted is a plain hit. ]]
function EnemyManager.damage(
	model: Model,
	amount: number,
	fromPosition: Vector3?,
	kind: Types.HitKind?,
	by: Player?,
	knock: number?
): (boolean, number, Vector3?)
	local enemy = enemies[model]
	if not enemy or amount <= 0 or enemy.downUntil then
		return false, 0, nil
	end

	--[[
		The Abyss Jelly's canopy shares the blow out (`Shared/Util/DeepAccord`).

		`by` is the player whose own blow this is, and it is what opens the
		canopy: only their projectiles and their swings pass it. A burn
		never does. The design is that a shot which would have been wasted
		on a nearly-dead enemy chips three instead, not that every tick of
		fire becomes a room-wide aura.

		Each share goes back through here with the canopy taken off the
		enemies it covers, so nothing recurses and nothing is counted
		twice; the total is exactly `amount`, whatever the canopy holds.
		The struck enemy's outcome is returned as always, so its caller
		pays for it in the usual way, and the others are credited here --
		each with its own place, so its crystals fall where it did.
	]]
	local linked = enemy.accordWith
	if by and kind ~= "Burn" and linked and (enemy.accordUntil or 0) > os.clock() then
		local living: { Model } = {}
		for _, other in linked do
			if enemies[other] then
				table.insert(living, other)
			end
		end
		if #living > 1 then
			local share = DeepAccord.share(amount, #living)
			for _, other in living do
				local sharer = enemies[other]
				if sharer then
					sharer.accordWith = nil
				end
			end
			local landed, xp, fell = false, 0, nil :: Vector3?
			for _, other in living do
				local hitLanded, hitXp, hitFell =
					EnemyManager.damage(other, share, fromPosition, kind, nil)
				if other == model then
					landed, xp, fell = hitLanded, hitXp, hitFell
				else
					RunSession.creditKill(by, hitXp, hitFell)
				end
			end
			--[[ Back up over whatever lived, for the rest of its seconds. ]]
			local rest: { Model } = {}
			for _, other in living do
				if enemies[other] then
					table.insert(rest, other)
				end
			end
			if #rest > 1 then
				for _, other in rest do
					local sharer = enemies[other]
					if sharer then
						sharer.accordWith = rest
					end
				end
			end
			return landed, xp, fell
		end
	end

	--[[ Arcane Tether: a player's own blow lands a share on the enemy this
	     one is tied to, as a plain hit with no owner, so it never passes
	     back along the tie; its kill is the striker's. ]]
	local partner = enemy.tetherTo
	if
		by
		and kind ~= "Burn"
		and partner
		and enemies[partner]
		and (enemy.tetherUntil or 0) > os.clock()
	then
		local _, partnerXp, partnerFell =
			EnemyManager.damage(partner, amount * (enemy.tetherShare or 0), nil, "Hit", nil)
		RunSession.creditKill(by, partnerXp, partnerFell)
	end

	if (enemy.markUntil or 0) > os.clock() then
		amount *= enemy.markScale or 1
	end
	--[[ Exposed by a Snow Skid: a player's next hit lands harder, once. A
	     pet's own blows (no `by`) leave it for its owner. ]]
	if by and enemy.exposeUntil > os.clock() then
		amount *= enemy.exposeScale
		enemy.exposeUntil = 0
	end
	--[[ Rimeheart's heart, open while his icicles fall. ]]
	local bossState = enemy.boss
	if bossState and bossState.open ~= 1 then
		amount *= bossState.open
	end
	if (enemy.frozenUntil or 0) > os.clock() then
		amount *= 1 + (enemy.frozenExtra or 0)
	end
	if (enemy.sunderUntil or 0) > os.clock() then
		amount *= 1 + (enemy.sunder or 0)
	end
	enemy.health -= amount
	--[[ A training dummy shows the blow and keeps every point of health. ]]
	if enemy.config.dummy then
		enemy.health = enemy.maxHealth
	end

	--[[ The shove is a velocity that slides off over `slideTime`, not a
	     jump: an instant two-stud teleport was too quick to see, which made
	     hits read as weightless. Started at `distance · k` so the slide covers
	     exactly the archetype's `knockback` before it rests. Further hits add
	     to it, up to twice one hit's worth, so a volley pushes harder without
	     flinging anything across the room. ]]
	--[[ Along the ground only. A blow from straight above (a meteor landing
	     dead on it) has no flat part, and its `.Unit` was NaN: the enemy
	     vanished to (0, -1e6, 0), unkillable, and the room never cleared
	     (playtest, 2026-10-28). Such a blow pushes nowhere. ]]
	local knockbackDirection = if fromPosition then enemy.position - fromPosition else Vector3.zero
	knockbackDirection = Vector3.new(knockbackDirection.X, 0, knockbackDirection.Z)
	if knockbackDirection.Magnitude > 1e-3 then
		local flat = knockbackDirection.Unit
		local rate = KNOCKBACK_SETTLE / Balance.Knockback.slideTime
		local whole = enemy.config.knockback * rate
		--[[ `knock` is this blow's share of the shove (a dagger's slash,
		     `Config/Classes.swing.knock`); the cap on a pile of shoves is
		     a whole hit's, whatever this one gives. ]]
		local impulse = whole * math.clamp(knock or 1, 0, 1)
		local combined = enemy.knockbackVelocity + flat * impulse

		if combined.Magnitude > whole * 2 then
			combined = combined.Unit * whole * 2
		end

		enemy.knockbackVelocity = combined
		if impulse > 0 then
			enemy.staggerUntil = os.clock() + Balance.Knockback.stagger
		end
	end

	if enemy.health > 0 then
		bankThresholds(enemy)
		model:SetAttribute("Health", enemy.health)
		--[[ Where the blow came from travels too, for the client's slime
		     residue to fly back out of the struck face. ]]
		enemyHit:FireAllClients(model, amount, enemy.position, kind or "Hit", fromPosition)
		return true, 0, nil
	end

	--[[ The Drowned Zombie's first fall (`EnemyConfig.rise`): it goes down
	     and gets back up, unless fire put it down -- a body killed while
	     burning, or by the burn itself, stays down for good. ]]
	local rise = enemy.config.rise
	if rise and not enemy.risen and kind ~= "Burn" and not model:GetAttribute("Burning") then
		enemy.risen = true
		enemy.health = enemy.maxHealth * rise.health
		enemy.knockbackVelocity = Vector3.zero
		enemy.volleyAt = nil
		enemy.lungeIndex = nil
		enemy.lungeSpot = nil
		enemy.lungeLandsAt = nil
		enemy.lungeMoving = false
		setDowned(enemy, os.clock() + rise.delay)
		model:SetAttribute("Health", enemy.health)
		enemyHit:FireAllClients(model, amount, enemy.position, kind or "Hit", fromPosition)
		return true, 0, nil
	end

	enemies[model] = nil
	positions[model] = nil
	if not enemy.config.secret then
		aliveCount -= 1
	end
	local decoyPart = enemy.decoyPart
	if decoyPart then
		decoyPart:Destroy()
		enemy.decoyPart = nil
	end

	--[[ A boss killed mid-grab lets go at once. ]]
	local holding = enemy.boss and enemy.boss.holding
	if holding then
		playerGrabbed:FireClient(holding, 0)
	end
	--[[ Grandmother Gulp killed mid-inhale lets go too, and her flood
	     drains with her, so the walk to the exit is dry. ]]
	if enemy.boss and enemy.boss.dragging then
		playerDragged:FireAllClients(Vector3.zero, Vector3.zAxis, 0, 0, 0, 0)
	end
	local raised = flood
	if raised and raised.owner == model then
		flood = nil
		enemyTelegraph:FireAllClients(Vector3.zero, Vector3.zAxis, 1, "BogFloodEnd", 0)
	end

	--[[
		Position only, deliberately. Passing `model` here raced the `Destroy`
		on the next line: whether the client received a usable reference or nil
		depended on replication ordering within the frame. Anything the client
		needs about a dead enemy has to travel as data, because the instance it
		would describe is already gone.
	]]
	--[[ The killing blow's number travels with the death, so the hit that
	     finishes an enemy is shown like every other — it used to show
	     nothing, which made the strongest hit of a fight the invisible one. ]]
	--[[ Its archetype and where the blow came from travel as data too, for
	     the client's slime residue (`Fx/SlimeResidue`). ]]
	enemyDied:FireAllClients(
		enemy.position,
		amount,
		kind or "Hit",
		enemy.config.displayName,
		fromPosition
	)
	fall(enemy)
	model:Destroy()

	--[[ Spawned before this returns, so the room never reads as clear in
	     the moment between the body dying and its pieces existing. ]]
	local split = enemy.config.split
	if split then
		spawnSplit(split, enemy.position)
	end

	--[[ The Spore Puff's cloud: it blooms the moment the body falls, so a
	     player at arm's length sees it before its first tick lands. ]]
	local burst = enemy.config.burst
	if burst then
		addCloud(enemy.config, burst, enemy.position, "SporeCloud")
	end

	return true, enemy.config.xpReward, enemy.position
end

--[[
	Queues a volley aimed where the target is *now*, at the end of the wind-up
	rather than at the start of it. The telegraph is the player's window to
	move; aiming at the old position would hand them a free dodge and make the
	tell meaningless.
]]
--[[
	Takes an enemy out of play as a target, or puts it back.

	Three things have to agree or the illusion breaks in a way players read as
	a bug rather than a mechanic: it must vanish from `positions`, which is
	what server targeting iterates; its hitbox must stop answering raycasts, or
	arrows would still stop dead in mid-air on something invisible; and the
	model carries an attribute so the client's own targeting and prediction
	agree with the server about what is shootable.
]]

local function setSubmerged(enemy: Enemy, submerged: boolean)
	enemy.submerged = submerged
	enemy.hitbox.CanQuery = not submerged
	EnemyModel.setHidden(enemy.skin, submerged)
	enemy.model:SetAttribute("Targetable", not submerged)

	if submerged then
		positions[enemy.model] = nil
	else
		positions[enemy.model] = enemy.position
	end
end

local function aimAt(from: Vector3, targetRoot: BasePart): Vector3?
	local flat = Vector3.new(targetRoot.Position.X - from.X, 0, targetRoot.Position.Z - from.Z)

	if flat.Magnitude < 1e-3 then
		return nil
	end

	return flat.Unit
end

local function queueVolley(enemy: Enemy, targetRoot: BasePart, shot: Balance.EnemyShot)
	--[[
		A locked shot fires down the direction it committed to when the wind-up
		began — the same one the player was shown. An unlocked shot re-aims
		now, so standing still through the tell is punished.
	]]
	local direction = enemy.volleyDirection or aimAt(enemy.position, targetRoot)

	--[[ A spinning turret aims at nobody: each volley leaves `spin` further
	     round than the last, from wherever its first one pointed. ]]
	local spin = shot.spin
	if spin then
		local aim = enemy.spinAim or (if direction then math.atan2(direction.X, direction.Z) else 0)
		direction = Vector3.new(math.sin(aim), 0, math.cos(aim))
		enemy.spinAim = aim + spin
	end

	if not direction then
		return
	end

	--[[ For the client's sound of the volley leaving (`Fx/EnemySounds`). ]]
	enemy.model:SetAttribute("ShotAt", os.clock())
	table.insert(pendingVolleys, {
		origin = enemy.position,
		direction = direction,
		damage = enemy.config.attackDamage * difficulty().damage,
		shot = shot,
	})
end

--[[
	One behaviour for both archetypes, because they differ in data rather than
	in kind: a melee charger closes to `attackRange` and swings, a ranged enemy
	treats the same number as the distance it wants to *hold* and fires a
	telegraphed volley from there. No pathfinding either way — Archero rooms
	are open, and an enemy that beelines is readable in a way one that
	navigates is not.
]]
--[[
	Puts an enemy's hitbox, and the body welded to it, where the enemy is.

	Always by CFrame, never by Position. A WeldConstraint only drags its
	other parts along when a part's CFrame is set; setting Position moves the
	hitbox alone and quietly re-welds the body at the new offset. That is how
	a knocked-back enemy's ring slid away while its body stayed put — and
	then stayed apart, leaving arrows to hit an invisible box beside the
	visible enemy.
]]
local function placeHitbox(enemy: Enemy)
	enemy.hitbox.CFrame = CFrame.new(enemy.position) * CFrame.Angles(0, enemy.yaw or 0, 0)
end

--[[
	Moves an enemy along whatever shove it is carrying and lets it decay.
	Integrated exactly for exponential decay, so the distance a hit pushes is
	the same at 30 fps as at 144.
]]
local function slide(enemy: Enemy, deltaTime: number)
	local velocity = enemy.knockbackVelocity
	if velocity.Magnitude < 1e-2 or enemy.submerged then
		enemy.knockbackVelocity = Vector3.zero
		return
	end

	local rate = KNOCKBACK_SETTLE / Balance.Knockback.slideTime
	local decay = math.exp(-rate * deltaTime)
	local moved = velocity * (1 - decay) / rate

	enemy.knockbackVelocity = velocity * decay
	enemy.position = settle(enemy.config, enemy.position + moved, enemy.yaw)
	positions[enemy.model] = enemy.position
	placeHitbox(enemy)
end

--[[ Drags a live enemy up to `studs` towards `toward` (the Black Hole),
     stopping `stopAt` short of it, through the arena's cover as a shove
     does. Bosses, and anything underground or in the air, stand. ]]
--[[
	An extra shove away from `fromPosition`, `studs` far, held still for
	`stagger` seconds: Guard Break's slam and Bull Rush's charge throw an
	enemy further than a blow's own knockback does.

	The same velocity-and-slide the blow uses (`Balance.Knockback`), not a
	teleport, so it reads as a push; and it *replaces* rather than adds to
	whatever push is already running, because a slam that lands with a
	volley should throw its own distance and not twice it. Bosses stand:
	they are terrain, as they are for every other push.
]]
function EnemyManager.shove(model: Model, fromPosition: Vector3, studs: number, stagger: number)
	local enemy = enemies[model]
	if not enemy or enemy.boss or enemy.submerged or studs <= 0 then
		return
	end
	local offset = enemy.position - fromPosition
	offset = Vector3.new(offset.X, 0, offset.Z)
	if offset.Magnitude <= 1e-3 then
		return
	end
	local rate = KNOCKBACK_SETTLE / Balance.Knockback.slideTime
	enemy.knockbackVelocity = offset.Unit * studs * rate
	enemy.staggerUntil = math.max(enemy.staggerUntil, os.clock() + stagger)
end

function EnemyManager.pull(model: Model, toward: Vector3, studs: number, stopAt: number)
	local enemy = enemies[model]
	if not enemy or enemy.boss or enemy.submerged or not positions[model] then
		return
	end
	local offset = Vector3.new(toward.X - enemy.position.X, 0, toward.Z - enemy.position.Z)
	local away = offset.Magnitude
	if away <= stopAt then
		return
	end
	local step = math.min(studs, away - stopAt)
	enemy.position =
		Arena.resolveBox(enemy.position + offset.Unit * step, footprint(enemy.config, enemy.yaw))
	positions[model] = enemy.position
	placeHitbox(enemy)
end

--[[
	A boss in the air (a Royal Bounce) is out of reach of everything on the
	floor, and nothing should try: off the target list and out of the sweep,
	as a dive is, but still drawn.
]]
local function setAirborne(enemy: Enemy, state: BossState, airborne: boolean)
	if state.airborne == airborne then
		return
	end
	state.airborne = airborne
	enemy.hitbox.CanQuery = not airborne
	enemy.model:SetAttribute("Targetable", not airborne)
	if airborne then
		positions[enemy.model] = nil
	else
		positions[enemy.model] = enemy.position
	end
end

--[[ Tells a player's client to push its character `distance` studs along
     `direction`. The client moves it, as it does a dash. ]]
local function shove(session: RunSession.Session, direction: Vector3, distance: number)
	local along = Vector3.new(direction.X, 0, direction.Z)
	--[[ Colossus: nothing moves him. ]]
	if along.Magnitude < 1e-3 or distance <= 0 or session.melee.colossus > 0 then
		return
	end
	--[[ On Snowbud's packed snow nothing moves them either. ]]
	if RunSession.footed(session) then
		return
	end
	playerShoved:FireClient(session.player, along.Unit, distance)
	-- on the Windswept Cliffs a push can carry them over an edge
	CliffFalls.pushed(session, along.Unit, distance)
end

--[[ The same push, for the Hollow Fisherman's hook (`Combat/ProjectileSystem`,
     `EnemyShot.reel`): a reeled player is shoved back along the line the
     hook flew, so the client walks them and cover stops them. It lives here
     because this is where the shove remote does, and ProjectileSystem
     already requires this module. ]]
function EnemyManager.shovePlayer(session: RunSession.Session, direction: Vector3, distance: number)
	shove(session, direction, distance)
end

--[[ Damage that reports whether it landed: a dodge (Agility) or a shield
     takes nothing, and a lash that took nothing grabs nobody. ]]
local function hurt(session: RunSession.Session, amount: number): boolean
	local before = session.health
	RunSession.applyDamage(session, amount)
	return session.health < before or not session.alive
end

--[[ Studs a player's body reaches out from its centre, for a lunge's touch. ]]
local PLAYER_REACH = 1

--[[ Whether `point` is inside a cone from `at` along `direction`, `reach`
     long and `angle` degrees across in all. ]]
local function inCone(
	point: Vector3,
	at: Vector3,
	direction: Vector3,
	reach: number,
	angle: number
): boolean
	local offset = Vector3.new(point.X - at.X, 0, point.Z - at.Z)
	local distance = offset.Magnitude
	if distance > reach then
		return false
	end
	if distance < 1.5 then
		return true
	end
	return offset.Unit:Dot(direction) >= math.cos(math.rad(angle / 2))
end

--[[ Resolves what a boss's move did this step: draws its warnings, and
     hits, shoves, grabs and releases players. ]]
local function resolveBossEvent(
	state: BossState,
	boss: Balance.EnemyBoss,
	e: BossMoves.Event,
	now: number,
	clamp: (Vector3) -> Vector3
)
	local scale = difficulty().damage

	if e.kind == "SlamTell" then
		enemyTelegraph:FireAllClients(e.at, Vector3.zAxis, e.duration, "Slam", e.radius)
	elseif e.kind == "WheelTell" or e.kind == "WheelSpin" or e.kind == "WheelBreak" then
		--[[ Web Walker: the web's radius goes as the reach, its arms'
		     length as the width (`Fx/BroodWheelFx`). ]]
		enemyTelegraph:FireAllClients(e.at, e.direction, e.duration, e.kind, e.radius, e.length)
	elseif e.kind == "Slam" then
		--[[ The landing: its flash, debris and dust on the circle, and the
		     shockwave out from its edge (`radius`) to `shockRadius`. ]]
		enemyTelegraph:FireAllClients(
			e.at,
			Vector3.zAxis,
			Balance.Telegraph.shockDuration,
			"SlamImpact",
			boss.bounce.shockRadius,
			e.radius
		)
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			local away = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
			if away.Magnitude <= e.radius then
				hurt(session, boss.bounce.damage * scale)
				shove(
					session,
					if away.Magnitude > 0.1 then away else Vector3.zAxis,
					boss.bounce.shove
				)
			end
		end
	elseif e.kind == "LaneAim" or e.kind == "Lane" then
		enemyTelegraph:FireAllClients(e.at, e.direction, e.duration, e.kind, e.length, e.width)
		--[[ Her lash is a web: the strand flies down the lane as it strikes. ]]
		if boss.web and e.kind == "Lane" then
			enemyTelegraph:FireAllClients(
				e.at,
				e.direction,
				e.duration,
				"WebLane",
				e.length,
				e.width
			)
		end
	elseif e.kind == "Splat" then
		enemyTelegraph:FireAllClients(
			e.at,
			e.direction,
			boss.lash.hold,
			if boss.web then "WebSplat" else "Splat",
			e.radius
		)
	elseif e.kind == "BumpShock" then
		enemyTelegraph:FireAllClients(
			e.at,
			e.direction,
			Balance.Telegraph.shockDuration,
			"BumpShock",
			e.radius
		)
	elseif e.kind == "Shake" then
		enemyTelegraph:FireAllClients(Vector3.zero, Vector3.zAxis, e.duration, "Shake", e.radius)
	elseif e.kind == "Goo" and not boss.web then
		enemyTelegraph:FireAllClients(
			e.at,
			e.direction,
			Balance.Telegraph.gooDuration,
			"Goo",
			Balance.Telegraph.gooDroplets
		)
	elseif e.kind == "LaneHit" then
		local side = Vector3.new(-e.direction.Z, 0, e.direction.X)
		local held: Vector3? = nil
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			local offset = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
			local along = offset:Dot(e.direction)
			local across = offset:Dot(side)
			if along <= 0 or along >= e.length + 1 or math.abs(across) >= e.width / 2 + 1 then
				continue
			end
			local landed = hurt(session, boss.lash.damage * scale)
			if landed and not held and session.alive then
				--[[ The first one caught is held, long enough for the pull
				     and the bump; the bump lets go sooner. ]]
				held = root.Position
				state.holding = session.player
				playerGrabbed:FireClient(session.player, boss.lash.pull + boss.lash.bump + 0.1)
				--[[ Everyone sees the grab: a flash where the fist closed. ]]
				enemyTelegraph:FireAllClients(
					root.Position,
					e.direction,
					Balance.Telegraph.grabDuration,
					"Grab",
					Balance.Telegraph.grabSize
				)
			elseif landed then
				shove(session, side * (if across >= 0 then 1 else -1), boss.lash.shove)
			end
		end
		local move = state.move
		if held and move then
			BossMoves.grab(move, boss, now, held, clamp)
		end
	elseif e.kind == "Glob" then
		--[[ From her mouth, high, to the spot; `direction` carries the
		     whole throw for the client (`Fx/GulpFx`). ]]
		local move = state.move
		local mouth = if move then BossMoves.mouth(move) else e.at
		local from = mouth + Vector3.new(0, 4, 0)
		enemyTelegraph:FireAllClients(from, e.at - from, e.duration, "GulpGlob", 1.4)
	elseif e.kind == "GlobLand" then
		local spit = boss.spit :: Balance.BossSpit
		table.insert(clouds, {
			at = e.at,
			radius = spit.cloudRadius,
			damage = spit.cloudDamage * scale,
			every = spit.cloudEvery,
			nextAt = now + spit.cloudEvery,
			endsAt = now + spit.cloudLinger,
		})
		enemyTelegraph:FireAllClients(
			e.at,
			Vector3.zAxis,
			spit.cloudLinger,
			"SporeCloud",
			spit.cloudRadius
		)
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			local away = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
			if away.Magnitude <= e.radius then
				hurt(session, spit.damage * scale)
			end
		end
	elseif e.kind == "Trail" then
		local belly = boss.slide :: Balance.BossSlide
		table.insert(strips, {
			from = e.at,
			direction = e.direction,
			length = e.length,
			width = e.width,
			startAt = now,
			speed = belly.speed,
			damage = belly.trailDamage * scale,
			every = belly.trailEvery,
			nextAt = now + belly.trailEvery,
			endsAt = now + e.duration + belly.trailLinger,
		})
		table.clear(state.slideHit)
		enemyTelegraph:FireAllClients(
			e.at,
			e.direction,
			e.duration + belly.trailLinger,
			"SlimeTrail",
			e.length,
			e.width
		)
	elseif e.kind == "SlideEnd" then
		enemyTelegraph:FireAllClients(
			e.at,
			Vector3.zAxis,
			Balance.Telegraph.shockDuration,
			"BumpShock",
			6
		)
	elseif e.kind == "ConeTell" then
		enemyTelegraph:FireAllClients(e.at, e.direction, e.duration, "GulpCone", e.length, e.width)
	elseif e.kind == "Inhale" then
		local gulp = boss.gulp :: Balance.BossGulp
		local move = state.move
		local mouth = if move then BossMoves.mouth(move) else e.at
		state.dragging = true
		playerDragged:FireAllClients(
			mouth,
			e.direction,
			gulp.reach,
			gulp.halfAngle,
			gulp.pull,
			e.duration
		)
		enemyTelegraph:FireAllClients(
			mouth,
			e.direction,
			e.duration,
			"GulpInhale",
			e.length,
			e.width
		)
	elseif e.kind == "InhaleEnd" then
		if state.dragging then
			state.dragging = false
			playerDragged:FireAllClients(Vector3.zero, Vector3.zAxis, 0, 0, 0, 0)
		end
	elseif e.kind == "Bump" then
		local player = state.holding
		state.holding = nil
		if player then
			playerGrabbed:FireClient(player, 0)
			local session = RunSession.get(player)
			if session and session.alive then
				hurt(session, boss.lash.bumpDamage * scale)
				shove(session, e.direction, boss.lash.bumpShove)
			end
		end
	elseif e.kind == "TollTell" or e.kind == "TollRing" or e.kind == "EchoTell" then
		--[[ The Old Tollcrab's (`Fx/TollFx`): a ring's reach and its gap's
		     width in degrees, or a mark's radius. ]]
		enemyTelegraph:FireAllClients(e.at, e.direction, e.duration, e.kind, e.radius, e.width)
	elseif e.kind == "GustTell" or e.kind == "SwipeTell" or e.kind == "BoltTell" then
		--[[ The Tempest Roc's warnings (`RocMoves`, `Fx/TelegraphRenderer`):
		     a cone's reach and full angle, or a bolt's ring. ]]
		enemyTelegraph:FireAllClients(
			e.at,
			e.direction,
			e.duration,
			e.kind,
			e.length + e.radius,
			e.width
		)
	elseif e.kind == "Gust" then
		--[[ Wing Gust: everyone in the cone is blown straight away from
		     him. No damage: on the cliffs the edge does that. ]]
		enemyTelegraph:FireAllClients(e.at, e.direction, e.duration, "GustBlow", e.length, e.width)
		for _, session in RunSession.all() do
			local root = session.root
			if
				root
				and session.alive
				and inCone(root.Position, e.at, e.direction, e.length + PLAYER_REACH, e.width)
			then
				local away = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
				shove(session, if away.Magnitude > 0.1 then away else e.direction, e.radius)
			end
		end
	elseif e.kind == "Swipe" then
		local swipe = (boss.roc :: Balance.BossRoc).swipe
		enemyTelegraph:FireAllClients(e.at, e.direction, 0.3, "SwipeHit", e.length, e.width)
		for _, session in RunSession.all() do
			local root = session.root
			if
				root
				and session.alive
				and inCone(root.Position, e.at, e.direction, e.length + PLAYER_REACH, e.width)
			then
				local away = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
				hurt(session, swipe.damage * scale)
				shove(session, if away.Magnitude > 0.1 then away else e.direction, swipe.shove)
			end
		end
	elseif e.kind == "Bolt" then
		local storm = (boss.roc :: Balance.BossRoc).storm
		enemyTelegraph:FireAllClients(
			e.at,
			Vector3.zAxis,
			Balance.Telegraph.shockDuration,
			"Bolt",
			e.radius
		)
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			local away = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
			if away.Magnitude <= e.radius + PLAYER_REACH then
				hurt(session, storm.damage * scale)
			end
		end
	elseif e.kind == "Scream" then
		enemyTelegraph:FireAllClients(e.at, Vector3.zAxis, 0.6, "Shake", 0.6)
	elseif e.kind == "RollBall" then
		--[[ Rimeheart's snowball (`RimeMoves`, `Fx/IceFx`): `direction`
		     carries the whole lane, `reach` its width leaving his hands
		     and `width` its width at the lane's end. ]]
		enemyTelegraph:FireAllClients(
			e.at,
			e.direction * e.length,
			e.duration,
			"RollBall",
			e.width,
			e.radius
		)
	elseif e.kind == "RollBurst" then
		enemyTelegraph:FireAllClients(e.at, Vector3.zAxis, 0.4, "SnowBurst", e.radius * 2)
	elseif e.kind == "Ice" then
		--[[ The lane his snowball rolled, left as ice. ]]
		IcePatches.add(e.at, e.radius, e.duration)
		enemyTelegraph:FireAllClients(e.at, Vector3.zAxis, e.duration, "IceTrail", e.radius)
	elseif e.kind == "Pound" then
		local pound = (boss.rime :: Balance.BossRime).pound
		IcePatches.add(e.at, e.radius, e.duration)
		enemyTelegraph:FireAllClients(e.at, Vector3.zAxis, e.duration, "IceRing", e.radius)
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			local away = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
			if away.Magnitude <= e.radius + PLAYER_REACH then
				hurt(session, pound.damage * scale)
			end
		end
	elseif e.kind == "Fist" then
		local fist = (boss.rime :: Balance.BossRime).fist
		enemyTelegraph:FireAllClients(e.at, e.direction, 0.3, "SwipeHit", e.length, e.width)
		for _, session in RunSession.all() do
			local root = session.root
			if
				root
				and session.alive
				and inCone(root.Position, e.at, e.direction, e.length + PLAYER_REACH, e.width)
			then
				local away = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
				if hurt(session, fist.damage * scale) and session.alive then
					RunSession.chill(session, fist.chill)
				end
				shove(session, if away.Magnitude > 0.1 then away else e.direction, fist.shove)
			end
		end
	elseif e.kind == "IcicleTell" then
		enemyTelegraph:FireAllClients(e.at, Vector3.zAxis, e.duration, "IcicleTell", e.radius)
	elseif e.kind == "Icicle" then
		local icefall = (boss.rime :: Balance.BossRime).icefall
		enemyTelegraph:FireAllClients(
			e.at,
			Vector3.zAxis,
			Balance.Telegraph.shockDuration,
			"Icicle",
			e.radius
		)
		--[[ One of the ring's stays standing as a pillar, unless somebody
		     is where it would stand: nobody is walled into the ice. ]]
		local clear = e.duration > 0
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			local away = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
			if away.Magnitude <= e.radius + PLAYER_REACH then
				hurt(session, icefall.damage * scale)
			end
			if away.Magnitude <= e.width / 2 + PLAYER_REACH + 1 then
				clear = false
			end
		end
		for _, other in enemies do
			local away = Vector3.new(other.position.X - e.at.X, 0, other.position.Z - e.at.Z)
			local body = math.max(other.config.hitboxSize.X, other.config.hitboxSize.Z) / 2
			if away.Magnitude <= body + e.width / 2 + 0.5 then
				clear = false
			end
		end
		if clear then
			local handle = Arena.addCover(
				Vector2.new(e.at.X, e.at.Z),
				Vector3.new(e.width, PILLAR_HEIGHT, e.width),
				PILLAR_ICE,
				PILLAR_SNOW
			)
			if handle then
				table.insert(pillars, {
					handle = handle,
					at = Vector3.new(e.at.X, 0, e.at.Z),
					half = e.width / 2,
					meltsAt = now + e.duration,
				})
			end
		end
	elseif e.kind == "EchoStrike" then
		local echo = boss.echo :: Balance.BossEcho
		enemyTelegraph:FireAllClients(
			e.at,
			Vector3.zAxis,
			Balance.Telegraph.shockDuration,
			"EchoStrike",
			e.radius
		)
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			local away = Vector3.new(root.Position.X - e.at.X, 0, root.Position.Z - e.at.Z)
			if away.Magnitude <= e.radius + PLAYER_REACH then
				hurt(session, echo.damage * scale)
				shove(session, if away.Magnitude > 0.1 then away else Vector3.zAxis, echo.shove)
			end
		end
	end
end

--[[
	Tells the clients which clip a boss's body is playing (`Fx/ModelAnimator`):
	its name, the server time it began (`ModelClipAt`), and the seconds it
	is to last (`ModelClipSpan`, which fits its pace to the phases), set
	only when the clip changes. Nothing for a body the server poses.
]]
local function showClip(
	enemy: Enemy,
	state: BossState,
	clip: string,
	clipAt: number,
	now: number,
	span: number
)
	if state.clip == nil or (clip == state.clip and clipAt == state.clipAt) then
		return
	end
	state.clip = clip
	state.clipAt = clipAt
	local model = enemy.model
	model:SetAttribute("ModelClipAt", Workspace:GetServerTimeNow() - (now - clipAt))
	model:SetAttribute("ModelClipSpan", if span > 0 then span else nil)
	model:SetAttribute("ModelClip", if clip ~= "" then clip else nil)
end

--[[ A spinning web's turn to touch the players (`BossMoves.wheelHit`):
     each one it touches is hurt, at most every `hitEvery`, and pushed out
     from under the web or on round with the arm that swept them. ]]
local function sweepWheel(
	state: BossState,
	boss: Balance.EnemyBoss,
	move: BossMoves.Move,
	now: number
)
	local s = boss.spin
	if not s then
		return
	end
	for _, session in RunSession.all() do
		local root = session.root
		if not root or not session.alive then
			continue
		end
		local touched = BossMoves.wheelHit(move, boss, now, root.Position, PLAYER_REACH)
		if not touched or now < (state.wheelHitAt[session.player] or 0) then
			continue
		end
		state.wheelHitAt[session.player] = now + s.hitEvery
		hurt(session, s.damage * difficulty().damage)
		local push = if touched == "web"
			then Vector3.new(root.Position.X - move.feet.X, 0, root.Position.Z - move.feet.Z)
			else WebWheel.sweep(move.feet, root.Position)
		shove(session, if push.Magnitude > 0.1 then push else Vector3.zAxis, s.shove)
	end
end

--[[ The Old Tollcrab's rolling rings and scuttling body touching the
     players (`TollcrabMoves.touch`): each is hit once by each. ]]
local function sweepCrab(boss: Balance.EnemyBoss, move: BossMoves.Move, now: number)
	for _, session in RunSession.all() do
		local root = session.root
		if not root or not session.alive then
			continue
		end
		local damage, push, distance =
			TollcrabMoves.touch(move, boss, now, session.player, root.Position, PLAYER_REACH)
		if damage then
			hurt(session, damage * difficulty().damage)
			shove(session, push, distance)
		end
	end
end

--[[ The Tempest Roc's dive crossing the players (`RocMoves.touch`): each is
     hit once a dive and thrown out of the lane. ]]
local function sweepRoc(boss: Balance.EnemyBoss, move: BossMoves.Move, now: number)
	for _, session in RunSession.all() do
		local root = session.root
		if not root or not session.alive then
			continue
		end
		local damage, push, distance =
			RocMoves.touch(move, boss, now, session.player, root.Position, PLAYER_REACH)
		if damage then
			hurt(session, damage * difficulty().damage)
			shove(session, push, distance)
		end
	end
end

--[[ A pillar comes down: melted, or smashed (its burst is drawn). ]]
local function dropPillar(index: number, smashed: boolean)
	local pillar = pillars[index]
	table.remove(pillars, index)
	Arena.removeCover(pillar.handle)
	if smashed then
		enemyTelegraph:FireAllClients(pillar.at, Vector3.zAxis, 0.4, "SnowBurst", pillar.half * 3)
	end
end

--[[ The pillars that have stood their time melt, whether or not he is
     still alive to see it. ]]
local function stepPillars(now: number)
	for index = #pillars, 1, -1 do
		if now >= pillars[index].meltsAt then
			dropPillar(index, false)
		end
	end
end

--[[ Rimeheart's snowball rolling over the players (`RimeMoves.touch`): each
     is hit once a roll and thrown out of the lane. Any pillar it reaches it
     smashes. ]]
local function sweepRime(boss: Balance.EnemyBoss, move: BossMoves.Move, now: number)
	for _, session in RunSession.all() do
		local root = session.root
		if not root or not session.alive then
			continue
		end
		local damage, push, distance =
			RimeMoves.touch(move, boss, now, session.player, root.Position, PLAYER_REACH)
		if damage then
			hurt(session, damage * difficulty().damage)
			shove(session, push, distance)
		end
	end
	local ball, radius = RimeMoves.ball(move, boss, now)
	if ball then
		for index = #pillars, 1, -1 do
			local pillar = pillars[index]
			if (pillar.at - ball).Magnitude <= radius + pillar.half then
				dropPillar(index, true)
			end
		end
	end
end

--[[
	A boss's turn: rest, then the next move in its loop (`BossMoves.loopOf`),
	played to its end. It does not walk; every step it takes is part of a
	move.
]]
local function stepBoss(enemy: Enemy, state: BossState, now: number)
	local config = enemy.config
	local boss = config.boss :: Balance.EnemyBoss
	local half = config.hitboxSize.Y / 2
	local radius = math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2

	--[[ Inside the room and clear of cover: where a slam may land or a
	     pull may end. ]]
	local function clamp(point: Vector3): Vector3
		local resolved = Arena.resolve(Vector3.new(point.X, half, point.Z), radius)
		return Vector3.new(resolved.X, 0, resolved.Z)
	end

	if state.restUntil == 0 then
		state.restUntil = now + boss.opening
	end
	--[[ Seconds since its last step, for a chase; capped, so a hitch or
	     the first step never jumps it across the room. ]]
	local dt = math.clamp(now - state.steppedAt, 0, 0.1)
	state.steppedAt = now

	local feet = Vector3.new(enemy.position.X, 0, enemy.position.Z)
	local targetRoot = nearestAlivePlayerRoot(feet)
	local move = state.move

	--[[ Caged (the Thorn Princess's Briar Cage, `Config/PetCombat` `root`
	     with a `boss` above 0): it stands. A boss's moves are timelines —
	     the slam's own steps are what carry it across the room — so a cage
	     cannot stop one halfway without leaving it somewhere its move never
	     meant to put it. What it does instead is hold the boss between
	     moves: no chase, and no next move started while the cage is up.
	     That makes the cage a window to shoot in rather than a stun lock,
	     and it is why the hold is short. ]]
	local caged = move == nil and RootHold.held(enemy.rootedUntil, now)

	--[[ Her notches (`EnemyBoss.notches`): each one fallen through is owed
	     a roar, given between moves, the pause that says the rules just
	     changed. The flood's notch raises the flood as she roars. ]]
	local notches = boss.notches
	if notches then
		local passed = BossThresholds.reached(notches, enemy.health, enemy.maxHealth)
		if passed > state.notchesPassed then
			state.roarsOwed += passed - state.notchesPassed
			state.notchesPassed = passed
		end
	end
	if not move and state.roarUntil == 0 and state.roarsOwed > 0 then
		state.roarsOwed -= 1
		local roar = boss.roar or 1.5
		state.roarAt = now
		state.roarUntil = now + roar
		state.restUntil = math.max(state.restUntil, now + roar + 0.4)
		enemyTelegraph:FireAllClients(Vector3.zero, Vector3.zAxis, 0.6, "Shake", 0.7)
		local rising = boss.flood
		if rising and not flood and enemy.health <= enemy.maxHealth * rising.atFraction then
			flood = {
				owner = enemy.model,
				inset = rising.inset,
				startAt = now,
				rise = rising.rise,
				damage = rising.damage * difficulty().damage,
				every = rising.every,
				nextAt = now + rising.every,
			}
			local floor = Arena.halfSize()
			--[[ The floor's half size and the inset, packed into the
			     channel (`Fx/GulpFx`); `reach` is how long it rises. ]]
			enemyTelegraph:FireAllClients(
				Vector3.new(floor.X, 0, floor.Y),
				Vector3.new(rising.inset.X, 0, rising.inset.Y),
				3600,
				"BogFlood",
				rising.rise
			)
		end
	end
	if state.roarUntil > 0 then
		if now < state.roarUntil then
			local roar = state.roarUntil - state.roarAt
			local t = math.clamp((now - state.roarAt) / roar, 0, 1)
			BossBody.pose(state.body, BossMoves.roar(boss, feet, enemy.yaw or 0, t))
			return
		end
		state.roarUntil = 0
	end

	if not move then
		local summon = boss.summon
		--[[ A health-driven clutch (`BossSummon.atFractions`) comes due
		     between moves: the threshold was crossed mid-slam and the debt
		     waited in `summonOwed` until he was standing (`bankThresholds`). ]]
		if summon and not state.summonAt and state.summonOwed > 0 then
			state.summonAt = now + summon.windup
			state.restUntil = math.max(state.restUntil, now + summon.windup + 0.5)
		end
		--[[ A clutch on its way: the summon clip, then the bodies drop
		     round it. `summonOwed` clutches at once for a blow that crossed
		     more than one threshold; one for a move-count summon, which
		     banks nothing. ]]
		local summonAt = state.summonAt
		if summon and summonAt then
			BossBody.pose(state.body, BossMoves.idle(feet, enemy.yaw or 0, now))
			showClip(enemy, state, summon.clip, summonAt - summon.windup, now, summon.windup)
			if now >= summonAt then
				state.summonAt = nil
				local clutches = math.max(state.summonOwed, 1)
				state.summonOwed = 0
				local total = summon.count * clutches
				for i = 1, total do
					local angle = (i / total + 0.125) * math.pi * 2
					local reach = math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2 + 2
					local spot =
						clamp(feet + Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach)
					EnemyManager.spawn(summon.into, 0, spot)
				end
			end
			return
		end
		if caged or now < state.restUntil or not targetRoot then
			--[[ A boss that chases runs at the player through its rests, but
			     not out of a cage. ]]
			local chase = boss.chase
			if chase and targetRoot and not caged then
				local to, moving = BossMoves.chase(feet, targetRoot.Position, chase, dt, clamp)
				if moving then
					local heading = to - feet
					local yaw = math.atan2(-heading.X, -heading.Z)
					enemy.yaw = yaw
					enemy.position = to + Vector3.new(0, half, 0)
					positions[enemy.model] = enemy.position
					placeHitbox(enemy)
					BossBody.pose(state.body, BossMoves.idle(to, yaw, now))
					local running = if state.clip == chase.clip then state.clipAt else now
					showClip(enemy, state, chase.clip, running, now, 0)
					return
				end
			end
			BossBody.pose(state.body, BossMoves.idle(feet, enemy.yaw or 0, now))
			local idle = if boss.clips then boss.clips.idle else ""
			showClip(enemy, state, idle, if state.clip == idle then state.clipAt else now, now, 0)
			return
		end
		local loop = BossMoves.loopOf(boss)
		local kind: BossMoves.Kind = loop[(state.next - 1) % #loop + 1]
		--[[ Big Gulp waits until her health is below its fraction. ]]
		local gulp = boss.gulp
		if kind == "Gulp" and gulp and enemy.health > enemy.maxHealth * gulp.fromFraction then
			state.next = state.next % #loop + 1
			kind = loop[(state.next - 1) % #loop + 1]
		end
		--[[ The Tempest Roc's Storm waits until he is enraged. ]]
		local enrageAt = boss.enrageAt
		local enraged = enrageAt ~= nil and enemy.health <= enemy.maxHealth * enrageAt
		if kind == "Storm" and not enraged then
			state.next = state.next % #loop + 1
			kind = loop[(state.next - 1) % #loop + 1]
		end
		--[[ Rimeheart's Icefall waits until he is enraged, and his Ice Fist
		     for somebody within its reach: either gives way to the move
		     after it. ]]
		local rime = boss.rime
		if rime then
			local away = if targetRoot
				then Vector3.new(targetRoot.Position.X - feet.X, 0, targetRoot.Position.Z - feet.Z).Magnitude
				else math.huge
			for _ = 1, #loop do
				local skip = (kind == "Icefall" and not enraged)
					or (kind == "Fist" and away > rime.fist.reach + 2)
				if not skip then
					break
				end
				state.next = state.next % #loop + 1
				kind = loop[(state.next - 1) % #loop + 1]
			end
		end
		if RimeMoves.owns(kind) then
			move = RimeMoves.start(kind, now, feet, enemy.yaw or 0, enraged)
		elseif RocMoves.owns(kind) then
			move = RocMoves.start(kind, now, feet, enemy.yaw or 0, enraged)
		elseif TollcrabMoves.owns(kind) then
			--[[ Enraged from `enrageAt` of his health down (docs/BOSSES.md
			     §3: the Drowned Rise). ]]
			move = TollcrabMoves.start(kind, now, feet, enemy.yaw or 0, enraged)
		else
			move = BossMoves.start(kind, now, feet, enemy.yaw or 0)
		end
		state.move = move
	end
	assert(move, "a boss move")

	local target = if targetRoot then targetRoot.Position else feet
	local function over(point: Vector3): Vector3
		local resolved = Arena.resolveOverLow(Vector3.new(point.X, half, point.Z), radius)
		return Vector3.new(resolved.X, 0, resolved.Z)
	end
	local crab = TollcrabMoves.owns(move.kind)
	local roc = RocMoves.owns(move.kind)
	local rimeMove = RimeMoves.owns(move.kind)
	local pose: BossMoves.Pose, events: { BossMoves.Event }, done: boolean
	if rimeMove then
		--[[ His snowball's lane runs to the room's walls, through any
		     cover: it smashes what stands in it. ]]
		local function walls(point: Vector3): Vector3
			local kept = Arena.clampToWalls(Vector3.new(point.X, half, point.Z), 1)
			return Vector3.new(kept.X, 0, kept.Z)
		end
		pose, events, done = RimeMoves.step(move, boss, now, target, walls)
	elseif roc then
		pose, events, done = RocMoves.step(move, boss, now, target, clamp)
	elseif crab then
		pose, events, done = TollcrabMoves.step(move, boss, now, target, clamp)
	else
		pose, events, done = BossMoves.step(move, boss, now, target, clamp, over)
	end

	enemy.position = pose.feet + Vector3.new(0, half + pose.lift, 0)
	enemy.yaw = pose.yaw
	setAirborne(enemy, state, pose.airborne)
	if not state.airborne then
		positions[enemy.model] = enemy.position
	end
	placeHitbox(enemy)
	BossBody.pose(state.body, pose)

	for _, e in events do
		resolveBossEvent(state, boss, e, now, clamp)
	end
	if move.kind == "Spin" then
		sweepWheel(state, boss, move, now)
	elseif crab then
		sweepCrab(boss, move, now)
	elseif roc then
		sweepRoc(boss, move, now)
	elseif rimeMove then
		sweepRime(boss, move, now)
	end
	--[[ His heart, open while his icicles fall: hits do more, and the
	     client lights it (`HeartOpen`). ]]
	local open = if rimeMove and not done then RimeMoves.open(move, boss) else 1
	if open ~= state.open then
		state.open = open
		enemy.model:SetAttribute("HeartOpen", if open ~= 1 then true else nil)
	end
	--[[ Belly Slide: her body hurts whoever it touches on the way, once a
	     slide, and shoves them out to the side. ]]
	local belly = boss.slide
	if belly and BossMoves.sliding(move) then
		local side = Vector3.new(-move.direction.Z, 0, move.direction.X)
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive or state.slideHit[session.player] then
				continue
			end
			local away =
				Vector3.new(root.Position.X - pose.feet.X, 0, root.Position.Z - pose.feet.Z)
			if away.Magnitude <= radius + PLAYER_REACH then
				state.slideHit[session.player] = true
				hurt(session, belly.damage * difficulty().damage)
				shove(session, side * (if away:Dot(side) >= 0 then 1 else -1), belly.shove)
			end
		end
	end
	--[[ Big Gulp: whoever the drag brings to her mouth is swallowed, hurt
	     and spat back out across the room, and the inhale ends. ]]
	local gulp = boss.gulp
	if gulp and BossMoves.inhaling(move) then
		local mouth = BossMoves.mouth(move)
		local swallowed = false
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			local away = Vector3.new(root.Position.X - mouth.X, 0, root.Position.Z - mouth.Z)
			if away.Magnitude <= gulp.mouth then
				swallowed = true
				hurt(session, gulp.damage * difficulty().damage)
				shove(session, move.direction, gulp.spit)
				enemyTelegraph:FireAllClients(
					root.Position,
					move.direction,
					Balance.Telegraph.grabDuration,
					"Grab",
					Balance.Telegraph.grabSize
				)
			end
		end
		if swallowed then
			BossMoves.swallow(move, now)
			if state.dragging then
				state.dragging = false
				playerDragged:FireAllClients(Vector3.zero, Vector3.zAxis, 0, 0, 0, 0)
			end
			enemyTelegraph:FireAllClients(Vector3.zero, Vector3.zAxis, 0.3, "Shake", 0.5)
		end
	end

	--[[ After the events: a grab switches the clip to the pull. ]]
	local clip, clipAt, span
	if roc then
		clip, clipAt, span = RocMoves.clip(move)
	elseif rimeMove then
		clip, clipAt, span = RimeMoves.clip(move)
	else
		clip, clipAt, span = BossMoves.clip(move, boss)
	end
	showClip(enemy, state, clip, clipAt, now, span)
	if state.clip and move.kind == "Lash" and move.length > 0 then
		local stretch = BossMoves.chainScale(move.length, boss.lash)
		enemy.model:SetAttribute("ModelClipStretch", Vector3.new(1, 1, stretch))
	end

	if done then
		state.move = nil
		-- a later area's boss rests longer between moves (`areaPace`)
		state.restUntil = now + BossMoves.restAfter(move.kind, boss) / areaPace()
		state.next = state.next % #BossMoves.loopOf(boss) + 1
		state.moves += 1
		local summon = boss.summon
		local every = summon and summon.every
		if summon and every and state.moves % every == 0 then
			state.summonAt = now + summon.windup
			state.restUntil = math.max(state.restUntil, now + summon.windup + 0.5)
		end
	end
end

--[[
	A lunging enemy's turn (`EnemyConfig.lunges`). Returns whether the lunge
	took the turn, so walking and the plain attack wait.

	Off cooldown, with the target inside one lunge's range and nothing in
	the way, it winds up where it stands: aim locked, the tell shown (a line
	as long as the lunge for `Line`, the recolour for `Flash`). Then it bolts
	down that line, striking each player it touches once, and stops at the
	end of its distance or against cover. The line it showed is the line it
	takes, so stepping off it works.
]]
--[[
	A flyer's dive (`EnemyLunge.spot`), once its wind-up over the marked
	ring is done: straight to the mark at the lunge's speed, over any cover,
	touching nobody on the way; landing, it hits everyone inside the ring
	and, if the lunge says so, throws its archetype's shot from there (the
	Storm Roc's feathers). Its model's `Charge` clip is the swoop down.
]]
--[[ A marked `spot` lands (a dive arriving, a snowball coming down, a
     stomp): everyone inside the ring is hit, and it leaves what the lunge
     says it leaves -- a chill on whoever it hit, ice on the floor, its
     archetype's shot thrown out from where it stands. ]]
local function landSpot(
	enemy: Enemy,
	lunge: Balance.EnemyLunge,
	spot: Vector3,
	targetRoot: BasePart,
	now: number
)
	local config = enemy.config
	local reach = (lunge.spot or 0) + PLAYER_REACH
	for _, session in RunSession.all() do
		local root = session.root
		if not root or not session.alive then
			continue
		end
		local away = Vector3.new(root.Position.X - spot.X, 0, root.Position.Z - spot.Z)
		if away.Magnitude <= reach then
			local landed =
				hurt(session, config.attackDamage * lunge.damageScale * difficulty().damage)
			if landed and lunge.chill and session.alive then
				RunSession.chill(session, lunge.chill)
			end
		end
	end
	if lunge.ice then
		IcePatches.add(spot, lunge.spot or 0, lunge.ice)
		-- the ice it leaves, and the crack of it landing (`Fx/IceFx`)
		enemyTelegraph:FireAllClients(spot, Vector3.zAxis, lunge.ice, "IceRing", lunge.spot or 0)
	elseif lunge.lob then
		-- what it was lands: snow, a splat of slime, or the bell's echo
		local burst = if lunge.look == "Glob"
			then "GlobBurst"
			elseif lunge.look == "Echo" then "EchoStrike"
			else "SnowBurst"
		enemyTelegraph:FireAllClients(spot, Vector3.zAxis, 0.4, burst, lunge.spot or 0)
	end
	if lunge.puddle then
		addCloud(config, lunge.puddle, spot, "PoisonPuddle")
	end
	enemy.model:SetAttribute("AttackAt", now)
	if lunge.volley and config.shot then
		enemy.volleyDirection = nil
		queueVolley(enemy, targetRoot, config.shot)
	end
	enemy.lungeIndex = nil
	enemy.lungeSpot = nil
	enemy.lungeLandsAt = nil
	enemy.lungeMoving = false
	enemy.lastAttackAt = now
end

local function stepDive(
	enemy: Enemy,
	lunge: Balance.EnemyLunge,
	spot: Vector3,
	targetRoot: BasePart,
	deltaTime: number,
	now: number
): boolean
	local config = enemy.config
	--[[ Thrown, not flown to (`EnemyLunge.lob`): it stands where it is
	     while the snowball is in the air, and the mark is hit as it lands. ]]
	if lunge.lob then
		local landsAt: number = enemy.lungeLandsAt or now + lunge.lob
		if not enemy.lungeLandsAt then
			enemy.lungeLandsAt = landsAt
			-- the snowball's arc, from over its head to the mark (`Fx/IceFx`);
			-- a glob of slime flies the same arc; an echo flies nothing
			local from = enemy.position + Vector3.new(0, config.hitboxSize.Y, 0)
			if lunge.look ~= "Echo" then
				local tell = if lunge.look == "Glob" then "GlobLob" else "Lob"
				enemyTelegraph:FireAllClients(from, spot - from, lunge.lob, tell, lunge.spot or 0)
			end
		end
		if now >= landsAt then
			landSpot(enemy, lunge, spot, targetRoot, now)
		end
		return true
	end
	local offset = Vector3.new(spot.X - enemy.position.X, 0, spot.Z - enemy.position.Z)
	local step = lunge.speed * deltaTime
	local arrived = offset.Magnitude <= step or enemy.lungeTravelled + step >= lunge.distance
	if offset.Magnitude > 1e-3 then
		enemy.yaw = math.atan2(-offset.X, -offset.Z)
	end
	enemy.position = settle(
		config,
		if arrived and offset.Magnitude <= step
			then Vector3.new(spot.X, enemy.position.Y, spot.Z)
			else enemy.position + offset.Unit * math.min(step, offset.Magnitude),
		enemy.yaw
	)
	enemy.lungeTravelled += step
	positions[enemy.model] = enemy.position
	placeHitbox(enemy)
	if not arrived then
		return true
	end

	landSpot(enemy, lunge, spot, targetRoot, now)
	return true
end

local function stepLunge(
	enemy: Enemy,
	targetRoot: BasePart,
	distance: number,
	deltaTime: number,
	now: number
): boolean
	local config = enemy.config
	local lunges = config.lunges :: { Balance.EnemyLunge }
	local index = enemy.lungeIndex
	local rooted = RootHold.held(enemy.rootedUntil, now)

	if not index then
		if rooted or now - enemy.lastAttackAt < config.attackCooldown / difficulty().fireRate then
			return false
		end
		local radius = math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2
		for i, lunge in lunges do
			if distance < lunge.minRange or distance >= lunge.maxRange then
				continue
			end
			--[[ Hushed by a Toll Prince: nothing thrown or rung from afar. ]]
			if lunge.lob and (enemy.hushUntil or 0) > now then
				continue
			end
			--[[ A dive flies over cover, so only a charge needs a clear line. ]]
			if
				not lunge.spot
				and not Arena.isSegmentClear(
					enemy.position,
					targetRoot.Position,
					config.hitboxSize.X / 2
				)
			then
				continue
			end
			local aim = aimAt(enemy.position, targetRoot)
			if not aim then
				continue
			end
			--[[ A dive marks the floor under the player, inside the walls,
			     and comes to that mark whatever the player does next. ]]
			--[[ A stomp marks the floor round its own feet instead
			     (`EnemyLunge.inPlace`). ]]
			enemy.lungeSpot = if lunge.spot and lunge.inPlace
				then enemy.position
				elseif lunge.spot then Arena.clampToWalls(
					Vector3.new(targetRoot.Position.X, enemy.position.Y, targetRoot.Position.Z),
					lunge.spot
				)
				else nil
			enemy.lungeLandsAt = nil
			enemy.lungeIndex = i
			enemy.lungeGoesAt = now + lunge.telegraph
			enemy.lungeDirection = aim
			enemy.lungeTravelled = 0
			enemy.lungeMoving = false
			enemy.lungeHit = {}
			enemy.lastAttackAt = now
			enemy.yaw = math.atan2(-aim.X, -aim.Z)
			placeHitbox(enemy)
			--[[ An `Eyes` tell lights only the eyes, red; the client pulses
			     them (`Fx/EnemyRig`). Any other recolours the body. ]]
			if lunge.tell == "Eyes" then
				EnemyModel.tintEyes(enemy.skin, Balance.EyeTellColor)
			else
				EnemyModel.tint(enemy.skin, Balance.TelegraphColor)
			end
			enemy.model:SetAttribute("LungeTell", lunge.tell)
			--[[ How long the wind-up and the bolt take, so a rigged body
			     can fit its dash to them (`Fx/EnemyRig`). Set before the
			     wind-up flag that starts it. ]]
			enemy.model:SetAttribute("LungeWindup", lunge.telegraph)
			enemy.model:SetAttribute("LungeTravel", lunge.distance / lunge.speed)
			enemy.model:SetAttribute("LungeStopped", nil)
			enemy.model:SetAttribute(WINDING_UP, true)
			local spot = enemy.lungeSpot
			if spot and lunge.spot then
				-- the ring it will land in, drawn where it will land, and for
				-- a throw until the snowball comes down
				enemyTelegraph:FireAllClients(
					spot,
					aim,
					lunge.telegraph + (lunge.lob or 0),
					"Slam",
					lunge.spot
				)
			else
				enemyTelegraph:FireAllClients(
					enemy.position,
					aim,
					lunge.telegraph,
					lunge.tell,
					lunge.distance + radius
				)
			end
			return true
		end
		return false
	end

	local lunge = lunges[index]
	if now < enemy.lungeGoesAt then
		-- Winding up: it holds still, pointed down its line.
		return true
	end

	--[[ Held by a root: the lunge comes to nothing where it stands, and its
	     cooldown starts again from here. ]]
	if rooted then
		if not enemy.lungeMoving then
			EnemyModel.restore(enemy.skin, config)
			enemy.model:SetAttribute(WINDING_UP, nil)
		end
		-- its rig lands the leap here (`Fx/EnemyRig`)
		enemy.model:SetAttribute("LungeStopped", true)
		enemy.lungeIndex = nil
		enemy.lungeLandsAt = nil
		enemy.lungeMoving = false
		enemy.lastAttackAt = now
		return false
	end

	if not enemy.lungeMoving then
		enemy.lungeMoving = true
		EnemyModel.restore(enemy.skin, config)
		enemy.model:SetAttribute(WINDING_UP, nil)
	end

	local spot = enemy.lungeSpot
	if spot and lunge.spot then
		return stepDive(enemy, lunge, spot, targetRoot, deltaTime, now)
	end

	local step = math.min(lunge.speed * deltaTime, lunge.distance - enemy.lungeTravelled)
	local wanted = enemy.position + enemy.lungeDirection * step
	local reached = settle(config, wanted, enemy.yaw)
	local moved =
		Vector3.new(reached.X - enemy.position.X, 0, reached.Z - enemy.position.Z).Magnitude
	enemy.position = reached
	enemy.lungeTravelled += step
	positions[enemy.model] = enemy.position
	placeHitbox(enemy)

	--[[ Each player it touches on the way, once. The body is long, so the
	     touch is measured against its box, turned with it, not a circle. ]]
	local half = config.hitboxSize / 2
	local frame = CFrame.new(enemy.position) * CFrame.Angles(0, enemy.yaw or 0, 0)
	for _, session in RunSession.all() do
		local root = session.root
		if not root or not session.alive or enemy.lungeHit[session.player] then
			continue
		end
		local at = frame:PointToObjectSpace(root.Position)
		if math.abs(at.X) <= half.X + PLAYER_REACH and math.abs(at.Z) <= half.Z + PLAYER_REACH then
			enemy.lungeHit[session.player] = true
			local landed =
				hurt(session, config.attackDamage * lunge.damageScale * difficulty().damage)
			--[[ The Cliff Goat's charge throws whoever it hits on down its
			     line (`EnemyLunge.shove`); a dodge throws nobody. ]]
			if landed and lunge.shove and session.alive then
				shove(session, enemy.lungeDirection, lunge.shove)
			end
		end
	end

	if enemy.lungeTravelled >= lunge.distance - 1e-3 or moved < step * 0.3 then
		--[[ Stopped short by cover: the rig lands its leap now instead of
		     playing it for the bolt's full time (`Fx/EnemyRig`). ]]
		if enemy.lungeTravelled < lunge.distance - 1e-3 then
			enemy.model:SetAttribute("LungeStopped", true)
			--[[ Stopped by cover: it stands there dazed, shaking its head
			     (`EnemyLunge.dazed`, the Cliff Goat's punish window). Held as
			     a root holds, without the roots drawn. ]]
			if lunge.dazed then
				enemy.rootedUntil = RootHold.extend(enemy.rootedUntil, now, lunge.dazed)
				enemy.model:SetAttribute("DazedUntil", Workspace:GetServerTimeNow() + lunge.dazed)
			end
		end
		enemy.lungeIndex = nil
		enemy.lungeMoving = false
		-- The cooldown runs from the end of the lunge, not its wind-up.
		enemy.lastAttackAt = now
	end
	return true
end

--[[ A standing secret's step (`EnemyConfig.secret` "Still": the cracked
     rock, the hidden chest): no shove moves it, and it is in `positions`
     and `Targetable` -- what every aim reads, the server's and each
     client's -- only while a living player is within its `near` studs, so
     nobody's arrows turn to it from across the room. Its hitbox stays in
     the query all along, so a stray shot still lands. ]]
local function stand(enemy: Enemy)
	enemy.knockbackVelocity = Vector3.zero
	local _, distance = nearestAlivePlayerRoot(enemy.position)
	local near = distance <= (enemy.config.near or 0)
	if near ~= (enemy.model:GetAttribute("Targetable") ~= false) then
		if near then
			positions[enemy.model] = enemy.position
		else
			positions[enemy.model] = nil
		end
		enemy.model:SetAttribute("Targetable", near)
	end
end

--[[ Studs from a wall where a fleeing secret starts to turn along it, and
     how hard it slips sideways, so it circles the room rather than
     pressing itself into a corner where it would be caught at once. ]]
local FLEE_WALL = 6
local FLEE_SWIRL = 0.55

--[[ A fleeing secret's step (`EnemyConfig.secret` "Flee", the Golden Bloblin):
     away from the nearest living player, turned off the walls and a little
     to one side, at its own pace and its own turn. Cover and walls stop it
     as they stop any walk. It never attacks. ]]
local function flee(enemy: Enemy, deltaTime: number)
	local targetRoot = nearestAlivePlayerRoot(enemy.position)
	if not targetRoot then
		return
	end
	local config = enemy.config
	local away = Vector3.new(
		enemy.position.X - targetRoot.Position.X,
		0,
		enemy.position.Z - targetRoot.Position.Z
	)
	if away.Magnitude < 1e-3 then
		away = Vector3.xAxis
	end
	away = away.Unit
	local half = Arena.halfSize()
	local push = Vector3.zero
	if enemy.position.X > half.X - FLEE_WALL then
		push -= Vector3.xAxis * (enemy.position.X - (half.X - FLEE_WALL)) / FLEE_WALL
	elseif enemy.position.X < -half.X + FLEE_WALL then
		push += Vector3.xAxis * ((-half.X + FLEE_WALL) - enemy.position.X) / FLEE_WALL
	end
	if enemy.position.Z > half.Y - FLEE_WALL then
		push -= Vector3.zAxis * (enemy.position.Z - (half.Y - FLEE_WALL)) / FLEE_WALL
	elseif enemy.position.Z < -half.Y + FLEE_WALL then
		push += Vector3.zAxis * ((-half.Y + FLEE_WALL) - enemy.position.Z) / FLEE_WALL
	end
	local swirl = Vector3.new(-away.Z, 0, away.X) * FLEE_SWIRL
	local heading = away + push * 1.6 + swirl
	if heading.Magnitude < 1e-3 then
		heading = swirl
	end
	heading = heading.Unit

	local target = math.atan2(-heading.X, -heading.Z)
	local current = enemy.yaw
	if current == nil then
		enemy.yaw = target
	else
		local delta = ((target - current + math.pi) % (2 * math.pi)) - math.pi
		local maxStep = math.rad(config.turnRate) * deltaTime
		enemy.yaw = current + math.clamp(delta, -maxStep, maxStep)
	end
	enemy.position =
		settle(config, enemy.position + heading * config.moveSpeed * deltaTime, enemy.yaw)
	positions[enemy.model] = enemy.position
	placeHitbox(enemy)
end

local function stepEnemy(enemy: Enemy, deltaTime: number, now: number)
	local arrivesAt = enemy.arrivesAt
	if arrivesAt then
		if now < arrivesAt then
			return
		end

		enemy.arrivesAt = nil
		setArriving(enemy, false)
		--[[ Its NEW ENEMY! screen, for whoever has not met its kind; the
		     run holds from the next step until they close it. ]]
		if not enemy.config.boss and not enemy.config.dummy and not enemy.config.secret then
			RunSession.meetEnemy(enemy.config.displayName)
		end
	end

	--[[ A Drowned Zombie down (`EnemyConfig.rise`): it lies still where it
	     fell, then stands up a target again. ]]
	local downUntil = enemy.downUntil
	if downUntil then
		if now < downUntil then
			return
		end
		setDowned(enemy, nil)
		enemy.lastAttackAt = now
	end

	local boss = enemy.boss
	if boss then
		stepBoss(enemy, boss, now)
		return
	end

	--[[ A standing secret never moves, and is a target only near a player. ]]
	if enemy.config.secret == "Still" then
		stand(enemy)
		return
	end

	--[[ A pet's root holds it where it stands: not even a hit's shove moves
	     it (the white flash still shows the hit). ]]
	local rooted = RootHold.held(enemy.rootedUntil, now)
	if rooted then
		enemy.knockbackVelocity = Vector3.zero
	end
	slide(enemy, deltaTime)

	--[[ A training dummy only takes its knockback, then settles. ]]
	if enemy.config.dummy then
		return
	end

	--[[ A fleeing secret runs (`flee`), even while a hit's shove carries it. ]]
	if enemy.config.secret == "Flee" then
		flee(enemy, deltaTime)
		return
	end

	--[[ Just hit: it slides with the shove and nothing else, so a hit pushes
	     it back even mid-charge (`Balance.Knockback.stagger`). ]]
	if now < enemy.staggerUntil then
		return
	end

	--[[ Slipping on a Floe Pup's slick: carried on the way it was facing at
	     its own pace, and nothing else, until it is off the ice. Cover and
	     walls stop it as they stop its walking. ]]
	if now < enemy.slipUntil then
		enemy.position = settle(
			enemy.config,
			enemy.position + enemy.slipHeading * enemy.config.moveSpeed * deltaTime,
			enemy.yaw
		)
		positions[enemy.model] = enemy.position
		placeHitbox(enemy)
		return
	end

	local targetRoot, distance = nearestAlivePlayerRoot(enemy.position)
	if not targetRoot then
		return
	end
	--[[ Fooled by a Reed Duck: the duck's spot is its target until the
	     quack wears off. ]]
	local decoyPart = enemy.decoyPart
	if decoyPart then
		if (enemy.decoyUntil or 0) > now then
			targetRoot = decoyPart
			distance = Vector3.new(
				decoyPart.Position.X - enemy.position.X,
				0,
				decoyPart.Position.Z - enemy.position.Z
			).Magnitude
		else
			decoyPart:Destroy()
			enemy.decoyPart = nil
			enemy.decoyUntil = nil
		end
	end

	local config = enemy.config
	--[[ A shot one of its lunges throws as it lands (`EnemyLunge.volley`,
	     the Glacier Golem's shards) is that lunge's alone: it never leaves
	     on its own cooldown, and the body walks in as a melee one does. ]]
	local shot = if enemy.shotOnLanding then nil else config.shot
	local burrow = config.burrow
	local radius = math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2

	if config.lunges and stepLunge(enemy, targetRoot, distance, deltaTime, now) then
		return
	end

	--[[
		Dive and surface. A burrower spends the trip untargetable, which is the
		whole threat, so the two things that bound it are the marker that warns
		where it comes up and the cooldown that stops it chaining dives.
	]]
	if burrow then
		local surfacesAt = enemy.surfacesAt

		if surfacesAt then
			if not enemy.surfaceTold and now >= surfacesAt - burrow.surfaceTell then
				enemy.surfaceTold = true

				--[[
					The marker is a promise, so the trip ends here.

					This used to send the marker and then let the enemy carry
					on travelling for the whole tell — about ten studs at
					burrow speed, against a marker six and a half across — so
					it routinely came up outside its own warning. A player who
					steps off the circle and is hit anyway learns to ignore
					the circle, which costs this archetype its entire
					counterplay.

					Resolved out of any obstacle *before* the marker is drawn
					rather than after it surfaces, or the push out of a pillar
					would move it off the spot it just promised.
				]]
				enemy.position = Arena.resolve(enemy.position, radius)

				enemyTelegraph:FireAllClients(
					enemy.position,
					Vector3.zAxis,
					burrow.surfaceTell,
					"Ground",
					0
				)
			end

			if now >= surfacesAt then
				enemy.surfacesAt = nil
				enemy.surfaceTold = false
				enemy.lastSurfacedAt = now

				--[[ A no-op in the normal case, because the position was
				     already resolved and frozen when the marker went out. Kept
				     as the backstop for a dive that somehow surfaces without
				     having told anyone: coming up inside a pillar means being
				     shot at through geometry. ]]
				enemy.position = Arena.resolve(enemy.position, radius)
				setSubmerged(enemy, false)

				--[[ Comes up already attacking. Surfacing is itself the tell,
				     and the player was warned by the marker. ]]
				enemy.lastAttackAt = now
				if shot then
					enemy.volleyAt = now + shot.telegraph
					enemy.volleyDirection = if shot.locksAim
						then aimAt(enemy.position, targetRoot)
						else nil
					EnemyModel.tint(enemy.skin, Balance.TelegraphColor)
					enemy.model:SetAttribute(WINDING_UP, true)
				end
			end
		elseif
			now - enemy.lastSurfacedAt >= burrow.cooldown
			and not enemy.volleyAt
			and not rooted
		then
			--[[
				Deliberately not gated on distance. A ranged enemy holds at
				`attackRange`, so requiring "further than attackRange" to dive
				meant it dived once on spawn and then sat on that boundary for
				ever. Diving is this archetype's rhythm, not an escape from
				being too far away.
			]]
			enemy.surfacesAt = now + burrow.duration
			enemy.surfaceTold = false
			setSubmerged(enemy, true)

			--[[
				Announced, because going under used to be completely silent.

				The enemy simply stopped existing on screen, which reads as a
				despawn rather than as a threat that has gone mobile — and a
				player who thinks something despawned stops watching for it,
				which is exactly backwards for the one archetype whose whole
				pressure is arriving somewhere else.

				No wind-up, unlike every other use of this channel: the dive
				has already happened. The duration is how long the mark takes
				to clear, not a window to act in.
			]]
			enemyTelegraph:FireAllClients(
				enemy.position,
				Vector3.zAxis,
				Balance.Telegraph.diveDuration,
				"Dive",
				0
			)
		end
	end

	--[[ Whether the obstacle steering below committed to a side this step. The
	     commitment must not outlive the block that caused it. ]]
	local steering = false

	--[[
		Underground it closes to `surfaceDistance` instead of holding a firing
		lane: the whole point of the trip is to come up beside the player.
		Above ground a ranged enemy also moves when it is *too close*, backing
		off to recover that lane. A melee one never does.
	]]
	local holdAt = if enemy.submerged and burrow then burrow.surfaceDistance else config.attackRange

	local tooFar = distance > holdAt
	local tooClose = shot ~= nil
		and not enemy.submerged
		and distance < config.attackRange * HOLD_FRACTION

	--[[ Once the surface marker is out, the spot under it is committed and the
	     enemy stops travelling. This freeze is what makes stepping off the
	     circle actually work. ]]
	if (tooFar or tooClose) and not enemy.surfaceTold then
		local toTarget = Vector3.new(
			targetRoot.Position.X - enemy.position.X,
			0,
			targetRoot.Position.Z - enemy.position.Z
		)

		local heading = if toTarget.Magnitude > 1e-3 then toTarget.Unit else Vector3.zero

		--[[ Round the cover rather than into it. Walking at the target is
		     the default; when cover stands in the straight line, follow
		     the route `Pathing` finds, refreshed a few times a second as
		     the target moves and cut short whenever a later waypoint comes
		     into a clear line. Only when closing in: backing away to hold a
		     lane never needs a route. ]]
		if not tooClose and not enemy.submerged and not config.flies then
			--[[ Room for the body at its widest: the hitbox is a square that
			     turns to face its target, and turned diagonally it is 1.41
			     times as wide. Planned for that first, so a big body never
			     catches a corner; then a tight fit, then flush, only where
			     nothing wider gets through. ]]
			local wide = radius * math.sqrt(2) + 0.1
			local tight = radius + PATH_CLEARANCE
			local clearance = enemy.routeClearance or wide
			if Arena.isSegmentClear(enemy.position, targetRoot.Position, clearance) then
				enemy.route = nil
				enemy.routeClearance = nil
			else
				local route = enemy.route
				if not route or now - enemy.routeAt >= REPATH_INTERVAL then
					clearance = wide
					route = Pathing.find(enemy.position, targetRoot.Position, wide)
					if not route then
						clearance = tight
						route = Pathing.find(enemy.position, targetRoot.Position, tight)
					end
					if not route then
						-- A gap barely its own width: flush with the sides.
						clearance = radius
						route = Pathing.find(enemy.position, targetRoot.Position, radius)
					end
					enemy.route = route
					enemy.routeClearance = if route then clearance else nil
					enemy.routeAt = now
				end
				if route then
					while
						#route > 1
						and (
							Vector3.new(
									route[1].X - enemy.position.X,
									0,
									route[1].Z - enemy.position.Z
								).Magnitude
								< WAYPOINT_REACHED
							or Arena.isSegmentClear(enemy.position, route[2], clearance)
						)
					do
						table.remove(route, 1)
					end
					local leg =
						Vector3.new(route[1].X - enemy.position.X, 0, route[1].Z - enemy.position.Z)
					if leg.Magnitude > 1e-3 then
						heading = leg.Unit
					end
				end
			end
		end

		local desired = if tooClose then -heading else heading

		--[[
			Steer along a pillar face rather than into it. Targeting
			deliberately ignores line of sight, so a charger is routinely sent
			straight at an obstacle; without this it presses against the face,
			Arena.resolve returns it to the same spot every frame, and the room
			deadlocks with the player's arrows blocked by that same pillar.
		]]
		--[[ Not while following a route: its legs are already clear, and a
		     big body's probe reaches past the corner it is rounding, so the
		     slide fought the route and stalled it. ]]
		if
			desired.Magnitude > 1e-3
			and not enemy.submerged
			and not enemy.route
			and not config.flies
		then
			local probe = enemy.position + desired * (radius + OBSTACLE_PROBE)
			local normal = Arena.deflectionNormal(enemy.position, probe, radius)

			if normal then
				local tangent = Vector3.new(-normal.Z, 0, normal.X)

				--[[
					Commit to one side for as long as the obstacle keeps
					blocking. Either tangent walks around the pillar, but
					re-deciding each frame makes an enemy level with its target
					jitter on the spot for ever: the side it picks depends on
					which way the target lies, and sliding across flips that,
					which flips the choice straight back.
				]]
				local side = enemy.slideSign or (if tangent:Dot(desired) < 0 then -1 else 1)

				enemy.slideSign = side
				desired = tangent * side
				steering = true
			end
		end

		local separation = Vector3.zero

		for otherModel, otherPosition in positions do
			if otherModel == enemy.model then
				continue
			end

			-- flat, as the knockback: two heights on one spot have no flat way apart
			local away = enemy.position - otherPosition
			away = Vector3.new(away.X, 0, away.Z)
			local gap = away.Magnitude

			if gap > 1e-3 and gap < SEPARATION_DISTANCE then
				separation += away.Unit * (1 - gap / SEPARATION_DISTANCE)
			end
		end

		local move = desired + separation * SEPARATION_STRENGTH * deltaTime
		if move.Magnitude > 1e-3 then
			move = move.Unit
		end

		--[[ Faster underground, or diving would be a slower way to cross the
		     room than walking and no player would ever have to respect it. ]]
		local speed = config.moveSpeed
			* (if enemy.submerged and burrow then burrow.speedScale else 1)
			-- a pet's slow or root
			* (if (enemy.slowUntil or 0) > now then enemy.slowScale or 1 else 1)
			* (if rooted then 0 else 1)

		local nextPosition = enemy.position + move * speed * deltaTime

		--[[ Underground it passes beneath obstacles and only the outer walls
		     still apply. Steering around pillars on a dive would burn the
		     whole trip and surface it no closer than it started. ]]
		enemy.position = if enemy.submerged
			then Arena.clampToWalls(nextPosition, radius)
			else settle(config, nextPosition, enemy.yaw)

		--[[ Not republished while submerged: `positions` is what targeting
		     iterates, so writing here would put an untargetable enemy straight
		     back into the list `setSubmerged` just removed it from. ]]
		if not enemy.submerged then
			positions[enemy.model] = enemy.position
		end
	end

	--[[
		Cleared whenever the steering above did not run this step — including
		when the enemy is inside attack range, which the old placement never
		reached. A commitment that outlived its obstacle sent the enemy the
		long way round the next time anything blocked it.
	]]
	if not steering then
		enemy.slideSign = nil
	end

	--[[
		Turn towards the player, at the archetype's own rate.

		This used to snap straight at the player every frame. On a Bulwark,
		whose shield is wider than its body, that meant the whole slab swung
		in step with every move the player made — 315 degrees in three seconds
		of strafing, up to 30 in a single frame — and read as the enemy
		copying them. A player standing inside its hitbox, which they can,
		flipped it round completely as they crossed its centre.

		Facing is presentation only: every shot is aimed separately, so a
		slow turn never makes an enemy easier to dodge.
	]]
	local facing = Vector3.new(
		targetRoot.Position.X - enemy.position.X,
		0,
		targetRoot.Position.Z - enemy.position.Z
	)

	if facing.Magnitude > 1e-3 then
		--[[ The yaw at which LookVector points along `facing`. ]]
		local target = math.atan2(-facing.X, -facing.Z)
		local current = enemy.yaw

		if current == nil then
			--[[ First step: face the player outright. Turning in from an
			     arbitrary spawn orientation would show a newly arrived enemy
			     spinning on the spot for no reason. ]]
			enemy.yaw = target
		else
			local delta = ((target - current + math.pi) % (2 * math.pi)) - math.pi
			local maxStep = math.rad(config.turnRate) * deltaTime
			enemy.yaw = current + math.clamp(delta, -maxStep, maxStep)
		end
	end

	--[[ Resolved again at the new turn: turning in place beside a pillar
	     swings the hitbox's corners as surely as walking into it does.
	     Underground there is nothing to hit, and the walls are the only
	     limit. ]]
	if not enemy.submerged then
		enemy.position = settle(config, enemy.position, enemy.yaw)
		positions[enemy.model] = enemy.position
	end

	placeHitbox(enemy)

	--[[
		A wind-up already in flight resolves wherever the enemy now is, even if
		the player has since walked out of range. Cancelling it on range would
		let a player cancel every shot by stepping back during the tell, which
		turns the telegraph from a window into an exploit.
	]]
	--[[ Nothing underground attacks. Its entire turn is the trip and the
	     marker; the volley belongs to the moment it comes up. ]]
	if enemy.submerged then
		return
	end

	--[[ A flyer's dives are its attacks (`EnemyConfig.flies`): it has no
	     bite, and its shot only ever leaves as a dive lands. ]]
	if config.flies then
		return
	end

	local volleyAt = enemy.volleyAt

	if volleyAt and shot then
		if now >= volleyAt then
			enemy.volleyAt = nil
			EnemyModel.restore(enemy.skin, config)
			enemy.model:SetAttribute(WINDING_UP, nil)
			queueVolley(enemy, targetRoot, shot)
			enemy.volleyDirection = nil
		end

		return
	end

	--[[ A shot may fire from further out than the enemy holds (`shot.range`). ]]
	local fireRange = if shot and shot.range then shot.range else config.attackRange
	--[[ Inked (the Inkpot's Ink Blink): it cannot pick out anything past
	     arm's length, so a ranged enemy holding its distance simply stops
	     firing while it lasts. Melee is untouched, because the cap only
	     ever shortens a reach that was already longer. ]]
	if (enemy.blindUntil or 0) > now then
		fireRange = math.min(fireRange, enemy.blindRange or fireRange)
	end
	if distance > fireRange then
		return
	end
	--[[ Hushed by a Toll Prince: no new volley until it wears off. ]]
	if shot and (enemy.hushUntil or 0) > now then
		return
	end

	if now - enemy.lastAttackAt < config.attackCooldown / difficulty().fireRate then
		return
	end

	--[[ Cooldown starts at the wind-up, not at the shot, so the telegraph is
	     paid for out of the enemy's own rhythm rather than added to it. ]]
	enemy.lastAttackAt = now

	if shot then
		local aim = aimAt(enemy.position, targetRoot)
		if not aim then
			return
		end

		enemy.volleyAt = now + shot.telegraph
		enemy.volleyDirection = if shot.locksAim then aim else nil

		--[[ The flash stays on for both tells: it marks *which* enemy is
		     winding up, which a line alone does not, since a line drawn across
		     a busy room is hard to trace back to its owner. ]]
		EnemyModel.tint(enemy.skin, Balance.TelegraphColor)
		enemy.model:SetAttribute(WINDING_UP, true)

		enemyTelegraph:FireAllClients(
			enemy.position,
			aim,
			shot.telegraph,
			shot.tell,
			config.attackRange
		)

		return
	end

	--[[ A lunging archetype has no plain bite: its lunges are its attacks. ]]
	if config.lunges then
		return
	end

	local player = Players:GetPlayerFromCharacter(targetRoot.Parent :: Instance)
	if not player then
		return
	end

	local session = RunSession.get(player)
	if not session then
		return
	end

	--[[ For the client's sound of a blow that shows no wind-up
	     (`Fx/EnemySounds`). ]]
	enemy.model:SetAttribute("AttackAt", now)
	RunSession.applyDamage(session, config.attackDamage * difficulty().damage)
end

--[[
	Pushes overlapping enemies apart.

	Nothing stopped two enemies occupying the same ground: collision is
	resolved analytically against the arena, and the arena is the only thing
	that was ever considered. While every archetype was an identical box this
	was merely untidy. Now that they have bodies it is visible clipping, and
	two merged silhouettes read as one target — which matters, because
	choosing what to shoot first is most of the decision in a mixed room.

	This is **not** the same thing as the separation steering above, and does
	not replace it. That is a soft force folded into an enemy's desired
	heading, so it only applies while the enemy is moving — and it uses a flat
	3.5 studs, which is less than a Bulwark's own width. Once an enemy reaches
	its hold distance it stops moving, the steering stops being applied, and
	nothing ever pushes it back out of whatever it has drifted into.

	So: that one keeps a moving group loose, this one guarantees bodies never
	intersect, including when everything is standing still, and it measures
	against real hitbox sizes rather than one constant.

	Measured before this existed: 348 frames out of 1801 had at least one
	overlapping pair.

	Deliberately a nudge rather than a hard constraint. Each pass moves the
	pair a fraction of the way out, so a crowd settles over several frames
	instead of snapping, and a Charger can still press right up against the
	player without being shoved off its line by the enemy behind it. Submerged
	enemies are skipped: they are underground, where sharing ground with
	something above it is not a collision.
]]
--[[ The whole overlap, resolved each frame: each half of a pair moves half
     of it. It used to close a quarter per side per frame, which in the
     original ninety-stud room was plenty; at Archero's proportions every
     enemy closes on the player in a room a third the width, steering pushed
     bodies back together every frame, and they spent 260 frames of one
     playtest brushing into each other. A full projection leaves them exactly
     touching instead. ]]
local OVERLAP_PUSH = 1

local function separate()
	local now = os.clock()
	local live: { Enemy } = {}
	for _, enemy in enemies do
		if not enemy.submerged and not enemy.arrivesAt and not enemy.config.secret then
			table.insert(live, enemy)
		end
	end

	for i = 1, #live do
		local a = live[i]
		local aRadius = math.max(a.config.hitboxSize.X, a.config.hitboxSize.Z) / 2

		for j = i + 1, #live do
			local b = live[j]
			local bRadius = math.max(b.config.hitboxSize.X, b.config.hitboxSize.Z) / 2
			local minimum = aRadius + bRadius

			local offset = Vector3.new(b.position.X - a.position.X, 0, b.position.Z - a.position.Z)
			local gap = offset.Magnitude

			if gap >= minimum then
				continue
			end

			--[[ Exactly coincident, which a shared spawn cell can produce.
			     Any direction will do, so long as it is the same one for both
			     halves of the pair. ]]
			local direction = if gap > 1e-3
				then offset.Unit
				else Vector3.new(math.cos(i * 2.4), 0, math.sin(i * 2.4))

			local push = (minimum - gap) * 0.5 * OVERLAP_PUSH

			--[[ A body a pet's root holds is not shoved: the other takes the
			     whole push, or neither moves when both are held. Otherwise
			     anything walking into it pushed it along at walking pace. ]]
			local aHeld = RootHold.held(a.rootedUntil, now)
			local bHeld = RootHold.held(b.rootedUntil, now)
			local aShare = if aHeld then 0 elseif bHeld then 2 else 1
			local bShare = if bHeld then 0 elseif aHeld then 2 else 1

			--[[ Back through the arena, or a pair pressed against a wall would
			     be separated straight through it. ]]
			a.position = settle(a.config, a.position - direction * push * aShare, a.yaw)
			b.position = settle(b.config, b.position + direction * push * bShare, b.yaw)

			placeHitbox(a)
			placeHitbox(b)
			positions[a.model] = a.position
			positions[b.model] = b.position
		end
	end
end

--[[
	The Tide Wilf's wake, counted (`Shared/Util/PetWake`): the studs this
	enemy has walked under the foam, and the splashes that owes.

	Only its own walking. A hit's shove slides it for `Balance.Knockback`'s
	stagger, and that is the player's doing, not the enemy's -- counting it
	would turn the wake into "shoot it and the foam does the rest", which is
	the opposite of a pet that punishes an enemy for chasing you. So travel
	while it is staggered is not counted, and the mark moves with it.
]]
local function stepWake(enemy: Enemy, now: number)
	local wake = enemy.wake
	if not wake then
		return
	end
	if now >= (enemy.wakeUntil or 0) then
		enemy.wake = nil
		enemy.wakeOwner = nil
		return
	end
	local from = enemy.wakeFrom
	if from then
		local moved = Vector3.new(enemy.position.X - from.X, 0, enemy.position.Z - from.Z).Magnitude
		if now >= enemy.staggerUntil then
			enemy.wakeTravelled += moved
		end
	end
	enemy.wakeFrom = enemy.position

	local owed = PetWake.owed(wake, enemy.wakeTravelled, enemy.wakeLanded)
	if owed <= 0 then
		return
	end
	enemy.wakeLanded += owed
	local owner = enemy.wakeOwner
	--[[ The splashes land from where it stands, so its own shove goes
	     nowhere in particular rather than away from a pet across the room. ]]
	local landed, xp, fell = EnemyManager.damage(enemy.model, wake.damage * owed, nil, "Hit", nil)
	if landed and xp > 0 then
		RunSession.creditKill(owner, xp, fell)
	end
	if enemy.wakeLanded >= wake.hits then
		enemy.wake = nil
		enemy.wakeOwner = nil
	end
end

--[[ Ticks the spore clouds: each hurts whoever stands inside it, every
     `every` seconds, until it has blown away. ]]
local function stepClouds(now: number)
	local index = 1
	while index <= #clouds do
		local cloud = clouds[index]
		if now >= cloud.endsAt then
			table.remove(clouds, index)
			continue
		end
		if now >= cloud.nextAt then
			cloud.nextAt += cloud.every
			for _, session in RunSession.all() do
				local root = session.root
				if not root or not session.alive then
					continue
				end
				local away =
					Vector3.new(root.Position.X - cloud.at.X, 0, root.Position.Z - cloud.at.Z)
				if away.Magnitude <= cloud.radius then
					hurt(session, cloud.damage)
				end
			end
		end
		index += 1
	end
end

--[[ Ticks Grandmother Gulp's slime trails and her flood: each hurts
     whoever stands in it, every `every` seconds. A trail only as far as
     she has slid; the flood as far in as it has risen. ]]
local function stepBogHazards(now: number)
	local index = 1
	while index <= #strips do
		local strip = strips[index]
		if now >= strip.endsAt then
			table.remove(strips, index)
			continue
		end
		if now >= strip.nextAt then
			strip.nextAt += strip.every
			local laid = math.min(strip.length, (now - strip.startAt) * strip.speed)
			local side = Vector3.new(-strip.direction.Z, 0, strip.direction.X)
			for _, session in RunSession.all() do
				local root = session.root
				if not root or not session.alive then
					continue
				end
				local offset =
					Vector3.new(root.Position.X - strip.from.X, 0, root.Position.Z - strip.from.Z)
				local along = offset:Dot(strip.direction)
				if
					along >= 0
					and along <= laid
					and math.abs(offset:Dot(side)) <= strip.width / 2
				then
					hurt(session, strip.damage)
				end
			end
		end
		index += 1
	end

	local rising = flood
	if rising and now >= rising.nextAt then
		rising.nextAt += rising.every
		local risen = math.clamp((now - rising.startAt) / rising.rise, 0, 1)
		local half = Arena.halfSize()
		local dryX = half.X - rising.inset.X * risen
		local dryZ = half.Y - rising.inset.Y * risen
		for _, session in RunSession.all() do
			local root = session.root
			if not root or not session.alive then
				continue
			end
			if math.abs(root.Position.X) > dryX or math.abs(root.Position.Z) > dryZ then
				hurt(session, rising.damage)
			end
		end
	end
end

function EnemyManager.step(deltaTime: number, now: number)
	CliffFalls.step(now)
	stepPillars(now)
	stepClouds(now)
	stepBogHazards(now)
	-- FAST FORWARD (a Daily Run's twist): every enemy walks and moves faster
	local paced = deltaTime * DailyTwist.pace()
	for _, enemy in enemies do
		stepEnemy(enemy, paced, now)
		if enemy.arrivesAt == nil then
			animate(enemy, paced, now)
			stepWake(enemy, now)
		end
	end
end

--[[
	Pushes overlapping bodies apart. Called once per frame, *last*, by the
	server loop.

	It used to run at the end of `step`, before projectiles were resolved.
	But a hit shoves its enemy back, into whatever stands behind it, and that
	happened after separation had already run for the frame —
	so the overlap stood until the next one. One playtest caught a body 1.8
	studs inside another. Running this after everything that can move an
	enemy means nothing is left overlapping at the end of a frame.
]]
function EnemyManager.resolveOverlaps()
	separate()
end

--[[ Takes a secret away without a death (`EnemyConfig.secret`: the Golden
     Bloblin getting away). Nothing else is ever taken this way: an enemy
     that goes dies, and its fight counts it. ]]
function EnemyManager.removeSecret(model: Model)
	local enemy = enemies[model]
	if not enemy or not enemy.config.secret then
		return
	end
	enemies[model] = nil
	positions[model] = nil
	model:Destroy()
end

--[[
	Hands over the volleys decided this step and clears the queue. Drained once
	per frame by EnemyFiring; anything left undrained would fire late rather
	than twice.
]]
function EnemyManager.takeVolleys(): { Volley }
	if #pendingVolleys == 0 then
		return {}
	end

	local drained = pendingVolleys
	pendingVolleys = {}
	return drained
end

return EnemyManager
