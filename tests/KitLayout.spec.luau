--!strict
--[[
	Rooms built from an arena kit (`Shared/Util/KitLayout`, the owner's
	blocky Mossy Glade). For every room that asks for a kit: every cover box
	is drawn by a piece; the path and the plants never stand in cover, on
	the start or in the gate; and the walls leave the gate's gap open. What
	stops movement and arrows is still the room's invisible boxes, so what
	is drawn must sit on them and nowhere else.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaModels = require(ReplicatedStorage.Shared.Config.ArenaModels)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local KitLayout = require(ReplicatedStorage.Shared.Util.KitLayout)
local TestRunner = require(script.Parent.TestRunner)

type Room = { name: string, arena: string?, obstacles: { KitLayout.Obstacle } }

local function kitRooms(): { { room: Room, model: ArenaModels.ArenaModel } }
	local out = {}
	for _, room in (Balance.Rooms :: any) :: { Room } do
		local model = if room.arena then (ArenaModels :: any)[room.arena] else nil
		if model and model.kit then
			table.insert(out, { room = room, model = model })
		end
	end
	return out
end

local function layoutFor(
	room: Room,
	model: ArenaModels.ArenaModel
): (KitLayout.Layout, KitLayout.Room)
	local config = Balance.Arena
	local shape: KitLayout.Room = {
		size = config.size,
		wallThickness = config.wallThickness,
		spawn = config.spawnPosition,
		gateWidth = Balance.Run.gate.width + Balance.Run.gate.pillarWidth * 2,
	}
	return KitLayout.build(
		model.kit :: string,
		shape,
		room.obstacles,
		model.lowCover or "Thicket",
		KitLayout.roomSeed(room.arena :: string, room.obstacles)
	),
		shape
end

return function(t: TestRunner.Helper)
	t.test("some rooms are built from a kit", function()
		t.isTrue(#kitRooms() > 0, "no room asks for a kit")
	end)

	t.test("every cover box is drawn", function()
		for _, entry in kitRooms() do
			local layout = layoutFor(entry.room, entry.model)
			for _, box in entry.room.obstacles do
				local drawn = false
				for _, p in layout.pieces do
					if
						p.cover
						and math.abs(p.base.X - box.offset.X) <= box.size.X / 2
						and math.abs(p.base.Z - box.offset.Y) <= box.size.Z / 2
					then
						drawn = true
					end
				end
				for _, patch in layout.patches do
					if
						patch.kind == "Water"
						and math.abs(patch.centre.X - box.offset.X) < 0.01
						and math.abs(patch.centre.Z - box.offset.Y) < 0.01
					then
						drawn = true
					end
				end
				t.isTrue(drawn, `{entry.room.name}: a cover box at {box.offset} is not drawn`)
			end
		end
	end)

	t.test("path and plants keep out of cover, the start and the gate", function()
		for _, entry in kitRooms() do
			local layout, shape = layoutFor(entry.room, entry.model)
			local hz = shape.size.Z / 2
			for _, p in layout.pieces do
				--[[ Cover, the walls and what is part of them (a house, a
				     lantern, a door), and what is laid flat on the floor to be
				     walked over (a causeway, a bridge) may stand anywhere. ]]
				if
					p.cover
					or p.wall
					or p.floor
					or p.piece == "WallBlock"
					or p.piece == "CornerPillar"
				then
					continue
				end
				for _, box in entry.room.obstacles do
					local inside = math.abs(p.base.X - box.offset.X) < box.size.X / 2
						and math.abs(p.base.Z - box.offset.Y) < box.size.Z / 2
					t.isTrue(not inside, `{entry.room.name}: a {p.piece} stands in cover`)
				end
				local start = Vector3.new(shape.spawn.X, 0, shape.spawn.Z)
				t.isTrue(
					(p.base - start).Magnitude >= 2,
					`{entry.room.name}: a {p.piece} stands on the start`
				)
				local inGate = p.base.Z < -hz + 2 and math.abs(p.base.X) < shape.gateWidth / 2
				t.isTrue(not inGate, `{entry.room.name}: a {p.piece} stands in the gate`)
			end
		end
	end)

	t.test("the walls leave the gate's gap open", function()
		for _, entry in kitRooms() do
			local layout, shape = layoutFor(entry.room, entry.model)
			local hz = shape.size.Z / 2
			for _, p in layout.pieces do
				if p.piece == "WallBlock" and p.base.Z < -hz then
					local reach = p.size.X / 2
					t.isTrue(
						math.abs(p.base.X) - reach >= shape.gateWidth / 2 - 1e-6,
						`{entry.room.name}: a wall block stands in the gate`
					)
				end
			end
		end
	end)

	--[[ Two stones of one height sharing a strip of floor flicker, and one
	     in a bridge's gap stands inside its deck: the Windswept Cliffs'
	     slate tiles did both in every room (61 pairs and two bridges;
	     owner, 2026-12-07, on a phone: "there is still major clipping on
	     the arena"). ]]
	t.test("no path stone lies over the next or under a bridge", function()
		local seen = 0
		--[[ A turned piece's reach across and along the path. ]]
		local function reach(p: KitLayout.Placement): (number, number)
			local c, s = math.abs(math.cos(p.yaw)), math.abs(math.sin(p.yaw))
			return (p.size.X * c + p.size.Z * s) / 2, (p.size.X * s + p.size.Z * c) / 2
		end
		local function apart(a: KitLayout.Placement, b: KitLayout.Placement): boolean
			local ax, az = reach(a)
			local bx, bz = reach(b)
			return math.abs(a.base.X - b.base.X) >= ax + bx - 1e-6
				or math.abs(a.base.Z - b.base.Z) >= az + bz - 1e-6
		end
		for _, entry in kitRooms() do
			local layout = layoutFor(entry.room, entry.model)
			local stones: { KitLayout.Placement } = {}
			local bridges: { KitLayout.Placement } = {}
			for _, p in layout.pieces do
				if p.piece == "SteppingStone" then
					table.insert(stones, p)
				elseif p.piece == "Bridge" then
					table.insert(bridges, p)
				end
			end
			for i, stone in stones do
				seen += 1
				for j = i + 1, #stones do
					t.isTrue(apart(stone, stones[j]), `{entry.room.name}: two path stones overlap`)
				end
				for _, bridge in bridges do
					t.isTrue(apart(stone, bridge), `{entry.room.name}: a path stone under a bridge`)
				end
			end
		end
		t.isTrue(seen > 0, "no room has path stones")
	end)
end
