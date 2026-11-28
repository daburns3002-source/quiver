--!strict
--[[
	Rimeheart's own moves (docs/FROSTPEAK-PASS.md, docs/BOSSES.md §6), run
	like every boss move (`BossMoves`): a timeline stepped once a frame that
	returns the pose his body takes and the events that happened, touching
	nothing itself. `EnemyManager` resolves the events, and asks
	`RimeMoves.touch` each step whom his snowball is rolling over.

	- **Snowball Roll** (`roll`): he packs a snowball behind a lane drawn
	  through the player to the wall, then bowls it down the lane. It grows
	  as it rolls; whoever it rolls over is hurt and thrown out of the lane
	  sideways, and the floor it crossed is left ice.
	- **Ground Pound** (`pound`): both fists up over a ring marked round
	  him, then down: whoever is in the ring is hurt and its floor is ice.
	  His fists stay stuck in the ground: the punish window.
	- **Ice Fist** (`fist`): a short marked arc in front of him, which
	  chills.
	- **Icefall** (`icefall`), only once enraged (`EnemyBoss.enrageAt`): his
	  arms go up and icicles fall on marked rings in a pattern -- a line
	  through the player, a ring round them, then icicles that chase them.
	  The ring's icicles stay standing as pillars. While they fall his heart
	  is open (`RimeMoves.open`): the phase's punish window.

	He stands where he is for every one of them; walking is his rests
	(`EnemyBoss.chase`). His body is a Claude Design model playing its own
	clips; each phase names the clip it shows (`RimeMoves.clip`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BossMoves = require(script.Parent.BossMoves)

type EnemyBoss = Balance.EnemyBoss
type Move = BossMoves.Move
type Pose = BossMoves.Pose
type Event = BossMoves.Event

local RimeMoves = {}

export type Icicle = {
	--[[ Nil until it is told: a chasing icicle lands where the player is
	     when its ring is drawn. ]]
	at: Vector3?,
	tellAt: number,
	strikeAt: number,
	told: boolean,
	struck: boolean,
	--[[ One of the ring's: it stays standing as a pillar. ]]
	stays: boolean,
}

type State = {
	enraged: boolean,
	--[[ The roll's lane. ]]
	from: Vector3,
	along: Vector3,
	length: number,
	--[[ Studs of the lane already left as ice. ]]
	iced: number,
	--[[ Which way a roll or a fist faces. ]]
	aim: Vector3,
	icicles: { Icicle },
	--[[ Who the snowball has already rolled over: once each. ]]
	struck: { [any]: boolean },
}

local states: { [Move]: State } = setmetatable({} :: any, { __mode = "k" })

local KINDS = { Roll = true, Pound = true, Fist = true, Icefall = true }

local SHAKE_TIME = 0.3
--[[ Studs between samples as the roll's lane is run out to a wall. ]]
local LANE_STEP = 1
--[[ The longest lane he will bowl down, and the shortest worth bowling. ]]
local LANE_MAX = 60
local LANE_MIN = 6
local FIST_STRIKE = 0.15
local POUND_STRIKE = 0.1
--[[ How far ahead of his feet the snowball leaves his hands. ]]
local HANDS = 4

function RimeMoves.owns(kind: string): boolean
	return KINDS[kind] == true
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function yawOf(direction: Vector3, fallback: number): number
	if direction.Magnitude < 1e-3 then
		return fallback
	end
	return math.atan2(-direction.X, -direction.Z)
end

local function event(kind: string): Event
	return {
		kind = kind,
		at = Vector3.zero,
		direction = Vector3.zAxis,
		radius = 0,
		length = 0,
		width = 0,
		duration = 0,
	}
end

local function shake(magnitude: number): Event
	local e = event("Shake")
	e.radius = magnitude
	e.duration = SHAKE_TIME
	return e
end

local function rime(boss: EnemyBoss): Balance.BossRime
	return boss.rime :: Balance.BossRime
end

--[[ The flat unit direction from `from` to `to`, or `fallback`. ]]
local function toward(from: Vector3, to: Vector3, fallback: Vector3): Vector3
	local d = flat(to) - flat(from)
	return if d.Magnitude > 1e-3 then d.Unit else fallback
end

function RimeMoves.start(
	kind: string,
	now: number,
	feet: Vector3,
	yaw: number,
	enraged: boolean
): Move
	local move = BossMoves.start(kind :: any, now, feet, yaw)
	states[move] = {
		enraged = enraged,
		from = flat(feet),
		along = move.direction,
		length = 0,
		iced = 0,
		aim = move.direction,
		icicles = {},
		struck = {},
	}
	return move
end

--[[ The icefall's icicles, for the spec. ]]
function RimeMoves.icicles(move: Move): { Icicle }
	local state = states[move]
	return if state then state.icicles else {}
end

--[[ The roll's lane: from, along, length. ]]
function RimeMoves.lane(move: Move): (Vector3, Vector3, number)
	local state = states[move]
	assert(state, "a Rime move")
	return state.from, state.along, state.length
end

--[[ When the last icicle of an icefall planned at `start` lands. ]]
local function icefallEnds(f: Balance.BossRimeIcefall, start: number): number
	local lineEnds = start + (f.line - 1) * f.every * 0.5
	local ringAt = lineEnds + f.every
	local chaseEnds = ringAt + f.every * 1.5 + (f.chase - 1) * f.every
	return chaseEnds + f.warn
end

--[[
	The icefall's icicles from `start`, round the player at `target` (pure,
	for the spec): a line of `line` through them along `across`, told one
	after another; then a ring of `ring` round where they were, which stay
	standing; then `chase` icicles, each told on wherever they stand at its
	turn (no `at` yet).
]]
function RimeMoves.planIcefall(
	f: Balance.BossRimeIcefall,
	start: number,
	target: Vector3,
	across: Vector3
): { Icicle }
	local icicles: { Icicle } = {}
	local centre = flat(target)
	local middle = (f.line + 1) / 2
	for i = 1, f.line do
		local tellAt = start + (i - 1) * f.every * 0.5
		table.insert(icicles, {
			at = centre + across * (i - middle) * f.spacing,
			tellAt = tellAt,
			strikeAt = tellAt + f.warn,
			told = false,
			struck = false,
			stays = false,
		})
	end
	local ringAt = start + (f.line - 1) * f.every * 0.5 + f.every
	for i = 1, f.ring do
		local angle = (i - 1) / f.ring * 2 * math.pi
		table.insert(icicles, {
			at = centre + Vector3.new(math.cos(angle), 0, math.sin(angle)) * f.ringRadius,
			tellAt = ringAt,
			strikeAt = ringAt + f.warn,
			told = false,
			struck = false,
			stays = true,
		})
	end
	for i = 1, f.chase do
		local tellAt = ringAt + f.every * 1.5 + (i - 1) * f.every
		table.insert(icicles, {
			at = nil,
			tellAt = tellAt,
			strikeAt = tellAt + f.warn,
			told = false,
			struck = false,
			stays = false,
		})
	end
	return icicles
end

local function duration(move: Move, boss: EnemyBoss, state: State): number
	local r = rime(boss)
	local phase = move.phase
	if move.kind == "Roll" then
		if phase == "windup" then
			return r.roll.windup
		elseif phase == "roll" then
			return state.length / r.roll.speed
		elseif phase == "recover" then
			return r.roll.recover
		end
	elseif move.kind == "Pound" then
		if phase == "windup" then
			return r.pound.windup
		elseif phase == "strike" then
			return POUND_STRIKE
		elseif phase == "stuck" then
			return r.pound.stuck
		end
	elseif move.kind == "Fist" then
		if phase == "windup" then
			return r.fist.windup
		elseif phase == "strike" then
			return FIST_STRIKE
		elseif phase == "recover" then
			return r.fist.recover
		end
	elseif move.kind == "Icefall" then
		if phase == "raise" then
			return r.icefall.raise
		elseif phase == "fall" then
			return icefallEnds(r.icefall, 0) + 0.3
		elseif phase == "recover" then
			return r.icefall.recover
		end
	end
	return 0
end

local function nextPhase(move: Move): string
	local phase = move.phase
	if move.kind == "Roll" then
		return if phase == "windup" then "roll" elseif phase == "roll" then "recover" else ""
	elseif move.kind == "Pound" then
		return if phase == "windup" then "strike" elseif phase == "strike" then "stuck" else ""
	elseif move.kind == "Fist" then
		return if phase == "windup" then "strike" elseif phase == "strike" then "recover" else ""
	elseif move.kind == "Icefall" then
		return if phase == "raise" then "fall" elseif phase == "fall" then "recover" else ""
	end
	return ""
end

--[[ The clip each phase shows. ]]
local CLIPS: { [string]: { [string]: string } } = {
	Roll = { windup = "Roll_Windup", roll = "Roll_Throw", recover = "Idle" },
	Pound = { windup = "Pound_Windup", strike = "Pound", stuck = "Pound" },
	Fist = { windup = "Fist", strike = "Fist", recover = "Idle" },
	Icefall = { raise = "Roar", fall = "Arms_Up", recover = "Idle" },
}

--[[ How far a lane runs from `feet` along `along` before `walls` would
     push its point back: the room's walls, not its cover, since the
     snowball smashes what stands in its lane. ]]
local function runOut(feet: Vector3, along: Vector3, walls: (Vector3) -> Vector3): number
	local length = 0
	local d = LANE_STEP
	while d <= LANE_MAX do
		local point = feet + along * d
		if (flat(walls(point)) - point).Magnitude > 0.5 then
			break
		end
		length = d
		d += LANE_STEP
	end
	return length
end

local function enter(
	move: Move,
	boss: EnemyBoss,
	state: State,
	phase: string,
	at: number,
	target: Vector3,
	walls: (Vector3) -> Vector3
): { Event }
	local r = rime(boss)
	move.phase = phase
	move.phaseAt = at
	local clip = CLIPS[move.kind][phase] or "Idle"
	if clip ~= move.clip then
		move.clip = clip
		move.clipAt = at
	end
	local events: { Event } = {}
	local feet = flat(move.feet)

	if move.kind == "Roll" and phase == "windup" then
		local along = toward(feet, target, move.direction)
		local length = runOut(feet, along, walls)
		if length < LANE_MIN then
			--[[ Backed against a wall: bowl the other way instead. ]]
			along = -along
			length = runOut(feet, along, walls)
		end
		state.from = feet
		state.along = along
		state.length = length
		state.iced = 0
		state.struck = {}
		state.aim = along
		move.direction = along
		local e = event("Lane")
		e.at = feet
		e.direction = along
		e.length = length
		e.width = r.roll.grown
		e.duration = r.roll.windup
		table.insert(events, e)
	elseif move.kind == "Roll" and phase == "roll" then
		--[[ The ball itself, for the client to draw: down the lane from his
		     hands, growing from `width` to `radius` across. ]]
		local e = event("RollBall")
		e.at = state.from + state.along * HANDS
		e.direction = state.along
		e.length = math.max(state.length - HANDS, 0)
		e.width = r.roll.width
		e.radius = r.roll.grown
		e.duration = state.length / r.roll.speed
		table.insert(events, e)
	elseif move.kind == "Roll" and phase == "recover" then
		local e = event("RollBurst")
		e.at = state.from + state.along * state.length
		e.radius = r.roll.grown / 2
		table.insert(events, e)
		table.insert(events, shake(0.4))
	elseif move.kind == "Pound" and phase == "windup" then
		-- the slam's ring, as every boss's (`SlamTell`)
		local e = event("SlamTell")
		e.at = feet
		e.radius = r.pound.radius
		e.duration = r.pound.windup
		table.insert(events, e)
	elseif move.kind == "Pound" and phase == "strike" then
		local e = event("Pound")
		e.at = feet
		e.radius = r.pound.radius
		e.duration = r.pound.ice
		table.insert(events, e)
		table.insert(events, shake(0.7))
	elseif move.kind == "Fist" and phase == "windup" then
		state.aim = toward(feet, target, move.direction)
		local e = event("SwipeTell")
		e.at = feet
		e.direction = state.aim
		e.length = r.fist.reach
		e.width = r.fist.angle
		e.duration = r.fist.windup
		table.insert(events, e)
	elseif move.kind == "Fist" and phase == "strike" then
		local e = event("Fist")
		e.at = feet
		e.direction = state.aim
		e.length = r.fist.reach
		e.width = r.fist.angle
		table.insert(events, e)
	elseif move.kind == "Icefall" and phase == "raise" then
		table.insert(events, event("Scream"))
	elseif move.kind == "Icefall" and phase == "fall" then
		local across = toward(feet, target, move.direction)
		across = Vector3.new(-across.Z, 0, across.X)
		state.icicles = RimeMoves.planIcefall(r.icefall, at, target, across)
	end
	return events
end

--[[ The icefall's icicles falling due: each ring drawn, then struck. A
     chasing icicle takes the player's spot as its ring is drawn. ]]
local function strikes(
	state: State,
	boss: EnemyBoss,
	now: number,
	target: Vector3,
	events: { Event }
)
	local f = rime(boss).icefall
	for _, icicle in state.icicles do
		if not icicle.told and now >= icicle.tellAt then
			icicle.told = true
			if icicle.at == nil then
				icicle.at = flat(target)
			end
			local e = event("IcicleTell")
			e.at = icicle.at :: Vector3
			e.radius = f.radius
			e.duration = icicle.strikeAt - icicle.tellAt
			table.insert(events, e)
		end
		if icicle.told and not icicle.struck and now >= icicle.strikeAt then
			icicle.struck = true
			local e = event("Icicle")
			e.at = icicle.at :: Vector3
			e.radius = f.radius
			--[[ How long it stays standing: 0 shatters where it lands. ]]
			e.duration = if icicle.stays then f.pillar else 0
			e.width = f.pillarSize
			table.insert(events, e)
		end
	end
end

--[[ The stretch of lane the snowball has left as ice since the last step:
     a round patch every half ball-width behind it. ]]
local function iceTrail(move: Move, boss: EnemyBoss, state: State, now: number, events: { Event })
	if move.kind ~= "Roll" or (move.phase ~= "roll" and move.phase ~= "recover") then
		return
	end
	local roll = rime(boss).roll
	local travelled = if move.phase == "roll"
		then math.min((now - move.phaseAt) * roll.speed, state.length)
		else state.length
	local radius = roll.grown / 2
	local spacing = radius
	while state.iced + spacing <= travelled do
		state.iced += spacing
		local e = event("Ice")
		e.at = state.from + state.along * state.iced
		e.radius = radius
		e.duration = roll.ice
		table.insert(events, e)
	end
end

local function pose(move: Move, _boss: EnemyBoss, state: State, _t: number, now: number): Pose
	local p = BossMoves.idle(move.feet, move.yaw, now)
	if move.kind == "Roll" or move.kind == "Fist" then
		p.yaw = yawOf(state.aim, move.yaw)
	end
	return p
end

--[[ `walls` keeps a point inside the room's walls and nothing else: his
     snowball's lane runs through cover, which it smashes. ]]
function RimeMoves.step(
	move: Move,
	boss: EnemyBoss,
	now: number,
	target: Vector3,
	walls: (Vector3) -> Vector3
): (Pose, { Event }, boolean)
	local state = states[move]
	assert(state, "a Rime move")
	local events: { Event } = {}

	if move.phase == "" then
		local first = if move.kind == "Icefall" then "raise" else "windup"
		for _, e in enter(move, boss, state, first, move.phaseAt, target, walls) do
			table.insert(events, e)
		end
	end

	while true do
		local endsAt = move.phaseAt + duration(move, boss, state)
		if now < endsAt then
			break
		end
		local following = nextPhase(move)
		if following == "" then
			strikes(state, boss, math.huge, target, events)
			iceTrail(move, boss, state, math.huge, events)
			return pose(move, boss, state, 1, now), events, true
		end
		for _, e in enter(move, boss, state, following, endsAt, target, walls) do
			table.insert(events, e)
		end
	end
	strikes(state, boss, now, target, events)
	iceTrail(move, boss, state, now, events)

	local length = duration(move, boss, state)
	local t = if length > 0 then math.clamp((now - move.phaseAt) / length, 0, 1) else 1
	local p = pose(move, boss, state, t, now)
	move.yaw = p.yaw
	return p, events, false
end

--[[ The clip the body shows: the phase's, from when it began, at its own
     pace. ]]
function RimeMoves.clip(move: Move): (string, number, number)
	return move.clip, move.clipAt, 0
end

--[[ How many times its damage a hit on him does now: more than once only
     while his icicles fall and his heart is open. ]]
function RimeMoves.open(move: Move, boss: EnemyBoss): number
	if move.kind == "Icefall" and move.phase == "fall" then
		return rime(boss).icefall.open
	end
	return 1
end

--[[ The snowball rolling now: where its middle is and its radius, or nil
     when none is. ]]
function RimeMoves.ball(move: Move, boss: EnemyBoss, now: number): (Vector3?, number)
	local state = states[move]
	if not state or move.kind ~= "Roll" or move.phase ~= "roll" or state.length <= 0 then
		return nil, 0
	end
	local roll = rime(boss).roll
	local travelled = math.min((now - move.phaseAt) * roll.speed, state.length)
	local grown = roll.width + (roll.grown - roll.width) * (travelled / state.length)
	return state.from + state.along * travelled, grown / 2
end

--[[
	Whether the snowball rolls over `player` at `position` this step: the
	damage, the way to throw them (out of the lane, the side they are on)
	and how far, or nil. Once each a roll.
]]
function RimeMoves.touch(
	move: Move,
	boss: EnemyBoss,
	now: number,
	player: any,
	position: Vector3,
	pad: number
): (number?, Vector3, number)
	local state = states[move]
	if not state or state.struck[player] then
		return nil, Vector3.zero, 0
	end
	local at, radius = RimeMoves.ball(move, boss, now)
	if not at then
		return nil, Vector3.zero, 0
	end
	local offset = flat(position) - at
	if offset.Magnitude > radius + pad then
		return nil, Vector3.zero, 0
	end
	state.struck[player] = true
	local roll = rime(boss).roll
	local side = Vector3.new(-state.along.Z, 0, state.along.X)
	return roll.damage, side * (if offset:Dot(side) >= 0 then 1 else -1), roll.shove
end

RimeMoves.duration = duration
RimeMoves.nextPhase = nextPhase

return RimeMoves
