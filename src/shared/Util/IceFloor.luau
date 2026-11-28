--!strict
--[[
	Frostpeak Pass's ice (docs/FROSTPEAK-PASS.md, "The ice"): where the
	floor is ice, and how a body moves on it. Pure: no instances, no clock.

	Ice is either part of the room (`Balance.RoomConfig.ice`, rectangles
	the server stamps on the arena as its `Ice` attribute) or a patch a
	stomp leaves for a few seconds (`Arena/IcePatches`). On it a player's
	velocity moves toward what they ask for at `Balance.Ice.grip` studs a
	second each second, in place of at once (`glide`): letting go carries
	them on, and turning swings wide (`Input/IceSlide`).
]]

local IceFloor = {}

--[[ A rectangle of ice, on the room's floor: its centre (X, Z) and its
     size across and deep. ]]
export type Rect = { offset: Vector2, size: Vector2 }
--[[ A round patch that melts at `untilTime`. ]]
export type Patch = { at: Vector2, radius: number, untilTime: number }

--[[ The rectangles as the text the arena carries: "x,z,w,d;x,z,w,d". ]]
function IceFloor.encode(rects: { Rect }): string
	local parts = table.create(#rects)
	for index, rect in rects do
		parts[index] =
			string.format("%g,%g,%g,%g", rect.offset.X, rect.offset.Y, rect.size.X, rect.size.Y)
	end
	return table.concat(parts, ";")
end

--[[ And back. Anything that is not four numbers is skipped, so a stale or
     mangled attribute is no ice rather than an error every frame. ]]
function IceFloor.decode(text: string?): { Rect }
	local rects: { Rect } = {}
	if not text or text == "" then
		return rects
	end
	for _, piece in string.split(text, ";") do
		local numbers = string.split(piece, ",")
		local x, z = tonumber(numbers[1]), tonumber(numbers[2])
		local w, d = tonumber(numbers[3]), tonumber(numbers[4])
		if x and z and w and d and w > 0 and d > 0 then
			table.insert(rects, { offset = Vector2.new(x, z), size = Vector2.new(w, d) })
		end
	end
	return rects
end

function IceFloor.inRects(point: Vector2, rects: { Rect }): boolean
	for _, rect in rects do
		if
			math.abs(point.X - rect.offset.X) <= rect.size.X / 2
			and math.abs(point.Y - rect.offset.Y) <= rect.size.Y / 2
		then
			return true
		end
	end
	return false
end

function IceFloor.inPatches(point: Vector2, patches: { Patch }, now: number): boolean
	for _, patch in patches do
		if now < patch.untilTime and (point - patch.at).Magnitude <= patch.radius then
			return true
		end
	end
	return false
end

--[[ Whether the floor at `point` is ice at `now`. ]]
function IceFloor.on(point: Vector2, rects: { Rect }, patches: { Patch }, now: number): boolean
	return IceFloor.inRects(point, rects) or IceFloor.inPatches(point, patches, now)
end

--[[ Drops the patches that have melted. ]]
function IceFloor.prune(patches: { Patch }, now: number)
	for index = #patches, 1, -1 do
		if now >= patches[index].untilTime then
			table.remove(patches, index)
		end
	end
end

--[[ A body's flat velocity one step later on ice: moved toward `wish`
     (what its feet ask for) by at most `grip * deltaTime`. With `wish`
     zero this is the slide after letting go. ]]
function IceFloor.glide(velocity: Vector3, wish: Vector3, grip: number, deltaTime: number): Vector3
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local toward = Vector3.new(wish.X, 0, wish.Z) - flat
	local most = grip * deltaTime
	if toward.Magnitude <= most then
		return flat + toward
	end
	return flat + toward.Unit * most
end

--[[ Studs a body at `speed` slides on after letting go: v² / 2g. ]]
function IceFloor.slide(speed: number, grip: number): number
	return speed * speed / (2 * grip)
end

return IceFloor
