--!strict
--[[
	Where each pet follows its owner: in rows behind them, each pet clear of
	the owner and of the pets beside it by its own size.

	Every pet used to follow at one place, 2.5 studs behind for a lone pet
	and 2.8 apart in a row, whatever its size. A pet is scaled to its height,
	not its length, so the long ones walked inside their owner: the Glade
	Fox, 3.3 studs long, had its head and ears in the player's legs whenever
	they moved, and two wide pets stood in each other (owner, 2026-12-05:
	"fix the clipping on everything", then "it happens when i move"; seen
	in a close recording of the fox at heel).

	A small pet stands exactly where it did (the owner asked for pets close,
	2026-11-13). A longer one stands back by what its own front needs, a
	wider one takes a wider place in the row, and a second row starts behind
	the longest back of the first.

	Places are in the owner's own frame: x to their right, z behind them.
	Pure, so `tests/PetRows.spec` holds it. `Fx/PetPreview` reads each pet's
	size off its scaled model.
]]

local PetRows = {}

--[[ A pet's size about the point it is placed by: how far its front and
     its back reach from there, and how wide it is. ]]
export type Size = { front: number, back: number, wide: number }

--[[ Pets to a row, where a small pet's middle walks behind its owner and
     between rows, and how far apart small pets walk side by side: the
     places before sizes counted. ]]
PetRows.perRow = 4
PetRows.behind = 2.5
PetRows.spacing = 2.8
--[[ Studs kept between the owner's middle and the nearest pet's front (an
     avatar is about a stud deep, and its trail wraps round it), and
     between one pet and the next. ]]
PetRows.clear = 1.3
PetRows.gap = 0.4

--[[ Each pet's place, in the order given. ]]
function PetRows.places(sizes: { Size }): { Vector3 }
	local out: { Vector3 } = table.create(#sizes)
	-- how near the owner this row's fronts may come
	local near = PetRows.clear
	local row = 0
	for first = 1, #sizes, PetRows.perRow do
		local last = math.min(first + PetRows.perRow - 1, #sizes)
		local line = PetRows.behind + row * PetRows.spacing
		local total = 0
		for i = first, last do
			total += math.max(PetRows.spacing, sizes[i].wide + PetRows.gap)
		end
		local x = -total / 2
		local reach = near
		for i = first, last do
			local size = sizes[i]
			local slot = math.max(PetRows.spacing, size.wide + PetRows.gap)
			local z = math.max(line, near + size.front)
			out[i] = Vector3.new(x + slot / 2, 0, z)
			x += slot
			reach = math.max(reach, z + size.back)
		end
		near = reach + PetRows.gap
		row += 1
	end
	return out
end

return table.freeze(PetRows)
