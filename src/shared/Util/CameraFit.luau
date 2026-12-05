--!strict
--[[
	How far the top-down camera sits from its focus, solved for a screen.

	Pure maths, out of `TopDownCamera` so a test can pin it: Studio cannot
	pretend to be a phone, and the question "does a phone see the arena up
	close" is one the gates would otherwise wave through.

	The distance is whatever makes `fitWidth` studs of ground span the screen
	side to side, from the screen's own aspect, so every phone shows the
	room's full width. On a landscape screen that would zoom right in, so it
	never shows less depth than `minVisibleDepth`. A phone has its own pair
	of numbers (`Balance.Camera.phone`): the desktop's framing shrinks the
	whole 58-stud room onto a six-inch screen.

	**A camera kept back, through a longer lens** (`lens`, owner 2026-12-05:
	"the outer arenas and inner arena models are clipping when the camera
	follows the player", on a phone, pieces sliding through each other). The
	top of anything tall is drawn away from the point under the camera, by
	its height over the camera's height above it. So as the camera travels
	the room, a tree's crown slides against the ground: by the camera's
	travel times `height / (camera height - height)` (`slide`). A phone held
	sideways framed the room from 41 studs, 38 studs up: a 15-stud tree's
	crown slid 26 studs over the walls in one walk up the room, and anything
	taller than the camera towered over it. Where a framing would bring the
	camera nearer than `minDistance`, the camera stays that far back and the
	lens narrows until the same floor fills the screen: the picture is framed
	as before, flatter, and tall things slide a fraction as far.
]]

local CameraFit = {}

export type Framing = {
	pitch: number,
	fieldOfView: number,
	fitWidth: number,
	minVisibleDepth: number,
	--[[ For `lens`: the least the camera sits from its focus, and the
	     narrowest the lens may go to keep it there. Nil: the lens is
	     `fieldOfView` and the camera as near as the framing puts it. ]]
	minDistance: number?,
	minFieldOfView: number?,
}

--[[ A phone, not a tablet or a computer: a touch screen with a short side
     under this many points. Roblox reports phone screens around 390 tall in
     landscape and tablets from about 768. ]]
CameraFit.PHONE_SHORT_SIDE = 600

function CameraFit.isPhone(viewport: Vector2, touch: boolean): boolean
	return touch and math.min(viewport.X, viewport.Y) < CameraFit.PHONE_SHORT_SIDE
end

--[[ The camera's offset from its focus, for `framing` on a `viewport`. ]]
function CameraFit.offset(viewport: Vector2, framing: Framing): Vector3
	local aspect = if viewport.Y > 0 then viewport.X / viewport.Y else 9 / 16

	local halfVertical = math.rad(framing.fieldOfView) / 2
	local tanHalfHorizontal = math.tan(halfVertical) * aspect

	local toFitWidth = (framing.fitWidth / 2) / tanHalfHorizontal
	local toFitDepth = (framing.minVisibleDepth / 2) / math.tan(halfVertical)
	local distance = math.max(toFitWidth, toFitDepth)

	local pitch = math.rad(framing.pitch)
	return Vector3.new(0, math.sin(pitch), math.cos(pitch)) * distance
end

--[[ The lens (degrees tall) and the camera's offset from its focus for
     `framing` on a `viewport`: `framing.fieldOfView` and `offset`, unless
     that would put the camera nearer than `framing.minDistance`. Then the
     camera sits at that distance and the lens is the one that shows the
     same floor from there, never narrower than `framing.minFieldOfView`. ]]
function CameraFit.lens(viewport: Vector2, framing: Framing): (number, Vector3)
	local offset = CameraFit.offset(viewport, framing)
	local least = framing.minDistance
	local distance = offset.Magnitude
	if not least or distance >= least or distance <= 0 then
		return framing.fieldOfView, offset
	end
	-- the floor a lens shows is its distance times the tangent of its half angle
	local tanHalf = math.tan(math.rad(framing.fieldOfView) / 2) * distance / least
	local narrowed = math.max(math.deg(2 * math.atan(tanHalf)), framing.minFieldOfView or 1)
	local reach = distance
		* math.tan(math.rad(framing.fieldOfView) / 2)
		/ math.tan(math.rad(narrowed) / 2)
	return narrowed, offset.Unit * reach
end

--[[ How far the top of something `height` studs tall slides against the
     floor it stands on while a camera `cameraHeight` studs up travels
     `travel` studs along the room. Infinite for something as tall as the
     camera is high: it is beside or over the lens. ]]
function CameraFit.slide(travel: number, height: number, cameraHeight: number): number
	if cameraHeight <= height then
		return math.huge
	end
	return travel * height / (cameraHeight - height)
end

--[[ The focus, along the room (Z), that puts a floor point at `z` on screen
     row `row` of a screen `height` points tall, for a camera `offset` from
     its focus with a lens `fieldOfView` degrees tall. A row further down
     the screen takes a focus further up the room (smaller Z). ]]
function CameraFit.focusPutting(
	z: number,
	row: number,
	height: number,
	offset: Vector3,
	fieldOfView: number
): number
	local pitch = math.atan2(offset.Y, offset.Z)
	local tanHalf = math.tan(math.rad(fieldOfView) / 2)
	local below = pitch + math.atan((2 * row / height - 1) * tanHalf)
	return z - (offset.Z - offset.Y / math.tan(below))
end

--[[ What a card above or below the room asks of the camera, in screen rows
     (`UI/TutorialPrompts`, on a phone held upright): the end of the room it
     stands past (`Above` the far wall, `Below` the near one), the row that
     wall must stand at or beyond, and the rows the player stays between. ]]
export type Clear = {
	side: "Above" | "Below",
	wallRow: number,
	playerTop: number,
	playerBottom: number,
}

--[[ `focus` moved along the room just far enough to keep `clear`: the end
     wall at `wallZ` past its row, so the floor stays off the card, and the
     player, at `playerZ`, between their rows. Where both cannot be had the
     player wins. ]]
function CameraFit.clearFocus(
	focus: number,
	clear: Clear,
	wallZ: number,
	playerZ: number,
	height: number,
	offset: Vector3,
	fieldOfView: number
): number
	local wall = CameraFit.focusPutting(wallZ, clear.wallRow, height, offset, fieldOfView)
	local moved = if clear.side == "Below" then math.max(focus, wall) else math.min(focus, wall)
	local lowest = CameraFit.focusPutting(playerZ, clear.playerBottom, height, offset, fieldOfView)
	local highest = CameraFit.focusPutting(playerZ, clear.playerTop, height, offset, fieldOfView)
	if lowest <= highest then
		moved = math.clamp(moved, lowest, highest)
	end
	return moved
end

return CameraFit
