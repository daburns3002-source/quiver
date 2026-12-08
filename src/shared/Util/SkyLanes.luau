--!strict
--[[
	Clear air round a room's scenery, for things that move through its sky
	(`Fx/SkyDrift`: the Windswept Cliffs' drifting clouds and wind streaks).
	Until 2026-12-07 they blew straight across: nine clouds in ten passed
	through the slate of a spire or the plateau's own cliff, and a third of
	the streaks through a spire (owner, on a phone: "there is still major
	clipping on the arena and outer arena"; pieces stuck in each other, and
	sliding through each other).

	The scenery is its config's pieces as boxes (`Config/WindsweptForest`:
	size and offset; a cluster of columns is one box, so the air is judged a
	little tighter than it is). Pure, so `tests/SkyLanes.spec` can hold that
	nothing moving meets one.
]]

local SkyLanes = {}

export type Box = { min: Vector3, max: Vector3 }
export type Piece = { size: Vector3, offset: Vector3 }
export type Run = { from: number, to: number }

function SkyLanes.boxes(pieces: { Piece }): { Box }
	local out: { Box } = table.create(#pieces)
	for _, piece in pieces do
		table.insert(out, {
			min = piece.offset - piece.size / 2,
			max = piece.offset + piece.size / 2,
		})
	end
	return out
end

--[[ The room itself, floor to wall top and down through the plateau: air
     under it is air nobody sees. ]]
function SkyLanes.room(size: Vector3, wallThickness: number, wallHeight: number): Box
	local half = Vector3.new(size.X / 2 + wallThickness, 0, size.Z / 2 + wallThickness)
	return {
		min = Vector3.new(-half.X, -1000, -half.Z),
		max = Vector3.new(half.X, wallHeight, half.Z),
	}
end

--[[ Whether the box from `min` to `max` meets none of `boxes`. Touching
     counts as clear. ]]
function SkyLanes.clear(boxes: { Box }, min: Vector3, max: Vector3): boolean
	for _, box in boxes do
		if
			box.min.X < max.X
			and box.max.X > min.X
			and box.min.Y < max.Y
			and box.max.Y > min.Y
			and box.min.Z < max.Z
			and box.max.Z > min.Z
		then
			return false
		end
	end
	return true
end

--[[ The stretches of X between `from` and `to` in which a slab `min.Y` to
     `max.Y` high and `min.Z` to `max.Z` deep meets none of `boxes` (the X
     of `min` and `max` is not read), west to east. ]]
function SkyLanes.runs(
	boxes: { Box },
	from: number,
	to: number,
	min: Vector3,
	max: Vector3
): { Run }
	local blocked: { Run } = {}
	for _, box in boxes do
		if
			box.min.Y < max.Y
			and box.max.Y > min.Y
			and box.min.Z < max.Z
			and box.max.Z > min.Z
			and box.max.X > from
			and box.min.X < to
		then
			table.insert(blocked, { from = box.min.X, to = box.max.X })
		end
	end
	table.sort(blocked, function(a, b)
		return a.from < b.from
	end)
	local out: { Run } = {}
	local at = from
	for _, block in blocked do
		if block.from > at then
			table.insert(out, { from = at, to = block.from })
		end
		at = math.max(at, block.to)
	end
	if at < to then
		table.insert(out, { from = at, to = to })
	end
	return out
end

--[[ `runs`, each drawn in by `inset` at both ends, and only those still
     `least` long: where something `inset * 2` long can travel `least`. ]]
function SkyLanes.travel(
	boxes: { Box },
	from: number,
	to: number,
	min: Vector3,
	max: Vector3,
	inset: number,
	least: number
): { Run }
	local out: { Run } = {}
	for _, run in SkyLanes.runs(boxes, from, to, min, max) do
		local a, b = run.from + inset, run.to - inset
		if b - a >= least then
			table.insert(out, { from = a, to = b })
		end
	end
	return out
end

--[[ Everything the sky's life must miss: the scenery's pieces and the room. ]]
function SkyLanes.scenery(
	pieces: { Piece },
	arena: { size: Vector3, wallThickness: number, wallHeight: number }
): { Box }
	local out = SkyLanes.boxes(pieces)
	table.insert(out, SkyLanes.room(arena.size, arena.wallThickness, arena.wallHeight))
	return out
end

--[[ A drift cloud `size` wide, round its centre: how deep it is (north to
     south), how far its blue-grey underside hangs and how high its heap of
     blocks can stand. `Fx/SkyDrift` builds it to these. ]]
SkyLanes.cloudDepth = 0.6
SkyLanes.cloudUnder = 1.4
SkyLanes.cloudOver = 2.6

--[[ The box of a cloud `size` wide centred on `at`. ]]
function SkyLanes.cloudBox(size: number, at: Vector3): (Vector3, Vector3)
	local depth = size * SkyLanes.cloudDepth
	return at - Vector3.new(size / 2, SkyLanes.cloudUnder, depth / 2),
		at + Vector3.new(size / 2, SkyLanes.cloudOver, depth / 2)
end

--[[ A `Balance.Ambience` entry's drift numbers: how wide the sky is,
     how much air a cloud keeps to its sides, how far it must be able to
     travel to be worth drawing. ]]
export type Drift = { driftSpan: { number }, driftGap: number, driftRun: number }

--[[ Where the centre of a cloud `size` wide at height `y` and depth `z` can
     travel downwind (along X) meeting nothing, with `driftGap` to spare. ]]
function SkyLanes.cloudRuns(boxes: { Box }, c: Drift, size: number, y: number, z: number): { Run }
	local min, max = SkyLanes.cloudBox(size, Vector3.new(0, y, z))
	local gap = Vector3.new(0, 0, c.driftGap)
	return SkyLanes.travel(
		boxes,
		-c.driftSpan[1],
		c.driftSpan[1],
		min - gap,
		max + gap,
		size / 2 + c.driftGap,
		c.driftRun
	)
end

--[[ A wind streak's whole run, from its tail's first place to its head's
     last: two lines `length` long, the second 0.6 up and across and 1.2
     behind, bobbing a quarter stud (`Fx/SkyDrift`). ]]
function SkyLanes.streakBox(from: Vector3, length: number, travel: number): (Vector3, Vector3)
	return from + Vector3.new(-1.2, -0.35, -0.2), from + Vector3.new(travel + length, 0.95, 0.8)
end

return SkyLanes
