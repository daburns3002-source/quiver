--!strict
--[[
	Special rooms (`Config/SpecialRooms`, `Util/SpecialRoomRules`; owner,
	2026-12-05: the treasure vault, the fortune wheel and the cursed altar,
	in every Mossy Glade level).

	Every Mossy Glade level gets one, in place of a plain fight that is
	neither its warm-up nor its boss's; nothing else does yet. The wheel
	stops with the slice it rolled under its pointer, and rolls about as
	often as its weights say.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local SpecialRoomRules = require(ReplicatedStorage.Shared.Util.SpecialRoomRules)
local SpecialRooms = require(ReplicatedStorage.Shared.Config.SpecialRooms)
local TestRunner = require(script.Parent.TestRunner)
local Waves = require(ServerScriptService.Server.Run.Waves)

--[[ What `Run/RoomController` hands `plan`: a stage's length and which of
     its places are plain fights. ]]
local function shape(stage: Balance.StageConfig): (number, (number) -> boolean)
	if stage.mode == "Waves" then
		local total = stage.waves or 1
		return total,
			function(at: number): boolean
				return Waves.kindIn(stage, at, total) == "Fight"
			end
	end
	local rooms = stage.rooms or {}
	return #rooms,
		function(at: number): boolean
			local room = Balance.Rooms[rooms[at]]
			if not room or room.encounter ~= nil then
				return false
			end
			for _, config in room.roster do
				if config.boss ~= nil then
					return false
				end
			end
			return true
		end
end

local function glade(): { Balance.StageConfig }
	local out: { Balance.StageConfig } = {}
	for _, stage in Balance.Stages do
		if stage.area == "MossyGlade" and stage.level ~= nil then
			table.insert(out, stage)
		end
	end
	return out
end

return function(t: TestRunner.Helper)
	t.test("all five Mossy Glade levels are found", function()
		t.equal(#glade(), 5)
	end)

	t.test("every Mossy Glade level has a special room, in a plain fight", function()
		local random = Random.new(7)
		for _, stage in glade() do
			local total, isFight = shape(stage)
			for _ = 1, 20 do
				local plan = SpecialRoomRules.plan(stage, total, isFight, random)
				t.notNil(plan, `{stage.name} has none`)
				if plan then
					t.isTrue(isFight(plan.at), `{stage.name}: {plan.at} is not a plain fight`)
					t.isTrue(plan.at >= SpecialRooms.earliest, `{stage.name}: too early`)
					t.isTrue(plan.at <= total - SpecialRooms.lastFromEnd, `{stage.name}: too late`)
					t.notNil(table.find(SpecialRooms.kinds, plan.kind), plan.kind)
				end
			end
		end
	end)

	t.test("no other area, the tutorial or Endless has one", function()
		local random = Random.new(3)
		for _, stage in Balance.Stages do
			if stage.area ~= "MossyGlade" or stage.level == nil then
				local total, isFight = shape(stage)
				t.isNil(SpecialRoomRules.plan(stage, total, isFight, random), stage.name)
				t.equal(SpecialRoomRules.chance(stage), 0, stage.name)
			end
		end
	end)

	t.test("the cursed altar stands ten seconds, and goes sooner once used", function()
		t.equal(SpecialRooms.altar.seconds, 10)
		t.isTrue(SpecialRooms.doneWait < SpecialRooms.altar.seconds)
	end)

	t.test("all three kinds turn up", function()
		local random = Random.new(11)
		local stage = glade()[3]
		local total, isFight = shape(stage)
		local seen: { [string]: boolean } = {}
		for _ = 1, 60 do
			local plan = SpecialRoomRules.plan(stage, total, isFight, random)
			if plan then
				seen[plan.kind] = true
			end
		end
		for _, kind in SpecialRooms.kinds do
			t.isTrue(seen[kind] == true, `no {kind} in 60 runs`)
		end
	end)

	t.test("Studio's forced kind and place are kept when legal", function()
		local random = Random.new(5)
		local stage = glade()[1]
		local total, isFight = shape(stage)
		local slots = SpecialRoomRules.slots(total, isFight)
		local plan = SpecialRoomRules.plan(stage, total, isFight, random, "Wheel", slots[1])
		t.notNil(plan)
		if plan then
			t.equal(plan.kind, "Wheel")
			t.equal(plan.at, slots[1])
		end
		-- the boss's room is no slot, so a place forced there is not taken
		local moved = SpecialRoomRules.plan(stage, total, isFight, random, "Altar", total)
		t.isTrue(moved ~= nil and moved.at ~= total, "forced into the boss's room")
	end)

	t.test("the wheel stops with the slice it rolled under the pointer", function()
		local wheel = SpecialRooms.wheel
		local count = #wheel.slices
		local current = 0
		for index = 1, count do
			for _ = 1, 2 do
				local target = SpecialRoomRules.spinTo(index, count, wheel.turns, current)
				t.isTrue(
					target - current >= wheel.turns * 2 * math.pi - 1e-6,
					"it turns at least its whole turns"
				)
				-- the slice's middle, turned with the disc as `SpecialRoomProp.spin` does
				local middle = SpecialRoomRules.middleOf(index, count)
				local point = Vector3.new(-math.sin(middle), math.cos(middle), 0) * 2
				t.equal(
					SpecialRoomRules.sliceAt(point.X, point.Y, count),
					index,
					"middle of its slice"
				)
				local turned = CFrame.Angles(0, 0, target):PointToWorldSpace(point)
				local off = SpecialRoomRules.angleOf(turned.X, turned.Y)
				off = math.min(off, 2 * math.pi - off)
				t.near(off, 0, 1e-4, `slice {index} stops {math.deg(off)} degrees off the top`)
				current = target
			end
		end
	end)

	t.test("the wheel rolls about as often as its weights say", function()
		local random = Random.new(42)
		local weights = SpecialRooms.wheel.weights
		local sum = 0
		for _, weight in weights do
			sum += weight
		end
		local counts: { [string]: number } = {}
		local rolls = 4000
		for _ = 1, rolls do
			local slice = SpecialRoomRules.roll(random)
			counts[slice] = (counts[slice] or 0) + 1
		end
		for slice, weight in weights do
			t.near((counts[slice] or 0) / rolls, weight / sum, 0.03, slice)
			t.notNil(SpecialRoomRules.sliceFor(slice, random), `{slice} is on the wheel`)
		end
	end)

	t.test("the vault's guard is the toughest of its roster that is no boss", function()
		local weak = { health = 10 } :: any
		local strong = { health = 30 } :: any
		local boss = { health = 500, boss = {} } :: any
		t.equal(SpecialRoomRules.guard({ weak, boss, strong }), strong)
		t.isNil(SpecialRoomRules.guard({ boss }))
	end)

	t.test("every area that has them is paid", function()
		for area, chance in SpecialRooms.chance do
			if chance > 0 then
				t.notNil(SpecialRooms.pay[area], area)
			end
		end
	end)
end
