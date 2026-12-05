--!strict
--[[
	Every tunable number in the game. Pure data — no logic, no requires.

	If a gameplay constant is written inline anywhere else, it is a bug.

	**Scaled to Archero 2's proportions.** Measured from 1080x1920 footage: a
	room there is about thirteen player-widths across and taller than it is
	wide, and the camera always shows its full width. Ours was a 90x90 square
	— forty-five player-widths — which no portrait camera could fit. It was
	rebuilt at 28 x 46 with every *room-sized* number scaled to match, then
	enlarged after playtest to 35 x 58 — about seventeen player-widths, a
	little roomier than the footage by choice. Pace in room-widths per second
	still matches theirs: 6.5 studs/s across 35 is 0.19, the footage's 0.19.

	*Body-sized* numbers were deliberately not scaled — hitboxes, melee reach,
	the arrow's width, the orb's size, enemy separation. Those are measured
	against the characters, and the characters did not change size. Where a
	number sits between the two, its comment says which way it went and why.
]]

--[[
	How a wind-up is shown to the player.

	`Flash` recolours the enemy: enough for a fan you dodge by moving at all.
	`Line` draws the actual path the shot will take, which only means anything
	if that path is honest — see `locksAim`.
	`Eyes` turns only the eyes red, pulsing, and draws nothing on the floor:
	the Ember Wilf's charge (owner, 2026-10-23: "no line and the eyes just
	flash red before he charges").
]]
export type EnemyTell = "Flash" | "Line" | "Ground" | "Eyes"

--[[
	What the telegraph channel is allowed to carry.

	Wider than `EnemyTell`, and deliberately a separate type: a shot's tell is
	a warning about something that has not happened yet, while a dive has
	already happened by the time it is drawn. They share a channel because
	they are the same thing to render — a mark at a point, for a moment — but
	`EnemyShot.tell` must not be allowed to name one.
]]
export type TelegraphTell =
	EnemyTell
	| "Dive"
	| "Spawn"
	| "Split"
	| "Slam"
	| "Shockwave"
	| "LaneAim"
	| "Lane"
	| "Shake"
	| "Meteor"
	| "MeteorImpact"
	| "GroundSlam"
	| "Cracks"
	| "Erupt"
	| "SporeCloud"

--[[
	What an enemy becomes when it dies, if anything: `count` of `into`,
	thrown clear of where it fell (`Balance.Split` has how far and how fast).
	The pieces are ordinary enemies of their own archetype, spawned by the
	server, so they count towards the room and drop their own XP.
]]
export type EnemySplit = {
	into: EnemyConfig,
	count: number,
	--[[ The pieces' health as a share of their archetype's. ]]
	health: number,
	--[[ For a body that plays its own clips: the clip it falls with as it
	     splits, in place of its Death. ]]
	clip: string?,
	--[[ For pieces that play their own clips: each is thrown as itself,
	     playing this clip over `Balance.Split.flight + settle`, instead of
	     as a blob of jelly (`Fx/SplitFx`). ]]
	pieceClip: string?,
}

--[[
	A ranged enemy's attack. Melee archetypes leave `shot` unset and swing at
	`attackRange` instead.
]]
export type EnemyShot = {
	--[[ How it is drawn (`Config/EnemyShots`): every enemy's its own. ]]
	look: string,
	count: number,
	spread: number,
	speed: number,
	lifetime: number,
	telegraph: number,
	tell: EnemyTell,
	--[[
		Whether the aim is fixed when the wind-up starts rather than when the
		shot leaves.

		This is the difference between the two ranged counterplays. An unlocked
		shot re-aims at the last moment, so the answer is to never stop moving.
		A locked shot commits, so the answer is to read where it is pointed and
		step out of that line. A `Line` tell must lock, or the line it draws is
		a lie and the player learns to ignore it.
	]]
	locksAim: boolean,
	--[[
		Studs from the player it may open fire at, when that is not the
		distance it holds (`attackRange`). A ranged enemy that may only shoot
		from where it wants to stand has to walk there first — the Spitter
		spawned 21+ studs out, fired from 13 and its seeds died at 16, so it
		walked in silence and its shots never reached a player who kept back.
		Nil is `attackRange`.
	]]
	range: number?,
	--[[ Seconds between the fan's projectiles leaving, one after another
	     across the fan, when they should not all leave at once: set to the
	     beats of the enemy's shot sound, so each one is heard as it leaves.
	     Nil fires the whole fan together. ]]
	every: number?,
	--[[
		Studs a hit drags the player back along the line the shot flew, so
		the shot ends with them closer to whoever fired it: the Hollow
		Fisherman's hook, which casts and reels you in.

		The pull is the client's own, the shove a boss's bump uses, so walls
		and cover stop it exactly as they stop walking -- nobody is dragged
		through a crate. It reads as a line to step out of rather than a
		grab to escape, so a shot that reels must lock its aim and draw a
		`Line` (`tests/Balance.spec`): being pulled by something you could
		not see coming is the complaint this is written to avoid.

		Nil pulls nobody, which is every other shot in the game.
	]]
	reel: number?,
	--[[
		Studs a shot that lands pushes whoever it hit ON along its own line,
		away from whoever fired it: the Gust Shaman's gust (docs/
		WINDSWEPT-CLIFFS.md), whose danger is where it leaves you -- on the
		Windswept Cliffs, over an edge. The reel's opposite, through the same
		client shove, so cover stops it as it stops walking. Like a reel it
		must lock its aim and draw a `Line` (`tests/Balance.spec`).

		Nil pushes nobody, which is every other shot in the game.
	]]
	push: number?,
	--[[
		Radians the volley's aim turns by each time it fires, in place of
		aiming at anyone: the Glowcap's spiral (docs/ENEMIES-AND-ARENAS.md,
		"a mushroom turret that sprays spores in a spiral"). With `count`
		spread evenly round the circle, each volley is a ring of spores
		turned a little further than the last, so the gaps sweep round and
		the answer is to walk with them rather than to stand off.

		Nil aims at the target, which is every other shot in the game.
	]]
	spin: number?,
	--[[ Seconds a shot that lands leaves whoever it hit chilled
	     (`Balance.Chill`, the Snow Sprite's snowflake; docs/FROSTPEAK-PASS.md).
	     Nil chills nobody. ]]
	chill: number?,
}

--[[
	A cloud of spores where an enemy died (the Spore Puff: "bursts into a
	poison cloud when killed close", docs/ENEMIES-AND-ARENAS.md). It puffs
	out `radius` studs round the body the moment it falls and hangs there
	for `linger` seconds; anyone inside takes `damageScale` of the enemy's
	`attackDamage` every `every` seconds, the first tick `delay` after the
	puff, so a player who sees it bloom can step out before it bites. The
	counterplay is killing it from range: a death across the room hurts
	nobody.
]]
export type EnemyBurst = {
	radius: number,
	delay: number,
	linger: number,
	every: number,
	damageScale: number,
}

--[[
	Declared as a type so every archetype is checked against the same shape,
	the way DeviceTiers does. Phase 2 adds five of these and a typo in one
	should be a type error, not a nil at runtime.
]]
--[[
	Going underground to close distance untouched.

	The counterplay the teardown asks for is "pre-move before they land", so
	the marker that shows where it will surface has to appear far enough ahead
	for a player to walk out of it. `surfaceTell` is that window, and it is the
	only defence against something that cannot be shot while it travels.
]]
export type EnemyBurrow = {
	duration: number,
	surfaceTell: number,
	--[[
		How close it tries to get before coming up.

		Deliberately *not* `attackRange`. A ranged enemy parks itself at
		attackRange, so gating the dive on being further than that would let it
		dive exactly once and then sit on the boundary for ever. Underground it
		is closing to knife range, which is a different number and a different
		intent.
	]]
	surfaceDistance: number,
	--[[ Movement multiplier while under. Faster than walking, or burrowing
	     would be a worse way to cross the room than walking. ]]
	speedScale: number,
	--[[ Seconds above ground before it may dive again, so it cannot chain
	     dives and spend the whole fight untargetable. ]]
	cooldown: number,
}

--[[
	A boss's moves (docs/BOSSES.md; the Slime King's from the owner's
	design_handoff_slime_king, 2026-10-23). A boss does not walk and swing:
	it plays its moves in a loop, `Enemies/BossMoves` running each one as a
	timeline and `EnemyManager` resolving what lands. Times are seconds,
	distances studs; `shove` is how far a hit pushes the player.
]]
--[[ Royal Bounce: a telegraphed hop, slam and shockwave, `bounces` times,
     each landing where the target stood at takeoff (no homing), then a
     winded pause that is the punish window. ]]
export type BossBounce = {
	bounces: number,
	windup: number,
	launch: number,
	air: number,
	recover: number,
	winded: number,
	height: number,
	maxRange: number,
	radius: number,
	damage: number,
	shove: number,
	shockRadius: number,
}

--[[ Slime Lash: an arm thrown down a lane that tracks the target for
     `track`, then locks; a hit grabs the first player in it, pulls the boss
     to them and ends in a chest bump. One lash per arm in `arms`. ]]
export type BossLash = {
	arms: { string },
	wind: number,
	track: number,
	strike: number,
	hold: number,
	retract: number,
	reach: number,
	minReach: number,
	width: number,
	damage: number,
	shove: number,
	pull: number,
	bump: number,
	bumpDamage: number,
	bumpShove: number,
	recover: number,
	stopDistance: number,
	--[[ For a body that plays clips (`BossClips`): studs from the feet to
	     the chain's root (the shoulder it is thrown from), and to its fist
	     when the lane is `reach` long, as the clips draw them. A shorter
	     lane shortens the chain from its root (`BossMoves.chainScale`), so
	     the fist always lands as near the lane's end as at full reach. ]]
	chainRoot: number?,
	chainReach: number?,
}

--[[ The clip a boss's body plays in each phase of a move, for a body that
     carries its own clips (an imported Claude Design rig, `Config/
     ModelClips`): `idle` between moves, `Bounce` by phase, `Lash` by arm
     then phase. Phases that share a clip play it once across both. ]]
export type BossClips = {
	idle: string,
	Bounce: { [string]: string },
	Lash: { [string]: { [string]: string } },
	Spin: { [string]: string }?,
}

--[[ Web Walker (the Broodmother; owner, 2026-10-25, concept sheet
     `assets/concepts/blocky/broodmother_web_walker_concept.png`): she
     raises a web `radius` studs round her, warned for `windup`, that spins
     clockwise once every `period` seconds for `spin`, then snaps and leaves
     her slumped for `broken`. Under the web hurts; outside it `spokes` arms
     `width` wide reach on to `reach` and sweep the floor, so the player
     walks round with them, like a horse in a horse walker. A player is hit
     at most every `hitEvery`, for `damage`, and pushed `shove` (out from
     under the web, or on round with an arm). `holdSpan` is the length of
     the clip she holds while it spins, so that loop keeps its own pace;
     `height` is where the web hangs over the floor (drawn only). First she
     scuttles to the middle of the room at `travelSpeed` (owner, 2026-10-25:
     "go the middle of the arena every time"), taking at least `travelMin`. ]]
export type BossSpin = {
	travelSpeed: number,
	travelMin: number,
	windup: number,
	spin: number,
	broken: number,
	recover: number,
	spokes: number,
	radius: number,
	reach: number,
	width: number,
	period: number,
	damage: number,
	hitEvery: number,
	shove: number,
	holdSpan: number,
	height: number,
}

--[[ The Old Tollcrab's Toll Wave (owner, 2026-11-07): he plants his bell
     and rings it; a ring `band` studs thick rolls out from him at `speed`
     to `reach`, through cover, with one gap `gap` degrees wide lit on the
     floor through the `windup`. Stand in the gap or beyond `reach`. The
     gap is set `gapFrom` to `gapTo` degrees round from the player, so
     they must move but can. Enraged, a second ring follows `pairDelay`
     later, its gap `pairTurn` degrees round from the first. Then the
     bell is `stuck` in the floor (at least until the rings are done). ]]
export type BossToll = {
	windup: number,
	speed: number,
	reach: number,
	band: number,
	gap: number,
	gapFrom: number,
	gapTo: number,
	pairDelay: number,
	pairTurn: number,
	damage: number,
	shove: number,
	stuck: number,
	recover: number,
}

--[[ Echo Mark: he raps his bell at the player `marks` times, `every`
     seconds apart; each rap drops a glowing ring of `radius` under
     their feet that strikes `delay` later. Enraged, each rap drops a
     second mark where they will be in `lead` seconds. ]]
export type BossEcho = {
	windup: number,
	marks: number,
	every: number,
	delay: number,
	radius: number,
	lead: number,
	damage: number,
	shove: number,
	recover: number,
}

--[[ Crab Scuttle: he pulls into his bell and turns side-on for `windup`,
     then zigzags: `dashes` short sideways darts at `speed`, `between`
     seconds apart. Each has its own lane `width` wide, marked at where the
     player is then and `overshoot` past them, at most `range` and stopped
     by a wall or house; each hits once. The last ends in a crash,
     `stunned` there with his shell open: the punish window. ]]
export type BossScuttle = {
	windup: number,
	dashes: number,
	between: number,
	speed: number,
	range: number,
	overshoot: number,
	width: number,
	damage: number,
	shove: number,
	stunned: number,
	recover: number,
}

export type BossChase = {
	speed: number,
	stopDistance: number,
	clip: string,
}

--[[
	The Tempest Roc's moves (`Enemies/RocMoves`; docs/WINDSWEPT-CLIFFS.md).
	Distances in studs, times in seconds, damage before the stage's own
	multiplier, as every boss's.
]]
export type BossRocDive = {
	--[[ Rising behind a lane drawn through the player to the wall. ]]
	windup: number,
	width: number,
	speed: number,
	damage: number,
	--[[ Whoever it crosses is thrown this far out of the lane, sideways. ]]
	shove: number,
	--[[ Standing where it lands: the punish window. ]]
	landed: number,
}
export type BossRocGust = {
	windup: number,
	--[[ The cone's length, and its full angle in degrees. ]]
	reach: number,
	angle: number,
	--[[ Everyone in it is blown this far away from it. No damage: on the
	     cliffs the edge does the damage. ]]
	push: number,
	blow: number,
	recover: number,
}
export type BossRocSwipe = {
	windup: number,
	reach: number,
	angle: number,
	damage: number,
	shove: number,
	recover: number,
}
export type BossRocStorm = {
	--[[ Climbing out of reach; the drop back down. ]]
	rise: number,
	drop: number,
	--[[ Studs up while circling, where nothing can hit it. ]]
	height: number,
	--[[ Each bolt's ring is drawn this long before it strikes. ]]
	warn: number,
	radius: number,
	damage: number,
	--[[ The pattern: a line of `line` through the player, then a ring of
	     `ring` round them, then `chase` bolts each on where they stand,
	     `every` apart. ]]
	line: number,
	spacing: number,
	ring: number,
	ringRadius: number,
	chase: number,
	every: number,
	--[[ Landed after the storm, out of breath: the phase's punish window. ]]
	recover: number,
}
export type BossRoc = {
	dive: BossRocDive,
	gust: BossRocGust,
	swipe: BossRocSwipe,
	storm: BossRocStorm,
}

--[[
	Rimeheart's moves (`Enemies/RimeMoves`; docs/FROSTPEAK-PASS.md).
	Distances in studs, times in seconds, damage before the stage's own
	multiplier, as every boss's.
]]
export type BossRimeRoll = {
	--[[ Packing the snowball behind a lane drawn through the player to the
	     wall. ]]
	windup: number,
	--[[ The ball's width as it leaves his hands, and at the lane's end: it
	     grows as it rolls. The lane is drawn at `grown`. ]]
	width: number,
	grown: number,
	speed: number,
	damage: number,
	--[[ Whoever it rolls over is thrown this far out of the lane, sideways. ]]
	shove: number,
	--[[ Seconds the lane it rolled stays ice. ]]
	ice: number,
	recover: number,
}
export type BossRimePound = {
	windup: number,
	--[[ The ring round him: whoever is in it is hit, and its floor is ice
	     for `ice` seconds. ]]
	radius: number,
	damage: number,
	ice: number,
	--[[ His fists stuck in the ground: the punish window. ]]
	stuck: number,
}
export type BossRimeFist = {
	windup: number,
	--[[ The arc's length, and its full angle in degrees. ]]
	reach: number,
	angle: number,
	damage: number,
	--[[ Seconds whoever it hits stays chilled (`Balance.Chill`). ]]
	chill: number,
	shove: number,
	recover: number,
}
export type BossRimeIcefall = {
	--[[ His arms going up, before the first icicle is marked. ]]
	raise: number,
	--[[ Each icicle's ring is drawn this long before it lands. ]]
	warn: number,
	radius: number,
	damage: number,
	--[[ The pattern: a line of `line` through the player, then a ring of
	     `ring` round them, then `chase` icicles each on where they stand,
	     `every` apart. ]]
	line: number,
	spacing: number,
	ring: number,
	ringRadius: number,
	chase: number,
	every: number,
	--[[ The ring's icicles stay standing as pillars this long: cover that
	     stops shots both ways, `pillarSize` studs square, until it melts
	     or his next Snowball Roll smashes it. ]]
	pillar: number,
	pillarSize: number,
	--[[ While they fall his heart is open: every hit on him does this many
	     times its damage. The phase's punish window. ]]
	open: number,
	recover: number,
}
export type BossRime = {
	roll: BossRimeRoll,
	pound: BossRimePound,
	fist: BossRimeFist,
	icefall: BossRimeIcefall,
}

export type EnemyBoss = {
	--[[ What the boss bar calls it. ]]
	title: string,
	bounce: BossBounce,
	lash: BossLash,
	--[[ Seconds it rests after each move; the moves loop Bounce, Lash
	     unless `loop` names its own order. ]]
	restAfterBounce: number,
	restAfterLash: number,
	restAfterSpin: number?,
	loop: { string }?,
	--[[ Web Walker, for a boss whose `loop` has "Spin". ]]
	spin: BossSpin?,
	--[[ Set for a boss that runs at the player between moves (her rests
	     and her opening) instead of standing still: `speed` studs a
	     second, stopping `stopDistance` from the player, playing `clip`. ]]
	chase: BossChase?,
	--[[ Seconds before its first move, once it has arrived. ]]
	opening: number,
	--[[ Set when the body plays its own clips; nil for a body the server
	     poses (`Enemies/BossBody`). ]]
	clips: BossClips?,
	--[[ Her lash is a web (the Broodmother): the client draws a silk strand
	     and a web splat (`Fx/BroodWebFx`) in place of the Slime King's
	     slime, and no goo. ]]
	web: boolean?,
	--[[ It plays `clip` for `windup` seconds, then `count` of `into` drop
	     round it — on a move count (`every`, the Broodmother's clutches) or
	     as its health falls through fractions of its max (`atFractions`,
	     King Bloblin's thirds). ]]
	summon: BossSummon?,
	--[[ Grandmother Gulp's own moves (`Enemies/BossMoves`): Spore Spit,
	     Belly Slide and Big Gulp, for a boss whose `loop` names them, and
	     The Bog Rises at a fraction of her health. ]]
	spit: BossSpit?,
	slide: BossSlide?,
	gulp: BossGulp?,
	flood: BossFlood?,
	--[[ Seconds it rests after a move of each kind, for the kinds above;
	     the `restAfter*` fields cover the King's. ]]
	restAfter: { [string]: number }?,
	--[[ Fractions of max health where its fight changes, for a boss with
	     no health-driven summon: each one crossed is a notch on the boss
	     bar and a roar (`roar` seconds) before its next move. ]]
	notches: { number }?,
	roar: number?,
	--[[ The Old Tollcrab's own moves ("Toll", "Echo", "Scuttle" in his
	     `loop`), and the share of his health at which he enrages (paired
	     rings, double marks). ]]
	toll: BossToll?,
	echo: BossEcho?,
	scuttle: BossScuttle?,
	enrageAt: number?,
	--[[ The Tempest Roc's own fight (`Enemies/RocMoves`, docs/
	     WINDSWEPT-CLIFFS.md): Dive Line, Wing Gust, Talon Swipe and, from
	     `enrageAt` down, the Storm. ]]
	roc: BossRoc?,
	--[[ Rimeheart's own fight (`Enemies/RimeMoves`, docs/
	     FROSTPEAK-PASS.md): Snowball Roll, Ground Pound, Ice Fist and, from
	     `enrageAt` down, the Icefall. ]]
	rime: BossRime?,
}

--[[ Spore Spit: her throat swells for `swell` seconds while `globs`
     circles are marked (one where the target stood, the rest `spread`
     studs either side of it), then she spits, and each glob takes
     `flight` seconds to land: `damage` to anyone in its `radius`, then a
     spore cloud (`cloud*`) that hangs there. She pants open-mouthed for
     `pant` seconds after: the punish window. ]]
export type BossSpit = {
	globs: number,
	spread: number,
	swell: number,
	flight: number,
	pant: number,
	radius: number,
	damage: number,
	cloudRadius: number,
	cloudLinger: number,
	cloudEvery: number,
	cloudDamage: number,
}

--[[ Belly Slide: she braces for `brace` seconds behind a lane marked
     from her to the wall past the target (`maxLength` at most, as wide as
     she is), then flops on her belly and slides down it at `speed`:
     `damage` and a `shove` out of the way to anyone she touches, and a
     slime trail `trailWidth` across behind her that hurts
     (`trailDamage` every `trailEvery`) for `trailLinger` seconds. Stuck
     flat for `stuck` seconds at the end (the punish window), then
     `rise` to get up. ]]
export type BossSlide = {
	brace: number,
	--[[ Studs across the lane she slides down: her own width. ]]
	width: number,
	speed: number,
	maxLength: number,
	damage: number,
	shove: number,
	trailWidth: number,
	trailLinger: number,
	trailEvery: number,
	trailDamage: number,
	stuck: number,
	rise: number,
}

--[[ Big Gulp: her mouth opens for `open` seconds behind a cone marked in
     front of her (`reach` long, `halfAngle` radians either side), then
     she inhales for `inhale`: anyone in the cone is dragged toward her
     mouth at `pull` studs a second (slower than walking, so stepping out
     sideways works). Reaching her mouth (`mouth` studs from it) is being
     swallowed: `damage`, spat `spit` studs away, and the inhale ends.
     She burps and gasps for `burp` seconds after: the punish window.
     Only once her health is below `fromFraction`. ]]
export type BossGulp = {
	open: number,
	inhale: number,
	burp: number,
	reach: number,
	halfAngle: number,
	pull: number,
	mouth: number,
	damage: number,
	spit: number,
	fromFraction: number,
}

--[[ The Bog Rises: when her health falls through `atFraction`, poison
     floods in from the room's edges over `rise` seconds, to `inset`
     studs in from the side walls (X) and the end walls (Y), and stays
     until she dies: `damage` every `every` seconds to anyone in it. ]]
export type BossFlood = {
	atFraction: number,
	rise: number,
	inset: Vector2,
	every: number,
	damage: number,
}

export type BossSummon = {
	into: EnemyConfig,
	count: number,
	--[[ After every `every`th move finished. Nil for a summon driven by
	     health instead. ]]
	every: number?,
	--[[
		Fractions of max health: the summon is owed each time the boss's
		health falls through one of these, exactly once each per boss
		(`Util/BossThresholds`, `Enemies/EnemyManager`). Order does not
		matter and the boss bar segments itself from the count
		(`UI/BossBar`, drawing only).

		A blow that crosses two at once owes both, so it drops `count` per
		crossing: `EnemyManager` banks the crossings rather than the fact of
		one.
	]]
	atFractions: { number }?,
	clip: string,
	windup: number,
}

--[[
	A lunge: the enemy winds up where it stands, locks the direction to its
	target, then bolts down that line at `speed` for `distance` studs,
	striking the player once if it touches them on the way. Stopped short
	by cover. The counterplay is the same as a locked shot's: read the tell
	and step out of the line before it goes.

	An archetype can have several, chosen by how far away the player is
	(`minRange`..`maxRange`); they share its `attackCooldown`, which starts
	when the wind-up does.
]]
export type EnemyLunge = {
	minRange: number,
	maxRange: number,
	--[[ Seconds of wind-up, standing still, before it goes. ]]
	telegraph: number,
	tell: EnemyTell,
	distance: number,
	--[[ Studs a second while lunging. ]]
	speed: number,
	--[[ Multiplier on `attackDamage` for a hit during this lunge. ]]
	damageScale: number,
	--[[ Studs a player it hits is knocked on along its line (the Cliff
	     Goat's charge). Nil knocks nobody. ]]
	shove: number?,
	--[[ Seconds it stands dazed, shaking its head, when cover stops it
	     short: the Cliff Goat's punish window. Nil walks straight on. ]]
	dazed: number?,
	--[[ A dive at a marked spot, for a flyer (the Harpy, the Storm Roc):
	     the spot under the player is marked with a ring this many studs
	     round for the wind-up, then it flies straight there over any cover,
	     touching nobody on the way, and hits everyone inside the ring as it
	     lands. `distance` is then only the most it will cover. Nil is a
	     charge down a line, which is every other lunge. ]]
	spot: number?,
	--[[ It fires its archetype's `shot` from where the dive lands (the
	     Storm Roc's fan of feathers). ]]
	volley: boolean?,
	--[[ A `spot` that is thrown, not flown to (the Yeti's snowball, docs/
	     FROSTPEAK-PASS.md): it stays where it stands, and the hit lands on
	     the mark this many seconds after the wind-up ends, the time the
	     snowball is in the air. The mark stays down until it lands. ]]
	lob: number?,
	--[[ A `spot` round its own feet (the Frost Golem's stomp): the ring is
	     marked where it stands, and it lands there without moving. ]]
	inPlace: boolean?,
	--[[ Seconds the floor inside a landed `spot` stays ice
	     (`Arena/IcePatches`, `Balance.Ice`). Nil leaves the floor alone. ]]
	ice: number?,
	--[[ Seconds whoever a landed `spot` hits stays chilled
	     (`Balance.Chill`). Nil chills nobody. ]]
	chill: number?,
}

export type EnemyConfig = {
	displayName: string,
	health: number,
	moveSpeed: number,
	attackRange: number,
	attackDamage: number,
	attackCooldown: number,
	knockback: number,
	hitboxSize: Vector3,
	color: Color3,
	xpReward: number,
	--[[
		Degrees per second the enemy can turn to face its target.

		Without a limit every enemy snapped to face the player every frame,
		which on a three-stud Charger is invisible and on a Bulwark with a
		shield wider than its body looks like the whole slab is copying the
		player's movements — it swung 315 degrees in three seconds while the
		player strafed past it. A turn rate is also what makes weight read:
		big things should come round slowly.

		Facing is presentation only. Every shot is aimed separately at the
		target, so this never makes an enemy easier or harder to dodge.
	]]
	turnRate: number,
	shot: EnemyShot?,
	burrow: EnemyBurrow?,
	split: EnemySplit?,
	--[[ A cloud of spores where it dies (`EnemyBurst`). ]]
	burst: EnemyBurst?,
	boss: EnemyBoss?,
	--[[ Lunging attacks, in place of the plain melee hit. ]]
	lunges: { EnemyLunge }?,
	--[[ A flyer (the Windswept Cliffs' Harpy and Storm Roc): it crosses
	     cover and gaps in a straight line, held only by the room's walls,
	     and has no bite of its own -- its lunges, dives at a marked spot,
	     are its attacks. Its hitbox stays on the floor, so every arrow still
	     meets it; its model draws it hovering over its own shadow. ]]
	flies: boolean?,
	--[[ A training dummy (the Studio sandbox, `Config/Sandbox`): it stands
	     still, never attacks, and every hit refills its health, so it is
	     struck for as long as anyone likes and never dies. ]]
	dummy: boolean?,
	--[[ A secret (`Config/Secrets`, `Run/Secrets`): "Flee" runs from the
	     nearest player (the Golden Bloblin); "Still" stands where it was put
	     and cannot be shoved (the cracked rock, the hidden chest), and is a
	     target only while a player is within `near` studs, though a stray
	     shot still hits it. Neither attacks, is counted in its fight
	     (`EnemyManager.aliveCount`), is pushed by or pushes other enemies,
	     or has a NEW ENEMY! screen. ]]
	secret: string?,
	near: number?,
}

local meleeCharger: EnemyConfig = {
	displayName = "Charger",
	--[[ Quick: it commits to a direction and turns hard to keep it. ]]
	turnRate = 540,
	health = 300,
	moveSpeed = 6.9,
	-- Studs from the player at which it lands a hit.
	attackRange = 4,
	attackDamage = 56,
	attackCooldown = 1,
	-- Studs the enemy is shoved back per hit taken.
	knockback = 3,
	--[[ The Moss Slime's own shape: 3 wide and deep, 2.2 tall — a squat
	     jelly, not the 5-stud box every archetype used to share. Arrows fly
	     low enough to meet it (`Projectile.height`). ]]
	hitboxSize = Vector3.new(3, 2.7, 2.6),
	color = Color3.fromRGB(226, 52, 56),
	xpReward = 10,
	--[[ Melee: closes to attackRange and swings. A ranged archetype sets
	     `shot` instead and keeps its distance. ]]
	shot = nil,
}

--[[
	The Baby Slime (the owner's updated slimes, 2026-10-23): one of the four
	babies that ride in a Brood Slime's moss, on its own. Small, quick and
	frail; it only ever arrives by a Brood Slime splitting.
]]
local babySlime: EnemyConfig = {
	displayName = "BabySlime",
	--[[ Small, so it turns quickest of all. ]]
	turnRate = 600,
	--[[ Half a Moss Slime's: two arrows. ]]
	health = 150,
	moveSpeed = 7.8,
	attackRange = 3.4,
	attackDamage = 40,
	attackCooldown = 1,
	knockback = 3.5,
	--[[ Its model ×2 is 2.5 across and 1.24 tall; the box is 1.5 tall so
	     arrows at `Projectile.height` meet it. ]]
	hitboxSize = Vector3.new(2.5, 1.5, 2.5),
	color = Color3.fromRGB(127, 203, 36),
	xpReward = 5,
	shot = nil,
}

--[[
	Elite melee: the Brood Slime (docs/ENEMIES-AND-ARENAS.md's Act 1 elite).
	A big, slow Moss Slime with four babies riding in its moss, and when it
	dies it splits like Zac's Cell Division — into Moss Slimes, thrown clear
	in arcs (`Balance.Split`). A slow body that becomes four quick threats:
	the lesson is finishing what you start.
]]
local broodSlime: EnemyConfig = {
	displayName = "BroodSlime",
	--[[ Heavier than a Moss Slime, lighter than a Bulwark. ]]
	turnRate = 240,
	--[[ Six arrows, then the four slimes it becomes, one per baby. ]]
	health = 600,
	moveSpeed = 4.5,
	attackRange = 4.6,
	attackDamage = 56,
	attackCooldown = 1.3,
	knockback = 1.5,
	--[[ Its model's own shape, 4.1 × 3.4 × 4.1. ]]
	hitboxSize = Vector3.new(4.0, 4.6, 3.5),
	color = Color3.fromRGB(226, 52, 56),
	xpReward = 20,
	shot = nil,
	--[[ Four, one per baby, like Zac; at half a Moss Slime's health each
	     (owner, 2026-10-22: Level 1 was too hard). ]]
	--[[ Four Baby Slimes, one per baby in its moss (owner's updated model,
	     2026-10-23); they were Moss Slimes at half health. ]]
	split = { into = babySlime, count = 4, health = 1 },
}

--[[
	Spread ranged. Stands off and fires a fan of slow projectiles, which the
	player walks through the gaps of. The counterplay it teaches is "find the
	gap, move through it" — so the arc stays wide enough to read and the
	projectiles slow enough to dodge on a phone.
	See docs/RESEARCH-archero.md §4.
]]
local spreadShooter: EnemyConfig = {
	displayName = "Spitter",
	--[[ Moderate: it stands off and tracks. ]]
	turnRate = 360,
	health = 240,
	moveSpeed = 4.8,
	--[[ Ranged enemies treat attackRange as the distance they want to hold,
	     not the distance they close to. ]]
	attackRange = 13.3,
	attackDamage = 45,
	--[[ 2.2, then 3 (owner, 2026-10-22: "make the spitter fire every 3
	     seconds"). ]]
	attackCooldown = 3,
	knockback = 3,
	--[[ The Splitter Spitter's own shape (its model, 3 × 3.6 × 3), not the
	     shared 5-stud box; arrows at `Projectile.height` meet it. ]]
	hitboxSize = Vector3.new(3, 3.2, 3),
	color = Color3.fromRGB(70, 206, 236),
	xpReward = 14,
	shot = {
		look = "Seed",
		--[[ Two, either side of the aim (owner, 2026-10-22: "only fire two
		     projectiles"). Was three, one down the centre; standing still
		     in its line is now safe for a moment, moving through the gap is
		     the answer. ]]
		count = 2,
		-- Radians between neighbouring projectiles in the fan.
		spread = math.rad(18),
		--[[
			Measured: Archero 2's slow purple orbs, tracked across 1.5 s of
			footage with the camera's drift taken out, travel 0.27–0.40
			room-widths a second — about 12 studs/s here, inside the 8–20
			band the teardown asks for. Rescaling with the room had pushed
			this down to 4, where an orb crawled.

			Lifetime keeps the reach it had (16 studs), so the speed is the
			only thing that changed. Then ×1.5 with everything else on the
			owner's ask (2026-10-22), reach still 16.
		]]
		--[[ 18 after the ×1.5, then three quarters of that at playtest
		     (owner, 2026-10-22: "the spitter's projectiles are a bit too
		     fast"). ]]
		speed = 13.5,
		--[[ Reach: the whole room, corner to corner (35 × 58, about 68
		     studs), so a seed reaches the player wherever they stand
		     (owner, 2026-10-22: "make sure the spitter projectiles can
		     reach the player"). Was 16. ]]
		lifetime = 70 / 13.5,
		--[[ Seconds of wind-up before the volley leaves, so the player reacts
		     to the tell rather than to the projectile. ]]
		telegraph = 0.45,
		tell = "Flash",
		--[[ Re-aims as it fires. Against a fan the counterplay is to keep
		     moving, so letting it track rewards exactly that. ]]
		locksAim = false,
		--[[ Fires from anywhere in the room, so it opens up as soon as it
		     has landed (owner: "it fires from when it spawns") rather than
		     after walking in to `attackRange`, which is still where it
		     holds. ]]
		range = 70,
	},
}

--[[
	Line ranged. Telegraphs with a drawn line, then fires one fast shot down
	it. The counterplay is not "move" but "read the line and step off it" —
	which only works because the aim locks when the wind-up begins.

	Low health and slow movement on purpose: it is a threat you answer by
	repositioning, and it should die quickly once you have closed on it.
]]
local _lineSniper: EnemyConfig = {
	displayName = "Lancer",
	--[[ Deliberate: it swings round to line the lance up. ]]
	turnRate = 240,
	health = 200,
	moveSpeed = 3.9,
	attackRange = 18.8,
	attackDamage = 90,
	attackCooldown = 3,
	knockback = 3,
	hitboxSize = Vector3.new(3, 5, 3),
	color = Color3.fromRGB(140, 82, 210),
	xpReward = 16,
	shot = {
		look = "Needle",
		count = 1,
		spread = 0,
		--[[ Fast, unlike the Spitter. The telegraph is the counterplay here,
		     not the flight time — once it fires, it has already hit.
		     Measured against the footage's fast red shot, ~0.8 room-widths
		     a second; one sample, so the least certain number here. ×1.5
		     with everything else (2026-10-22); reach held at 28 studs. ]]
		speed = 42,
		lifetime = 28 / 42,
		--[[ Long, because the whole fight is the player reading this window
		     and moving out of the line inside it. ]]
		telegraph = 0.9,
		tell = "Line",
		locksAim = true,
	},
}

--[[
	Tank. Large, slow and placed to deny space rather than to chase. The
	teardown's note is to treat it as terrain and kill it last, so its job is
	to make a region of the room expensive to stand in — which is a direct tax
	on move-or-shoot.
]]
local tank: EnemyConfig = {
	displayName = "Bulwark",
	--[[ Ponderous. A quarter-turn takes a full second, which is what makes it read as heavy rather than as copying the player. ]]
	turnRate = 90,
	health = 1200,
	moveSpeed = 3.3,
	attackRange = 5,
	attackDamage = 100,
	attackCooldown = 1.6,
	--[[ Barely flinches. Knockback on something this heavy would let a player
	     stall it indefinitely with chip damage. ]]
	knockback = 0.6,
	hitboxSize = Vector3.new(6, 8, 6),
	color = Color3.fromRGB(124, 134, 160),
	xpReward = 30,
	shot = nil,
	burrow = nil,
}

--[[
	Hidden. Dives, crosses the room untargetable, and comes up next to the
	player with a wide fan.

	The pressure it applies is specific: every other archetype can be answered
	by shooting it, and this one cannot while it is moving. It forces the
	player to give up their firing position pre-emptively, on a marker, which
	is the most expensive thing move-or-shoot can ask of them.

	Low health, because it earns its damage by arriving rather than by
	surviving — once it is above ground it should die fast.
]]
local burrower: EnemyConfig = {
	displayName = "Lurker",
	--[[ Moderate, and only ever seen turning above ground. ]]
	turnRate = 360,
	health = 260,
	moveSpeed = 5.7,
	attackRange = 10.1,
	attackDamage = 56,
	attackCooldown = 2.4,
	knockback = 3,
	hitboxSize = Vector3.new(3, 5, 3),
	color = Color3.fromRGB(124, 62, 178),
	xpReward = 20,
	shot = {
		look = "Clod",
		--[[ Wider and denser than the Spitter's: it surfaces at close range,
		     so the fan has to threaten the space around the player rather than
		     a lane across the room. ]]
		count = 5,
		spread = math.rad(24),
		--[[ The same slow-orb family as the Spitter's, measured the same
		     way. Reach held at 13.2 studs. ]]
		speed = 18,
		lifetime = 13.2 / 18,
		--[[ Short. Surfacing *is* the telegraph, and the player has already
		     been given the ground marker to act on. ]]
		telegraph = 0.25,
		tell = "Flash",
		locksAim = false,
	},
	burrow = {
		duration = 2.2,
		--[[ Long enough to walk out of at base move speed, which is what makes
		     the marker a decision rather than a notification. ]]
		surfaceTell = 0.75,
		--[[ Close, but not inside them. It comes up beside the player so the
		     fan covers the space they are standing in. ]]
		surfaceDistance = 3.5,
		speedScale = 2.2,
		cooldown = 3.5,
	},
}

--[[
	The Slime King, Mossy Glade's boss (docs/BOSSES.md §1, the owner's
	design_handoff_slime_king, 2026-10-23). Alone in Level 1's last room.
	His moves are the handoff's, timings as given; damage is rescaled from
	its 100-health Roblox character to this game's 225 (×2.25, then the
	stage's 0.7), and its knockback speeds become `shove` distances.

	About 9.8 studs tall, as the handoff asks: its model ×2, and the
	hitbox fits it (`EnemyDesigns.SlimeKing`). He takes no knockback and
	does not walk; every move he makes is a move.
]]
local slimeKing: EnemyConfig = {
	displayName = "SlimeKing",
	--[[ Turned by his moves, not by walking; as slow as the Bulwark, as
	     big things are. ]]
	turnRate = 90,
	--[[ Twenty Moss Slimes' worth (4,800 at Level 1's 0.8). ]]
	health = 6000,
	moveSpeed = 0,
	attackRange = 0,
	attackDamage = 0,
	attackCooldown = 0,
	knockback = 0,
	hitboxSize = Vector3.new(9.6, 9.6, 8.0),
	color = Color3.fromRGB(127, 203, 36),
	xpReward = 100,
	boss = {
		title = "Slime King",
		bounce = {
			bounces = 3,
			--[[ The red circle shows from the start of the wind-up: 2.45 s
			     of warning before each slam. ]]
			windup = 0.9,
			launch = 0.15,
			air = 1.4,
			recover = 0.55,
			winded = 1.4,
			height = 14,
			maxRange = 22,
			radius = 7,
			damage = 56,
			shove = 7,
			shockRadius = 12,
		},
		lash = {
			arms = { "Arm_R", "Arm_L" },
			wind = 0.8,
			track = 0.4,
			strike = 0.2,
			hold = 0.35,
			retract = 0.45,
			reach = 18,
			minReach = 6,
			width = 3.5,
			damage = 45,
			--[[ Anyone else in the lane is knocked sideways out of it. ]]
			shove = 4,
			pull = 0.38,
			bump = 0.22,
			bumpDamage = 34,
			bumpShove = 9,
			recover = 0.6,
			--[[ The handoff's 5.5, plus the extra half-depth of a king twice
			     its size. ]]
			stopDistance = 7,
			--[[ King Bloblin's chain (`KingBloblin_Fight.glb`'s Lash_Hold), at
			     his 9.6 studs: thrown from about 3.2 studs ahead of his feet,
			     its fist lands 17.1 out down an 18-stud lane. `BossClips.spec`
			     measures both off the clip data. ]]
			chainRoot = 3.2,
			chainReach = 17.1,
		},
		restAfterBounce = 1.5,
		restAfterLash = 1,
		opening = 1,
		--[[
			**Two Brood Slimes at each third of his health** (owner,
			2026-10-28): the bar is segmented in thirds so the next
			threshold is visible coming (`UI/BossBar`), and he crosses
			2/3 and 1/3 once each per fight.

			`Attack` is the one clip of his 22 that the fight did not
			already use, which is exactly why it is the right one: his
			lash wind-ups have been teaching the player all fight that an
			arm going up means a lash down a lane, and borrowing one for a
			summon would lie to them. 1.5 s of wind-up, so its 3 s of
			motion plays at double pace (`ModelClipSpan`) rather than the
			3x a shorter beat would need, and so two slimes landing is
			warned of as plainly as a slam is.

			The Brood Slime is the glade's elite, which splits into four
			Baby Slimes on death: two of them at a third is a real turn in
			the fight without burying the arena.
		]]
		--[[ Cast, like the Endless lists below: a nested literal that
		     leaves an optional field out is not *exactly* its type, and the
		     type checker holds a table property to exactly. ]]
		summon = {
			into = broodSlime,
			count = 2,
			atFractions = { 2 / 3, 1 / 3 },
			clip = "Attack",
			windup = 1.5,
		} :: BossSummon,
		--[[ King Bloblin's 22 clips (the owner's King Bloblin Fight,
		     2026-10-24), on the beats of the moves above. The wind-up plays
		     across tracking and the lock; the chest bump across the lean and
		     the release. ]]
		clips = {
			idle = "Idle",
			Bounce = {
				windup = "Bounce_Windup",
				launch = "Bounce_Launch",
				air = "Bounce_Air",
				recover = "Bounce_Land",
				winded = "Winded",
			},
			Lash = {
				Arm_R = {
					track = "Lash_Wind_R",
					aimed = "Lash_Wind_R",
					strike = "Lash_Strike",
					slap = "Lash_Hold",
					retract = "Lash_Retract",
					pull = "Lash_Pull",
					lean = "Lash_ChestBump",
					release = "Lash_ChestBump",
					settle = "Lash_Recover",
				},
				Arm_L = {
					track = "Lash_Wind_L",
					aimed = "Lash_Wind_L",
					strike = "Lash_Strike_L",
					slap = "Lash_Hold_L",
					retract = "Lash_Retract_L",
					pull = "Lash_Pull_L",
					lean = "Lash_ChestBump_L",
					release = "Lash_ChestBump_L",
					settle = "Lash_Recover_L",
				},
			},
		},
	},
}

--[[
	Act 1, area 2: Thornwood (the owner's blocky models, Claude Design,
	2026-10-23 to 25). Each plays its own clips (`Config/ModelClips`):
	Idle and Move as it walks, `Attack wind-up` on its tell, `Death` as it
	falls. Each takes the nearest Mossy Glade enemy's behaviour, so Level 2
	adds bodies before it adds rules.

	The Bramble Boar: a charger that never just walks up and gores. From
	across the room it charges down a locked line; up close it dashes.
]]
local brambleBoar: EnemyConfig = {
	displayName = "BrambleBoar",
	--[[ Longer than the Wilf, so no quicker to turn; its charges snap it
	     onto their line regardless. ]]
	turnRate = 240,
	health = 320,
	moveSpeed = 5.7,
	attackRange = 5,
	attackDamage = 58,
	attackCooldown = 2,
	knockback = 2.5,
	--[[ Its model ×3.4: 3 across, 2.7 tall, 3.8 snout to tail. ]]
	hitboxSize = Vector3.new(3, 2.7, 3.8),
	color = Color3.fromRGB(150, 98, 60),
	xpReward = 16,
	shot = nil,
	lunges = {
		{
			minRange = 0,
			maxRange = 7,
			telegraph = 0.45,
			tell = "Flash" :: EnemyTell,
			distance = 6,
			speed = 28,
			damageScale = 0.8,
		},
		--[[ The charge: it flashes as it paws the ground (its wind-up
		     clip), then goes most of the room's length. ]]
		{
			minRange = 7,
			maxRange = 20,
			telegraph = 0.8,
			tell = "Flash" :: EnemyTell,
			distance = 17,
			speed = 24,
			damageScale = 1.25,
		},
	},
}

--[[ The Burr Thistle: Thornwood's Spitter, three burrs in a fan from
     anywhere in the room. Its burrs are the Spitter's seeds until the burr
     is modelled. ]]
local burrThistle: EnemyConfig = {
	displayName = "BurrThistle",
	turnRate = 360,
	health = 260,
	moveSpeed = 4.5,
	attackRange = 13.3,
	attackDamage = 45,
	attackCooldown = 3,
	knockback = 3,
	--[[ Its model ×2: 3.2 across, 3.8 tall, 2.4 deep. ]]
	hitboxSize = Vector3.new(3.2, 3.8, 2.4),
	color = Color3.fromRGB(150, 70, 170),
	xpReward = 14,
	shot = {
		look = "Burr",
		count = 3,
		spread = math.rad(20),
		--[[ One burr per "ptoo" of its spit (`enemy_thistle_spit`, round
		     18 take A: three, 0.06 s apart), so they leave in time with it
		     (owner, 2026-10-25: "there should be a small delay consistent
		     with the delay in the sounds for each shot"). ]]
		every = 0.06,
		speed = 13.5,
		lifetime = 70 / 13.5,
		telegraph = 0.5,
		tell = "Flash",
		locksAim = false,
		range = 70,
	},
}

--[[ A Boarlet: one of the piglets a Bramble Sow drops as it dies. The
     Sow's own model at about half its size; quick and frail. ]]
local boarlet: EnemyConfig = {
	displayName = "Boarlet",
	turnRate = 600,
	health = 150,
	moveSpeed = 7.5,
	attackRange = 3.4,
	attackDamage = 40,
	attackCooldown = 1,
	knockback = 3.5,
	--[[ The Sow's box ×0.55. ]]
	hitboxSize = Vector3.new(2.15, 2.25, 3),
	color = Color3.fromRGB(150, 98, 60),
	xpReward = 5,
	shot = nil,
}

--[[ The Bramble Sow: Thornwood's Brood Slime. Big and slow, and when it
     dies three Boarlets tumble out of its brambles: its brambles burst as
     it falls (DropBoarlets) and each Boarlet somersaults out curled up
     (Tumble), both its own clips (owner, 2026-10-25: the slime split did
     not fit her). ]]
local brambleSow: EnemyConfig = {
	displayName = "BrambleSow",
	turnRate = 220,
	health = 650,
	moveSpeed = 4.2,
	attackRange = 5,
	attackDamage = 60,
	attackCooldown = 1.3,
	knockback = 1.5,
	--[[ Its model ×3.6: 3.9 across, 4.1 tall, 5.4 long. ]]
	hitboxSize = Vector3.new(3.9, 4.1, 5.4),
	color = Color3.fromRGB(150, 98, 60),
	xpReward = 22,
	shot = nil,
	split = {
		into = boarlet,
		count = 3,
		health = 1,
		clip = "DropBoarlets",
		pieceClip = "Tumble",
	},
}

--[[ The Bramble Lurker: Thornwood's burrower. It dives, travels under the
     floor, comes up beside the player on a marked spot (`Emerge`) and
     sprays thorns. ]]
local brambleLurker: EnemyConfig = {
	displayName = "BrambleLurker",
	--[[ Bigger than the Wilf, so no quicker to turn. ]]
	turnRate = 240,
	health = 280,
	moveSpeed = 5.7,
	attackRange = 10.1,
	attackDamage = 56,
	attackCooldown = 2.4,
	knockback = 3,
	--[[ Its model ×1.6, its dirt mound and all: 4.5 across, 3.3 tall. ]]
	hitboxSize = Vector3.new(4.5, 3.3, 4.5),
	color = Color3.fromRGB(110, 140, 60),
	xpReward = 20,
	shot = {
		look = "Thorn",
		count = 5,
		spread = math.rad(24),
		speed = 18,
		lifetime = 13.2 / 18,
		telegraph = 0.3,
		tell = "Flash",
		locksAim = false,
	},
	burrow = {
		duration = 2.2,
		surfaceTell = 0.75,
		surfaceDistance = 3.5,
		speedScale = 2.2,
		cooldown = 3.5,
	},
}

--[[
	A Thornling: one of the spiderlings the Broodmother drops round her
	(`EnemyBoss.summon`; the owner's Claude Design "Thornling 3D model",
	2026-10-25). Small, quick and frail, a Boarlet's health: it scuttles in
	and bites. Its model ×2.4: 2.4 across, 1.8 tall, 1.85 deep.
]]
local thornling: EnemyConfig = {
	displayName = "Thornling",
	turnRate = 600,
	health = 130,
	moveSpeed = 8.1,
	attackRange = 3.2,
	attackDamage = 34,
	attackCooldown = 1,
	knockback = 3.5,
	hitboxSize = Vector3.new(2.4, 1.8, 1.85),
	color = Color3.fromRGB(110, 70, 160),
	xpReward = 4,
	shot = nil,
}

--[[
	The Hollow Fisherman, Drowned Village's caster (docs/ENEMIES-AND-ARENAS.md,
	"3. Drowned Village"; its NEW ENEMY! card already reads "Casts its hook
	and reels you in. Dodge the line and keep your distance!").

	It is the Spitter's shape of enemy -- it holds a distance and fires --
	with one difference that is the whole of it: the hook pulls. One slow
	cast down a locked line, drawn before it leaves, and whoever it catches
	is dragged back along that line toward the rod. A ranged enemy that
	closes the distance for you is the counterweight to "keep your distance":
	the answer is not to back away further, it is to not be on the line.

	**It is not in any room yet** (`Benched` below): Drowned Village has no
	arena and no stages, so it has nowhere to stand. Everything about it is
	built and it spawns in Studio.

	PLACEHOLDER NUMBERS until the owner plays it. Area 3 sits past Thornwood,
	so its health is above the Burr Thistle's and its damage near the
	Spitter's; the reel is 6 studs, under half the 13.5 it fires from, so a
	catch costs ground but never lands you on top of it.
]]
local hollowFisherman: EnemyConfig = {
	displayName = "HollowFisherman",
	--[[ Slow to come round: it is a standing caster, not a tracker. ]]
	turnRate = 240,
	health = 520,
	moveSpeed = 4.4,
	--[[ Ranged: the distance it wants to hold, not one it closes to. ]]
	attackRange = 13.5,
	attackDamage = 52,
	attackCooldown = 3.4,
	knockback = 3,
	--[[ Its model at 3.20x, the most that fits: 2.99 across, 3.16 tall and
	     2.34 deep, stood on the floor (`EnemyDesigns`). A standing figure,
	     so taller than it is deep. ]]
	hitboxSize = Vector3.new(3.2, 3.6, 2.8),
	color = Color3.fromRGB(120, 196, 206),
	xpReward = 22,
	shot = {
		look = "Bobber",
		--[[ One hook, never a fan: a line with a gap in it is not a line. ]]
		count = 1,
		spread = 0,
		--[[ Slower than the Spitter's seeds (13.5): a hook you cannot see
		     coming is a grab, and the whole shot is the line it draws. ]]
		speed = 11,
		--[[ 18 studs of reach, past the 13.5 it fires from, so backing off
		     a step is not an escape by itself. ]]
		lifetime = 18 / 11,
		telegraph = 0.85,
		tell = "Line" :: EnemyTell,
		--[[ Locked, as a `Line` must be: the line it draws is where the
		     hook goes, so stepping off it is the answer. ]]
		locksAim = true,
		--[[ The reel. Less than half the distance it fires from, so being
		     caught costs ground and never puts you inside its swing. ]]
		reel = 6,
	},
}

--[[
	The Old Tollcrab, the Drowned Village's boss (docs/BOSSES.md §3): a
	giant hermit crab in a sunken bronze bell. Alone in the village's last
	room, the Toll Gate. One textured Tripo mesh (`crab_arena_3`, in the
	owner's place at `ServerStorage.Imports`), posed whole by
	`Enemies/BossBody` as Grandmother Gulp is, with one claw thrown as the arm.

	His own fight (owner, 2026-11-07: Gulp's and his first moves were King
	Bloblin's, "give me unique moves"), `Enemies/BossMoves`:
	- **Toll Wave** (`toll`): he plants the bell and rings it; one bronze
	  ring rolls out through the houses with one lit gap to stand in.
	- **Echo Mark** (`echo`): three raps, each dropping a glowing ring
	  under the player that strikes a beat later.
	- **Crab Scuttle** (`scuttle`): into the bell, then a zigzag of three
	  short sideways dashes, each down its own marked lane, then stunned
	  with his shell open.
	- **The Drowned Rise** at half health (`enrageAt`, `summon`): Hollow
	  Fishermen until the Drowned Zombie is modelled; from then on the
	  rings come in pairs and each rap drops two marks.
	`bounce` and `lash` are not in his loop (every boss carries them).

	PLACEHOLDER NUMBERS until the owner plays him: a step below Gulp, as
	his stage is a step below hers.
]]
local oldTollcrab: EnemyConfig = {
	displayName = "OldTollcrab",
	turnRate = 90,
	health = 6700,
	moveSpeed = 0,
	attackRange = 0,
	attackDamage = 0,
	attackCooldown = 0,
	knockback = 0,
	--[[ His model x10: 9.70 across, 10.0 tall, 8.82 deep. ]]
	hitboxSize = Vector3.new(9.8, 10, 9),
	color = Color3.fromRGB(196, 140, 70),
	xpReward = 115,
	boss = {
		title = "Old Tollcrab",
		--[[ Not in his loop: every boss's config carries a bounce and a
		     lash (`EnemyBoss`). ]]
		bounce = {
			bounces = 1,
			windup = 1,
			launch = 0.2,
			air = 1,
			recover = 0.5,
			winded = 1,
			height = 8,
			maxRange = 15,
			radius = 6,
			damage = 50,
			shove = 8,
			shockRadius = 10,
		},
		lash = {
			arms = { "Arm_Claw" },
			wind = 0.8,
			track = 0.4,
			strike = 0.16,
			hold = 0.35,
			retract = 0.4,
			reach = 16,
			minReach = 5,
			width = 3.6,
			damage = 46,
			shove = 4,
			pull = 0.35,
			bump = 0.2,
			bumpDamage = 34,
			bumpShove = 9,
			recover = 0.7,
			stopDistance = 7,
		},
		restAfterBounce = 1.5,
		restAfterLash = 1.1,
		toll = {
			windup = 1.3,
			speed = 20,
			--[[ The room is 35 x 58: from mid-room the far ends are past
			     this, so running away is the other way out. ]]
			reach = 24,
			band = 2.4,
			gap = 70,
			gapFrom = 50,
			gapTo = 100,
			pairDelay = 1.0,
			pairTurn = 90,
			damage = 52,
			shove = 7,
			stuck = 1.6,
			recover = 0.5,
		},
		echo = {
			windup = 0.4,
			marks = 3,
			every = 0.75,
			delay = 1.0,
			radius = 4.5,
			lead = 0.8,
			damage = 44,
			shove = 5,
			recover = 0.8,
		},
		scuttle = {
			windup = 0.9,
			dashes = 3,
			between = 0.55,
			speed = 34,
			range = 18,
			overshoot = 6,
			--[[ His body side-on: as deep as he is. ]]
			width = 7,
			damage = 46,
			shove = 8,
			stunned = 2.5,
			recover = 0.5,
		},
		restAfter = { Toll = 1.0, Echo = 1.0, Scuttle = 0.8 },
		loop = { "Toll", "Echo", "Scuttle", "Echo" },
		enrageAt = 0.5,
		opening = 1.5,
		summon = {
			into = hollowFisherman,
			count = 3,
			atFractions = { 1 / 2 },
			clip = "",
			windup = 1.4,
		} :: BossSummon,
	},
}

--[[
	Act 2, area 4: Bogheart Caverns (docs/ENEMIES-AND-ARENAS.md, "4. Bogheart
	Caverns"; the low-poly Tripo models, 2026-11-06). Each is one textured
	mesh, so its whole body moves as one (`SlimeHop`) rather than playing
	clips. PLACEHOLDER NUMBERS until the owner plays them: health a step past
	Thornwood's, set against the stage's own multipliers.

	The Spore Puff: the cavern's charger. A pink puffball that hops straight
	at you, and when it dies it bursts into a cloud of spores that hurts
	whoever is standing next to it -- so the lesson is the one its card
	says: kill it from range.
]]
local sporePuff: EnemyConfig = {
	displayName = "SporePuff",
	--[[ Small and quick: the Boarlet's turn, which is bigger (`Balance.spec`:
	     nothing bigger turns faster). ]]
	turnRate = 600,
	--[[ Frail, like every charger: its threat is the cloud, not the bite. ]]
	health = 260,
	moveSpeed = 6.6,
	attackRange = 3.8,
	--[[ Was 50: Bogheart hurt least of the three later areas, 61 a room
	     against Thornwood's 153 (owner, 2026-11-13, balance review item 7). ]]
	attackDamage = 62,
	attackCooldown = 1.1,
	knockback = 3,
	--[[ Its model x2.7: 2.64 across, 2.63 tall, 2.25 deep, stood 0.04 low,
	     so 2.71 tall to hold it (`EnemyDesigns.spec`). ]]
	hitboxSize = Vector3.new(2.7, 2.71, 2.4),
	color = Color3.fromRGB(236, 104, 150),
	xpReward = 12,
	shot = nil,
	--[[ About a room-tile round it (the player is 2 across), so dying at
	     arm's length catches you and dying three steps away does not. Three
	     ticks over 1.8 s at most, the first after 0.35 s: long enough to
	     see it bloom and step out. ]]
	burst = {
		radius = 4,
		delay = 0.35,
		linger = 1.8,
		every = 0.6,
		damageScale = 0.4,
	},
}

--[[ The Glowcap: a mushroom turret that never moves. It sprays a ring of
     four spores from its gills, and every ring is turned a little further
     round than the last (`EnemyShot.spin`), so its gaps sweep the room like
     a lighthouse beam. It holds a zone rather than chasing anyone. ]]
local glowcap: EnemyConfig = {
	displayName = "Glowcap",
	--[[ It only turns to face whoever it is near; its rings never aim. 240,
	     its size's turn (`Balance.spec`: nothing bigger turns faster). ]]
	turnRate = 240,
	health = 380,
	--[[ Stationary (docs/ENEMIES-AND-ARENAS.md: "New: stationary"). ]]
	moveSpeed = 0,
	attackRange = 13.3,
	-- was 40 (owner, 2026-11-13, balance review item 7, with the Spore Puff's)
	attackDamage = 52,
	--[[ A ring every 1.1 s: the sweep has to be steady to be walkable. ]]
	attackCooldown = 1.1,
	--[[ Rooted, but a hit still shows: a short shove that it never walks
	     back from, so it is kept small (memory: every enemy is knocked
	     back). ]]
	knockback = 0.8,
	--[[ Its model x3.6: 3.10 across, 3.53 tall, 3.00 deep. ]]
	hitboxSize = Vector3.new(3.2, 3.6, 3.1),
	color = Color3.fromRGB(70, 170, 160),
	xpReward = 16,
	shot = {
		look = "Spore",
		--[[ A ring of four, 90 degrees apart. ]]
		count = 4,
		spread = math.rad(90),
		--[[ Slow spores: a ring is a pattern to walk through, not a shot to
		     outrun. ]]
		speed = 9,
		--[[ Its reach is its range (`Balance.spec`): a ring never opens on a
		     player it cannot touch. Was 22 studs against a 70 range. ]]
		lifetime = 30 / 9,
		telegraph = 0.35,
		tell = "Flash",
		locksAim = false,
		--[[ Fires at anyone within most of the room's length. ]]
		range = 30,
		--[[ 25 degrees further round each ring: a gap passes any one spot
		     about every 4 rings. ]]
		spin = math.rad(25),
	},
}

--[[ The Shellback: the Bulwark as a mossy beetle-turtle. Slow, heavy and
     hard to kill: the wall that walks between you and the turrets. ]]
local shellback: EnemyConfig = {
	displayName = "Shellback",
	--[[ The Bramble Sow's turn: it is smaller, so no slower (`Balance.spec`). ]]
	turnRate = 220,
	health = 900,
	--[[ Was 3.3, the Tank's: slow enough that a player who stood still
	     never met it (owner, 2026-11-13, balance review item 7). ]]
	moveSpeed = 4.2,
	attackRange = 4.6,
	attackDamage = 80,
	attackCooldown = 1.6,
	--[[ Heavier than anything else here, but a hit still moves it a little
	     (the Bulwark's 0.6 did not read as a hit at all). ]]
	knockback = 1.2,
	--[[ Its model x5: 4.90 across, 4.71 tall, 4.85 deep. ]]
	hitboxSize = Vector3.new(5, 4.8, 5),
	color = Color3.fromRGB(40, 110, 110),
	xpReward = 26,
	shot = nil,
}

--[[
	Act 3, area 5: the Windswept Cliffs (docs/WINDSWEPT-CLIFFS.md; their
	Claude Design models from the blocky sheets in
	`assets/concepts/blocky/enemies/act3/`). The area is about where a hit
	leaves you: the Shaman's gust and the Goat's charge push, and on the
	cliffs a push can take you over an edge. A step past Bogheart's numbers,
	against the area's own stage multipliers. PLACEHOLDER NUMBERS until the
	owner plays them.

	The Harpy: the first flyer. It hovers over cover and gaps, keeps a few
	steps off, and every so often marks the ground under you and dives on
	the mark: step off the ring.
]]
local harpy: EnemyConfig = {
	displayName = "Harpy",
	turnRate = 200,
	health = 280,
	moveSpeed = 6.2,
	--[[ It hovers about this far off between dives. ]]
	attackRange = 7,
	attackDamage = 60,
	attackCooldown = 2.6,
	--[[ Light, so a hit throws it back a long way through the air. ]]
	knockback = 3,
	--[[ Its model (2.59 x 1.17 x 0.62) x2.31: wings 6 across, hovering
	     1.2 over its shadow (`EnemyDesigns` lift). ]]
	-- the model fills it over its 1.0 hover (`EnemyDesigns` lift); thin
	-- front to back, the wings spread side to side
	hitboxSize = Vector3.new(6, 3.7, 2.2),
	color = Color3.fromRGB(70, 64, 150),
	xpReward = 16,
	shot = nil,
	flies = true,
	lunges = {
		{
			minRange = 0,
			maxRange = 22,
			--[[ The ring is down 0.7 s before it comes: about two strides. ]]
			telegraph = 0.7,
			tell = "Flash" :: EnemyTell,
			distance = 26,
			speed = 38,
			damageScale = 1,
			spot = 3,
		},
	},
}

--[[ The Gust Shaman: the Lancer, robed. It draws its line, then fires one
     fast gust down it that pushes whoever it hits seven studs on along the
     line -- toward an edge, if you were standing with your back to one. ]]
local gustShaman: EnemyConfig = {
	displayName = "GustShaman",
	turnRate = 360,
	health = 380,
	moveSpeed = 3.9,
	attackRange = 18,
	attackDamage = 50,
	attackCooldown = 3,
	knockback = 2.5,
	-- thin front to back, as the model is (robes and staff side by side)
	hitboxSize = Vector3.new(3, 4.4, 2.2),
	color = Color3.fromRGB(40, 120, 130),
	xpReward = 18,
	shot = {
		look = "Gust",
		count = 1,
		spread = 0,
		speed = 36,
		lifetime = 26 / 36,
		--[[ The Lancer's read-the-line window, a little shorter. ]]
		telegraph = 0.8,
		tell = "Line",
		locksAim = true,
		push = 7,
	},
}

--[[ The Cliff Goat: the charger whose charge throws you. It paws the
     ground behind a drawn lane, then charges down it; a hit knocks you ten
     studs on. Cover stops it dead and it stands there shaking its head for
     a second: hit it then. ]]
local cliffGoat: EnemyConfig = {
	displayName = "CliffGoat",
	turnRate = 240,
	health = 700,
	moveSpeed = 5.2,
	attackRange = 5,
	attackDamage = 78,
	attackCooldown = 2.4,
	knockback = 1.6,
	hitboxSize = Vector3.new(3.4, 3.4, 4.2),
	color = Color3.fromRGB(236, 226, 206),
	xpReward = 24,
	shot = nil,
	lunges = {
		--[[ Up close, a short butt of the horns. ]]
		{
			minRange = 0,
			maxRange = 6,
			telegraph = 0.45,
			tell = "Flash" :: EnemyTell,
			distance = 5,
			speed = 26,
			damageScale = 0.8,
			shove = 5,
		},
		--[[ The charge, down a drawn lane. ]]
		{
			minRange = 6,
			maxRange = 22,
			telegraph = 0.6,
			tell = "Line" :: EnemyTell,
			distance = 18,
			speed = 26,
			damageScale = 1,
			shove = 10,
			dazed = 1,
		},
	},
}

--[[ The Storm Roc, the area's elite: a big Harpy whose dive throws a fan
     of five feathers out from where it lands. ]]
local stormRoc: EnemyConfig = {
	displayName = "StormRoc",
	turnRate = 90,
	health = 1500,
	moveSpeed = 5,
	attackRange = 9,
	attackDamage = 70,
	attackCooldown = 3.2,
	knockback = 1,
	--[[ Its model (3.68 x 2.4 x 1.24) x2.45: wings 9 across, hovering 1.6
	     over its shadow. ]]
	hitboxSize = Vector3.new(9, 7.5, 4.5),
	color = Color3.fromRGB(80, 110, 180),
	xpReward = 60,
	flies = true,
	--[[ Fired only as a dive lands (`EnemyLunge.volley`), never on its own
	     cooldown: the ring is its warning. ]]
	shot = {
		look = "Feather",
		count = 5,
		spread = math.rad(70),
		speed = 20,
		lifetime = 24 / 20,
		telegraph = 0.2,
		tell = "Flash",
		locksAim = false,
	},
	lunges = {
		{
			minRange = 0,
			maxRange = 26,
			telegraph = 0.9,
			tell = "Flash" :: EnemyTell,
			distance = 30,
			speed = 34,
			damageScale = 1.2,
			spot = 4.5,
			volley = true,
		},
	},
}

--[[
	The Tempest Roc, the Windswept Cliffs' boss (docs/BOSSES.md §5, docs/
	WINDSWEPT-CLIFFS.md; his sheet `assets/concepts/blocky/windswept/
	boss07_tempest_roc_views.png`, a Claude Design model playing its own
	clips). His fight is his own (`Enemies/RocMoves`): the Dive Line, the
	Wing Gust that blows you toward an edge, the Talon Swipe, and below
	half his health the Storm, circling out of reach while lightning falls
	in a pattern. Harpies come at half and at a quarter. PLACEHOLDER
	NUMBERS until the owner plays him: a step up on Grandmother Gulp.
]]
local tempestRoc: EnemyConfig = {
	displayName = "TempestRoc",
	turnRate = 90,
	health = 8200,
	moveSpeed = 0,
	attackRange = 0,
	attackDamage = 0,
	attackCooldown = 0,
	knockback = 0,
	--[[ His model (16.2 x 9.2 x 4.84) x0.99: wings 16 across, 9 tall,
	     Grandmother Gulp's height. ]]
	hitboxSize = Vector3.new(16, 10, 7.2),
	color = Color3.fromRGB(40, 60, 150),
	xpReward = 130,
	boss = {
		title = "The Tempest Roc",
		--[[ Never in his loop: every boss carries a bounce and a lash
		     (`EnemyBoss`). ]]
		bounce = {
			bounces = 1,
			windup = 1,
			launch = 0.2,
			air = 1,
			recover = 0.5,
			winded = 1,
			height = 8,
			maxRange = 15,
			radius = 6,
			damage = 50,
			shove = 8,
			shockRadius = 10,
		},
		lash = {
			arms = {},
			wind = 0.8,
			track = 0.4,
			strike = 0.16,
			hold = 0.35,
			retract = 0.4,
			reach = 16,
			minReach = 5,
			width = 3.6,
			damage = 46,
			shove = 4,
			pull = 0.35,
			bump = 0.2,
			bumpDamage = 34,
			bumpShove = 9,
			recover = 0.7,
			stopDistance = 7,
		},
		restAfterBounce = 1.5,
		restAfterLash = 1.1,
		roc = {
			dive = {
				windup = 1.1,
				width = 9,
				speed = 40,
				damage = 56,
				shove = 6,
				--[[ Two seconds where he lands: the Ranger's and the Warden's
				     moment (docs/BOSSES.md §5, class notes). ]]
				landed = 2,
			},
			gust = {
				windup = 0.9,
				reach = 22,
				angle = 70,
				push = 12,
				blow = 1.2,
				recover = 0.6,
			},
			swipe = {
				windup = 0.6,
				reach = 9,
				angle = 120,
				damage = 46,
				shove = 5,
				recover = 0.5,
			},
			storm = {
				rise = 1.2,
				drop = 0.9,
				height = 16,
				warn = 1,
				radius = 4,
				damage = 50,
				line = 5,
				spacing = 4.5,
				ring = 6,
				ringRadius = 6,
				chase = 3,
				every = 0.7,
				--[[ Out of breath after the storm: three seconds to hit him. ]]
				recover = 3,
			},
		},
		restAfter = { Dive = 0.6, Gust = 0.8, Swipe = 0.6, Storm = 0.6 },
		loop = { "Dive", "Gust", "Swipe", "Dive", "Storm" },
		enrageAt = 0.5,
		opening = 1.5,
		clips = {
			idle = "Idle",
			Bounce = {},
			Lash = {},
		},
		summon = {
			into = harpy,
			count = 2,
			atFractions = { 1 / 2, 1 / 4 },
			clip = "",
			windup = 1.2,
		},
	},
}

--[[
	Act 3, area 6: Frostpeak Pass (docs/FROSTPEAK-PASS.md; their Claude
	Design models from the blocky sheets in
	`assets/concepts/blocky/enemies/act3/` and
	`assets/concepts/blocky/frostpeak/`). The area is about footing: ice
	that carries you on after you let go (`Balance.Ice`), and a chill that
	slows you (`Balance.Chill`). A step past the Cliffs' numbers, against
	the area's own stage multipliers. PLACEHOLDER NUMBERS until the owner
	plays them.

	The Snow Sprite: the Spitter as a floating snowflake. It keeps its
	distance and lobs one slow snowflake that chills whoever it hits, so the
	next thing to come at them is harder to step away from.
]]
local snowSprite: EnemyConfig = {
	displayName = "SnowSprite",
	--[[ Between the Spitter's 360 and the Bramble Boar's 240, as its size
	     is (`Balance.spec`: nothing bigger turns faster). ]]
	turnRate = 300,
	health = 300,
	moveSpeed = 5.2,
	attackRange = 16,
	attackDamage = 55,
	attackCooldown = 2.4,
	--[[ Light: a hit sends it drifting back. ]]
	knockback = 3,
	--[[ Its arms spread side to side; thin front to back, as a snowflake
	     is. Two rules set its size between them (seen failing in Studio,
	     2026-11-28): the outer arrow of a full volley has to hit the
	     narrowest box in the game, so no box is under 1.85 deep
	     (`AbilityEffects.spec`, as the Thornling's), and a body fills
	     six tenths of its box (`EnemyDesigns.spec`). Its model is 0.23
	     as deep as it is tall, so a body 1.12 deep stands 4.76 tall. ]]
	hitboxSize = Vector3.new(3.2, 4.76, 1.85),
	color = Color3.fromRGB(214, 236, 255),
	xpReward = 18,
	shot = {
		look = "Snowflake",
		count = 1,
		spread = 0,
		--[[ Slow, as a Spitter's seed: it is seen coming and walked round. ]]
		speed = 15,
		lifetime = 40 / 15,
		telegraph = 0.45,
		tell = "Flash",
		locksAim = false,
		--[[ Fires from most of the room's length, and holds at 16. ]]
		range = 30,
		--[[ Two seconds at `Balance.Chill.slow`. ]]
		chill = 2,
	},
}

--[[ The Yeti: the Bulwark that throws. From range it lifts a big snowball
     over a circle marked under you, then lobs it in an arc: step off the
     circle while it is in the air. It lands with a chill. Up close it swats
     instead. ]]
local yeti: EnemyConfig = {
	displayName = "Yeti",
	--[[ The Shellback's size, and its turn (`Balance.spec`). ]]
	turnRate = 220,
	health = 820,
	moveSpeed = 3.6,
	--[[ It closes to here, throwing as it comes. ]]
	attackRange = 6,
	attackDamage = 82,
	attackCooldown = 3.5,
	knockback = 1.2,
	hitboxSize = Vector3.new(5, 5.4, 4.4),
	color = Color3.fromRGB(240, 244, 250),
	xpReward = 26,
	shot = nil,
	lunges = {
		--[[ Up close, a swat with the back of its hand. ]]
		{
			minRange = 0,
			maxRange = 6,
			telegraph = 0.5,
			tell = "Flash" :: EnemyTell,
			distance = 3,
			speed = 18,
			damageScale = 1,
		},
		--[[ The snowball: a 4.5-stud circle marked under the player for the
		     lift and the flight, 1.5 s in all. ]]
		{
			minRange = 6,
			maxRange = 26,
			telegraph = 0.8,
			tell = "Flash" :: EnemyTell,
			distance = 26,
			speed = 0,
			damageScale = 0.75,
			spot = 4.5,
			lob = 0.7,
			chill = 2,
		},
	},
}

--[[ The Frost Golem: the Bulwark that makes ice. It walks at you, raises a
     foot over a ring marked round itself, and stomps: whoever is still in
     the ring is hurt, and the floor inside it is ice for six seconds. It
     stands a second after (its cooldown): hit it then. ]]
local frostGolem: EnemyConfig = {
	displayName = "FrostGolem",
	--[[ The Tank's width, so no faster than the Shellback (`Balance.spec`);
	     ponderous, as a golem should be. ]]
	turnRate = 120,
	health = 950,
	moveSpeed = 3.4,
	attackRange = 5,
	attackDamage = 86,
	attackCooldown = 3,
	knockback = 0.9,
	hitboxSize = Vector3.new(6, 5.8, 4.6),
	color = Color3.fromRGB(150, 172, 226),
	xpReward = 28,
	shot = nil,
	lunges = {
		{
			minRange = 0,
			maxRange = 7,
			telegraph = 0.7,
			tell = "Flash" :: EnemyTell,
			distance = 0,
			speed = 0,
			--[[ 70 of its 86: the ice it leaves is the rest of the hit. ]]
			damageScale = 0.81,
			spot = 8,
			inPlace = true,
			ice = 6,
		},
	},
}

--[[ The Glacier Golem, the area's elite: a bigger Frost Golem whose stomp
     throws eight ice shards out from where it lands. ]]
local glacierGolem: EnemyConfig = {
	displayName = "GlacierGolem",
	turnRate = 90,
	health = 1500,
	moveSpeed = 3,
	--[[ It stomps from here: inside its own ring (`Balance.spec` wants
	     anything with a shot to stand off a little). ]]
	attackRange = 9,
	attackDamage = 90,
	attackCooldown = 3.6,
	knockback = 0.6,
	hitboxSize = Vector3.new(7.6, 7.8, 5.8),
	color = Color3.fromRGB(120, 150, 220),
	xpReward = 60,
	--[[ Fired only as a stomp lands (`EnemyLunge.volley`), never on its own
	     cooldown: the ring is its warning. Eight, evenly round. ]]
	shot = {
		look = "IceShard",
		count = 8,
		spread = math.rad(45),
		speed = 18,
		lifetime = 26 / 18,
		telegraph = 0.2,
		tell = "Flash",
		locksAim = false,
	},
	lunges = {
		{
			minRange = 0,
			maxRange = 11,
			telegraph = 0.9,
			tell = "Flash" :: EnemyTell,
			distance = 0,
			speed = 0,
			damageScale = 1,
			spot = 11,
			inPlace = true,
			ice = 6,
			volley = true,
		},
	},
}

--[[
	Rimeheart, the Yeti King, Frostpeak Pass's boss (docs/BOSSES.md §6,
	docs/FROSTPEAK-PASS.md; his sheet `assets/concepts/blocky/frostpeak/
	boss08_rimeheart_views.png`, a Claude Design model playing its own
	clips). His fight is his own (`Enemies/RimeMoves`): the Snowball Roll
	that grows down its lane and leaves it ice, the Ground Pound that
	freezes the floor round him and leaves his fists stuck, the Ice Fist up
	close, and below half his health the Icefall: icicles in a pattern, six
	of them left standing as pillars, while his heart is open and every hit
	on him does half as much again. He lumbers after the player between
	moves. Snow Sprites come at half and at a quarter. PLACEHOLDER NUMBERS
	until the owner plays him: a step up on the Tempest Roc.
]]
local rimeheart: EnemyConfig = {
	displayName = "Rimeheart",
	turnRate = 90,
	health = 9800,
	moveSpeed = 0,
	attackRange = 0,
	attackDamage = 0,
	attackCooldown = 0,
	knockback = 0,
	--[[ Broad in the shoulders; fitted to his model (11 wide, 8.8 tall). ]]
	hitboxSize = Vector3.new(11, 9, 6),
	color = Color3.fromRGB(240, 244, 252),
	xpReward = 150,
	boss = {
		title = "Rimeheart",
		--[[ Never in his loop: every boss carries a bounce and a lash
		     (`EnemyBoss`). ]]
		bounce = {
			bounces = 1,
			windup = 1,
			launch = 0.2,
			air = 1,
			recover = 0.5,
			winded = 1,
			height = 8,
			maxRange = 15,
			radius = 6,
			damage = 50,
			shove = 8,
			shockRadius = 10,
		},
		lash = {
			arms = {},
			wind = 0.8,
			track = 0.4,
			strike = 0.16,
			hold = 0.35,
			retract = 0.4,
			reach = 16,
			minReach = 5,
			width = 3.6,
			damage = 46,
			shove = 4,
			pull = 0.35,
			bump = 0.2,
			bumpDamage = 34,
			bumpShove = 9,
			recover = 0.7,
			stopDistance = 7,
		},
		restAfterBounce = 1.5,
		restAfterLash = 1.1,
		rime = {
			roll = {
				windup = 1,
				width = 5,
				grown = 10,
				speed = 30,
				damage = 60,
				shove = 5,
				ice = 6,
				recover = 0.8,
			},
			pound = {
				windup = 0.9,
				radius = 12,
				damage = 54,
				ice = 8,
				--[[ Two seconds with his fists in the ground: the Warden's
				     moment (docs/BOSSES.md §6, class notes). ]]
				stuck = 2,
			},
			fist = {
				windup = 0.6,
				reach = 9,
				angle = 120,
				damage = 48,
				chill = 2,
				shove = 4,
				recover = 0.5,
			},
			icefall = {
				raise = 0.9,
				warn = 1,
				radius = 4,
				damage = 52,
				line = 5,
				spacing = 4.5,
				ring = 6,
				--[[ Seven studs out: six pillars with gaps a player walks
				     through. ]]
				ringRadius = 7,
				chase = 3,
				every = 0.7,
				pillar = 10,
				pillarSize = 2.6,
				open = 1.5,
				recover = 0.6,
			},
		},
		restAfter = { Roll = 0.8, Pound = 0.4, Fist = 0.6, Icefall = 0.8 },
		loop = { "Roll", "Pound", "Fist", "Roll", "Icefall" },
		enrageAt = 0.5,
		opening = 1.5,
		--[[ Slow: a third of walking pace. He is a wall that comes at you,
		     not a chaser; his pound's ring is what his walking sets up. ]]
		chase = { speed = 4.5, stopDistance = 8, clip = "Walk" },
		clips = {
			idle = "Idle",
			Bounce = {},
			Lash = {},
		},
		summon = {
			into = snowSprite,
			count = 2,
			atFractions = { 1 / 2, 1 / 4 },
			clip = "",
			windup = 1.2,
		},
	},
}

--[[
	Grandmother Gulp, Bogheart Caverns' boss (docs/BOSSES.md §4; her sheets
	`assets/concepts/blocky/boss06_grandmother_gulp.jpg` and the Tripo
	`ref_gulp_views.png`). Alone in the caverns' last room. One textured
	Tripo mesh, so the server poses her whole body (`Enemies/BossBody`) the
	way the Slime King was posed before his rig: she squashes, leans and
	rises, and tips; her pink tongue ball swells as she spits and gulps.

	Her fight is her own (owner, 2026-11-07: "no these are copies of king
	bloblin fight, give me unique moves"; the four below are the list the
	owner OK'd):
	- **Spore Spit** (`spit`): her throat swells while three circles are
	  marked, one where you stand and one either side; she lobs a glob of
	  spores onto each, and each lands in a spore cloud that hangs there
	  (the Spore Puff's cloud, bigger). She pants after: punish window.
	- **Belly Slide** (`slide`): she braces behind a lane as wide as she is,
	  marked from her to the wall past you, then flops on her belly and
	  slides down it, leaving a poison slime trail. Stuck flat at the end:
	  punish window.
	- **Big Gulp** (`gulp`, from 2/3 health): mouth wide behind a marked
	  cone, then she inhales and drags anyone in it toward her (slower
	  than walking: step out sideways, or dash). Reaching her mouth is
	  being swallowed and spat across the room. She burps after: punish
	  window.
	- **The Bog Rises** (`flood`, at 1/3): a roar, and poison floods in
	  from the room's edges and stays until she dies, so the end of the
	  fight is on a smaller dry floor (the doc's phase 3).
	Each notch (2/3, 1/3) is a roar and a pause before her next move.

	`bounce` and `lash` are only there because every boss carries them
	(`EnemyBoss`); her loop never plays them.

	PLACEHOLDER NUMBERS until the owner plays her. Health a step past the
	Broodmother's 6,600; her stage's multiplier and the room ramp sit on
	top, and the ramp is kept for last-room bosses (owner, 2026-11-05).
]]
local grandmotherGulp: EnemyConfig = {
	displayName = "GrandmotherGulp",
	turnRate = 90,
	health = 6800,
	moveSpeed = 0,
	attackRange = 0,
	attackDamage = 0,
	attackCooldown = 0,
	knockback = 0,
	--[[ Her model x10: 9.67 across, 9.66 tall, 9.81 deep. ]]
	--[[ 9.82 wide and 9.9 tall, so her 9.804 x 9.754 mesh, stood 0.07
	     low, sits inside it (`EnemyDesigns.spec`). ]]
	hitboxSize = Vector3.new(9.82, 9.9, 10),
	color = Color3.fromRGB(150, 90, 190),
	xpReward = 120,
	boss = {
		title = "Grandmother Gulp",
		bounce = {
			--[[ Two flops, not three: she is heavier than the king, so each
			     hangs a little longer and lands a little wider. ]]
			bounces = 2,
			windup = 1,
			launch = 0.2,
			air = 1.5,
			recover = 0.6,
			winded = 1.6,
			height = 13,
			maxRange = 22,
			radius = 7.5,
			damage = 60,
			shove = 8,
			shockRadius = 13,
		},
		lash = {
			arms = { "Arm_Tongue" },
			wind = 0.9,
			track = 0.45,
			strike = 0.18,
			hold = 0.4,
			retract = 0.45,
			--[[ Longer than the king's 18: a toad's tongue is her reach. ]]
			reach = 21,
			minReach = 6,
			width = 3,
			damage = 48,
			shove = 4,
			pull = 0.4,
			bump = 0.22,
			bumpDamage = 36,
			bumpShove = 9,
			recover = 0.7,
			stopDistance = 7,
			--[[ Only a body that draws a chain from its clips reads these. ]]
			chainRoot = 3,
			chainReach = 20,
		},
		restAfterBounce = 1.6,
		restAfterLash = 1.2,
		--[[ Big Gulp is skipped until her health is below 2/3
		     (`gulp.fromFraction`), so the first third is Spit, Slide. ]]
		loop = { "Spit", "Slide", "Gulp", "Spit", "Slide" },
		opening = 1.5,
		restAfter = { Spit = 0.9, Slide = 1, Gulp = 1 },
		notches = { 2 / 3, 1 / 3 },
		roar = 1.6,
		spit = {
			globs = 3,
			--[[ A circle and a half apart: the gap between two is too
			     narrow to stand in, so the dodge is forward or back. ]]
			spread = 6,
			swell = 1.1,
			flight = 0.75,
			pant = 1.6,
			radius = 3.6,
			damage = 44,
			--[[ The Spore Puff's cloud is 4 across 1.8 s; hers hang longer. ]]
			cloudRadius = 4.2,
			cloudLinger = 4,
			cloudEvery = 0.5,
			cloudDamage = 14,
		},
		slide = {
			brace = 1.2,
			width = 9.8,
			speed = 26,
			maxLength = 44,
			damage = 58,
			shove = 9,
			trailWidth = 6,
			trailLinger = 4,
			trailEvery = 0.5,
			trailDamage = 16,
			stuck = 1.8,
			rise = 0.5,
		},
		gulp = {
			open = 1.1,
			inhale = 2.2,
			burp = 1.8,
			reach = 24,
			halfAngle = math.rad(32),
			--[[ About half a player's 13.5 walk. ]]
			pull = 7,
			mouth = 3,
			damage = 70,
			spit = 16,
			fromFraction = 2 / 3,
		},
		flood = {
			atFraction = 1 / 3,
			rise = 3,
			--[[ The 35 x 58 floor down to 25 x 42. ]]
			inset = Vector2.new(5, 8),
			every = 0.5,
			damage = 18,
		},
	},
}

--[[
	The Broodmother, Thornwood's boss (docs/BOSSES.md §2, the owner's
	Claude Design "Thornweaver", 2026-10-25). Alone in Level 2's last
	room. Her fight loops two moves, drawn with her own clips: Web Walker
	(owner, 2026-10-25, in place of the Slime King's climb and drop: a web
	nearly as wide as the room spins round her and the player walks the
	edge with it, `spin`, `WebSpin_*`) and the Slime King's lash as a web
	(a strand shot down a lane that drags whoever it catches to her:
	`ShootWeb`). After every second move a Thornling clutch (`Summon`).
	`bounce` is kept for the type and is not in her loop.
]]
local broodmother: EnemyConfig = {
	displayName = "Broodmother",
	turnRate = 90,
	health = 6600,
	moveSpeed = 0,
	attackRange = 0,
	attackDamage = 0,
	attackCooldown = 0,
	knockback = 0,
	--[[ Her model ×3.4, legs spread: 10.3 across, 6.2 tall and deep. ]]
	hitboxSize = Vector3.new(10.3, 6.2, 6.2),
	color = Color3.fromRGB(70, 60, 90),
	xpReward = 110,
	boss = {
		title = "The Broodmother",
		bounce = {
			bounces = 3,
			windup = 0.9,
			launch = 0.2,
			air = 1.4,
			recover = 0.55,
			winded = 1.4,
			height = 16,
			maxRange = 22,
			radius = 7,
			damage = 60,
			shove = 7,
			shockRadius = 12,
		},
		lash = {
			arms = { "Web" },
			wind = 0.8,
			track = 0.4,
			strike = 0.2,
			hold = 0.35,
			retract = 0.45,
			reach = 18,
			minReach = 6,
			width = 3.5,
			damage = 45,
			shove = 4,
			pull = 0.38,
			bump = 0.22,
			bumpDamage = 34,
			bumpShove = 9,
			recover = 0.6,
			stopDistance = 6,
			--[[ Her web has no chain to stretch; these only matter to a body
			     that draws one. ]]
			chainRoot = 3,
			chainReach = 18,
		},
		restAfterBounce = 1.5,
		--[[ Rests long enough to see her chase (owner, 2026-10-25: "she
		     should run at the player as well not just sit in the middle"),
		     and her fight opens with the lash, the spin after it. ]]
		restAfterLash = 2.5,
		restAfterSpin = 2.5,
		loop = { "Lash", "Spin" },
		--[[ About half the player's 13.5: she closes in, they can still
		     out-walk her; she stops short of them by her own reach. ]]
		chase = { speed = 7, stopDistance = 7, clip = "Move" },
		--[[ She spins mid-room, where the web covers all but a 4-stud track
		     either side of a room 35 wide; its arms reach the far corners
		     (the room is 58 long). The arms cross the track at about 8
		     studs a second, well under the player's 13.5, so walking with
		     them is the answer and stopping is not. ]]
		spin = {
			travelSpeed = 12,
			travelMin = 0.4,
			windup = 1.6,
			spin = 6,
			broken = 1.6,
			recover = 0.8,
			spokes = 8,
			radius = 13.5,
			reach = 34,
			width = 1.4, -- thinner arms (owner, 2026-11-07: "the broodmother's clockwise web attack to be thinner"); was 2.4
			period = 12,
			damage = 45,
			hitEvery = 0.8,
			shove = 6,
			holdSpan = 2,
			height = 7,
		},
		opening = 2.5,
		web = true,
		--[[ Her clutch (owner, 2026-10-25): after every second move, three
		     Thornlings drop round her as she plays Summon. ]]
		summon = {
			into = thornling,
			count = 3,
			every = 2,
			clip = "Summon",
			windup = 1.1,
		} :: BossSummon,
		clips = {
			idle = "Idle",
			Bounce = {
				windup = "Attack wind-up",
				launch = "ClimbUp",
				air = "ClimbUp",
				recover = "DropSlam",
				winded = "Idle",
			},
			Lash = {
				Web = {
					track = "Attack wind-up",
					aimed = "Attack wind-up",
					strike = "ShootWeb",
					slap = "ShootWeb",
					retract = "Idle",
					pull = "Move",
					lean = "Attack wind-up",
					release = "Idle",
					settle = "Idle",
				},
			},
			Spin = {
				travel = "Move",
				windup = "WebSpin_Windup",
				spin = "WebSpin_Hold",
				broken = "WebSpin_End",
				recover = "WebSpin_Recover",
			},
		},
	},
}

--[[ An obstacle footprint, as an XZ offset from the arena centre. ]]
export type Obstacle = {
	offset: Vector2,
	size: Vector3,
	--[[ A drop, not cover (the Windswept Cliffs' gap a bridge crosses):
	     nobody walks into it, arrows fly over it, and a push that carries a
	     player into it is a fall (`Shared/Util/CliffEdges`). ]]
	void: boolean?,
}

--[[ A rectangle of ice floor: its centre (X, Z) and its size across and
     deep (`Shared/Util/IceFloor.Rect`). ]]
export type IceRect = {
	offset: Vector2,
	size: Vector2,
}

--[[
	One room: what it is shaped like and what is in it.

	Layout is listed first on purpose. Where the pillars are changes
	move-or-shoot more than any enemy stat does, because it decides where the
	player can afford to stand still — which is the only decision the game
	asks. A room with no cover and a room that is mostly corridor are
	different fights with identical enemies.
]]
--[[
	A stage: one run, from its first fight to the end.

	Archero 2 has two kinds, and which one a stage is belongs to the place in
	the game it sits, so it is data here rather than a branch in the run code:

	- **Rooms** — fight, clear, the door opens, walk through to the next room.
	  `rooms` lists which `Rooms` entries, in order.
	- **Waves** — one arena for the whole stage. Waves arrive in place; every
	  `Waves.valkyrieAt` a Valkyrie offers one of two skills, every
	  `Waves.angelAt` an Angel offers a stat or a heal, and every
	  `Waves.bossAt` is a boss wave. `arena` names the `Rooms` entry whose
	  layout is the arena; `waves` is how many there are.
	- **Endless** — the Waves loop with no last wave (`docs/ENDLESS.md`). Its
	  schedule, curve, areas and modifiers are `Balance.Endless`, not this
	  stage's own fields: an Endless stage carries nothing but its name, its
	  mode and its `level` key, so `Balance.Waves`'s story pacing and the
	  stage's fixed `enemyDamage` / `enemyHealth` are untouched by it.

	Wave content is read off the same `Rooms` list a Rooms stage walks: wave
	`w` of `n` fights the roster and count of room ⌈w / n · #Rooms⌉. The
	tutorial order those rooms encode carries over unchanged. A stage can
	bring its own instead (`fights`, `elite`, `finale`): Mossy Glade's wave
	levels do, so their waves are glade enemies and their boss waves wait
	for King Bloblin at the end of 1-10.
]]
export type StageMode = "Rooms" | "Waves" | "Endless"

--[[ One wave's fight: how many, cycled through `roster`, as a room's. ]]
export type WaveFight = {
	enemyCount: number,
	roster: { EnemyConfig },
}

--[[
	One area in the Endless rotation (`Balance.Endless.areas`, ten floors
	each): its arena, its fight rosters and the two fights that close a
	block. Everything an Endless floor needs about where it is, so adding an
	area to the mode is one entry here and nothing else (`docs/ENDLESS.md`).
]]
export type EndlessArea = {
	--[[ What the HUD prints beside the floor. ]]
	name: string,
	--[[ The area key `Config/Economy` and `EndScreenAssets.chests` use. ]]
	area: string,
	--[[ The `Rooms` entry whose layout the floors are fought in. ]]
	arena: number,
	--[[ Fight floors, spread evenly across the area's ten floors. ]]
	fights: { WaveFight },
	--[[ Every 5th floor that is not a 10th: an elite fight, no boss. ]]
	miniBoss: WaveFight,
	--[[ Every 10th floor: the area's own boss. ]]
	boss: WaveFight,
	--[[
		How many of `boss` a boss floor fights, by lap: entry `n` is lap
		`n` and the last entry carries on for every deeper lap. Nil for an
		area whose boss floors always fight `boss.enemyCount`.

		Mossy Glade's `{ 1, 2 }` is the owner's "for level 30 and 50 and on
		every time he appears in endless it should be 2 king bloblins"
		(2026-10-28): one king at floor 10, two at 30, 50, 70 and deeper.
		Two from floor 10 on is `{ 2 }`.
	]]
	bossByLap: { number }?,
}

--[[
	A lap modifier (`Balance.Endless.modifiers`). Each lap past the first
	adds the next of the list, drawn in order so a run is reproducible, so
	loop two is not loop one with bigger numbers.
]]
export type EndlessModifier = {
	key: string,
	--[[ What the HUD prints for it. ]]
	name: string,
	--[[ Multiplier on how often enemies fire (above 1 is faster). ]]
	fireRate: number?,
	--[[ A second elite joins every mini-boss floor. ]]
	extraElite: boolean?,
	--[[ A floor hazard, by `Combat/AreaStrikes` pattern key. ]]
	hazard: string?,
}

--[[ One of the three the player picks at an Endless checkpoint
     (`Balance.Endless.checkpoint.picks`). The client draws these in order
     and sends back an index, so what the buttons say is data and what each
     one does is `Run/RoomController`. ]]
export type EndlessPick = {
	--[[ Which pick it is: "Heal", "Card" or "Shop". ]]
	key: string,
	--[[ What the button says, and the line under it. ]]
	name: string,
	words: string,
}

--[[ A one-time, per-account Endless reward (`Balance.Endless.milestones`),
     claimed the first time its floor is reached and keyed by that floor in
     the save (`SaveSchema.endlessMilestones`). ]]
export type EndlessMilestone = {
	floor: number,
	--[[ What it is: "Egg", "Gear" or "Both". ]]
	kind: string,
	--[[ What the screens call it. ]]
	name: string,
	--[[ Eggs hatched and crates opened for the player on the spot, free
	     (`Server/Data/EndlessPrizes`): the best egg open to them and the
	     best stocked crate for the class they are playing. ]]
	eggs: number?,
	crates: number?,
	--[[ A rarity one of each batch is sure to be at least, nil for none. ]]
	rarity: string?,
	--[[ A themed set (`Config/Shop.sets`) the player picks any one weapon
	     of, one for each class (`Util/RewardPickRules`): room 100's
	     Voidglass, whose Nebula Blade is a Mythic (owner, 2026-11-19);
	     room 150's Lantern Bloom and room 175's Starwish (2026-12-04). ]]
	pick: string?,
	--[[ Soulstones paid with it. ]]
	soulstones: number,
}

export type StageConfig = {
	name: string,
	mode: StageMode,
	rooms: { number }?,
	arena: number?,
	waves: number?,
	--[[ Waves: the fight waves' fights, spread evenly from the first wave
	     to the last (wave `w` of `n` fights entry ⌈w / n · #fights⌉), in
	     place of the rooms'. ]]
	fights: { WaveFight }?,
	--[[ Waves: what a boss-position wave (`Waves.bossAt`) fights, in place
	     of `Waves.bossRoster`: an elite fight, no boss. ]]
	elite: WaveFight?,
	--[[ Waves: the last wave, whatever its position in the schedule: the
	     stage's boss (1-10's King Bloblin). ]]
	finale: WaveFight?,
	--[[ Its level within its area, as the level select and the end screen
	     print it ("1-3"), and as the save keys a beaten level
	     (`SaveSchema` `levelsBeaten`, `Util/LevelUnlocks`). Unique across
	     the game. ]]
	level: string?,
	--[[ How hard this stage's enemies are, as multipliers on every
	     archetype's `attackDamage` and `health`: the per-area scaling
	     non-negotiable 8 calls for, set by where the stage sits in the game.
	     Nil is 1. ]]
	enemyDamage: number?,
	enemyHealth: number?,
	--[[ Seconds after a hit lands in which no other can: the first levels'
	     breath, so a new player who walks into a crowd is not dead before
	     they have turned round (the run-through, 2026-11-14: full health
	     to dead in 5.8 s in 1-1's second room). Nil: none. ]]
	hitGrace: number?,
	--[[ Which area of the world the stage is in (`docs/WORLD.md`), as
	     `EndScreenAssets.chests` keys it: the chest Victory shows. Nil is
	     the Mossy Glade. ]]
	area: string?,
	--[[ The tutorial (`Config/Tutorial`): fixed upgrade hands, the tutorial's
	     class, no Legendary or Mythic, no boss pay, and on to the lobby when
	     it is won. ]]
	tutorial: boolean?,
	--[[ A Daily Run stage (`Config/Daily`, `Util/DailyRules`): its area's,
	     the day's rooms in place of `rooms` and the day's twist. ]]
	daily: boolean?,
}

export type RoomConfig = {
	name: string,
	obstacles: { Obstacle },
	enemyCount: number,
	--[[ A Wind Tunnel room (the Windswept Cliffs, from 5-6 on, one fight
	     in three): a gust crosses it every `WindGust.every` seconds
	     (`Arena/WindGusts`). Written by `tools/area_levels.py`. ]]
	gust: boolean?,
	--[[ The parts of this room's floor that are ice (Frostpeak Pass, docs/
	     FROSTPEAK-PASS.md): rectangles by centre and size, on the floor. A
	     player on one slides (`Balance.Ice`, `Arena/IcePatches`). Written
	     by `tools/area_levels.py`. ]]
	ice: { IceRect }?,
	--[[ An Icefall room (Frostpeak Pass from 6-6 on, one fight in three):
	     icicles fall on marked rings every `Icefall.every` seconds
	     (`Arena/Icefall`). Written by `tools/area_levels.py`. ]]
	icefall: boolean?,
	--[[
		Which archetypes this room draws from, cycled to fill `enemyCount`.

		Per-room rather than one global order, because the order *is* the
		tutorial. A single cycle shared by every room put a charger, a spitter
		and a burrower in the opening fight — three mechanics at once, one of
		them the hardest of the five to read — which is a teaching failure
		dressed up as difficulty.
	]]
	roster: { EnemyConfig },
	--[[ The `ArenaModels` entry that dresses this room, in place of the
	     grey-box look. Presentation only: what collides is still the room's
	     walls and `obstacles`. Nil is the grey box. ]]
	arena: string?,
	--[[
		A room that is not a fight but an encounter: "Angel" (owner,
		2026-11-02: "add an angel room"). Nothing spawns in it and
		`Run/RoomController` opens that encounter's offer instead, the way a
		Waves stage does at `Waves.angelAt`; the door opens once everyone has
		picked. Its `enemyCount` is 0 and its `roster` empty.

		This exists because the Rooms mode had no encounters at all: a Waves
		level deals a card at its Valkyrie and its Angel, and when the owner
		turned 1-6..1-10 into rooms (#442) that took about sixteen guaranteed
		offers out of the glade. A Rooms level now gets its Angels back on the
		same schedule a Waves level uses, read off `Balance.Waves`.
	]]
	encounter: string?,
}

--[[
	Ten grey-box rooms. Deliberately hand-authored rather than generated: the
	Phase 2 question is whether a room-to-room loop holds up, and a generator
	would be answering a different question with more variables.

	They alternate deliberately — open, broken, tight, open — so the player
	keeps having to re-learn where standing still is safe rather than settling
	into one position that always works.
]]
--[[
	The tutorial's five rooms (owner, 2026-10-25: "a 5 room level. it should
	only have the lowest moss enemy and the spitter"), after `rooms` as 81-85
	so the room generators, which rewrite their own runs of `rooms`, never
	touch them. Mossy Glade layouts from the run's first rooms. Sized so the
	level-ups land in rooms 1, 2 and 3 (`Config/Tutorial`): 30, 34 and 44 XP
	against level costs of 28, 35 and 44.
]]
local tutorialRooms: { RoomConfig } = {
	{
		-- three Moss Slimes: learn to move and to stand still to shoot
		name = "Tutorial 1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.75, -11.49), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(-8.75, -11.49), size = Vector3.new(9, 2.8, 3.5) },
		},
		enemyCount = 3,
		roster = { meleeCharger },
	},
	{
		--[[ the Sprout Spitter's debut, beside two slimes. Its logs sit to
		     the sides (2026-11-14): one log across the middle stopped a
		     player who walked straight in, and every arrow they fired, while
		     the Spitter's seeds still reached them (40 arrows, none landed;
		     `tests/Tutorial.spec` keeps the centre lane open). ]]
		name = "Tutorial 2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(10.5, 3.84), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(-10.5, 3.84), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(8.13, -12.58), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-8.13, -12.58), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 3,
		roster = { meleeCharger, meleeCharger, spreadShooter },
	},
	{
		-- the Legendary room: Multishot comes on its level-up
		name = "Tutorial 3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.06, -14.16), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(-9.06, -14.16), size = Vector3.new(3.3, 1.5, 3.3) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, meleeCharger, spreadShooter },
	},
	{
		name = "Tutorial 4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, 0.21), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(0, 0.21), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(10, 0.21), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { meleeCharger, spreadShooter },
	},
	{
		name = "Tutorial 5",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(5.54, 10.57), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(-5.54, 10.57), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(5.13, -3.51), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(-5.13, -3.51), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, spreadShooter },
	},
}

--[[ BEGIN gladeLevelRooms (2026-10-26, 1-6..1-9 made waves 2026-11-05):
	Mossy Glade 1-1..1-10's rooms, generated by `tools/glade_levels.py`
	(the owner's level plan: "10 levels of mossy glade, king bloblin
	will not appear until the end of level 10"). In order: 1-1's ten
	rooms, 1-2's ten, 1-3's fifteen, 1-4's fifteen, one wave arena each
	for 1-5..1-9, and 1-10's twenty-five. Every Rooms level
	ends in a Glade Heart fight, and 1-10's last room is King Bloblin
	alone; the 9th room of each block of ten is an Angel room with
	nothing in it. `Balance.Rooms` 86 on, after the tutorial's. Edit
	the script, not these rows. ]]
local gladeLevelRooms: { RoomConfig } = {
	{
		name = "Mossy Glade 1-1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(5.34, -11), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(-5.34, -11), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 3,
		roster = { meleeCharger },
	},
	{
		name = "Mossy Glade 1-1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(9.95, -16.45), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(-9.95, -16.45), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 3,
		roster = { meleeCharger },
	},
	{
		name = "Mossy Glade 1-1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -0.81), size = Vector3.new(3.4, 0.4, 5.1) },
			{ offset = Vector2.new(7, -0.81), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 3,
		roster = { meleeCharger },
	},
	{
		name = "Mossy Glade 1-1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 3.04), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(8.36, -17.76), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(-8.36, -17.76), size = Vector3.new(3.3, 1.5, 3.3) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.29, -4.46), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(-8.29, -4.46), size = Vector3.new(11, 2.8, 3.5) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.19, -2.38), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(-9.19, -2.38), size = Vector3.new(7, 2.8, 3.5) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -6.64), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(7, -6.64), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-4.61, -13.82), size = Vector3.new(5.1, 0.4, 3.4) },
			{ offset = Vector2.new(-8.73, 11.28), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Glade Angel 1-1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, -3.04), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(8.18, -19.66), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-8.18, -19.66), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Glade Heart 1-1",
		arena = "GladeBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 5,
		roster = { broodSlime, broodSlime, meleeCharger, spreadShooter },
	},
	{
		name = "Mossy Glade 1-2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(10.24, -4.45), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-10.24, -4.45), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 3,
		roster = { meleeCharger },
	},
	{
		name = "Mossy Glade 1-2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -2.88), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(7, -2.88), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, -5.29), size = Vector3.new(3.4, 0.4, 5.1) },
			{ offset = Vector2.new(0, -5.29), size = Vector3.new(3.4, 0.4, 6.8) },
			{ offset = Vector2.new(10, -5.29), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, 9.92), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(0, 9.92), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(10, 9.92), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.48, -12.96), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-9.48, -12.96), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(0, -3.96), size = Vector3.new(3.4, 0.4, 5.1) },
		},
		enemyCount = 5,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3.5, 2.8, 11) },
		},
		enemyCount = 5,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, 4.22), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(0, 4.22), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(10, 4.22), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(10.95, -11.24), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(-10.95, -11.24), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Glade Angel 1-2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.39, 4.84), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-8.39, 4.84), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(0, 13.84), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Glade Heart 1-2",
		arena = "GladeBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 6,
		roster = { broodSlime, broodSlime, meleeCharger, spreadShooter },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3.5, 2.8, 11) },
		},
		enemyCount = 4,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, -2.36), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(9.06, -18.81), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-9.06, -18.81), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 4,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.71, -6.01), size = Vector3.new(5.1, 0.4, 3.4) },
			{ offset = Vector2.new(-9.71, -6.01), size = Vector3.new(5.1, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -12.72), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(7, -12.72), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, -6.24), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(10.41, -18.59), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(-10.41, -18.59), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 5,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 2.45), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(10.79, -14.27), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(-10.79, -14.27), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 5,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 3.76), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(7.16, -17.89), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(-7.16, -17.89), size = Vector3.new(3.3, 1.5, 3.3) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.34, 12.55), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(-9.34, 12.55), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Glade Angel 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.82, 6.11), size = Vector3.new(3.4, 0.4, 5.1) },
			{ offset = Vector2.new(-9.82, 6.11), size = Vector3.new(3.4, 0.4, 5.1) },
			{ offset = Vector2.new(8.54, -8.79), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(-8.54, -8.79), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3.5, 2.8, 9) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3.5, 2.8, 9) },
		},
		enemyCount = 5,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, -0.17), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(8.16, -18.69), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-8.16, -18.69), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 0.37), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(9.71, -16.2), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(-9.71, -16.2), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.16, -10.97), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(-9.16, -10.97), size = Vector3.new(9, 2.8, 3.5) },
		},
		enemyCount = 6,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, -0.32), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(0, -0.32), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(10, -0.32), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 6,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Glade Heart 1-3",
		arena = "GladeBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 6,
		roster = { broodSlime, broodSlime, meleeCharger, spreadShooter },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(5.1, -17.68), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-5.1, -17.68), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(9.75, 6.29), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(-9.75, 6.29), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 5,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 2.65), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(8.24, -15.3), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(-8.24, -15.3), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 5,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.2, 13.73), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(-8.2, 13.73), size = Vector3.new(11, 2.8, 3.5) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, -4), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(10.89, -20), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(-10.89, -20), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -13.91), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(7, -13.91), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 6,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, -4.31), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(8.33, -15.39), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(-8.33, -15.39), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 6,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.16, -11.94), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-8.16, -11.94), size = Vector3.new(3.5, 2.8, 11) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, 9.45), size = Vector3.new(5.1, 0.4, 3.4) },
			{ offset = Vector2.new(7, 9.45), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Glade Angel 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, -7.52), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(10.18, -15.91), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(-10.18, -15.91), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(10.8, 1.06), size = Vector3.new(5.1, 0.4, 3.4) },
			{ offset = Vector2.new(-10.8, 1.06), size = Vector3.new(5.1, 0.4, 3.4) },
			{ offset = Vector2.new(6.9, -11.51), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-6.9, -11.51), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 6,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3.5, 2.8, 9) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3.5, 2.8, 9) },
		},
		enemyCount = 7,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, -2.32), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(0, -2.32), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(10, -2.32), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 7,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 0.24), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(10.15, -12.62), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(-10.15, -12.62), size = Vector3.new(3.3, 1.5, 3.3) },
		},
		enemyCount = 7,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -14.57), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(7, -14.57), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 7,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Glade Heart 1-4",
		arena = "GladeBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 7,
		roster = { broodSlime, broodSlime, meleeCharger, spreadShooter },
	},
	{
		name = "Glade Clearing 1-5",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 3.27), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(8.56, -19.94), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-8.56, -19.94), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Glade Clearing 1-6",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.51, -13.18), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(-8.51, -13.18), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(0, -4.18), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Glade Clearing 1-7",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -6.76), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(7, -6.76), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Glade Clearing 1-8",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.3, 0.23), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(-8.3, 0.23), size = Vector3.new(11, 2.8, 3.5) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Glade Clearing 1-9",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.75, 0.42), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(-9.75, 0.42), size = Vector3.new(7, 2.8, 3.5) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, -8.24), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(0, -8.24), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(10, -8.24), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 3,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.29, -2.29), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(-8.29, -2.29), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(0, 6.71), size = Vector3.new(3.4, 0.4, 5.1) },
		},
		enemyCount = 3,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3.5, 2.8, 9) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3.5, 2.8, 9) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, 7.58), size = Vector3.new(3.4, 0.4, 5.1) },
			{ offset = Vector2.new(0, 7.58), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(10, 7.58), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.22, 11.11), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(-8.22, 11.11), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(6.65, -9.48), size = Vector3.new(3.4, 0.4, 5.1) },
			{ offset = Vector2.new(-6.65, -9.48), size = Vector3.new(3.4, 0.4, 5.1) },
		},
		enemyCount = 5,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.69, -7.11), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-8.69, -7.11), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(9.4, -16.36), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(-9.4, -16.36), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 5,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.76, 2.02), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(-9.76, 2.02), size = Vector3.new(7, 2.8, 3.5) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.56, 2.14), size = Vector3.new(3.5, 2.8, 9) },
			{ offset = Vector2.new(-8.56, 2.14), size = Vector3.new(3.5, 2.8, 9) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Glade Angel 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.05, 2.55), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(-9.05, 2.55), size = Vector3.new(3.5, 2.8, 7) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(7.09, 3.32), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-7.09, 3.32), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(10.14, -8.4), size = Vector3.new(5.1, 0.4, 3.4) },
			{ offset = Vector2.new(-10.14, -8.4), size = Vector3.new(5.1, 0.4, 3.4) },
		},
		enemyCount = 6,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.68, -6.93), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(-9.68, -6.93), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(0, 2.07), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.56, 0.77), size = Vector3.new(3.5, 2.8, 9) },
			{ offset = Vector2.new(-8.56, 0.77), size = Vector3.new(3.5, 2.8, 9) },
			{ offset = Vector2.new(0, 9.77), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, 1.83), size = Vector3.new(3.4, 0.4, 6.8) },
			{ offset = Vector2.new(7, 1.83), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 6,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-2.79, -12.12), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(-4.15, 6.63), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 6,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -15.55), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(7, -15.55), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 7,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 1.4), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(8.94, -16.42), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(-8.94, -16.42), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 7,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.73, -14.49), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(-8.73, -14.49), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(8.73, 2.95), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(-8.73, 2.95), size = Vector3.new(9, 2.8, 3.5) },
		},
		enemyCount = 7,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.33, -1.8), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-9.33, -1.8), size = Vector3.new(3.5, 2.8, 11) },
		},
		enemyCount = 7,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Glade Angel 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, -3.36), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(7.73, -17.27), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(-7.73, -17.27), size = Vector3.new(3.3, 1.5, 3.3) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -11), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(7, -11), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 7,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(7.41, -17.91), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(0.47, -10.76), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(9.16, -3.17), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(1.13, 13.21), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 7,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 1.13), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(9.27, -15.27), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(-9.27, -15.27), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 8,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 3), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(9.17, -17.87), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(-9.17, -17.87), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 8,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 1-10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-5.08, -4.55), size = Vector3.new(3.4, 0.4, 5.1) },
			{ offset = Vector2.new(-6.51, 11.22), size = Vector3.new(3.4, 0.4, 5.1) },
			{ offset = Vector2.new(8.57, -12.5), size = Vector3.new(5.1, 0.4, 3.4) },
			{ offset = Vector2.new(7.83, 11.39), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 8,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Glade Heart 1-10",
		arena = "GladeBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 1,
		roster = { slimeKing },
	},
}
-- END gladeLevelRooms

--[[ BEGIN area34Rooms (2026-11-05): the Drowned Village's and Bogheart
     Caverns' rooms, generated by `tools/area34_rooms.py` from each area's
     reference sheet. Edit the script, not these rows. ]]
local drownedRooms: { RoomConfig } = {
	{
		name = "Drowned Village 1",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 3,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 2",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 3,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 5",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 9",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Toll Gate",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 1,
		roster = { oldTollcrab },
	},
}

local bogheartRooms: { RoomConfig } = {
	{
		name = "Bogheart Caverns 1",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 3,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 2",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 3,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 3",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 7",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, sporePuff, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 10",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 13",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { sporePuff, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 16",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, sporePuff, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 17",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 18",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { sporePuff, glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 19",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { shellback, glowcap, sporePuff, glowcap, sporePuff },
	},
	{
		name = "Bogheart Heart",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 1,
		roster = { grandmotherGulp },
	},
}
-- END area34Rooms

--[[ BEGIN areaLevelRooms (2026-11-13): Thornwood 2-1..2-10's, the Drowned
     Village 3-1..3-15's, Bogheart Caverns 4-1..4-15's the Windswept
     Cliffs 5-1..5-15's and Frostpeak Pass 6-1..6-10's rooms, generated
     by `tools/area_levels.py` (owner: "10 for area 2, 15 for 3, 15 for 4",
     "bosses should be in the last room of the last level"). Each area's
     levels in order; every level ends in its boss's arena, and only its
     last level's last room holds the boss, alone. Edit the script, not
     these rows. ]]
local thornLevelRooms: { RoomConfig } = {
	{
		name = "Thornwood 2-1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -15.53), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(7, -15.53), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 2,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 2-1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-9.72, -5.47), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(2.4, -17.01), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 2,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 2-1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, 4.91), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(7, 4.91), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 3,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 2-1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 1.44), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(9.1, -15.86), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-9.1, -15.86), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 2-1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 2-1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 3.7), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(8.54, -14.58), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-8.54, -14.58), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 4,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 2-1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.68, -1.08), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-9.68, -1.08), size = Vector3.new(3, 2.6, 7.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 2-1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.27, 5.44), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-8.27, 5.44), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(0, -3.56), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 5,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood Angel 2-1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -7.98), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(9.99, -16.85), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-9.99, -16.85), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Brood Clearing 2-1",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 6,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 2-2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 3.54), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(7.42, -18.14), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-7.42, -18.14), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 2,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -2.38), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(7, -2.38), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(6.27, 9.56), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(-6.27, 9.56), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(8.1, -15.56), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-8.1, -15.56), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.38, 12.2), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-8.38, 12.2), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(9.04, -6.38), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-9.04, -6.38), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.21, -0.06), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-9.21, -0.06), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(0, -9.06), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(5.23, -3.54), size = Vector3.new(3.4, 0.4, 6.8) },
			{ offset = Vector2.new(-5.23, -3.54), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.6, 6.67), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-8.6, 6.67), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(6.12, -4.86), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(-6.12, -4.86), size = Vector3.new(7.5, 2.6, 3) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -4.37), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(9.06, -18.17), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-9.06, -18.17), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood Angel 2-2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -7.73), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(0, -7.73), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(10, -7.73), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Brood Clearing 2-2",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.77, -2.63), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-8.77, -2.63), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(0, -11.63), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(5.41, 12.62), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-5.41, 12.62), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, 4.83), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(7, 4.83), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -2.01), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(7.65, -12.31), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-7.65, -12.31), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 2.46), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(10.24, -13.42), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-10.24, -13.42), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(10.54, 2.46), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-10.54, 2.46), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.94, 7.32), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-8.94, 7.32), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood Angel 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(7.12, -16.91), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-7.12, -16.91), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.13, 2.25), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-9.13, 2.25), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(8.03, -7.11), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-8.03, -7.11), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -3.13), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(7, -3.13), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -4.72), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(8.67, -17.35), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-8.67, -17.35), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, 2.25), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(7, 2.25), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.13, 1.98), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-9.13, 1.98), size = Vector3.new(6, 2.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Brood Clearing 2-3",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 7,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -5.59), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(7, -5.59), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.19, -8.31), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-8.19, -8.31), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(0, -17.31), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 2.12), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(10.65, -14.14), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-10.65, -14.14), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 6) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.41, -6.35), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-8.41, -6.35), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(0, 2.65), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 9) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-8.69, 9.46), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-5.92, -3.98), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-4.22, 1.78), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-11.57, -7.74), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-0.63, -15.87), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood Angel 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.99, -6.01), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-8.99, -6.01), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(0, -15.01), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -7.2), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(10.81, -13.45), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-10.81, -13.45), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 1.29), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(10.67, -12.03), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-10.67, -12.03), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, 2.77), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(0, 2.77), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10, 2.77), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.1, 3.98), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-8.1, 3.98), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(0, -5.02), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -14.02), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(0, -14.02), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(10, -14.02), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Brood Clearing 2-4",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 7,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(10.57, -3.1), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-10.57, -3.1), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(9.15, 10.35), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-9.15, 10.35), size = Vector3.new(3, 2.6, 10.5) },
		},
		enemyCount = 3,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.16, -8.17), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-8.16, -8.17), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(0, -17.17), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8, -1.17), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-8, -1.17), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-0.22, -17.12), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-11.99, -5.61), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, 3.32), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(7, 3.32), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -2.38), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(7, -2.38), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0.88, -3.71), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-1.16, -17.65), size = Vector3.new(6, 2.6, 3) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 1.28), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(9.79, -12.1), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-9.79, -12.1), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood Angel 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -3.62), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(0, -3.62), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(10, -3.62), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(4.03, 13.02), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(3.47, -9.65), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(9.57, -17.7), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.26, -1.98), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-9.26, -1.98), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -1.58), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(7, -1.58), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -11.04), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(7, -11.04), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -2.85), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(7, -2.85), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Brood Clearing 2-5",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 7,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 2.82), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(8.04, -18.13), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-8.04, -18.13), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.15, 4.67), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(-9.15, 4.67), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(0, 13.67), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.29, -7.08), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-9.29, -7.08), size = Vector3.new(3, 2.6, 7.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.13, 0.49), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-8.13, 0.49), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(0, 9.49), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.36, -8.9), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(-8.36, -8.9), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(0, -17.9), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.73, -7.34), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-9.73, -7.34), size = Vector3.new(3, 2.6, 10.5) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(6.69, 11.76), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-6.69, 11.76), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(9.75, -1.09), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(-9.75, -1.09), size = Vector3.new(7.5, 2.6, 3) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(10.13, -17.6), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-10.13, -17.6), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(6.51, -3.12), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-6.51, -3.12), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood Angel 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.5, 0.56), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-8.5, 0.56), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(7.81, -15.65), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-7.81, -15.65), size = Vector3.new(6, 2.6, 3) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(7.89, 9.98), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-7.89, 9.98), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -3.03), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(7.08, -12.32), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-7.08, -12.32), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 2.49), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(10.19, -15.46), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-10.19, -15.46), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -10.72), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(7, -10.72), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -0.11), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(7.2, -14.11), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-7.2, -14.11), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 7,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Brood Clearing 2-6",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 8,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(7.33, 6.78), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-7.33, 6.78), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -8.22), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(7, -8.22), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -1.96), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(8.47, -12.79), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-8.47, -12.79), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.31, -6.77), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-8.31, -6.77), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(0, 2.23), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 3.8), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(8.46, -18.64), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-8.46, -18.64), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10.68, -13.73), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(3.29, -16.94), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-10.53, 11.42), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(5.89, -9.66), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(-5.89, -9.66), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.8, -10.65), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-8.8, -10.65), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(0, -1.65), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood Angel 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.09, -5.53), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-8.09, -5.53), size = Vector3.new(3, 2.6, 10.5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(11.5, -6), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-11.5, -6), size = Vector3.new(3, 2.6, 6) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -0.09), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(9.71, -15.16), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-9.71, -15.16), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -15.43), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(0, -15.43), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10, -15.43), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.14, 2.09), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-9.14, 2.09), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(0, -6.91), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -6.31), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(9.25, -15.95), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-9.25, -15.95), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.08, -8.38), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-9.08, -8.38), size = Vector3.new(3, 2.6, 7.5) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -0.87), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(9.48, -15.88), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-9.48, -15.88), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -2.96), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(7.97, -16.62), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-7.97, -16.62), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -9.94), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(0, -9.94), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10, -9.94), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 7,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood Angel 2-7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -15.76), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(0, -15.76), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10, -15.76), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Brood Clearing 2-7",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 8,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.59, -8.02), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-9.59, -8.02), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(0, 0.98), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(10.37, -1.09), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-10.37, -1.09), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(7.77, -6.52), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-7.77, -6.52), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(8.72, 6.87), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-8.72, 6.87), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -2.5), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(9.71, -18.99), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-9.71, -18.99), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -4.18), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(8.92, -18.38), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-8.92, -18.38), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-3.67, -0.47), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-6.34, -17.83), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-8.33, 6.25), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10.87, -0.64), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.09, -3.2), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-9.09, -3.2), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(0, 5.8), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -1.38), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(7, -1.38), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood Angel 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -7.27), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(10.07, -16.81), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-10.07, -16.81), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.22, -4.79), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-8.22, -4.79), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(0, -13.79), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.09, -17.07), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-9.09, -17.07), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(7.98, -5.12), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-7.98, -5.12), size = Vector3.new(9, 2.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -7.62), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(10.23, -15.05), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-10.23, -15.05), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, 7.36), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(0, 7.36), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(10, 7.36), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 2.66), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(8.85, -17.63), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-8.85, -17.63), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, 1.02), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(7, 1.02), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -2.48), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(8.57, -12.04), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-8.57, -12.04), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 7,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -6.23), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(9.42, -17.4), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-9.42, -17.4), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 7,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.12, -1.33), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(-9.12, -1.33), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(8.5, 8.23), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-8.5, 8.23), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 7,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood Angel 2-8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.01, 4.4), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-9.01, 4.4), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(0, -4.6), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Brood Clearing 2-8",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 8,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 9) },
		},
		enemyCount = 5,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, 2.45), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(0, 2.45), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(10, 2.45), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.86, -0.11), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-8.86, -0.11), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(0, -9.11), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, 1.75), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(0, 1.75), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10, 1.75), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 9) },
		},
		enemyCount = 5,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -1.1), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(7.71, -13.26), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-7.71, -13.26), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.09, 3.25), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-9.09, 3.25), size = Vector3.new(3, 2.6, 9) },
		},
		enemyCount = 6,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood Angel 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, 1.25), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(0, 1.25), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10, 1.25), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.61, -10.21), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-8.61, -10.21), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(0, -1.21), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 6,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.24, -5.83), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-8.24, -5.83), size = Vector3.new(3, 2.6, 9) },
		},
		enemyCount = 6,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 6) },
		},
		enemyCount = 6,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -5.3), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(8.87, -12.9), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-8.87, -12.9), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -5.18), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(9.03, -12.29), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-9.03, -12.29), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -6.79), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(0, -6.79), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(10, -6.79), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 7,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.64, 2.45), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-8.64, 2.45), size = Vector3.new(9, 2.6, 3) },
		},
		enemyCount = 7,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(7.6, 6.99), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-7.6, 6.99), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(6.59, -15.61), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-6.59, -15.61), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 7,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -5.09), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(9.3, -15.4), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-9.3, -15.4), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 7,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood Angel 2-9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -1.79), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(0, -1.79), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(10, -1.79), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Brood Clearing 2-9",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 8,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.97, -3.11), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-9.97, -3.11), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(0, -12.11), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.26, -2.02), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-8.26, -2.02), size = Vector3.new(3, 2.6, 7.5) },
		},
		enemyCount = 5,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 3.08), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(10.63, -16.24), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-10.63, -16.24), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 5,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -9.83), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(7, -9.83), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 5,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, 9.31), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(0, 9.31), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10, 9.31), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 6,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(10.5, 13.9), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-10.5, 13.9), size = Vector3.new(6, 2.6, 3) },
		},
		enemyCount = 6,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 7.5) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 7.5) },
		},
		enemyCount = 6,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 3.55), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(8.36, -17.92), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-8.36, -17.92), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood Angel 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 1.07), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(10.7, -16.38), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-10.7, -16.38), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, 0.32), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(7, 0.32), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, 5.68), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(0, 5.68), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10, 5.68), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 6,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -6.57), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(9.88, -14.71), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-9.88, -14.71), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 6,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.08, 0.02), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-8.08, 0.02), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(0, 9.02), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 7,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(7.43, -13.22), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-7.43, -13.22), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 7,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -6.41), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(7, -6.41), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(7.79, -13.74), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-7.79, -13.74), size = Vector3.new(3, 2.6, 6) },
		},
		enemyCount = 7,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.05, -1.98), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-9.05, -1.98), size = Vector3.new(6, 2.6, 3) },
		},
		enemyCount = 7,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 3.1), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(9.59, -16.17), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-9.59, -16.17), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood Angel 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.86, 12.29), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-8.86, 12.29), size = Vector3.new(9, 2.6, 3) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -4.5), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(7, -4.5), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 7,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -0.72), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(9.31, -13.67), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-9.31, -13.67), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 8,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.81, -5.96), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-9.81, -5.96), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(0, 3.04), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 8,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -3.71), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(0, -3.71), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(10, -3.71), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 8,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 2-10",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.65, 2.86), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-9.65, 2.86), size = Vector3.new(6, 2.6, 3) },
		},
		enemyCount = 8,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Brood Heart",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 1,
		roster = { broodmother },
	},
}
local drownedLevelRooms: { RoomConfig } = {
	{
		name = "Drowned Village 3-1",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 3,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-1",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 3,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-1",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-1",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-1",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-1",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-1",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-1",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village Angel 3-1",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Toll Clearing 3-1",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-2",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 3,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-2",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 3,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-2",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-2",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-2",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-2",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-2",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-2",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village Angel 3-2",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Toll Clearing 3-2",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman },
	},
	{
		name = "Drowned Village 3-3",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 3,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-3",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-3",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-3",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-3",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-3",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-3",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-3",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village Angel 3-3",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Toll Clearing 3-3",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 3,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village Angel 3-4",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-4",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Toll Clearing 3-4",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { burrThistle, hollowFisherman, brambleBoar },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-5",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-5",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Toll Clearing 3-5",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-6",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-6",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Toll Clearing 3-6",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, burrThistle },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village Angel 3-7",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-7",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Toll Clearing 3-7",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village Angel 3-8",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-8",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Toll Clearing 3-8",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { brambleBoar, hollowFisherman, brambleSow },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-9",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-9",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-9",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Toll Clearing 3-9",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 8,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 4,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-10",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-10",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-10",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Toll Clearing 3-10",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 8,
		roster = { hollowFisherman, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 4,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village Angel 3-11",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 7,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-11",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village Angel 3-11",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Toll Clearing 3-11",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 8,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village Angel 3-12",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 7,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-12",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village Angel 3-12",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Toll Clearing 3-12",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 8,
		roster = { brambleSow, hollowFisherman, brambleLurker },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-13",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-13",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-13",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Toll Clearing 3-13",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 8,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-14",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-14",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 8,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village Angel 3-14",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Toll Clearing 3-14",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 9,
		roster = { hollowFisherman, brambleBoar, brambleLurker, burrThistle },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 5,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village Angel 3-15",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 6,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 7,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village Angel 3-15",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 8,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
		},
		enemyCount = 8,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 8,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Drowned Village 3-15",
		arena = "DrownedVillage",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.4, 1.6, 5) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 8,
		roster = { hollowFisherman, brambleSow, burrThistle, brambleBoar },
	},
	{
		name = "Toll Gate",
		arena = "DrownedBoss",
		obstacles = {
			{ offset = Vector2.new(-9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(4.6, 1.6, 3.2) },
			{ offset = Vector2.new(-9, 11), size = Vector3.new(5, 1.6, 2.5) },
			{ offset = Vector2.new(9, 11), size = Vector3.new(5, 1.6, 2.5) },
		},
		enemyCount = 1,
		roster = { oldTollcrab },
	},
}
local bogheartLevelRooms: { RoomConfig } = {
	{
		name = "Bogheart Caverns 4-1",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 3,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-1",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 3,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-1",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-1",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-1",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-1",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-1",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-1",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-1",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Clearing 4-1",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-2",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 3,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-2",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 3,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-2",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-2",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-2",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-2",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-2",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-2",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-2",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Clearing 4-2",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff },
	},
	{
		name = "Bogheart Caverns 4-3",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 3,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-3",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-3",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-3",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-3",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-3",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-3",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-3",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns Angel 4-3",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Clearing 4-3",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 3,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns Angel 4-4",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-4",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Clearing 4-4",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns Angel 4-5",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-5",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Clearing 4-5",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { sporePuff, glowcap },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-6",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-6",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Clearing 4-6",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-7",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-7",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Clearing 4-7",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-8",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-8",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Clearing 4-8",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns Angel 4-9",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-9",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns Angel 4-9",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Clearing 4-9",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { sporePuff, glowcap, shellback },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-10",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-10",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-10",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Clearing 4-10",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 4,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-11",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-11",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-11",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Clearing 4-11",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { glowcap, shellback, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-12",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-12",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-12",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Clearing 4-12",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { shellback, glowcap, sporePuff, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns Angel 4-13",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-13",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns Angel 4-13",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Clearing 4-13",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns Angel 4-14",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-14",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns Angel 4-14",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Clearing 4-14",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 9,
		roster = { glowcap, glowcap, sporePuff, shellback },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 5,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-15",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 6,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns Angel 4-15",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 7,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartStream",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Caverns 4-15",
		arena = "BogheartOpen",
		obstacles = {
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 8,
		roster = { shellback, shellback, glowcap, sporePuff },
	},
	{
		name = "Bogheart Heart",
		arena = "BogheartBoss",
		obstacles = {
			{ offset = Vector2.new(-16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.6, -2), size = Vector3.new(8.8, 0.4, 3.4) },
			{ offset = Vector2.new(16.25, -2), size = Vector3.new(2.5, 0.4, 3.4) },
			{ offset = Vector2.new(-9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, -17.5), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(-9, 10), size = Vector3.new(5, 4, 5) },
			{ offset = Vector2.new(9, 10), size = Vector3.new(5, 4, 5) },
		},
		enemyCount = 1,
		roster = { grandmotherGulp },
	},
}
local windsweptLevelRooms: { RoomConfig } = {
	{
		name = "Windswept Cliffs 5-1",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 3,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-1",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 3,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-1",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-1",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-1",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-1",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-1",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-1",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs Angel 5-1",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Peak Clearing 5-1",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-2",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 3,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-2",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 3,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-2",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-2",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-2",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-2",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-2",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-2",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs Angel 5-2",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Peak Clearing 5-2",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { harpy },
	},
	{
		name = "Windswept Cliffs 5-3",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 3,
		roster = { harpy, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-3",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { harpy, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-3",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { harpy, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-3",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { harpy, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-3",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { harpy, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-3",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-3",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-3",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman },
	},
	{
		name = "Windswept Cliffs Angel 5-3",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Peak Clearing 5-3",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 3,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs Angel 5-4",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-4",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { gustShaman, harpy },
	},
	{
		name = "Peak Clearing 5-4",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs Angel 5-5",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-5",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { gustShaman, harpy },
	},
	{
		name = "Peak Clearing 5-5",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 3,
		roster = { stormRoc, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { cliffGoat, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 4,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs Angel 5-6",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs 5-6",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Peak Clearing 5-6",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { cliffGoat, harpy },
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs Angel 5-7",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-7",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Peak Clearing 5-7",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs Angel 5-8",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-8",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Peak Clearing 5-8",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { harpy, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { harpy, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs Angel 5-9",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { harpy, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-9",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { harpy, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs Angel 5-9",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Peak Clearing 5-9",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 8,
		roster = { harpy, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs Angel 5-10",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-10",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs Angel 5-10",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Peak Clearing 5-10",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 4,
		roster = { stormRoc, cliffGoat, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs Angel 5-11",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-11",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { gustShaman, cliffGoat, harpy, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs Angel 5-11",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Peak Clearing 5-11",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 8,
		roster = { gustShaman, cliffGoat, harpy, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs Angel 5-12",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-12",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
		gust = true,
	},
	{
		name = "Windswept Cliffs Angel 5-12",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Peak Clearing 5-12",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 8,
		roster = { cliffGoat, cliffGoat, gustShaman, harpy },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 5,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs Angel 5-13",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-13",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs Angel 5-13",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Peak Clearing 5-13",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 8,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs Angel 5-14",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-14",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 8,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
		gust = true,
	},
	{
		name = "Windswept Cliffs Angel 5-14",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Peak Clearing 5-14",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 9,
		roster = { harpy, gustShaman, cliffGoat, gustShaman },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 5,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 6,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs Angel 5-15",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 6,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 7,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
		gust = true,
	},
	{
		name = "Windswept Cliffs Angel 5-15",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsOpen",
		obstacles = {},
		enemyCount = 7,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, -16), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 8,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
		gust = true,
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsLedge",
		obstacles = {
			{ offset = Vector2.new(-11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(11.5, -2), size = Vector3.new(12, 0.1, 20), void = true },
			{ offset = Vector2.new(-10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, 17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(10, -20), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 8,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, 8), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 8,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
	},
	{
		name = "Windswept Cliffs 5-15",
		arena = "CliffsBridge",
		obstacles = {
			{ offset = Vector2.new(-9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(9.95, -2), size = Vector3.new(15.1, 0.1, 5), void = true },
			{ offset = Vector2.new(-9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9, 13), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-13, -12), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -12), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 8,
		roster = { cliffGoat, harpy, gustShaman, cliffGoat },
		gust = true,
	},
	{
		name = "Tempest Peak",
		arena = "CliffsBoss",
		obstacles = {
			{ offset = Vector2.new(-13, -19), size = Vector3.new(1.2, 4, 1.2) },
			{ offset = Vector2.new(13, -19), size = Vector3.new(1.2, 4, 1.2) },
		},
		enemyCount = 1,
		roster = { tempestRoc },
	},
}
local frostpeakLevelRooms: { RoomConfig } = {
	{
		name = "Frostpeak Pass 6-1",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 3,
		roster = { snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-1",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 3,
		roster = { snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-1",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-1",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 4,
		roster = { snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-1",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-1",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 4,
		roster = { snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-1",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-1",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-1",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frozen Lake 6-1",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 6,
		roster = { snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
	{
		name = "Frostpeak Pass 6-2",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 3,
		roster = { snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-2",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 3,
		roster = { snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-2",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-2",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 4,
		roster = { snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-2",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-2",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-2",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-2",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-2",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frozen Lake 6-2",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 6,
		roster = { snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
	{
		name = "Frostpeak Pass 6-3",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 3,
		roster = { yeti, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-3",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 4,
		roster = { yeti, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-3",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { yeti, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-3",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 4,
		roster = { yeti, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-3",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { yeti, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-3",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { yeti, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-3",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { yeti, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-3",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { yeti, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-3",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frozen Lake 6-3",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 6,
		roster = { yeti, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 4,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 4,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 4,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-4",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 6,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-4",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 6,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frozen Lake 6-4",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 7,
		roster = { frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 4,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 4,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-5",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-5",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frozen Lake 6-5",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 5,
		roster = { glacierGolem, frostGolem, yeti, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 4,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-6",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 6,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-6",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 7,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frozen Lake 6-6",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 8,
		roster = { snowSprite, yeti, frostGolem, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 4,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 6,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 6,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-7",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 7,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 7,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-7",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 7,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frozen Lake 6-7",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 8,
		roster = { frostGolem, yeti, snowSprite },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 6,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-8",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 6,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 7,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 7,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 7,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-8",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 7,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass Angel 6-8",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frozen Lake 6-8",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 8,
		roster = { yeti, yeti, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 5,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 6,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 6,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-9",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 7,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 7,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 7,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 7,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 7,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-9",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 8,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass Angel 6-9",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frozen Lake 6-9",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 9,
		roster = { frostGolem, snowSprite, yeti, frostGolem, snowSprite, yeti },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 5,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 5,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 5,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass Angel 6-10",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 6,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 7,
		roster = { glacierGolem, frostGolem, yeti, yeti, snowSprite, snowSprite, snowSprite },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 7,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 7,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 7,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 7,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 7,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass Angel 6-10",
		arena = "FrostPass",
		obstacles = {},
		enemyCount = 0,
		roster = {},
		encounter = "Angel",
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostGorge",
		obstacles = {
			{ offset = Vector2.new(-14, -2), size = Vector3.new(7, 4.5, 34) },
			{ offset = Vector2.new(14, -2), size = Vector3.new(7, 4.5, 34) },
		},
		enemyCount = 7,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(20, 46) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(-9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, 14), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
		},
		enemyCount = 8,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
		icefall = true,
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 8,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostPass",
		obstacles = {
			{ offset = Vector2.new(7.5, 4), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-7.5, -6), size = Vector3.new(5, 1.2, 2.8) },
			{ offset = Vector2.new(-9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
			{ offset = Vector2.new(9.5, -17), size = Vector3.new(3.6, 2.9, 3.6) },
		},
		enemyCount = 8,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(-7.5, 7), size = Vector2.new(9, 9) },
			{ offset = Vector2.new(7.5, -10), size = Vector2.new(9, 9) },
		},
	},
	{
		name = "Frostpeak Pass 6-10",
		arena = "FrostLake",
		obstacles = {},
		enemyCount = 8,
		roster = { yeti, frostGolem, snowSprite, frostGolem },
		ice = {
			{ offset = Vector2.new(0, -1), size = Vector2.new(17, 44) },
		},
		icefall = true,
	},
	{
		name = "Rimeheart's Lake",
		arena = "FrostBoss",
		obstacles = {},
		enemyCount = 1,
		roster = { rimeheart },
		ice = {
			{ offset = Vector2.new(0, -2), size = Vector2.new(19, 40) },
		},
	},
}
-- END areaLevelRooms

--[[ Studs either side of an encounter room's door line that stay clear of
     cover (`Balance.Rooms`), and where its Angel stands beside that line
     (`Run/RoomController`). ]]
local ENCOUNTER_LANE = 4

local rooms: { RoomConfig } = {
	{
		name = "Open Ground",
		--[[
			Deliberately empty, and this one cost a playtest to learn.

			The opener used to be a screen across the spawn's sight-line, put
			there so the room could not be won standing still. It worked far
			too well: the player spawns behind it every time, auto-aim picks
			targets through it, and 41 of 45 shots went into the wall. The
			first thing a new player experienced was firing continuously at
			nothing, with no feedback explaining why.

			A tutorial room's job is to prove the verb works. Stand still, the
			archer fires, the thing dies. Cover arrives in room two, where the
			player already trusts that shooting does something — and where
			being blocked reads as a wall rather than as a broken game.
		]]
		obstacles = {},
		--[[ Two chargers, which walk straight at you and die. Nothing here is
		     trying to be interesting. ]]
		enemyCount = 2,
		roster = { meleeCharger },
	},
	{
		name = "Two Pillars",
		obstacles = {
			{ offset = Vector2.new(-5.5, 0), size = Vector3.new(3.1, 10, 5.2) },
			{ offset = Vector2.new(5.5, 0), size = Vector3.new(3.1, 10, 5.2) },
		},
		--[[ Adds the spitter. A fan you walk through the gaps of. ]]
		enemyCount = 3,
		roster = { meleeCharger, meleeCharger, spreadShooter },
	},
	{
		name = "The Spine",
		-- One long wall across the middle: every fight is decided by which
		-- side of it you choose.
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(2.5, 10, 29.6) },
		},
		--[[ Adds the Brood Slime: room two's fight, and one body that has to
		     be killed twice. ]]
		enemyCount = 3,
		roster = { meleeCharger, spreadShooter, broodSlime },
	},
	{
		name = "Scatter",
		obstacles = {
			{ offset = Vector2.new(-7.8, -9.1), size = Vector3.new(3.1, 10, 5.2) },
			{ offset = Vector2.new(8.5, -11.6), size = Vector3.new(2.5, 10, 9.1) },
			{ offset = Vector2.new(-9.4, 12.9), size = Vector3.new(4.6, 10, 3.9) },
			{ offset = Vector2.new(6.2, 11.6), size = Vector3.new(3.1, 10, 5.2) },
			{ offset = Vector2.new(0, 0), size = Vector3.new(2.5, 10, 3.9) },
		},
		--[[ Adds the bulwark, which is really a piece of terrain that hits back. ]]
		enemyCount = 4,
		roster = { meleeCharger, spreadShooter, meleeCharger, tank },
	},
	{
		name = "The Gauntlet",
		-- Two corridors. Ranged enemies at the far end own the lanes.
		obstacles = {
			{ offset = Vector2.new(-4.6, 0), size = Vector3.new(2.5, 10, 38.7) },
			{ offset = Vector2.new(4.6, 0), size = Vector3.new(2.5, 10, 38.7) },
		},
		--[[ Meant to add the lancer: a drawn line to step out of, in the room
		     with lanes. The Ember Wilf stood in for it, and the Wilf is gone
		     as an enemy (owner, 2026-10-31), so this room has neither.
		     Un-bench `_lineSniper` in `Enemies` to give it back. ]]
		enemyCount = 4,
		roster = { meleeCharger, spreadShooter },
	},
	{
		name = "Quarters",
		obstacles = {
			{ offset = Vector2.new(0, -12.9), size = Vector3.new(15.5, 10, 3.9) },
			{ offset = Vector2.new(0, 12.9), size = Vector3.new(15.5, 10, 3.9) },
		},
		--[[ No new archetype. Four of them at once instead, and a brood. ]]
		enemyCount = 5,
		roster = { meleeCharger, spreadShooter, broodSlime },
	},
	{
		name = "The Pit",
		-- A ring of cover around a bare centre. Standing in the middle is the
		-- worst possible place to stop, which is where the fight pulls you.
		obstacles = {
			{ offset = Vector2.new(-9.4, -15.5), size = Vector3.new(3.9, 10, 6.4) },
			{ offset = Vector2.new(9.4, -15.5), size = Vector3.new(3.9, 10, 6.4) },
			{ offset = Vector2.new(-9.4, 15.5), size = Vector3.new(3.9, 10, 6.4) },
			{ offset = Vector2.new(9.4, 15.5), size = Vector3.new(3.9, 10, 6.4) },
		},
		--[[ Adds the lurker, last because it is the only one that stops being a target. ]]
		enemyCount = 5,
		roster = { meleeCharger, spreadShooter, burrower, tank },
	},
	{
		name = "Teeth",
		obstacles = {
			{ offset = Vector2.new(-10.9, 0), size = Vector3.new(2.5, 10, 19.3) },
			{ offset = Vector2.new(0, -11.6), size = Vector3.new(2.5, 10, 19.3) },
			{ offset = Vector2.new(10.9, 0), size = Vector3.new(2.5, 10, 19.3) },
			{ offset = Vector2.new(0, 11.6), size = Vector3.new(2.5, 10, 19.3) },
		},
		--[[ All five, and from here the count is the only thing still rising. ]]
		enemyCount = 6,
		roster = { meleeCharger, spreadShooter, burrower, tank },
	},
	{
		name = "Last Cover",
		obstacles = {
			{ offset = Vector2.new(0, 0), size = Vector3.new(5.5, 10, 9.1) },
		},
		--[[ All five. ]]
		enemyCount = 6,
		roster = { meleeCharger, spreadShooter, burrower, tank },
	},
	{
		name = "Nowhere To Stand",
		-- Ends where it began, open, but with the most enemies. If the loop
		-- works, this is the room the player wants a rematch with.
		obstacles = {},
		--[[ All five, at the most this run ever throws at once. ]]
		enemyCount = 7,
		roster = { meleeCharger, spreadShooter, burrower, tank },
	},

	--[[
		Level 1 (owner, 2026-10-22): ten rooms, all Mossy Glade, in the
		owner's order — logs, hollow, boulders, thorns, then a boss arena, and
		the same again. Each is drawn by its own model (`ArenaModels`); a
		room whose model is not imported yet is the grey box until it is.

		Cover comes in two kinds. The log, stumps, boulders and pillars are
		tall: they stop the player's arrows as well as bodies. The pond and
		the thorns are low: nobody walks through them, but arrows fly over
		(a box under `Projectile.height` blocks movement, not shots).
		Positions are the models' own, ×2.7 (the boss arena ×2.11 across
		and ×2.38 deep: `ArenaModels`).

		Counts are one fewer than first set (owner, 2026-10-22, after a
		playtest: "one less enemy per room").
	]]
	{
		name = "Mossy Glade",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-2.43, -11.56), size = Vector3.new(12, 2.8, 3.5) },
			{ offset = Vector2.new(-8.91, 5.13), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(8.64, 13.23), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(-6.21, 19.71), size = Vector3.new(2.7, 1.2, 2.7) },
		},
		--[[ Moss Slimes, which walk straight at you and die. ]]
		enemyCount = 2,
		roster = { meleeCharger },
	},
	{
		name = "Mossy Hollow",
		arena = "GladeHollow",
		obstacles = {
			{ offset = Vector2.new(-4.05, -4.32), size = Vector3.new(14, 0.4, 10) },
			{ offset = Vector2.new(9.18, -16.2), size = Vector3.new(3.3, 1.4, 3.3) },
			{ offset = Vector2.new(8.1, 14.31), size = Vector3.new(3.6, 1.6, 3.6) },
		},
		--[[ More Moss Slimes, round the hollow. Level 1 is slimes only
		     (owner, 2026-10-23: "take out any enemies that are not slime
		     enemies"). ]]
		enemyCount = 3,
		roster = { meleeCharger },
	},
	{
		name = "Mossy Boulders",
		arena = "GladeBoulders",
		obstacles = {
			{ offset = Vector2.new(-8.13, -10.31), size = Vector3.new(5.3, 4.2, 5.6) },
			{ offset = Vector2.new(-5.35, -8.45), size = Vector3.new(3.6, 2.7, 3.6) },
			{ offset = Vector2.new(8.37, 7.32), size = Vector3.new(5, 4, 5.4) },
			{ offset = Vector2.new(10.96, 9.02), size = Vector3.new(3.5, 2.6, 3) },
			{ offset = Vector2.new(-7.29, 18.12), size = Vector3.new(2.9, 2.3, 3) },
			{ offset = Vector2.new(9.18, -19.44), size = Vector3.new(3, 1.3, 3) },
			-- The small boulders beside the big ones.
			{ offset = Vector2.new(-10.34, -8.15), size = Vector3.new(2.7, 2, 2.5) },
			{ offset = Vector2.new(-7.13, -13.2), size = Vector3.new(2.2, 1.8, 2.35) },
			{ offset = Vector2.new(6.18, 9.29), size = Vector3.new(2.5, 2, 2.5) },
			{ offset = Vector2.new(9.32, 4.54), size = Vector3.new(1.9, 1.7, 2.1) },
			{ offset = Vector2.new(-5.8, 19.06), size = Vector3.new(2, 1.5, 2) },
		},
		--[[ Adds the Brood Slime. ]]
		enemyCount = 3,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Thorns",
		arena = "GladeThorns",
		obstacles = {
			{ offset = Vector2.new(-7.16, -11.6), size = Vector3.new(7.8, 0.4, 7) },
			{ offset = Vector2.new(7.83, 6.48), size = Vector3.new(9.4, 0.4, 7) },
			{ offset = Vector2.new(-8.64, 15.93), size = Vector3.new(3.3, 1.4, 3.3) },
		},
		enemyCount = 4,
		roster = { meleeCharger, broodSlime },
	},
	{
		name = "Glade Heart",
		arena = "GladeBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		--[[ The boss arena, halfway: two Brood Slimes and their escort, a
		     taste of the room the level ends in. The Slime King waits for
		     the second visit. ]]
		enemyCount = 4,
		roster = { broodSlime, meleeCharger },
	},
	{
		name = "Mossy Glade II",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-2.43, -11.56), size = Vector3.new(12, 2.8, 3.5) },
			{ offset = Vector2.new(-8.91, 5.13), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(8.64, 13.23), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(-6.21, 19.71), size = Vector3.new(2.7, 1.2, 2.7) },
		},
		enemyCount = 4,
		--[[ The Splitter Spitter's debut, from room 6, so the first five stay
		     the slime tutorial: the one new thing to learn here. It took the
		     Ember Wilf's place (owner, 2026-10-24: "take out the non blocky
		     wilf enemy"), and fires across the whole room from anywhere in
		     it (`spreadShooter.shot`). ]]
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Hollow II",
		arena = "GladeHollow",
		obstacles = {
			{ offset = Vector2.new(-4.05, -4.32), size = Vector3.new(14, 0.4, 10) },
			{ offset = Vector2.new(9.18, -16.2), size = Vector3.new(3.3, 1.4, 3.3) },
			{ offset = Vector2.new(8.1, 14.31), size = Vector3.new(3.6, 1.6, 3.6) },
		},
		enemyCount = 4,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Boulders II",
		arena = "GladeBoulders",
		obstacles = {
			{ offset = Vector2.new(-8.13, -10.31), size = Vector3.new(5.3, 4.2, 5.6) },
			{ offset = Vector2.new(-5.35, -8.45), size = Vector3.new(3.6, 2.7, 3.6) },
			{ offset = Vector2.new(8.37, 7.32), size = Vector3.new(5, 4, 5.4) },
			{ offset = Vector2.new(10.96, 9.02), size = Vector3.new(3.5, 2.6, 3) },
			{ offset = Vector2.new(-7.29, 18.12), size = Vector3.new(2.9, 2.3, 3) },
			{ offset = Vector2.new(9.18, -19.44), size = Vector3.new(3, 1.3, 3) },
			-- The small boulders beside the big ones.
			{ offset = Vector2.new(-10.34, -8.15), size = Vector3.new(2.7, 2, 2.5) },
			{ offset = Vector2.new(-7.13, -13.2), size = Vector3.new(2.2, 1.8, 2.35) },
			{ offset = Vector2.new(6.18, 9.29), size = Vector3.new(2.5, 2, 2.5) },
			{ offset = Vector2.new(9.32, 4.54), size = Vector3.new(1.9, 1.7, 2.1) },
			{ offset = Vector2.new(-5.8, 19.06), size = Vector3.new(2, 1.5, 2) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Thorns II",
		arena = "GladeThorns",
		obstacles = {
			{ offset = Vector2.new(-7.16, -11.6), size = Vector3.new(7.8, 0.4, 7) },
			{ offset = Vector2.new(7.83, 6.48), size = Vector3.new(9.4, 0.4, 7) },
			{ offset = Vector2.new(-8.64, 15.93), size = Vector3.new(3.3, 1.4, 3.3) },
		},
		enemyCount = 5,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Glade Heart II",
		arena = "GladeBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		--[[ Was the Slime King by himself (owner, 2026-10-23); now a Brood
		     Slime fight, because King Bloblin appears only at the end of
		     Mossy Glade 1-10 (owner, 2026-10-26: "king bloblin will not
		     appear until the end of level 10"). ]]
		enemyCount = 5,
		roster = { broodSlime, broodSlime, meleeCharger },
	},

	--[[
		Level 2 (2026-10-25): forty Thornwood rooms, generated by
		`tools/thornwood_rooms.py` after Archero 2's (owner: "create me 40
		rooms of this area with randomly placed objects but make sure there
		is a clear path to the exit every time"): mostly open floor, a few
		pieces of cover, a body's width round each. Rooms 10, 20 and 30 are
		the boss arena with an elite fight; 40 is the Broodmother. Edit the
		script, not these rows.
	]]
	{
		name = "Thornwood 1",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(6.55, -2.92), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-6.55, -2.92), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 2,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 2",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(4.44, -10.71), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-5.45, -7.63), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 3",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -3.2), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(10.46, -16.82), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-10.46, -16.82), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar },
	},
	{
		name = "Thornwood 4",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(5.91, 1.63), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-5.91, 1.63), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 5",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -1.83), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(10.93, -18.54), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-10.93, -18.54), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 6",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.62, -9.89), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-9.62, -9.89), size = Vector3.new(3, 2.6, 9) },
		},
		enemyCount = 3,
		roster = { brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 7",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, -6), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-11.5, -6), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 6) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 6) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 8",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.41, -6.53), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(-8.41, -6.53), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(0, 2.47), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Thornwood 9",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(5.87, 5.23), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-5.87, 5.23), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleSow },
	},
	{
		name = "Brood Clearing 1",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 5,
		roster = { brambleSow, brambleBoar, burrThistle },
	},
	{
		name = "Thornwood 11",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -5.7), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(9.33, -15.99), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-9.33, -15.99), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 12",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 3.99), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(9.68, -16.62), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-9.68, -16.62), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 13",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -3.68), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(0, -3.68), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(10, -3.68), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleLurker },
	},
	{
		name = "Thornwood 14",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.35, -5.14), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-8.35, -5.14), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 4,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 15",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -2.49), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(8.7, -13.78), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-8.7, -13.78), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 4,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 16",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 0.61), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(8.9, -14.05), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-8.9, -14.05), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 4,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 17",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3, 2.6, 10.5) },
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3, 2.6, 9) },
		},
		enemyCount = 4,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 18",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.56, 5.74), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(-9.56, 5.74), size = Vector3.new(7.5, 2.6, 3) },
		},
		enemyCount = 4,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 19",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(7.6, 12.23), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(-7.6, 12.23), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Brood Clearing 2",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 6,
		roster = { brambleSow, brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 21",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.74, -8.05), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-9.74, -8.05), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(0, 0.95), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 22",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.53, 10.16), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(-8.53, 10.16), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(7.98, -0.3), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-7.98, -0.3), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 5,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 23",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, 1.36), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(7.56, -13.21), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-7.56, -13.21), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 5,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 24",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.94, 8.88), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-9.94, 8.88), size = Vector3.new(2.6, 1.6, 2.6) },
		},
		enemyCount = 5,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 25",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -2.32), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(7.4, -12.33), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-7.4, -12.33), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 5,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 26",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.11, 0.57), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-8.11, 0.57), size = Vector3.new(9, 2.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 27",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.61, 1.45), size = Vector3.new(3, 2.6, 9) },
			{ offset = Vector2.new(-8.61, 1.45), size = Vector3.new(3, 2.6, 9) },
		},
		enemyCount = 6,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 28",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(6.63, 6.07), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(-6.63, 6.07), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 6,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 29",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(7.39, -3.67), size = Vector3.new(7.5, 2.6, 3) },
			{ offset = Vector2.new(-7.39, -3.67), size = Vector3.new(7.5, 2.6, 3) },
		},
		enemyCount = 6,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Brood Clearing 3",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 7,
		roster = { brambleSow, brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 31",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(9.4, -1.55), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(-0.47, -1.89), size = Vector3.new(6, 2.6, 3) },
			{ offset = Vector2.new(-9.4, -9.94), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 6,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 32",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.36, 1.88), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-8.36, 1.88), size = Vector3.new(9, 2.6, 3) },
		},
		enemyCount = 7,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 33",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -14.44), size = Vector3.new(2.6, 1.6, 2.6) },
			{ offset = Vector2.new(7, -14.44), size = Vector3.new(3.4, 1.6, 3.4) },
		},
		enemyCount = 7,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 34",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-7, -15.78), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(7, -15.78), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 35",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(6.46, -14.33), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(-6.46, -14.33), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(6.88, 7.98), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-6.88, 7.98), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Thornwood 36",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, -11.25), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(0, -11.25), size = Vector3.new(3.4, 1.6, 3.4) },
			{ offset = Vector2.new(10, -11.25), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { brambleBoar, burrThistle, brambleLurker },
	},
	{
		name = "Thornwood 37",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(-10, 2.28), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(0, 2.28), size = Vector3.new(6.8, 0.4, 3.4) },
			{ offset = Vector2.new(10, 2.28), size = Vector3.new(3.4, 0.4, 6.8) },
		},
		enemyCount = 7,
		roster = { brambleBoar, brambleSow, burrThistle },
	},
	{
		name = "Thornwood 38",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(0, -6.88), size = Vector3.new(10.5, 2.6, 3) },
			{ offset = Vector2.new(10.15, -15.21), size = Vector3.new(3, 1.6, 3) },
			{ offset = Vector2.new(-10.15, -15.21), size = Vector3.new(3, 1.6, 3) },
		},
		enemyCount = 7,
		roster = { brambleSow, brambleLurker, brambleBoar },
	},
	{
		name = "Thornwood 39",
		arena = "ThornHedges",
		obstacles = {
			{ offset = Vector2.new(8.14, -7.35), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(-8.14, -7.35), size = Vector3.new(9, 2.6, 3) },
			{ offset = Vector2.new(0, -16.35), size = Vector3.new(3.4, 0.4, 3.4) },
		},
		enemyCount = 7,
		roster = { burrThistle, brambleLurker, brambleBoar, brambleSow },
	},
	{
		name = "Brood Heart",
		arena = "ThornBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 1,
		roster = { broodmother },
	},

	--[[
		The Mossy Glade run (2026-10-25): twenty Mossy Glade rooms for a run-through,
		generated by `tools/glade_rooms.py` in Archero 2's layout style
		from the glade's kit (owner: "give me 20 rooms of mossy glade
		ending in king bloblin"). Every room is random but the 20th: a
		Brood Slime fight in Level 1's boss room, the Glade Heart; King
		Bloblin waits for the end of 1-10. Edit the script, not these rows.
	]]
	{
		name = "Mossy Glade 1",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.75, -11.49), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(-8.75, -11.49), size = Vector3.new(9, 2.8, 3.5) },
		},
		enemyCount = 2,
		roster = { meleeCharger },
	},
	{
		name = "Mossy Glade 2",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, 3.84), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(8.13, -12.58), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-8.13, -12.58), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 3,
		roster = { meleeCharger },
	},
	{
		name = "Mossy Glade 3",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(9.06, -14.16), size = Vector3.new(3.3, 1.5, 3.3) },
			{ offset = Vector2.new(-9.06, -14.16), size = Vector3.new(3.3, 1.5, 3.3) },
		},
		enemyCount = 3,
		roster = { meleeCharger },
	},
	{
		name = "Mossy Glade 4",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(5.54, 10.57), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(-5.54, 10.57), size = Vector3.new(7, 2.8, 3.5) },
			{ offset = Vector2.new(5.13, -3.51), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(-5.13, -3.51), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 3,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 5",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.36, -0.02), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(-8.36, -0.02), size = Vector3.new(9, 2.8, 3.5) },
			{ offset = Vector2.new(0, 8.98), size = Vector3.new(3.4, 0.4, 5.1) },
		},
		enemyCount = 3,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 6",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, 0.21), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(0, 0.21), size = Vector3.new(3.4, 0.4, 3.4) },
			{ offset = Vector2.new(10, 0.21), size = Vector3.new(6.8, 0.4, 3.4) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime },
	},
	{
		name = "Mossy Glade 7",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-10, -13.05), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(0, -13.05), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(10, -13.05), size = Vector3.new(2.8, 3.2, 2.8) },
		},
		enemyCount = 4,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 8",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(10.33, 7.49), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(-10.33, 7.49), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(7.15, -4.79), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(-7.15, -4.79), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 4,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 9",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.68, -11.71), size = Vector3.new(3.5, 2.8, 11) },
			{ offset = Vector2.new(-8.68, -11.71), size = Vector3.new(3.5, 2.8, 11) },
		},
		enemyCount = 4,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 10",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-1.52, -12.64), size = Vector3.new(2.8, 3.2, 2.8) },
			{ offset = Vector2.new(-5.35, -5.24), size = Vector3.new(7, 2.8, 3.5) },
		},
		enemyCount = 4,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 11",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(10.24, 9.14), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(-10.24, 9.14), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(9.92, -3.9), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(-9.92, -3.9), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 4,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 12",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3.5, 2.8, 9) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3.5, 2.8, 9) },
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3.5, 2.8, 7) },
		},
		enemyCount = 4,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 13",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(8.17, -11.37), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(-8.17, -11.37), size = Vector3.new(11, 2.8, 3.5) },
		},
		enemyCount = 5,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 14",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -12.31), size = Vector3.new(3.2, 3.2, 3.2) },
			{ offset = Vector2.new(7, -12.31), size = Vector3.new(3.2, 3.2, 3.2) },
		},
		enemyCount = 5,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 15",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(4.39, -14.82), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(8.69, 5.82), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(-9.01, -15.36), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 5,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 16",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(0, -4.45), size = Vector3.new(11, 2.8, 3.5) },
			{ offset = Vector2.new(10.74, -16.31), size = Vector3.new(3, 1.5, 3) },
			{ offset = Vector2.new(-10.74, -16.31), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 6,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 17",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -11.16), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(7, -11.16), size = Vector3.new(3.75, 1.5, 3.75) },
		},
		enemyCount = 6,
		roster = { broodSlime, spreadShooter, meleeCharger },
	},
	{
		name = "Mossy Glade 18",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(-7, -8.3), size = Vector3.new(3.75, 1.5, 3.75) },
			{ offset = Vector2.new(7, -8.3), size = Vector3.new(3, 1.5, 3) },
		},
		enemyCount = 6,
		roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Mossy Glade 19",
		arena = "GladeLogs",
		obstacles = {
			{ offset = Vector2.new(11.5, -16), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(-11.5, -16), size = Vector3.new(3.5, 2.8, 7) },
			{ offset = Vector2.new(11.5, 4), size = Vector3.new(3.5, 2.8, 9) },
			{ offset = Vector2.new(-11.5, 4), size = Vector3.new(3.5, 2.8, 9) },
		},
		enemyCount = 6,
		roster = { meleeCharger, broodSlime, spreadShooter },
	},
	{
		name = "Glade Heart",
		arena = "GladeBoss",
		obstacles = {
			{ offset = Vector2.new(-11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, -16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(-11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
			{ offset = Vector2.new(11.42, 16.18), size = Vector3.new(3.9, 3.8, 4.4) },
		},
		enemyCount = 6,
		roster = { broodSlime, broodSlime, spreadShooter },
	},
}

--[[ Where Mossy Glade 1-1..1-10's rooms (`gladeLevelRooms`) start in
     `Balance.Rooms`: after the rooms and the tutorial's. `levelRoom(n)` is
     the nth of them; `levelRooms(first, count)` a run of them. ]]
local LEVEL_BASE = #rooms + #tutorialRooms

local function levelRoom(n: number): number
	return LEVEL_BASE + n
end

local function levelRooms(first: number, count: number): { number }
	local list = {}
	for n = first, first + count - 1 do
		table.insert(list, levelRoom(n))
	end
	return list
end

--[[ The Drowned Village's rooms (`drownedRooms`) follow Mossy Glade
     1-1..1-10's in `Balance.Rooms`, and Bogheart Caverns' (`bogheartRooms`)
     follow those. `roomsAfter(base, count)` is the run of `count` rooms
     after `base`. ]]
local DROWNED_BASE = LEVEL_BASE + #gladeLevelRooms
local BOGHEART_BASE = DROWNED_BASE + #drownedRooms
--[[ Thornwood 2-1..2-10's, the Drowned Village 3-1..3-15's, Bogheart
     Caverns 4-1..4-15's and the Windswept Cliffs 5-1..5-15's rooms
     (`tools/area_levels.py`) follow, in that order. ]]
local THORN_LEVEL_BASE = BOGHEART_BASE + #bogheartRooms
local DROWNED_LEVEL_BASE = THORN_LEVEL_BASE + #thornLevelRooms
local BOGHEART_LEVEL_BASE = DROWNED_LEVEL_BASE + #drownedLevelRooms
local WINDSWEPT_LEVEL_BASE = BOGHEART_LEVEL_BASE + #bogheartLevelRooms
local FROSTPEAK_LEVEL_BASE = WINDSWEPT_LEVEL_BASE + #windsweptLevelRooms

local function roomsAfter(base: number, count: number): { number }
	local list = {}
	for n = 1, count do
		table.insert(list, base + n)
	end
	return list
end

local Balance = {
	Player = {
		maxHealth = 225,
		--[[ Studs per second. Raised in steps over several playtests:
		     repositioning has to be affordable, or the answer to every threat
		     is to stand still and hope. Was 9 — 0.26 room-widths a second,
		     brisker than the footage's 0.19 by choice — then every speed in
		     the game went up by half on the owner's ask (2026-10-22). ]]
		moveSpeed = 13.5,
		--[[ Walking speed multiplier once a room is cleared and its exit gate
		     is open, until the player leaves through it (owner, 2026-10-25:
		     "run faster towards door after the last enemy in the room is
		     killed"). The server says when (`ExitOpen` on Workspace, set
		     with the gate by `RoomController`); the client walks at it. ]]
		exitRush = 1.5,
		baseDamage = 100,
		--[[ Seconds between volleys while stationary. Slowed from 0.45 over
		     playtests: at that pace standing still paid so well that moving
		     stopped being worth it, which hollows out move-or-shoot from the
		     other side. Precision shortens it from here. ]]
		attackCooldown = 0.7,
		--[[ Studs. Past this the archer holds fire rather than shooting at
		     nothing. Must stay inside how far an arrow actually flies, or the
		     archer locks onto enemies its arrows fade before reaching —
		     `tests/Balance.spec.luau` holds that. ]]
		attackRange = 42,
		-- MoveDirection magnitude below which the archer counts as stationary.
		-- Not zero: thumbsticks idle noisy, and a dead archer is an unfair one.
		stationaryThreshold = 0.05,
		-- Seconds the archer must be still before firing resumes. Small, but
		-- non-zero stops a player machine-gunning by tapping the stick.
		stationaryDelay = 0.1,
		--[[ Every weapon in hand is drawn this much larger than its
		     `Config/Weapons` scale, about its grip, so the hand stays on the
		     handle (owner, 2026-10-26: "make weapon models 20% bigger in the
		     players hand"). Presentation only: shots leave from
		     `Aim.shotOrigin` and a blade hits its `SwingBox`, whatever the
		     model's size. ]]
		heldWeaponScale = 1.2,

		--[[
			The dash.

			Move-or-shoot gives the player exactly one answer to a volley
			already in the air: walk out of it, which against a Lancer's shot
			— two and a half times walking speed — is no answer at all. The
			dash is the escape that makes a bad position recoverable instead
			of fatal.

			It costs what it is worth. Dashing is moving, so the stationary
			timer resets and the archer stops firing — the way out of a fan is
			paid for in the shots not taken while leaving. Nothing about
			firing needed changing for that; it falls out of driving the
			Humanoid rather than teleporting.

			Six studs — three player-widths, about a sixth of the room's
			width. Scaled down with the room from the original sixteen and
			shortened to four after playtest, then lengthened by half on the
			owner's ask (2026-10-25, "dash further"): still an escape rather
			than a way across the room. The duration is the shortest that still reads as travel
			rather than as a blink, which matters because a player who cannot
			see where they went cannot aim the next one.
		]]
		--[[ Seconds of standing still before Overdraw reaches its full bonus.
		     Long enough that it is a commitment, short enough that it pays
		     inside a single volley exchange. ]]
		overdrawRamp = 2.5,

		--[[ Every archer crits sometimes, so Deadly Strike (crit damage) is
		     worth something before Precision (crit chance) is drafted. ]]
		critChance = 0.05,
		critMultiplier = 2,
		--[[ Share of an enemy's health under which Execute's bonus applies. ]]
		executeBelow = 0.3,
		--[[ The Warden's new cards (owner, 2026-10-25). Whirlwind's spin hits
		     everything within `radius` of the Warden. Shockwave's wave runs
		     ahead from the slam at `speed` studs a second, `width` wide,
		     hitting each enemy for `share` of the slam's blow as it arrives.
		     Battle Cry stacks once per kill, up to `maxStacks`, and the
		     stacks last `duration` seconds from the last kill. ]]
		whirlwind = { radius = 6.5 },
		shockwave = { speed = 32, width = 4, share = 0.5 },
		battleCry = { maxStacks = 5, duration = 4 },

		--[[ Meteor, the Arcanist's Mythic: every `every`th cast a meteor
		     falls on that cast's target, its circle shown for `delay`
		     seconds, hitting everything within `radius` for `damage` times
		     the caster's damage. ]]
		meteor = { every = 5, delay = 0.9, radius = 6, damage = 3.4 },
		--[[ Earthbreaker, the Warden's Mythic: a dash ends in a leap,
		     `leap` seconds from its end to the slam (the RubySword kit's
		     Earthbreaker clip's Impact marker; `ClassCards.spec` holds them
		     together), then a slam (`slamRadius`, `slamDamage` times his damage) that leaves
		     cracked ground erupting every `crackEvery` seconds for
		     `crackDuration`, for `crackDamage` times his damage. ]]
		earthbreaker = {
			leap = 0.56,
			slamRadius = 5.5,
			slamDamage = 2.1,
			crackRadius = 5,
			crackEvery = 0.5,
			crackDamage = 0.42,
			crackDuration = 3,
		},

		--[[ The class upgrades of 2026-10-27 (`Combat/ClassUpgrades`).
		     Damage is always times the player's own. ]]
		--[[ Phoenix Arrow: every `every`th volley a phoenix flies `speed`
		     studs a second through every enemy for `damage`, dropping a fire
		     patch every `trailStep` studs that burns everything within
		     `trailRadius` for `trailDamage` every `trailEvery` seconds, for
		     `trailDuration`. ]]
		phoenix = {
			every = 8,
			damage = 1.8,
			speed = 70,
			trailStep = 3,
			trailRadius = 1.8,
			trailDamage = 0.12,
			trailEvery = 0.5,
			trailDuration = 2.5,
		},
		--[[ Rain of Arrows: every `every`th volley an arrow goes up; `delay`
		     seconds later `arrows` fall within `radius` of the target, each
		     a `stagger` behind the last, hitting within `arrowRadius` for
		     `damage`. ]]
		arrowRain = {
			every = 6,
			delay = 0.6,
			arrows = 12,
			radius = 4.5,
			stagger = 0.035,
			arrowRadius = 1.3,
			damage = 0.3,
		},
		--[[ Black Hole: every `every`th cast a black orb flies to the target
		     (at the cast's speed) and opens there: for `duration` seconds it
		     drags every enemy within `pullRadius` in at up to `pullSpeed`
		     studs a second (bosses stand), ticking `tickDamage` every
		     `tickEvery`, then implodes for `implodeDamage` within
		     `implodeRadius`. ]]
		blackHole = {
			every = 7,
			duration = 2,
			pullRadius = 8,
			pullSpeed = 9,
			tickDamage = 0.12,
			tickEvery = 0.4,
			implodeRadius = 5,
			implodeDamage = 2.4,
		},
		--[[ Elemental Orbs: casts cycle fire, ice, lightning. Fire burns for
		     `burn` of the hit a second over `burnDuration`; ice slows to
		     `slow` of an enemy's speed for `slowDuration`; lightning arcs on
		     `chain` more times, as bolts at `Projectile.arcSpeed`. ]]
		elemental = {
			burn = 0.18,
			burnDuration = 3,
			slow = 0.5,
			slowDuration = 2,
			chain = 2,
		},
		--[[ Arcane Turret: every `every` seconds of fighting a crystal hovers
		     at `offset` from the Arcanist for `duration`, casting an orb at
		     the nearest enemy every `castEvery` seconds for `damage`. ]]
		turret = {
			every = 10,
			duration = 6,
			castEvery = 0.5,
			damage = 0.35,
			offset = Vector3.new(3, 1.2, 1),
		},

		--[[ The class cards of 2026-11-13 (owner's pick C). Damage is times
		     the player's own, as above. ]]
		--[[ Sniper Shot: `charge` seconds standing still (and as long again
		     after each one) readies a sniper arrow, fired with the next
		     volley: `speedScale` times an arrow's speed, through every enemy
		     to the wall, `damage` and always a crit (`critMultiplier`). ]]
		sniper = {
			charge = 3,
			damage = 0.75,
			speedScale = 1.4,
		},
		--[[ Split Shot: an arrow that kills sends `count` splinters on from
		     the kill, `spread` radians apart about its heading, `damage`
		     each, flying `range` studs. Splinters never split. ]]
		splitShot = {
			count = 3,
			spread = math.rad(25),
			damage = 0.4,
			range = 14,
		},
		--[[ Wind Arrows: a hit's shove again on top (the card's level), and
		     enemy shots within `clearRadius` of the arrow blown away. ]]
		wind = {
			clearRadius = 1.6,
		},
		--[[ Mana Surge: a kill makes the next cast `damage` times as strong,
		     its blast `size` times as wide. ]]
		manaSurge = {
			damage = 1.5,
			size = 1.5,
		},
		--[[ Frost Orb: how long a chill lasts; how slow is the card's. ]]
		frost = {
			duration = 2,
		},
		--[[ Thornwood's six cards (`Config/Abilities`, 2026-11-18). How
		     strong each is, is its card's level.
		     - Web Snare: a webbed enemy is slowed for `web.duration`.
		     - Thorn Burst: every `thorn.every`th volley's arrows burst
		       `thorn.radius` studs round what they hit.
		     - Root Hold: every `root.every`th cast's orbs hold what they
		       hit; a boss is slowed to `root.boss` of its speed instead.
		     - Burr Blight: a stack runs `blight.duration` seconds, at most
		       `blight.stacks` deep.
		     - Ruin Cracks: the slam's mark lasts `ruin.duration`. ]]
		thornwood = {
			web = { duration = 2 },
			thorn = { every = 3, radius = 6 },
			root = { every = 4, boss = 0.6 },
			blight = { stacks = 5, duration = 3 },
			ruin = { duration = 4 },
		},
		--[[ Shield Throw: the dash throws a shield at the nearest enemy
		     within `range`, then on to the nearest not yet struck, `hits` in
		     all, flying `speed` studs a second, `damage` each, and home. ]]
		shieldThrow = {
			hits = 3,
			range = 22,
			hopRange = 14,
			speed = 55,
			damage = 0.5,
		},
		--[[ Blade Storm: every `every`th blow that lands throws the sword
		     `length` studs along the swing and back, `duration` seconds
		     there and back, hitting everything within `radius` of it once
		     going out and once coming back, `damage` a pass. ]]
		bladeStorm = {
			every = 5,
			length = 12,
			duration = 0.9,
			radius = 2.4,
			damage = 0.7,
		},
		--[[ The evolutions (docs/EVOLUTIONS.md; the owner's eight,
		     2026-12-05). Each counts as its pair at their cap, and changes
		     them as follows. Damage is times the player's own or the blow's.
		     - Starburst Volley: the diagonal arrows' damage (1, in full) and
		       the blast's radius, times.
		     - Sunfire Phoenix: a phoenix every `every`th volley, its fire
		       patches `trailRadius` wide for `trailDuration`, the bird
		       `scale` times as big.
		     - Event Horizon: a black hole every `every`th cast, dragging
		       from `pullRadius`, imploding within `implodeRadius` for
		       `implodeDamage`.
		     - Deep Freeze: a chilled enemy struck again is frozen for
		       `seconds` and takes `extra` more from everything; not again
		       for `again` seconds. A boss is slowed to `bossSlow` instead.
		     - Steel Tempest: the spin flings `swords` blades out in a star.
		     - Earthsplitter: the wave `widthScale` times as wide; its crack
		       erupts `eruptDelay` seconds after the wave for `eruptShare`
		       of the blow.
		     - Hemorrhage: a crit deals the bleed left times `burst`.
		     - Blade Halo: `blades` times the ghost daggers; the fan flings
		       them with it, `spread` degrees wide, and they are back in
		       `back` seconds. ]]
		evolutions = {
			starburst = { diagonalDamage = 1, blastScale = 1.5 },
			sunfire = { every = 4, trailRadius = 2.7, trailDuration = 4, scale = 1.4 },
			eventHorizon = { every = 4, pullRadius = 16, implodeRadius = 7, implodeDamage = 3.6 },
			deepFreeze = { seconds = 1.5, extra = 0.25, again = 4, bossSlow = 0.3 },
			steelTempest = { swords = 3 },
			earthsplitter = { widthScale = 2, eruptDelay = 0.55, eruptShare = 0.6 },
			hemorrhage = { burst = 1.5 },
			bladeHalo = { blades = 2, spread = 150, back = 0.9 },
			--[[ The Legendary sixteen (owner, 2026-12-05: "as many as
			     possible"). Multipliers on their Legendary's own numbers
			     where a number is named "Scale" or "times"; counts and
			     clocks otherwise. ]]
			-- a rain every `every`th volley, `arrows` of them within `radius`
			arrowStorm = { every = 3, arrows = 20, radius = 6.5 },
			-- a guaranteed crit every `every`th shot
			deadeye = { every = 3 },
			-- the ghost archers, `side` studs either side of the one behind
			spectralLegion = { side = 2.8 },
			-- the second crystal mirrors the first; each casts a pair `apart`
			twinTurrets = { apart = 0.9 },
			-- more arcs on every hit
			stormSeeker = { arcs = 2 },
			-- times the orbs that circle
			orbitNova = { times = 2 },
			-- the fields' reach and time, times
			stasisField = { radiusScale = 1.5, durationScale = 2 },
			-- times the shards
			prismCascade = { times = 2 },
			-- times the wait between falls
			meteorShower = { waitScale = 0.5 },
			-- Battle Cry's most stacks and how long they last
			warFrenzy = { maxStacks = 10, duration = 6 },
			-- swords a kill raises, and the most at once
			spiritLegion = { perKill = 2, most = 4 },
			-- the share of the next swing's wait a kill takes off, and times the heal
			soulReaper = { haste = 0.9, healScale = 3 },
			-- times the mark's extra
			assassinate = { markScale = 2 },
			-- times the enemies a hit links
			soulWeb = { times = 2 },
		},
		--[[ Sunder: how long a struck enemy takes more; how much is the
		     card's. ]]
		sunder = {
			duration = 3,
		},
		--[[ Wave 2's last five (docs/CLASS-CARDS.md, 2026-11-26). How
		     strong each is, is its card's level; damage is times the
		     player's own.
		     - Echo Slash: each blow strikes what it struck again `echo.delay`
		       seconds later.
		     - Riposte: a shot the swing's guard catches flies back at the
		       enemy nearest where it was fired, within `riposte.seek` studs
		       of that spot (straight back when none is), at `riposte.speed`
		       times an arrow's speed.
		     - Split Orb: an orb's first hit bursts it into shards fanned
		       `shard.spread` apart about its heading, `shard.damage` each,
		       flying `shard.range` studs. Shards never split.
		     - Gravity Well: each blast pulls every enemy within
		       `well.radius` in over `well.duration` seconds, stopping
		       `well.stopAt` from the middle (bosses stand).
		     - Orbiting Orb: orbs circle `orbit.radius` out, `orbit.turn`
		       radians a second, striking what comes within `orbit.reach` of
		       one for `orbit.damage`, the same enemy no sooner than every
		       `orbit.again` seconds, shoving `orbit.knock` of its knockback. ]]
		waveTwo = {
			echo = { delay = 0.15 },
			riposte = { seek = 8, speed = 1.2 },
			shard = { spread = math.rad(30), damage = 0.24, range = 12 },
			well = { radius = 9, duration = 0.35, stopAt = 1.5 },
			orbit = {
				radius = 5,
				turn = 2.2,
				reach = 1.6,
				again = 0.7,
				damage = 0.3,
				knock = 0.35,
			},
		},
		--[[ The Assassin's cards (owner, 2026-11-15; docs/CLASS-CARDS.md).
		     What each level is worth is the card's (`Config/Abilities`);
		     these are the rest.
		     - Backstab counts a strike from within `backstabArc` degrees
		       round the enemy's back.
		     - Serrated Edge's opening lasts `serratedDuration` seconds.
		     - Bleed holds up to `stacks` cuts and lapses `duration` after
		       the last one.
		     - Poison Trail's cloud is `radius` wide round the middle of the
		       dash, hurting every `every` seconds for `damage` times a
		       strike.
		     - Fan of Knives: every `every`th strike that lands throws the
		       fan, `spread` degrees wide, each knife `damage` times a
		       strike, flying `range` studs at `speed` times an arrow's.
		     - Death Mark looks for its next enemy within `reach` studs of
		       where the last one fell.
		     - Phantom Blades circle `radius` out, `turn` radians a second,
		       cutting what comes within `reach` of one for `damage` times a
		       strike, the same enemy no sooner than every `again` seconds.
		     - Thousand Cuts: every `every` seconds of fighting, up to `most`
		       enemies within `range` are struck `gap` seconds apart, each
		       for `damage` times a strike.
		     A phantom blade's cut and a shadow's strike shove `knock` of an
		     enemy's knockback, as a dagger's slash does: seen in Studio
		     (2026-11-16), full shoves kept everything out of the daggers'
		     own reach. ]]
		assassin = {
			backstabArc = 150,
			serratedDuration = 3,
			bleed = { stacks = 5, duration = 4 },
			poison = { radius = 4.5, every = 0.5, damage = 0.15 },
			knives = { every = 4, spread = 70, damage = 0.35, range = 18, speed = 1.2 },
			deathMark = { reach = 60 },
			phantom = {
				radius = 5.5,
				turn = 2.6,
				reach = 1.4,
				again = 0.7,
				damage = 0.3,
				knock = 0.35,
			},
			thousandCuts = {
				every = 10,
				most = 8,
				range = 45,
				gap = 0.09,
				damage = 1.2,
				knock = 0.35,
			},
		},
		--[[ The themed sets' seven daggers' own effects (owner, 2026-11-18;
		     docs/CLASS-CARDS.md "The themed daggers' seven"), each a card
		     only its dagger carries (`weaponOnly`). What each level is worth
		     is the card's (`Config/Abilities`); these are the rest. A
		     "strike that lands" is a swing that struck something.
		     - Wishing Star (Twinkle): every `every`th strike that lands
		       drops a star on the first enemy struck, landing `delay` later
		       and bursting `radius` round it.
		     - Spur Rowel (Spur): the double stab flings a rowel at the
		       nearest enemy within `range`, then on to the nearest not yet
		       struck within `hopRange`, flying `speed` studs a second,
		       `damage` times a strike a hop (Shield Throw's flight).
		     - Splash Wave (Squirt): every `every`th strike that lands
		       splashes `radius` round the first enemy struck, and what it
		       soaks moves `slow` slower for `duration` seconds.
		     - Combo Counter (Token): each strike that lands adds `step`,
		       up to the card's; a hit on the Assassin empties it.
		     - Comet Crash (Comet): a strike's comet crashes `delay` after
		       it, `radius` round the enemy, one comet an enemy at a time.
		     - Bell Chime (Bellchime): every `every`th strike that lands
		       holds everything within `radius` of the Assassin (a boss is
		       slowed to `boss` of its speed instead), `damage` times a
		       strike.
		     - Lava Burst (Embershard): the double stab's lava runs
		       `length` studs on from the stab, `width` wide, at `speed`
		       studs a second, and sets what it meets burning for `burn`
		       seconds (Blaze's rate).
		     The splash and the lava shove `knock` of an enemy's knockback,
		     as a dagger's slash does; the bell holds, so shoves nothing. ]]
		daggers = {
			knock = 0.35,
			star = { every = 5, delay = 0.35, radius = 6 },
			spur = { range = 12, hopRange = 14, speed = 45, damage = 0.5 },
			splash = { every = 3, radius = 5, slow = 0.3, duration = 2 },
			combo = { step = 0.03 },
			comet = { delay = 1.5, radius = 5 },
			bell = { every = 6, radius = 8, damage = 0.4, boss = 0.6 },
			lava = { length = 10, width = 4, speed = 28, burn = 3 },
		},
		--[[ The owner's picks of 2026-11-03, from `docs/CARD-IDEAS.md`.
		     Damage is always times the player's own, and every one of these
		     was aimed at the band the live cards already sit in: cards are
		     not where power is added (PR #342). ]]
		--[[ Windrunner: every volley banks a stack worth `perStack` move
		     speed, up to `maxStacks`; they all lapse `duration` seconds
		     after the last volley. `perStack` is the card's level. ]]
		windrunner = {
			maxStacks = 3,
			duration = 2,
		},
		--[[ Thornfall: an enemy killed by an arrow plants arrows in the
		     ground, which fire outward `delay` seconds later, spread evenly
		     round the circle, each for `damage`. How many is the card's
		     level. ]]
		thornfall = {
			delay = 0.25,
			damage = 0.3,
			speed = 55,
			lifetime = 1.1,
		},
		--[[ Headhunter: every Nth shot (the card's level, inverted) is a
		     guaranteed crit at `multiplier` times the crit it would have
		     been, so it stacks with Deadly Strike rather than replacing
		     it. ]]
		headhunter = {
			multiplier = 1.5,
		},
		--[[ Ghost Quiver: a spectral archer holds `behind` studs behind the
		     player and copies every volley at `damage`, `delay` seconds
		     late so the two volleys read as two. 0.3 (2026-11-27, from 0.4):
		     it copies the whole volley, Multishot and all, so it sits at the
		     share Orbiting Orb's and Phantom Blades' minions strike for. ]]
		ghostQuiver = {
			behind = 4,
			damage = 0.3,
			delay = 0.12,
		},
		--[[ Twin Elements: every cast is two orbs `spacing` apart, one fire
		     and one ice, each for `damage`. Fire burns as Elemental Orbs'
		     does; ice slows to `slow` for `slowDuration`. ]]
		twinElements = {
			spacing = 1.6,
			damage = 0.7,
			slow = 0.6,
			slowDuration = 1.5,
		},
		--[[ Time Dilation: a kill leaves a field `radius` wide in
		     which enemies move at `slow` of their speed and their shots fly
		     at `shotSlow` of theirs. How long it lasts is the card's
		     level. ]]
		timeDilation = {
			radius = 6,
			slow = 0.5,
			shotSlow = 0.5,
		},
		--[[ Prismatic Burst: an orb that kills bursts into shards that seek
		     the nearest enemy, each for `damage`. How many is the card's
		     level. ]]
		prismaticBurst = {
			damage = 0.3,
			speed = 42,
			lifetime = 1,
			homing = 9,
		},
		--[[ Vengeful Spirit: an enemy killed by a blow rises as a sword
		     that hovers by its killer for `duration`, striking the nearest
		     enemy within `reach` every `strikeEvery` for `damage`. Only
		     `most` stand at once, and a new kill refreshes the oldest
		     rather than adding another. ]]
		vengefulSpirit = {
			duration = 6,
			strikeEvery = 0.8,
			damage = 0.4,
			reach = 9,
			most = 2,
			offset = Vector3.new(-2.6, 1.4, -1),
		},
		--[[ Guard Break: the slam throws what it hits `studs` further than
		     the blow's own knockback and holds it for `stagger`. `studs` is
		     the card's level. ]]
		guardBreak = {
			stagger = 0.4,
		},
		--[[ Bull Rush: the dash runs enemies down, hitting everything within
		     `width` of its path for the card's level times the player's
		     damage and shoving them `shove` studs aside. ]]
		bullRush = {
			width = 3.2,
			shove = 5,
			stagger = 0.3,
			--[[ Seconds nothing can hurt him from the dash's start. Well past
			     `dash.duration` (0.12): he must feel safe going in, and the
			     server only hears of the dash a moment after it begins. ]]
			immune = 0.4,
		},
		--[[ Blood Pact: under `below` of health a melee class's blows carry
		     the card's level as extra damage (an Epic, so 0.3 / 0.5, under
		     Execute's Legendary 0.4 / 0.8). ]]
		bloodPact = {
			below = 0.5,
		},

		--[[ The nineteen of 2026-11-27 (docs/CARD-IDEAS.md, owner: "Build all
		     nineteen"). What each level is worth is its card's
		     (`Config/Abilities`); these are the rest. Damage is times the
		     player's own; every one aimed at the band its peers sit in.
		     - Hunter's Mark: the enemy nearest within the attack's range is
		       marked (Sunder's mark), refreshed every `refresh` seconds for
		       `hold`.
		     - Pin Down: an enemy is rooted no sooner than every `again`
		       seconds; a boss is slowed to `boss` instead.
		     - Serpent Arrow: arrows weave `amplitude` studs either side of
		       their line, once every `wavelength` studs; a bite is shown no
		       more than every `shown` seconds.
		     - Trick Shot brings `bounces` of its own.
		     - Barrage: `charge` seconds still (and as long since the last)
		       readies a fan `spread` wide, each arrow `damage`.
		     - Skyfall: every `every`th volley a leap `airborne` seconds
		       long, untargetable, landing in a ring of `arrows`, each
		       `damage`, flying `speed` studs a second for `lifetime`.
		     - Siphon heals every `every`th cast that lands.
		     - Overcharge: every `every`th cast costs `cost` of max health
		       (never the last point; no charge without it).
		     - Rune Circle: a rune `radius` wide burns every `every` seconds
		       for `damage`, for `duration`.
		     - Arcane Tether: a tie to the nearest enemy within `reach`, for
		       `duration`; at most `most` ties a player at once.
		     - Starfall: `meteors` on the nearest enemies within `range`,
		       `stagger` apart, each warned for `delay`, `radius` wide, for
		       `damage`.
		     - Singularity: `charge` seconds still grows the orb; the next
		       cast rolls it through everything at `speedScale` of an orb's
		       speed for `damage`, dragging what is within `pullRadius` at
		       `pullSpeed` studs a second.
		     - Bellow: every `every`th blow shouts `radius` round him,
		       shoving `shove` studs with `stagger`.
		     - Stone Skin: `charge` seconds still raises the guard.
		     - Grave Chains: a boss is slowed to `boss` instead.
		     - Blade Cyclone: `charge` seconds still and the blades whirl,
		       on Orbiting Orb's machinery (`orbit`).
		     - Reaper's Harvest: a kill heals `heal` of max health.
		     - Colossus: the body `scale` times its size, `health` more max
		       health, and every `every`th slam quakes `radius` round him
		       for `damage`. ]]
		huntersMark = { refresh = 0.2, hold = 0.45 },
		pinDown = { again = 3, boss = 0.6 },
		serpent = { amplitude = 1, wavelength = 9, shown = 1.2 },
		trickShot = { bounces = 1 },
		barrage = { charge = 2, spread = math.rad(50), damage = 0.4 },
		skyfall = {
			every = 12,
			airborne = 0.8,
			arrows = 16,
			damage = 0.5,
			speed = 55,
			lifetime = 0.8,
		},
		siphon = { every = 3 },
		overcharge = { every = 4, cost = 0.03 },
		runeCircle = { radius = 2.5, damage = 0.12, every = 0.5, duration = 3 },
		arcaneTether = { reach = 12, duration = 4, most = 2 },
		starfall = {
			meteors = 3,
			range = 30,
			stagger = 0.15,
			delay = 0.9,
			radius = 4,
			damage = 1.1,
		},
		singularity = {
			charge = 4.5,
			damage = 2,
			speedScale = 0.55,
			pullRadius = 3.5,
			pullSpeed = 10,
		},
		bellow = { every = 5, radius = 8, shove = 5, stagger = 0.3 },
		stoneSkin = { charge = 1.2 },
		graveChains = { boss = 0.6 },
		bladeCyclone = {
			charge = 1,
			orbit = {
				radius = 3.6,
				turn = 5,
				reach = 1.6,
				again = 0.6,
				damage = 0.2,
				knock = 0.35,
			},
		},
		reapersHarvest = { heal = 0.015 },
		colossus = { scale = 1.35, health = 0.4, every = 3, radius = 12, damage = 1.2 },

		--[[
			Momentum: "attack speed rises while moving". Nothing fires on the
			move here, so the speed is banked by moving and spent after:
			having moved for at least `windup` seconds, the first `duration`
			seconds of shooting after you stop fire faster. Rewards stepping
			out of a shot and answering straight back.
		]]
		momentum = {
			windup = 0.5,
			duration = 2,
		},

		dash = {
			distance = 6,
			duration = 0.12,
			--[[
				Long enough that it is a decision rather than a second
				movement speed.

				Raised from 1.2 after playtest. At just over a second the dash
				was close enough to always-available that it stopped being a
				resource and started being how you walked. At four it is the
				thing you save for the fan you did not see coming — which only
				works because `DashBar` shows the player where it is.
			]]
			cooldown = 4,
		},
	},

	Projectile = {
		--[[
			Measured, not tuned: Archero 2's arrows cross about 5.5 room-widths
			a second (1080p footage at 60 fps, ~1,840 px/s against a 336 px
			floor — see docs/RESEARCH-archero.md §7). Across our 35-stud room
			that is about 190.

			This was 17.4 for a long stretch, a number that came from scaling
			an older, slower value down with the room. It made a volley
			something you watched travel; in the reference it is all but
			instant, and the cost of standing still is the enemy fire you are
			not dodging, not the wait for your own arrow.

			Then slowed to 110 at playtest — about 58% of the footage — because
			at full footage speed the arrows read as flying too fast. Still
			fast enough to land before most targets can step aside. Then
			×1.5 with every other speed (2026-10-22), to 165: still under
			the footage's 190. Then halved (owner, 2026-10-24: "half both of
			them", the arrow and the mage orb), to 82.5: the orb, at the
			Arcanist's 0.6, flies 49.5.
		]]
		speed = 82.5,
		--[[ 45 studs of flight, the reach playtesting settled on: a little
		     over `Player.attackRange`, so a shot at the edge of range
		     arrives, and not so far that arrows sail on after the fight.
		     Held as a distance by `Balance.spec`, so this follows `speed`. ]]
		lifetime = 45 / 82.5,
		--[[
			The longest a projectile moves before its hit tests run again.

			At footage speed an arrow covers about three studs a frame — more
			than its own length — and the overlap pass only sees what the
			arrow is touching on the moment it runs. So flight is cut into
			sub-steps no longer than this, each with its own overlap pass and
			sweep. Under half the arrow's length keeps the dead-zone argument
			in `tests/HitDetection.spec.luau` true however fast arrows go.
		]]
		maxStepTravel = 1.2,
		--[[ Diagonal Arrows' two extra arrows, either side of the aim. The
		     footage's fan measures about ±30°, not the ±45° of the original
		     Archero. ]]
		diagonalAngle = math.rad(30),
		--[[
			Ricochet, as Archero 2's card has it: "Bullets can bounce between
			monsters". After a hit the arrow leaves for the nearest *other*
			enemy within `ricochetRange`, at `ricochetDamageScale` of the
			damage it arrived with. The scale is the original game's roughly
			-30% per bounce, from the teardown; the footage shows no number.
		]]
		ricochetRange = 14,
		--[[ 0.6 (owner, 2026-10-25: every upgrade a little weaker, pets and
		     weapons to carry a player's power); was 0.7. ]]
		ricochetDamageScale = 0.6,
		--[[ How far ahead a Tracking Eye arrow looks for something to curve
		     towards. Under the archer's targeting range, so it bends shots
		     at the fight rather than hunting across the room. ]]
		homingRange = 20,
		--[[ Seconds between Multishot's volleys. Short enough that they read
		     as one attack; long enough that the next arrow is a second chance
		     at a target that moved. Held under the fastest fire rate by
		     `Balance.spec`. ]]
		multishotInterval = 0.12,
		--[[ Seconds before Arcane Echo casts again: longer than Multishot's
		     gap, so a slow orb's echo reads as a second cast. ]]
		echoInterval = 0.2,
		--[[ Radians between the arrows of Double Shot's narrow spread. ]]
		doubleShotSpread = math.rad(9),
		--[[ Radians between the arrows of a second Rear or Side arrow. ]]
		extraArrowSpread = math.rad(12),
		--[[ Where Diagonal Arrows' second pair flies, from the aim. ]]
		wideDiagonalAngle = math.rad(45),
		--[[ Studs an arrow must travel for Long Shot's full bonus. About half
		     the room's length: point-blank shots get nothing extra. ]]
		farRange = 30,
		--[[ Soul Chain: the share of a hit each linked enemy takes, and how
		     far from the one hit a link reaches. ]]
		linkShare = 0.4,
		linkRange = 10,
		--[[ The link is a fireball that leaps from the enemy hit to each one
		     linked, landing its share as it lands (owner, 2026-11-11: "soul
		     link should be like brand ult"; `Shared/Combat/SoulBounce`): its
		     speed over the ground, and the least and most seconds one leap
		     takes. Who is linked and for how much is unchanged. ]]
		linkHop = { speed = 40, min = 0.14, max = 0.26 },
		--[[ Chain Lightning's arc is a bolt, not an orb in flight (owner,
		     2026-11-11: "like the stattik shiv effect"): a ricochet off a
		     shot that carries the card leaves at this speed, so each hop
		     lands a few hundredths of a second after the last. It lives
		     `arcLife` seconds, not an arrow's: a projectile only moves on a
		     server step, so its life is counted in steps, and this is enough
		     of them to cross the reach on a server running at half speed
		     while one that finds nothing still dies in a blink. Damage, reach
		     and the number of arcs are Ricochet's, as before. ]]
		arcSpeed = 320,
		arcLife = 0.1,
		--[[
			Half the width of the drawn arrow, and half the width of the box
			the server sweeps. These two numbers are the hitbox *and* the
			visual, which is the point: a projectile that is shown as a long
			dart but simulated as a tiny sphere only counts from its nose, so
			shots that plainly connected along the shaft did nothing.
		]]
		radius = 0.35,
		--[[ Studs above the floor every player arrow flies at, wherever the
		     archer's body is. Low, so it passes through every enemy's hitbox:
		     the shortest is the Moss Slime's 2.2 (owner, 2026-10-22: "make the
		     Charger's hitbox fit the slime ... and lower the arrow height to
		     match"). `Balance.spec` holds it inside every hitbox. ]]
		height = 1.1,
		--[[
			Length of that arrow, along its direction of travel. Shared rather
			than a client constant, because the server has to sweep the same
			shape the player is looking at.

			Long, because Archero reads its shots as beams rather than as
			pellets and a short dart is almost invisible at phone size.

			Three studs, about one and a half player-widths, matching the
			arrow-to-body proportion in the footage. Body-sized, so it did not
			scale with the room the way speed did.

			This number is not free. A shape cast ignores anything it already
			intersects when it starts, so the arrow's forward half is a dead
			zone the sweep cannot see into — 1.5 studs here, against
			`maxStepTravel` of travel per sub-step. ProjectileFlight pays for
			that with a per-step overlap pass; without it, a target that walks
			into the arrow's front half is never hit.
		]]
		length = 3,
		--[[
			Studs between neighbouring arrows in a multi-arrow volley.

			Tight on purpose. Extra arrows fly in a lane beside each other,
			not in a fan, so that a volley aimed at one enemy puts *all* of
			it into that enemy — which is the thing a fan stops doing the
			moment the target is more than a few studs away.

			`tests/AbilityEffects.spec.luau` holds this to the width of the
			narrowest enemy: widen it far enough and the outer arrows of a
			full-stack volley start sailing past the thing they were aimed
			at, which is the bug this replaced.
		]]
		parallelSpacing = 0.85,
		--[[
			Diameter of an enemy shot, which is a round orb rather than an
			arrow — that is what the reference footage shows, and it means a
			player can tell incoming fire from their own by shape alone.

			Swept as a cube of this size on the server, so the hitbox is the
			orb on screen. Larger than an arrow is wide on purpose: enemy fire
			is slow, and the thing that has to be readable at a glance on a
			phone is what is coming at you.
		]]
		enemyOrbDiameter = 1.2,
		-- Hard cap on live server projectiles. Phase 3 abilities multiply volley
		-- size aggressively; this is the backstop.
		maxActive = 400,
	},

	--[[
		What Blaze sets alight. A hit burns for `duration` seconds, ticking
		every `tick`, and a fresh hit *refreshes* the burn at the stronger of
		the two rates rather than adding to it — so Front Arrow and Double
		Shot cannot stack it into a second weapon. `Balance.spec` holds a
		whole burn under the hit that lit it.
	]]
	--[[ How a hit shoves an enemy. Each archetype's `knockback` is how far;
	     this is how long the slide takes to come to rest. Short enough to
	     read as an impact, long enough to be seen at all. ]]
	Knockback = {
		slideTime = 0.25,
		--[[ Seconds after a hit that an enemy only slides with the shove (the
		     slide's whole length): it does not walk, carry a lunge forward or
		     start an attack, then takes up where it was. Without it a Bramble Boar's charge (24 to
		     28 studs a second) cancelled the push and hits looked weightless
		     (owner, 2026-10-25: every enemy but a boss is knocked back). ]]
		stagger = 0.25,
	},

	--[[ Blaze. How long a burn lasts is the card's level; `rate` is the
	     share of the arrow's damage it burns for each second. ]]
	Burn = {
		-- 0.16 with every upgrade made a little weaker (2026-10-25); was 0.2
		rate = 0.16,
		tick = 0.5,
	},

	--[[ The draft (docs/RESEARCH-archero2.md; the upgrade card design).
	     Cards are dealt weighted by rarity (`Config/Rarities`), and a run
	     may redeal a hand this many times. ]]
	Draft = {
		rerollsPerRun = 2,
	},

	--[[
		Damage scale, from Archero 2 (docs/RESEARCH-archero2.md §3). A fresh
		hero there has 225 HP and hits for 100; a first-wave grunt dies in
		three hits; about four enemy hits kill the hero. So: player numbers
		are set to exactly those, enemy health keeps the ratios playtesting
		gave the archetypes with the Charger at three hits, and enemy damage
		is a quarter of the player for the common hit, more for the
		archetypes whose whole threat is one heavy blow.

		`Balance.spec` holds these as relationships, so a retune that keeps
		the shape passes and one that loses it fails.
	]]
	Enemies = {
		MeleeCharger = meleeCharger,
		SpreadShooter = spreadShooter,
		--[[ The Lancer is still benched, but its stand-in has gone: the Ember
		     Wilf was removed as an enemy (owner, 2026-10-31) and nothing took
		     its place, so the rooms that wanted a drawn line to step out of
		     have no enemy that draws one. Its config is `_lineSniper` below,
		     untouched -- add `Lancer = _lineSniper` here and put it in those
		     rosters to bring it back. Left to the owner because it changes
		     five rooms' difficulty. ]]
		Tank = tank,
		Burrower = burrower,
		BroodSlime = broodSlime,
		BabySlime = babySlime,
		SlimeKing = slimeKing,
		BrambleBoar = brambleBoar,
		BurrThistle = burrThistle,
		BrambleSow = brambleSow,
		Boarlet = boarlet,
		BrambleLurker = brambleLurker,
		Broodmother = broodmother,
		Thornling = thornling,
		-- Bogheart Caverns
		SporePuff = sporePuff,
		Glowcap = glowcap,
		Shellback = shellback,
		GrandmotherGulp = grandmotherGulp,
		-- Drowned Village (2026-11-07: its portal opened)
		HollowFisherman = hollowFisherman,
		OldTollcrab = oldTollcrab,
		-- the Windswept Cliffs (2026-11-27: its portal opened)
		Harpy = harpy,
		GustShaman = gustShaman,
		CliffGoat = cliffGoat,
		StormRoc = stormRoc,
		TempestRoc = tempestRoc,
		-- Frostpeak Pass (docs/FROSTPEAK-PASS.md)
		SnowSprite = snowSprite,
		Yeti = yeti,
		FrostGolem = frostGolem,
		GlacierGolem = glacierGolem,
		Rimeheart = rimeheart,
	},

	--[[
		Archetypes that are built but have no room to stand in yet.

		`Enemies` is the roster's vocabulary and `tests/Balance.spec` holds
		it to that: everything in it is introduced somewhere in the game.
		That is the right rule and it leaves nowhere to put a finished
		enemy whose area is not built -- the Lancer has been homeless since
		the Ember Wilf stopped standing in for it. (The Hollow Fisherman was
		here until the Drowned Village opened, 2026-11-07, and the Windswept
		Cliffs' five until their portal did, 2026-11-27.)

		So they live here instead: real configs, out of every roster, and
		`Remotes.DebugSpawnEnemy` reaches them in Studio so one can be
		fought before its area exists. Moving one in is cutting a line and
		adding it to a roster.
	]]
	Benched = {
		Lancer = _lineSniper,
	} :: { [string]: EnemyConfig },

	--[[
		How a splitting enemy's pieces leave it, after Zac's Cell Division
		in League of Legends: the body bursts and its pieces are flung out in
		arcs, land with a squash, and only then are enemies. Until they land
		they are untargetable and harmless — a piece in the air is a warning,
		not a threat.
	]]
	Split = {
		--[[ Studs from where it fell to where a piece lands. ]]
		reach = 5,
		--[[ Seconds in the air, and how high the arc peaks. ]]
		flight = 0.5,
		arcHeight = 3.5,
		--[[ Seconds a landed piece wobbles before it becomes an enemy. ]]
		settle = 0.25,
	},

	--[[ Drawn tell for a `Line` shot: how thick the line is, and how far past
	     the target it reaches so the player can see it is a line rather than a
	     distance. ]]
	--[[
		A boss's hit pushing the player (the Slime King's slam, lash and chest
		bump). The client drives its own character for `duration`, as the
		dash does, so walls stop it the way they stop walking; the server
		says only which way and how far.
	]]
	Shove = {
		duration = 0.22,
	},

	--[[ The Windswept Cliffs' Wind Tunnel rooms (docs/WINDSWEPT-CLIFFS.md,
	     Levels; `RoomConfig.gust`, `Arena/WindGusts`): every `every`
	     seconds a gust crosses the room, one way and then the other, shown
	     by white streaks `warn` seconds before it pushes each player `push`
	     studs (a push that can carry them over an edge). Enemies are not
	     moved. ]]
	WindGust = {
		every = 8,
		warn = 1.5,
		push = 4,
	},

	--[[ Frostpeak Pass's ice (docs/FROSTPEAK-PASS.md, "The ice"): a floor
	     the room is built with (`RoomConfig.ice`) or one a stomp leaves for
	     a few seconds (`EnemyLunge.ice`, `Arena/IcePatches`). On it a
	     player's feet do not grip: they speed up and slow down at `grip`
	     studs a second each second in place of at once, so letting go
	     carries them on (`Input/IceSlide`). From walking speed that is
	     speed squared over twice the grip: about 3 studs, in under half a
	     second. They shoot from the moment they let go, as on any floor
	     (non-negotiable 6). A dash is not slowed and does not slide. ]]
	Ice = {
		grip = 30,
		--[[ Under this speed a slide has stopped. ]]
		rest = 0.6,
		--[[ What a patch a stomp leaves is drawn as (`Fx/IceFx`). ]]
		color = Color3.fromRGB(150, 214, 255),
	},

	--[[ Frostpeak Pass's Icefall rooms (docs/FROSTPEAK-PASS.md, Levels;
	     `RoomConfig.icefall`, `Arena/Icefall`): every `every` seconds
	     `count` icicles fall, one of them on a player, each a ring `radius`
	     studs round on the floor for `warn` seconds before it lands for
	     `damage`. Enemies are not hurt. ]]
	Icefall = {
		every = 6,
		warn = 1,
		radius = 4,
		damage = 40,
		count = 3,
	},

	--[[ A chill (the Snow Sprite's snowflake, the Yeti's snowball,
	     Rimeheart's fist): the player walks at `slow` of their speed until
	     it wears off. A new chill starts the time again; they never stack.
	     A dash is not slowed. ]]
	Chill = {
		slow = 0.7,
		color = Color3.fromRGB(170, 226, 255),
	},

	Telegraph = {
		--[[ A boss's warnings (the Slime King's handoff): red where a slam
		     or a lash will land, and a green shockwave ring when a slam hits.
		     A lane's width is the lash's own (`EnemyBoss.lash.width`), sent
		     with it. ]]
		bossColor = Color3.fromRGB(255, 70, 40),
		shockColor = Color3.fromRGB(190, 240, 120),
		shockDuration = 0.45,
		--[[ Goo flung off the Slime King's fist as it splats (the design's
		     lash): this many droplets, gone after this many seconds. ]]
		gooDroplets = 12,
		gooDuration = 0.8,
		--[[ A lash's grab: a square flash where the fist closed, this many
		     studs across, for this many seconds. ]]
		grabDuration = 0.25,
		grabSize = 2.6,
		--[[
			King Bloblin's effects, from the owner's design pages (Royal
			Bounce's royal-bounce-fx.js and King Bloblin Fight's lash):
			every one built of cubes and square tiles, nothing round. Sizes
			are studs, times seconds. Decoration is scaled by the device
			tier's `bossFxShare`; the warnings never are.
		]]
		king = {
			--[[ The landing warning: one-stud tiles filling the circle, its
			     edge tiles brighter, fading in, then pulsing faster (2 to 8
			     beats a second) as the fall nears; a white-gold flash as he
			     lands. ]]
			tile = 1,
			tileFadeIn = 0.37,
			pulseFrom = 2,
			pulseTo = 8,
			flashColor = Color3.fromRGB(255, 244, 200),
			flashTime = 0.3,
			--[[ The shockwave: cubes in a ring from the circle's edge out to
			     the shock radius, shrinking as they go, lime to gold. ]]
			shockCubes = 40,
			shockFrom = 1.6,
			shockTo = 0.3,
			shockLime = Color3.fromRGB(180, 221, 70),
			shockGold = Color3.fromRGB(255, 200, 60),
			--[[ Debris kicked up off the circle's edge on the far side from
			     the camera, and dust thrown out across the floor. ]]
			debrisCubes = 7,
			debrisSize = { 1.0, 1.6 },
			debrisRise = 2.2,
			debrisTime = 0.6,
			dustCubes = 18,
			dustSize = { 0.5, 1.0 },
			dustReach = { 6, 13 },
			dustTime = 1.1,
			moss = Color3.fromRGB(151, 201, 68),
			tan = Color3.fromRGB(196, 164, 112),
			gold = Color3.fromRGB(255, 200, 60),
			--[[ The wind-up's tell: gold cubes popping off his crown from 0.15
			     to 0.75 s in. ]]
			crownCubes = 6,
			crownCubeSize = 0.7,
			crownFrom = 0.15,
			crownTo = 0.75,
			--[[ Winded: cube stars circling over his crown, twice a loop. ]]
			stars = 4,
			starSize = 0.9,
			starRadius = 3.6,
			starLift = 2,
			starTurnsPerSecond = 2 / 1.4,
			starWhite = Color3.fromRGB(255, 252, 230),
			--[[ The lash lane: tiles this size, four across its 3.5, its
			     ends stepped in; filling row by row over the lash's tracking
			     (`laneFill`, its `track`), white as it locks, then pulsing
			     to the impact. It starts `laneStart` out, at his edge, and is
			     a solid red the player reads as "he strikes here". ]]
			laneTile = 0.875,
			laneStart = 3.3,
			laneHeight = 0.2,
			laneFill = 0.4,
			laneTracking = 0.25,
			laneColor = Color3.fromRGB(225, 25, 25),
			lanePulse = Color3.fromRGB(255, 105, 80),
			lanePulseRate = 10,
			laneLockFlash = 0.08,
			--[[ The fist's splat: a stepped cross of slime tiles 5 across,
			     and a ring of cubes thrown 3 out over the hold. ]]
			splatTile = 1,
			splatRing = 8,
			splatRingSize = 0.6,
			splatRingReach = 3,
			slime = Color3.fromRGB(151, 201, 68),
			slimeLight = Color3.fromRGB(180, 221, 70),
			gooSize = { 0.3, 0.5 },
			gooReach = 4,
			--[[ The chest bump: a square of cubes out from his belly. ]]
			bumpCubes = 24,
			bumpFrom = 2,
			bumpTo = 10,
			--[[ Colour flashes the model cannot carry: his eyes flare in the
			     wind-ups and dim when winded, his gems flash in the bounce's
			     wind-up, and the lashing arm glows as it coils. ]]
			eyeGlow = Color3.fromRGB(253, 253, 106),
			eyeDim = 0.45,
			armGlow = Color3.fromRGB(200, 245, 82),
			glowRate = 8,
		},
		--[[ The player's own area attacks (the Mythics): the Meteor's circle,
		     rock and blast, and Earthbreaker's slam and glowing cracks. Warm,
		     so they never read as an enemy's red. ]]
		meteorColor = Color3.fromRGB(255, 150, 60),
		meteorHeight = 45,
		quakeColor = Color3.fromRGB(255, 190, 90),
		crackColor = Color3.fromRGB(255, 110, 40),
		lineThickness = 0.35,
		lineOvershoot = 5,
		lineColor = Color3.fromRGB(236, 92, 84),
		--[[ Radius of the marker showing where something is about to surface.
		     Wider than the enemy so stepping to its edge is not enough. ]]
		groundRadius = 3,
		groundColor = Color3.fromRGB(255, 150, 60),
		--[[ A Spore Puff's cloud (`EnemyBurst`): the ring it hurts inside,
		     and the puff that blooms in it, the puff's own pink gone sickly. ]]
		sporeColor = Color3.fromRGB(170, 230, 90),
		sporeCloudColor = Color3.fromRGB(214, 150, 190),
		--[[
			The footprint, drawn instantly at full size and left there.

			The growing disc is a countdown and has to stay one, but on its own
			it spends the first third of a 0.75s warning as almost nothing —
			which is most of the time the player had. This says *where* at
			once, and the fill still says *when*.
		]]
		groundOutlineTransparency = 0.76,

		--[[
			The dive, which is the opposite event and is drawn as the opposite
			shape: a disc that collapses inward rather than growing outward.

			Growing means something is coming up here. Shrinking means
			something went down here. Two events that used to be one silent
			pop now read as a pair without the player being taught anything.
		]]
		diveDuration = 0.45,
		diveRadius = 3,
		diveColor = Color3.fromRGB(150, 230, 180),

		--[[ Where an enemy is about to appear. Red, and drawn at the arriving
		     body's own size times this, so a Bulwark's warning is visibly
		     bigger than a Charger's before either exists. ]]
		spawnColor = Color3.fromRGB(226, 70, 70),
		spawnMarkerScale = 1.35,
	},

	--[[ Colour an enemy flashes to while winding up a telegraphed shot. The
	     tell has to be visible before the projectile exists, or the telegraph
	     is decoration. ]]
	TelegraphColor = Color3.fromRGB(255, 226, 150),
	--[[ The eyes of an `Eyes` tell, as it winds up. ]]
	EyeTellColor = Color3.fromRGB(255, 36, 24),

	Arena = {
		size = Vector3.new(35, 1, 58),
		wallHeight = 8,
		wallThickness = 2,
		--[[ Where a player stands at the start of a room. Near the south wall,
		     the full length of the arena from the exit pad, so clearing a room
		     always means crossing it. Raised clear of the floor because
		     characters are placed here by CFrame, not dropped. ]]
		spawnPosition = Vector3.new(0, 4, 23),
		--[[ The arena's dressing, after Archero 2's first chapter
		     (docs/ART-archero2.md §2): blue-violet flagstones over darker
		     grout, purple bevelled stone, pink orb lamps, a grass edge, and
		     the world going on past the walls. All decoration — none of it
		     collides, blocks a shot or moves the floor plane. ]]
		floorColor = Color3.fromRGB(52, 56, 104),
		tileColor = Color3.fromRGB(98, 108, 182),
		wallColor = Color3.fromRGB(88, 80, 140),
		wallCapColor = Color3.fromRGB(132, 124, 190),
		obstacleColor = Color3.fromRGB(104, 98, 160),
		obstacleCapColor = Color3.fromRGB(146, 140, 204),
		lampColor = Color3.fromRGB(255, 120, 200),
		grassColor = Color3.fromRGB(70, 160, 104),
		outsideColor = Color3.fromRGB(30, 70, 92),
		--[[ Studs between orb lamps along each side wall. ]]
		lampSpacing = 11,
		-- Grey-box pillars. Positions are XZ offsets from arena centre.
		-- These block the player's arrows but NOT enemy attacks, which is the
		-- asymmetry the whole game rests on. See docs/RESEARCH-archero.md.
		obstacles = {
			{ offset = Vector2.new(-7.8, -9.1), size = Vector3.new(3.1, 10, 5.2) },
			{ offset = Vector2.new(8.5, -11.6), size = Vector3.new(2.5, 10, 9.1) },
			{ offset = Vector2.new(-9.4, 12.9), size = Vector3.new(4.6, 10, 3.9) },
			{ offset = Vector2.new(6.2, 11.6), size = Vector3.new(3.1, 10, 5.2) },
			{ offset = Vector2.new(0, 0), size = Vector3.new(2.5, 10, 3.9) },
		},
	},

	--[[ The rooms, then the tutorial's five (81-85), then Mossy Glade
	     1-1..1-10's (86 on, `levelRoom`). ]]
	encounterLane = ENCOUNTER_LANE,

	Rooms = (function(): { RoomConfig }
		local all = table.clone(rooms)
		for _, room in tutorialRooms do
			table.insert(all, room)
		end
		for _, room in gladeLevelRooms do
			table.insert(all, room)
		end
		for _, list in
			{
				drownedRooms,
				bogheartRooms,
				thornLevelRooms,
				drownedLevelRooms,
				bogheartLevelRooms,
				windsweptLevelRooms,
				frostpeakLevelRooms,
			}
		do
			for _, room in list do
				table.insert(all, room)
			end
		end
		--[[ An encounter room (an Angel's) keeps the straight line from the
		     spawn to the door clear: nothing fights there, so cover on that
		     line is only something to walk into (the run-through,
		     2026-11-14: "walking straight up stops dead on the Angel"; it
		     was a log behind her). Cover within `ENCOUNTER_LANE` studs of
		     the line is left out, with its scenery. ]]
		for index, room in all do
			if room.encounter then
				local kept: { Obstacle } = {}
				for _, obstacle in room.obstacles do
					if math.abs(obstacle.offset.X) - obstacle.size.X / 2 >= ENCOUNTER_LANE then
						table.insert(kept, obstacle)
					end
				end
				local clear = table.clone(room)
				clear.obstacles = kept
				all[index] = clear
			end
		end
		return all
	end)(),

	--[[ Global light. Bright and even after the footage, nothing important
	     ever in shadow, and a soft bloom so glowing things glow (switched
	     off on the lowest device tier). Warmed to the Mossy Glade's
	     reference sheet (owner, 2026-10-24: "it doesnt look as good as the
	     pics"): a mid-afternoon sun with a golden cast, a warm ambient in
	     place of the old blue-violet one so the shade under the trees reads
	     green rather than black, softer shadows, and a tighter bloom, which
	     at the old size swelled every glowing mushroom into a cyan blob.
	     Then dimmed a step with a little more contrast, so the bright
	     lawn stops washing everything out (owner, 2026-10-24: "darker
	     lighting ... to make everything a little more readable"). ]]
	Lighting = {
		ambient = Color3.fromRGB(118, 118, 98),
		outdoorAmbient = Color3.fromRGB(140, 143, 112),
		brightness = 2.1,
		clockTime = 15.6,
		geographicLatitude = 30,
		sunTint = Color3.fromRGB(255, 225, 175),
		shadowSoftness = 0.6,
		environmentDiffuse = 0.8,
		environmentSpecular = 0.2,
		bloomIntensity = 0.6,
		bloomSize = 10,
		bloomThreshold = 1.1,
		saturation = 0.05,
		contrast = 0.12,
		gradeBrightness = -0.04,
		gradeTint = Color3.fromRGB(255, 247, 230),
		--[[ The distance haze: a sunlit yellow-green, so the screen's edges
		     read as the glade going on into warm mist, never grey space
		     (owner, 2026-10-22). ]]
		hazeDensity = 0.25,
		hazeColor = Color3.fromRGB(200, 215, 150),
		hazeDecay = Color3.fromRGB(110, 140, 70),
		hazeGlare = 0.3,
		haze = 1.2,
	},

	Stages = {
		{
			name = "The Courtyards",
			mode = "Rooms",
			rooms = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 },
		},
		{
			name = "Moonlit Arena",
			mode = "Waves",
			--[[ Two Pillars: a little cover, open enough that a wave arriving
			     anywhere can be fought. ]]
			arena = 2,
			waves = 30,
		},
		{
			--[[ Ten Mossy Glade rooms: logs, hollow, boulders, thorns, boss, twice. ]]
			name = "Level 1",
			mode = "Rooms",
			rooms = { 11, 12, 13, 14, 15, 16, 17, 18, 19, 20 },
			--[[ The game's first level, eased after playtests (owner,
			     2026-10-22: "the difficulty is still too high"): enemies hit
			     at 0.7 and have 0.8 of their health, so the player takes
			     about six hits rather than four. ]]
			enemyDamage = 0.7,
			enemyHealth = 0.8,
			area = "MossyGlade",
		},
		{
			--[[ Twenty Thornwood rooms, a step harder than Level 1 (owner,
			     2026-10-25: "make thornwood only 20 rooms as well"): the first
			     nineteen of the forty `tools/thornwood_rooms.py` wrote (room
			     10 the elite fight in the boss arena), then the Broodmother
			     alone in the Brood Heart. The other twenty stay in `Rooms`. ]]
			name = "Level 2",
			mode = "Rooms",
			--[[ In order of how much health each room's enemies bring (owner,
			     2026-11-05: "the levels should scale difficulty per room"), so
			     nothing spikes and then falls away: boars and lurkers used to
			     come straight after the elite fight, at room 10. That elite
			     fight now leads up to the Broodmother. ]]
			rooms = {
				21,
				24,
				25,
				26,
				22,
				23,
				36,
				31,
				32,
				33,
				35,
				39,
				27,
				28,
				29,
				37,
				34,
				38,
				30,
				60,
			},
			--[[ One step past Mossy Glade 1-10 on the levels' curve (below),
			     so the area after the glade is harder than all of it. Was 0.8
			     and 0.9 before the owner's "the game is too easy currently"
			     (2026-10-26).

			     **Health is 1-10's times 1.125** (1.46 x 1.125, rounded), the
			     step an area's weapons and pets take (`WeaponStats.areaScale`,
			     `Util/PetPower`); the Drowned Village and Bogheart are a step
			     each past it. It was 2.1, 2.3 and 2.5: a 44% jump from 1-10
			     with nothing new to buy, so every enemy took half again as
			     many arrows (owner, 2026-11-13, approving balance review item
			     1). Damage is untouched. ]]
			enemyDamage = 1.05,
			enemyHealth = 1.65,
			area = "Thornwood",
		},
		{
			--[[ Twenty Mossy Glade rooms ending in King Bloblin
			     (`tools/glade_rooms.py`), for a run-through of every class,
			     weapon and pet (owner, 2026-10-25). Level 1's ease. ]]
			name = "Mossy Glade Run",
			mode = "Rooms",
			rooms = (function(): { number }
				local list = {}
				for index = 61, 80 do
					table.insert(list, index)
				end
				return list
			end)(),
			enemyDamage = 0.7,
			enemyHealth = 0.8,
			area = "MossyGlade",
		},
		{
			--[[ The tutorial (`Config/Tutorial`), after the story cutscene:
			     five easy Mossy Glade rooms of Moss Slimes and Sprout
			     Spitters, no boss. ]]
			name = "Tutorial",
			mode = "Rooms",
			rooms = { 81, 82, 83, 84, 85 },
			enemyDamage = 0.5,
			enemyHealth = 0.6,
			hitGrace = 0.6,
			area = "MossyGlade",
			tutorial = true,
		},
		--[[
			Mossy Glade 1-1..1-10 (owner, 2026-10-26: "i want there to be 10
			levels of mossy glade, king bloblin will not appear until the end
			of level 10. level 1-1 should have 10 rooms, 1-2 should have 10
			rooms, 1-3 should have 15 rooms, 1-4 should have 15 rooms. 1-5
			should be 20 waves in 1 room. 1-6 should have 20 waves ... 1-10
			should have 25 ending in king bloblin. each level should be harder
			than the last."). Rooms from `tools/glade_levels.py` (`levelRoom`).

			**Only 1-5 is waves** (owner, 2026-11-02: "i only want 1-5 to be
			waves and the rest should be rooms"). 1-6..1-9 are twenty rooms
			each and 1-10 twenty-five — the counts the owner set, read as
			rooms rather than waves — each ending in a Glade Heart fight,
			and 1-10's last room King Bloblin alone, the way the Broodmother
			closes Thornwood. So the glade teaches the wave mode once, at
			1-5, and the rest of the area is rooms.

			Their rosters are the rooms' own now, so the `fights` and `elite`
			those five carried are gone; 1-10's `finale` with them, since a
			Rooms stage has no last wave to put a boss on. Only 1-5 still
			brings its own fights.

			**The difficulty curve.** Enemy health starts at 1.1 (the old
			Mossy Glade run's was 0.8) and rises 0.04 a level to 1.46 at 1-10;
			damage, more gently, from 0.75 (the run's 0.7) by 0.03 a level to
			1.02 (owner, 2026-10-26: "enemy health needs to be scaled up as
			well, the game is too easy currently"). The rosters grow with
			them. `tests/MossyLevels.spec` holds every step harder.

			**Health used to rise 0.1 a level, to 2.0** (owner, 2026-11-02,
			picked level length of the balance report's three findings). With
			the room and wave counts the owner set — 10, 10, 15, 15, then
			20, 20, 20, 20, 20, 25 — that made 1-10 ask 119,280 health,
			7.9 times 1-1's, where the best weapon area 1 can hold is 1.7
			times the starting bow: the late levels got *long* rather than
			hard, 13.3 minutes of firing on the starting bow with no cards
			drafted at all (`docs/BALANCE-REPORT.md` §2).

			The slope is what changed, and only the slope. **Enemy damage is
			untouched**, so every fight is exactly as lethal as the owner
			tuned it to be — the levels are not easier, they are shorter:
			1-10 now asks 87,074, 5.8 times 1-1's, which is the length the
			owner's wave counts ask for (2.5 times) times what area 1's gear
			can grow by (1.7 times). `tests/MossyLevels.spec` pins the climb
			against that gear so it cannot drift past it again.
		]]
		{
			name = "Mossy Glade 1-1",
			level = "1-1",
			mode = "Rooms",
			rooms = levelRooms(1, 10),
			enemyDamage = 0.75,
			enemyHealth = 1.1,
			hitGrace = 0.6,
			area = "MossyGlade",
		},
		{
			name = "Mossy Glade 1-2",
			level = "1-2",
			mode = "Rooms",
			rooms = levelRooms(11, 10),
			enemyDamage = 0.78,
			enemyHealth = 1.14,
			hitGrace = 0.6,
			area = "MossyGlade",
		},
		{
			name = "Mossy Glade 1-3",
			level = "1-3",
			mode = "Rooms",
			rooms = levelRooms(21, 15),
			enemyDamage = 0.81,
			enemyHealth = 1.18,
			hitGrace = 0.6,
			area = "MossyGlade",
		},
		{
			name = "Mossy Glade 1-4",
			level = "1-4",
			mode = "Rooms",
			rooms = levelRooms(36, 15),
			enemyDamage = 0.84,
			enemyHealth = 1.22,
			--[[ The breath carried on through 1-4 and, shorter, 1-5 (owner,
			     2026-11-27: "Soften 1-4 and 1-5"): without it the bot's
			     would-be deaths jumped from 0 to 3 in 1-3 to 5 to 20 here, for
			     every class (`docs/RELEASE.md`). It tapers out so 1-6 is the
			     next step of a ramp, not a new wall. ]]
			hitGrace = 0.6,
			area = "MossyGlade",
		},
		{
			name = "Mossy Glade 1-5",
			level = "1-5",
			mode = "Waves",
			arena = levelRoom(51),
			waves = 20,
			fights = {
				{ enemyCount = 4, roster = { meleeCharger, meleeCharger, broodSlime } },
				{ enemyCount = 5, roster = { meleeCharger, broodSlime, spreadShooter } },
				{
					enemyCount = 5,
					roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
				},
				{ enemyCount = 6, roster = { meleeCharger, broodSlime, spreadShooter } },
			},
			elite = {
				enemyCount = 7,
				roster = { broodSlime, broodSlime, meleeCharger, spreadShooter },
			},
			enemyDamage = 0.87,
			enemyHealth = 1.26,
			hitGrace = 0.5,
			area = "MossyGlade",
		},
		--[[ 1-6..1-9's first fight is one smaller and their last two one bigger
		     than they were, the same enemies in all (owner, 2026-11-13,
		     approving balance review item 6, which shaped 1-10's rooms the
		     same way): the waves before any card start gentler and the climb
		     goes further. A wave fights entry ⌈w / 20 · 4⌉. ]]
		{
			name = "Mossy Glade 1-6",
			level = "1-6",
			mode = "Waves",
			arena = levelRoom(52),
			waves = 20,
			fights = {
				{
					enemyCount = 3,
					roster = { meleeCharger, broodSlime, spreadShooter },
				},
				{
					enemyCount = 4,
					roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
				},
				{
					enemyCount = 7,
					roster = { meleeCharger, broodSlime, spreadShooter },
				},
				{
					enemyCount = 7,
					roster = { broodSlime, spreadShooter, meleeCharger },
				},
			},
			elite = {
				enemyCount = 7,
				roster = { broodSlime, broodSlime, meleeCharger, spreadShooter },
			},
			enemyDamage = 0.9,
			enemyHealth = 1.3,
			area = "MossyGlade",
		},
		{
			name = "Mossy Glade 1-7",
			level = "1-7",
			mode = "Waves",
			arena = levelRoom(53),
			waves = 20,
			fights = {
				{
					enemyCount = 4,
					roster = { meleeCharger, broodSlime, spreadShooter },
				},
				{
					enemyCount = 4,
					roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
				},
				{
					enemyCount = 7,
					roster = { broodSlime, spreadShooter, meleeCharger },
				},
				{
					enemyCount = 8,
					roster = { meleeCharger, broodSlime, spreadShooter },
				},
			},
			elite = {
				enemyCount = 7,
				roster = { broodSlime, broodSlime, meleeCharger, spreadShooter },
			},
			enemyDamage = 0.93,
			enemyHealth = 1.34,
			area = "MossyGlade",
		},
		{
			name = "Mossy Glade 1-8",
			level = "1-8",
			mode = "Waves",
			arena = levelRoom(54),
			waves = 20,
			fights = {
				{
					enemyCount = 4,
					roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
				},
				{
					enemyCount = 5,
					roster = { meleeCharger, broodSlime, spreadShooter },
				},
				{
					enemyCount = 7,
					roster = { broodSlime, spreadShooter, meleeCharger },
				},
				{
					enemyCount = 8,
					roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
				},
			},
			elite = {
				enemyCount = 7,
				roster = { broodSlime, broodSlime, meleeCharger, spreadShooter },
			},
			enemyDamage = 0.96,
			enemyHealth = 1.38,
			area = "MossyGlade",
		},
		{
			name = "Mossy Glade 1-9",
			level = "1-9",
			mode = "Waves",
			arena = levelRoom(55),
			waves = 20,
			fights = {
				{
					enemyCount = 4,
					roster = { broodSlime, spreadShooter, meleeCharger },
				},
				{
					enemyCount = 5,
					roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
				},
				{
					enemyCount = 8,
					roster = { meleeCharger, broodSlime, spreadShooter },
				},
				{
					enemyCount = 8,
					roster = { broodSlime, spreadShooter, meleeCharger },
				},
			},
			elite = {
				enemyCount = 7,
				roster = { broodSlime, broodSlime, meleeCharger, spreadShooter },
			},
			enemyDamage = 0.99,
			enemyHealth = 1.42,
			area = "MossyGlade",
		},
		{
			--[[ Twenty-five rooms, the last King Bloblin alone in the Glade
			     Heart (`gladeLevelRooms`), the way the Broodmother closes
			     Thornwood. He appears nowhere else in the game. ]]
			name = "Mossy Glade 1-10",
			level = "1-10",
			mode = "Rooms",
			rooms = levelRooms(56, 25),
			enemyDamage = 1.02,
			enemyHealth = 1.46,
			area = "MossyGlade",
		},
		--[[
			Endless (`docs/ENDLESS.md`, `Balance.Endless`, `Balance.endlessStage`):
			the Waves loop with no last wave. It carries no `waves`, `arena`,
			`fights`, `enemyDamage` or `enemyHealth` of its own — every floor's
			arena, roster, count and multipliers come from `Balance.Endless`,
			which is the point of the mode being data.

			No `area`, deliberately: `RunSession.areaPay` would otherwise pay
			Mossy Glade coins for every Endless kill, and the mode pays its own
			currency instead so depth can never inflate the story economy. No
			`level` either: Endless is never beaten, so nothing of it belongs in
			`levelsBeaten`. It is not in `campaign`, so it scores no story
			progress; its own board is `endlessBest`.
		]]
		{
			name = "Endless",
			mode = "Endless",
		},
		--[[
			The Drowned Village and Bogheart Caverns (2026-11-05): ten rooms
			each from `tools/area34_rooms.py`, built from the owner's kits.
			After Endless so no stage's index moves. The Drowned Village's
			portal opened 2026-11-07: its own enemies but the Hollow
			Fisherman are not modelled, so its rosters are Thornwood's with
			the Fisherman, ending in the Old Tollcrab. Bogheart Caverns has
			its own since 2026-11-06 (below) (`docs/DROWNED-VILLAGE.md`). A step harder than Thornwood each,
			placeholder numbers until they are played.
		]]
		{
			name = "Drowned Village",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_BASE, #drownedRooms),
			enemyDamage = 1.1,
			-- Thornwood's times 1.125 (was 2.3; review item 1, with Thornwood's note)
			enemyHealth = 1.85,
			area = "DrownedVillage",
		},
		--[[ Bogheart Caverns (2026-11-06): its own enemies, twenty rooms
		     like Thornwood's, Grandmother Gulp alone in the last. Behind the
		     lobby's Bogheart portal (`Config/Lobby`). ]]
		{
			name = "Bogheart Caverns",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_BASE, #bogheartRooms),
			enemyDamage = 1.15,
			-- the Drowned Village's times 1.125 (was 2.5; review item 1, with Thornwood's note)
			enemyHealth = 2.1,
			area = "BogheartCaverns",
		},
		--[[ BEGIN areaLevelStages (2026-11-13): Thornwood 2-1..2-10, the Drowned
		     Village 3-1..3-15, Bogheart Caverns 4-1..4-15 the Windswept
		     Cliffs 5-1..5-15 and Frostpeak Pass 6-1..6-10, from
		     `tools/area_levels.py`. Each behind its area's portal
		     (`Config/Lobby`), opened by beating the one before; the boss only
		     in the last room of the last. Edit the script, not these. ]]
		{
			name = "Thornwood 2-1",
			level = "2-1",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 0, 10),
			enemyDamage = 1.03,
			enemyHealth = 1.48,
			area = "Thornwood",
		},
		{
			name = "Thornwood 2-2",
			level = "2-2",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 10, 10),
			enemyDamage = 1.03,
			enemyHealth = 1.5,
			area = "Thornwood",
		},
		{
			name = "Thornwood 2-3",
			level = "2-3",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 20, 15),
			enemyDamage = 1.03,
			enemyHealth = 1.52,
			area = "Thornwood",
		},
		{
			name = "Thornwood 2-4",
			level = "2-4",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 35, 15),
			enemyDamage = 1.04,
			enemyHealth = 1.54,
			area = "Thornwood",
		},
		{
			name = "Thornwood 2-5",
			level = "2-5",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 50, 15),
			enemyDamage = 1.04,
			enemyHealth = 1.56,
			area = "Thornwood",
		},
		{
			name = "Thornwood 2-6",
			level = "2-6",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 65, 15),
			enemyDamage = 1.04,
			enemyHealth = 1.57,
			area = "Thornwood",
		},
		{
			name = "Thornwood 2-7",
			level = "2-7",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 80, 20),
			enemyDamage = 1.04,
			enemyHealth = 1.59,
			area = "Thornwood",
		},
		{
			name = "Thornwood 2-8",
			level = "2-8",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 100, 20),
			enemyDamage = 1.05,
			enemyHealth = 1.61,
			area = "Thornwood",
		},
		{
			name = "Thornwood 2-9",
			level = "2-9",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 120, 20),
			enemyDamage = 1.05,
			enemyHealth = 1.63,
			area = "Thornwood",
		},
		{
			name = "Thornwood 2-10",
			level = "2-10",
			mode = "Rooms",
			rooms = roomsAfter(THORN_LEVEL_BASE + 140, 25),
			enemyDamage = 1.05,
			enemyHealth = 1.65,
			area = "Thornwood",
		},
		{
			name = "Drowned Village 3-1",
			level = "3-1",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 0, 10),
			enemyDamage = 1.06,
			enemyHealth = 1.67,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-2",
			level = "3-2",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 10, 10),
			enemyDamage = 1.06,
			enemyHealth = 1.68,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-3",
			level = "3-3",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 20, 10),
			enemyDamage = 1.07,
			enemyHealth = 1.7,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-4",
			level = "3-4",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 30, 15),
			enemyDamage = 1.07,
			enemyHealth = 1.71,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-5",
			level = "3-5",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 45, 15),
			enemyDamage = 1.07,
			enemyHealth = 1.72,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-6",
			level = "3-6",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 60, 15),
			enemyDamage = 1.07,
			enemyHealth = 1.73,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-7",
			level = "3-7",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 75, 15),
			enemyDamage = 1.08,
			enemyHealth = 1.75,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-8",
			level = "3-8",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 90, 15),
			enemyDamage = 1.08,
			enemyHealth = 1.76,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-9",
			level = "3-9",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 105, 20),
			enemyDamage = 1.08,
			enemyHealth = 1.77,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-10",
			level = "3-10",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 125, 20),
			enemyDamage = 1.09,
			enemyHealth = 1.79,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-11",
			level = "3-11",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 145, 20),
			enemyDamage = 1.09,
			enemyHealth = 1.8,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-12",
			level = "3-12",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 165, 20),
			enemyDamage = 1.09,
			enemyHealth = 1.81,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-13",
			level = "3-13",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 185, 20),
			enemyDamage = 1.09,
			enemyHealth = 1.82,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-14",
			level = "3-14",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 205, 20),
			enemyDamage = 1.1,
			enemyHealth = 1.84,
			area = "DrownedVillage",
		},
		{
			name = "Drowned Village 3-15",
			level = "3-15",
			mode = "Rooms",
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 225, 25),
			enemyDamage = 1.1,
			enemyHealth = 1.85,
			area = "DrownedVillage",
		},
		{
			name = "Bogheart Caverns 4-1",
			level = "4-1",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 0, 10),
			enemyDamage = 1.11,
			enemyHealth = 1.87,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-2",
			level = "4-2",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 10, 10),
			enemyDamage = 1.11,
			enemyHealth = 1.89,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-3",
			level = "4-3",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 20, 10),
			enemyDamage = 1.12,
			enemyHealth = 1.9,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-4",
			level = "4-4",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 30, 15),
			enemyDamage = 1.12,
			enemyHealth = 1.92,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-5",
			level = "4-5",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 45, 15),
			enemyDamage = 1.12,
			enemyHealth = 1.94,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-6",
			level = "4-6",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 60, 15),
			enemyDamage = 1.12,
			enemyHealth = 1.95,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-7",
			level = "4-7",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 75, 15),
			enemyDamage = 1.13,
			enemyHealth = 1.97,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-8",
			level = "4-8",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 90, 15),
			enemyDamage = 1.13,
			enemyHealth = 1.99,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-9",
			level = "4-9",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 105, 20),
			enemyDamage = 1.13,
			enemyHealth = 2,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-10",
			level = "4-10",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 125, 20),
			enemyDamage = 1.14,
			enemyHealth = 2.02,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-11",
			level = "4-11",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 145, 20),
			enemyDamage = 1.14,
			enemyHealth = 2.03,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-12",
			level = "4-12",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 165, 20),
			enemyDamage = 1.14,
			enemyHealth = 2.05,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-13",
			level = "4-13",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 185, 20),
			enemyDamage = 1.14,
			enemyHealth = 2.07,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-14",
			level = "4-14",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 205, 20),
			enemyDamage = 1.15,
			enemyHealth = 2.08,
			area = "BogheartCaverns",
		},
		{
			name = "Bogheart Caverns 4-15",
			level = "4-15",
			mode = "Rooms",
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 225, 25),
			enemyDamage = 1.15,
			enemyHealth = 2.1,
			area = "BogheartCaverns",
		},
		{
			name = "Windswept Cliffs 5-1",
			level = "5-1",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 0, 10),
			enemyDamage = 1.16,
			enemyHealth = 2.12,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-2",
			level = "5-2",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 10, 10),
			enemyDamage = 1.16,
			enemyHealth = 2.14,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-3",
			level = "5-3",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 20, 10),
			enemyDamage = 1.17,
			enemyHealth = 2.15,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-4",
			level = "5-4",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 30, 15),
			enemyDamage = 1.17,
			enemyHealth = 2.17,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-5",
			level = "5-5",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 45, 15),
			enemyDamage = 1.17,
			enemyHealth = 2.19,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-6",
			level = "5-6",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 60, 15),
			enemyDamage = 1.17,
			enemyHealth = 2.2,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-7",
			level = "5-7",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 75, 15),
			enemyDamage = 1.18,
			enemyHealth = 2.22,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-8",
			level = "5-8",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 90, 15),
			enemyDamage = 1.18,
			enemyHealth = 2.24,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-9",
			level = "5-9",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 105, 20),
			enemyDamage = 1.18,
			enemyHealth = 2.25,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-10",
			level = "5-10",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 125, 20),
			enemyDamage = 1.19,
			enemyHealth = 2.27,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-11",
			level = "5-11",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 145, 20),
			enemyDamage = 1.19,
			enemyHealth = 2.28,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-12",
			level = "5-12",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 165, 20),
			enemyDamage = 1.19,
			enemyHealth = 2.3,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-13",
			level = "5-13",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 185, 20),
			enemyDamage = 1.19,
			enemyHealth = 2.32,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-14",
			level = "5-14",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 205, 20),
			enemyDamage = 1.2,
			enemyHealth = 2.33,
			area = "WindsweptCliffs",
		},
		{
			name = "Windswept Cliffs 5-15",
			level = "5-15",
			mode = "Rooms",
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 225, 25),
			enemyDamage = 1.2,
			enemyHealth = 2.35,
			area = "WindsweptCliffs",
		},
		{
			name = "Frostpeak Pass 6-1",
			level = "6-1",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 0, 10),
			enemyDamage = 1.21,
			enemyHealth = 2.37,
			area = "FrostpeakPass",
		},
		{
			name = "Frostpeak Pass 6-2",
			level = "6-2",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 10, 10),
			enemyDamage = 1.21,
			enemyHealth = 2.4,
			area = "FrostpeakPass",
		},
		{
			name = "Frostpeak Pass 6-3",
			level = "6-3",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 20, 10),
			enemyDamage = 1.22,
			enemyHealth = 2.42,
			area = "FrostpeakPass",
		},
		{
			name = "Frostpeak Pass 6-4",
			level = "6-4",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 30, 15),
			enemyDamage = 1.22,
			enemyHealth = 2.45,
			area = "FrostpeakPass",
		},
		{
			name = "Frostpeak Pass 6-5",
			level = "6-5",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 45, 15),
			enemyDamage = 1.23,
			enemyHealth = 2.47,
			area = "FrostpeakPass",
		},
		{
			name = "Frostpeak Pass 6-6",
			level = "6-6",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 60, 15),
			enemyDamage = 1.23,
			enemyHealth = 2.5,
			area = "FrostpeakPass",
		},
		{
			name = "Frostpeak Pass 6-7",
			level = "6-7",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 75, 15),
			enemyDamage = 1.24,
			enemyHealth = 2.52,
			area = "FrostpeakPass",
		},
		{
			name = "Frostpeak Pass 6-8",
			level = "6-8",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 90, 20),
			enemyDamage = 1.24,
			enemyHealth = 2.55,
			area = "FrostpeakPass",
		},
		{
			name = "Frostpeak Pass 6-9",
			level = "6-9",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 110, 20),
			enemyDamage = 1.25,
			enemyHealth = 2.57,
			area = "FrostpeakPass",
		},
		{
			name = "Frostpeak Pass 6-10",
			level = "6-10",
			mode = "Rooms",
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 130, 25),
			enemyDamage = 1.25,
			enemyHealth = 2.6,
			area = "FrostpeakPass",
		},
		-- END areaLevelStages
		--[[ The Daily Run (`docs/DAILY.md`, `Config/Daily`), 85-90: one
		     stage an area, the day's chosen by its date. Behind no portal
		     and in no campaign; started from the PLAY screen's DAILY RUN
		     card. `rooms` here is only a stand-in of the right length (the
		     last twelve of the area's boss level): the day's own twelve,
		     fights from every level of the area, its Angel and its boss, are
		     `Util/DailyRules.config`'s. The same numbers in every area, an
		     early glade level's, so whichever area the day falls on, a
		     player past 1-10 can clear it: the twist is the challenge. ]]
		{
			name = "Daily Run",
			mode = "Rooms",
			daily = true,
			rooms = levelRooms(69, 12),
			enemyDamage = 0.8,
			enemyHealth = 1.1,
			area = "MossyGlade",
		},
		{
			name = "Daily Run",
			mode = "Rooms",
			daily = true,
			rooms = roomsAfter(THORN_LEVEL_BASE + 153, 12),
			enemyDamage = 0.8,
			enemyHealth = 1.1,
			area = "Thornwood",
		},
		{
			name = "Daily Run",
			mode = "Rooms",
			daily = true,
			rooms = roomsAfter(DROWNED_LEVEL_BASE + 238, 12),
			enemyDamage = 0.8,
			enemyHealth = 1.1,
			area = "DrownedVillage",
		},
		{
			name = "Daily Run",
			mode = "Rooms",
			daily = true,
			rooms = roomsAfter(BOGHEART_LEVEL_BASE + 238, 12),
			enemyDamage = 0.8,
			enemyHealth = 1.1,
			area = "BogheartCaverns",
		},
		{
			name = "Daily Run",
			mode = "Rooms",
			daily = true,
			rooms = roomsAfter(WINDSWEPT_LEVEL_BASE + 238, 12),
			enemyDamage = 0.8,
			enemyHealth = 1.1,
			area = "WindsweptCliffs",
		},
		{
			name = "Daily Run",
			mode = "Rooms",
			daily = true,
			rooms = roomsAfter(FROSTPEAK_LEVEL_BASE + 143, 12),
			enemyDamage = 0.8,
			enemyHealth = 1.1,
			area = "FrostpeakPass",
		},
	} :: { StageConfig },

	--[[ The tutorial stage, played after the story cutscene and won into the
	     lobby (`Config/Tutorial`). ]]
	tutorialStage = 6,

	--[[ The Endless stage (`Balance.Endless`), behind the lobby's Endless
	     portal once Mossy Glade 1-10 is beaten. ]]
	endlessStage = 17,

	--[[ The Drowned Village's and Bogheart Caverns' first levels, 3-1 and
	     4-1 (2026-11-13). Their single stages, 18 and 19, are behind no
	     portal now, as Thornwood's old one (4) is; kept so no index moves. ]]
	drownedStage = 30,
	bogheartStage = 45,
	--[[ The Windswept Cliffs' first level, 5-1 (2026-11-27). ]]
	windsweptStage = 60,

	--[[ Which stage a run plays before any portal has chosen one: Mossy
	     Glade 1-1. Level 2, Thornwood, is 4; the old Mossy Glade run 5 and
	     Level 1 3 (neither behind a portal any more). ]]
	stage = 7,
	--[[ The story, in order, for the FARTHEST ADVENTURERS board
	     (`Util/StoryProgress`): Mossy Glade 1-1..1-10, then Thornwood (owner,
	     2026-10-25: "go into mossy glade ... then ... go into thornwood";
	     2026-10-26: the ten levels), then each later area's levels
	     (2026-11-13: "10 for area 2, 15 for 3, 15 for 4"). NEXT LEVEL on a Victory starts the next
	     level of the portal's list (`Config/Lobby`, `Util/LevelUnlocks`),
	     upgrades reset, or goes back to the lobby after its last; TRY AGAIN
	     on Defeat replays. A stage behind no portal still follows this list
	     (`Util/CurrentStage`). ]]
	campaign = (function(): { number }
		-- Mossy Glade 1-1..1-10, then Thornwood 2-1..2-10, the Drowned
		-- Village 3-1..3-15 and Bogheart Caverns 4-1..4-15 (2026-11-13),
		-- then the Windswept Cliffs 5-1..5-15 (2026-11-27) and Frostpeak
		-- Pass 6-1..6-10 (2026-11-28)
		local list = { 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 }
		for index = 20, 84 do
			table.insert(list, index)
		end
		return list
	end)(),

	--[[ The Waves-mode schedule, as Archero 2 numbers it within each block
	     of ten: a Valkyrie on the 5th, an Angel on the 9th, a boss on the
	     10th. Positions, not frequencies — wave 15 is a Valkyrie because
	     15 is 5 into its block. ]]
	Waves = {
		blockSize = 10,
		valkyrieAt = 5,
		angelAt = 9,
		bossAt = 10,
		--[[ Cards a Valkyrie offers. ]]
		valkyrieOffer = 2,
		--[[ Seconds between a wave clearing and the next arriving: long
		     enough that a clear is its own moment, short enough that the
		     stage keeps its rhythm. ]]
		pause = 1.2,
		--[[ A boss wave, until Phase 4 brings bosses: the stage's heaviest
		     body with an escort. ]]
		bossRoster = { tank, meleeCharger, spreadShooter, meleeCharger },
		--[[ Hearts a Valkyrie wave leaves on the floor, as Archero 2's does. ]]
		valkyrieHearts = 1,
		--[[ How many of the first `Rooms` a Waves stage's fights are drawn
		     from: the Courtyards' ten, whose tutorial order carries into
		     waves. Later rooms belong to their own levels. ]]
		rooms = 10,
	},

	--[[
		Endless mode (`docs/ENDLESS.md`, owner 2026-10-27), all of it data:
		the schedule, the curve, the enemy-count ramp, the area rotation, the
		lap modifiers, the payouts and the hard cap.

		**Its own schedule.** Nothing here reads `Balance.Waves` —
		`valkyrieAt` / `angelAt` / `bossAt` are the story's pacing and stay
		the story's. An Endless floor is a fight, a mini-boss or a boss, and
		the draft is orthogonal to all three.

		**Its own currency.** Soulstones (owner, 2026-10-27), kept out of
		`Config/Economy`'s coins and gems so depth can never inflate the
		story economy. What the screens print is `SaveSchema.SOULSTONES`.
	]]
	--[[
		Hard mode (owner, 2026-11-18: "yes all of these create them"; the
		owner picked these as starting numbers). Once an area's boss is
		beaten its levels can be played on HARD (`Util/HardRules`): every
		enemy's health and damage, bosses included, multiplied by these on
		top of the level's own numbers and its within-level ramp, with co-op's
		scaling on top as on normal (`Enemies/EnemyManager.difficulty`). Every
		fight without a boss also has one elite, `eliteHealth` times as
		tough, marked in gold (`EnemyManager.spawnWave`).
	]]
	Hard = {
		health = 2.5,
		damage = 1.8,
		eliteHealth = 2.5,
	},

	Endless = {
		--[[ A floor is one wave: a Waves stage is 20 waves at 8-12 minutes
		     (`docs/PROGRESSION.md`), so a floor is about 30 seconds and
		     floor 20 is a ten-minute run.

		     Every 10th floor is a boss, every 5th that is not a 10th a
		     mini-boss, and everything else a fight. Frequencies, not
		     positions in a block: there is no block, because there is no
		     last floor. ]]
		bossEvery = 10,
		miniBossEvery = 5,
		--[[ On clearing every 3rd floor the player drafts, whatever kind of
		     floor it was. Floor 15 is a mini-boss that drafts and floor 30 a
		     boss that drafts; a draft is never displaced and never
		     deferred. ]]
		draftEvery = 3,
		--[[ Cards a floor's draft offers, as a Valkyrie's. ]]
		draftOffer = 3,
		--[[ Seconds between a floor clearing and the next arriving. ]]
		pause = 1.2,

		--[[
			The curve, compounding from floor 1 on top of the area's own
			values: `health ^ (floor - 1)` and `damage ^ (floor - 1)`.

			**Health grows faster than damage on purpose.** Spongy enemies
			are a worse run; enemies that delete you without warning are a
			worse game. The player should always see the wall coming.

			1.08-1.12 was floated and rejected: with a draft every 3 floors
			and cards modest since PR #342 (about +10% each), run power is
			2.6x by floor 30 and 4.6x by floor 50, so 1.10 puts enemy health
			at 10.8x by floor 25 and the wall at floor 22-28. At 1.045 health
			is 9.0x by floor 50 against the player's 4.6x and account power
			covers the rest, which puts the wall near floor 45-55 for a
			geared account and deeper as the account grows: **a best floor is
			a readout of a collection.**

			These two numbers are the whole difficulty of the mode. Retune
			them from measured runs, never from feel.
		]]
		--[[ `healthStart` is where floor 1 sits against the area's own health,
		     and `health` the rate from there (owner, 2026-10-31: "balance the
		     health so it starts easier and gets harder").

		     Floor 1 used to be a flat 1.0, which measured badly: it throws five
		     enemies and 2,040 health at a level 1 Ranger holding a Twig Bow and
		     no cards at all. 0.7 gives that opening room to breathe.

		     The rate is set so that **floor 10 lands exactly on the old curve**
		     (owner, 2026-10-31: "room 10 should keep the old difficulty and then
		     scale up from there"), which makes it 1.0872. Floors 1-9 are the
		     easier opening; floor 10 is 1.49x as it always was; past it the
		     curve pulls away hard.

		       floor      1     5    10    20    30    40     50
		       new     0.70  0.98  1.49  3.43  7.92 18.28  42.18
		       old     1.00  1.19  1.49  2.31  3.58  5.57   8.64

		     **That is a much steeper deep end than before** -- floor 50 is 42x
		     where it was 8.6x, so the wall comes in from roughly 45-55 to about
		     25-30 and a run is nearer 13 minutes than 25. Lower this rate if
		     runs end too soon; floor 10 holding its old value is the fixed
		     point, not the depth of the wall.

		     Damage starts lower still, at 0.5, and keeps its gentler 1.03, so
		     an opening floor hits softer as well as dying faster, and health
		     still outgrows damage at every depth. Starting health below damage
		     would invert that — enemies that delete you without warning are a
		     worse game than enemies that take a while.

		     It was 0.7 until the owner's playtest (2026-11-19: "in endless i
		     only died in the teens and i got 2 shot, the enemies do way too
		     much damage"). Floors 11-20 are Thornwood's, whose Lurker fires
		     five 56s and Burr Thistle three 45s, met by a player who has
		     only Mossy Glade's gear (Endless opens after 1-10): at 0.7 a
		     floor-15 volley was up to 1.06 x 280 against the Ranger's 225.
		     0.5 cuts every floor's damage by 29%:

		       floor      1    10    15    20    30
		       damage  0.50  0.65  0.76  0.88  1.18   (was 0.70 0.91 1.06 1.23 1.65) ]]
		healthStart = 0.7,
		damageStart = 0.5,
		health = 1.0872,
		damage = 1.03,

		--[[ The enemy-count ramp off the area's own count: one more every
		     `countEvery` floors, at most `countBonus` more, and never more
		     than `countCap` in the arena at once — the arena only fits so
		     many and the device tiers have projectile budgets
		     (`docs/PERFORMANCE.md`). The bonus is spent by floor 30; past it
		     the multipliers carry the difficulty. ]]
		countEvery = 6,
		countBonus = 5,
		countCap = 12,

		--[[ **Stop at floor 200.** Nothing should overflow and the
		     leaderboard should be bounded. ]]
		maxFloor = 200,

		--[[
			The rotation: ten floors of each area's arena and roster, then
			round again. Only **built** areas are in it — Mossy Glade and
			Thornwood. Drowned Village is designed but has no enemies yet
			(`Config/NewEnemies`: "Drowned Village's four wait for their
			enemies"), so it joins by being added here once it does, and
			every area added later shows up in Endless for free.

			Bosses on boss floors are the areas' own, as `StageConfig.finale`
			already works. That puts King Bloblin in Endless as well as at
			the end of 1-10; `docs/ENDLESS.md` asks for it deliberately.
		]]
		areas = {
			{
				name = "Mossy Glade",
				area = "MossyGlade",
				-- the Glade Heart, 1-10's last room
				arena = levelRoom(80),
				fights = {
					{ enemyCount = 5, roster = { meleeCharger, broodSlime, spreadShooter } },
					{
						enemyCount = 6,
						roster = { meleeCharger, meleeCharger, broodSlime, spreadShooter },
					},
					{ enemyCount = 6, roster = { broodSlime, spreadShooter, meleeCharger } },
					{
						enemyCount = 7,
						roster = { broodSlime, broodSlime, spreadShooter, meleeCharger },
					},
				},
				miniBoss = {
					enemyCount = 7,
					roster = { broodSlime, broodSlime, spreadShooter },
				},
				boss = { enemyCount = 1, roster = { slimeKing } },
				-- one king on floor 10, two from floor 30 (`bossByLap`)
				bossByLap = { 1, 2 },
			},
			{
				name = "Thornwood",
				area = "Thornwood",
				-- the Brood Heart, Level 2's last room
				arena = 60,
				fights = {
					{ enemyCount = 5, roster = { brambleBoar, burrThistle, brambleSow } },
					{
						enemyCount = 6,
						roster = { brambleBoar, burrThistle, brambleLurker, brambleSow },
					},
					{ enemyCount = 6, roster = { burrThistle, brambleSow, brambleLurker } },
					{
						enemyCount = 7,
						roster = { brambleSow, brambleSow, burrThistle, brambleBoar },
					},
				},
				miniBoss = {
					enemyCount = 7,
					roster = { brambleSow, brambleSow, brambleLurker, burrThistle },
				},
				boss = { enemyCount = 1, roster = { broodmother } },
			},
		} :: { EndlessArea },

		--[[
			One modifier per lap past the first, drawn in order so a run is
			reproducible: lap 2 has the first, lap 3 the first two, and so on
			until the list is spent, after which the curve carries the
			difficulty alone (nothing stacks twice, so nothing overflows).

			A lap is `#areas * bossEvery` floors — 20 with two areas built,
			so lap 2 starts at floor 21.
		]]
		modifiers = {
			{ key = "Quickshot", name = "QUICKSHOT", fireRate = 1.25 },
			{ key = "Pairs", name = "PAIRED ELITES", extraElite = true },
			{ key = "Scorch", name = "SCORCHED FLOOR", hazard = "Scorch" },
		} :: { EndlessModifier },

		--[[
			The repeatable payout, in Soulstones, **at each boss floor and
			nowhere else**: payment lands exactly where the
			bank-or-push decision is, and a per-floor dribble would make that
			decision quieter. Block `n` (floor `n * bossEvery`) pays
			`blockPay * n`, so it grows with the depth.

			`runCap` is the floor-60 total (25 * (1+2+3+4+5+6) = 525).
			**Without the cap, Endless is a gold firehose** the moment one
			account's build outruns the curve; past it, depth pays prestige —
			the leaderboard and the milestones — and not currency.
		]]
		blockPay = 25,
		runCap = 525,
		--[[ Coins for every floor cleared, at the player's passes' scale as
		     any run's coins (`RunSession.payEarned`): a little, so a first
		     visit that dies before floor 10 does not end with nothing (the
		     run-through, 2026-11-14: 13 kills and +0). Ten floors pay about
		     half a campaign level's coins. Soulstones still vest only at
		     boss floors. ]]
		floorCoins = 30,

		--[[
			The one-time milestones, each hitting a different system on
			purpose so no one of them is skippable because you already have
			enough of that thing (`docs/ENDLESS.md`).

			**The owner's call, 2026-11-11:** real rewards, and big ones
			("MAKE IT MORE LIKE 5 EGGS AND 5 CRATES. ROBLOX GAMES HAVE THAT
			EXTREME REWARD. I WANT IT TO FEEL NECESSARY TO BEAT THESE
			ROOMS"). Each milestone hatches its `eggs` and opens its
			`crates` for the player on the spot, free, with one of each
			batch sure to be at least its `rarity`, on top of its
			`soulstones` (`Server/Data/EndlessPrizes`). The cosmetic and
			title the first table promised at 30 and 100 do not exist, so
			those floors pay in eggs and crates too.
		]]
		milestones = {
			{ floor = 10, kind = "Egg", name = "5 PET EGGS", eggs = 5, soulstones = 50 },
			{
				floor = 20,
				kind = "Gear",
				name = "5 WEAPON CRATES",
				crates = 5,
				soulstones = 100,
			},
			{
				floor = 30,
				kind = "Both",
				name = "5 EGGS AND 5 CRATES",
				eggs = 5,
				crates = 5,
				soulstones = 200,
			},
			{
				floor = 50,
				kind = "Egg",
				name = "5 EGGS, ONE LEGENDARY",
				eggs = 5,
				rarity = "Legendary",
				soulstones = 400,
			},
			{
				floor = 75,
				kind = "Gear",
				name = "5 CRATES, ONE LEGENDARY",
				crates = 5,
				rarity = "Legendary",
				soulstones = 700,
			},
			{
				floor = 100,
				kind = "Both",
				name = "ANY VOIDGLASS WEAPON, 10 EGGS AND 10 CRATES",
				eggs = 10,
				crates = 10,
				rarity = "Mythic",
				pick = "Voidglass",
				soulstones = 1200,
			},
			--[[ The season pass's two blades, kept within reach for good
			     (owner, 2026-12-04, "do all of that", on the skin-unlock
			     list): the Petalfall Blade was premium's alone, a Mythic
			     behind Robux, and the Wishcutter Blade December's alone, so
			     a Warden had no lasting way to either. Each is one of its
			     set's four, picked as room 100's Voidglass is. ]]
			{
				floor = 150,
				kind = "Both",
				name = "ANY LANTERN BLOOM WEAPON, 10 EGGS AND 10 CRATES",
				eggs = 10,
				crates = 10,
				rarity = "Mythic",
				pick = "LanternBloom",
				soulstones = 1600,
			},
			{
				floor = 175,
				kind = "Both",
				name = "ANY STARWISH WEAPON, 10 EGGS AND 10 CRATES",
				eggs = 10,
				crates = 10,
				rarity = "Mythic",
				pick = "Starwish",
				soulstones = 2000,
			},
		} :: { EndlessMilestone },

		--[[
			The checkpoint beat after every boss floor: no fight, and the
			player picks one of three (the Archero 2 shape), or banks and
			leaves with everything vested.

			`Shop` stands in for the Endless shop, which is not built yet: it
			pays `shopBundle` Soulstones instead. Swap its handling in
			`Run/RoomController` when the shop lands.
		]]
		checkpoint = {
			--[[ Seconds the beat holds before the screen opens, so the boss
			     falling reads as its own moment. ]]
			pause = 1.6,
			--[[ The three, in the order the screen draws them. ]]
			picks = {
				{ key = "Heal", name = "FULL HEAL", words = "Back to full health" },
				{ key = "Card", name = "EXTRA CARD", words = "One more skill, now" },
				{
					key = "Shop",
					name = "SOULSTONE CACHE",
					words = "A bundle of Soulstones",
				},
			} :: { EndlessPick },
			--[[ The Endless shop's stand-in bundle of Soulstones, for the
			     third pick, and still under the run's cap. ]]
			shopBundle = 60,
		},
	},

	--[[
		What kills leave on the floor (docs/RESEARCH-archero2.md, "XP" and
		"Healing").

		**XP crystals.** A kill's XP is not credited when it dies. It drops as
		crystals, which lie where the enemy fell. Walk over your own to take
		them early; whatever is left is drawn in to its owner when the wave or
		room clears, so no XP is ever lost to where an enemy happened to die.

		**Hearts.** A rare drop that waits on the floor until a player walks
		over it, full health or not, and heals a share of max health.
	]]
	Pickups = {
		--[[ XP one crystal stands for, and the most a single kill drops: a
		     Charger's 10 is two crystals, a Bulwark's 30 is four. ]]
		xpPerCrystal = 8,
		maxCrystalsPerKill = 4,
		--[[ Studs from a crystal to the player at which it is taken and
		     flies to them — the magnet. Raised from 3 on the owner's ask
		     (2026-10-22, "the magnet range ... to be bigger"): passing near
		     is enough. ]]
		crystalRadius = 7,
		--[[ How far from the body crystals scatter, in studs. ]]
		crystalScatter = 2.2,
		--[[ Seconds after a clear before the crystals are drawn in, so the
		     last kill's crystals are seen landing first. ]]
		collectDelay = 0.3,
		--[[ Seconds a crystal takes to fly to its owner. Its XP is credited
		     as it arrives, not as it sets off (owner, 2026-10-26: "make sure
		     the xp bar goes up when the crystals are collected"). ]]
		collectFlight = 0.45,
		--[[ Seconds a drop takes to arc out of the body to where it lands
		     (`Fx/PickupFx`). A crystal cannot be walked over until it has
		     landed, so a kill beside the player is not collected as it
		     drops. ]]
		popTime = 0.35,

		--[[ Chance a kill drops a heart. ]]
		heartChance = 0.05,
		--[[ Share of max health one heart restores. ]]
		heartHeal = 0.2,
		--[[ Studs from a heart's centre to the player's at which it is taken
		     — the magnet. Raised from 2.5 with the crystals' (2026-10-22). ]]
		heartRadius = 6,

		crystalColor = Color3.fromRGB(70, 210, 255),
		heartColor = Color3.fromRGB(255, 60, 90),
	},

	--[[
		Archero 2's revive (docs/RESEARCH-archero2.md, "Healing"): once per
		stage, a death is undone — full health and a moment untouchable, so
		the hit that killed you cannot simply happen again. Automatic for
		now; Archero 2 asks first and charges for it, and that belongs with
		currency in a later phase.
	]]
	Revive = {
		--[[ No free revive (owner, 2026-10-25: "take out the automatic
		     revive"): a run is saved only by Second Wind or a pet that
		     revives. Was 1 a stage. ]]
		perStage = 0,
		--[[ Seconds nothing can hurt the player after reviving. ]]
		invulnerable = 2.5,
		--[[ Studs around the player swept clear of enemy shots on revive,
		     so the volley that killed them does not kill them twice. ]]
		clearRadius = 12,
	},

	Run = {
		--[[ Where the exit is: just inside the gate in the north wall
		     (`Arena/ExitGate`). Walking into its light is the only way
		     forward, and it is the full length of the room from the spawn,
		     so clearing a room still means crossing it. ]]
		doorOffset = Vector2.new(0, -26.5),
		--[[ Studs from that point that count as reaching the exit. ]]
		doorRadius = 3.5,
		--[[
			The exit gate, after Archero 2's (owner, 2026-10-22, from
			footage): a gatehouse in the gap of the north wall whose doorway
			is a dark purple haze until the room is cleared, then blazes
			white-gold with light, sparkles and a GO arrow on the floor.
			Mossy stone, for the glade.
		]]
		gate = {
			width = 6,
			height = 6.5,
			depth = 3,
			pillarWidth = 2.2,
			stoneColor = Color3.fromRGB(150, 156, 168),
			mossColor = Color3.fromRGB(104, 168, 64),
			roofColor = Color3.fromRGB(86, 140, 58),
			plaqueColor = Color3.fromRGB(196, 200, 210),
			plaqueTextColor = Color3.fromRGB(70, 74, 86),
			closedColor = Color3.fromRGB(58, 28, 86),
			openColor = Color3.fromRGB(255, 238, 186),
			lightRange = 18,
			lightBrightness = 3,
			sparkleRate = 14,
			--[[ Studs of light spilled onto the floor in front of it. ]]
			spillLength = 5,
			--[[ The doors (owner, 2026-10-23: "a semblance of an actual
			     door opening"): two wooden leaves, banded in iron, hinged
			     at the pillars. They swing open towards the room, where
			     the top-down camera can see them, by `doorOpenAngle`
			     degrees over `doorOpenTime` seconds, and are shut again
			     in each new room. ]]
			doorColor = Color3.fromRGB(128, 84, 50),
			doorPlankColor = Color3.fromRGB(102, 64, 38),
			doorBandColor = Color3.fromRGB(64, 64, 72),
			doorRingColor = Color3.fromRGB(214, 178, 92),
			doorOpenAngle = 105,
			doorOpenTime = 0.9,
		},
		--[[ Seconds between a room clearing and the door opening, so a kill
		     gets its own beat instead of being swallowed by the next room. ]]
		clearPause = 0.8,
		--[[ Seconds the run-over message holds before the run restarts. ]]
		deathPause = 2.5,
		--[[ Seconds into a room before the next room is built in the
		     background (`Arena.prepare`; owner, 2026-10-26: "next rooms need
		     to preload while playing current room"): past the room's own
		     arrival (its enemies landing, the ROOM sign), so the two never
		     share a frame, and well before anyone reaches the door. ]]
		prepareDelay = 3,
	},

	Spawning = {
		--[[
			Minimum studs between a spawn point and the player.

			Scaled with the room from the original fifty-six, which was set
			after Playtest 2 because enemies arriving close enough felt like
			they appeared on top of the player. Twenty-one keeps that same
			share of the room. Archero 2 also marks where each enemy will
			appear before it does, so a wave reads as something arriving
			rather than something already there. See the spawn-placement note
			in EnemyManager.
		]]
		minSpawnDistance = 21,

		--[[
			Seconds an enemy's spawn marker shows before the enemy appears.

			Measured from the footage: markers start appearing about 0.8 to
			1.0 seconds before the wave, and the wave lands all together. The
			marker is the player's chance to decide where to stand before a
			room that is about to fill — without it, a wave reads as having
			been there all along.
		]]
		arrivalTell = 0.9,
		--[[ Extra seconds per enemy after the first, so markers come up a few
		     at a time, as they do in the footage, rather than on one frame. ]]
		arrivalStagger = 0.08,
		--[[ Enemies arrive in triangles of this many, as in the footage: the
		     first at a spawn point found the usual way, pointing at the
		     player, the rest in a row behind it. ]]
		clusterSize = 3,
		--[[ Studs of floor between neighbours in a cluster, edge to edge. ]]
		clusterGap = 1.4,
	},

	--[[
		The slimes hop (the owner's design_handoff_slime_movement, 2026-10-23):
		every `hop` studs travelled a slime crouches, lurches forward with a
		small hop `height` studs high, lands with a squash and jiggles back;
		standing still it breathes. Drawn on each client from the hitbox the
		server moves (`Fx/SlimeHop`), so the hitbox and every hit stay where
		they were. Keyed by enemy `displayName`; the Slime King is left out,
		his moves animate him.
	]]
	SlimeHop = {
		kinds = {
			-- The Moss Slime: about 2.3 hops a second at its speed.
			Charger = { hop = 3, height = 0.8 },
			-- Heavier, longer and lower.
			BroodSlime = { hop = 3.6, height = 0.6 },
			-- A quick skitter.
			BabySlime = { hop = 1.6, height = 0.5 },
			-- the secret Golden Bloblin (`Config/Secrets`), quick little hops
			GoldenBloblin = { hop = 1.8, height = 0.7 },
			--[[ Bogheart Caverns' single-mesh Tripo bodies move whole, by
			     this hop (they have no clips): the Spore Puff bounces like
			     the puffball it is, the Shellback plods in long, low
			     stomps, and the Glowcap, which never moves, only breathes. ]]
			SporePuff = { hop = 2.6, height = 0.7 },
			Shellback = { hop = 4.4, height = 0.18 },
			Glowcap = { hop = 3, height = 0.05 },
		},
		--[[ The breath when standing: this share of height, over this many
		     seconds. ]]
		idleAmount = 0.025,
		idlePeriod = 1.6,
		--[[ Seconds a slime stands before it breathes. ]]
		idleAfter = 0.15,
		--[[ Slimes further than this from the camera are not animated. ]]
		maxDistance = 250,
		--[[ One hop, from the handoff's KEYS: at share `at` of the hop, the
		     body's height, width and depth scale; its tilt in radians
		     (+ leans forward); its lift as a share of the hop's height; and
		     how far through the hop's distance it has got (`ease`), so it
		     hangs back while crouching and catches up in the lurch. ]]
		keys = {
			{ at = 0, tall = 1, wide = 1, deep = 1, tilt = 0, lift = 0, ease = 0 },
			{ at = 0.12, tall = 0.9, wide = 1.06, deep = 1.05, tilt = -0.04, lift = 0, ease = 0 },
			{
				at = 0.3,
				tall = 0.74,
				wide = 1.16,
				deep = 1.12,
				tilt = -0.12,
				lift = 0,
				ease = 0.02,
			},
			{
				at = 0.4,
				tall = 1.22,
				wide = 0.88,
				deep = 0.92,
				tilt = 0.14,
				lift = 0.55,
				ease = 0.3,
			},
			{ at = 0.5, tall = 1.08, wide = 0.94, deep = 1.06, tilt = 0.08, lift = 1, ease = 0.62 },
			{ at = 0.62, tall = 0.78, wide = 1.15, deep = 1.12, tilt = 0, lift = 0, ease = 0.95 },
			{ at = 0.72, tall = 1.1, wide = 0.95, deep = 0.95, tilt = -0.05, lift = 0, ease = 1 },
			{ at = 0.82, tall = 0.95, wide = 1.03, deep = 1.03, tilt = 0.03, lift = 0, ease = 1 },
			{
				at = 0.91,
				tall = 1.03,
				wide = 0.985,
				deep = 0.985,
				tilt = -0.01,
				lift = 0,
				ease = 1,
			},
			{ at = 1, tall = 1, wide = 1, deep = 1, tilt = 0, lift = 0, ease = 1 },
		},
	},

	--[[
		Slime residue (owner, 2026-10-23: "each of the blocky slime enemies
		as well should have some sort of blocky slime residue come off of
		them each time they are hit"). Each hit throws a few little cubes of
		the slime's own jelly out of the face the shot struck, in an arc
		back the way it came; they tumble, land as flat splats, sit a moment
		and shrink away. A crit throws more, a kill more again and all the
		way round. Drawn on each client by `Fx/SlimeResidue` from the
		server's hit and death; the cubes touch nothing. Keyed by enemy
		`displayName`; an enemy not listed throws none.
		How many can be alive at once is `DeviceTiers.maxSlimeResidue`.
	]]
	SlimeResidue = {
		kinds = {
			-- The Moss Slime: lime jelly, darker moss.
			Charger = {
				light = Color3.fromRGB(170, 222, 60),
				dark = Color3.fromRGB(104, 156, 34),
				moss = Color3.fromRGB(66, 104, 22),
				size = 0.42,
				count = 5,
			},
			-- The secret Golden Bloblin (`Config/Secrets`): gold jelly.
			GoldenBloblin = {
				light = Color3.fromRGB(255, 226, 110),
				dark = Color3.fromRGB(240, 176, 40),
				moss = Color3.fromRGB(196, 128, 20),
				size = 0.34,
				count = 5,
			},
			-- Its babies: small and bright.
			BabySlime = {
				light = Color3.fromRGB(150, 218, 74),
				dark = Color3.fromRGB(98, 178, 34),
				moss = Color3.fromRGB(64, 104, 24),
				size = 0.3,
				count = 4,
			},
			-- The Mother Slime: bigger chunks, more of them.
			BroodSlime = {
				light = Color3.fromRGB(176, 232, 56),
				dark = Color3.fromRGB(112, 164, 32),
				moss = Color3.fromRGB(64, 92, 18),
				size = 0.55,
				count = 6,
			},
			-- The Splitter Spitter: the palest lime.
			Spitter = {
				light = Color3.fromRGB(204, 242, 64),
				dark = Color3.fromRGB(152, 202, 36),
				moss = Color3.fromRGB(92, 160, 32),
				size = 0.42,
				count = 5,
			},
			-- King Bloblin throws chunks twice the size.
			SlimeKing = {
				light = Color3.fromRGB(170, 216, 70),
				dark = Color3.fromRGB(96, 168, 52),
				moss = Color3.fromRGB(44, 104, 56),
				size = 1.0,
				count = 7,
			},
			--[[ Bogheart Caverns (they hop, so they throw): pink puff and
			     its pale spots; the Glowcap's teal cap and glowing gills;
			     the Shellback's teal shell and its moss. ]]
			SporePuff = {
				light = Color3.fromRGB(246, 140, 176),
				dark = Color3.fromRGB(214, 84, 128),
				moss = Color3.fromRGB(250, 222, 200),
				size = 0.38,
				count = 5,
			},
			Glowcap = {
				light = Color3.fromRGB(70, 168, 160),
				dark = Color3.fromRGB(32, 104, 104),
				moss = Color3.fromRGB(196, 248, 140),
				size = 0.4,
				count = 5,
			},
			Shellback = {
				light = Color3.fromRGB(46, 120, 120),
				dark = Color3.fromRGB(24, 76, 80),
				moss = Color3.fromRGB(130, 210, 60),
				size = 0.55,
				count = 6,
			},
		},
		--[[ Share of the cubes that are moss rather than jelly. ]]
		mossShare = 0.2,
		--[[ Each cube's size varies by up to this share either way. ]]
		sizeJitter = 0.35,
		--[[ How many more a crit and a kill throw: multipliers on `count`,
		     applied together on a critical killing blow. ]]
		critScale = 1.6,
		killScale = 2,
		--[[ Degrees across the arc a hit throws into, centred on the way
		     the shot came from. A kill throws all the way round. ]]
		arc = 110,
		--[[ Studs a second outwards and upwards as a cube leaves, picked
		     between `min` and `max` per cube. ]]
		speed = { min = 6, max = 11 },
		rise = { min = 8, max = 13 },
		--[[ Studs a second squared pulling them down: heavier than the
		     world's, so a cube lands while the hit is still news. ]]
		gravity = 70,
		--[[ Radians a second a cube tumbles at, at most. ]]
		spin = 14,
		--[[ The splat it lands as: this much wider and this share as tall,
		     resting on the floor `floorLift` studs above y = 0. ]]
		splatWide = 1.4,
		splatFlat = 0.3,
		floorLift = 0.03,
		--[[ Seconds a splat rests before it starts shrinking, and how long
		     the shrink takes. ]]
		rest = 0.6,
		shrink = 0.9,
	},

	--[[
		The life in the scenery past the walls, by `ArenaModels.ambience`
		(the owner's design_handoff_forest_ambience, 2026-10-23), drawn on
		each client by `Fx/ForestAmbience` and never inside the room.
		Counts are at the High tier; lower tiers draw `DeviceTiers.
		ambienceShare` of them. The glades' trees are one merged mesh, so the
		handoff's per-tree sway is left out until they are split into trees.
	]]
	Ambience = {
		Forest = {
			--[[ Where it lives: strips of forest floor this far past the
			     walls (studs), as far out as the screen shows, and this far
			     past the room's ends. ]]
			gap = 3,
			reach = 46,
			ends = 16,
			--[[ The camera looks straight down onto the canopy, which hides
			     the forest floor, so the life lives on top of the trees:
			     leaves drift down from `leafFrom` studs up and settle on the
			     canopy (`canopy`, its top's height) before fading; fireflies
			     and butterflies hover over it, and the mist hangs in it. ]]
			leafFrom = { 17, 21 },
			--[[ `canopy` and `hover` are for an arena whose trees the client
			     cannot find: with crowns (parts named CanopyMesh*), leaves
			     settle on the crown under them, and the hanging life floats
			     `clearance` studs over the tallest crown, so none of it
			     passes through a tree (owner, 2026-10-24). ]]
			canopy = { 13, 15.5 },
			hover = 16,
			clearance = 1.5,
			--[[ Toned down so the room reads first (owner, 2026-10-26: "make
			     outer arenas a little less distracting"): fewer leaves,
			     fireflies, butterflies and birds than the handoff's, birds
			     crossing less often and the shafts fainter. ]]
			leavesPerSecond = 2,
			leafPool = 60,
			leafFall = { 0.5, 0.9 },
			--[[ Seconds a fallen leaf lies before it fades, and how long the
			     fade takes. ]]
			leafRest = 2.5,
			leafFade = 1.5,
			leafColors = {
				Color3.fromRGB(111, 154, 54),
				Color3.fromRGB(134, 168, 60),
				Color3.fromRGB(201, 165, 58),
				Color3.fromRGB(208, 122, 44),
			},
			--[[ The wind: a band of gusts sweeping across, radians of phase a
			     second, pushing leaves along. ]]
			gustSpeed = 0.6,
			--[[ Fireflies a second per 60 square studs of floor, and mist
			     puffs per 400. ]]
			fireflyDensity = 1,
			--[[ Fireflies a second per strip, at most: the strips are big
			     enough that the density alone always reached it. ]]
			fireflyMax = 4,
			mistDensity = 1,
			fireflyColor = Color3.fromRGB(235, 255, 150),
			mistColor = Color3.fromRGB(238, 243, 230),
			butterflies = 3,
			butterflyColors = {
				Color3.fromRGB(242, 209, 74),
				Color3.fromRGB(245, 241, 230),
				Color3.fromRGB(232, 138, 58),
			},
			--[[ A flock crosses every `birdGap` seconds, `birdHeight` studs up:
			     over the canopy and under the top-down camera. ]]
			birds = 5,
			birdGap = { 20, 35 },
			birdHeight = 22,
			birdSpeed = 18,
			birdColor = Color3.fromRGB(45, 51, 40),
			--[[ Shafts of light slanting down between the trees, breathing. ]]
			lightShafts = 2,
			shaftColor = Color3.fromRGB(255, 244, 200),
			shaftTransparency = 0.92,
		},
		--[[ Thornwood's wood (assets/concepts/blocky/arenas/
		     area02_thornwood_ambience*.jpg): the same life as the glade's
		     in the sheet's colours, with crows for birds (the owner liked
		     them), magenta pollen for fireflies and no butterflies. ]]
		Thornwood = {
			gap = 3,
			reach = 46,
			ends = 16,
			leafFrom = { 17, 21 },
			-- Its crowns' tops, 12.3 to 15.1 studs.
			canopy = { 12, 15.5 },
			hover = 16,
			clearance = 1.5,
			leavesPerSecond = 2,
			leafPool = 60,
			leafFall = { 0.5, 0.9 },
			leafRest = 2.5,
			leafFade = 1.5,
			leafColors = {
				Color3.fromRGB(152, 213, 25),
				Color3.fromRGB(94, 154, 52),
				Color3.fromRGB(217, 120, 47),
			},
			gustSpeed = 0.6,
			fireflyDensity = 1,
			fireflyMax = 4,
			mistDensity = 1,
			fireflyColor = Color3.fromRGB(255, 120, 230),
			mistColor = Color3.fromRGB(238, 243, 230),
			butterflies = 0,
			butterflyColors = { Color3.fromRGB(245, 241, 230) },
			birds = 5,
			birdGap = { 18, 30 },
			birdHeight = 22,
			birdSpeed = 18,
			birdColor = Color3.fromRGB(30, 30, 33),
			lightShafts = 1,
			shaftColor = Color3.fromRGB(255, 244, 200),
			shaftTransparency = 0.92,
		},
		--[[ The Drowned Village's flood (assets/concepts/blocky/arenas/
		     area03_drowned_village_ambience_v2.png): no canopy and no
		     leaves, so the life hangs low over the open water. Pale cyan
		     glints and dragonflies for fireflies, thin teal mist, gulls for
		     birds, and the sheet's two warm light shafts. ]]
		Drowned = {
			gap = 3,
			reach = 46,
			ends = 16,
			leafFrom = { 17, 21 },
			canopy = { 0, 0.2 },
			hover = 3,
			clearance = 1.5,
			leavesPerSecond = 0,
			leafPool = 0,
			leafFall = { 0.5, 0.9 },
			leafRest = 2.5,
			leafFade = 1.5,
			leafColors = { Color3.fromRGB(124, 196, 56) },
			gustSpeed = 0.6,
			fireflyDensity = 1,
			fireflyMax = 4,
			mistDensity = 1,
			fireflyColor = Color3.fromRGB(190, 250, 250),
			mistColor = Color3.fromRGB(214, 240, 238),
			butterflies = 0,
			butterflyColors = { Color3.fromRGB(245, 241, 230) },
			birds = 4,
			birdGap = { 16, 28 },
			birdHeight = 22,
			birdSpeed = 16,
			birdColor = Color3.fromRGB(245, 245, 240),
			lightShafts = 2,
			shaftColor = Color3.fromRGB(255, 236, 170),
			shaftTransparency = 0.92,
		},
		--[[ Bogheart Caverns (area04_bogheart_caverns_ambience*.png):
		     cyan and lime spores drifting down out of the dark onto the
		     cave floor (the leaves), lime glow-bugs over it (the
		     fireflies), low teal mist, the sheet's pale cyan light shafts,
		     and no birds under the rock. ]]
		Bogheart = {
			gap = 3,
			reach = 46,
			ends = 16,
			leafFrom = { 10, 14 },
			canopy = { 0, 0.2 },
			hover = 4,
			clearance = 1.5,
			leavesPerSecond = 1.5,
			leafPool = 40,
			leafFall = { 0.3, 0.6 },
			leafRest = 1.5,
			leafFade = 1.5,
			leafColors = {
				Color3.fromRGB(90, 230, 240),
				Color3.fromRGB(190, 240, 60),
			},
			gustSpeed = 0.4,
			fireflyDensity = 1,
			fireflyMax = 4,
			mistDensity = 1,
			fireflyColor = Color3.fromRGB(200, 255, 90),
			mistColor = Color3.fromRGB(170, 220, 215),
			butterflies = 0,
			butterflyColors = { Color3.fromRGB(245, 241, 230) },
			birds = 0,
			birdGap = { 20, 35 },
			birdHeight = 22,
			birdSpeed = 18,
			birdColor = Color3.fromRGB(30, 30, 33),
			lightShafts = 2,
			shaftColor = Color3.fromRGB(170, 240, 245),
			shaftTransparency = 0.9,
		},
		--[[ The Windswept Cliffs (2026-11-27): wisps of cloud and wind
		     blown fast across the plateau instead of leaves, birds wheeling
		     high, a thin bright mist, no fireflies; sunlight in the open. ]]
		Windswept = {
			gap = 3,
			reach = 46,
			ends = 16,
			leafFrom = { 8, 12 },
			canopy = { 0, 0.2 },
			hover = 3,
			clearance = 1.5,
			leavesPerSecond = 2.2,
			leafPool = 40,
			leafFall = { 0.15, 0.35 },
			leafRest = 0.8,
			leafFade = 1.2,
			leafColors = {
				Color3.fromRGB(244, 248, 255),
				Color3.fromRGB(200, 236, 255),
			},
			gustSpeed = 1.2,
			fireflyDensity = 0,
			fireflyMax = 0,
			mistDensity = 1,
			fireflyColor = Color3.fromRGB(255, 255, 255),
			mistColor = Color3.fromRGB(236, 242, 250),
			butterflies = 0,
			butterflyColors = { Color3.fromRGB(245, 241, 230) },
			--[[ A bigger flock, oftener: the sky is the scenery here (owner,
			     2026-12-04, the outer arena's second pass; was 3 every 12-22 s). ]]
			birds = 5,
			birdGap = { 8, 14 },
			birdHeight = 24,
			birdSpeed = 22,
			birdColor = Color3.fromRGB(60, 66, 90),
			lightShafts = 2,
			shaftColor = Color3.fromRGB(255, 250, 230),
			shaftTransparency = 0.88,
			--[[ Clouds drifting downwind under the plateau's edge
			     (`Fx/SkyDrift`): this many at once, at the cloud sea's
			     height (the outer's puffs top out about -6), this fast
			     (studs a second) and this wide, across this much sky (x and
			     z either side of the room's centre; the screen shows about
			     66 studs either side at that depth). ]]
			driftClouds = 8,
			driftHeight = { -9, -4.5 },
			driftSpeed = { 2.5, 4.5 },
			driftSize = { 7, 11 },
			driftSpan = { 95, 75 },
			driftColor = Color3.fromRGB(248, 250, 255),
			driftShade = Color3.fromRGB(196, 210, 236),
			--[[ Pale wind streaks blowing across the strips past the walls:
			     at most this many at once, one every this many seconds,
			     each this long, sliding this far downwind in this long, this
			     high over the floor. ]]
			windStreaks = 4,
			streakEvery = { 0.5, 1.2 },
			streakLength = { 5, 9 },
			streakTravel = 22,
			streakTime = 1.2,
			streakHeight = { 1, 5 },
			streakColor = Color3.fromRGB(200, 236, 255),
		},
		--[[ Frostpeak Pass (2026-11-28): snow falling steadily where
		     other areas drop leaves, a thin cold mist, no fireflies,
		     butterflies or birds; pale light between the peaks. ]]
		Frostpeak = {
			gap = 3,
			reach = 46,
			ends = 16,
			leafFrom = { 10, 16 },
			canopy = { 0, 0.2 },
			hover = 3,
			clearance = 1.5,
			leavesPerSecond = 5,
			leafPool = 70,
			leafFall = { 0.12, 0.22 },
			leafRest = 0.4,
			leafFade = 0.8,
			leafColors = {
				Color3.fromRGB(255, 255, 255),
				Color3.fromRGB(226, 240, 255),
			},
			gustSpeed = 0.5,
			fireflyDensity = 0,
			fireflyMax = 0,
			mistDensity = 0.8,
			fireflyColor = Color3.fromRGB(255, 255, 255),
			mistColor = Color3.fromRGB(232, 240, 252),
			butterflies = 0,
			butterflyColors = { Color3.fromRGB(245, 245, 255) },
			birds = 0,
			birdGap = { 12, 22 },
			birdHeight = 24,
			birdSpeed = 22,
			birdColor = Color3.fromRGB(60, 66, 90),
			lightShafts = 2,
			shaftColor = Color3.fromRGB(230, 244, 255),
			shaftTransparency = 0.9,
		},
	},

	--[[ How the Mythics' area attacks look (`Fx/MythicFx`), from the owner's
	     mythic-fx.js (design_handoff_ruby_greatsword_r15 and
	     design_handoff_arcane_staff_r15, 2026-10-23). Counts are at the High
	     tier; lower tiers draw a share (`DeviceTiers.mythicFxShare`). ]]
	MythicFx = {
		--[[ The falling meteor: a hot halo round the rock, and embers shed
		     a second behind it. ]]
		meteorHalo = 1.5,
		meteorEmbers = 40,
		--[[ Its landing: a fireball out to the strike's radius over
		     `fireballTime`; a scorch `scorchShare` of the radius across, held
		     `scorchHold` seconds then fading over `scorchFade`; and
		     `debris` rocks thrown out. ]]
		fireballTime = 0.35,
		scorchShare = 0.8,
		scorchHold = 1.2,
		scorchFade = 1,
		debris = 14,
		debrisLife = 1.6,
		--[[ Each Earthbreaker eruption: `spikes` rock spikes out of the
		     cracks, each rising, holding and sinking over `spikeLife`, over
		     a lava glow. ]]
		spikes = 5,
		spikeLife = 0.65,
		spikeHeight = { 1.2, 2.4 },
		rockColor = Color3.fromRGB(122, 90, 68),
		lavaColor = Color3.fromRGB(255, 138, 42),
		fireColor = Color3.fromRGB(255, 179, 71),
		scorchColor = Color3.fromRGB(42, 26, 20),
	},

	Feedback = {
		hitFlashDuration = 0.08,
		--[[ A hit washes a non-boss enemy solid white for `hitFlashDuration`,
		     then fades it over `hitFlashFade` (owner, 2026-10-25: "very
		     briefly flash white on hit"). The Highlight's fill transparency
		     at the hit: 0 is solid white, over the vertex-coloured meshes
		     the old recolour could not whiten. ]]
		hitFill = 0,
		hitFlashFade = 0.1,
		--[[ An enemy hit squashes onto its feet and springs back
		     (`Fx/HitSquash`): flattened by this share at the hit, settled
		     by `hitSquashDuration` seconds. Not on burn ticks. ]]
		--[[ 0.2 at first; the owner asked for it "a little more
		     noticeable" (2026-10-22). ]]
		hitSquash = 0.3,
		hitSquashDuration = 0.36,
		--[[ Studs a hit flattens a body by, so small enemies squash as
		     visibly as the Brood Slime (3.4 tall at 0.3): a share of
		     `hitSquashStuds / height`, from `hitSquash` up to `hitSquashMax`. ]]
		hitSquashStuds = 1,
		hitSquashMax = 0.45,
		--[[ The squash an enemy lands with as it appears, like the Brood
		     Slime's pieces landing. ]]
		landSquash = 0.5,
		landSquashDuration = 0.45,
		hitFlashColor = Color3.fromRGB(255, 255, 255),
		--[[ A boss is hit far faster than a flash lasts, so a full white-out
		     on every hit left King Bloblin washed white the whole fight
		     (owner, 2026-10-24: "the king is all white"). A boss keeps its
		     colours and gets only this faint white wash over the body, as
		     the Highlight's starting fill transparency (1 is none). ]]
		bossHitFill = 0.85,
		damageNumberRise = 4,
		damageNumberDuration = 0.7,
		--[[ How each kind of hit is drawn, after Archero 2: a plain hit in
		     white with a dark outline, a crit larger and red, fire smaller
		     and orange. `scale` multiplies the number's size. ]]
		damageNumberStyles = {
			Hit = { color = Color3.fromRGB(255, 255, 255), scale = 1 },
			Crit = { color = Color3.fromRGB(255, 64, 40), scale = 1.6 },
			Burn = { color = Color3.fromRGB(255, 150, 40), scale = 0.75 },
		},
		shakeOnDamageMagnitude = 1.6,
		shakeOnDamageDuration = 0.25,

		--[[
			What happens to the player's own character when something lands on
			it. Deliberately separate numbers from the enemy flash above, and
			deliberately louder.

			An enemy flash confirms something the player chose to do. This one
			reports something done *to* them, while they were busy reading the
			room — so it has to survive not being looked at directly. It runs
			twice as long, in a colour nothing else in the game uses.
		]]
		playerHitColor = Color3.fromRGB(255, 86, 74),
		playerHitDuration = 0.18,
		--[[ A ring thrown off the character, so a hit is legible from the
		     silhouette alone when the character itself is behind a projectile
		     or under a damage number. ]]
		playerHitBurstRadius = 5.5,
		playerHitBurstDuration = 0.28,
		--[[
			Screen-edge flare: how far in from each edge the glow reaches, as a
			fraction of that axis, and how long it takes to clear.

			Kept shallow on purpose. The player is being asked to find a gap in
			a fan of projectiles at the moment this fires, and a vignette deep
			enough to be dramatic is a blindfold on a phone.
		]]
		vignetteReach = 0.16,
		vignetteDuration = 0.34,
		vignetteColor = Color3.fromRGB(216, 40, 36),

		--[[
			The blast from Blast Arrows.

			Loud on purpose. An explosion the player cannot see is an upgrade
			they cannot tell is working — three enemies die and two of them
			for no visible reason. It is drawn at the real radius so the
			player learns the shape of the thing they bought, and the ground
			ring snaps to full size immediately because the area is the
			information; only the fade is animated.
		]]
		explosionDuration = 0.32,
		explosionColor = Color3.fromRGB(255, 170, 70),
		explosionCoreColor = Color3.fromRGB(255, 244, 214),
	},

	--[[
		The camera, matched to Archero 2.

		Measured from 1080x1920 footage: their camera never moves sideways and
		always shows the room's full width — the floor fills about 85% of the
		screen across, and ours sits a little wider than that by choice —
		while following the player up and down a room that is
		taller than the screen. Ours used to sit at a fixed offset with a wide
		lens, which on a phone showed about 38% of the room's width and a long
		stretched-out depth behind it.

		So instead of an offset, the distance is *solved* each frame from the
		screen's shape, so the room's width fits on any phone. A steep pitch and
		a narrow lens keep it close to flat, which is how theirs reads.
	]]
	Camera = {
		-- Degrees below the horizon. Steep, so it reads as nearly top-down.
		pitch = 68,
		--[[ Narrow, so distance does the zooming and perspective stays mild.
		     A wide lens close in is what made far enemies tiny before. ]]
		fieldOfView = 40,
		--[[ Studs of ground the screen spans side to side at the focus. The
		     35-stud floor fills about 67% of it — zoomed out past the
		     footage's 85% over two playtests, so more of the room and what is
		     coming in from its edges is in view. ]]
		fitWidth = 52,
		--[[ On a landscape screen, fitting the width alone would zoom right in
		     and show almost no depth; this is the least depth it may show.
		     54 puts about the whole 58-stud room on a landscape screen at
		     once — "I want to see most of the arena at once". A portrait
		     phone, fitted by width, already shows all of it. ]]
		minVisibleDepth = 54,
		--[[ Studs of ground past each end of the room the view may show, so the
		     end walls are in frame. The camera works out how far its view
		     reaches from the focus and keeps that inside the room plus this;
		     a view longer than the room centres it instead of following. ]]
		wallMargin = 3,
		--[[ The same past the north wall, where the exit gate stands: enough
		     to show the whole gatehouse as the player nears it. At 3 the
		     camera stopped at the wall and the gate never came into view. ]]
		gateMargin = 12,
		--[[ Studs further still the view goes past the north wall as the
		     player walks up to the gate, on a screen where the camera
		     follows (the view shorter than the room): the run HUD's bars
		     lie across the top of the screen, and at `gateMargin` alone the
		     gate and the player leaving through it were under them (the
		     every-class run-through, 2026-11-16). Not added where the view
		     is longer than the room (an upright phone), which centres. ]]
		gateHud = 8,
		--[[ Studs the focus may follow the player either side of the room's
		     middle when the view is longer than the room (an upright
		     phone), rather than sitting still. 14 until 2026-12-05: the
		     whole room is in view there, and every stud the camera travels
		     slides the trees outside against the walls (`CameraFit.slide`).
		     8 either way is about what a wide screen's camera travels (17
		     studs), which is what was asked for (owner, 2026-10-22: "follow
		     the player just like it does on the desktop version"). ]]
		longViewFollow = 8,
		--[[ On a touch screen (a phone or a tablet, where the camera
		     travels the room): the camera sits at least this far from its
		     focus, through a lens narrowed to show the same floor
		     (`CameraFit.lens`), never narrower than `minFieldOfView`
		     degrees. 110 is about where an upright phone's camera already
		     sat (107), so nothing is drawn from further than phones have
		     always drawn it; a phone held sideways sat at 41 and a tablet
		     at 74. A computer's camera is as it was. ]]
		touch = {
			minDistance = 110,
			minFieldOfView = 8,
		},
		-- How fast the camera catches up, as a per-second lerp factor.
		followSharpness = 12,
		--[[ A phone's framing, closer: "everything needs to be zoomed in on
		     the phone" (owner, 2026-10-22). The desktop's numbers put the
		     whole room on a six-inch screen. Held sideways, a phone shows 34
		     studs of depth rather than 54 — 1.6× closer — and follows the
		     player up and down the room for the rest; held upright, the
		     floor fills about 87% of its width, the Archero 2 footage's
		     framing, rather than 67%. ]]
		phone = {
			--[[ 40 and 34 until "the camera view also needs to be zoomed in
			     a little more on the phone" (owner, 2026-10-22): the floor
			     now fills about 97% of an upright phone's width, still all
			     of it (CameraFit.spec), and sideways shows 30 studs of
			     depth. ]]
			fitWidth = 36,
			minVisibleDepth = 30,
			--[[ While a tutorial prompt is up on a phone held upright, the
			     camera pulls back to this (owner, 2026-11-19: "Pull camera
			     back", so the prompt stands outside the arena): 1.33x
			     further out, the floor about 81% of the width. The view is
			     then long enough that the camera can put the forest past the
			     wall at the player's end under the prompt
			     (`CameraFit.clearFocus`); 44 and 46 left a few rows of floor
			     under it mid-room on a 360 x 780 phone
			     (`tests/ArenaMargin.spec`). ]]
			promptFitWidth = 48,
			--[[ How fast it eases out and back, as a per-second lerp factor. ]]
			promptEase = 6,
			--[[ Studs past the room's middle the player walks before the
			     prompt moves to the other end, and screen points the camera
			     keeps between the player's feet and the prompt or a HUD. ]]
			promptSwitch = 1,
			promptPlayerRoom = 48,
		},
	},
	--[[ The upgrade cards' effects (`Fx/Upgrades`, docs/effects/). Phones
	     first (owner, 2026-10-24): each is a few merged parts, pooled, and
	     capped here per effect; all one-shots together are capped by
	     `DeviceTiers.maxUpgradeFx`. ]]
	UpgradeFx = {
		-- most copies of one effect alive at once, unless `caps` says
		defaultCap = 4,
		-- most parts an effect may be (tests/UpgradeFx.spec): each copy's
		-- parts are posed every frame
		maxParts = 40,
		caps = {
			FxBlaze = 6,
			FxDeadlyStrike = 3,
			FxBloodletting = 3,
			FxCleave = 3,
			-- the Broodmother's web: a strand is up to ten segments
			FxBroodWebStrand = 12,
		},
		-- the stepped pop of an effect with no clip: each step's length, and
		-- how long it takes to shrink away at the end
		popStep = 0.05,
		popOut = 0.15,
		-- studs above the floor a flat effect lies, clear of the grass
		floorLift = 0.08,
		-- seconds between checks of held cards and burning enemies
		poll = 0.2,
		-- Deadly Strike: the skull, this far above the hit, for its 0.45 s clip
		critLift = 1.5,
		critLife = 0.5,
		-- Blaze: the tuft's height up the burning body (0 feet, 1 head)
		blazeHeight = 0.9,
		-- Agility: the after-image's 0.4 s Dodge
		dodgeLife = 0.45,
		-- the chest's height above the root, and over the head, for effects
		-- that fly into or pop above the player
		chest = 0.6,
		overHead = 3.6,
		-- Bloodthirst: the drop leaves the corpse after the death pop, in a
		-- short arc this high
		dropDelay = 0.12,
		dropLift = 1,
		dropArc = 1.5,
		dropLife = 0.85,
		-- Second Wind: the winged heart rises this high over this long
		windLife = 1.65,
		windRise = 0.6,
		windHeight = 2.5,
		-- Vitality's heart and Heal's flask, over the head
		heartLife = 1.25,
		flaskLife = 1.05,
		-- what plays at the bow (Overdraw's release, Twin Cast, Arcane Echo)
		-- sits this far ahead of the player
		bowAhead = 1.4,
		flareLife = 0.32,
		-- Overdraw's sound: once, after standing still this long, and not again
		-- until the player moves (owner, 2026-10-24)
		overdrawSoundAfter = 2,
		pierceLife = 0.3,
		bounceLife = 0.35,
		-- Blast Arrows' starburst is this wide in its own studs; it is drawn
		-- at the blast's real radius
		blastRadius = 2.5,
		blastLife = 0.45,
		--[[ Soul Chain's fireball (owner, 2026-11-11: "soul link should be like
		     brand ult"; `Fx/Upgrades/SoulFireFx`, built in code): a blazing
		     cube with a flame trail that leaps from enemy to enemy, bursts
		     into fire on each and leaves it burning for a moment. When it
		     lands is the server's (`Balance.Projectile.linkHop`). ]]
		soul = {
			-- most fireballs in the air at once on the best device; a share of
			-- it on the others, never under one
			cap = 6,
			-- studs above the floor it leaves and lands at, and how high a leap
			-- rises at its middle: a share of its length, between two heights
			height = 1.8,
			leap = { share = 0.34, min = 1.6, max = 4.2 },
			-- the white-hot heart and the fire round it, in studs, and how fast
			-- they tumble (radians a second)
			core = 0.95,
			shell = 1.6,
			spin = 11,
			-- the flame trail: its width, how long it hangs (seconds) and how
			-- much it glows. Fire-coloured from the first inch and well short of
			-- full glow: at 1 it burned out to a white band (Studio, 2026-11-12)
			trailWidth = 1,
			trailLife = 0.2,
			trailGlow = 0.45,
			-- embers shed a second on the best device
			embers = 46,
			-- the warm light it throws on the floor under it, widest on the ground
			floorGlow = 2.6,
			-- landing: flames thrown on the best device, the flash's size and
			-- the ring on the floor's, and their seconds
			burst = 16,
			flash = 3.4,
			ring = 5,
			burstLife = 0.18,
			-- how long the enemy it landed on burns, and the flames a second
			-- for each of the device's `burnParticleRate`
			burn = 0.75,
			burnRate = 2,
			-- the heart is white-hot; every flame (embers, bursts, the burning)
			-- starts at `flameColour` and glows `flameGlow`: started from the
			-- heart's white at full glow, the fire read as yellow-white light
			-- (Studio, 2026-11-12)
			coreColour = Color3.fromRGB(255, 244, 196),
			flameColour = Color3.fromRGB(255, 190, 70),
			fireColour = Color3.fromRGB(255, 122, 30),
			emberColour = Color3.fromRGB(206, 40, 18),
			flameGlow = 0.55,
		},
		slamLife = 0.6,
		cleaveLife = 0.4,
		-- Bloodletting: its full length in studs, where its heart sits
		-- along it, and its life
		drainLength = 8,
		drainHeart = 3.6,
		drainLife = 0.5,
		-- Earthbreaker's debris, drawn at the slam's real radius
		earthbreakerRadius = 5.5,
		earthbreakerLife = 0.8,
		-- Whirlwind's ring of cubes, one whirl; and each Shockwave cube's burst.
		whirlwindLife = 0.35,
		shockwaveRise = 0.35,
		-- Arcanist: Twin Cast's and Arcane Echo's beats at the staff
		twinLife = 0.6,
		echoLife = 0.9,
		--[[ Chain Lightning's bolt (owner, 2026-11-11: "like the stattik shiv
		     effect"; `Fx/Upgrades/LightningFx`, built in code from
		     `Util/BoltPath`): a jagged, forked bolt that snaps from the enemy
		     struck to the next, white-hot inside a coloured glow, with sparks
		     and a flash on each enemy it touches, gone in a fraction of a
		     second. How fast it hops is the server's
		     (`Balance.Projectile.arcSpeed`). ]]
		bolt = {
			-- most bolts drawn at once on the best device; a share of it on
			-- the others, never under two (one chain is two or three hops)
			cap = 9,
			-- studs of bolt to a segment, and the fewest and most segments
			segmentLength = 1.5,
			minSegments = 4,
			maxSegments = 9,
			-- how far a joint is thrown off the line, as a share of a segment
			kink = 0.62,
			-- forks: most on a bolt, each this share of the bolt long and no
			-- longer than `forkReach` studs, this far off the bolt's heading,
			-- in this many pieces
			forks = 3,
			forkShare = { min = 0.18, max = 0.34 },
			forkReach = 3.6,
			forkAngle = { min = math.rad(22), max = math.rad(55) },
			forkSegments = 2,
			-- studs wide: the white-hot core, the glow round it, and a fork as
			-- a share of both; and how clear the glow is. Thick and deep blue:
			-- at 0.22 and 0.7, half clear, it was a thin white line whose glow
			-- was lost against the grass (Studio, 2026-11-12)
			core = 0.3,
			glow = 1,
			forkWidth = 0.6,
			glowClear = 0.28,
			coreColour = Color3.fromRGB(246, 252, 255),
			glowColour = Color3.fromRGB(44, 132, 255),
			-- seconds it shows, seconds between re-kinks, and the share of its
			-- life it spends thinning away
			life = 0.17,
			crackle = 0.04,
			fade = 0.45,
			-- studs above the shot's own height it is drawn at, over the bodies
			lift = 0.7,
			-- an enemy touched: sparks thrown on the best device, the flash's
			-- size in studs and its seconds; and the seconds inside which a
			-- second touch of the same enemy is not drawn again
			sparks = 12,
			flash = 3.2,
			flashLife = 0.1,
			touchGap = 0.12,
			-- hops this close together share one sound
			soundGap = 0.15,
		},
		-- Meteor: the rock rides the fall at most this long
		meteorLife = 2,
	},
}

return table.freeze(Balance)
