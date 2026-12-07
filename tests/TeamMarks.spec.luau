--!strict
--[[
	Who is who in a co-op run (`Util/TeamMarks`; owner, 2026-12-06: "there
	needs to be the name of your teammate ingame and a circle under their
	player model as well").

	Held here: a name tag shows from where every screen's camera sits (it
	stopped at 100 studs, short of every touch screen's camera, so on a
	phone a name went out as its player walked up the room), a teammate
	wears a ring only in a co-op run, and that ring is told from your own
	and from the enemy's.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local CameraFit = require(ReplicatedStorage.Shared.Util.CameraFit)
local TeamMarks = require(ReplicatedStorage.Shared.Util.TeamMarks)
local TestRunner = require(script.Parent.TestRunner)

--[[ The range a tag had until 2026-12-06. ]]
local OLD_RANGE = 100

type Screen = { name: string, size: Vector2, touch: boolean }

local SCREENS: { Screen } = {
	{ name = "a computer", size = Vector2.new(1920, 1080), touch = false },
	{ name = "a wide monitor", size = Vector2.new(3440, 1440), touch = false },
	{ name = "a console on a television", size = Vector2.new(1280, 720), touch = false },
	{ name = "a phone held sideways", size = Vector2.new(844, 390), touch = true },
	{ name = "a phone held upright", size = Vector2.new(390, 844), touch = true },
	{ name = "a small upright phone", size = Vector2.new(360, 780), touch = true },
	{ name = "a tall upright phone", size = Vector2.new(360, 880), touch = true },
	{ name = "a tablet", size = Vector2.new(1024, 768), touch = true },
	{ name = "a tablet held upright", size = Vector2.new(768, 1024), touch = true },
}

--[[ Studs the camera sits from its focus on a screen, as `TopDownCamera`
     frames it; `prompt` is a phone's pulled-back framing while a tutorial
     prompt is up, the furthest it goes. ]]
local function sits(screen: Screen, prompt: boolean): number
	local c = Balance.Camera
	local phone = CameraFit.isPhone(screen.size, screen.touch)
	local _, offset = CameraFit.lens(screen.size, {
		pitch = c.pitch,
		fieldOfView = c.fieldOfView,
		fitWidth = if phone
			then (if prompt then c.phone.promptFitWidth else c.phone.fitWidth)
			else c.fitWidth,
		minVisibleDepth = if phone then c.phone.minVisibleDepth else c.minVisibleDepth,
		minDistance = if screen.touch then c.touch.minDistance else nil,
		minFieldOfView = c.touch.minFieldOfView,
	})
	return offset.Magnitude
end

--[[ How far apart two colours are, 0 to about 1.7. ]]
local function apart(a: Color3, b: Color3): number
	return math.sqrt((a.R - b.R) ^ 2 + (a.G - b.G) ^ 2 + (a.B - b.B) ^ 2)
end

return function(t: TestRunner.Helper)
	t.test("a name tag shows from where every screen's camera sits", function()
		for _, screen in SCREENS do
			for _, prompt in { false, true } do
				local distance = sits(screen, prompt)
				-- half as far again: a player at the far end of the room
				-- is further from the camera than its focus is
				t.isTrue(
					distance * 1.5 < TeamMarks.NAME_RANGE,
					`{screen.name}: the camera sits {math.floor(distance)} studs away`
				)
			end
		end
	end)

	t.test("the old range fell short of every touch screen's camera", function()
		for _, screen in SCREENS do
			if screen.touch then
				t.isTrue(
					sits(screen, false) > OLD_RANGE,
					`{screen.name}: its camera sits past {OLD_RANGE} studs`
				)
			end
		end
		t.isTrue(TeamMarks.NAME_RANGE > OLD_RANGE, "and the range is longer now")
	end)

	t.test("a teammate wears a ring only in a co-op run", function()
		t.isFalse(TeamMarks.ringed(1), "alone, and in the lobby, where the party is 1")
		t.isFalse(TeamMarks.ringed(0), "nor with no party at all")
		t.isTrue(TeamMarks.ringed(2), "a party of two")
		t.isTrue(TeamMarks.ringed(3), "and of three")
	end)

	t.test("a teammate's ring is told from yours and from the enemy's", function()
		local you, mate = TeamMarks.rings.you, TeamMarks.rings.mate
		-- the red under the enemy you aim at (`Fx/CombatMarkers`)
		local target = Color3.fromRGB(255, 58, 58)
		t.isTrue(apart(you.edge, mate.edge) > 0.5, "not your blue")
		t.isTrue(apart(target, mate.edge) > 0.5, "not the target's red")
		t.isTrue(apart(you.disc, mate.disc) > 0.1, "and a disc of its own")
	end)

	t.test("Studio's stand-in wears the teammate's ring", function()
		t.equal(TeamMarks.mine(false), TeamMarks.rings.you, "yours, as always")
		t.equal(TeamMarks.mine(true), TeamMarks.rings.mate, "a teammate's, to be looked at")
	end)
end
