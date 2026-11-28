--!strict
--[[
	Frostpeak Pass's ice (`Shared/Util/IceFloor`, docs/FROSTPEAK-PASS.md):
	where the floor is ice, and how a body glides on it. Relationships, not
	numbers: retuning `Balance.Ice` must not fail these, tuning it into a
	slide nobody can play on should.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local IceFloor = require(ReplicatedStorage.Shared.Util.IceFloor)
local TestRunner = require(script.Parent.TestRunner)

return function(t: TestRunner.Helper)
	local rects: { IceFloor.Rect } = {
		{ offset = Vector2.new(0, 0), size = Vector2.new(10, 40) },
		{ offset = Vector2.new(-12, 20), size = Vector2.new(4, 6) },
	}

	t.test("the room's ice survives the trip to the client", function()
		local back = IceFloor.decode(IceFloor.encode(rects))
		t.equal(#back, #rects)
		for index, rect in rects do
			t.near(back[index].offset.X, rect.offset.X, 1e-6)
			t.near(back[index].offset.Y, rect.offset.Y, 1e-6)
			t.near(back[index].size.X, rect.size.X, 1e-6)
			t.near(back[index].size.Y, rect.size.Y, 1e-6)
		end
	end)

	t.test("no text, or mangled text, is no ice", function()
		t.equal(#IceFloor.decode(nil), 0)
		t.equal(#IceFloor.decode(""), 0)
		t.equal(#IceFloor.decode("1,2,3"), 0)
		t.equal(#IceFloor.decode("a,b,c,d;;0,0,-4,2"), 0)
		t.equal(#IceFloor.decode("x;0,0,4,2"), 1)
	end)

	t.test("a rectangle is ice inside and floor outside", function()
		t.isTrue(IceFloor.inRects(Vector2.new(0, 0), rects))
		t.isTrue(IceFloor.inRects(Vector2.new(4.9, -19.9), rects))
		t.isTrue(IceFloor.inRects(Vector2.new(-12, 22), rects))
		t.isFalse(IceFloor.inRects(Vector2.new(5.1, 0), rects))
		t.isFalse(IceFloor.inRects(Vector2.new(0, 20.1), rects))
	end)

	t.test("a patch is ice until it melts", function()
		local patches: { IceFloor.Patch } = {
			{ at = Vector2.new(10, 10), radius = 6, untilTime = 5 },
		}
		t.isTrue(IceFloor.inPatches(Vector2.new(10, 15), patches, 1))
		t.isFalse(IceFloor.inPatches(Vector2.new(10, 16.5), patches, 1))
		t.isFalse(IceFloor.inPatches(Vector2.new(10, 10), patches, 5))
		t.isTrue(IceFloor.on(Vector2.new(12, 12), {}, patches, 4.9))
		IceFloor.prune(patches, 4)
		t.equal(#patches, 1)
		IceFloor.prune(patches, 5)
		t.equal(#patches, 0)
	end)

	t.test("gliding closes on what is asked and never passes it", function()
		local wish = Vector3.new(Balance.Player.moveSpeed, 0, 0)
		local velocity = Vector3.zero
		local last = 0
		for _ = 1, 600 do
			velocity = IceFloor.glide(velocity, wish, Balance.Ice.grip, 1 / 60)
			t.isTrue(velocity.X >= last - 1e-6, "it only ever speeds up toward the wish")
			t.isTrue(velocity.X <= wish.X + 1e-6, "it never passes the wish")
			last = velocity.X
		end
		t.near(velocity.X, wish.X, 1e-3)
		t.near(velocity.Y, 0, 1e-9)
	end)

	t.test("letting go slides on a few studs, then stops", function()
		local speed = Balance.Player.moveSpeed
		local velocity = Vector3.new(0, 0, -speed)
		local travelled = 0
		local frames = 0
		while velocity.Magnitude > Balance.Ice.rest and frames < 600 do
			velocity = IceFloor.glide(velocity, Vector3.zero, Balance.Ice.grip, 1 / 60)
			travelled += velocity.Magnitude / 60
			frames += 1
		end
		t.isTrue(frames < 600, "the slide ends")
		--[[ Long enough to be felt, short enough to plan round: more than a
		     body's width, well under a third of the room's. ]]
		t.isTrue(travelled > 1.5, `a slide of {travelled} studs is not a slide`)
		t.isTrue(travelled < Balance.Arena.size.X / 3, `a slide of {travelled} studs is a ride`)
		t.isTrue(frames / 60 < 1, "it is over inside a second")
		-- and it is what the formula says it is, a frame's step aside
		t.near(travelled, IceFloor.slide(speed, Balance.Ice.grip), speed / 60 + 0.1)
	end)

	t.test("a turn on ice swings wide but comes round", function()
		local speed = Balance.Player.moveSpeed
		local velocity = Vector3.new(speed, 0, 0)
		local wish = Vector3.new(0, 0, speed)
		velocity = IceFloor.glide(velocity, wish, Balance.Ice.grip, 1 / 60)
		t.isTrue(velocity.X > 0, "a frame later it is still carrying the old heading")
		for _ = 1, 120 do
			velocity = IceFloor.glide(velocity, wish, Balance.Ice.grip, 1 / 60)
		end
		t.near(velocity.X, 0, 1e-3)
		t.near(velocity.Z, speed, 1e-3)
	end)

	t.test("a chill slows, and never to a stop", function()
		t.isTrue(Balance.Chill.slow < 1, "a chill that does not slow is nothing")
		t.isTrue(Balance.Chill.slow >= 0.5, "a chill is a slow, not a root")
	end)
end
