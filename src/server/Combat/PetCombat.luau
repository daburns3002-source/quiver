--!strict
--[[
	The pets fight (docs/PETS-FOREST.md, Attacks; numbers in
	`Config/PetCombat`, placeholders until the owner balances them).

	A player's pets are their `Pet` and `Pet2` attributes (`Config/Eggs`
	slots, `Config/PetModels` keys), set from the gear screen
	(`Server/Data/Hatchery`) or, in Studio, the sandbox. Each fights on its
	own clock. Every `every` seconds a pet
	attacks from its owner's side: the server decides who it hits and does
	it, and tells the clients (`Remotes.PetAttack`) so the owner's pet plays
	its Attack clip and pieces (`Fx/PetPreview`, `Fx/PetAttackFx`). Its
	targets are chosen when the look's first piece fires (`Config/PetAttacks`).
	A pet that throws a projectile lands each blow as the piece carrying it
	reaches its enemy (`Shared/Combat/PetShots`), so the damage number meets
	the projectile rather than leading it; a target that moves is followed,
	one that dies first loses the blow. Other pets' blows land at once.

	The pet stands at its owner for the server's purposes: it walks at heel,
	and reach is measured from the owner. A pet that dashes (`dash`, the
	Glade Fox) runs from there to each target round the cover
	(`Enemies/Pathing`), and each blow lands as it arrives
	(`Shared/Util/PetDash`); the plan goes to the clients with the attack.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Burning = require(script.Parent.Burning)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local EnemyManager = require(script.Parent.Parent.Enemies.EnemyManager)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local MergeRules = require(ReplicatedStorage.Shared.Util.MergeRules)
local Pathing = require(script.Parent.Parent.Enemies.Pathing)
local PetAttacks = require(ReplicatedStorage.Shared.Config.PetAttacks)
local PetCombatConfig = require(ReplicatedStorage.Shared.Config.PetCombat)
local PetCrowd = require(ReplicatedStorage.Shared.Util.PetCrowd)
local PetDash = require(ReplicatedStorage.Shared.Util.PetDash)
local PetShots = require(ReplicatedStorage.Shared.Combat.PetShots)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RootHold = require(ReplicatedStorage.Shared.Util.RootHold)
local RunSession = require(script.Parent.Parent.Run.RunSession)
local Wallet = require(script.Parent.Parent.Data.Wallet)

type Spec = PetCombatConfig.Spec
type Session = RunSession.Session

local log = Log.forTag("PetCombat")

local PetCombat = {}

--[[ The floor effects two of Frostpeak's pets leave are drawn through the
     same channel an enemy's are (`Fx/TelegraphRenderer`, `Fx/IceFx`). ]]
local floorFx = Remotes.event(Remotes.EnemyTelegraph)

type State = {
	pet: string,
	nextAt: number,
	attacks: number,
	--[[ The Toadstool Tot's spore patch, while it lasts. ]]
	patch: Vector3?,
	patchUntil: number,
	--[[ Thornwake's ring of thorns: while it turns, and when it next bites
	     (`aura`). It rides its owner rather than standing where it was
	     raised, so there is no position to keep. ]]
	auraUntil: number,
	auraBiteAt: number,
	--[[ The Buoy Puffer's Payback Puff: the owner's `lastHurtAt` this pet
	     has already answered, so one puff answers one run of damage rather
	     than firing again every cooldown for the rest of the room. ]]
	paidFor: number,
	--[[ The Floe Pup's slicks still on the floor: where, how wide, and
	     when each melts. ]]
	slicks: { { at: Vector3, radius: number, untilTime: number } },
	--[[ The Tuskling's Tusk Jab: the enemy it jabbed last, and how many
	     jabs running it has taken. ]]
	rampOn: Model?,
	rampCount: number,
}

--[[ Each player's pets, by slot. ]]
local states: { [Player]: { [number]: State } } = {}

--[[ A pet's damage multiplier: its merge tier (`Util/MergeRules`: the
     best tier its owner holds, `Data/Wallet.petTier`) times every pet's
     `damageScale` (`Config/PetCombat`). Every blow, burn, bleed and wake a
     pet deals goes through it. ]]
local function tierScale(player: Player, pet: string): number
	return (MergeRules.petScale[Wallet.petTier(player, pet)] or 1) * PetCombatConfig.damageScale
end

--[[ The pets in a player's slots that can fight, by slot. ]]
local function petsOf(player: Player): { [number]: string }
	local out = {}
	for slot, attribute in Eggs.slots do
		local pet = player:GetAttribute(attribute)
		if type(pet) == "string" and PetCombatConfig.pets[pet] then
			out[slot] = pet
		end
	end
	return out
end

--[[ Whether `state` is still one of the player's pets in the fight. ]]
local function current(player: Player, state: State): boolean
	local mine = states[player]
	if not mine then
		return false
	end
	for _, held in mine do
		if held == state then
			return true
		end
	end
	return false
end
local petAttack = Remotes.event(Remotes.PetAttack)

local function rootOf(session: Session): BasePart?
	local character = session.character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

--[[ Live enemies within `range` of `origin`, nearest first. ]]
local function inRange(origin: Vector3, range: number): { { model: Model, position: Vector3 } }
	local out = {}
	for model, position in EnemyManager.positions() do
		local flat = Vector3.new(position.X - origin.X, 0, position.Z - origin.Z)
		if flat.Magnitude <= range then
			table.insert(out, { model = model, position = position })
		end
	end
	table.sort(out, function(a, b)
		return (a.position - origin).Magnitude < (b.position - origin).Magnitude
	end)
	return out
end

--[[ The enemies a beam `width` studs wide from `origin` toward `toward`
     passes through, out to `range`. ]]
local function inLine(origin: Vector3, toward: Vector3, width: number, range: number): { Model }
	local ahead = Vector3.new(toward.X - origin.X, 0, toward.Z - origin.Z)
	if ahead.Magnitude < 1e-3 then
		return {}
	end
	ahead = ahead.Unit
	local out = {}
	for model, position in EnemyManager.positions() do
		local offset = Vector3.new(position.X - origin.X, 0, position.Z - origin.Z)
		local along = offset:Dot(ahead)
		if along > 0 and along <= range and (offset - ahead * along).Magnitude <= width / 2 then
			table.insert(out, model)
		end
	end
	return out
end

--[[ One blow, credited to the owner as an arrow's kill is. ]]
local function hit(session: Session, model: Model, amount: number, from: Vector3): boolean
	local landed, xp, fell = EnemyManager.damage(model, amount, from)
	if landed and xp > 0 then
		RunSession.creditKill(session.player, xp, fell)
	end
	return landed
end

--[[ The Prism Leviathan's shards: as its bolt lands on `model`, standing
     at `at`, the nearest others round it take `share` of the blow
     (`Shared/Util/PetCrowd`). `at` is read before the bolt lands, since a
     killing blow takes the enemy out of `EnemyManager.positions`. ]]
local function shatter(session: Session, spec: Spec, model: Model, at: Vector3, amount: number)
	local split = spec.split
	if not split or amount <= 0 then
		return
	end
	for _, shard in PetCrowd.shardTargets(split, inRange(at, math.huge), at, model) do
		hit(session, shard.model, amount * split.share, at)
	end
end

--[[ What a pet does to an enemy besides its damage, once a target.

     `touched` is false for an enemy the attack reached without hitting —
     the one a Chain Snare jumps to. It is held, slowed and bled like the
     first, but it never feeds its owner, because nothing bit it. ]]
local function afflict(
	session: Session,
	pet: string,
	model: Model,
	spec: Spec,
	now: number,
	touched: boolean
)
	if spec.slow then
		EnemyManager.slow(model, spec.slow.scale, now + spec.slow.duration)
	end
	if spec.root then
		EnemyManager.root(model, RootHold.seconds(spec.root, EnemyManager.isBoss(model)), pet)
	end
	--[[ Burns, bleeds and the wake are a pet's damage too, so they take its
	     merge tier and `damageScale` as its blows do (before 2026-11-13 they
	     took neither, so merging a Thornwake or a Bramble Wilf did less than
	     the tier said). ]]
	local scale = tierScale(session.player, pet)
	if spec.burn then
		Burning.ignite(model, spec.burn.rate * scale, spec.burn.duration, session.player, now)
	end
	if spec.bleed then
		local bleed = table.clone(spec.bleed)
		bleed.rate *= scale
		Burning.bleed(model, bleed, session.player, now)
	end
	if spec.mark then
		EnemyManager.mark(model, spec.mark.scale, now + spec.mark.duration)
	end
	if spec.blind and not EnemyManager.isBoss(model) then
		--[[ Ink Blink. A boss shrugs it off: its moves are timelines
		     aimed from where it stands, and half-blinding one would stop
		     a fight rather than shorten it. ]]
		EnemyManager.blind(model, spec.blind.range, spec.blind.duration)
	end
	if spec.wake then
		--[[ Wake Chase: the foam goes on, and bites it for walking
		     (`Enemies/EnemyManager`, `Shared/Util/PetWake`). ]]
		local wake = table.clone(spec.wake)
		wake.damage *= scale
		EnemyManager.wake(model, wake, session.player)
	end
	if spec.healPerHit and touched then
		RunSession.heal(session, spec.healPerHit)
	end
	if spec.lift then
		EnemyManager.lift(model, spec.lift)
	end
	if spec.expose then
		EnemyManager.expose(model, spec.expose.scale, now + spec.expose.duration)
	end
	if spec.hush then
		EnemyManager.hush(model, spec.hush)
	end
	--[[ The Reed Duck's quack: a spot to its owner's side, away from the
	     line to the enemy, becomes the enemy's target for a moment. ]]
	local decoy = spec.decoy
	local root = if decoy then rootOf(session) else nil
	local at = EnemyManager.positions()[model]
	if decoy and root and at then
		local from = root.Position
		local toward = Vector3.new(at.X - from.X, 0, at.Z - from.Z)
		local side = if toward.Magnitude > 1e-3
			then Vector3.new(-toward.Unit.Z, 0, toward.Unit.X)
			else Vector3.xAxis
		if math.random() < 0.5 then
			side = -side
		end
		local spot = from + side * decoy.offset
		EnemyManager.decoy(model, spot, decoy.duration)
		floorFx:FireAllClients(spot, Vector3.zAxis, decoy.duration, "QuackSpot", 2)
	end
end

--[[ A piece leaves the pet for `model`, and its blow lands when it gets
     there: on the target wherever it has moved (a homing piece follows
     it), and not at all if it died on the way or the pet was put away. ]]
local function launch(
	player: Player,
	state: State,
	spec: Spec,
	shot: PetAttacks.Shot,
	model: Model,
	amount: number,
	first: boolean
)
	local session = RunSession.get(player)
	local root = session and rootOf(session)
	local position = EnemyManager.positions()[model]
	if not session or not root or not position then
		return
	end
	local from = PetShots.heel(root.CFrame)
	task.delay(PetShots.flight(shot, (position - from).Magnitude), function()
		local now = RunSession.get(player)
		if
			not now
			or not now.alive
			or not current(player, state)
			or not EnemyManager.positions()[model]
		then
			return
		end
		local at = EnemyManager.positions()[model]
		if amount > 0 then
			hit(now, model, amount, from)
			if at then
				shatter(now, spec, model, at, amount)
			end
		end
		if first then
			afflict(now, state.pet, model, spec, os.clock(), true)
		end
	end)
end

--[[ Everything one attack does to the enemies and to its owner. ]]
local function strike(session: Session, state: State, spec: Spec, origin: Vector3, now: number)
	local targets = inRange(origin, spec.range)
	--[[ The Cave Cricket's Long Chirp turns the order round: furthest
	     first, so everything below that takes "the first few" takes the
	     furthest few. ]]
	if spec.farthest then
		local n = #targets
		for i = 1, n // 2 do
			targets[i], targets[n + 1 - i] = targets[n + 1 - i], targets[i]
		end
	end
	--[[ The Rocling's Little Thunder: the toughest first. ]]
	if spec.strongest then
		table.sort(targets, function(a, b)
			return EnemyManager.healthOf(a.model) > EnemyManager.healthOf(b.model)
		end)
	end
	local nearest = targets[1]
	local struck: { Model } = {}
	local held = spec.targets or 1
	local cone = spec.cone
	local flop = spec.flop
	if spec.beam and nearest then
		--[[ The Gale Glider's Updraft runs `past` studs beyond the nearest;
		     the Gale Wilf's Glide takes the first `targets` on the line. ]]
		local reach = spec.range
		if spec.past then
			local flat =
				Vector3.new(nearest.position.X - origin.X, 0, nearest.position.Z - origin.Z)
			reach = math.min(reach, flat.Magnitude + spec.past)
		end
		struck = inLine(origin, nearest.position, spec.beam, reach)
		--[[ Nearest first, for a line that takes only the first few and
		     for the Rimeling's snowball, which grows as it goes. ]]
		if spec.targets or spec.grow then
			local seen = EnemyManager.positions()
			local function away(model: Model): number
				local at = seen[model]
				return if at then (at - origin).Magnitude else math.huge
			end
			table.sort(struck, function(a, b)
				return away(a) < away(b)
			end)
			while spec.targets and #struck > spec.targets do
				table.remove(struck)
			end
		end
	elseif spec.gust or spec.sweep then
		--[[ The Zephyr Whale's Tailwind: everything within reach. The
		     Aurora Drake's veil reaches the whole room. ]]
		for _, target in targets do
			table.insert(struck, target.model)
		end
	elseif (spec.slick or spec.lap or spec.vacuum) and nearest then
		--[[ The Floe Pup's slick, the Frost Wilf's lap and the Mini
		     Mammoth's vacuum all take the nearest enemy and everything
		     within their radius of it. The vacuum pulls the rest onto its
		     spot first; a boss is hit where it stands. ]]
		local slick, lap, vacuum = spec.slick, spec.lap, spec.vacuum
		local radius = if slick
			then slick.radius
			elseif lap then lap.radius
			elseif vacuum then vacuum.radius
			else 0
		table.insert(struck, nearest.model)
		for _, other in
			PetCrowd.around(inRange(origin, math.huge), nearest.position, radius, nearest.model)
		do
			table.insert(struck, other.model)
			if vacuum then
				EnemyManager.pull(other.model, nearest.position, radius, 1.5)
			end
		end
		if slick then
			table.insert(state.slicks, {
				at = Vector3.new(nearest.position.X, 0, nearest.position.Z),
				radius = slick.radius,
				untilTime = now + slick.duration,
			})
			floorFx:FireAllClients(
				nearest.position,
				Vector3.zAxis,
				slick.duration,
				"PetSlick",
				slick.radius
			)
		end
	elseif spec.skip and nearest then
		--[[ The Snow Stoat's snowball: the nearest, then on to whoever is
		     nearest to each one it lands on, never the same enemy twice. ]]
		local skip = spec.skip
		table.insert(struck, nearest.model)
		local at = nearest.position
		for _ = 1, skip.count do
			local nextOne: { model: Model, position: Vector3 }? = nil
			for _, candidate in inRange(at, skip.reach) do
				if not table.find(struck, candidate.model) then
					nextOne = candidate
					break
				end
			end
			if not nextOne then
				break
			end
			table.insert(struck, nextOne.model)
			at = nextOne.position
		end
	elseif cone and nearest then
		--[[ The Glowcap Wilf's Spore Sneeze: the whole wedge toward the
		     nearest enemy, out to the pet's reach. ]]
		for _, target in targets do
			if
				PetCrowd.inCone(origin, nearest.position, target.position, cone.angle, spec.range)
			then
				table.insert(struck, target.model)
			end
		end
	elseif flop then
		--[[ The Gulpling's Little Belly Flop: onto the biggest crowd in
		     reach, and everything round where it lands. ]]
		local spot = PetCrowd.densest(targets, flop.radius)
		if spot then
			table.insert(struck, spot.model)
			for _, other in
				PetCrowd.around(inRange(origin, math.huge), spot.position, flop.radius, spot.model)
			do
				table.insert(struck, other.model)
			end
		end
	elseif
		spec.damage
		or spec.root
		or spec.mark
		or spec.blind
		or spec.wake
		or spec.decoy
		or spec.hush
	then
		for i = 1, math.min(held, #targets) do
			table.insert(struck, targets[i].model)
		end
	end

	--[[ The Briar Beetle's Chain Snare: the enemies next in line take
	     everything but the damage, so a hold spreads without the pet hitting
	     for two. Nearest-first is already the order `inRange` returns, which
	     is why these are simply the ones after the struck. ]]
	local chained: { Model } = {}
	for i = held + 1, math.min(held + (spec.chain or 0), #targets) do
		table.insert(chained, targets[i].model)
	end
	for _, model in chained do
		afflict(session, state.pet, model, spec, now, false)
	end

	--[[ The Abyss Jelly's canopy goes over the nearest few, the struck one
	     among them, and shares out what the player lands on any of them
	     (`Shared/Util/DeepAccord`). It does no damage of its own. ]]
	local accord = spec.accord
	if accord then
		local under: { Model } = {}
		for i = 1, math.min(accord.targets, #targets) do
			table.insert(under, targets[i].model)
		end
		EnemyManager.accord(under, accord.duration)
	end

	--[[ The Slate Turtle tucks in: for a moment its owner takes less from
	     everything (`Shared/Util/Shelter`). It reaches nobody and hits
	     nothing, so it is the whole of that pet's turn. ]]
	local shelter = spec.shelter
	if shelter then
		session.petShelterCut = shelter.reduction
		session.petShelterUntil = now + shelter.duration
	end
	--[[ The Bog Beaver plasters its owner: a fresh coat replaces whatever
	     was left of the last (`Shared/Util/MudCoat`). ]]
	local coat = spec.coat
	if coat then
		session.petCoat = coat.amount
		session.petCoatUntil = now + coat.duration
	end
	--[[ The Woolly Alpaca plants itself toward the nearest enemy: shots
	     from that side stop at the wool (`Combat/ProjectileSystem`). ]]
	local wall = spec.wall
	if wall and nearest then
		local toward = Vector3.new(nearest.position.X - origin.X, 0, nearest.position.Z - origin.Z)
		if toward.Magnitude > 1e-3 then
			session.woolWallDir = toward.Unit
			session.woolWallAngle = wall.angle
			session.woolWallUntil = now + wall.duration
		end
	end

	--[[ Snowbud packs the snow under its owner: sure footing for a while
	     (`RunSession.packSnow`). It hits nothing. ]]
	local footing = spec.footing
	if footing then
		RunSession.packSnow(session, footing.radius, footing.duration)
		floorFx:FireAllClients(
			origin,
			Vector3.zAxis,
			footing.duration,
			"PackedSnow",
			footing.radius
		)
	end

	--[[ The Tuskling's jabs climb while it keeps to one enemy. ]]
	local ramp = spec.ramp
	local rampScale = 1
	if ramp then
		local target = struck[1]
		if target and target == state.rampOn then
			state.rampCount += 1
		else
			state.rampOn = target
			state.rampCount = 0
		end
		rampScale = math.min(1 + ramp.step * state.rampCount, ramp.most)
	end

	--[[ The Buoy Puffer's spine is the only blow in the game worth more
	     than its own number, and only because it cost its owner health to
	     earn (`payback`, armed in `stepPet`). ]]
	local payback = spec.payback

	--[[ The Lanternfin's mote sticks and bursts later, on its target and
	     everything round wherever it has walked -- or where it fell, if it
	     died first. Nothing else lands now. ]]
	local burst = spec.burst
	local damage = if spec.damage then spec.damage * tierScale(session.player, state.pet) else nil
	if burst and damage then
		local player = session.player
		local seen = EnemyManager.positions()
		for _, model in struck do
			local fell = seen[model]
			task.delay(burst.fuse, function()
				local live = RunSession.get(player)
				local at = EnemyManager.positions()[model] or fell
				if not live or not live.alive or not at or not current(player, state) then
					return
				end
				for _, spot in inRange(at, burst.radius) do
					hit(live, spot.model, damage, at)
				end
			end)
		end
		struck = {}
	end

	--[[ Read once for the Olm's crowd and the Leviathan's shards. ]]
	local everyone = if spec.crowd then inRange(origin, math.huge) else {}
	local positions = EnemyManager.positions()

	local shot = PetShots.projectile(state.pet)
	local hits = spec.hits or 1
	for index, model in struck do
		local amount = if spec.damage
			then (spec.damage + (if spec.bossDamage and EnemyManager.isBoss(model)
				then spec.bossDamage
				else 0)) * tierScale(session.player, state.pet)
			else 0
		if payback then
			amount *= payback.scale
		end
		amount *= rampScale
		--[[ The Snow Stoat's snowball loses `share` each skip; the
		     Rimeling's gains `grow` for each enemy it has rolled over. ]]
		if spec.skip then
			amount *= spec.skip.share ^ (index - 1)
		end
		if spec.grow then
			amount *= 1 + spec.grow * (index - 1)
		end
		--[[ The Dock Otter's opener: harder on one nothing has hurt yet. ]]
		local fresh = spec.fresh
		if fresh and (EnemyManager.healthFraction(model) or 0) >= 0.999 then
			amount *= fresh.scale
		end
		--[[ The Whistle Marmot cuts a wind-up short, and that one takes more;
		     the Cliff Puffin's pebble hits anything in the air harder. ]]
		local interrupt = spec.interrupt
		if interrupt and EnemyManager.interrupt(model) then
			amount *= interrupt.scale
		end
		local aloft = spec.aloft
		if aloft and EnemyManager.aloft(model) then
			amount *= aloft.scale
		end
		--[[ The Lichen Gecko's every fourth lick. ]]
		if spec.combo then
			amount *= PetCrowd.comboScale(spec.combo, state.attacks)
		end
		--[[ The Olm's bite grows with the crowd round its target. ]]
		local at = positions[model]
		if spec.crowd and at then
			amount *= PetCrowd.crowdScale(
				spec.crowd,
				#PetCrowd.around(everyone, at, spec.crowd.radius, model)
			)
		end
		local fuse = spec.fuse
		if fuse then
			--[[ The Rocling's bolt: marked now, struck `fuse` later wherever
			     the enemy has walked, and not at all if it died first. ]]
			local player = session.player
			task.delay(fuse, function()
				local live = RunSession.get(player)
				if
					live
					and live.alive
					and current(player, state)
					and EnemyManager.positions()[model]
				then
					hit(live, model, amount, origin)
				end
			end)
			continue
		end
		if shot then
			-- each blow waits for the piece carrying it to leave, then to fly
			for blow = (index - 1) * hits + 1, index * hits do
				local wait = PetShots.launch(shot, blow) - shot.at
				local first = blow == (index - 1) * hits + 1
				task.delay(wait, launch, session.player, state, spec, shot, model, amount, first)
			end
		else
			for _ = 1, if amount > 0 then hits else 0 do
				hit(session, model, amount, origin)
			end
			if at then
				shatter(session, spec, model, at, amount)
			end
			afflict(session, state.pet, model, spec, now, true)
		end
	end

	--[[ The Zephyr Whale's Tailwind blows everything it struck back. ]]
	local gust = spec.gust
	if gust then
		for _, model in struck do
			EnemyManager.knock(model, origin, gust.push)
		end
	end
	if spec.heal then
		state.patch = origin
		state.patchUntil = now + spec.heal.duration
	end
	--[[ Thornwake raises its ring afresh, which is what its Attack is for:
	     a ring that simply never went out would never play one. ]]
	local aura = spec.aura
	if aura then
		state.auraUntil = now + aura.duration
		state.auraBiteAt = math.max(state.auraBiteAt, now)
	end
	if spec.magnet then
		RunSession.collectCrystals()
	end
	local haste = spec.haste
	if haste and state.attacks % haste.every == 0 then
		session.petHaste = haste.bonus
		session.petHasteUntil = now + haste.duration
	end
end

--[[ Half the width of an enemy's body. ]]
local function radiusOf(model: Model): number
	local hitbox = model:FindFirstChild("Hitbox")
	if hitbox and hitbox:IsA("BasePart") then
		return math.max(hitbox.Size.X, hitbox.Size.Z) / 2
	end
	return 1
end

--[[ A dashing pet's attack: runs to each target round the cover, the
     blow landing as it arrives, and back. Returns how long it takes, or
     nil with no target it can reach. ]]
local function dashAt(
	player: Player,
	state: State,
	spec: Spec,
	dash: PetDash.Dash,
	origin: Vector3
): number?
	local start = Vector3.new(origin.X, 0, origin.Z)
	local routes: { { Vector3 } } = {}
	local aims: { Vector3 } = {}
	local struck: { Model } = {}
	local from = start
	for _, target in inRange(origin, spec.range) do
		if #struck >= (spec.targets or 1) then
			break
		end
		local land =
			PetDash.landing(from, target.position, radiusOf(target.model) + dash.radius + dash.gap)
		local route = Pathing.find(from, land, dash.radius)
		local finish = route and route[#route]
		if route and finish and (finish - land).Magnitude <= dash.reach then
			table.insert(routes, route)
			table.insert(aims, Vector3.new(target.position.X, 0, target.position.Z))
			table.insert(struck, target.model)
			from = finish
		end
	end
	if #struck == 0 then
		return nil
	end
	local home = Pathing.find(from, start, dash.radius)
	table.insert(routes, if home and #home > 0 then home else { start })
	local plan = PetDash.plan(start, routes, aims, dash)

	petAttack:FireAllClients(player, state.pet, {
		at = Workspace:GetServerTimeNow(),
		plan = plan,
		targets = struck,
	})
	for i, arrive in PetDash.hits(plan) do
		local model = struck[i]
		local route = plan.stops[i].route
		-- struck from where the pet lands, for the knockback
		local landed = Vector3.new(route[#route].X, origin.Y, route[#route].Z)
		task.delay(arrive, function()
			local live = RunSession.get(player)
			if live and live.alive and current(player, state) then
				if spec.damage then
					local amount = (
						spec.damage
						+ (
							if spec.bossDamage and EnemyManager.isBoss(model)
								then spec.bossDamage
								else 0
						)
					) * tierScale(player, state.pet)
					for _ = 1, spec.hits or 1 do
						hit(live, model, amount, landed)
					end
				end
				afflict(live, state.pet, model, spec, os.clock(), true)
			end
		end)
	end
	return plan.length
end

--[[ Seconds into the pet's Attack clip its first piece fires: when the
     targets are chosen. ]]
local function leadOf(pet: string): number
	local shots = (PetAttacks :: any)[pet]
	local first = shots and shots[1]
	return if first then first.at else 0
end

--[[ Whether the pet has anything to do now: something in reach, or it
     supports its owner without one. ]]
local function hasWork(spec: Spec, origin: Vector3): boolean
	--[[ A shelter needs nobody to be in range: it is cast on its owner. ]]
	if spec.heal or spec.magnet or spec.shelter or spec.coat or spec.footing then
		return true
	end
	return #inRange(origin, spec.range) > 0
end

--[[ One pet's turn: its clock, its spore patch, its attack. ]]
local function stepPet(
	player: Player,
	session: Session,
	state: State,
	spec: Spec,
	deltaTime: number,
	now: number
)
	-- a guard goes up once a room (`PetCombat.newRoom`), not on the clock
	if spec.guard then
		return
	end
	local root = rootOf(session)
	if not root then
		return
	end
	local origin = root.Position

	--[[ The ring of thorns bites whatever is inside it, on its own clock
	     rather than the pet's: the pet raises it every few seconds and it
	     turns in between. It rides the owner, so standing in the fight is
	     the price of it. ]]
	local aura = spec.aura
	if aura and now < state.auraUntil and now >= state.auraBiteAt then
		state.auraBiteAt = now + aura.every
		--[[ Damage and nothing else: a ring biting every three quarters of
		     a second would refresh a slow, a hold or a bleed faster than any
		     of them are priced for. A pet with a ring carries no other
		     affliction for exactly that reason. ]]
		for _, target in inRange(origin, aura.radius) do
			hit(session, target.model, aura.damage * tierScale(session.player, state.pet), origin)
		end
	end

	--[[ The Floe Pup's slicks: whoever stands on one slips, for as long as
	     they are on it and a moment after (`EnemyManager.slip`). ]]
	for index = #state.slicks, 1, -1 do
		local slick = state.slicks[index]
		if now >= slick.untilTime then
			table.remove(state.slicks, index)
			continue
		end
		for _, target in inRange(slick.at, slick.radius) do
			EnemyManager.slip(target.model, 0.25)
		end
	end

	-- the spore patch heals while the owner stands in it
	local patch = state.patch
	if patch and spec.heal then
		if now >= state.patchUntil then
			state.patch = nil
		elseif
			(Vector3.new(origin.X - patch.X, 0, origin.Z - patch.Z)).Magnitude
			<= spec.heal.radius
		then
			RunSession.heal(session, spec.heal.perSecond * deltaTime)
		end
	end

	--[[
		The Buoy Puffer answers damage, not a clock: it sits on a ready
		cooldown doing nothing until its owner is actually hurt, and then
		it puffs once. `paidFor` is the hurt it has already answered, so a
		single hit buys a single spine however long the fight goes on.

		`lastHurtAt` is set only where damage landed (`Run/RunSession`), so
		a dodge, the Snail's shell, or a shelter that took a hit down to
		nothing never arm it.
	]]
	if spec.payback then
		if session.lastHurtAt <= state.paidFor then
			return
		end
		if now < state.nextAt or not hasWork(spec, origin) then
			return
		end
		state.paidFor = session.lastHurtAt
	elseif now < state.nextAt or not hasWork(spec, origin) then
		return
	end
	state.nextAt = now + spec.every
	state.attacks += 1
	local dash = spec.dash
	if dash then
		local length = dashAt(player, state, spec, dash, origin)
		if length then
			-- never off again before it is back
			state.nextAt = math.max(state.nextAt, now + length)
		end
		return
	end
	petAttack:FireAllClients(player, state.pet)
	task.delay(leadOf(state.pet), function()
		local live = RunSession.get(player)
		local at = live and rootOf(live)
		if live and live.alive and at and current(player, state) then
			strike(live, state, spec, at.Position, os.clock())
		end
	end)
end

function PetCombat.step(deltaTime: number, now: number)
	for player, session in RunSession.all() do
		local pets = petsOf(player)
		if not session.alive or next(pets) == nil then
			states[player] = nil
			continue
		end
		local mine = states[player] or {}
		states[player] = mine
		for slot = 1, #Eggs.slots do
			local pet = pets[slot]
			if not pet then
				mine[slot] = nil
				continue
			end
			local spec = PetCombatConfig.pets[pet]
			local held = mine[slot]
			local state: State
			if held and held.pet == pet then
				state = held
			else
				state = {
					pet = pet,
					nextAt = now + spec.every,
					attacks = 0,
					patch = nil,
					patchUntil = 0,
					auraUntil = 0,
					auraBiteAt = 0,
					paidFor = 0,
					slicks = {},
					rampOn = nil,
					rampCount = 0,
				}
				mine[slot] = state
				-- a guard pet joins with its shell up for this room
				if spec.guard then
					session.petGuard = true
				end
				log.info("%s's %s joins the fight", player.Name, pet)
			end
			stepPet(player, session, state, spec, deltaTime, now)
		end
	end
end

--[[
	The thorns off a blocked shell (`reflect`, the Thistle Mole's Thorn
	Shell): everything close enough to have hit its owner is hit back.

	Wired to `RunSession.onShellBlock` at boot, because hurting an enemy
	means the enemy manager and the session module cannot reach for it.
	Credited to the owner as any other pet's blow is, so a kill by thorns is
	their kill.
]]
function PetCombat.shellBlocked(session: Session, pet: string)
	local spec = PetCombatConfig.pets[pet]
	local reflect = spec and spec.reflect
	local root = reflect and rootOf(session)
	if not reflect or not root then
		return
	end
	local origin = root.Position
	for _, target in inRange(origin, reflect.radius) do
		hit(session, target.model, reflect.damage * tierScale(session.player, pet), origin)
	end
end

--[[ Raises `session`'s pet's shell if its pet guards (the Mossback Snail's
     Shell Guard, the Thistle Mole's Thorn Shell): it blocks the next hit
     (`RunSession.applyDamage`). ]]
function PetCombat.raiseShell(session: Session)
	for _, pet in petsOf(session.player) do
		if PetCombatConfig.pets[pet].guard then
			session.petGuard = true
		end
	end
end

--[[ A room or a wave begins (`Run/RoomController`): every guarding pet's
     shell is up again, once a room. ]]
function PetCombat.newRoom()
	for _, session in RunSession.all() do
		PetCombat.raiseShell(session)
	end
end

function PetCombat.forget(player: Player)
	states[player] = nil
end

--[[ Nothing called `forget`, so a player who left with pets out in a run
     was kept for the life of the server (found 2026-11-28, the bored-player
     pass). ]]
Players.PlayerRemoving:Connect(PetCombat.forget)

return PetCombat
