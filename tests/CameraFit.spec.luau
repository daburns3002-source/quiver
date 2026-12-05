--!strict
--[[
	The camera's framing per screen, pinned because Studio cannot pretend to
	be a phone: a phone sees the arena closer than a desktop does, and a
	phone held upright still sees the whole floor's width.

	And the lens (owner, 2026-12-05: "the outer arenas and inner arena models
	are clipping when the camera follows the player", on a phone): a touch
	screen's camera is kept back and its lens narrowed, so the same floor is
	on screen and the trees outside slide a fraction as far over the walls
	as the camera travels the room.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local CameraFit = require(ReplicatedStorage.Shared.Util.CameraFit)
local TestRunner = require(script.Parent.TestRunner)

local DESKTOP = Vector2.new(1920, 1080)
local PHONE_LANDSCAPE = Vector2.new(844, 390)
local PHONE_PORTRAIT = Vector2.new(390, 844)
local TABLET = Vector2.new(1024, 768)

local function framing(phone: boolean): CameraFit.Framing
	local c = Balance.Camera
	return {
		pitch = c.pitch,
		fieldOfView = c.fieldOfView,
		fitWidth = if phone then c.phone.fitWidth else c.fitWidth,
		minVisibleDepth = if phone then c.phone.minVisibleDepth else c.minVisibleDepth,
	}
end

--[[ The same framing on a touch screen: kept back, through a longer lens. ]]
local function touch(phone: boolean): CameraFit.Framing
	local f = framing(phone)
	f.minDistance = Balance.Camera.touch.minDistance
	f.minFieldOfView = Balance.Camera.touch.minFieldOfView
	return f
end

--[[ Studs of floor across and down the screen at the focus, through a lens
     `fieldOfView` degrees tall from `distance` studs. ]]
local function shown(viewport: Vector2, fieldOfView: number, distance: number): (number, number)
	local tall = 2 * distance * math.tan(math.rad(fieldOfView) / 2)
	return tall * viewport.X / viewport.Y, tall
end

--[[ How far the camera travels along the room on a screen, as
     `TopDownCamera` bounds it: between the ends where its view meets the
     walls, or `longViewFollow` either way where the view is longer than
     the room. ]]
local function travel(fieldOfView: number, offset: Vector3): number
	local c = Balance.Camera
	local pitch = math.atan2(offset.Y, offset.Z)
	local half = math.rad(fieldOfView) / 2
	local near = offset.Z - offset.Y / math.tan(pitch + half)
	local far = offset.Z - offset.Y / math.tan(pitch - half)
	local length = Balance.Arena.size.Z / 2
	local lowest = -(length + c.gateMargin) - far
	local highest = length + c.wallMargin - near
	if lowest > highest then
		return 2 * c.longViewFollow
	end
	return highest - lowest + c.gateHud
end

--[[ A tree outside the room: the tallest the first areas' outer wood stands. ]]
local TREE = 15

--[[ Studs of floor across the screen at the focus, for a camera `offset`. ]]
local function groundWidth(viewport: Vector2, offset: Vector3): number
	local half = math.rad(Balance.Camera.fieldOfView) / 2
	return 2 * offset.Magnitude * math.tan(half) * viewport.X / viewport.Y
end

return function(t: TestRunner.Helper)
	t.test("a phone is told apart from a tablet and a computer", function()
		t.isTrue(CameraFit.isPhone(PHONE_LANDSCAPE, true))
		t.isTrue(CameraFit.isPhone(PHONE_PORTRAIT, true))
		t.isFalse(CameraFit.isPhone(TABLET, true), "a tablet is framed like a phone")
		t.isFalse(
			CameraFit.isPhone(PHONE_LANDSCAPE, false),
			"a small mouse window is framed like a phone"
		)
		t.isFalse(CameraFit.isPhone(DESKTOP, false))
	end)

	t.test("a phone sees the arena closer than the desktop framing would show it", function()
		for _, viewport in { PHONE_LANDSCAPE, PHONE_PORTRAIT } do
			local phone = CameraFit.offset(viewport, framing(true)).Magnitude
			local desktop = CameraFit.offset(viewport, framing(false)).Magnitude
			t.isTrue(phone < desktop * 0.9, "the phone framing is not meaningfully closer")
		end
	end)

	t.test("a phone held upright still sees the floor's full width", function()
		local offset = CameraFit.offset(PHONE_PORTRAIT, framing(true))
		t.isTrue(
			groundWidth(PHONE_PORTRAIT, offset) >= Balance.Arena.size.X,
			"the walls are off screen"
		)
	end)

	t.test("a phone held sideways sees the floor's full width too", function()
		local offset = CameraFit.offset(PHONE_LANDSCAPE, framing(true))
		t.isTrue(
			groundWidth(PHONE_LANDSCAPE, offset) >= Balance.Arena.size.X,
			"the walls are off screen"
		)
	end)

	t.test("a computer's camera is as it was; one already far enough keeps its lens", function()
		local lens, offset = CameraFit.lens(DESKTOP, framing(false))
		t.equal(lens, Balance.Camera.fieldOfView)
		t.equal(offset, CameraFit.offset(DESKTOP, framing(false)))
		local far = touch(true)
		far.minDistance = 20
		local same, at = CameraFit.lens(PHONE_PORTRAIT, far)
		t.equal(same, Balance.Camera.fieldOfView)
		t.equal(at, CameraFit.offset(PHONE_PORTRAIT, far))
	end)

	t.test("a touch screen's camera is kept back, at the same pitch", function()
		local least = Balance.Camera.touch.minDistance
		for _, case in
			{
				{ PHONE_LANDSCAPE, true },
				{ PHONE_PORTRAIT, true },
				{ TABLET, false },
				{ Vector2.new(768, 1024), false },
			} :: { { any } }
		do
			local viewport, phone = case[1], case[2]
			local lens, offset = CameraFit.lens(viewport, touch(phone))
			local before = CameraFit.offset(viewport, framing(phone))
			t.isTrue(
				offset.Magnitude >= least - 1e-3,
				`{viewport}: the camera is nearer than {least}`
			)
			t.isTrue(lens <= Balance.Camera.fieldOfView + 1e-6, `{viewport}: the lens widened`)
			t.isTrue(
				lens >= Balance.Camera.touch.minFieldOfView,
				`{viewport}: the lens is too narrow`
			)
			t.near(offset.Unit:Dot(before.Unit), 1, 1e-6, `{viewport}: the pitch changed`)
		end
	end)

	t.test("kept back, the same floor is on the screen", function()
		for _, case in
			{ { PHONE_LANDSCAPE, true }, { PHONE_PORTRAIT, true }, { TABLET, false } } :: { { any } }
		do
			local viewport, phone = case[1], case[2]
			local before = CameraFit.offset(viewport, framing(phone))
			local lens, offset = CameraFit.lens(viewport, touch(phone))
			local wideWas, tallWas = shown(viewport, Balance.Camera.fieldOfView, before.Magnitude)
			local wide, tall = shown(viewport, lens, offset.Magnitude)
			t.near(wide, wideWas, 1e-3, `{viewport}: the floor across`)
			t.near(tall, tallWas, 1e-3, `{viewport}: the floor down`)
		end
	end)

	t.test("the lens never goes under its least, however near the framing", function()
		local tight = touch(true)
		tight.fitWidth, tight.minVisibleDepth = 2, 2
		local lens, offset = CameraFit.lens(PHONE_LANDSCAPE, tight)
		t.near(lens, Balance.Camera.touch.minFieldOfView, 1e-6)
		local wide = shown(PHONE_LANDSCAPE, lens, offset.Magnitude)
		local was = shown(
			PHONE_LANDSCAPE,
			Balance.Camera.fieldOfView,
			CameraFit.offset(PHONE_LANDSCAPE, tight).Magnitude
		)
		t.near(wide, was, 1e-3, "the framing was lost at the lens's least")
	end)

	t.test("a tree's top slides by the camera's travel over the height above it", function()
		t.near(CameraFit.slide(20, 15, 115), 3, 1e-9)
		t.equal(CameraFit.slide(0, 15, 115), 0)
		t.equal(CameraFit.slide(20, 0, 115), 0)
		-- as tall as the camera is high: beside the lens, or over it
		t.equal(CameraFit.slide(20, 40, 38), math.huge)
	end)

	--[[ Measured off the maths, 2026-12-05, for a 15-stud tree: upright it
	     slid 5.0 studs over a walk of the room and now 2.8; sideways 31.0 and
	     now 8.4, where the camera sat 38 studs up and now sits 102. ]]
	t.test("on a phone the trees outside slide far less than they did", function()
		for _, case in { { PHONE_PORTRAIT, 0.6 }, { PHONE_LANDSCAPE, 0.35 } } :: { { any } } do
			local viewport, share = case[1], case[2]
			local before = CameraFit.offset(viewport, framing(true))
			--[[ As it was: the lens as given, and an upright phone's camera
			     following 14 studs either way. ]]
			local wasTravel = travel(Balance.Camera.fieldOfView, before)
			if wasTravel == 2 * Balance.Camera.longViewFollow then
				wasTravel = 28
			end
			local was = CameraFit.slide(wasTravel, TREE, before.Y)
			local lens, offset = CameraFit.lens(viewport, touch(true))
			local now = CameraFit.slide(travel(lens, offset), TREE, offset.Y)
			t.isTrue(now < was * share, `{viewport}: a tree slides {now} studs, {was} before`)
			-- and nothing that tall is level with the lens any more
			t.isTrue(offset.Y > TREE * 4, `{viewport}: the camera is only {offset.Y} studs up`)
		end
	end)
end
