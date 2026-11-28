--!strict
--[[
	Rimeheart's own moves (`Enemies/RimeMoves`; docs/FROSTPEAK-PASS.md), run
	start to finish without a game. What is pinned is what makes them fair:
	every hit is marked before it lands, the snowball's lane stops at the
	room's wall and its ball never reaches past the lane drawn for it, it
	rolls over each player once, every icicle lands after its ring, only the
	ring's icicles stay standing, and every move ends in a window to hit
	him.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BossMoves = require(ServerScriptService.Server.Enemies.BossMoves)
local RimeMoves = require(ServerScriptService.Server.Enemies.RimeMoves)
local TestRunner = require(script.Parent.TestRunner)

--[[ Benched until his portal opens, then one of `Enemies`. ]]
local config = (Balance.Enemies :: any).Rimeheart or Balance.Benched.Rimeheart
local boss = config.boss :: Balance.EnemyBoss
local rime = boss.rime :: Balance.BossRime

local FRAME = 1 / 60

--[[ A room 35 x 58 with nothing in it. ]]
local function room(point: Vector3): Vector3
	return Vector3.new(math.clamp(point.X, -12.5, 12.5), 0, math.clamp(point.Z, -24, 24))
end

type Timed = { at: number, event: BossMoves.Event }

local function play(
	kind: string,
	target: Vector3,
	onStep: ((BossMoves.Move, BossMoves.Pose, number) -> ())?
): ({ Timed }, number, BossMoves.Move)
	local move = RimeMoves.start(kind, 0, Vector3.new(0, 0, -10), 0, true)
	local timed: { Timed } = {}
	local now = 0
	for _ = 1, 60 * 40 do
		local pose, events, done = RimeMoves.step(move, boss, now, target, room)
		for _, e in events do
			table.insert(timed, { at = now, event = e })
		end
		if onStep then
			onStep(move, pose, now)
		end
		if done then
			return timed, now, move
		end
		now += FRAME
	end
	error(`{kind} never ended`)
end

local function first(timed: { Timed }, kind: string): Timed?
	for _, t in timed do
		if t.event.kind == kind then
			return t
		end
	end
	return nil
end

return function(t: TestRunner.Helper)
	t.test("every move ends, and the icefall only comes enraged", function()
		for _, kind in { "Roll", "Pound", "Fist", "Icefall" } do
			t.isTrue(RimeMoves.owns(kind), kind)
			local _, ended = play(kind, Vector3.new(0, 0, 10))
			t.isTrue(ended > 0.5, kind)
		end
		t.isFalse(RimeMoves.owns("Dive"), "a Tempest Roc move")
		t.notNil(boss.enrageAt, "he enrages")
		local loop: { string } = boss.loop or {}
		local rests: { [string]: number } = boss.restAfter or {}
		t.isTrue(table.find(loop, "Icefall") ~= nil, "the icefall is in his loop")
		for _, kind in loop do
			t.isTrue(RimeMoves.owns(kind), `{kind} is one of his`)
			t.notNil(rests[kind], `{kind} has its rest`)
		end
	end)

	t.test("he stands where he is for every move", function()
		for _, kind in { "Roll", "Pound", "Fist", "Icefall" } do
			local moved = 0
			play(kind, Vector3.new(6, 0, 10), function(_move, pose)
				moved = math.max(moved, (pose.feet - Vector3.new(0, 0, -10)).Magnitude)
				t.isFalse(pose.airborne, `{kind} never takes him out of reach`)
			end)
			t.near(moved, 0, 1e-6)
		end
	end)

	t.test("the roll's lane is drawn for its wind-up and stops at the wall", function()
		local timed, _, move = play("Roll", Vector3.new(0, 0, 10))
		local lane = first(timed, "Lane")
		t.notNil(lane, "a lane")
		if lane then
			t.near(lane.event.duration, rime.roll.windup, 1e-6)
			-- drawn at its widest, so the ball is never outside the warning
			t.equal(lane.event.width, rime.roll.grown)
		end
		local from, along, length = RimeMoves.lane(move)
		local finish = from + along * length
		t.isTrue(finish.Z <= 24 + 1e-3, "inside the far wall")
		t.isTrue(length >= 20, "it crosses most of the room")
		local ball = first(timed, "RollBall")
		t.notNil(ball, "the ball is shown")
		if lane and ball then
			t.isTrue(ball.at - lane.at >= rime.roll.windup - 1e-3, "after the whole warning")
		end
	end)

	t.test("the snowball grows, and never past the lane drawn for it", function()
		local smallest, biggest = math.huge, 0
		play("Roll", Vector3.new(0, 0, 10), function(move, _pose, now)
			local at, radius = RimeMoves.ball(move, boss, now)
			if at then
				smallest = math.min(smallest, radius)
				biggest = math.max(biggest, radius)
				t.isTrue(math.abs(at.X) <= 1e-3, "it keeps to its lane")
			end
		end)
		t.isTrue(biggest > smallest, "it grows as it rolls")
		t.isTrue(smallest >= rime.roll.width / 2 - 1e-3, "no smaller than it left his hands")
		t.isTrue(biggest <= rime.roll.grown / 2 + 1e-3, "no wider than its lane")
		t.isTrue(rime.roll.grown > rime.roll.width, "the config says it grows")
	end)

	t.test("the snowball rolls over a player in its lane once, and nobody beside it", function()
		local hits, missed = 0, 0
		play("Roll", Vector3.new(0, 0, 10), function(move, _pose, now)
			local damage = RimeMoves.touch(move, boss, now, "inLane", Vector3.new(0.5, 0, 4), 1)
			if damage then
				hits += 1
			end
			local wide = RimeMoves.touch(move, boss, now, "aside", Vector3.new(11, 0, 4), 1)
			if wide then
				missed += 1
			end
		end)
		t.equal(hits, 1, "hit once")
		t.equal(missed, 0, "nobody beside the lane")
	end)

	t.test("the lane it rolled is left as ice, end to end", function()
		local timed, _, move = play("Roll", Vector3.new(0, 0, 10))
		local _, _, length = RimeMoves.lane(move)
		local patches, furthest = 0, 0
		for _, entry in timed do
			if entry.event.kind == "Ice" then
				patches += 1
				furthest = math.max(furthest, (entry.event.at - Vector3.new(0, 0, -10)).Magnitude)
				t.isTrue(entry.event.duration > 0, "it lasts")
				t.near(entry.event.radius, rime.roll.grown / 2, 1e-6)
			end
		end
		t.isTrue(patches >= 3, "a trail, not a spot")
		t.isTrue(furthest >= length - rime.roll.grown, "to the lane's end")
	end)

	t.test("the pound and the fist are marked before they land", function()
		for _, pair in { { "Pound", "SlamTell", "Pound" }, { "Fist", "SwipeTell", "Fist" } } do
			local timed = play(pair[1], Vector3.new(0, 0, 0))
			local tell, blow = first(timed, pair[2]), first(timed, pair[3])
			t.notNil(tell, pair[2])
			t.notNil(blow, pair[3])
			if tell and blow then
				t.isTrue(blow.at - tell.at >= 0.5, `{pair[1]} warns long enough`)
			end
		end
	end)

	t.test("the pound's ring can be walked out of, and leaves him stuck", function()
		local pound = rime.pound
		local body = math.max(config.hitboxSize.X, config.hitboxSize.Z) / 2
		local pace = Balance.Player.moveSpeed * Balance.Chill.slow
		t.isTrue(
			(pound.radius - body + 1) / pace < pound.windup,
			"from beside him to the ring's edge inside the warning, even chilled"
		)
		t.isTrue(pound.stuck >= 1.5, "a window worth walking in for")
		local timed = play("Pound", Vector3.new(0, 0, 0))
		local blow = first(timed, "Pound")
		t.notNil(blow, "it lands")
		if blow then
			t.equal(blow.event.radius, pound.radius)
			t.near(blow.event.duration, pound.ice, 1e-6)
		end
	end)

	t.test("every icicle lands after its ring, and only the ring's stay standing", function()
		local told: { [string]: { number } } = {}
		local early, fell, standing = 0, 0, 0
		local openWhileFalling, openOtherwise = true, false
		local timed = play("Icefall", Vector3.new(0, 0, 0), function(move)
			local open = RimeMoves.open(move, boss)
			if move.phase == "fall" then
				openWhileFalling = openWhileFalling and open > 1
			elseif open ~= 1 then
				openOtherwise = true
			end
		end)
		for _, entry in timed do
			local key = tostring(entry.event.at)
			if entry.event.kind == "IcicleTell" then
				local queue = told[key] or {}
				table.insert(queue, entry.at)
				told[key] = queue
			elseif entry.event.kind == "Icicle" then
				fell += 1
				if entry.event.duration > 0 then
					standing += 1
					t.isTrue(entry.event.width > 0, "a pillar has a size")
				end
				local queue = told[key]
				local at = if queue then table.remove(queue, 1) else nil
				if not at or entry.at - at < rime.icefall.warn - 1e-3 then
					early += 1
				end
			end
		end
		local f = rime.icefall
		t.equal(fell, f.line + f.ring + f.chase, "every icicle falls")
		t.equal(early, 0, "no icicle without its full warning")
		t.equal(standing, f.ring, "the ring's stay standing, the others shatter")
		t.isTrue(openWhileFalling, "his heart is open while they fall")
		t.isFalse(openOtherwise, "and only then")
	end)

	t.test("the ring of pillars leaves gaps a player walks through", function()
		local f = rime.icefall
		t.isTrue(f.open > 1 and f.open <= 2, "an open heart is a bonus, not a one-shot")
		t.isTrue(f.pillar > 0, "they stand a while")
		-- neighbours on the ring are a chord apart; the gap is what is left
		local chord = 2 * f.ringRadius * math.sin(math.pi / f.ring)
		t.isTrue(chord - f.pillarSize >= 3, `a {chord - f.pillarSize}-stud gap is a wall`)
		-- and the ring is round the player, not on top of them
		t.isTrue(f.ringRadius > f.radius, "the ring's icicles miss whoever stays in its middle")
	end)

	t.test("the icefall's chasing icicles land where the player stands", function()
		local f = rime.icefall
		local icicles = RimeMoves.planIcefall(f, 0, Vector3.new(3, 0, 4), Vector3.xAxis)
		local chasing, staying = 0, 0
		for _, icicle in icicles do
			if icicle.at == nil then
				chasing += 1
				t.isFalse(icicle.stays, "a chasing icicle shatters")
			end
			if icicle.stays then
				staying += 1
			end
		end
		t.equal(chasing, f.chase)
		t.equal(staying, f.ring)
		t.equal(#icicles, f.line + f.ring + f.chase)
	end)
end
